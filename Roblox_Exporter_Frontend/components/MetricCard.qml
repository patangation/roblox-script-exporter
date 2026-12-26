import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: card

    property string title: ""
    property string value: "—"
    property color tint: "#39c5dc"

    implicitHeight: 76
    implicitWidth: 132

    Rectangle {
        anchors.fill: parent
        radius: 9
        color: "#192839"
        border.color: "#2b3f52"
    }
    Rectangle {
        width: 3
        height: parent.height - 22
        anchors.left: parent.left
        anchors.leftMargin: 1
        anchors.verticalCenter: parent.verticalCenter
        radius: 2
        color: card.tint
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 13
        anchors.rightMargin: 10
        spacing: 3
        Label {
            Layout.fillWidth: true
            text: card.title
            color: "#8ea2b4"
            font.pixelSize: 10
            elide: Text.ElideRight
        }
        Label {
            Layout.fillWidth: true
            text: card.value
            color: "#e8f0f6"
            font.pixelSize: 18
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
    }
}
