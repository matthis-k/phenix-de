import QtQml
import "DeviceModel.js" as Model

QtObject {
    id: root
    property var screenState: null
    property var current: ({tab:'',view:'home'})
    property var history: []
    function open(next) {
        var previous=current.tab ? current : {tab:screenState ? screenState.activeTab : next.tab,view:'home'};
        history=history.concat([previous]); current=next;
        if(screenState) screenState.openDashboard(next.tab);
    }
    function reset(tab) { history=[]; current={tab:tab,view:'home'}; }
    function back() {
        if (!history.length) return false;
        var next=history[history.length-1]; history=history.slice(0,-1); current=next;
        if(screenState) screenState.openDashboard(next.tab);
        return true;
    }
    function choose(action,device) { var next=Model.route(action,device); if(next) open(next); }
}
