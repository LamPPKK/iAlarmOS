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

local_repo="${STEAMACOS_DIR:-$HOME/Documents/GitHub/steamacOS}"
if [[ -x "$local_repo/build.sh" ]]; then
    log "Building and installing steamacOS from $local_repo"
    "$local_repo/build.sh"
    exit 0
fi

command -v git >/dev/null 2>&1 || sudo pacman -S --needed --noconfirm git
temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/ialarmos-steamacos.XXXXXX")"
log "Cloning https://github.com/LamPPKK/steamacOS.git"
git clone --depth 1 https://github.com/LamPPKK/steamacOS.git "$temp_dir/steamacOS"

chmod +x "$temp_dir/steamacOS/build.sh"
"$temp_dir/steamacOS/build.sh"
log "SteamacOS Game Mode setup completed"
