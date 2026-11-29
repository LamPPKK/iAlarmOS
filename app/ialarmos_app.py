#!/usr/bin/env python3
"""iAlarmOS Control Center & Installer App (GTK4 + Libadwaita)."""

import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import threading

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Adw, GLib, Gtk  # noqa: E402

APP_ID = "io.github.lamppkk.ialarmos"
REPO_DIR = Path(__file__).resolve().parent.parent
ANSI_RE = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")


def run_cmd(cmd, timeout=6):
    try:
        proc = subprocess.run(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=timeout,
        )
        return proc.returncode, proc.stdout.strip()
    except Exception as exc:
        return 1, str(exc)


def collect_status():
    model = "Apple Silicon Mac"
    model_path = Path("/proc/device-tree/model")
    if model_path.exists():
        model = model_path.read_bytes().replace(b"\x00", b"").decode("utf-8", errors="replace").strip()

    _, uname_r = run_cmd(["uname", "-r"])
    _, uname_m = run_cmd(["uname", "-m"])
    _, root_df = run_cmd(["df", "-h", "/"])
    root_line = root_df.splitlines()[-1].split() if root_df else []
    disk_root = f"{root_line[3]} free ({root_line[4]} used)" if len(root_line) >= 5 else "Unknown"

    _, mem_out = run_cmd(["free", "-h"])
    mem_total = "Unknown"
    for line in mem_out.splitlines():
        if line.startswith("Mem:"):
            parts = line.split()
            if len(parts) >= 2:
                mem_total = parts[1]
            break

    # WARP status
    warp_installed = shutil.which("warp-cli") is not None
    warp_connected = False
    warp_text = "Not installed"
    if warp_installed:
        rc, out = run_cmd(["warp-cli", "status"], timeout=5)
        for line in out.splitlines():
            if "Status update:" in line:
                warp_text = line.split("Status update:", 1)[1].strip()
                warp_connected = warp_text.lower().startswith("connected")
                break
        if warp_text == "Not installed":
            warp_text = out.splitlines()[0] if out else ("Error" if rc != 0 else "Unknown")

    # DNS-over-TLS status
    _, res_out = run_cmd(["resolvectl", "status"], timeout=5)
    dot_active = "DNSOverTLS=opportunistic" in res_out or "+DNSOverTLS" in res_out
    symlink_ok = Path("/etc/resolv.conf").is_symlink()

    # Toshy status
    toshy_installed = (Path.home() / ".config/toshy/toshy_config.py").exists()
    rc_toshy, _ = run_cmd(["systemctl", "--user", "is-active", "--quiet", "toshy-config.service"])
    toshy_active = rc_toshy == 0

    # Fcitx5-Unikey status
    rc_unikey, _ = run_cmd(["pacman", "-Q", "fcitx5-unikey"])
    fcitx_installed = shutil.which("fcitx5") is not None and rc_unikey == 0
    rc_fcitx_run, _ = run_cmd(["pgrep", "-x", "fcitx5"])
    fcitx_running = rc_fcitx_run == 0

    # SteamacOS status
    rc_sc, _ = run_cmd(["pacman", "-Q", "steamacos-session"])
    steamacos_installed = rc_sc == 0
    gamescope_installed = shutil.which("gamescope") is not None

    # Restart to macOS status
    aurora_bless_ok = shutil.which("aurora-bless") is not None
    reboot_script_ok = Path("/usr/local/bin/reboot-to-macos").is_file()
    reboot_desktop_ok = (Path.home() / ".local/share/applications/reboot-macos.desktop").is_file()
    reboot_hook_ok = Path("/etc/pacman.d/hooks/99-plasma-macos-reboot.hook").is_file()
    logout_qml = Path("/usr/share/plasma/shells/org.kde.plasma.desktop/contents/logout/LogoutControls.qml")
    logout_patched = False
    if logout_qml.is_file():
        try:
            logout_patched = "rebootMacosButton" in logout_qml.read_text(encoding="utf-8", errors="replace")
        except OSError:
            logout_patched = False
    macos_reboot_installed = (
        aurora_bless_ok
        and reboot_script_ok
        and reboot_desktop_ok
        and reboot_hook_ok
        and logout_patched
    )

    # Core apps status
    rc_apps, _ = run_cmd(["pacman", "-Q", "git", "steam", "firefox"])
    apps_installed = rc_apps == 0

    return {
        "hardware": {
            "model": model,
            "arch": uname_m,
            "kernel": uname_r,
            "ram": mem_total,
            "disk_root": disk_root,
        },
        "warp": {"installed": warp_installed, "connected": warp_connected, "text": warp_text},
        "dot": {"active": dot_active, "symlink_ok": symlink_ok},
        "toshy": {"installed": toshy_installed, "active": toshy_active},
        "fcitx5": {"installed": fcitx_installed, "running": fcitx_running},
        "steamacos": {
            "installed": steamacos_installed,
            "gamescope": gamescope_installed,
        },
        "macos_reboot": {
            "installed": macos_reboot_installed,
            "aurora_bless": aurora_bless_ok,
            "script": reboot_script_ok,
            "desktop": reboot_desktop_ok,
            "hook": reboot_hook_ok,
            "logout_patched": logout_patched,
        },
        "apps": {"installed": apps_installed},
    }


def make_badge(text, css_class):
    lbl = Gtk.Label(label=text)
    lbl.add_css_class("caption")
    lbl.add_css_class("heading")
    lbl.add_css_class(css_class)
    lbl.set_valign(Gtk.Align.CENTER)
    lbl.set_margin_end(6)
    return lbl


class IAlarmOSWindow(Adw.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="iAlarmOS Control Center")
        self.set_default_size(900, 680)
        self.status_data = {}

        css = Gtk.CssProvider()
        css.load_from_data(
            b"""
            .badge-ok { color: #2ec27e; }
            .badge-warn { color: #e5a50a; }
            .badge-err { color: #e01b24; }
            .mono-log { font-family: monospace; font-size: 10pt; }
            """
        )
        Gtk.StyleContext.add_provider_for_display(
            self.get_display(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        root_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.set_content(root_box)

        header = Adw.HeaderBar()
        self.view_stack = Adw.ViewStack()
        switcher = Adw.ViewSwitcher(stack=self.view_stack, policy=Adw.ViewSwitcherPolicy.WIDE)
        header.set_title_widget(switcher)

        refresh_btn = Gtk.Button.new_from_icon_name("view-refresh-symbolic")
        refresh_btn.set_tooltip_text("Refresh Status")
        refresh_btn.connect("clicked", lambda *_: self.refresh_async())
        header.pack_end(refresh_btn)

        root_box.append(header)

        self.view_stack.set_vexpand(True)
        root_box.append(self.view_stack)

        # Build tabs
        self.control_page = self._build_control_page()
        self.installer_page = self._build_installer_page()
        self.maint_page = self._build_maint_page()

        self.view_stack.add_titled_with_icon(
            self.control_page, "control", "Control", "preferences-system-symbolic"
        )
        self.view_stack.add_titled_with_icon(
            self.installer_page, "installer", "Installer", "system-software-install-symbolic"
        )
        self.view_stack.add_titled_with_icon(
            self.maint_page, "maint", "Maintenance", "utilities-terminal-symbolic"
        )

        # Live Output Console
        console_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        console_box.set_margin_start(12)
        console_box.set_margin_end(12)
        console_box.set_margin_bottom(10)

        console_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        console_lbl = Gtk.Label(label="Live Output")
        console_lbl.add_css_class("heading")
        console_lbl.set_hexpand(True)
        console_lbl.set_halign(Gtk.Align.START)
        clear_btn = Gtk.Button(label="Clear")
        clear_btn.add_css_class("flat")
        clear_btn.connect("clicked", lambda *_: self.log_buffer.set_text(""))
        console_hdr.append(console_lbl)
        console_hdr.append(clear_btn)
        console_box.append(console_hdr)

        scrolled = Gtk.ScrolledWindow()
        scrolled.set_min_content_height(140)
        scrolled.set_max_content_height(180)
        scrolled.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)

        self.log_buffer = Gtk.TextBuffer()
        self.log_view = Gtk.TextView(buffer=self.log_buffer)
        self.log_view.set_editable(False)
        self.log_view.set_cursor_visible(False)
        self.log_view.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        self.log_view.add_css_class("mono-log")
        scrolled.set_child(self.log_view)
        console_box.append(scrolled)

        root_box.append(Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL))
        root_box.append(console_box)

        self.refresh_async()

    def _scroll_page(self, content):
        sw = Gtk.ScrolledWindow()
        sw.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        clamp = Adw.Clamp(maximum_size=760, margin_top=16, margin_bottom=16, margin_start=16, margin_end=16)
        clamp.set_child(content)
        sw.set_child(clamp)
        return sw

    def _build_control_page(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)

        self.hw_group = Adw.PreferencesGroup(title="Hardware & System")
        self.hw_row = Adw.ActionRow(title="Loading...", subtitle="Detecting Apple Silicon platform...")
        self.hw_group.add(self.hw_row)
        box.append(self.hw_group)

        self.svc_group = Adw.PreferencesGroup(title="Services & Quick Controls")

        # WARP row
        self.warp_row = Adw.ActionRow(title="Cloudflare WARP (WireGuard Split-Tunnel)")
        self.warp_badge = make_badge("...", "badge-warn")
        self.warp_btn = Gtk.Button(label="Connect")
        self.warp_btn.set_valign(Gtk.Align.CENTER)
        self.warp_btn.connect("clicked", self.on_toggle_warp)
        self.warp_row.add_suffix(self.warp_badge)
        self.warp_row.add_suffix(self.warp_btn)
        self.svc_group.add(self.warp_row)

        # DoT row
        self.dot_row = Adw.ActionRow(
            title="DNS-over-TLS (systemd-resolved)",
            subtitle="Encrypted 1.1.1.1 & 8.8.8.8 without router DNS leaks",
        )
        self.dot_badge = make_badge("...", "badge-warn")
        dot_test_btn = Gtk.Button(label="Test")
        dot_test_btn.set_valign(Gtk.Align.CENTER)
        dot_test_btn.connect("clicked", self.on_test_connectivity)
        self.dot_row.add_suffix(self.dot_badge)
        self.dot_row.add_suffix(dot_test_btn)
        self.svc_group.add(self.dot_row)

        # Toshy row
        self.toshy_row = Adw.ActionRow(
            title="macOS Keyboard (Toshy + KWin)",
            subtitle="Cmd+C/V/Tab/Space on Apple SPI & external keyboards",
        )
        self.toshy_badge = make_badge("...", "badge-warn")
        toshy_restart_btn = Gtk.Button(label="Restart")
        toshy_restart_btn.set_valign(Gtk.Align.CENTER)
        toshy_restart_btn.connect(
            "clicked",
            lambda *_: self.run_in_app(
                ["systemctl", "--user", "restart", "toshy-config.service", "toshy-kwin-dbus.service"],
                "Restarting Toshy services",
                refresh_after=True,
            ),
        )
        toshy_gui_btn = Gtk.Button(label="Toshy GUI")
        toshy_gui_btn.set_valign(Gtk.Align.CENTER)
        toshy_gui_btn.connect("clicked", lambda *_: self.launch_detached(["toshy-gui"]))
        self.toshy_row.add_suffix(self.toshy_badge)
        self.toshy_row.add_suffix(toshy_restart_btn)
        self.toshy_row.add_suffix(toshy_gui_btn)
        self.svc_group.add(self.toshy_row)

        # Fcitx5-Unikey row
        self.fcitx_row = Adw.ActionRow(
            title="Vietnamese Input (Fcitx5 + Unikey)",
            subtitle="Telex Unicode · Toggle with Ctrl+Space",
        )
        self.fcitx_badge = make_badge("...", "badge-warn")
        fcitx_reload_btn = Gtk.Button(label="Reload")
        fcitx_reload_btn.set_valign(Gtk.Align.CENTER)
        fcitx_reload_btn.connect(
            "clicked",
            lambda *_: self.run_in_app(["fcitx5-remote", "-r"], "Reloading Fcitx5", refresh_after=True),
        )
        self.fcitx_row.add_suffix(self.fcitx_badge)
        self.fcitx_row.add_suffix(fcitx_reload_btn)
        self.svc_group.add(self.fcitx_row)

        # SteamacOS row
        self.steamacos_row = Adw.ActionRow(
            title="SteamacOS Game Mode (KWin + Gamescope)",
            subtitle="Test inside Plasma or select 'SteamacOS Game Mode' at login",
        )
        self.steamacos_badge = make_badge("...", "badge-warn")
        steamacos_test_btn = Gtk.Button(label="Test in Window")
        steamacos_test_btn.set_valign(Gtk.Align.CENTER)
        steamacos_test_btn.connect("clicked", lambda *_: self.launch_detached(["steamacos-test"]))
        self.steamacos_row.add_suffix(self.steamacos_badge)
        self.steamacos_row.add_suffix(steamacos_test_btn)
        self.svc_group.add(self.steamacos_row)

        # Restart to macOS row
        self.macos_reboot_row = Adw.ActionRow(
            title="Restart to macOS (aurora-bless)",
            subtitle="Bless macOS for next boot via Launcher or KDE Logout screen",
        )
        self.macos_reboot_badge = make_badge("...", "badge-warn")
        self.macos_reboot_btn = Gtk.Button(label="Restart to macOS")
        self.macos_reboot_btn.set_valign(Gtk.Align.CENTER)
        self.macos_reboot_btn.add_css_class("destructive-action")
        self.macos_reboot_btn.connect("clicked", self.on_restart_to_macos)
        self.macos_reboot_row.add_suffix(self.macos_reboot_badge)
        self.macos_reboot_row.add_suffix(self.macos_reboot_btn)
        self.svc_group.add(self.macos_reboot_row)

        box.append(self.svc_group)
        return self._scroll_page(box)

    def _build_installer_page(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)
        group = Adw.PreferencesGroup(
            title="iAlarmOS Modules",
            description="Installers run in Konsole so Touch ID / sudo and interactive prompts work cleanly.",
        )

        self.module_badges = {}
        modules = [
            (
                "warp",
                "DNS-over-TLS & Cloudflare WARP (ARM64)",
                "Builds official ARM64 WARP, configures DoT + Meta/Facebook split-tunnel",
                str(REPO_DIR / "scripts/setup_warp_dot.sh"),
            ),
            (
                "fcitx5",
                "Vietnamese Input (Fcitx5 + Unikey)",
                "Installs Fcitx5/Unikey Telex and applies KDE Plasma 6 Wayland config",
                str(REPO_DIR / "scripts/setup_unikey.sh"),
            ),
            (
                "toshy",
                "macOS Keyboard (Toshy + KWin Scripts)",
                "Installs Toshy keymapper, udev/uinput rules, and macOS-style shortcuts",
                str(REPO_DIR / "scripts/setup_mac_keyboard.sh"),
            ),
            (
                "macos_reboot",
                "Restart to macOS Shortcut & KDE Logout Button",
                "Installs reboot-to-macos, desktop launcher, sudoers rule & pacman hook",
                str(REPO_DIR / "scripts/setup_macos_reboot.sh"),
            ),
            (
                "steamacos",
                "SteamacOS Game Mode (Apple Silicon)",
                "Builds & installs steamacos-session (KWin + Gamescope + Steam ARM64)",
                str(REPO_DIR / "scripts/setup_steamacos.sh"),
            ),
            (
                "apps",
                "Core & Flatpak Apps",
                "Installs git, aurora/steam, firefox, dolphin, konsole & Flatpak apps",
                str(REPO_DIR / "scripts/setup_apps.sh"),
            ),
            (
                "all",
                "Full Setup (Install / Restore Everything)",
                "Runs all modules above + installs desktop app + runs System Doctor",
                f"{REPO_DIR / 'install_ialarmos.sh'} --all",
            ),
        ]

        for key, title, subtitle, script_cmd in modules:
            row = Adw.ActionRow(title=title, subtitle=subtitle)
            badge = make_badge("Checking", "badge-warn")
            btn = Gtk.Button(label="Install / Repair")
            btn.set_valign(Gtk.Align.CENTER)
            if key == "all":
                btn.add_css_class("suggested-action")
            btn.connect("clicked", lambda _b, c=script_cmd, t=title: self.run_in_konsole(c, t))
            if key != "all":
                self.module_badges[key] = badge
                row.add_suffix(badge)
            row.add_suffix(btn)
            group.add(row)

        box.append(group)
        return self._scroll_page(box)

    def _build_maint_page(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)
        group = Adw.PreferencesGroup(title="Maintenance, Backup & Docs")

        actions = [
            (
                "System Update (pacman -Syu + Flatpak)",
                "Runs full Arch Linux ARM & Flatpak upgrade in Konsole",
                "Update Now",
                lambda *_: self.run_in_konsole(str(REPO_DIR / "scripts/update_system.sh"), "System Update"),
            ),
            (
                "System Doctor (Health & Connectivity)",
                "Runs read-only diagnostics and prints output below",
                "Run Doctor",
                lambda *_: self.run_in_app([str(REPO_DIR / "scripts/system_doctor.sh")], "System Doctor"),
            ),
            (
                "Backup Live Configs to Repo",
                "Re-snapshots Fcitx5, KDE, Network, Toshy & package lists into configs/",
                "Backup Configs",
                lambda *_: self.run_in_app([str(REPO_DIR / "scripts/backup_configs.sh")], "Backup Configs"),
            ),
            (
                "Keyboard Shortcuts Guide (SHORTCUTS.md)",
                "View all active macOS, KDE Plasma 6 & Fcitx5 shortcuts",
                "View Guide",
                self.on_view_shortcuts,
            ),
            (
                "Open iAlarmOS on GitHub",
                "https://github.com/LamPPKK/iAlarmOS",
                "Open Browser",
                lambda *_: self.launch_detached(["xdg-open", "https://github.com/LamPPKK/iAlarmOS"]),
            ),
        ]

        for title, subtitle, btn_label, callback in actions:
            row = Adw.ActionRow(title=title, subtitle=subtitle)
            btn = Gtk.Button(label=btn_label)
            btn.set_valign(Gtk.Align.CENTER)
            btn.connect("clicked", callback)
            row.add_suffix(btn)
            group.add(row)

        box.append(group)
        return self._scroll_page(box)

    def append_log(self, text):
        clean = ANSI_RE.sub("", text)
        end_iter = self.log_buffer.get_end_iter()
        self.log_buffer.insert(end_iter, clean + ("" if clean.endswith("\n") else "\n"))
        mark = self.log_buffer.create_mark(None, self.log_buffer.get_end_iter(), False)
        self.log_view.scroll_to_mark(mark, 0.0, True, 0.0, 1.0)

    def refresh_async(self):
        def worker():
            data = collect_status()
            GLib.idle_add(self._apply_status, data)

        threading.Thread(target=worker, daemon=True).start()

    def _set_badge(self, badge, text, css_class):
        badge.set_label(text)
        for cls in ("badge-ok", "badge-warn", "badge-err"):
            badge.remove_css_class(cls)
        badge.add_css_class(css_class)

    def _apply_status(self, data):
        self.status_data = data
        hw = data["hardware"]
        self.hw_row.set_title(hw["model"])
        self.hw_row.set_subtitle(
            f"Arch: {hw['arch']}  ·  Kernel: {hw['kernel']}  ·  RAM: {hw['ram']}  ·  /: {hw['disk_root']}"
        )

        warp = data["warp"]
        if not warp["installed"]:
            self._set_badge(self.warp_badge, "Missing", "badge-err")
            self.warp_btn.set_label("Install in Tab 2")
            self.warp_btn.set_sensitive(False)
        elif warp["connected"]:
            self._set_badge(self.warp_badge, "Connected", "badge-ok")
            self.warp_btn.set_label("Disconnect")
            self.warp_btn.set_sensitive(True)
        else:
            self._set_badge(self.warp_badge, warp["text"], "badge-warn")
            self.warp_btn.set_label("Connect")
            self.warp_btn.set_sensitive(True)

        dot = data["dot"]
        if dot["active"] and dot["symlink_ok"]:
            self._set_badge(self.dot_badge, "Active (DoT)", "badge-ok")
        else:
            self._set_badge(self.dot_badge, "Needs Setup", "badge-warn")

        toshy = data["toshy"]
        if toshy["active"]:
            self._set_badge(self.toshy_badge, "Active", "badge-ok")
        elif toshy["installed"]:
            self._set_badge(self.toshy_badge, "Stopped", "badge-warn")
        else:
            self._set_badge(self.toshy_badge, "Missing", "badge-err")

        fcitx = data["fcitx5"]
        if fcitx["installed"] and fcitx["running"]:
            self._set_badge(self.fcitx_badge, "Running", "badge-ok")
        elif fcitx["installed"]:
            self._set_badge(self.fcitx_badge, "Installed", "badge-warn")
        else:
            self._set_badge(self.fcitx_badge, "Missing", "badge-err")

        sc = data["steamacos"]
        if sc["installed"] and sc["gamescope"]:
            self._set_badge(self.steamacos_badge, "Installed", "badge-ok")
        else:
            self._set_badge(self.steamacos_badge, "Missing", "badge-warn")

        mr = data["macos_reboot"]
        if mr["installed"]:
            self._set_badge(self.macos_reboot_badge, "Ready", "badge-ok")
        else:
            self._set_badge(self.macos_reboot_badge, "Needs Setup", "badge-warn")
        self.macos_reboot_btn.set_sensitive(bool(mr["script"]))

        # Update installer tab badges
        installed_map = {
            "warp": warp["installed"],
            "fcitx5": fcitx["installed"],
            "toshy": toshy["installed"],
            "macos_reboot": mr["installed"],
            "steamacos": sc["installed"] and sc["gamescope"],
            "apps": data["apps"]["installed"],
        }
        for key, badge in self.module_badges.items():
            if installed_map.get(key):
                self._set_badge(badge, "Installed", "badge-ok")
            else:
                self._set_badge(badge, "Not Installed", "badge-warn")

    def run_in_app(self, cmd, label, refresh_after=False):
        self.append_log(f"=== {label} ===")

        def worker():
            try:
                proc = subprocess.Popen(
                    cmd,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT,
                    text=True,
                )
                assert proc.stdout is not None
                for line in proc.stdout:
                    GLib.idle_add(self.append_log, line.rstrip("\n"))
                rc = proc.wait()
                GLib.idle_add(self.append_log, f"[Finished with exit code {rc}]")
            except Exception as exc:
                GLib.idle_add(self.append_log, f"ERROR: {exc}")
            if refresh_after:
                GLib.idle_add(self.refresh_async)

        threading.Thread(target=worker, daemon=True).start()

    def run_in_konsole(self, shell_cmd, title):
        if shutil.which("konsole") is None:
            self.run_in_app(["bash", "-c", shell_cmd], title, refresh_after=True)
            return

        self.append_log(f"=== Launching '{title}' in Konsole ===")
        wrapper = (
            f"{shell_cmd}; rc=$?; "
            "echo; echo '----------------------------------------'; "
            "echo \"Finished (exit code: $rc). Press Enter to close...\"; "
            "read -r _"
        )

        def worker():
            proc = subprocess.run(["konsole", "-e", "bash", "-c", wrapper])
            GLib.idle_add(self.append_log, f"=== '{title}' closed (rc={proc.returncode}) ===")
            GLib.idle_add(self.refresh_async)

        threading.Thread(target=worker, daemon=True).start()

    def launch_detached(self, cmd):
        bin_path = shutil.which(cmd[0])
        if bin_path is None:
            self.append_log(f"ERROR: Command not found: {cmd[0]}")
            return
        try:
            subprocess.Popen(
                [bin_path, *cmd[1:]],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            self.append_log(f"Launched: {' '.join(cmd)}")
        except Exception as exc:
            self.append_log(f"ERROR launching {cmd[0]}: {exc}")

    def on_toggle_warp(self, *_):
        connected = self.status_data.get("warp", {}).get("connected", False)
        subcmd = "disconnect" if connected else "connect"
        self.run_in_app(["warp-cli", subcmd], f"WARP {subcmd}", refresh_after=True)

    def on_test_connectivity(self, *_):
        cmd = [
            "bash",
            "-c",
            (
                'printf "Steam:    HTTP %s\\n" "$(curl -4 -s -o /dev/null -w "%{http_code}" --max-time 6 https://store.steampowered.com || true)"; '
                'printf "LinkedIn: HTTP %s\\n" "$(curl -4 -s -o /dev/null -w "%{http_code}" --max-time 6 https://www.linkedin.com || true)"; '
                'printf "Facebook: HTTP %s\\n" "$(curl -4 -s -o /dev/null -w "%{http_code}" --max-time 6 https://www.facebook.com || true)"; '
                'curl -s --max-time 6 https://www.cloudflare.com/cdn-cgi/trace | grep -E "^(warp|loc)=" || true'
            ),
        ]
        self.run_in_app(cmd, "Connectivity & WARP Trace Test", refresh_after=True)

    def on_restart_to_macos(self, *_):
        if hasattr(Adw, "AlertDialog"):
            dialog = Adw.AlertDialog(
                heading="Restart to macOS?",
                body="This will bless macOS for the next boot via aurora-bless and restart immediately.",
            )
            dialog.add_response("cancel", "Cancel")
            dialog.add_response("restart", "Restart")
            dialog.set_response_appearance("restart", Adw.ResponseAppearance.DESTRUCTIVE)
            dialog.set_default_response("cancel")
            dialog.set_close_response("cancel")

            def on_response(_dlg, response):
                if response == "restart":
                    self.run_in_app(["/usr/local/bin/reboot-to-macos"], "Restart to macOS")

            dialog.connect("response", on_response)
            dialog.present(self)
        else:
            dialog = Gtk.AlertDialog(
                message="Restart to macOS?",
                detail="This will bless macOS for the next boot via aurora-bless and restart immediately.",
            )
            dialog.set_buttons(["Cancel", "Restart"])
            dialog.set_cancel_button(0)
            dialog.set_default_button(0)

            def on_choose(dlg, res):
                try:
                    idx = dlg.choose_finish(res)
                except Exception:
                    return
                if idx == 1:
                    self.run_in_app(["/usr/local/bin/reboot-to-macos"], "Restart to macOS")

            dialog.choose(self, None, on_choose)

    def on_view_shortcuts(self, *_):
        md_path = REPO_DIR / "SHORTCUTS.md"
        if not md_path.exists():
            self.append_log(f"Missing: {md_path}")
            return
        win = Adw.Window(title="iAlarmOS Shortcuts Guide", transient_for=self, modal=True)
        win.set_default_size(700, 560)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        box.append(Adw.HeaderBar())
        sw = Gtk.ScrolledWindow()
        sw.set_vexpand(True)
        tv = Gtk.TextView()
        tv.set_editable(False)
        tv.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        tv.set_left_margin(16)
        tv.set_right_margin(16)
        tv.set_top_margin(12)
        tv.set_bottom_margin(12)
        tv.add_css_class("mono-log")
        tv.get_buffer().set_text(md_path.read_text(encoding="utf-8"))
        sw.set_child(tv)
        box.append(sw)
        win.set_content(box)
        win.present()


class IAlarmOSApp(Adw.Application):
    def __init__(self):
        super().__init__(application_id=APP_ID)

    def do_activate(self):
        win = self.props.active_window
        if not win:
            win = IAlarmOSWindow(self)
        win.present()


def main():
    if "--check" in sys.argv[1:]:
        print(json.dumps(collect_status(), indent=2))
        return 0
    app = IAlarmOSApp()
    return app.run(sys.argv)


if __name__ == "__main__":
    sys.exit(main())
