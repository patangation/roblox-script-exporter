import QtQuick
import QtQuick.Controls

Button {
    id: button

    property string kind: "secondary"
    implicitHeight: 38
    leftPadding: 13
    rightPadding: 13
    font.pixelSize: 11
    font.weight: Font.DemiBold
    hoverEnabled: true

    contentItem: Text {
        text: button.text
        font: button.font
        color: !button.enabled ? "#66798b"
               : button.kind === "primary" ? "#07151d"
               : button.kind === "success" ? "#c7f5e3"
               : button.kind === "failed" ? "#ffd6d7"
               : button.kind === "danger" ? "#ffd6d7" : "#c6d3de"
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: 8
        color: !button.enabled ? "#1a2734"
               : button.kind === "primary" ? (button.down ? "#28a9c5" : button.hovered ? "#47d2e8" : "#33bdd5")
               : button.kind === "success" ? "#17392f"
               : button.kind === "failed" ? "#39232a"
               : button.kind === "danger" ? (button.down ? "#6d3039" : "#482832")
               : (button.down ? "#293d50" : button.hovered ? "#24384b" : "#1d2e40")
        border.color: !button.enabled ? "#293746"
                      : button.kind === "primary" ? "#49d0e7"
                      : button.kind === "success" ? "#39886e"
                      : button.kind === "failed" ? "#a95357"
                      : button.kind === "danger" ? "#8c4a52" : "#354b5e"
        Behavior on color {
            ColorAnimation { duration: 120 }
        }
    }
}
