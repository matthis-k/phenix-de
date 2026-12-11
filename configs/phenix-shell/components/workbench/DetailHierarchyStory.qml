import QtQuick
import QtQuick.Layouts
import ".." as Components
import qs.services

Item {
    id: root
    property bool globalMode: false
    property bool parentLocal: false
    property bool childLocal: false
    readonly property var workbenchObservations: ({
        parentDetailed: parentSection.detailed, parentForced: parentSection.forcedDetailed,
        parentLocal: parentSection.localDetailed, childDetailed: childSection.detailed,
        childForced: childSection.forcedDetailed, childLocal: childSection.localDetailed
    })
    implicitWidth: 340
    implicitHeight: parentSection.implicitHeight
    QtObject { id: presentation; readonly property bool detailed: root.globalMode }
    Components.DashboardSection {
        id: parentSection
        objectName:"parent"
        width:root.width
        title:"System"
        presentationController:presentation
        Component.onCompleted: localDetailed=root.parentLocal
        showDetailToggle:true
        Components.DashboardSection {
            id:childSection
            objectName:"child"
            title:"CPU"
            presentationController:presentation
            inheritedDetailed:parentSection.detailed
            Component.onCompleted: localDetailed=root.childLocal
            showDetailToggle:true
            Text {
                Layout.fillWidth:true
                color:Config.styling.text0
                text:childSection.detailed?"CPU · 42% · 8 cores":"CPU · 42%"
                elide:Text.ElideRight
            }
        }
    }
}
