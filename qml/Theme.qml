pragma Singleton
import QtQuick

QtObject {
    // Base
    readonly property color bg:          "#0A0F16"
    readonly property color bgElevated:  "#121A24"
    readonly property color surface:     "#161E29"
    readonly property color surfaceAlt:  "#1B2532"
    readonly property color surfaceHover:"#243142"
    readonly property color border:      "#2A3747"
    readonly property color borderSubtle:"#10FFFFFF"

    // Text
    readonly property color text:        "#F2F6FA"
    readonly property color muted:       "#9AA8B7"
    readonly property color faint:       "#6E7C8D"
    readonly property color error:       "#FF6F7D"

    // Accent / states
    readonly property color accent:      "#6CD3FF"
    readonly property color accentStrong:"#3CB6E8"
    readonly property color accentSoft:  "#16384A"
    readonly property color success:     "#43D68A"
    readonly property color warning:     "#7AFEAE"
    readonly property color danger:      "#FF6F7D"

    // Glass tokens
    readonly property color glass:       "#D81A2431"
    readonly property color glassStrong: "#D8202C3B"
    readonly property color glassStroke: "#14FFFFFF"
    readonly property color glassStrokeStrong: "#24FFFFFF"
    readonly property color inputBg:     "#CC101822"

    readonly property int radius: 14
    readonly property int spacing: 12
    readonly property string fontFamily: "Inter, SF Pro Text, Cantarell, Noto Sans, sans-serif"
}
