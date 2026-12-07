#!/usr/bin/env bash
# Wrapper kept for older docs; same as aws-windows-rdp
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
exec "$DIR/aws-windows-rdp" "$@"
