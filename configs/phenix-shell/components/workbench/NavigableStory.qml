import QtQuick
import QtQuick.Layouts
import ".." as Components
import qs.services

Components.NavigableSectionHeader {
    id:root
    property bool allowNavigation:true
    property int navigationCount:0
    property string lastTab:""
    property bool globalMode:false
    property QtObject presentation: QtObject { readonly property bool detailed:root.globalMode }
    presentationController: presentation
    screenState: allowNavigation ? adapter : null
    targetTab:"wifi"
    property QtObject adapter: QtObject {
        function openDashboard(tab) {
            root.navigationCount++;
            root.lastTab=tab;
        }
    }
    Text {
        Layout.fillWidth:true
        color:Config.styling.text0
        text:root.detailed?"Wi-Fi · Connected · 866 Mbps":"Connected"
    }
}
