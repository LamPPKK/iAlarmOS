#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

GREEN='\033[1;32m'
BLUE='\033[1;34m'
YELLOW='\033[1;33m'
CYAN='\033[1;36m'
RED='\033[1;31m'
NC='\033[0m'

ok_badge()   { printf '  %b[PASS]%b %s\n' "$GREEN" "$NC" "$1"; }
warn_badge() { printf '  %b[WARN]%b %s\n' "$YELLOW" "$NC" "$1"; }
fail_badge() { printf '  %b[FAIL]%b %s\n' "$RED" "$NC" "$1"; }
info_badge() { printf '  %b[INFO]%b %s\n' "$BLUE" "$NC" "$1"; }

printf '%b======================================================================%b\n' "$CYAN" "$NC"
printf '%b   [System Doctor] iAlarmOS Diagnostics (Arch Linux ARM / Aurora)     %b\n' "$GREEN" "$NC"
printf '%b======================================================================%b\n\n' "$CYAN" "$NC"

# 1. Hardware & OS
printf '%b1. Hardware & Operating System:%b\n' "$YELLOW" "$NC"
ARCH_NAME="$(uname -m)"
KERNEL_VER="$(uname -r)"
MEM_TOTAL="$(free -h 2>/dev/null | awk '/^Mem:/ {print $2}' || true)"
ZRAM_TOTAL="$(free -h 2>/dev/null | awk '/^Swap:/ {print $2}' || true)"
ROOT_FREE="$(df -h / | awk 'NR==2 {print $4 " free (" $5 " used)"}' || true)"
BOOT_FREE="$(df -h /boot 2>/dev/null | awk 'NR==2 {print $4 " free (" $5 " used)"}' || true)"
info_badge "Arch: ${ARCH_NAME} | Kernel: ${KERNEL_VER}"
info_badge "Memory: ${MEM_TOTAL:-Unknown} RAM | Swap/ZRAM: ${ZRAM_TOTAL:-0B}"
info_badge "Disk -> /: ${ROOT_FREE:-Unknown} | /boot: ${BOOT_FREE:-Unknown}"
printf '\n'

# 2. Network, DNS-over-TLS & Cloudflare WARP
printf '%b2. DNS-over-TLS, Cloudflare WARP & Connectivity:%b\n' "$YELLOW" "$NC"
if [[ -L /etc/resolv.conf ]]; then
    ok_badge "/etc/resolv.conf symlink -> $(readlink /etc/resolv.conf)"
else
    warn_badge "/etc/resolv.conf is not a symlink"
fi

if resolvectl status 2>/dev/null | grep -q 'DNSOverTLS=opportunistic\|+DNSOverTLS'; then
    ok_badge "systemd-resolved DNS-over-TLS active"
else
    warn_badge "systemd-resolved DNS-over-TLS not detected"
fi

if command -v warp-cli >/dev/null 2>&1; then
    WARP_STATUS="$(warp-cli status 2>/dev/null | awk -F': ' '/Status update/ {print $2}' | xargs || true)"
    WARP_PROTO="$(warp-cli settings 2>/dev/null | awk -F': ' '/WARP tunnel protocol/ {print $2}' | xargs || true)"
    if [[ "$WARP_STATUS" == "Connected" ]]; then
        ok_badge "Cloudflare WARP: ${WARP_STATUS} (${WARP_PROTO:-WireGuard})"
    else
        warn_badge "Cloudflare WARP: ${WARP_STATUS:-Unknown} (${WARP_PROTO:-WireGuard})"
    fi
else
    warn_badge "Cloudflare WARP (warp-cli) not installed"
fi

STEAM_CODE="$(curl -4 -s -o /dev/null -w "%{http_code}" --max-time 6 https://store.steampowered.com || true)"
LINKEDIN_CODE="$(curl -4 -s -o /dev/null -w "%{http_code}" --max-time 6 https://www.linkedin.com || true)"
FB_CODE="$(curl -4 -s -o /dev/null -w "%{http_code}" --max-time 6 https://www.facebook.com || true)"
TRACE_WARP="$(curl -s --max-time 6 https://www.cloudflare.com/cdn-cgi/trace | awk -F= '/^warp=/{print $2}' || true)"

[[ "${STEAM_CODE:-000}" =~ ^(200|301|302)$ ]] && ok_badge "Steam Store: HTTP ${STEAM_CODE}" || fail_badge "Steam Store: HTTP ${STEAM_CODE:-000}"
[[ "${LINKEDIN_CODE:-000}" =~ ^(200|301|302|403)$ ]] && ok_badge "LinkedIn: HTTP ${LINKEDIN_CODE}" || fail_badge "LinkedIn: HTTP ${LINKEDIN_CODE:-000}"
[[ "${FB_CODE:-000}" =~ ^(200|301|302)$ ]] && ok_badge "Facebook (Direct): HTTP ${FB_CODE}" || fail_badge "Facebook (Direct): HTTP ${FB_CODE:-000}"
[[ "${TRACE_WARP:-off}" == "on" ]] && ok_badge "Cloudflare Trace: warp=on" || warn_badge "Cloudflare Trace: warp=${TRACE_WARP:-unknown}"
printf '\n'

# 3. Vietnamese Input (Fcitx5 + Unikey)
printf '%b3. Vietnamese Input (Fcitx5 + Unikey):%b\n' "$YELLOW" "$NC"
if command -v fcitx5 >/dev/null 2>&1 && pacman -Q fcitx5-unikey >/dev/null 2>&1; then
    ok_badge "Fcitx5 + fcitx5-unikey installed"
else
    warn_badge "Fcitx5 or fcitx5-unikey missing"
fi
printf '\n'

# 4. macOS Keyboard (Toshy)
printf '%b4. macOS Keyboard (Toshy & KDE Plasma 6 Wayland):%b\n' "$YELLOW" "$NC"
if id -nG "$USER" | tr ' ' '\n' | grep -qx input; then
    ok_badge "User $USER is in active 'input' group"
elif getent group input | grep -q "\b$USER\b"; then
    warn_badge "User $USER is in /etc/group 'input' (reboot/re-login needed for active session)"
else
    warn_badge "User $USER is NOT in 'input' group"
fi

for svc in toshy-config.service toshy-session-monitor.service toshy-kwin-dbus.service; do
    if systemctl --user is-active --quiet "$svc" 2>/dev/null; then
        ok_badge "${svc}: active"
    else
        warn_badge "${svc}: inactive"
    fi
done

for kwin_dir in toshy-dbus-notifyactivewindow applicationswitcher; do
    if [[ -d "$HOME/.local/share/kwin/scripts/$kwin_dir" ]]; then
        ok_badge "KWin script installed: $kwin_dir"
    else
        warn_badge "KWin script missing: $kwin_dir"
    fi
done
printf '\n'

# 5. Restart to macOS (aurora-bless & KDE Plasma Logout)
printf '%b5. Restart to macOS (aurora-bless & KDE Plasma Logout):%b\n' "$YELLOW" "$NC"
if command -v aurora-bless >/dev/null 2>&1; then
    ok_badge "aurora-bless installed ($(command -v aurora-bless))"
else
    warn_badge "aurora-bless missing"
fi
if [[ -x /usr/local/bin/reboot-to-macos ]]; then
    ok_badge "Helper script installed: /usr/local/bin/reboot-to-macos"
else
    warn_badge "Helper script missing: /usr/local/bin/reboot-to-macos"
fi
if [[ -f "$HOME/.local/share/applications/reboot-macos.desktop" ]]; then
    ok_badge "Desktop shortcut installed: reboot-macos.desktop"
else
    warn_badge "Desktop shortcut missing: ~/.local/share/applications/reboot-macos.desktop"
fi
if [[ -f /etc/pacman.d/hooks/99-plasma-macos-reboot.hook ]]; then
    ok_badge "Pacman hook installed: 99-plasma-macos-reboot.hook"
else
    warn_badge "Pacman hook missing: /etc/pacman.d/hooks/99-plasma-macos-reboot.hook"
fi
if grep -q 'rebootMacosButton' /usr/share/plasma/shells/org.kde.plasma.desktop/contents/logout/LogoutControls.qml 2>/dev/null; then
    ok_badge "KDE Plasma Logout screen patched with Restart to macOS"
else
    warn_badge "KDE Plasma Logout screen not patched (rebootMacosButton missing)"
fi
if sudo -n -l 2>/dev/null | grep -Fq '/usr/bin/aurora-bless --next --set-boot-macos --yes'; then
    ok_badge "Passwordless sudoers rule active for aurora-bless"
else
    warn_badge "Passwordless sudoers rule missing for aurora-bless"
fi
printf '\n'

# 6. Key Apps & Packages
printf '%b6. Key Applications:%b\n' "$YELLOW" "$NC"
for pkg in git steam aurora-steam-native cloudflare-warp-bin; do
    if pacman -Q "$pkg" >/dev/null 2>&1; then
        ok_badge "pacman: $pkg ($(pacman -Q "$pkg" | awk '{print $2}'))"
    else
        warn_badge "pacman missing: $pkg"
    fi
done
if command -v flatpak >/dev/null 2>&1; then
    FLATPAK_COUNT="$(flatpak list --app 2>/dev/null | wc -l || echo 0)"
    info_badge "Flatpak apps installed: ${FLATPAK_COUNT}"
fi

printf '\n%b======================================================================%b\n' "$CYAN" "$NC"
printf '%b   iAlarmOS System Doctor check completed!                            %b\n' "$GREEN" "$NC"
printf '%b======================================================================%b\n' "$CYAN" "$NC"
