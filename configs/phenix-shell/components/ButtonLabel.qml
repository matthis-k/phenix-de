import QtQuick
import qs.services

Item {
    id: root

    property alias text: label.text
    property alias color: label.color
    readonly property bool truncated: label.truncated
    implicitWidth: label.implicitWidth + Config.spacing.xs * 2
    implicitHeight: label.implicitHeight + Config.spacing.xs

    Text {
        id: label
        anchors {
            left: parent.left
            right: parent.right
            leftMargin: Config.spacing.xs
            rightMargin: Config.spacing.xs
            verticalCenter: parent.verticalCenter
        }
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        font.pixelSize: 13
        font.bold: true
    }
}
