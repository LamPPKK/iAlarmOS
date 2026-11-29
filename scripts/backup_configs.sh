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

copy_if_exists "$HOME/.config/kwinrc" "$REPO_DIR/configs/kde/kwinrc" 0644
copy_if_exists "$HOME/.config/kglobalshortcutsrc" "$REPO_DIR/configs/kde/kglobalshortcutsrc" 0644
copy_if_exists "$HOME/.bashrc" "$REPO_DIR/configs/shell/.bashrc" 0644

copy_if_exists "/usr/local/bin/reboot-to-macos" "$REPO_DIR/configs/macos-reboot/reboot-to-macos" 0755
copy_if_exists "/usr/local/bin/patch-plasma-macos-logout.py" "$REPO_DIR/configs/macos-reboot/patch-plasma-macos-logout.py" 0755
copy_if_exists "/etc/pacman.d/hooks/99-plasma-macos-reboot.hook" "$REPO_DIR/configs/macos-reboot/99-plasma-macos-reboot.hook" 0644
copy_if_exists "$HOME/.local/share/applications/reboot-macos.desktop" "$REPO_DIR/configs/macos-reboot/reboot-macos.desktop" 0644

toshy_db="$HOME/.config/toshy/toshy_user_preferences.sqlite"
if [[ -f "$toshy_db" ]] && command -v python3 >/dev/null 2>&1; then
    mkdir -p "$REPO_DIR/configs/toshy"
    python3 - "$toshy_db" "$REPO_DIR/configs/toshy/preferences.json" <<'PYEOF'
import json
import sqlite3
import sys

db_path, out_path = sys.argv[1], sys.argv[2]
with sqlite3.connect(db_path) as con:
    rows = con.execute("SELECT name, value FROM config_preferences ORDER BY name").fetchall()
data = {name: value for name, value in rows}
with open(out_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write("\n")
PYEOF
    printf '  [OK] %s -> configs/toshy/preferences.json\n' "$toshy_db"
fi

mkdir -p "$REPO_DIR/configs/packages"
pacman -Qqen | LC_ALL=C sort > "$REPO_DIR/configs/packages/pacman-explicit.txt"
pacman -Qqm | LC_ALL=C sort > "$REPO_DIR/configs/packages/pacman-foreign.txt"
if command -v flatpak >/dev/null 2>&1; then
    flatpak list --app --columns=application | LC_ALL=C sort > "$REPO_DIR/configs/packages/flatpak-apps.txt"
fi
printf '  [OK] Updated configs/packages/*.txt\n'

log "Repository status"
git -C "$REPO_DIR" status -s
