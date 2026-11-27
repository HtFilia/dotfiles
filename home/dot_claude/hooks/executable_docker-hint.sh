#!/usr/bin/env bash
# Claude Code PreToolUse hook: this machine runs rootless Podman and has no
# Docker, so a docker command is blocked with what to use instead. The
# settings' `if` filter starts it for docker commands, but Claude Code also
# starts it for a command line it cannot split, so it checks for itself.
set -euo pipefail
command=$(jq -r '.tool_input.command // empty')
docker_call='(^|[[:space:];&|(])(sudo[[:space:]]+)?docker(-compose)?([[:space:]]|$)'
if [[ "$command" =~ $docker_call ]]; then
  cat >&2 <<'EOF'
Blocked: this machine has no Docker. Use rootless Podman: `podman` takes the
same arguments, `podman-compose` reads compose files, and images need their
full name (docker.io/library/debian:13). For a tool that needs the Docker API:
systemctl --user start podman.socket, then
DOCKER_HOST=unix://$XDG_RUNTIME_DIR/podman/podman.sock.
EOF
  exit 2
fi
