#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

readonly REPO_URL="${IALARMOS_REPO_URL:-https://github.com/LamPPKK/iAlarmOS}"
readonly REPO_BRANCH="${IALARMOS_REPO_BRANCH:-main}"

log() {
    printf '\n=== %s ===\n' "$*"
}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

(( EUID != 0 )) || die "Run this script as your normal user, not as root."

resolve_repo_dir() {
    local self_dir=""
    if [[ -n "${BASH_SOURCE[0]:-}" && -e "${BASH_SOURCE[0]}" ]]; then
        self_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
        if [[ -f "$self_dir/install_ialarmos.sh" && -d "$self_dir/scripts" ]]; then
            printf '%s\n' "$self_dir"
            return 0
        fi
    fi

    local github_checkout="${HOME}/Documents/GitHub/iAlarmOS"
    local target_dir="${IALARMOS_DIR:-}"
    if [[ -z "$target_dir" ]]; then
        if [[ -f "$github_checkout/install_ialarmos.sh" ]]; then
            target_dir="$github_checkout"
        else
            target_dir="${HOME}/.local/share/ialarmos"
        fi
    fi

    if [[ -d "$target_dir/.git" ]]; then
        if command -v git >/dev/null 2>&1 && [[ -z "$(git -C "$target_dir" status --porcelain 2>/dev/null || true)" ]]; then
            log "Updating iAlarmOS in $target_dir"
            git -C "$target_dir" pull --ff-only origin "$REPO_BRANCH" >/dev/null 2>&1 || true
        fi
    elif [[ ! -f "$target_dir/install_ialarmos.sh" ]]; then
        mkdir -p "$(dirname "$target_dir")"
        if command -v git >/dev/null 2>&1; then
            log "Cloning iAlarmOS into $target_dir"
            git clone --depth 1 --branch "$REPO_BRANCH" "${REPO_URL}.git" "$target_dir"
        else
            command -v curl >/dev/null 2>&1 || die "Need curl or git to download iAlarmOS."
            command -v tar >/dev/null 2>&1 || die "Need tar to extract iAlarmOS archive."
            local tmp_dir
            tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/ialarmos-boot.XXXXXX")"
            trap 'rm -rf -- "$tmp_dir"' RETURN
            log "Downloading iAlarmOS archive into $target_dir"
            curl -fsSL "${REPO_URL}/archive/refs/heads/${REPO_BRANCH}.tar.gz" -o "$tmp_dir/iAlarmOS.tar.gz"
            mkdir -p "$target_dir"
            tar -xzf "$tmp_dir/iAlarmOS.tar.gz" -C "$target_dir" --strip-components=1
        fi
    fi

    [[ -f "$target_dir/install_ialarmos.sh" && -d "$target_dir/scripts" ]] || \
        die "Failed to bootstrap iAlarmOS in $target_dir"

    printf '%s\n' "$target_dir"
}

can_launch_gtk4_gui() {
    [[ -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ]] || return 1
    python3 -B - <<'PYEOF' >/dev/null 2>&1
import gi
gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Gtk, Adw  # noqa: F401
PYEOF
}

main() {
    local repo_dir
    repo_dir="$(resolve_repo_dir)"

    chmod +x "$repo_dir/install.sh" "$repo_dir/install_ialarmos.sh" "$repo_dir"/scripts/*.sh
    "$repo_dir/scripts/install_gui_app.sh"

    local first_arg="${1:-}"
    if [[ "$first_arg" == "--app-only" ]]; then
        printf '\nInstalled iAlarmOS app! Launch it from KDE Menu or run: ialarmos-app\n'
        return 0
    fi

    if (( $# > 0 )); then
        if [[ "$first_arg" == "--cli" ]]; then
            shift
        fi
        if [[ ! -t 0 ]] && (: </dev/tty) 2>/dev/null; then
            exec "$repo_dir/install_ialarmos.sh" "$@" </dev/tty
        else
            exec "$repo_dir/install_ialarmos.sh" "$@"
        fi
    fi

    if can_launch_gtk4_gui && [[ -x "$HOME/.local/bin/ialarmos-app" ]]; then
        log "Launching iAlarmOS Control Center App"
        nohup "$HOME/.local/bin/ialarmos-app" >/dev/null 2>&1 &
        printf 'iAlarmOS App opened! (You can also run `ialarmos-app` or `ialarmos` anytime.)\n'
        return 0
    fi

    if [[ ! -t 0 ]] && (: </dev/tty) 2>/dev/null; then
        exec "$repo_dir/install_ialarmos.sh" </dev/tty
    else
        exec "$repo_dir/install_ialarmos.sh"
    fi
}

main "$@"
