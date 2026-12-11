import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import "StoryCatalog.js" as Catalog

PanelWindow {
    id: root
    anchors { top:true; bottom:true; left:true; right:true }
    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    focusable: true
    visible: true
    color: Config.styling.bg0
    property var stories: Catalog.stories()
    property var story: null
    property var values: ({})
    property Item sample: null
    property string error: ""
    property int revision: 0
    property var events: freshEvents()

    function freshEvents() {
        return {clicked:0,confirmed:0,cancelled:0,toggled:0,moved:0,navigated:0,modified:0,committed:0,modeRequested:0,toggleRequested:0};
    }

    Component.onCompleted: {
        if (WlrLayershell) WlrLayershell.layer = WlrLayer.Overlay;
        selectStory(stories[0].id,{});
    }

    function selectStory(id, overrides) {
        var next = Catalog.find(id);
        if (!next) return {ok:false,error:"Unknown story: " + id};
        var requested = Object.assign({}, next.defaults, overrides || {});
        for (var key in overrides || {}) {
            if (!(key in next.defaults) && !(key in next.axes))
                return {ok:false,error:"Unregistered property: " + key};
        }
        if (sample) {
            sample.visible = false;
            sample.destroy();
            sample = null;
        }
        story = next;
        values = requested;
        error = "";
        events = freshEvents();
        var component = Qt.createComponent(Qt.resolvedUrl(next.source));
        if (component.status !== Component.Ready) {
            error = component.errorString() || "Component is not ready";
            return {ok:false,error:error};
        }
        sample = component.createObject(stage, requested);
        if (!sample) {
            error = component.errorString() || "Component creation failed";
            return {ok:false,error:error};
        }
        sample.anchors.centerIn = stage;
        revision++;
        return {ok:true};
    }

    function editProperty(key, value) {
        if (!sample || !story || (!(key in story.axes) && !(key in story.defaults)))
            return {ok:false,error:"Unregistered property"};
        try {
            sample[key] = value;
            error = "";
            var updated = Object.assign({}, values);
            updated[key] = value;
            values = updated;
            return {ok:true};
        } catch (e) {
            error = String(e);
            return {ok:false,error:error};
        }
    }

    function note(name) {
        var next = Object.assign({},events);
        next[name] = (next[name] || 0) + 1;
        events = next;
    }

    function snapshot() {
        var props = {}, point = sample ? sample.mapToItem(surface,0,0) : Qt.point(0,0);
        if (sample && story) {
            var keys = Object.keys(story.defaults).concat(Object.keys(story.axes),story.observe || []);
            keys.forEach(function(key) {
                var value = sample[key];
                if (typeof value === "boolean" || typeof value === "number" || typeof value === "string")
                    props[key] = value;
            });
        }
        var stagePoint = stage.mapToItem(surface,0,0);
        var targets = {};
        function registerTarget(key,item) {
            if (!item) return;
            var p = item.mapToItem(surface,0,0);
            targets[key] = {x:p.x,y:p.y,width:item.width,height:item.height,visible:item.visible,
                enabled:item.enabled, checked:item.checked, value:item.value, activeFocus:item.activeFocus};
        }
        // Stable objectNames are public automation identities. Fixtures may
        // supply explicit target aliases for composites of multiple widgets.
        function collectTargets(item, prefix) {
            if (!item) return;
            var path = prefix;
            if (item.objectName) {
                path = prefix ? prefix + "." + item.objectName : item.objectName;
                registerTarget(path,item);
            }
            for (var i=0;i<item.children.length;i++) collectTargets(item.children[i],path);
        }
        collectTargets(sample,"");
        if (sample && sample.workbenchTargets) {
            Object.keys(sample.workbenchTargets).forEach(function(key) {
                var item = sample.workbenchTargets[key];
                registerTarget(key,item);
            });
        }
        return {testMode:true,ready:!!sample && !error,story:story ? story.id : "",error:error,
            targets:targets, observations:sample && sample.workbenchObservations || {},
            revision:revision,requested:values,properties:props,events:events,
            geometry:sample ? {x:point.x,y:point.y,width:sample.width,height:sample.height,visible:sample.visible} : null,
            stage:{x:stagePoint.x,y:stagePoint.y,width:stage.width,height:stage.height,
                hovered:stageHover.hovered,pointer:{x:stageHover.point.position.x,y:stageHover.point.position.y}}};
    }

    Connections {
        target: root.sample
        ignoreUnknownSignals: true
        function onClicked() { root.note("clicked"); }
        function onConfirmed() { root.note("confirmed"); }
        function onConfirmationCancelled() { root.note("cancelled"); }
        function onToggled() { root.note("toggled"); }
        function onMoved() { root.note("moved"); }
        function onNavigationRequested() { root.note("navigated"); }
        function onValueModified() { root.note("modified"); }
        function onValueCommitted() { root.note("committed"); }
        function onModeRequested() { root.note("modeRequested"); }
        function onToggleRequested() { root.note("toggleRequested"); }
    }

    Item {
        id: surface
        anchors.fill: parent
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                Text { text:"Component workbench"; color:Config.styling.text0; font.pixelSize:20; font.bold:true }
                Item { Layout.fillWidth:true }
                Text { text:"Native QML · isolated"; color:Config.styling.text2; font.pixelSize:12 }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 12
                Rectangle {
                    Layout.preferredWidth: Math.min(240, surface.width * 0.30)
                    Layout.fillHeight: true
                    color:Config.styling.bg1
                    radius:Config.styling.radius
                    ColumnLayout {
                        anchors.fill:parent
                        anchors.margins:10
                        spacing:8
                        WorkbenchComboBox {
                            id: picker
                            Layout.fillWidth:true
                            model:root.stories
                            textRole:"title"
                            valueRole:"id"
                            currentIndex: root.story ? root.stories.findIndex(s=>s.id===root.story.id) : 0
                            onActivated:root.selectStory(currentValue,{})
                        }
                        Text { text:"PROPERTIES"; color:Config.styling.text2; font.pixelSize:11; font.bold:true }
                        ScrollView {
                            Layout.fillWidth:true
                            Layout.fillHeight:true
                            clip:true
                            contentWidth:availableWidth
                            ColumnLayout {
                                width: parent.width
                                spacing:5
                                Repeater {
                                    model: root.story ? Object.keys(root.story.axes) : []
                                    delegate: ColumnLayout {
                                        required property string modelData
                                        Layout.fillWidth:true
                                        spacing:2
                                        Text { text:modelData; color:Config.styling.text1; font.pixelSize:12 }
                                        WorkbenchComboBox {
                                            Layout.fillWidth:true
                                            model: root.story.axes[modelData].map(v=>JSON.stringify(v))
                                            currentIndex: root.story.axes[modelData].findIndex(v=>v===root.values[modelData])
                                            onActivated:root.editProperty(modelData,root.story.axes[modelData][currentIndex])
                                        }
                                    }
                                }
                            }
                        }
                        TextField {
                            id:customValue
                            Layout.fillWidth:true
                            placeholderText:"property = JSON value"
                            palette.base:Config.styling.bg2
                            palette.text:Config.styling.text0
                            onAccepted:{
                                const sep=text.indexOf("=");
                                if(sep<1) return;
                                try {
                                    var result=root.editProperty(text.slice(0,sep).trim(),JSON.parse(text.slice(sep+1)));
                                    if(result.ok) text="";
                                } catch(e) { root.error=String(e); }
                            }
                        }
                        Button {
                            Layout.fillWidth:true
                            palette.button:Config.styling.bg3
                            palette.buttonText:Config.styling.text0
                            text:"Reset"
                            onClicked: if(root.story) root.selectStory(root.story.id,{})
                        }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth:true
                    Layout.fillHeight:true
                    spacing:8
                    Rectangle {
                        id: stage
                        HoverHandler { id:stageHover }
                        Layout.fillWidth:true
                        Layout.fillHeight:true
                        color:Config.styling.bg2
                        border.color:Config.styling.bg4
                        radius:Config.styling.radius
                        Text {
                            anchors.top:parent.top; anchors.left:parent.left; anchors.margins:12
                            text:root.story ? root.story.title : ""
                            color:Config.styling.text1
                            font.pixelSize:13
                        }
                        Text {
                            anchors.centerIn:parent
                            visible:root.error!==""
                            text:root.error
                            color:Config.styling.critical
                            width:parent.width-24; wrapMode:Text.Wrap
                        }
                    }
                    Rectangle {
                        Layout.fillWidth:true
                        Layout.preferredHeight:72
                        color:Config.styling.bg1
                        radius:Config.styling.radius
                        Text {
                            anchors.fill:parent; anchors.margins:10
                            text: "Clicks " + root.events.clicked + "   Confirmed " + root.events.confirmed
                                + "   Cancelled " + root.events.cancelled + "   Toggles " + root.events.toggled
                                + "   Moves " + root.events.moved
                                + (root.sample && root.story ? "\n" + (root.story.observe || []).map(function(key) {
                                    var value = root.sample[key];
                                    return key + ": " + (typeof value === "number" ? Math.round(value*100)/100 : String(value));
                                }).join("   ·   ") : "")
                            color:Config.styling.text1
                            font.pixelSize:12; wrapMode:Text.Wrap
                        }
                    }
                }
            }
        }
    }
}
