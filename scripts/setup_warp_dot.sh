#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
readonly SCRIPT_DIR REPO_DIR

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

install_warp_arm64_if_missing() {
    if command -v warp-cli >/dev/null 2>&1; then
        printf 'warp-cli is already installed.\n'
        return 0
    fi

    local pkgbuild_dir="$REPO_DIR/pkgbuilds/cloudflare-warp-bin-arm64"
    [[ -f "$pkgbuild_dir/PKGBUILD" ]] || die "Missing PKGBUILD: $pkgbuild_dir/PKGBUILD"

    log "Installing Cloudflare WARP build and runtime dependencies"
    sudo pacman -S --needed --noconfirm \
        fakeroot chrpath debugedit \
        at-spi2-core ayatana-ido cairo curl dbus fontconfig gdk-pixbuf2 \
        glib2 glibc gtk3 harfbuzz hicolor-icon-theme libayatana-appindicator \
        libayatana-indicator libdbusmenu-glib libepoxy libgcc libpcap \
        libsoup3 libstdc++ nftables nspr nss pango tpm2-tss webkit2gtk-4.1 zlib

    temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/ialarmos-warp.XXXXXX")"
    cp -a "$pkgbuild_dir" "$temp_dir/cloudflare-warp-bin"

    log "Building cloudflare-warp-bin (aarch64)"
    (
        cd "$temp_dir/cloudflare-warp-bin"
        makepkg -f --noconfirm
    )

    log "Installing built cloudflare-warp-bin package"
    sudo pacman -U --noconfirm "$temp_dir"/cloudflare-warp-bin/cloudflare-warp-bin-*.pkg.tar.*
}

configure_dot_and_nm() {
    local dns_conf="$REPO_DIR/configs/network/dns_servers.conf"
    local fallback_conf="$REPO_DIR/configs/network/resolv.conf.fallback"
    [[ -f "$dns_conf" ]] || die "Missing config: $dns_conf"
    [[ -f "$fallback_conf" ]] || die "Missing config: $fallback_conf"

    log "Configuring systemd-resolved DNS-over-TLS"
    sudo mkdir -p /etc/systemd/resolved.conf.d
    sudo install -m 0644 "$dns_conf" /etc/systemd/resolved.conf.d/dns_servers.conf
    sudo install -m 0644 "$fallback_conf" /etc/resolv.conf.fallback

    if command -v nmcli >/dev/null 2>&1; then
        while IFS=: read -r conn _type dev; do
            [[ -n "$conn" ]] || continue
            sudo nmcli connection modify "$conn" ipv4.ignore-auto-dns yes ipv6.ignore-auto-dns yes || true
            if [[ -n "$dev" ]]; then
                sudo nmcli device reapply "$dev" 2>/dev/null || true
            fi
        done < <(nmcli -t -f NAME,TYPE,DEVICE connection show --active 2>/dev/null | awk -F: '$2 ~ /ethernet|wireless/')
    fi

    if [[ -e /run/systemd/resolve/stub-resolv.conf ]]; then
        sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
    fi
    sudo systemctl enable --now systemd-resolved.service
    sudo systemctl restart systemd-resolved.service
}

configure_and_connect_warp() {
    log "Enabling and configuring Cloudflare WARP"
    sudo systemctl enable --now warp-svc.service

    sleep 2
    for _ in {1..10}; do
        if warp-cli status >/dev/null 2>&1 || systemctl is-active --quiet warp-svc; then
            break
        fi
        sleep 1
    done

    if ! warp-cli registration show >/dev/null 2>&1; then
        warp-cli --accept-tos registration new || true
    fi

    warp-cli tunnel protocol set WireGuard >/dev/null 2>&1 || true
    warp-cli mode tunnel_only >/dev/null 2>&1 || warp-cli mode warp >/dev/null 2>&1 || true

    local fb_cidrs=(
        "157.240.0.0/16"
        "31.13.24.0/21"
        "31.13.64.0/18"
        "66.220.144.0/20"
        "69.63.176.0/20"
        "69.171.224.0/19"
        "173.252.64.0/18"
        "179.60.192.0/22"
        "185.60.216.0/22"
        "129.134.0.0/17"
        "45.64.40.0/22"
        "2a03:2880::/32"
    )
    local cidr
    for cidr in "${fb_cidrs[@]}"; do
        warp-cli tunnel ip add-range "$cidr" >/dev/null 2>&1 || true
    done

    if systemctl --user list-unit-files warp-taskbar.service 2>/dev/null | grep -q warp-taskbar; then
        systemctl --user enable --now warp-taskbar 2>/dev/null || true
        sleep 2
    fi

    warp-cli connect || true
    for _ in {1..15}; do
        if warp-cli status 2>/dev/null | grep -q 'Connected'; then
            break
        fi
        sleep 1
    done
    sleep 2
    if ! warp-cli status 2>/dev/null | grep -q 'Connected'; then
        warp-cli connect || true
    fi

    warp-cli status || true
}

install_warp_arm64_if_missing
configure_dot_and_nm
configure_and_connect_warp
log "DNS-over-TLS & Cloudflare WARP setup completed"
