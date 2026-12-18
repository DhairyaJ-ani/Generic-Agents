#!/usr/bin/env bash
# One-time (or post-upgrade) setup for the generic OpenCode sandbox.
set -euo pipefail
SB="$(cd "$(dirname "$0")" && pwd)"
LAB="${LAB:-$HOME/Development/QwenShop/qwen-container-lab}"
OPENCODE_BIN="${OPENCODE_BIN:-$(readlink -f "$(command -v opencode)")}"

mkdir -p "$SB"/{bin,proxy,bridge,cache/opencode/bin,runs}

[ -f "$SB/proxy/ollama_proxy.py" ] || cp "$LAB/proxy/ollama_proxy.py" "$SB/proxy/"
[ -f "$SB/bridge/ollama_bridge.c" ] || cp "$LAB/bridge/ollama_bridge.c" "$SB/bridge/"

sed 's/#define LISTEN_PORT 11435/#define LISTEN_PORT 11434/' \
  "$SB/bridge/ollama_bridge.c" > "$SB/bridge/ollama_bridge_11434.c"
gcc -O2 -Wall -o "$SB/bin/ollama-bridge" "$SB/bridge/ollama_bridge_11434.c"

install -m 555 "$OPENCODE_BIN" "$SB/bin/opencode"
cp -r ~/.cache/opencode/bin/ripgrep ~/.cache/opencode/bin/opencode-pty "$SB/cache/opencode/bin/"

podman build -t localhost/sandbox-dev:latest -f "$SB/Containerfile" "$SB"
echo "Setup complete. OpenCode version in sandbox: $("$SB/bin/opencode" --version)"
