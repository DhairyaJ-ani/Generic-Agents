#!/usr/bin/python3

import json
import os
import socket
import socketserver
import stat
import http.client
from http.server import BaseHTTPRequestHandler

UPSTREAM_HOST = "127.0.0.1"
UPSTREAM_PORT = 11434
SOCKET_PATH = os.path.join(
    os.path.dirname(os.path.abspath(__file__)),
    "ollama.sock",
)

MAX_REQUEST_BYTES = 16 * 1024 * 1024
UPSTREAM_TIMEOUT = 600

ALLOWED_MODELS = {
    "batiai/qwen3.6-27b:iq3-32k",
    "batiai/qwen3.6-27b:iq3",
    "qwen3.6:35b-a3b",
    "qwen3-coder:30b",
    "orcarouter/Qwen4-35B-A3B-abliterated:mix-33g",
}


class ProxyHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def setup(self):
        super().setup()
        self.connection.settimeout(15)

    server_version = "RestrictedOllamaProxy/1.0"
    sys_version = ""

    def log_message(self, fmt, *args):
        # Do not log request bodies, prompts, or model output.
        print("proxy:", fmt % args, flush=True)

    def reject(self, status, message):
        self.close_connection = True
        body = json.dumps({"error": message}).encode()

        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(body)

    def validate_no_body(self):
        if self.headers.get("Transfer-Encoding"):
            return False
        length = self.headers.get("Content-Length", "0")
        return length == "0"

    def do_GET(self):
        self.close_connection = True

        if self.path != "/v1/models":
            return self.reject(403, "Endpoint not permitted")

        if not self.validate_no_body():
            return self.reject(400, "Unexpected request body")

        # Deliberately expose only the approved benchmark models.
        body = json.dumps({
            "object": "list",
            "data": [
                {
                    "id": model,
                    "object": "model",
                    "owned_by": "local-benchmark",
                }
                for model in sorted(ALLOWED_MODELS)
            ],
        }).encode()

        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        self.close_connection = True

        if self.path != "/v1/chat/completions":
            return self.reject(403, "Endpoint not permitted")

        if self.headers.get("Transfer-Encoding"):
            return self.reject(400, "Transfer-Encoding not permitted")

        if self.headers.get("Content-Encoding", "identity").lower() != "identity":
            return self.reject(400, "Compressed requests not permitted")

        content_type = self.headers.get("Content-Type", "")
        if content_type.split(";", 1)[0].strip().lower() != "application/json":
            return self.reject(415, "JSON required")

        try:
            length = int(self.headers.get("Content-Length", ""))
        except ValueError:
            return self.reject(411, "Valid Content-Length required")

        if length <= 0 or length > MAX_REQUEST_BYTES:
            return self.reject(413, "Request size not permitted")

        try:
            body = self.rfile.read(length)
        except socket.timeout:
            return self.reject(408, "Request body timeout")

        if len(body) != length:
            return self.reject(400, "Incomplete request body")

        # The request is now fully received. Do not apply the short
        # client-upload timeout to long-running inference responses.
        self.connection.settimeout(UPSTREAM_TIMEOUT + 30)

        try:
            payload = json.loads(body)
        except (UnicodeDecodeError, json.JSONDecodeError):
            return self.reject(400, "Invalid JSON")

        if not isinstance(payload, dict):
            return self.reject(400, "JSON object required")

        model = payload.get("model")
        if not isinstance(model, str) or model not in ALLOWED_MODELS:
            return self.reject(403, "Model not permitted")

        # Forward only the validated inference request.
        connection = http.client.HTTPConnection(
            UPSTREAM_HOST,
            UPSTREAM_PORT,
            timeout=UPSTREAM_TIMEOUT,
        )

        response_started = False

        try:
            connection.request(
                "POST",
                "/v1/chat/completions",
                body=body,
                headers={
                    "Content-Type": "application/json",
                    "Content-Length": str(len(body)),
                    "Connection": "close",
                },
            )

            response = connection.getresponse()

            upstream_length = response.getheader("Content-Length")
            parsed_length = None

            if upstream_length is not None:
                try:
                    parsed_length = int(upstream_length)
                    if parsed_length < 0:
                        raise ValueError
                except ValueError:
                    response_started = True
                    return self.reject(502, "Invalid upstream response length")

            response_started = True
            self.send_response(response.status)

            # Forward only response headers needed by the API client.
            for header in ("Content-Type", "Content-Encoding", "Cache-Control"):
                value = response.getheader(header)
                if value:
                    self.send_header(header, value)

            if parsed_length is not None:
                self.send_header("Content-Length", str(parsed_length))
            else:
                self.send_header("Transfer-Encoding", "chunked")

            self.send_header("Connection", "close")
            self.end_headers()

            while True:
                chunk = response.read1(65536)
                if not chunk:
                    break

                if upstream_length is None:
                    self.wfile.write(
                        f"{len(chunk):X}\r\n".encode() + chunk + b"\r\n"
                    )
                else:
                    self.wfile.write(chunk)

                self.wfile.flush()

            if upstream_length is None:
                self.wfile.write(b"0\r\n\r\n")
                self.wfile.flush()

        except (OSError, http.client.HTTPException) as exc:
            print("proxy: upstream failure:", type(exc).__name__, flush=True)

            if response_started:
                # A response has begun; never send a second HTTP response.
                self.close_connection = True
            else:
                # The upstream failed before any response was started.
                try:
                    self.reject(502, "Upstream request failed")
                except OSError:
                    self.close_connection = True
        finally:
            connection.close()


class UnixHTTPServer(socketserver.UnixStreamServer):
    allow_reuse_address = False
    request_queue_size = 16


def main():
    if os.path.lexists(SOCKET_PATH):
        info = os.lstat(SOCKET_PATH)
        if not stat.S_ISSOCK(info.st_mode):
            raise SystemExit("Refusing to replace a non-socket path")
        if info.st_uid != os.getuid():
            raise SystemExit("Refusing to replace a socket owned by another user")
        raise SystemExit("Socket path already exists; inspect it before proceeding")

    old_umask = os.umask(0o077)
    try:
        server = UnixHTTPServer(SOCKET_PATH, ProxyHandler)
    finally:
        os.umask(old_umask)

    os.chmod(SOCKET_PATH, 0o600)

    print("Restricted Ollama proxy ready", flush=True)
    print("Socket:", SOCKET_PATH, flush=True)
    print("Upstream: 127.0.0.1:11434", flush=True)
    print("Allowed endpoints: GET /v1/models, POST /v1/chat/completions", flush=True)
    print("Allowed models:", ", ".join(sorted(ALLOWED_MODELS)), flush=True)

    try:
        server.serve_forever(poll_interval=0.5)
    except KeyboardInterrupt:
        print("\nProxy stopping", flush=True)
    finally:
        server.server_close()
        os.unlink(SOCKET_PATH)


if __name__ == "__main__":
    main()
