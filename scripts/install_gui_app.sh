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
[[ -f "$REPO_DIR/app/ialarmos_app.py" ]] || die "Missing app file: $REPO_DIR/app/ialarmos_app.py"
[[ -f "$REPO_DIR/app/ialarmos.svg" ]] || die "Missing icon file: $REPO_DIR/app/ialarmos.svg"

bin_dir="$HOME/.local/bin"
apps_dir="$HOME/.local/share/applications"
icons_dir="$HOME/.local/share/icons/hicolor/scalable/apps"

mkdir -p "$bin_dir" "$apps_dir" "$icons_dir"

log "Installing iAlarmOS launchers in $bin_dir"
cat <<EOF > "$bin_dir/ialarmos-app"
#!/usr/bin/env bash
exec python3 -B "$REPO_DIR/app/ialarmos_app.py" "\$@"
EOF
chmod +x "$bin_dir/ialarmos-app"

cat <<EOF > "$bin_dir/ialarmos"
#!/usr/bin/env bash
exec "$REPO_DIR/install_ialarmos.sh" "\$@"
EOF
chmod +x "$bin_dir/ialarmos"

log "Installing desktop icon and entry"
install -Dm0644 "$REPO_DIR/app/ialarmos.svg" "$icons_dir/ialarmos.svg"

cat <<EOF > "$apps_dir/ialarmos.desktop"
[Desktop Entry]
Name=iAlarmOS
GenericName=Arch Linux ARM Control Center
Comment=Post-install toolbox and control center for Arch Linux ARM (Aurora / MacBook)
Exec=$bin_dir/ialarmos-app
Icon=ialarmos
Terminal=false
Type=Application
Categories=System;Settings;Utility;
StartupNotify=true
StartupWMClass=io.github.lamppkk.ialarmos
EOF
chmod +x "$apps_dir/ialarmos.desktop"

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$apps_dir" 2>/dev/null || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" 2>/dev/null || true
fi

log "iAlarmOS App installed successfully (launch with 'ialarmos-app' or from KDE Application Menu)"
