#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

log() {
    printf '\n=== %s ===\n' "$*"
}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

(( EUID != 0 )) || die "Run this script as your normal user, not as root."

log "Updating system packages (pacman -Syu)"
sudo pacman -Syu --noconfirm --disable-download-timeout

if command -v flatpak >/dev/null 2>&1; then
    log "Updating system Flatpaks"
    sudo flatpak update -y --system || true
    log "Updating user Flatpaks"
    flatpak update -y --user || true
fi

log "System update completed"
