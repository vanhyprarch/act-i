// Act I — main menu (Quickshell 0.3)
// Full-screen layer surface. Pages: home (app tiles Jellyfin / Plex / Moonlight +
// settings + power buttons), Settings → Device Settings (Bluetooth
// controllers, video, audio, network, system time) and Jellyfin and Plex (with Dolby Vision and HDR10+ Settings), Kodi. Keyboard driven.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    property string page: "home"          // home | info | addapp | settings | device | media | apphdr | apps | bluetooth | video | audio | network | keyboard | time | kernel
    property string status: ""
    // Hide the menu whenever an app window exists (Moonlight, YouTube, apps added
    // from Flathub), however it was started: tracking only our own Processes
    // breaks if the menu restarts. The menu itself is a layer surface, not a window.
    readonly property bool moonlightRunning: moonlight.running ||
        ToplevelManager.toplevels.values.some(t => t.appId === "com.moonlight_stream.Moonlight")
    readonly property bool youtubeRunning:
        ToplevelManager.toplevels.values.some(t => t.appId === "rocks.shy.VacuumTube")
    readonly property bool appRunning: moonlight.running || ToplevelManager.toplevels.values.length > 0
    onAppRunningChanged: if (appRunning) status = ""

    // No "Starting…" / "Shutting down…" lines under the home (user): the status line
    // only reports failures.
    function launch(key) {
        if (["jellyfin", "plex", "kodi"].includes(key)) {
            kodi.command = ["act1-ctl", "kodi", key];
            kodi.running = true;
        } else if (key === "add") {
            page = "addapp";
        } else if (key.startsWith("app:")) {
            if (appRunning || userApp.running) return;
            userApp.command = ["act1-apps", "launch", key.slice(4)];
            userApp.running = true;
        } else if (key.startsWith("web:")) {
            if (appRunning || webApp.running) return;
            webApp.command = ["act1-webapps", "launch", key.slice(4)];
            webApp.running = true;
        } else if (key === "youtube") {
            if (youtubeRunning || youtube.running) return;
            youtube.running = true;
        } else if (key === "gaming") {
            if (moonlightRunning) return;
            moonlight.running = true;
        }
    }

    function power(action) {
        powerProc.command = ["act1-ctl", action];
        powerProc.running = true;
    }

    Process {
        id: powerProc
        onExited: code => { if (code !== 0) root.status = "Power action failed (exit " + code + ")"; }
    }

    // Hands the display over to Kodi (one Kodi data folder per app, see
    // act1-session kodi_app): act1-session restarts us afterwards.
    Process { id: kodi }

    Process {
        id: moonlight
        // act1-gaming hands the display over: Hyprland exits and act1-session
        // runs Moonlight directly on KMS (then restarts the menu).
        command: ["act1-gaming"]
        onExited: root.status = ""
    }

    // YouTube (VacuumTube, Flatpak) as a fullscreen window: bin/act1-youtube.
    // Leaving it (Back on YouTube's home → Exit, or the Home key) brings the menu back.
    Process {
        id: youtube
        command: ["act1-youtube"]
        onExited: root.status = ""
    }

    // Apps added from Flathub (Add App): bin/act1-apps keeps the window fullscreen;
    // holding Esc for 2 s closes it (config/hypr/hyprland.lua, bin/act1-close-app).
    Process {
        id: userApp
        onExited: root.status = ""
    }

    // Web apps (Settings → Apps → Web Apps): Google Chrome in kiosk mode, kept
    // fullscreen by bin/act1-webapps; Esc held for 2 s closes it like any app.
    Process {
        id: webApp
        onExited: root.status = ""
    }

    // Re-apply the audio channel setting (PipeWire HDMI profile) once the TV
    // is up, and cache its audio capabilities for Kodi/Moonlight.
    Process { id: audioApply; command: ["act1-audio", "apply"] }
    Timer { interval: 4000; running: true; onTriggered: audioApply.running = true }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // One menu window per screen, recreated on hotplug: the TV may still be
    // resyncing (no outputs) when Hyprland starts.
    Variants {
      model: Quickshell.screens
      PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        // Hide the menu while Moonlight or YouTube is up so it owns screen and input.
        visible: !root.appRunning
        color: Theme.bgBottom

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "act1-menu"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // Background: the Theme gradient, dithered (no banding) by
        // tools/act1-menu-background at the screen's resolution; the plain
        // gradient below shows only until/unless that image exists.
        Rectangle {
            anchors.fill: parent
            visible: bg.status !== Image.Ready
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.bgTop }
                GradientStop { position: 1.0; color: Theme.bgBottom }
            }
        }
        Image {
            id: bg
            anchors.fill: parent
            source: "file://" + (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache"))
                    + "/act1/menu-background.png"
            fillMode: Image.Stretch
            smooth: false            // 1:1 pixels at the screen's resolution
            cache: false
            asynchronous: true
        }

        Text {
            anchors { left: parent.left; top: parent.top; leftMargin: 96; topMargin: 72 }
            text: "Act I"
            color: Theme.text
            font { family: Theme.font; pixelSize: 56; weight: Font.Light; letterSpacing: 2 }
        }
        Text {
            anchors { right: parent.right; top: parent.top; rightMargin: 96; topMargin: 84 }
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: "#9aa3b2"
            font { family: Theme.font; pixelSize: 36; weight: Font.Light }
        }

        HomePage {
            anchors.fill: parent
            visible: root.page === "home"
            focus: visible
            status: root.status
            onLaunch: key => root.launch(key)
            onOpenSettings: root.page = "settings"
            onOpenInfo: root.page = "info"
            onPower: action => root.power(action)
        }
        InfoPage {
            anchors.fill: parent
            visible: root.page === "info"
            focus: visible
            onBack: root.page = "home"
        }
        SettingsPage {
            anchors.fill: parent
            visible: root.page === "settings"
            focus: visible
            title: "Settings"
            items: [
                { key: "apps", icon: "apps", title: "Apps",
                  subtitle: "Reorder, hide, remove and update apps; optional HDR" },
                { key: "device", icon: "devices", title: "Device Settings",
                  subtitle: "Bluetooth, video, audio, network, keyboard, time" },
                { key: "media", icon: "video_library", title: "Jellyfin and Plex",
                  subtitle: "Playback settings for Jellyfin and Plex" },
                { key: "kodisettings", iconSource: Qt.resolvedUrl("logos/kodi-icon.svg"), title: "Kodi",
                  subtitle: "Audio from Device Settings; reset Kodi" },
                { key: "update", icon: "deployed_code_update", title: "Update",
                  subtitle: "Check for a new version of Act I and install it" }
            ]
            onBack: root.page = "home"
            onOpen: key => root.page = key
        }
        SettingsPage {
            anchors.fill: parent
            visible: root.page === "device"
            focus: visible
            title: "Device Settings"
            items: [
                { key: "bluetooth", icon: "bluetooth", title: "Bluetooth",
                  subtitle: "Pair, connect and forget Bluetooth devices; interfaces on/off" },
                { key: "video", icon: "tv", title: "Video",
                  subtitle: "Resolution, frame rate and HDMI color format" },
                { key: "audio", icon: "volume_up", title: "Audio",
                  subtitle: "Output device, channels (2.0, 5.1, 7.1) and volume" },
                { key: "power", icon: "bedtime", title: "Power Options",
                  subtitle: "Sleep after a time without input; sleep button on the Home" },
                { key: "network", icon: "lan", title: "Network",
                  subtitle: "Wi-Fi networks; IPv4: automatic (DHCP) or manual" },
                { key: "keyboard", icon: "keyboard", title: "Keyboard",
                  subtitle: "Layout of the keyboards (Italian, English, German…)" },
                { key: "time", icon: "schedule", title: "System Time",
                  subtitle: "Time zone (the clock is set automatically)" }
            ]
            onBack: root.page = "settings"
            onOpen: key => root.page = key
        }
        MediaPage {
            anchors.fill: parent
            visible: root.page === "media"
            focus: visible
            onBack: root.page = "settings"
            onOpenPage: name => root.page = name
        }
        KodiPage {
            anchors.fill: parent
            visible: root.page === "kodisettings"
            focus: visible
            onBack: root.page = "settings"
        }
        UpdatePage {
            anchors.fill: parent
            visible: root.page === "update"
            focus: visible
            onBack: root.page = "settings"
        }
        AppHdrPage {
            anchors.fill: parent
            visible: root.page === "apphdr"
            focus: visible
            onBack: root.page = "apps"
        }
        WebAppsPage {
            anchors.fill: parent
            visible: root.page === "webapps"
            focus: visible
            onBack: root.page = "apps"
        }
        AppsPage {
            anchors.fill: parent
            visible: root.page === "apps"
            focus: visible
            onBack: root.page = "settings"
            onOpenPage: name => root.page = name
        }
        AddAppPage {
            anchors.fill: parent
            visible: root.page === "addapp"
            focus: visible
            onBack: root.page = "home"
        }
        BluetoothPage {
            anchors.fill: parent
            visible: root.page === "bluetooth"
            focus: visible
            onBack: root.page = "device"
        }
        VideoPage {
            anchors.fill: parent
            visible: root.page === "video"
            focus: visible
            onBack: root.page = "device"
        }
        AudioPage {
            anchors.fill: parent
            visible: root.page === "audio"
            focus: visible
            onBack: root.page = "device"
        }
        PowerPage {
            anchors.fill: parent
            visible: root.page === "power"
            focus: visible
            onBack: root.page = "device"
        }
        NetworkPage {
            anchors.fill: parent
            visible: root.page === "network"
            focus: visible
            onBack: root.page = "device"
        }
        KeyboardPage {
            anchors.fill: parent
            visible: root.page === "keyboard"
            focus: visible
            onBack: root.page = "device"
        }
        TimePage {
            anchors.fill: parent
            visible: root.page === "time"
            focus: visible
            onBack: root.page = "device"
        }
        DvSettingsPage {
            anchors.fill: parent
            visible: root.page === "dvsettings"
            focus: visible
            onBack: root.page = "media"
        }
      }
    }
}
