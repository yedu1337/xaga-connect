pragma Singleton
import QtQuick

QtObject {
    readonly property color bg:          "#0B0F14"
    readonly property color surface:     "#131A22"
    readonly property color surfaceAlt:  "#1A232D"
    readonly property color surfaceHover:"#22303D"
    readonly property color border:      "#243040"
    readonly property color text:        "#E6EDF3"
    readonly property color muted:       "#8B98A9"
    readonly property color faint:       "#5A6878"
    readonly property color accent:      "#4CC2FF"
    readonly property color accentSoft:  "#12303F"
    readonly property color success:     "#3FB950"
    readonly property color warning:     "#D29922"
    readonly property color danger:      "#F85149"

    readonly property int radius: 12
    readonly property int spacing: 14
    readonly property string fontFamily: "Inter, Cantarell, Noto Sans, sans-serif"
}
