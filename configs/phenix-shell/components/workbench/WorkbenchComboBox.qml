import QtQuick
import QtQuick.Controls.Basic
import qs.services

ComboBox {
    id: root
    implicitHeight: 34
    palette.button:Config.styling.bg3
    palette.buttonText:Config.styling.text0
    palette.base:Config.styling.bg2
    palette.text:Config.styling.text0
    palette.highlight:Config.styling.selectionBackgroundActive
    palette.highlightedText:Config.styling.selectionText
    indicator: Text {
        x:root.width-width-10
        y:(root.height-height)/2
        text:"▾"
        font.pixelSize:14
        color:Config.styling.text1
    }
    background: Rectangle {
        color:root.down ? Config.styling.bg4 : Config.styling.bg3
        radius:Config.styling.radius
        border.color:root.visualFocus ? Config.styling.primaryAccent : Config.styling.bg4
        border.width:1
    }
}
