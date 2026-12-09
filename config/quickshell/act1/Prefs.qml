// Act I — menu preferences other pages need (from ~/.config/act1/settings.conf
// through bin/act1-setting).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    // Settings → Device Settings → Keyboard → On-Screen Keyboard (default on). Off: text
    // fields take a real keyboard only (Enter keeps, Esc cancels), no keyboard on screen.
    property bool osk: true

    function setOsk(on) {
        osk = on;
        setProc.command = ["act1-setting", "set", "OSK_ENABLED", on ? "on" : "off"];
        setProc.running = true;
    }

    Process {
        running: true
        command: ["act1-setting", "get", "OSK_ENABLED", "on"]
        stdout: StdioCollector { onStreamFinished: osk = text.trim() !== "off" }
    }
    Process { id: setProc }
}
