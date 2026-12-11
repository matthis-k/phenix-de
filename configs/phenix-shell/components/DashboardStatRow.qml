import QtQuick
import QtQuick.Layouts
import qs.services

RowLayout {
    id: root
    Layout.fillWidth: true
    spacing: Config.spacing.xs

    property string label: ""
    property string valueText: ""
    property real percent: 0
    property color rowColor: Config.styling.text0
    property color percentColor: Config.styling.text0
    readonly property bool important: percent >= 75

    Text {
        Layout.fillWidth: true
        text: root.label
        color: root.important ? root.percentColor : root.rowColor
        font.pixelSize: 13
        font.bold: root.important
        elide: Text.ElideRight
    }

    Text {
        Layout.preferredWidth: 150
        Layout.minimumWidth: 0
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignRight
        text: root.valueText
        color: root.rowColor
        font.pixelSize: 13
        font.bold: root.important
        font.family: "monospace"
    }

    Text {
        Layout.preferredWidth: 48
        horizontalAlignment: Text.AlignRight
        text: root.percent >= 0 ? `${Math.round(root.percent)}%` : "-"
        color: root.percentColor
        font.pixelSize: 13
        font.bold: true
    }
}
