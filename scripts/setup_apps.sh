#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
readonly SCRIPT_DIR REPO_DIR

install_brave=0
install_antigravity=0

log() {
    printf '\n=== %s ===\n' "$*"
}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

while (( $# > 0 )); do
    case "$1" in
        --brave) install_brave=1 ;;
        --antigravity) install_antigravity=1 ;;
        *) die "Unknown option for setup_apps.sh: $1" ;;
    esac
    shift
done

(( EUID != 0 )) || die "Run this script as your normal user, not as root."

log "Installing core pacman apps (git, aurora/steam, firefox, dolphin, konsole)"
sudo pacman -S --needed --noconfirm \
    git \
    aurora/steam \
    firefox \
    dolphin \
    konsole

flatpak_list="$REPO_DIR/configs/packages/flatpak-apps.txt"
if [[ -f "$flatpak_list" ]] && command -v flatpak >/dev/null 2>&1; then
    log "Installing Flatpak apps from configs/packages/flatpak-apps.txt"
    sudo flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    while IFS= read -r app_id; do
        [[ -n "$app_id" ]] || continue
        sudo flatpak install -y --system flathub "$app_id"
    done < "$flatpak_list"
fi

if (( install_brave )); then
    log "Installing Brave Browser (origin)"
    if ! command -v brave-origin >/dev/null 2>&1 && ! command -v brave >/dev/null 2>&1; then
        curl -fsS https://dl.brave.com/install.sh | FLAVOR=origin sh
    else
        printf 'Brave is already installed.\n'
    fi
fi

if (( install_antigravity )); then
    log "Installing Google Antigravity CLI"
    if ! command -v agy >/dev/null 2>&1; then
        curl -fsSL https://antigravity.google/cli/install.sh | bash
    else
        printf 'Antigravity CLI (agy) is already installed.\n'
    fi
fi

printf '\nOptional extras not auto-installed by default:\n'
printf '  --brave        Install Brave Origin (brave-origin-bin)\n'
printf '  --antigravity  Install Google Antigravity CLI\n'
log "Application setup completed"
