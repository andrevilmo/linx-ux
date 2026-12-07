#!/usr/bin/env bash
# Install AWS Windows launcher and pin-ready desktop icon.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
APP_DIR="${HOME}/.local/share/applications"
DESKTOP_DIR="${HOME}/Desktop"
ICON_NAME="aws-windows-rdp.desktop"

mkdir -p "$BIN_DIR" "$APP_DIR"

install -m 755 "$SCRIPT_DIR/aws-windows-rdp" "$BIN_DIR/aws-windows-rdp"

# Resolve icon: prefer Remmina RDP emblem, else generic network
ICON="org.remmina.Remmina-rdp"
if ! gtk-update-icon-cache --help >/dev/null 2>&1; then
  :
fi
if [[ ! -e "/usr/share/icons/hicolor/scalable/emblems/org.remmina.Remmina-rdp-symbolic.svg" ]] \
   && [[ ! -e "/usr/share/icons/hicolor/scalable/apps/org.remmina.Remmina.svg" ]]; then
  ICON="network-workgroup"
fi

sed "s|PLACEHOLDER_BIN|${BIN_DIR}/aws-windows-rdp|" \
  "$SCRIPT_DIR/aws-windows-rdp.desktop" \
  | sed "s|^Icon=.*|Icon=${ICON}|" \
  > "$APP_DIR/$ICON_NAME"
chmod +x "$APP_DIR/$ICON_NAME"

# Also put on Desktop when that folder exists (easy drag to taskbar)
if [[ -d "$DESKTOP_DIR" ]]; then
  cp "$APP_DIR/$ICON_NAME" "$DESKTOP_DIR/$ICON_NAME"
  chmod +x "$DESKTOP_DIR/$ICON_NAME"
  # Mark as trusted on some desktops (GNOME)
  command -v gio >/dev/null 2>&1 && gio set "$DESKTOP_DIR/$ICON_NAME" metadata::trusted true 2>/dev/null || true
fi

# Password only. Do not set DOMAIN — empty /d: makes FreeRDP prompt.
mkdir -p "${HOME}/.config"
cat > "${HOME}/.config/aws-windows-rdp.env" <<EOF
PASSWORD=Solong@3320
EOF
chmod 600 "${HOME}/.config/aws-windows-rdp.env"

# Refresh application database
command -v update-desktop-database >/dev/null 2>&1 \
  && update-desktop-database "$APP_DIR" 2>/dev/null || true

echo "Installed:"
echo "  $BIN_DIR/aws-windows-rdp"
echo "  $APP_DIR/$ICON_NAME"
[[ -f "$DESKTOP_DIR/$ICON_NAME" ]] && echo "  $DESKTOP_DIR/$ICON_NAME"
echo
echo "Pin to taskbar / dash:"
echo "  1) Open the app menu and search for 'AWS Windows'"
echo "  2) Right-click → Add to Favorites / Pin to taskbar"
echo "  or drag the Desktop icon to the panel"
echo
echo "Run now: aws-windows-rdp"
echo "Exit fullscreen: Right Ctrl, then Ctrl+Alt+Enter"
