#!/usr/bin/env bash
# Update all Remmina RDP profiles under ~/.local/share/remmina/
# for Brazilian ABNT2 + reliable modifier keys (Ctrl/Shift).
#
# Usage:
#   bash update-remmina-abnt2.sh
#   bash update-remmina-abnt2.sh --dry-run
#   bash update-remmina-abnt2.sh /path/to/other/remmina/dir
set -euo pipefail

DRY_RUN=0
DIR="${HOME}/.local/share/remmina"

for arg in "$@"; do
  case "$arg" in
    --dry-run|-n) DRY_RUN=1 ;;
    -h|--help)
      sed -n '2,12p' "$0"
      exit 0
      ;;
    *)
      DIR="$arg"
      ;;
  esac
done

if [[ ! -d "$DIR" ]]; then
  echo "Directory not found: $DIR" >&2
  exit 1
fi

# Close Remmina first so it does not overwrite files on exit.
if pgrep -x remmina >/dev/null 2>&1; then
  echo "Warning: Remmina is running. Quit Remmina, then run this script again." >&2
  echo "Continuing anyway in 2s..." >&2
  sleep 2
fi

# Match working xfreerdp: /kbd:layout:0x00010416 +grab-keyboard
# Remmina drops Shift in pure scancode mode → use client keymap (local @).
# Avoid rdp_map_hardware_keycode (crashes some Remmina builds).
SETTINGS=(
  "rdp_use_client_keymap=1"
  "rdp_keyboard_layout=0x00010416"
  "keyboardhook=1"
  "keyboard_grab=1"
  "rdp_kbd_remap="
  "security=negotiate"
  "tls-seclevel=0"
  "cert_ignore=1"
  "ignore-tls-errors=1"
)

set_kv() {
  local file="$1" key="$2" value="$3" line
  line="${key}=${value}"
  if grep -q "^${key}=" "$file"; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "  would set ${line}"
    else
      # portable in-place edit
      local tmp
      tmp="$(mktemp)"
      awk -v k="$key" -v v="$value" '
        BEGIN { done=0 }
        index($0, k "=") == 1 {
          print k "=" v
          done=1
          next
        }
        { print }
        END { if (!done) print k "=" v }
      ' "$file" > "$tmp"
      mv "$tmp" "$file"
    fi
  else
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "  would append ${line}"
    else
      printf '%s\n' "$line" >> "$file"
    fi
  fi
}

shopt -s nullglob
files=("$DIR"/*.remmina)
if [[ ${#files[@]} -eq 0 ]]; then
  echo "No .remmina files in $DIR"
  exit 0
fi

updated=0
skipped=0

for f in "${files[@]}"; do
  name="$(basename "$f")"
  if ! grep -q '^protocol=RDP$' "$f" 2>/dev/null; then
    echo "skip (not RDP): $name"
    skipped=$((skipped + 1))
    continue
  fi

  echo "update: $name"
  # backup once per run
  if [[ "$DRY_RUN" -eq 0 ]]; then
    cp -n "$f" "${f}.bak" 2>/dev/null || cp "$f" "${f}.bak.$(date +%Y%m%d%H%M%S)"
  fi

  for pair in "${SETTINGS[@]}"; do
    key="${pair%%=*}"
    value="${pair#*=}"
    set_kv "$f" "$key" "$value"
  done
  # Drop crashy key if an older run added it
  if [[ "$DRY_RUN" -eq 0 ]]; then
    grep -v '^rdp_map_hardware_keycode=' "$f" > "${f}.tmp" && mv "${f}.tmp" "$f"
  fi
  updated=$((updated + 1))
done

# Also patch remmina.pref defaults when present
PREF="${HOME}/.config/remmina/remmina.pref"
if [[ -f "$PREF" ]]; then
  echo "update prefs: $PREF"
  if [[ "$DRY_RUN" -eq 0 ]]; then
    cp -n "$PREF" "${PREF}.bak" 2>/dev/null || true
  fi
  # hostkey / grab = Right Super (avoid eating Ctrl)
  for pair in \
    "rdp_use_client_keymap=true" \
    "rdp_keyboard_layout=0x00010416" \
    "keyboardhook=1" \
    "keyboard_grab=1" \
    "hostkey=65516" \
    "shortcutkey_grab=65516" \
    "grab_color_switch=true"
  do
    key="${pair%%=*}"
    value="${pair#*=}"
    set_kv "$PREF" "$key" "$value"
  done
  if [[ "$DRY_RUN" -eq 0 ]]; then
    grep -v '^rdp_map_hardware_keycode=' "$PREF" > "${PREF}.tmp" && mv "${PREF}.tmp" "$PREF"
  fi
fi

echo
echo "Done. RDP profiles updated: ${updated}; skipped: ${skipped}"
if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "(dry-run only — no files changed)"
else
  echo "Backups: *.remmina.bak next to each profile"
  echo "Reopen Remmina and reconnect."
fi
