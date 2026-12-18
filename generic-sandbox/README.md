# Generic OpenCode sandbox

Runs OpenCode with a local Ollama model inside rootless Podman, isolated from
the host. SELinux stays enforcing; no custom policy is needed.

- OpenCode container: no network, read-only root, all capabilities dropped,
  sees only a *copy* of the project.
- Proxy container: host network, allowlisted endpoints and models only.
- The two share a Unix socket; both run at the same SELinux MCS level, which
  existing container_t policy permits.

Setup (once, and after upgrading OpenCode): `./setup.sh`
Run: `./run-sandbox.sh <project-dir> [model]`

The copy excludes .git, secrets, .env files, the project's opencode.json,
dependencies (INCLUDE_DEPS=1 to keep) and databases (INCLUDE_DATA=1 to keep).
Models must be in the proxy allowlist in proxy/ollama_proxy.py.
Old runs accumulate in runs/; delete them when done.
