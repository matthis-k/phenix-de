import QtQml
import "DeviceModel.js" as Model

// Deliberately fake. Swap for an adapter with the same property/method contract.
QtObject {
    id: root
    readonly property bool simulated: true
    property var devices: [
        {id:'tablet', name:'Galaxy Tab', icon:'computer-tablet-symbolic', battery:82, online:true, trusted:true, connection:'USB · Wi-Fi', capabilities:[{id:'extend',state:'ready',input:true},{id:'mirror',state:'ready',input:true},{id:'send',state:'ready'},{id:'input',state:'ready'},{id:'browse',state:'ready'}]},
        {id:'phone',name:'Android phone',icon:'phone-symbolic',battery:64,online:true,trusted:true,connection:'Wi-Fi',capabilities:[{id:'send',state:'ready'},{id:'control',state:'ready'},{id:'ring',state:'ready'},{id:'browse',state:'ready'}]},
        {id:'tv',name:'Living room TV',icon:'video-display-symbolic',battery:null,online:true,trusted:false,connection:'Wireless display',capabilities:[{id:'mirror',state:'ready',input:false}]},
        {id:'pc',name:'Desktop PC',icon:'computer-symbolic',battery:null,online:false,trusted:true,connection:'Offline',capabilities:[{id:'send',state:'unavailable'},{id:'control',state:'unavailable'},{id:'input',state:'unavailable'}]}
    ]
    property var sessions: []
    property string feedback: ''
    function start(deviceId, actionId, options) {
        if (!Model.canStart(devices,sessions,deviceId,actionId)) {
            feedback = qsTr('Demo: action unavailable or already active.');
            return false;
        }
        var a=Model.action(actionId);
        if (a.session) sessions = sessions.concat([{id:Model.key(deviceId,actionId),device:deviceId,action:actionId,options:options,state:'active'}]);
        feedback = qsTr('Simulated: %1').arg(a.title);
        return true;
    }
    function stop(sessionId) { sessions=sessions.filter(s=>s.id!==sessionId); feedback=qsTr('Simulated session stopped.'); }
}
