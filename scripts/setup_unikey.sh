#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
readonly SCRIPT_DIR REPO_DIR

log() {
    printf '\n=== %s ===\n' "$*"
}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

(( EUID != 0 )) || die "Run this script as your normal user, not as root."

log "Installing Fcitx5 & Unikey packages"
sudo pacman -S --needed --noconfirm \
    fcitx5 \
    fcitx5-configtool \
    fcitx5-gtk \
    fcitx5-qt \
    fcitx5-unikey

log "Restoring Fcitx5 & Unikey configuration files"
local_cfg="$REPO_DIR/configs/fcitx5"
install -Dm0644 "$local_cfg/config" "$HOME/.config/fcitx5/config"
install -Dm0600 "$local_cfg/profile" "$HOME/.config/fcitx5/profile"
install -Dm0600 "$local_cfg/unikey.conf" "$HOME/.config/fcitx5/conf/unikey.conf"
install -Dm0644 "$local_cfg/environment.d/fcitx5.conf" "$HOME/.config/environment.d/fcitx5.conf"
install -Dm0644 "$local_cfg/autostart/org.fcitx.Fcitx5.desktop" "$HOME/.config/autostart/org.fcitx.Fcitx5.desktop"

if command -v kwriteconfig6 >/dev/null 2>&1; then
    kwriteconfig6 --file kwinrc --group Wayland --key InputMethod /usr/share/applications/org.fcitx.Fcitx5.desktop || true
    # Disable KDE's XKB layout switcher shortcuts so Toshy/Fcitx5 Ctrl+Space works without conflict
    kwriteconfig6 --file kglobalshortcutsrc --group "KDE Keyboard Layout Switcher" --key "Switch to Last-Used Keyboard Layout" "none,Meta+Alt+L,Switch to Last-Used Keyboard Layout" || true
    kwriteconfig6 --file kglobalshortcutsrc --group "KDE Keyboard Layout Switcher" --key "Switch to Next Keyboard Layout" "none,Meta+Alt+K,Switch to Next Keyboard Layout" || true
fi

if [[ -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ]]; then
    if pgrep -x fcitx5 >/dev/null 2>&1; then
        fcitx5-remote -r >/dev/null 2>&1 || true
    fi
fi

log "Fcitx5 & Unikey setup completed"
