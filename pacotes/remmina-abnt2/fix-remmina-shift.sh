#!/usr/bin/env bash
# Fix Remmina Shift+2 -> "@" (same idea as working xfreerdp +grab-keyboard).
# Quit Remmina first.
set -euo pipefail

DIR="${HOME}/.local/share/remmina"
PREF="${HOME}/.config/remmina/remmina.pref"

if pgrep -x remmina >/dev/null 2>&1; then
  echo "Feche o Remmina e rode de novo." >&2
  exit 1
fi

# Local keyboard should be ABNT2 for client keymap to emit @
setxkbmap -model abnt2 -layout br -variant abnt2 2>/dev/null || setxkbmap -layout br || true
echo "XKB local:"
setxkbmap -query || true

patch() {
  local f="$1"
  local tmp
  tmp="$(mktemp)"
  # drop crashy option
  grep -v '^rdp_map_hardware_keycode=' "$f" > "$tmp" || true
  mv "$tmp" "$f"
  for pair in \
    'rdp_use_client_keymap=1' \
    'rdp_keyboard_layout=0x00010416' \
    'keyboard_grab=1' \
    'keyboardhook=1'
  do
    key="${pair%%=*}"
    if grep -q "^${key}=" "$f"; then
      sed -i "s/^${key}=.*/${pair}/" "$f"
    else
      printf '%s\n' "$pair" >> "$f"
    fi
  done
}

shopt -s nullglob
for f in "$DIR"/*.remmina; do
  grep -q '^protocol=RDP$' "$f" || continue
  cp -n "$f" "${f}.bak" 2>/dev/null || true
  patch "$f"
  echo "OK $(basename "$f")"
done

if [[ -f "$PREF" ]]; then
  cp -n "$PREF" "${PREF}.bak" 2>/dev/null || true
  # prefs use true/false for some booleans
  for pair in \
    'rdp_use_client_keymap=true' \
    'rdp_keyboard_layout=0x00010416' \
    'keyboard_grab=1' \
    'keyboardhook=1' \
    'hostkey=65516' \
    'shortcutkey_grab=65516'
  do
    key="${pair%%=*}"
    if grep -q "^${key}=" "$PREF"; then
      sed -i "s/^${key}=.*/${pair}/" "$PREF"
    else
      printf '%s\n' "$pair" >> "$PREF"
    fi
  done
  grep -v '^rdp_map_hardware_keycode=' "$PREF" > "${PREF}.tmp" && mv "${PREF}.tmp" "$PREF"
  echo "OK remmina.pref"
fi

# Ensure AWS profile exists / refreshed from package if present beside script
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [[ -f "$SCRIPT_DIR/AWS-Windows-abnt2.remmina" ]]; then
  cp "$SCRIPT_DIR/AWS-Windows-abnt2.remmina" "$DIR/AWS-Windows-abnt2.remmina"
  echo "OK instalou AWS-Windows-abnt2.remmina"
fi

echo
echo "Abra o Remmina, conecte no AWS Windows."
echo "Se Shift+2 ainda der 2: clique na sessao e aperte Super direito (captura)."
echo "Alternativa estavel: bash $SCRIPT_DIR/AWS-Windows-xfreerdp.sh"
