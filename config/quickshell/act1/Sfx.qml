// Act I — Navigation Sounds of the menu (Settings → Device Settings → Audio): a soft low
// "tock" when the cursor moves (arrows, also Back / Esc) and one soft note on select (Enter),
// the same two sounds as Jellyfin and Plex (Kodi's pack kodi/resource.uisounds.act1, made by
// tools/act1-ui-sounds in three levels). Every page calls Sfx.key(event) first in its
// Keys.onPressed. Played by PipeWire (pw-play, detached): the menu runs without Qt Multimedia.
// After some silence the TV / receiver may miss the first sound (HDMI audio wakes up): left
// as it is on purpose (user, 2026-12-17): TVs and amplifiers differ, no forced always-on audio.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: sfx
    property bool enabled: true                 // `act1-audio sounds`
    property string level: "normal"             // `act1-audio sounds-level`: low | normal | high
    readonly property string dir: Quickshell.env("HOME") + "/act1/kodi/resource.uisounds.act1/levels/"
    property double lastMove: 0

    function refresh() { stateProc.running = true; }
    function play(name) {
        if (enabled)
            Quickshell.execDetached(["pw-play", dir + level + "/" + name + ".wav"]);
    }
    function move() {
        const now = Date.now();                 // held arrow keys: not more than one every 60 ms
        if (now - lastMove < 60) return;
        lastMove = now;
        play("move");
    }
    function select() { play("select"); }
    function key(event) {
        const k = event.key;
        if (k === Qt.Key_Up || k === Qt.Key_Down || k === Qt.Key_Left || k === Qt.Key_Right
                || k === Qt.Key_Escape || k === Qt.Key_Backspace)
            move();
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
            select();
    }

    Process {
        id: stateProc
        command: ["act1-audio", "volume"]       // its JSON carries sounds and sounds_level
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const v = JSON.parse(text);
                    sfx.enabled = v.sounds !== "off";
                    sfx.level = v.sounds_level || "normal";
                } catch (e) {}
            }
        }
    }
}
