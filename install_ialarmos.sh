#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR

log() {
    printf '\n=== %s ===\n' "$*"
}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

show_usage() {
    cat <<'EOF'
Usage: install_ialarmos.sh [OPTION]

Options:
  --all          Restore full setup (Network + Unikey + Mac Keys + macOS Reboot + SteamacOS + Apps + GUI App + Doctor)
  --network      Configure systemd-resolved DoT & Cloudflare WARP (ARM64)
  --unikey       Install & restore Fcitx5 + Unikey configs
  --mac-keys     Install Toshy for macOS Command shortcuts on KDE Wayland
  --macos-reboot Install Restart to macOS shortcut, KDE Plasma logout button & hook
  --steamacos    Build & install SteamacOS Game Mode (KWin + Gamescope + Steam ARM64)
  --apps         Install core pacman & Flatpak apps (supports --brave, --antigravity)
  --update       Update system packages (pacman -Syu) and Flatpaks
  --backup       Re-snapshot live system/user configs and package lists into configs/
  --doctor       Run read-only diagnostics for Arch Linux ARM / Aurora
  --install-app  Install the iAlarmOS GTK4/Adwaita desktop app & CLI launchers
  --gui          Install (if needed) and launch the iAlarmOS Control Center app
  -h, --help     Show this help message
EOF
}

run_helper() {
    local helper="$SCRIPT_DIR/scripts/$1"
    shift || true
    [[ -x "$helper" ]] || die "Missing executable helper: $helper"
    "$helper" "$@"
}

launch_gui() {
    local app_bin="$HOME/.local/bin/ialarmos-app"
    if [[ ! -x "$app_bin" ]]; then
        run_helper "install_gui_app.sh"
    fi
    exec "$app_bin" "$@"
}

show_menu() {
    clear 2>/dev/null || true
    cat <<'EOF'
===================================================================
   iAlarmOS – Arch Linux ARM (Aurora / MacBook) Config & Restore
===================================================================
  [1] Network: DNS-over-TLS & Cloudflare WARP (ARM64 + Meta Split-Tunnel)
  [2] Vietnamese Input: Fcitx5 + Unikey (Telex / KDE Wayland)
  [3] macOS Keyboard: Toshy + KWin Scripts (Cmd+C/V/Tab/Space)
  [4] SteamacOS Game Mode (KWin + Gamescope + Steam ARM64)
  [5] Core & Flatpak Apps (git, aurora/steam, firefox, GitHub Desktop, VLC...)
  [6] Full Restore (All of 1..5 + Desktop App + Doctor)
  [7] System Update (pacman -Syu + Flatpak)
  [8] Backup Live Configs & Package Lists into Repo (configs/)
  [9] System Doctor (Read-only Health & Connectivity Check)
  [M] Restart to macOS Shortcut (aurora-bless + KDE Logout Button + Hook)
  [A] Open iAlarmOS GUI Control Center App
  [0] Exit
===================================================================
EOF
    printf 'Please enter your choice [0-9/M/A]: '
}

dispatch_action() {
    local action="${1:-}"
    shift || true
    case "$action" in
        --network|-1)
            run_helper "setup_warp_dot.sh"
            ;;
        --unikey|-2)
            run_helper "setup_unikey.sh"
            ;;
        --mac-keys|-3)
            run_helper "setup_mac_keyboard.sh"
            ;;
        --macos-reboot|-m|-M)
            run_helper "setup_macos_reboot.sh"
            ;;
        --steamacos|-4)
            run_helper "setup_steamacos.sh"
            ;;
        --apps|-5)
            run_helper "setup_apps.sh" "$@"
            ;;
        --all|-6)
            run_helper "setup_warp_dot.sh"
            run_helper "setup_unikey.sh"
            run_helper "setup_mac_keyboard.sh"
            run_helper "setup_macos_reboot.sh"
            run_helper "setup_steamacos.sh"
            run_helper "setup_apps.sh" "$@"
            run_helper "install_gui_app.sh"
            run_helper "system_doctor.sh"
            ;;
        --update|-7)
            run_helper "update_system.sh"
            ;;
        --backup|-8)
            run_helper "backup_configs.sh"
            ;;
        --doctor|--status|-9)
            run_helper "system_doctor.sh"
            ;;
        --install-app)
            run_helper "install_gui_app.sh"
            ;;
        --gui|-a|-A)
            launch_gui "$@"
            ;;
        --help|-h)
            show_usage
            exit 0
            ;;
        *)
            printf 'Unknown option: %s\n' "$action" >&2
            show_usage
            exit 1
            ;;
    esac
}

main() {
    local action="${1:-}"

    if [[ "$action" == "--help" || "$action" == "-h" ]]; then
        show_usage
        exit 0
    fi

    (( EUID != 0 )) || die "Run this script as your normal user, not as root."

    if (( $# > 0 )); then
        dispatch_action "$@"
        return 0
    fi

    local choice
    while true; do
        show_menu
        IFS= read -r choice || break
        case "$choice" in
            1) dispatch_action "--network" ;;
            2) dispatch_action "--unikey" ;;
            3) dispatch_action "--mac-keys" ;;
            4) dispatch_action "--steamacos" ;;
            5) dispatch_action "--apps" ;;
            6) dispatch_action "--all" ;;
            7) dispatch_action "--update" ;;
            8) dispatch_action "--backup" ;;
            9) dispatch_action "--doctor" ;;
            m|M) dispatch_action "--macos-reboot" ;;
            a|A) dispatch_action "--gui" ;;
            0|q|Q)
                printf '\nExiting.\n'
                break
                ;;
            *)
                printf '\nInvalid choice: %s\n' "$choice" >&2
                sleep 1
                continue
                ;;
        esac

        if [[ -t 0 ]]; then
            printf '\nFinished. Press Enter to return to menu...'
            IFS= read -r || true
        fi
    done
}

main "$@"
