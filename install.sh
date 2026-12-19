#!/usr/bin/env bash
set -euo pipefail

# Directory this script lives in, so the repo can be cloned anywhere
DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ $EUID -eq 0 ]]; then
  echo "Run as a normal user, not root (makepkg refuses to run as root)." >&2
  exit 1
fi

# Update the system and get build tools
sudo pacman -S --needed --noconfirm base-devel git go

# Install yay if it is missing
if ! command -v yay >/dev/null 2>&1; then
  BUILD_DIR="$(mktemp -d)"
  git clone https://aur.archlinux.org/yay.git "$BUILD_DIR/yay"
  (cd "$BUILD_DIR/yay" && makepkg -si --noconfirm)
  rm -rf "$BUILD_DIR"
fi

yay -S --noconfirm --needed hyprland xdg-user-dirs xdg-desktop-portal-hyprland sddm

yay -S --noconfirm --needed nodejs npm

yay -S --noconfirm --needed ttf-cascadia-mono-nerd ttf-jetbrains-mono-nerd

yay -S --noconfirm --needed nautilus quickshell kitty tmux nvim zip unzip wl-clipboard cliphist polkit-gnome hypridle

yay -S --noconfirm --needed hyprshot hyprpicker fzf zoxide eza zsh bluetui wiremix impala yt-dlp btop mpv imv capitaine-cursors papirus-icon-theme

yay -S --noconfirm --needed fastfetch bun ufw udiskie python-pipx python-pywal16 firefox syncthing tailscale

yay -S --needed --noconfirm sddm qt6-declarative qt6-5compat qt6-svg \
  qt6-multimedia qt6-multimedia-ffmpeg gst-plugins-base gst-plugins-good gst-plugins-bad gst-plugins-ugly

./make.sh -y

#curl -sSL https://raw.githubusercontent.com/TheToex/hyprconnect/main/install.sh | bash

# Login manager (takes effect on next boot)
if [[ ! -e /etc/systemd/system/display-manager.service ]]; then
  sudo systemctl enable sddm.service
else
  echo "A display manager is already enabled; leaving it unchanged."
fi

cd
mkdir -p Docs Pics Movies Music Downloads Projects
git clone https://github.com/ops-hassansaeed/themes.git
mkdir -p ~/Docs/Brain/
cd ~/Dotfiles/.obsdian ~/Docs/Brain/
yay -S --noconfirm --needed electron43
