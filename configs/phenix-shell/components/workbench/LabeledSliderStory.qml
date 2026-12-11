import QtQuick
import ".." as Components

Components.LabeledSlider {
    id: root
    property real modelValue: 50
    property bool acceptChanges: true
    value: modelValue
    valueText: Math.round(previewValue) + "%"
    onValueCommitted: function(requested) { if (acceptChanges) modelValue = requested; }
}
