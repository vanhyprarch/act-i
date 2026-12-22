// Act I — Settings → Jellyfin and Plex → Dolby Vision and HDR10+ Settings: how CB1's Kodi plays Dolby
// Vision and HDR10+ in Jellyfin and Plex, and the TV's figures for the conversions.
// Stored and applied by bin/act1-dv (act1-session writes it before each start of Jellyfin and
// Plex; the Kodi app gets it once, when it starts from scratch).
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property var values: ({})
    property var choices: ({})
    property var effective: ({})
    property var tv: null
    property var peaks: []
    property bool loaded: false

    readonly property var autoKeys: ["dv", "hdr10plus", "hybrid"]
    readonly property var rows: [
        { kind: "header", title: "Your TV" },
        { kind: "info", key: "tv", icon: "tv" },
        { kind: "header", title: "Playback" },
        { kind: "choice", key: "mode", icon: "auto_awesome", title: "Playback",
          help: "Automatic picks the playback from what the TV connected now declares: Dolby Vision, HDR10+ or HDR10. It follows the TV if you change it. Manual lets you choose each one." },
        { kind: "choice", key: "dv", icon: "hdr_on", title: "Dolby Vision Films",
          help: "The TV maps it: the TV does the Dolby Vision processing, as with a licensed player (TVs with Dolby Vision). Lighter: the same with less work for the graphics. Converted to HDR10+: for HDR10+ TVs without Dolby Vision, the TV adapts each scene. Converted to HDR10: mapped to the peak below. Low-Latency: for TVs that offer only that. As Kodi plays it: no CB1 processing." },
        { kind: "choice", key: "hdr10plus", icon: "hdr_plus", title: "HDR10+ Films",
          help: "HDR10+: the film's own scene-by-scene metadata, for HDR10+ TVs. Plain HDR10: static metadata only. As Dolby Vision: the TV gets Dolby Vision built from the film's HDR10+ scene data (TVs with Dolby Vision); a film without usable HDR10+ data plays as HDR10." },
        { kind: "choice", key: "hybrid", icon: "layers", title: "Dolby Vision + HDR10+ Films",
          help: "Films that carry both: which one to play. HDR10+ uses the film's own HDR10+ metadata on HDR10+ TVs without Dolby Vision." },
        { kind: "header", title: "TV Figures (conversions to HDR10)" },
        { kind: "choice", key: "peak", icon: "brightness_high", title: "Peak Brightness",
          help: "The TV's peak brightness, for the conversion to HDR10: CB1 maps the picture to it. Use a measured value (from a review), not the advertised one. Not needed when the TV does the mapping (Dolby Vision, HDR10+)." },
        { kind: "choice", key: "panel", icon: "monitor", title: "Panel",
          help: "Sets the black level CB1 assumes in the conversion to HDR10." },
        { kind: "choice", key: "gamut", icon: "palette", title: "Color Gamut",
          help: "The colours CB1 maps to in the conversion to HDR10. P3-D65 suits most HDR TVs." }
    ]
    readonly property var selectable: rows.map((r, i) => r.kind === "choice" ? i : -1).filter(i => i >= 0)
    property int cursor: 0
    readonly property int selectedRow: selectable[Math.min(cursor, selectable.length - 1)]

    function label(key, v) {
        if (key === "peak") return Number(v) > 0 ? v + " nits" : "Not set";
        const list = choices[key] || [];
        const hit = list.find(c => c[0] === v);
        return hit ? hit[1] : (v === undefined ? "" : String(v));
    }
    function locked(r) { return r && values.mode === "auto" && autoKeys.indexOf(r.key) >= 0; }
    // TV Figures are used only when a film is converted to HDR10 (CB1 maps it): otherwise
    // they are marked as not needed, still editable (e.g. ready for another TV)
    readonly property var figureKeys: ["peak", "panel", "gamut"]
    function figuresIdle(r) { return r && loaded && figureKeys.indexOf(r.key) >= 0 && !effective.peak_needed; }
    function valueLabel(r) {
        if (!loaded || !r || r.kind !== "choice") return "";
        if (locked(r)) return label(r.key, effective[r.key]);
        let t = label(r.key, values[r.key]);
        if (r.key === "peak" && !(Number(values.peak) > 0) && effective.edid_peak > 0)
            t += " · TV declares " + effective.edid_peak;
        return (figuresIdle(r) ? "Not needed for this TV   " : "") + "‹   " + t + "   ›";
    }
    // step: +1 / -1 through the choices
    function change(i, step) {
        const r = rows[i];
        if (!r || r.kind !== "choice" || !loaded || locked(r)) return;
        const list = r.key === "peak" ? peaks.map(String) : (choices[r.key] || []).map(c => c[0]);
        if (!list.length) return;
        const cur = r.key === "peak" ? String(values.peak) : values[r.key];
        const at = list.indexOf(cur);
        const v = list[((at < 0 ? 0 : at) + step + list.length) % list.length];
        const nv = Object.assign({}, values);
        nv[r.key] = r.key === "peak" ? Number(v) : v;
        values = nv;
        queue.push([r.key, v]);
        if (!setProc.running) saveNext();
    }
    // Writes run one at a time (fast key presses queue up); then the effective choices reload.
    property var queue: []
    function saveNext() {
        const w = queue.shift();
        if (!w) { getProc.running = true; return; }
        setProc.command = ["act1-dv", "set", w[0], w[1]];
        setProc.running = true;
    }

    Process {
        id: getProc
        command: ["act1-dv", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    page.values = d.values; page.choices = d.choices; page.effective = d.effective;
                    page.tv = d.tv; page.peaks = d.peaks; page.loaded = true;
                } catch (e) { page.loaded = false; }
            }
        }
    }
    Process { id: setProc; onExited: page.saveNext() }

    onVisibleChanged: if (visible) { cursor = 0; getProc.running = true; }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        if (k === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (k === Qt.Key_Down) cursor = Math.min(selectable.length - 1, cursor + 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space || k === Qt.Key_Right) change(selectedRow, 1);
        else if (k === Qt.Key_Left) change(selectedRow, -1);
        else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) page.back();
        else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 130 }
        text: "Dolby Vision and HDR10+ Settings"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    // below the heading: beside it there is no room for both (1000 px)
    Text {
        id: subheading
        anchors { left: list.left; top: heading.bottom; topMargin: 10 }
        leftPadding: 4
        text: "Jellyfin and Plex · applied at their next start"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }

    onSelectedRowChanged: {
        if (rows[selectedRow - 1] && rows[selectedRow - 1].kind === "header")
            list.positionViewAtIndex(selectedRow - 1, ListView.Contain);
        list.positionViewAtIndex(selectedRow, ListView.Contain);
    }
    ListView {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: subheading.bottom; topMargin: 16
                  bottom: helpText.top; bottomMargin: 16 }
        width: 1000
        spacing: 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: page.rows
        delegate: MenuRow {
            required property var modelData
            required property int index
            width: list.width
            height: header ? 40 : 60
            header: modelData.kind === "header"
            icon: modelData.icon || ""
            title: modelData.kind === "info"
                   ? (!page.loaded ? "…" : page.effective.why || "TV not recognised")
                   : modelData.title
            trailing: page.valueLabel(modelData)
            opacity: page.locked(modelData) || page.figuresIdle(modelData) ? 0.6 : 1
            trailingColor: page.selectedRow === index && !page.locked(modelData) ? Theme.text : Theme.textDim
            active: page.selectedRow === index
            onClicked: { if (modelData.kind === "choice") { page.cursor = page.selectable.indexOf(index); page.change(index, 1); } }
        }
    }

    Text {
        id: helpText
        anchors { horizontalCenter: parent.horizontalCenter; bottom: hint.top; bottomMargin: 16 }
        width: 1000
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: page.locked(page.rows[page.selectedRow])
              ? "Chosen by Automatic for this TV. Switch Playback to Manual to choose it yourself: Manual starts from these choices."
              : page.figuresIdle(page.rows[page.selectedRow])
              ? "Not needed for this TV: it maps the picture itself (Dolby Vision or HDR10+). Used only when films are converted to HDR10, where CB1 maps them."
              : page.rows[page.selectedRow] ? page.rows[page.selectedRow].help : ""
        color: Theme.textDim
        font { family: Theme.font; pixelSize: 20 }
    }
    Text {
        id: hint
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 72 }
        text: "↑  ↓  to select   ·   Enter or  ←  →  to change   ·   Esc to go back"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }
}
