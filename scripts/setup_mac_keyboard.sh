#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

temp_dir=""

log() {
    printf '\n=== %s ===\n' "$*"
}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

cleanup() {
    if [[ -n "$temp_dir" && -d "$temp_dir" ]]; then
        rm -rf -- "$temp_dir"
    fi
}

trap cleanup EXIT

(( EUID != 0 )) || die "Run this script as your normal user, not as root."

log "Installing Toshy dependencies for Arch Linux ARM"
sudo pacman -S --needed --noconfirm \
    cairo dbus evtest gcc git gobject-introspection libappindicator \
    libinput-tools libnotify libxkbcommon pkgconf python python-dbus \
    python-pip systemd tk wayland wayland-protocols zenity

temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/ialarmos-toshy.XXXXXX")"
log "Cloning Toshy into temporary directory"
git clone --depth 1 https://github.com/RedBearAK/toshy.git "$temp_dir/toshy"

log "Running Toshy installer"
(
    cd "$temp_dir/toshy"
    ./setup_toshy.py install
)

log "Toshy macOS keyboard setup completed (reboot/re-login recommended if group permissions changed)"
