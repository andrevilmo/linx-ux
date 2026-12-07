#!/usr/bin/env bash
# Working RDP to AWS Windows (ABNT2 + modifiers).
# Ctrl/Shift need keyboard grab — same idea as +grab-keyboard.
set -euo pipefail

HOST="${1:-18.231.155.145}"
USER_NAME="${2:-administrator}"

if command -v xfreerdp3 >/dev/null 2>&1; then
  exec xfreerdp3 \
    /v:"$HOST" \
    /u:"$USER_NAME" \
    /cert:ignore \
    /kbd:layout:0x00010416 \
    +grab-keyboard \
    /mouse:grab:on \
    /size:90% \
    /t:"AWS Windows"
fi

if command -v xfreerdp >/dev/null 2>&1; then
  exec xfreerdp \
    /v:"$HOST" \
    /u:"$USER_NAME" \
    /cert:ignore \
    /kbd:0x00010416 \
    +grab-keyboard \
    /size:90% \
    /t:"AWS Windows"
fi

echo "Install FreeRDP: sudo apt install -y freerdp3-x11" >&2
exit 1
