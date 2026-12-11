import QtQuick
import QtQuick.Layouts
import qs.services

RowLayout {
    id: root

    property string iconName: "audio-volume-high-symbolic"
    property color iconColor: Config.styling.text0
    property real iconSize: 20
    property alias from: level.from
    property alias to: level.to
    property alias value: level.value
    property alias stepSize: level.stepSize
    property alias valueText: level.valueText
    property alias sliderFocusPolicy: level.sliderFocusPolicy
    property alias accentColor: level.accentColor
    property alias valueTextWidth: level.valueTextWidth
    property alias accessibleName: level.accessibleName

    signal iconClicked
    signal valueModified(real value)
    signal valueCommitted(real value)

    spacing: Config.spacing.sm

    function controlGeometry() { return level.controlGeometry(); }

    ActionButton {
        objectName: "mute"
        Layout.preferredWidth: root.iconSize
        Layout.preferredHeight: root.iconSize
        highlightThickness: 0
        accessibleName: qsTr("Toggle mute")
        contentItem: Icon {
            iconName: root.iconName
            color: root.iconColor
            implicitSize: root.iconSize
        }
        onClicked: root.iconClicked()
    }

    InlineValueSlider {
        id: level
        Layout.fillWidth: true
        accessibleName: qsTr("Volume")
        onValueModified: requested => root.valueModified(requested)
        onValueCommitted: requested => root.valueCommitted(requested)
    }
}
