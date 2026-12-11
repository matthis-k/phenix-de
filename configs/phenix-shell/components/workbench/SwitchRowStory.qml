import QtQuick
import ".." as Components

Components.DashboardSwitchRow {
    id: root
    property bool modelChecked: false
    property bool acceptChanges: true
    checked: modelChecked
    onToggled: function(requested) { if (acceptChanges) modelChecked = requested; }
}
