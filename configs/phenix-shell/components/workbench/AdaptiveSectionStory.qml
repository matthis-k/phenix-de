import QtQuick
import QtQuick.Layouts
import ".." as Components
import qs.services

Item {
    id: root
    property bool globalMode: false
    property bool available: true
    property bool domainVisible: true
    property real usage: 42
    readonly property var workbenchObservations: ({
        visible: section.visible, detailed:section.detailed,
        exposure:observation.exposure, severity:observation.severity,
        delegate:section.loadedDelegate ? section.loadedDelegate.objectName : ""
    })
    implicitWidth:320
    implicitHeight:Math.max(100,section.implicitHeight)
    QtObject { id:presentation; readonly property bool detailed:root.globalMode }
    Components.UsageDashboardObservation {
        id:observation
        key:"fixture"
        available:root.available
        primaryPercent:root.usage
        secondaryEnabled:false
        primaryLabel:"CPU"
    }
    Components.AdaptiveDashboardSection {
        id:section
        width:root.width
        title:"CPU"
        domainVisible:root.domainVisible
        presentationController:presentation
        observation:observation
        overviewDelegate: Component { Text { objectName:"summary"; text:"CPU"; color:Config.styling.text0 } }
        promotedDelegate: Component { Text { objectName:"promoted"; text:"High usage · "+root.usage+"%"; color:Config.styling.warning } }
        detailedDelegate: Component { Text { objectName:"detailed"; text:"CPU · "+root.usage+"% · 8 cores"; color:Config.styling.text0 } }
    }
}
