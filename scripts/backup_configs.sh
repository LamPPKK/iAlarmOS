#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
readonly SCRIPT_DIR REPO_DIR

log() {
    printf '\n=== %s ===\n' "$*"
}

copy_if_exists() {
    local src=$1
    local dst=$2
    local mode=$3
    if [[ -f "$src" ]]; then
        install -Dm"$mode" "$src" "$dst"
        printf '  [OK] %s -> %s\n' "$src" "${dst#"$REPO_DIR/"}"
    else
        printf '  [SKIP] Missing: %s\n' "$src"
    fi
}

log "Backing up live configs into $REPO_DIR/configs"

copy_if_exists "$HOME/.config/fcitx5/config" "$REPO_DIR/configs/fcitx5/config" 0644
copy_if_exists "$HOME/.config/fcitx5/profile" "$REPO_DIR/configs/fcitx5/profile" 0600
copy_if_exists "$HOME/.config/fcitx5/conf/unikey.conf" "$REPO_DIR/configs/fcitx5/unikey.conf" 0600
copy_if_exists "$HOME/.config/environment.d/fcitx5.conf" "$REPO_DIR/configs/fcitx5/environment.d/fcitx5.conf" 0644
copy_if_exists "$HOME/.config/autostart/org.fcitx.Fcitx5.desktop" "$REPO_DIR/configs/fcitx5/autostart/org.fcitx.Fcitx5.desktop" 0644

copy_if_exists "/etc/systemd/resolved.conf.d/dns_servers.conf" "$REPO_DIR/configs/network/dns_servers.conf" 0644
copy_if_exists "/etc/resolv.conf.fallback" "$REPO_DIR/configs/network/resolv.conf.fallback" 0644

copy_if_exists "/etc/udev/rules.d/70-toshy-keymapper-input.rules" "$REPO_DIR/configs/keyboard/70-toshy-keymapper-input.rules" 0644
copy_if_exists "/etc/libinput/local-overrides.quirks" "$REPO_DIR/configs/keyboard/local-overrides.quirks" 0644
copy_if_exists "/etc/modules-load.d/uinput.conf" "$REPO_DIR/configs/keyboard/uinput.conf" 0644

mkdir -p "$REPO_DIR/configs/packages"
pacman -Qqen | LC_ALL=C sort > "$REPO_DIR/configs/packages/pacman-explicit.txt"
pacman -Qqm | LC_ALL=C sort > "$REPO_DIR/configs/packages/pacman-foreign.txt"
if command -v flatpak >/dev/null 2>&1; then
    flatpak list --app --columns=application | LC_ALL=C sort > "$REPO_DIR/configs/packages/flatpak-apps.txt"
fi
printf '  [OK] Updated configs/packages/*.txt\n'

log "Repository status"
git -C "$REPO_DIR" status -s
