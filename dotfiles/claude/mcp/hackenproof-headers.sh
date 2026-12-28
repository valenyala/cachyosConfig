#!/usr/bin/env bash
# headersHelper for the HackenProof MCP server: prints the auth header as JSON.
# The key lives outside this repo, in ~/.config/hackenproof/api-key (mode 600).
# Claude Code re-runs this on every connection, so a new key only needs a
# reconnect from /mcp.
set -euo pipefail

KEY_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/hackenproof/api-key"

if ! grep -q '[^[:space:]]' "$KEY_FILE" 2>/dev/null; then
  echo "No HackenProof API key in $KEY_FILE" >&2
  exit 1
fi

# Read from stdin so the key never shows up in the process list.
jq -Rsc '{"X-Api-Key": gsub("\\s"; "")}' < "$KEY_FILE"
