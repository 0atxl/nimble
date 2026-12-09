import QtQuick
import QtQuick.Controls

Button {
    id: control

    property bool primary: false
    property bool darkMode: true
    property color labelColor: darkMode ? "#eeeeee" : "#222324"
    property color activeColor: "#428bca"
    property real textScale: 1
    property string formattedText: ""

    // Choose the higher-contrast text for the fill actually shown in each state.
    function linearChannel(value) {
        return value <= 0.04045 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4);
    }

    function lightFill(fill) {
        const luminance = 0.2126 * linearChannel(fill.r) + 0.7152 * linearChannel(fill.g)
                        + 0.0722 * linearChannel(fill.b);
        return luminance > 0.17913;
    }

    readonly property color accentBase: Qt.tint(darkMode ? "#1a1a1a" : "#ffffff", activeColor)
    readonly property color accentInk: lightFill(accentBase) ? "black" : "white"
    readonly property color accentFill: Qt.tint(accentBase,
        Qt.rgba(accentInk.r, accentInk.g, accentInk.b, down ? 0.18 : hovered ? 0.09 : 0))

    readonly property color accentText: lightFill(accentFill) ? "black" : "white"

    leftPadding: 16
    rightPadding: 16
    topPadding: 7
    bottomPadding: 7

    hoverEnabled: true

    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()

    contentItem: Label {
        text: control.formattedText.length > 0 ? control.formattedText : control.text
        textFormat: control.formattedText.length > 0 ? Text.StyledText : Text.PlainText
        color: control.primary ? control.accentText : control.labelColor
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.family: "Geist"
        font.pixelSize: Math.round(12 * control.textScale)
    }

    background: Rectangle {
        implicitWidth: 88
        implicitHeight: 34
        radius: 0
        color: control.primary
            ? control.accentFill
            : control.down
                ? (control.darkMode ? "#2a2a2a" : "#dedede")
                : control.hovered
                    ? (control.darkMode ? "#242424" : "#eeeeee")
                    : (control.darkMode ? "#202020" : "#f6f6f6")
        border.width: control.visualFocus ? 2 : 1
        border.color: control.activeFocus
            ? (control.primary ? control.accentText : control.labelColor)
            : control.primary
                ? Qt.tint(control.accentBase, Qt.rgba(control.accentInk.r, control.accentInk.g, control.accentInk.b, 0.25))
                : (control.darkMode ? "#424242" : "#c8c8c8")
    }
}
