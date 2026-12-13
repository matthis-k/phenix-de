pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.services
import qs.components
import "DeviceModel.js" as Model

DashboardPage {
    id: root
    required property string pageId
    required property var backend
    required property var navigation
    readonly property var route: navigation.current.tab === pageId ? navigation.current : ({view:'home'})
    readonly property var selected: Model.device(backend.devices,route.device)
    readonly property var selectedAction: Model.action(route.action)
    readonly property var cap: Model.capability(selected,route.action)
    property string placement: 'Right'
    property bool allowInput: false
    property bool confirmed: false
    onRouteChanged: { placement='Right'; allowInput=false; confirmed=false; }
    scrollable: true
    accentRole: pageId
    title: route.view==='profile' && selected ? selected.name : selectedAction ? selectedAction.title : pageId==='displays' ? qsTr('Displays') : qsTr('Devices')
    subtitle: qsTr('Prototype · simulated devices')
    function closeLocalView() { return route.view !== 'home' && navigation.back(); }
    function openDevice(d) { navigation.open({tab:pageId,view:'profile',device:d.id}); }
    function label(d) { return d.battery === null || !d.online ? '' : d.battery+'%'; }
    function hint(d) { return d.online ? d.connection : qsTr('Offline'); }
    headerAccessory: route.view==='home' ? null : backButton
    Component {
        id: backButton
        DashboardIconButton {
            iconName: 'go-previous-symbolic'
            accessibleName: qsTr('Back')
            onClicked: root.navigation.back()
        }
    }
    DashboardSection {
        title: qsTr('Active sessions')
        visible: root.route.view==='home' && root.backend.sessions.some(s=>Model.action(s.action).tab===root.pageId)
        Repeater {
            model: root.backend.sessions.filter(s=>Model.action(s.action).tab===root.pageId)
            DashboardListRow {
                required property var modelData
                title: Model.device(root.backend.devices,modelData.device)?.name || qsTr('Device')
                subtitle: Model.action(modelData.action).title
                iconName: Model.action(modelData.action).icon
                status: qsTr('Stop')
                accessibleName: qsTr('Stop %1').arg(title)
                onClicked: root.backend.stop(modelData.id)
            }
        }
    }
    DashboardSection {
        visible: root.pageId==='displays' && root.route.view==='home'
        title: qsTr('Local displays')
        DashboardListRow { title: qsTr('Laptop display'); subtitle: qsTr('1920 × 1080 · simulated'); iconName:'video-display-symbolic'; enabled:false }
    }
    DashboardSection {
        title: qsTr('Actions')
        visible: root.route.view==='home'
        Repeater {
            model: Model.actions.filter(a=>a.tab===root.pageId)
            DashboardListRow {
                required property var modelData
                title: modelData.title
                subtitle: modelData.description
                iconName: modelData.icon
                status: String(Model.targets(root.backend.devices,modelData.id).filter(d=>Model.ready(d,modelData.id)).length)
                onClicked: root.navigation.choose(modelData.id,'')
            }
        }
    }
    DashboardSection {
        title: root.route.view==='targets' ? qsTr('Compatible devices') : root.pageId==='displays' ? qsTr('Remote displays') : qsTr('Known devices')
        visible: root.route.view==='home' || root.route.view==='targets'
        Repeater {
            model: root.route.view==='targets' ? Model.targets(root.backend.devices,root.route.action) : root.backend.devices.filter(d=>root.pageId==='devices'||Model.deviceActions(d,'displays').length)
            DashboardListRow {
                required property var modelData
                title: modelData.name
                subtitle: root.hint(modelData)
                status: root.label(modelData)
                iconName: modelData.icon
                enabled: root.route.view!=='targets' || Model.ready(modelData,root.route.action)
                onClicked: root.route.view==='targets' ? root.navigation.choose(root.route.action,modelData.id) : root.openDevice(modelData)
            }
        }
        Text {
            visible: root.route.view==='targets' && Model.targets(root.backend.devices,root.route.action).length===0
            text: qsTr('No compatible devices discovered.')
            color: Config.styling.text2
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }
    DashboardSection {
        title: qsTr('Device details')
        visible: root.route.view==='profile' && !!root.selected
        DashboardListRow { title: root.selected?.name || ''; subtitle: root.selected ? root.hint(root.selected) : ''; status: root.selected ? root.label(root.selected) : ''; iconName: root.selected?.icon || ''; enabled:false }
    }
    Repeater {
        model: root.route.view==='profile' ? ['displays','devices'] : []
        DashboardSection {
            id: domainSection
            required property string modelData
            visible: Model.deviceActions(root.selected,modelData).length>0
            title: modelData==='displays'?qsTr('Displays'):qsTr('Devices')
            Repeater {
                model: Model.deviceActions(root.selected,domainSection.modelData)
                DashboardListRow {
                    required property var modelData
                    title: modelData.title
                    subtitle: Model.ready(root.selected,modelData.id)?modelData.description:qsTr('Currently unavailable')
                    iconName: modelData.icon
                    enabled: Model.ready(root.selected,modelData.id)
                    onClicked: root.navigation.choose(modelData.id,root.selected.id)
                }
            }
        }
    }
    DashboardSection {
        visible: root.route.view==='setup' && !!root.selected && !!root.selectedAction
        title: root.selected?.name || ''
        subtitle: root.selected?.connection || ''
        Text { text: root.selectedAction?.description || ''; color:Config.styling.text0; Layout.fillWidth:true; wrapMode:Text.WordWrap }
        // Placement preview: standard Qt items, colors taken from Phenix.
        Item {
            Layout.fillWidth:true
            Layout.preferredHeight: 116
            visible: root.route.action==='extend'||root.route.action==='input'
            Rectangle {
                width: parent.width*0.43; height:45; radius:Config.styling.shapeRadius
                x: root.placement==='Right'?0:root.placement==='Left'?parent.width-width:parent.width*0.285
                y: root.placement==='Above'?65:root.placement==='Below'?5:35
                color:Config.styling.bg3
                Text { anchors.centerIn:parent; text:qsTr('Laptop'); color:Config.styling.text0 }
            }
            Rectangle {
                width: parent.width*0.36; height:40; radius:Config.styling.shapeRadius
                x: root.placement==='Left'?0:root.placement==='Right'?parent.width-width:parent.width*0.32
                y: root.placement==='Above'?5:root.placement==='Below'?65:37
                color:Config.styling.bg2; border.color:root.accentColor
                Text { anchors.centerIn:parent; text:qsTr('Remote'); color:Config.styling.text0 }
            }
        }
        ComboBox {
            Layout.fillWidth:true
            visible: root.route.action==='extend'||root.route.action==='input'
            model:['Right','Left','Above','Below']
            currentIndex:model.indexOf(root.placement)
            onActivated: root.placement=currentText
            Accessible.name:qsTr('Display or input position')
        }
        CheckBox {
            visible: !!root.cap?.input
            text:qsTr('Allow touch input')
            checked:root.allowInput
            onToggled:root.allowInput=checked
        }
        CheckBox {
            visible: root.route.action==='control'||root.route.action==='input'||root.route.action==='send'
            text:root.route.action==='send'?qsTr('Select example file (demo)'):qsTr('Simulate remote authorization')
            checked:root.confirmed
            onToggled:root.confirmed=checked
        }
        DashboardListRow {
            title: qsTr('Connection: automatic')
            subtitle:qsTr('Backend chooses a compatible transport')
            iconName:'network-transmit-receive-symbolic'
            enabled:false
        }
        Button {
            Layout.fillWidth:true
            text:root.selectedAction?.session ? qsTr('Start simulated session') : qsTr('Simulate action')
            enabled: !!root.selected && !!root.selectedAction && Model.canStart(root.backend.devices,root.backend.sessions,root.selected.id,root.selectedAction.id) && (!['control','input','send'].includes(root.route.action)||root.confirmed)
            onClicked: {
                if(root.backend.start(root.selected.id,root.selectedAction.id,{placement:root.placement,allowInput:root.allowInput,confirmed:root.confirmed})) root.navigation.reset(root.pageId);
            }
        }
    }
    Text { visible:root.backend.feedback!==''; text:root.backend.feedback; color:Config.styling.text2; wrapMode:Text.WordWrap; Layout.fillWidth:true }
}
