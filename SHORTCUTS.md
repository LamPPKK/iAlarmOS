# ⌨️ iAlarmOS Active Shortcuts (macOS + KDE Plasma 6 Wayland + Fcitx5-Unikey)

Keymapping is managed by **Toshy** (`xwaykeyz`) with `override_kbtype = Auto-Adapt` (automatically adapting for `Apple SPI Keyboard` and external keyboards), paired with **KDE Plasma 6 Wayland** and **Fcitx5-Unikey**.

---

## 1. General Editing & Apps (GUI)
| Shortcut | Action |
| :--- | :--- |
| `Cmd + C` / `Cmd + V` / `Cmd + X` | Copy / Paste / Cut |
| `Cmd + A` | Select All |
| `Cmd + Z` / `Cmd + Shift + Z` | Undo / Redo |
| `Cmd + S` / `Cmd + F` | Save / Find |
| `Cmd + T` / `Cmd + W` | New Tab / Close Tab |
| `Cmd + N` / `Cmd + R` / `Cmd + L` | New Window / Reload / Focus Address Bar |
| `Cmd + Q` | Quit Application |

---

## 2. Launcher (Spotlight) & Vietnamese Input (`Fcitx5-Unikey`)
| Shortcut | Action | Notes |
| :--- | :--- | :--- |
| `Cmd + Space` | Open Application Launcher (`KRunner`) | Mapped to `Alt + Space`; single `Meta` press disabled |
| `Ctrl + Space` | Toggle Vietnamese (`Unikey` Telex) / English | Mapped cleanly without KDE XKB layout conflict |
| `Ctrl + Shift + Left Shift` | Alternate toggle `Fcitx5-Unikey` | Bare `Shift_L` toggle disabled to prevent accidental switches |

---

## 3. Window Management & App Switching (`KDE Plasma 6`)
| Shortcut | Action |
| :--- | :--- |
| `Cmd + Tab` / `Cmd + Shift + Tab` | Switch between applications (macOS-style) |
| `Cmd + ~` (or `Cmd + \``) | Switch between windows of the current application |
| `Meta + W` | Toggle Window Overview |
| `Meta + D` | Peek at Desktop |
| `Meta + L` | Lock Session |
| `Meta + V` | Show Clipboard History at mouse position |

---

## 4. Text Navigation & Deletion
| Shortcut | Action |
| :--- | :--- |
| `Option + Left` / `Option + Right` | Jump one word left / right |
| `Cmd + Left` / `Cmd + Right` | Jump to start / end of line |
| `Option + Backspace` | Delete previous word |
| `Cmd + Backspace` | Delete to start of line |

---

## 5. Screenshots (`Spectacle`)
| Shortcut | Action |
| :--- | :--- |
| `Cmd + Shift + 3` | Capture fullscreen |
| `Cmd + Shift + 4` (then `Space`) | Capture selected area (press `Space` to switch to window capture) |
| `Cmd + Shift + 5` | Open Spectacle interactive screenshot UI |

---

## 6. Terminal (`Konsole` / Terminal Emulators)
| Shortcut | Action |
| :--- | :--- |
| `Cmd + C` / `Cmd + V` | Copy / Paste |
| `Ctrl + C` | Send `SIGINT` (stop running command) |

---

## 7. Restart to macOS (Apple Silicon / `aurora-bless`)
| Shortcut / Trigger | Action | Notes |
| :--- | :--- | :--- |
| `Cmd + Space` -> `Restart to macOS` | Bless macOS for next boot & reboot immediately | Application Launcher entry (`~/.local/share/applications/reboot-macos.desktop`) |
| `Ctrl + Alt + Del` -> **Restart to macOS** (or `M`) | Reboot once into macOS from KDE Plasma Logout screen | Patched into `LogoutControls.qml`; re-applied on Plasma updates via `/etc/pacman.d/hooks/99-plasma-macos-reboot.hook` |
| `reboot-to-macos` | Bless macOS for next boot & reboot immediately | Runs `sudo -n /usr/bin/aurora-bless --next --set-boot-macos --yes` then `qdbus6` / `systemctl reboot` |
| `reboot-to-macos --bless-only` | Bless macOS for next boot without rebooting | Useful when chaining with Plasma's `rebootRequested()` or manual restart |

---

## 8. Quick Management
- Run `toshy-gui` (or click **Toshy Tray**) to toggle keymapping or configure per-device keyboard type (e.g. built-in `Apple SPI Keyboard` vs external wireless keyboard).
- Run `toshy-devices` to list connected input devices seen by `xwaykeyz`.
