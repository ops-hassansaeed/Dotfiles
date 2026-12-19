#!/usr/bin/env bash
# install.sh: SDDM autologin into Hyprland and removal of Pixie sync leftovers.
#
# Run as your normal user (NOT with sudo). The script calls sudo itself
# where root is needed, and systemctl --user must run as you.
#
#   ./install.sh          # asks for confirmation
#   ./install.sh -y       # no prompt
#
# Override the session name if needed:  SESSION=hyprland ./install.sh
#
# Autologin with an unencrypted disk means anyone with the disk can read your
# files. Only use this if your disk is LUKS-encrypted or you accept that risk.

set -euo pipefail

SESSION="${SESSION:-hyprland}"
ASSUME_YES=0
[ "${1:-}" = "-y" ] && ASSUME_YES=1

AUTOLOGIN_CONF="/etc/sddm.conf.d/autologin.conf"
SESSION_FILE="/usr/share/wayland-sessions/${SESSION}.desktop"

PIXIE_THEME_DIR="/usr/share/sddm/themes/pixie"
PIXIE_THEME_CONF="/etc/sddm.conf.d/theme.conf"
PIXIE_BIN="$HOME/.local/bin/pixie-sync"
PIXIE_UNIT_PATH="$HOME/.config/systemd/user/pixie-sync.path"
PIXIE_UNIT_SERVICE="$HOME/.config/systemd/user/pixie-sync.service"

TARGET_USER="$(id -un)"

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
die() {
  printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1
}

# ---------- preflight ----------

if [ "$(id -u)" -eq 0 ]; then
  die "Run this as your normal user, not root. It calls sudo where needed."
fi

command -v sudo >/dev/null 2>&1 || die "sudo is required."

if [ ! -f "$SESSION_FILE" ]; then
  warn "Session file not found: $SESSION_FILE"
  warn "Available sessions:"
  ls /usr/share/wayland-sessions/ 2>/dev/null | sed 's/^/    /' >&2 || true
  die "Set SESSION to the right name (without .desktop) and re-run."
fi

if ! command -v sddm >/dev/null 2>&1; then
  warn "sddm binary not found. Autologin config will be written but has no effect until SDDM is installed."
fi

# ---------- confirm ----------

cat <<EOF
This will:
  1. Remove Pixie sync leftovers (user units, ~/.local/bin/pixie-sync,
     $PIXIE_THEME_DIR, $PIXIE_THEME_CONF).
  2. Write $AUTOLOGIN_CONF with:
       User=$TARGET_USER
       Session=$SESSION
     (any existing file is backed up next to it first).
EOF

if [ "$ASSUME_YES" -ne 1 ]; then
  [ -t 0 ] || die "No terminal for confirmation. Re-run with -y."
  read -r -p "Continue? [y/N] " answer
  case "$answer" in
  y | Y | yes | YES) ;;
  *)
    echo "Aborted."; exit 0
    ;;
  esac
fi

# ---------- 1. undo Pixie ----------

info "Removing Pixie sync leftovers"

systemctl --user disable --now pixie-sync.path 2>/dev/null || true
systemctl --user stop pixie-sync.service 2>/dev/null || true

rm -f "$PIXIE_UNIT_PATH" "$PIXIE_UNIT_SERVICE" "$PIXIE_BIN"
systemctl --user daemon-reload 2>/dev/null || true

if [ -d "$PIXIE_THEME_DIR" ]; then
  sudo rm -rf "$PIXIE_THEME_DIR"
  echo "    removed $PIXIE_THEME_DIR"
fi

if [ -f "$PIXIE_THEME_CONF" ]; then
  sudo rm -f "$PIXIE_THEME_CONF"
  echo "    removed $PIXIE_THEME_CONF"
fi

# ---------- 2. SDDM autologin ----------

info "Writing SDDM autologin config"

sudo install -d -m 755 /etc/sddm.conf.d

if [ -f "$AUTOLOGIN_CONF" ]; then
  backup="$AUTOLOGIN_CONF.bak.$(date +%Y%m%d%H%M%S)"
  sudo cp -a "$AUTOLOGIN_CONF" "$backup"
  echo "    backed up existing file to $backup"
fi

sudo tee "$AUTOLOGIN_CONF" >/dev/null <<EOF
[Autologin]
User=$TARGET_USER
Session=$SESSION
EOF
sudo chmod 644 "$AUTOLOGIN_CONF"
echo "    wrote $AUTOLOGIN_CONF"

# ---------- done ----------

info "Done."
cat <<EOF

Not handled by this script (needs your files):
  Add the lock-on-login line to autostart.lua, right after qs starts:

      sh -c 'until qs ipc call lock lock; do sleep 0.2; done'

  Paste autostart.lua and Lock.qml and it can be written as an exact edit.

Test before rebooting:
  - Keep a spare TTY available (Ctrl+Alt+F3) in case the lock fails.
  - Reboot and confirm you land in Hyprland with the lock engaged.
EOF
