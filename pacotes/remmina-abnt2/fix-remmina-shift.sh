#!/usr/bin/env bash
# Make Remmina behave like:
#   xfreerdp3 /v:... /kbd:layout:0x00010416 +grab-keyboard
#
# IMPORTANT (Remmina source):
# - rdp_use_client_keymap is read from GLOBAL prefs, and only "1" enables it
#   (the string "true" is IGNORED — s[0] must be '1')
# - rdp_keyboard_layout is also GLOBAL (hex without 0x), not from the .remmina file
# - Remmina never sets FreeRDP +grab-keyboard; use xfreerdp for that
#
# Quit Remmina before running.
set -euo pipefail

DIR="${HOME}/.local/share/remmina"
PREF="${HOME}/.config/remmina/remmina.pref"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if pgrep -x remmina >/dev/null 2>&1; then
  echo "Feche o Remmina e rode de novo." >&2
  exit 1
fi

mkdir -p "$(dirname "$PREF")" "$DIR" \
  "${HOME}/.local/share/applications" \
  "${HOME}/.config/remmina"

setxkbmap -model abnt2 -layout br -variant abnt2 2>/dev/null \
  || setxkbmap -layout br 2>/dev/null || true
echo "XKB local:"
setxkbmap -query || true

# --- remmina.pref: MUST use 1/0, not true/false ---
touch "$PREF"
cp -n "$PREF" "${PREF}.bak" 2>/dev/null || true

set_pref() {
  local key="$1" value="$2"
  if grep -q "^${key}=" "$PREF"; then
    sed -i "s/^${key}=.*/${key}=${value}/" "$PREF"
  else
    # keep under [remmina_pref] if present
    if grep -q '^\[remmina_pref\]' "$PREF"; then
      sed -i "/^\[remmina_pref\]/a ${key}=${value}" "$PREF"
    else
      printf '\n[remmina_pref]\n%s=%s\n' "$key" "$value" >> "$PREF"
    fi
  fi
}

# "1" enables client keymap (Remmina checks s[0]=='1')
set_pref rdp_use_client_keymap 1
# Remmina stores layout as hex via strtoul(..., 16)
set_pref rdp_keyboard_layout 00010416
set_pref hostkey 65516
set_pref shortcutkey_grab 65516
# remove crashy / useless keys
grep -v '^rdp_map_hardware_keycode=' "$PREF" > "${PREF}.tmp" && mv "${PREF}.tmp" "$PREF"
echo "OK remmina.pref → rdp_use_client_keymap=1  rdp_keyboard_layout=00010416"

# --- profiles: cosmetic + TLS; keymap still comes from prefs above ---
shopt -s nullglob
for f in "$DIR"/*.remmina; do
  grep -q '^protocol=RDP$' "$f" || continue
  cp -n "$f" "${f}.bak" 2>/dev/null || true
  grep -v '^rdp_map_hardware_keycode=' "$f" > "${f}.tmp" && mv "${f}.tmp" "$f"
  for pair in \
    'cert_ignore=1' \
    'ignore-tls-errors=1' \
    'security=negotiate' \
    'tls-seclevel=0' \
    'rdp_keyboard_layout=00010416'
  do
    key="${pair%%=*}"
    if grep -q "^${key}=" "$f"; then
      sed -i "s/^${key}=.*/${pair}/" "$f"
    else
      printf '%s\n' "$pair" >> "$f"
    fi
  done
  echo "OK $(basename "$f")"
done

# Install working AWS profile + xfreerdp launcher (same flags you confirmed)
if [[ -f "$SCRIPT_DIR/AWS-Windows-abnt2.remmina" ]]; then
  cp "$SCRIPT_DIR/AWS-Windows-abnt2.remmina" "$DIR/AWS-Windows-abnt2.remmina"
  echo "OK AWS-Windows-abnt2.remmina"
fi

cat > "${HOME}/.local/bin/aws-windows-rdp" <<EOF
#!/usr/bin/env bash
# Same command that works for you
set -euo pipefail
HOST="\${1:-18.231.155.145}"
USER_NAME="\${2:-administrator}"
if command -v xfreerdp3 >/dev/null 2>&1; then
  exec xfreerdp3 /v:"\$HOST" /u:"\$USER_NAME" /cert:ignore \\
    /kbd:layout:0x00010416 +grab-keyboard /size:90%
fi
exec xfreerdp /v:"\$HOST" /u:"\$USER_NAME" /cert:ignore \\
  /kbd:0x00010416 +grab-keyboard /size:90%
EOF
chmod +x "${HOME}/.local/bin/aws-windows-rdp"

cat > "${HOME}/.local/share/applications/aws-windows-xfreerdp.desktop" <<EOF
[Desktop Entry]
Name=AWS Windows (xfreerdp)
Comment=RDP with ABNT2 — same as working xfreerdp3 +grab-keyboard
Exec=${HOME}/.local/bin/aws-windows-rdp
Terminal=false
Type=Application
Categories=Network;RemoteAccess;
Keywords=RDP;Remmina;AWS;Windows;
EOF

# Remmina External Tool entry (Tools menu) → launches working xfreerdp
EXT="${HOME}/.config/remmina/remmina.pref"
if ! grep -q 'aws-windows-rdp' "$EXT" 2>/dev/null; then
  cat >> "$EXT" <<'EOF'

[remmina_ext_tools]
AWS Windows xfreerdp=/home/REPLACE/.local/bin/aws-windows-rdp
EOF
  sed -i "s|/home/REPLACE|${HOME}|g" "$EXT"
fi

echo
echo "Feito."
echo "1) Abra Remmina → Preferências → RDP e confirme:"
echo "   - Use client keyboard mapping = LIGADO"
echo "   - Keyboard layout = Portuguese (Brazilian ABNT2) / 00010416"
echo "2) Reconecte AWS Windows e teste Shift+2"
echo
echo "Se o Remmina ainda falhar (ele NAO implementa +grab-keyboard):"
echo "  aws-windows-rdp"
echo "  ou o icone 'AWS Windows (xfreerdp)' no menu de aplicativos"
