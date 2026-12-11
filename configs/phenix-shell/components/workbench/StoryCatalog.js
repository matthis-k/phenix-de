.pragma library
.import "ComponentScenarios.js" as Scenarios

// Each story points to the production component (or a small fixture wrapper).
// Axes describe supported property combinations, not separate mock widgets.
// New components need only add a story with defaults, axes and observations.
function stories() {
    var items = [
        {id:"icon-button",title:"DashboardIconButton",source:"../DashboardIconButton.qml",
            defaults:{width:40,height:40,iconName:"system-search",fallbackIconName:"system-search",
                toolTipText:"Search",accessibleName:"Search",active:false,enabled:true,highlightSide:0},
            axes:{active:[false,true],enabled:[true,false],width:[28,40,64],iconName:["system-search","folder","nonexistent-phenix-icon"],highlightSide:[0,1,2,3],toolTipText:["Search",""]},
            observe:["enabled","active","hovered","pointerHovered","down","activeFocus","_toolTipShown"],interaction:"button",contained:true},
        {id:"small-button",title:"SmallButton",source:"../SmallButton.qml",
            defaults:{width:144,height:32,text:"Apply",enabled:true,active:false,toolTipText:"Apply changes"},
            axes:{text:["Apply","Long action label",""],enabled:[true,false],active:[false,true],width:[112,180],fillOnHover:[true,false]},
            observe:["enabled","active","hovered","pointerHovered","down","activeFocus","labelTruncated"],interaction:"button",contained:true},
        {id:"confirm-button",title:"ConfirmSmallButton",source:"../ConfirmSmallButton.qml",
            defaults:{width:144,height:32,text:"Remove",confirmText:"Confirm removal",confirmTimeoutMs:1600,enabled:true},
            axes:{enabled:[true,false],width:[144,200],text:["Remove","Reset settings"],confirmTimeoutMs:[700,1600]},
            observe:["enabled","confirming","hovered","down","activeFocus","labelTruncated"],interaction:"confirm",contained:true},
        {id:"slider",title:"StyledSlider",source:"../StyledSlider.qml",
            defaults:{width:240,height:32,from:0,to:100,value:50,stepSize:5,enabled:true},
            axes:{value:[0,50,100],enabled:[true,false],width:[120,240,360],stepSize:[1,5,20],handleSize:[12,20]},
            observe:["enabled","value","from","to","stepSize","pressed","visualPosition","activeFocus"]},
        {id:"switch",title:"DashboardToggleSwitch",source:"../DashboardToggleSwitch.qml",
            defaults:{width:58,height:28,checked:false,enabled:true},
            axes:{checked:[false,true],enabled:[true,false],width:[48,58,80]},
            observe:["enabled","checked","switchProgress","activeFocus"],interaction:"switch"},
        {id:"radial",title:"RadialMetric",source:"../RadialMetric.qml",
            defaults:{label:"CPU",iconName:"utilities-system-monitor",percent:42,detail:"8 cores",compact:false,emphasized:false},
            axes:{percent:[0,42,100],compact:[false,true],emphasized:[false,true],label:["CPU","Very long metric label"],detail:["","8 cores"]},
            observe:["percent","valueText","compact","emphasized"]},
        {id:"icon",title:"Icon",source:"../Icon.qml",
            defaults:{width:48,height:28,implicitSize:16,iconName:"folder"},
            axes:{width:[24,48,80],height:[16,28,48],implicitSize:[12,16,24,32],iconName:["folder","system-search","nonexistent-phenix-icon"]},
            observe:["renderedSize"],contained:true},
        {id:"badge",title:"Badge",source:"../Badge.qml",
            defaults:{text:"8"},
            axes:{text:["","8","128","Offline"],horizontalPadding:[2,8],verticalPadding:[2,5]},
            observe:["text","visible"]},
        {id:"empty",title:"EmptyState",source:"../EmptyState.qml",
            defaults:{title:"No results",description:"Try a shorter query.",iconName:"system-search-symbolic"},
            axes:{title:["No results","Nothing here"],description:["","Try a shorter query.","Check whether the device is connected."],iconName:["system-search-symbolic","dialog-information-symbolic"]},
            observe:["title","description"]},
        {id:"switch-row",title:"DashboardSwitchRow (controlled)",source:"SwitchRowStory.qml",
            defaults:{width:320,label:"Wi-Fi",subtitle:"Connected",iconName:"network-wireless-symbolic",modelChecked:false,acceptChanges:true,enabled:true,navigationEnabled:true},
            axes:{width:[200,320,400],modelChecked:[false,true],acceptChanges:[true,false],enabled:[true,false],navigationEnabled:[false,true],subtitle:["","Connected to office network"]},
            observe:["checked","modelChecked","enabled","acceptChanges","navigationEnabled"]},
        {id:"labeled-slider",title:"LabeledSlider (controlled)",source:"LabeledSliderStory.qml",
            defaults:{width:320,label:"Brightness",iconName:"display-brightness-symbolic",modelValue:50,stepSize:5,enabled:true,acceptChanges:true},
            axes:{width:[160,260,360],modelValue:[0,50,100],enabled:[true,false],acceptChanges:[true,false],label:["Brightness","Long display brightness setting"],stepSize:[1,5,10]},
            observe:["value","previewValue","modelValue","valueText","enabled","acceptChanges"]},
        {id:"dashboard-row",title:"DashboardListRow",source:"../DashboardListRow.qml",
            defaults:{width:320,title:"Network device",subtitle:"Connected",status:"100%",iconName:"network-wireless-symbolic",enabled:true},
            axes:{width:[180,320,400],title:["Wi-Fi","A very long network device name"],subtitle:["","Connected to network"],status:["","100%","Offline"],iconName:["","network-wireless-symbolic"],enabled:[true,false]},
            observe:["hasIcon","hasStatus","hasAccessory","enabled"],interaction:"button"},
        {id:"detail-toggle",title:"DashboardDetailToggle",source:"../DashboardDetailToggle.qml",
            defaults:{width:28,height:28,detailed:false,forcedDetailed:false,localDetailed:false,subject:"Network"},
            axes:{width:[24,36],subject:["Network","Battery"]},
            presets:[{properties:{detailed:false,forcedDetailed:false,localDetailed:false}},{properties:{detailed:true,forcedDetailed:false,localDetailed:true}},{properties:{detailed:true,forcedDetailed:true,localDetailed:false}},{properties:{detailed:true,forcedDetailed:true,localDetailed:true}}],
            observe:["enabled","detailed","forcedDetailed","localDetailed"],interaction:"button"},
        {id:"expandable",title:"ExpandableButton",source:"../ExpandableButton.qml",
            defaults:{height:32,compactWidth:32,expandedWidth:160,labelText:"Workspace",iconName:"folder",active:false},
            axes:{height:[24,32,40],expandedWidth:[96,160,240],labelText:["","Workspace","Long workspace name"],active:[false,true]},
            observe:["expandedWithLabel","implicitWidth","active","hasLabel"],interaction:"button"},
        {id:"graph",title:"GraphView + LegendButton",source:"GraphStory.qml",
            defaults:{width:360,height:220,pattern:"wave",showLabels:true,showSecond:true,showMarkers:false,autoRange:false},
            axes:{width:[240,360,400],height:[140,220],pattern:["empty","single","flat","wave"],showLabels:[true,false],showSecond:[true,false],showMarkers:[true,false],autoRange:[true,false]},
            observe:["pattern","showLabels","showSecond","showMarkers","autoRange"]},
        {id:"legend",title:"LegendButton (graph fixture)",source:"LegendStory.qml",
            defaults:{width:142,height:32,seriesName:"CPU",initiallyVisible:true,enabled:true},
            axes:{seriesName:["CPU","RAM"],initiallyVisible:[true,false],enabled:[true,false],width:[118,180]},
            observe:["enabled","effectiveChecked","seriesName","visibilityRevision"],interaction:"legend"}
    ];
    return items.map(function(item) {
        return Object.assign({}, item, {scenarios:Scenarios.scenarios(item.id)});
    });
}

function find(id) {
    return stories().find(function(story) { return story.id === id; }) || null;
}
