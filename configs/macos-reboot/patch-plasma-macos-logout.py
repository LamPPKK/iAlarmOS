#!/usr/bin/env python3
import os
import shutil
import sys
import tempfile

TARGET = "/usr/share/plasma/shells/org.kde.plasma.desktop/contents/logout/LogoutControls.qml"
BACKUP = TARGET + ".orig"

def main():
    with open(TARGET, "r", encoding="utf-8") as f:
        src = f.read()

    if "rebootMacosButton" in src:
        print("Already patched")
        return 0

    if not os.path.exists(BACKUP):
        shutil.copy2(TARGET, BACKUP)

    imp_target = "import org.kde.plasma.private.sessions\n"
    imp_add = "import org.kde.plasma.plasma5support as Plasma5Support\n"
    if imp_target not in src:
        print("ERROR: sessions import marker not found", file=sys.stderr)
        return 1
    src = src.replace(imp_target, imp_target + imp_add, 1)

    prop_target = "    readonly property bool showAllOptions: sdtype === ShutdownType.ShutdownTypeDefault\n"
    prop_add = """
    property bool macosRebootPending: false

    Plasma5Support.DataSource {
        id: macosExec
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            if (data["exit code"] === 0) {
                controls.hostRoot.rebootRequested();
            } else {
                controls.macosRebootPending = false;
            }
        }
    }
"""
    if prop_target not in src:
        print("ERROR: showAllOptions marker not found", file=sys.stderr)
        return 1
    src = src.replace(prop_target, prop_target + prop_add, 1)

    btn_target = "            LogoutButton {\n                id: shutdownButton\n"
    btn_add = """            LogoutButton {
                id: rebootMacosButton
                objectName: "rebootMacosButton"
                icon.name: "system-reboot"
                text: "Restart to &macOS"
                enabled: !controls.macosRebootPending
                onClicked: {
                    controls.macosRebootPending = true;
                    macosExec.connectSource("/usr/local/bin/reboot-to-macos --bless-only");
                }
                KeyNavigation.left: rebootWithoutUpdatesButton.visible ? rebootWithoutUpdatesButton : rebootButton
                KeyNavigation.right: shutdownButton.visible ? shutdownButton : (logoutButton.visible ? logoutButton : cancelButton)
                visible: maysd && (sdtype === ShutdownType.ShutdownTypeReboot || controls.showAllOptions)
            }
"""
    if btn_target not in src:
        print("ERROR: shutdownButton marker not found", file=sys.stderr)
        return 1
    src = src.replace(btn_target, btn_add + btn_target, 1)

    # Update KeyNavigation links around rebootMacosButton
    src = src.replace(
        "KeyNavigation.right: rebootWithoutUpdatesButton.visible ? rebootWithoutUpdatesButton : (shutdownButton.visible ? shutdownButton : (logoutButton.visible ? logoutButton : cancelButton))",
        "KeyNavigation.right: rebootWithoutUpdatesButton.visible ? rebootWithoutUpdatesButton : (rebootMacosButton.visible ? rebootMacosButton : (shutdownButton.visible ? shutdownButton : (logoutButton.visible ? logoutButton : cancelButton)))",
        1,
    )
    src = src.replace(
        "KeyNavigation.right: shutdownButton.visible ? shutdownButton : (logoutButton.visible ? logoutButton : cancelButton)",
        "KeyNavigation.right: rebootMacosButton.visible ? rebootMacosButton : (shutdownButton.visible ? shutdownButton : (logoutButton.visible ? logoutButton : cancelButton))",
        1,
    )
    src = src.replace(
        "KeyNavigation.left: rebootWithoutUpdatesButton.visible ? rebootWithoutUpdatesButton : (rebootButton.visible ? rebootButton : (hibernateButton.visible ? hibernateButton : (suspendButton.visible ? suspendButton : cancelButton)))",
        "KeyNavigation.left: rebootMacosButton.visible ? rebootMacosButton : (rebootWithoutUpdatesButton.visible ? rebootWithoutUpdatesButton : (rebootButton.visible ? rebootButton : (hibernateButton.visible ? hibernateButton : (suspendButton.visible ? suspendButton : cancelButton))))",
        1,
    )

    d = os.path.dirname(TARGET)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".LogoutControls.qml.")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(src)
        os.chmod(tmp, 0o644)
        os.replace(tmp, TARGET)
    except Exception:
        if os.path.exists(tmp):
            os.unlink(tmp)
        raise

    print("Patched LogoutControls.qml successfully")
    return 0

if __name__ == "__main__":
    sys.exit(main())
