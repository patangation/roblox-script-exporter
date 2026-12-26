import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: card

    default property alias content: body.data
    property string title: ""
    property string subtitle: ""
    property int inset: 18

    implicitHeight: body.implicitHeight + inset * 2
    implicitWidth: 320

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: "#142131"
        border.color: "#28394a"
    }

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: card.inset
        spacing: 12

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            Label {
                Layout.fillWidth: true
                text: card.title
                color: "#e5edf4"
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }
            Label {
                Layout.fillWidth: true
                visible: card.subtitle.length > 0
                text: card.subtitle
                color: "#8398aa"
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }
}
