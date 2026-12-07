#!/usr/bin/env bash
set -euo pipefail
HOST="${1:-18.231.155.145}"
USER_NAME="${2:-Administrator}"
CMD=(xfreerdp3)
command -v xfreerdp3 >/dev/null 2>&1 || CMD=(xfreerdp)
exec "${CMD[@]}" /v:"$HOST" /u:"$USER_NAME" /cert:ignore \
  /kbd:layout:0x00010416 \
  +grab-keyboard \
  /size:90%
