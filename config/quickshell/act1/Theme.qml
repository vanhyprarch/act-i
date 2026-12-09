// Act I — shared colours and fonts.
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    // bgTop/bgBottom: also in tools/act1-menu-background (dithered background image)
    readonly property color bgTop:      "#10131a"
    readonly property color bgBottom:   "#050608"
    readonly property color card:       "#11141b"
    readonly property color cardActive: "#1b2130"
    readonly property color border:     "#222836"
    readonly property color accent:     "#7aa2ff"
    readonly property color text:       "#f2f2f2"
    readonly property color textDim:    "#b7bdc8"
    readonly property color textMuted:  "#6f7889"
    readonly property color ok:         "#7ee2a8"
    readonly property color warn:       "#f2c46d"

    readonly property string font:  "Inter"
    readonly property string icons: "Material Symbols Rounded"
}
