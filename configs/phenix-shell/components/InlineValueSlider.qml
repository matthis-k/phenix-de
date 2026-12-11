import QtQuick
import QtQuick.Layouts
import qs.services

RowLayout {
    id: root

    property alias from: slider.from
    property alias to: slider.to
    property alias stepSize: slider.stepSize
    property alias value: slider.observedValue
    property alias accentColor: slider.accentColor
    property alias sliderFocusPolicy: slider.focusPolicy
    property alias valueText: valueLabel.text
    property real valueTextWidth: 42
    property string accessibleName: qsTr("Level")

    signal valueModified(real value)
    signal valueCommitted(real value)

    spacing: Config.spacing.sm

    function controlGeometry() { return slider.controlGeometry(); }

    ControlledSlider {
        id: slider
        Accessible.name: root.accessibleName
        Layout.fillWidth: true
        onValueModified: requested => root.valueModified(requested)
        onValueCommitted: requested => root.valueCommitted(requested)
    }

    Text {
        id: valueLabel
        Layout.preferredWidth: root.valueTextWidth
        Layout.minimumWidth: root.valueTextWidth
        Layout.maximumWidth: root.valueTextWidth
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        color: Config.styling.text2
        font.pixelSize: 11
        font.bold: true
    }
}
