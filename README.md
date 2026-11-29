# 🍎🐧 iAlarmOS – Arch Linux ARM (Aurora / Apple Silicon) Toolbox & Control Center

Personal configuration repository, **GTK4/Libadwaita Control Center App**, and 1-line post-install toolkit for **Arch Linux ARM (`aarch64`)** running **Aurora Silicon** + **KDE Plasma 6 Wayland** on an Apple Silicon MacBook.

---

## ⚡ Quick Start (`curl` 1-Liner)

Open **Konsole** and run:

```bash
curl -fsSL https://raw.githubusercontent.com/LamPPKK/iAlarmOS/main/install.sh | bash
```

This bootstraps `iAlarmOS`, installs the **iAlarmOS** desktop app into your KDE Application Menu (along with `ialarmos-app` & `ialarmos` CLI launchers), and opens the GUI Control Center automatically.

### Direct `curl` Profiles

- **Install GUI App Only (no modules run yet):**
  ```bash
  curl -fsSL https://raw.githubusercontent.com/LamPPKK/iAlarmOS/main/install.sh | bash -s -- --app-only
  ```
- **Run Full Setup (`--all`):**
  ```bash
  curl -fsSL https://raw.githubusercontent.com/LamPPKK/iAlarmOS/main/install.sh | bash -s -- --all
  ```
- **Open Interactive CLI Menu (`--cli`):**
  ```bash
  curl -fsSL https://raw.githubusercontent.com/LamPPKK/iAlarmOS/main/install.sh | bash -s -- --cli
  ```

---

## 📁 Repository Structure

```text
iAlarmOS/
├── install.sh                        # 1-line curl bootstrapper (installs app & launches GUI/CLI)
├── install_ialarmos.sh               # Interactive CLI menu & flag dispatcher
├── SHORTCUTS.md                      # Active macOS, KDE Plasma 6 & Fcitx5 shortcut reference
├── app/
│   ├── ialarmos_app.py               # Native GTK4 + Libadwaita Control Center & Installer App
│   └── ialarmos.svg                  # Vector application icon
├── pkgbuilds/
│   └── cloudflare-warp-bin-arm64/    # Official ARM64 .deb -> Arch PKGBUILD (2026.8.2115.0)
├── configs/
│   ├── fcitx5/                       # Fcitx5 + Unikey config, Wayland env, autostart
│   ├── kde/                          # kwinrc & kglobalshortcutsrc snapshots
│   ├── keyboard/                     # Toshy udev rules, libinput DWT quirk, uinput module
│   ├── macos-reboot/                 # reboot-to-macos, desktop entry, Plasma logout patch & hook
│   ├── network/                      # systemd-resolved DoT & fallback resolv.conf
│   ├── packages/                     # pacman-explicit.txt, pacman-foreign.txt, flatpak-apps.txt
│   ├── shell/                        # .bashrc snapshot
│   └── toshy/                        # Toshy user preferences JSON export
└── scripts/
    ├── install_gui_app.sh            # Install desktop entry, icon & ~/.local/bin launchers
    ├── setup_warp_dot.sh             # Build/install WARP ARM64, configure DoT & Meta split-tunnel
    ├── setup_unikey.sh               # Install & restore Fcitx5 + Unikey for KDE Wayland
    ├── setup_mac_keyboard.sh         # Install Toshy + KWin scripts for macOS Command shortcuts
    ├── setup_macos_reboot.sh         # Install Restart to macOS shortcut, KDE Logout button & hook
    ├── setup_steamacos.sh            # Build & install SteamacOS Game Mode (KWin + Gamescope)
    ├── setup_apps.sh                 # Install core pacman & Flatpak apps
    ├── update_system.sh              # Full pacman -Syu & Flatpak system/user updater
    ├── backup_configs.sh             # Re-snapshot live configs and package lists into configs/
    └── system_doctor.sh              # Read-only health, WARP, DoT, Fcitx5 & Toshy diagnostics
```

See [SHORTCUTS.md](SHORTCUTS.md) for the complete active macOS, KDE Plasma 6, and Fcitx5-Unikey shortcut table.

---

## ⚡ Local CLI Usage

Run as your normal desktop user (never as `root`):

```bash
./install_ialarmos.sh          # Interactive terminal menu
ialarmos-app                   # Launch GTK4/Libadwaita Control Center GUI
```

### CLI Flags

| Flag | Action |
| :--- | :--- |
| `--network` | Install/configure `systemd-resolved` DNS-over-TLS and Cloudflare WARP (`aarch64`) with Meta/Facebook split-tunnel. |
| `--unikey` | Install `fcitx5` + `fcitx5-unikey` and restore configs + KDE Plasma 6 Wayland input method setting. |
| `--mac-keys` | Install Toshy + KWin scripts for macOS-style `Cmd` shortcuts on KDE Plasma 6 Wayland. |
| `--macos-reboot` | Install **Restart to macOS** (`reboot-to-macos`, desktop launcher, `sudoers` NOPASSWD rule, KDE Plasma Logout button & pacman hook). |
| `--steamacos` | Build & install `steamacos-session` (`KWin` + `Gamescope` + native ARM64 Steam Game Mode). |
| `--apps [--brave] [--antigravity]` | Install core pacman packages (`git`, `aurora/steam`, `firefox`, `dolphin`, `konsole`) and Flatpak apps. |
| `--all` | Run `--network`, `--unikey`, `--mac-keys`, `--macos-reboot`, `--steamacos`, `--apps`, `--install-app`, and `--doctor`. |
| `--update` | Run full system update (`pacman -Syu` + Flatpak system/user). |
| `--backup` | Re-snapshot live user/system configs and installed package lists into `configs/`. |
| `--doctor` | Run read-only system, network, WARP, Fcitx5, and Toshy diagnostics. |
| `--install-app` | Install desktop icon, `.desktop` file, and `~/.local/bin/ialarmos-app` + `ialarmos`. |
| `--gui` | Install (if needed) and launch the **iAlarmOS** GUI Control Center app. |

---

## 🔄 Keeping Configs Up to Date

Whenever you install new packages or tweak Fcitx5/network/keyboard configs (or click **Backup Configs** in the app):

```bash
./scripts/backup_configs.sh
git add -A
git commit -m "chore: update configs snapshot"
git push
```
