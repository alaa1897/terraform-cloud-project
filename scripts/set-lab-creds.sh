#!/usr/bin/env bash
# Write the AWS Learner Lab credentials from the clipboard into ~/.aws/credentials.
#
# Usage: on the lab page, AWS Details > AWS CLI: Show > copy the whole block, then:
#   make creds
#
# Handles the usual copy problems: block pasted on a single line, missing [default] header.
# Credential values are never printed.
set -euo pipefail

command -v pbpaste >/dev/null || { echo "pbpaste not found (macOS only). Paste into ~/.aws/credentials manually." >&2; exit 1; }

mkdir -p "$HOME/.aws"
target="$HOME/.aws/credentials"
tmp="$(mktemp)"

# One "key=value" per line, no blank lines, drop any existing [default] header
pbpaste | tr -s ' \t\r' '\n' | grep -v '^\[default\]$' | grep '=' > "$tmp" || true

for key in aws_access_key_id aws_secret_access_key aws_session_token; do
  if ! grep -q "^${key}=" "$tmp"; then
    rm -f "$tmp"
    echo "Clipboard is missing '$key'. Copy the WHOLE block from the lab page and retry." >&2
    exit 1
  fi
done

{ echo "[default]"; cat "$tmp"; } > "$target"
rm -f "$tmp"
chmod 600 "$target"

echo "Credentials written to $target"
aws sts get-caller-identity --query Arn --output text
