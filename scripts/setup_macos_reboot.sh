#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
readonly SCRIPT_DIR REPO_DIR

tmp_sudoers=""

log() {
    printf '\n=== %s ===\n' "$*"
}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

cleanup() {
    if [[ -n "$tmp_sudoers" && -f "$tmp_sudoers" ]]; then
        rm -f -- "$tmp_sudoers"
    fi
}

trap cleanup EXIT

(( EUID != 0 )) || die "Run this script as your normal user, not as root."

payload_dir="$REPO_DIR/configs/macos-reboot"
required_files=(
    "reboot-to-macos"
    "patch-plasma-macos-logout.py"
    "99-plasma-macos-reboot.hook"
    "reboot-macos.desktop"
)
for fname in "${required_files[@]}"; do
    [[ -f "$payload_dir/$fname" ]] || die "Missing payload file: $payload_dir/$fname"
done

if ! command -v aurora-bless >/dev/null 2>&1; then
    log "Installing aurora-bless"
    sudo pacman -S --needed --noconfirm aurora-bless
fi

log "Installing Restart to macOS scripts and pacman hook"
sudo install -Dm0755 "$payload_dir/reboot-to-macos" /usr/local/bin/reboot-to-macos
sudo install -Dm0755 "$payload_dir/patch-plasma-macos-logout.py" /usr/local/bin/patch-plasma-macos-logout.py
sudo install -Dm0644 "$payload_dir/99-plasma-macos-reboot.hook" /etc/pacman.d/hooks/99-plasma-macos-reboot.hook

log "Configuring passwordless sudoers rule for aurora-bless"
target_user="${USER:-$(id -un)}"
[[ "$target_user" =~ ^[a-z_][a-z0-9_-]*[$]?$ ]] || die "Invalid username: $target_user"

tmp_sudoers="$(mktemp "${TMPDIR:-/tmp}/ialarmos-sudoers.XXXXXX")"
printf '%s ALL=(root) NOPASSWD: /usr/bin/aurora-bless --next --set-boot-macos --yes\n' "$target_user" > "$tmp_sudoers"
sudo visudo -cf "$tmp_sudoers"
sudo install -Dm0440 -o root -g root "$tmp_sudoers" /etc/sudoers.d/90-aurora-bless-macos

log "Installing Restart to macOS desktop shortcut"
apps_dir="$HOME/.local/share/applications"
install -Dm0644 "$payload_dir/reboot-macos.desktop" "$apps_dir/reboot-macos.desktop"
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$apps_dir" 2>/dev/null || true
fi

logout_qml="/usr/share/plasma/shells/org.kde.plasma.desktop/contents/logout/LogoutControls.qml"
if [[ -f "$logout_qml" ]]; then
    log "Applying KDE Plasma Logout button patch"
    sudo /usr/local/bin/patch-plasma-macos-logout.py
else
    log "Notice: $logout_qml not found; pacman hook will apply patch once KDE Plasma is installed"
fi

log "Restart to macOS shortcut setup completed"
