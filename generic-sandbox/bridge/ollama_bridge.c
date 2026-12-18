#define _GNU_SOURCE

#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

#define LISTEN_ADDRESS "127.0.0.1"
#define LISTEN_PORT 11435
#define PROXY_SOCKET "/run/ollama-proxy.sock"
#define BUFFER_SIZE 65536

struct relay_args {
    int source;
    int destination;
};

static int send_all(int fd, const void *buffer, size_t length)
{
    const unsigned char *data = buffer;

    while (length > 0) {
        ssize_t sent = send(fd, data, length, MSG_NOSIGNAL);

        if (sent < 0) {
            if (errno == EINTR)
                continue;
            return -1;
        }

        if (sent == 0)
            return -1;

        data += sent;
        length -= (size_t)sent;
    }

    return 0;
}

static void *relay_client_to_proxy(void *opaque)
{
    struct relay_args *args = opaque;
    unsigned char buffer[BUFFER_SIZE];

    for (;;) {
        ssize_t received = recv(args->source, buffer, sizeof(buffer), 0);

        if (received == 0) {
            shutdown(args->destination, SHUT_WR);
            return NULL;
        }

        if (received < 0) {
            if (errno == EINTR)
                continue;

            shutdown(args->destination, SHUT_RDWR);
            return NULL;
        }

        if (send_all(args->destination, buffer, (size_t)received) < 0) {
            shutdown(args->destination, SHUT_RDWR);
            return NULL;
        }
    }
}

static int connect_proxy(void)
{
    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0)
        return -1;

    struct sockaddr_un address = {0};
    address.sun_family = AF_UNIX;

    if (strlen(PROXY_SOCKET) >= sizeof(address.sun_path)) {
        close(fd);
        errno = ENAMETOOLONG;
        return -1;
    }

    strcpy(address.sun_path, PROXY_SOCKET);

    if (connect(fd, (struct sockaddr *)&address, sizeof(address)) < 0) {
        close(fd);
        return -1;
    }

    return fd;
}

static void handle_client(int client)
{
    int upstream = connect_proxy();

    if (upstream < 0) {
        fprintf(stderr, "bridge: proxy socket connection failed: %s\n",
                strerror(errno));
        close(client);
        return;
    }

    struct relay_args args = {
        .source = client,
        .destination = upstream
    };

    pthread_t worker;

    int result = pthread_create(&worker, NULL, relay_client_to_proxy, &args);
    if (result != 0) {
        fprintf(stderr, "bridge: pthread_create failed: %s\n",
                strerror(result));
        close(client);
        close(upstream);
        return;
    }

    unsigned char buffer[BUFFER_SIZE];

    for (;;) {
        ssize_t received = recv(upstream, buffer, sizeof(buffer), 0);

        if (received == 0) {
            shutdown(client, SHUT_WR);
            break;
        }

        if (received < 0) {
            if (errno == EINTR)
                continue;

            shutdown(client, SHUT_RDWR);
            shutdown(upstream, SHUT_RDWR);
            break;
        }

        if (send_all(client, buffer, (size_t)received) < 0) {
            shutdown(client, SHUT_RDWR);
            shutdown(upstream, SHUT_RDWR);
            break;
        }
    }

    pthread_join(worker, NULL);
    close(upstream);
    close(client);
}

int main(void)
{
    signal(SIGPIPE, SIG_IGN);

    int listener = socket(AF_INET, SOCK_STREAM, 0);
    if (listener < 0) {
        perror("bridge: socket");
        return 1;
    }

    int enabled = 1;
    setsockopt(listener, SOL_SOCKET, SO_REUSEADDR, &enabled, sizeof(enabled));

    struct sockaddr_in address = {0};
    address.sin_family = AF_INET;
    address.sin_port = htons(LISTEN_PORT);

    if (inet_pton(AF_INET, LISTEN_ADDRESS, &address.sin_addr) != 1) {
        fprintf(stderr, "bridge: invalid listen address\n");
        close(listener);
        return 1;
    }

    if (bind(listener, (struct sockaddr *)&address, sizeof(address)) < 0) {
        perror("bridge: bind");
        close(listener);
        return 1;
    }

    if (listen(listener, 16) < 0) {
        perror("bridge: listen");
        close(listener);
        return 1;
    }

    printf("bridge: listening on %s:%d\n", LISTEN_ADDRESS, LISTEN_PORT);
    printf("bridge: fixed upstream %s\n", PROXY_SOCKET);
    fflush(stdout);

    for (;;) {
        int client = accept(listener, NULL, NULL);

        if (client < 0) {
            if (errno == EINTR)
                continue;

            perror("bridge: accept");
            continue;
        }

        handle_client(client);
    }

    close(listener);
    return 0;
}
