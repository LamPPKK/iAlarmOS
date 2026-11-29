# 🍎🐧 iAlarmOS – Arch Linux ARM (Aurora / Apple Silicon) Config & Setup

Personal configuration repository and modular setup/restore toolkit for **Arch Linux ARM (`aarch64`)** running **Aurora Silicon** + **KDE Plasma 6 Wayland** on an Apple Silicon MacBook.

---

## 📁 Repository Structure

```text
iAlarmOS/
├── install_ialarmos.sh               # Interactive menu & CLI entrypoint
├── SHORTCUTS.md                      # Active macOS, KDE Plasma 6 & Fcitx5 shortcut reference
├── pkgbuilds/
│   └── cloudflare-warp-bin-arm64/    # Official ARM64 .deb -> Arch PKGBUILD (2026.8.2115.0)
├── configs/
│   ├── fcitx5/                       # Fcitx5 + Unikey config, Wayland env, autostart
│   ├── kde/                          # kwinrc & kglobalshortcutsrc snapshots
│   ├── keyboard/                     # Toshy udev rules, libinput DWT quirk, uinput module
│   ├── network/                      # systemd-resolved DoT & fallback resolv.conf
│   ├── packages/                     # pacman-explicit.txt, pacman-foreign.txt, flatpak-apps.txt
│   ├── shell/                        # .bashrc snapshot
│   └── toshy/                        # Toshy user preferences JSON export
└── scripts/
    ├── setup_warp_dot.sh             # Build/install WARP ARM64, configure DoT & Meta split-tunnel
    ├── setup_unikey.sh               # Install & restore Fcitx5 + Unikey for KDE Wayland
    ├── setup_mac_keyboard.sh         # Install Toshy + KWin scripts for macOS Command shortcuts
    ├── setup_apps.sh                 # Install core pacman & Flatpak apps
    ├── backup_configs.sh             # Re-snapshot live configs and package lists into configs/
    └── system_doctor.sh              # Read-only health, WARP, DoT, Fcitx5 & Toshy diagnostics
```

See [SHORTCUTS.md](SHORTCUTS.md) for the complete active macOS, KDE Plasma 6, and Fcitx5-Unikey shortcut table.

---

## ⚡ Usage

Run as your normal desktop user (never as `root`):

```bash
chmod +x install_ialarmos.sh scripts/*.sh
./install_ialarmos.sh
```

### CLI Flags

| Flag | Action |
| :--- | :--- |
| `--network` | Install/configure `systemd-resolved` DNS-over-TLS and Cloudflare WARP (`aarch64`) with Meta/Facebook split-tunnel. |
| `--unikey` | Install `fcitx5` + `fcitx5-unikey` and restore configs + KDE Plasma 6 Wayland input method setting. |
| `--mac-keys` | Install Toshy + KWin scripts for macOS-style `Cmd` shortcuts on KDE Plasma 6 Wayland. |
| `--apps [--brave] [--antigravity]` | Install core pacman packages (`git`, `aurora/steam`, `firefox`, `dolphin`, `konsole`) and Flatpak apps. |
| `--all` | Run `--network`, `--unikey`, `--mac-keys`, `--apps`, and `--doctor`. |
| `--backup` | Re-snapshot live user/system configs and installed package lists into `configs/`. |
| `--doctor` | Run read-only system, network, WARP, Fcitx5, and Toshy diagnostics. |

---

## 🔄 Keeping Configs Up to Date

Whenever you install new packages or tweak Fcitx5/network/keyboard configs:

```bash
./scripts/backup_configs.sh
git add -A
git commit -m "chore: update configs snapshot"
```

---

## 🚀 Publishing to GitHub

1. Create an empty repository named **`iAlarmOS`** on GitHub (`https://github.com/LamPPKK/iAlarmOS`).
2. Add the remote and push `main` (or open `/home/lamndt/Documents/GitHub/iAlarmOS` in **GitHub Desktop**):

```bash
git remote add origin https://github.com/LamPPKK/iAlarmOS.git
git push -u origin main
```
