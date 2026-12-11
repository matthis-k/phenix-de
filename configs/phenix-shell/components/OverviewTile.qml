import QtQuick
import QtQuick.Layouts
import qs.services

ActionButton {
    id: root

    required property string label
    required property string symbol
    property string status: ""
    property color statusColor: Config.styling.text1

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    Layout.preferredWidth: 1
    implicitHeight: 64
    backgroundColor: Config.styling.bg1
    accessibleName: label
    accessibleDescription: status
    toolTipText: label + ": " + status

    contentItem: RowLayout {
        spacing: Config.spacing.xs

        Item { Layout.preferredWidth: Config.spacing.xxs }
        Icon {
            iconName: root.symbol
            color: root.statusColor
            implicitSize: 24
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: Config.spacing.xxs

            Text {
                Layout.fillWidth: true
                text: root.label
                color: Config.styling.text0
                font.pixelSize: 13
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: root.status
                color: root.statusColor
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }

        Item { Layout.preferredWidth: Config.spacing.xxs }
    }
}
