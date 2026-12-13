// Pure presentation queries. No transport-specific calls or identity guessing.
var actions = [
    {id:'extend', tab:'displays', title:'Extend display', icon:'video-display-symbolic', description:'Use as a second screen', session:true},
    {id:'mirror', tab:'displays', title:'Mirror display', icon:'video-display-symbolic', description:'Show the same desktop', session:true},
    {id:'send', tab:'devices', title:'Send files', icon:'document-send-symbolic', description:'Transfer selected files', session:false},
    {id:'control', tab:'devices', title:'Control device', icon:'input-mouse-symbolic', description:'View and control its desktop', session:true},
    {id:'input', tab:'devices', title:'Share keyboard and mouse', icon:'input-keyboard-symbolic', description:'Use input across devices', session:true},
    {id:'browse', tab:'devices', title:'Browse files', icon:'folder-symbolic', description:'Open its shared files', session:false},
    {id:'ring', tab:'devices', title:'Find device', icon:'audio-volume-high-symbolic', description:'Ring the device', session:false}
];
function action(id) { return actions.find(a => a.id === id); }
function device(devices, id) { return devices.find(d => d.id === id); }
function capability(d, id) { return d ? d.capabilities.find(c => c.id === id) : undefined; }
function targets(devices, id) { return devices.filter(d => !!capability(d,id)).sort((a,b) => Number(ready(b,id))-Number(ready(a,id)) || Number(b.trusted)-Number(a.trusted) || a.name.localeCompare(b.name)); }
function ready(d, id) { var c=capability(d,id); return !!(c && c.state === 'ready' && d.online); }
function deviceActions(d, tab) { return actions.filter(a => capability(d,a.id) && (!tab || a.tab === tab)); }
function route(id, deviceId) { var a=action(id); if(!a) return null; return {tab:a.tab, view:deviceId?'setup':'targets', action:id, device:deviceId||''}; }
function key(deviceId, actionId) { return deviceId+'::'+actionId; }
function canStart(devices, sessions, deviceId, actionId) {
    var d=device(devices,deviceId), a=action(actionId);
    if (!a || !ready(d,actionId)) return false;
    return !sessions.some(s => s.device===deviceId && (s.action===actionId || (a.tab==='displays' && action(s.action).tab==='displays')));
}
