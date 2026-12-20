#!/usr/bin/env bash
set -euo pipefail
SB="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$(cd "${1:?usage: run-sandbox-with-implementer.sh <project-dir> [model]}" && pwd)"
MODEL="${2:-orcarouter/Qwen4-35B-A3B-abliterated:mix-33g}"
LEVEL="${SANDBOX_LEVEL:-s0:c500,c501}"
IMAGE="${SANDBOX_IMAGE:-localhost/sandbox-dev:latest}"
RUN="$SB/runs/$(basename "$PROJECT")-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$RUN"/{workspace,config/opencode/agents,data,state}

tar -C "$PROJECT" --exclude=.git -cf - . | tar -C "$RUN/workspace" -xf -
cp "$SB/../agents/implementer.md" "$RUN/config/opencode/agents/implementer.md"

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
  rm -f "$SB/proxy/ollama.sock"
  podman run -d --init --name sandbox-ollama-proxy \
    --network=host --read-only --cap-drop=all \
    --security-opt=no-new-privileges --security-opt label=level:$LEVEL \
    --userns=keep-id --user "$(id -u):$(id -g)" \
    --pids-limit=64 --memory=256m -e PYTHONDONTWRITEBYTECODE=1 \
    -v "$SB/proxy:/proxy:Z" \
    docker.io/library/python:3.13-slim python3 /proxy/ollama_proxy.py >/dev/null
  sleep 2
fi

echo "Sandbox run (with implementer.md injected): $RUN"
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
  sh -c '/sb/bin/ollama-bridge & sleep 1; exec /sb/bin/opencode run --agent implementer --auto --file /workspace/task-prompt.txt "Read the attached task-prompt.txt and carry out the task described in it exactly as written."'
