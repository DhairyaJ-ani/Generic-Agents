#!/usr/bin/env bash
# Usage: run-sandbox.sh <project-dir> [model]
#   INCLUDE_DATA=1  also copy *.db / *.sqlite files
#   INCLUDE_DEPS=1  also copy node_modules / .venv
set -euo pipefail
SB="$(cd "$(dirname "$0")" && pwd)"
LEVEL="${SANDBOX_LEVEL:-s0:c500,c501}"
IMAGE="${SANDBOX_IMAGE:-localhost/sandbox-dev:latest}"
PROXY_IMAGE="docker.io/library/python:3.13-slim"
PROJECT="$(cd "${1:?usage: run-sandbox.sh <project-dir> [model]}" && pwd)"
MODEL="${2:-batiai/qwen3.6-27b:iq3}"

[ -x "$SB/bin/opencode" ] && [ -x "$SB/bin/ollama-bridge" ] \
  || { echo "Run $SB/setup.sh first." >&2; exit 1; }
case "$PROJECT" in "$SB"*) echo "Refusing: project is inside the sandbox directory." >&2; exit 1;; esac
grep -qF "\"$MODEL\"" "$SB/proxy/ollama_proxy.py" \
  || echo "WARNING: $MODEL is not in the proxy allowlist ($SB/proxy/ollama_proxy.py); requests will be rejected." >&2

RUN="$SB/runs/$(basename "$PROJECT")-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$RUN"/{workspace,config/opencode,data,state}

EXCLUDES=(--exclude=.git --exclude=__pycache__ --exclude=.env --exclude='.env.*'
  --exclude='*.pem' --exclude='*.key' --exclude='*.p12' --exclude='*.pfx' --exclude='*.keystore'
  --exclude='id_rsa*' --exclude='id_ed25519*' --exclude='*secret*' --exclude='*credentials*'
  --exclude=.npmrc --exclude=.netrc --exclude=.pypirc
  --exclude=opencode.json --exclude=.opencode)
[ "${INCLUDE_DEPS:-0}" = 1 ] || EXCLUDES+=(--exclude=node_modules --exclude=.venv --exclude='.venv-*' --exclude=venv)
[ "${INCLUDE_DATA:-0}" = 1 ] || EXCLUDES+=(--exclude='*.db' --exclude='*.sqlite' --exclude='*.sqlite3')

tar -C "$PROJECT" "${EXCLUDES[@]}" -cf - . | tar -C "$RUN/workspace" -xf -

cat > "$RUN/config/opencode/opencode.json" <<EOF
{
  "\$schema": "https://opencode.ai/config.json",
  "model": "sandbox-ollama/$MODEL",
  "providers": {
    "sandbox-ollama": {
      "name": "Sandboxed Ollama (via proxy)",
      "package": "@ai-sdk/openai-compatible",
      "settings": { "baseURL": "http://127.0.0.1:11434/v1", "apiKey": "unused-local" },
      "models": {
        "$MODEL": {
          "name": "$MODEL (sandboxed)",
          "limit": { "context": 131072, "output": 8192 },
          "body": { "reasoning_effort": "none" }
        }
      }
    }
  }
}
EOF

if [ "$(podman inspect -f '{{.State.Running}}' sandbox-ollama-proxy 2>/dev/null)" != "true" ]; then
  podman rm -f sandbox-ollama-proxy >/dev/null 2>&1 || true
  podman run -d --init --name sandbox-ollama-proxy \
    --network=host --read-only --cap-drop=all \
    --security-opt=no-new-privileges --security-opt label=level:$LEVEL \
    --userns=keep-id --user "$(id -u):$(id -g)" \
    --pids-limit=64 --memory=256m -e PYTHONDONTWRITEBYTECODE=1 \
    -v "$SB/proxy:/proxy:Z" \
    "$PROXY_IMAGE" python3 /proxy/ollama_proxy.py >/dev/null
  sleep 2
fi

echo "Sandbox run: $RUN"
podman run -it --rm --name "sandbox-opencode-$(date +%s)" \
  --network=none --read-only --cap-drop=all \
  --security-opt=no-new-privileges --security-opt label=level:$LEVEL \
  --userns=keep-id --user "$(id -u):$(id -g)" \
  --pids-limit=256 --memory=4g --tmpfs /tmp:rw,size=1g \
  -e HOME=/tmp \
  -e XDG_CONFIG_HOME=/sb/config -e XDG_DATA_HOME=/sb/data \
  -e XDG_STATE_HOME=/sb/state -e XDG_CACHE_HOME=/sb/cache \
  -v "$SB/bin:/sb/bin:ro,Z" \
  -v "$SB/cache:/sb/cache:Z" \
  -v "$RUN/config:/sb/config:Z" -v "$RUN/data:/sb/data:Z" -v "$RUN/state:/sb/state:Z" \
  -v "$RUN/workspace:/workspace:Z" \
  -v "$SB/proxy/ollama.sock:/run/ollama-proxy.sock" \
  -w /workspace \
  "$IMAGE" \
  sh -c '/sb/bin/ollama-bridge & sleep 1; exec /sb/bin/opencode --standalone'

echo
echo "Session ended. Your real project was not mounted."
echo "Review changes:  diff -ru -x .git -x node_modules -x .venv -x __pycache__ \"$PROJECT\" \"$RUN/workspace\" | less"
echo "('Only in $PROJECT' lines are files deliberately excluded from the copy.)"
