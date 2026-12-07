#!/usr/bin/env bash
# Launch AWS Windows Remmina profile with full debug log.
set -euo pipefail

PROFILE="${1:-$HOME/.local/share/remmina/AWS-Windows-abnt2.remmina}"
LOG="${HOME}/remmina-aws-$(date +%Y%m%d-%H%M%S).log"

if [[ ! -f "$PROFILE" ]]; then
  echo "Profile not found: $PROFILE" >&2
  echo "Copy AWS-Windows-abnt2.remmina to ~/.local/share/remmina/ first." >&2
  exit 1
fi

# Sanitize crashy keys if present
tmp="$(mktemp)"
awk '
  /^rdp_map_hardware_keycode=/ { next }
  /^keyboard_grab=/ { print "keyboard_grab=0"; next }
  { print }
' "$PROFILE" > "$tmp"
cp "$PROFILE" "${PROFILE}.pre-debug.bak"
mv "$tmp" "$PROFILE"

echo "Log: $LOG"
echo "Profile: $PROFILE"
echo "Close Remmina windows first if any are open."
pkill -x remmina 2>/dev/null || true
sleep 1

export G_MESSAGES_DEBUG=all
export FREERDP_LOG_LEVEL=DEBUG
remmina -c "$PROFILE" 2>&1 | tee "$LOG"
echo "Exit code: $?"
echo "Saved $LOG"
