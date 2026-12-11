import QtQuick
import QtQuick.Layouts
import ".." as Components
import qs.services

Item {
    id: root
    property string pattern: "wave"
    property bool showLabels: true
    property bool showSecond: true
    property bool showMarkers: false
    property bool autoRange: false
    readonly property var workbenchTargets: ({cpu:cpuLegend, ram:ramLegend})
    readonly property var workbenchObservations: ({
        cpuVisible:cpuLegend.effectiveChecked,
        ramVisible:ramLegend.effectiveChecked,
        cpuSourceVisible:cpu.visible,
        ramSourceVisible:ram.visible,
        cpuSamples:cpuData.rawData.length,
        ramSamples:ramData.rawData.length,
        validBounds:plot.globalBounds.valid
    })
    implicitWidth: 360
    implicitHeight: 220
    function updateData() {
        var cpu=[], ram=[];
        for (var i=0;i<(pattern==="empty"?0:pattern==="single"?1:20);i++) {
            cpu.push({x:i*1000,y:pattern==="flat"?40:40+Math.round(30*Math.sin(i/2))});
            ram.push({x:i*1000,y:65+Math.round(10*Math.cos(i/3))});
        }
        cpuData.replaceRawData(cpu);
        ramData.replaceRawData(ram);
        plot.requestRender("","fixture");
    }
    onPatternChanged: updateData()
    Component.onCompleted: updateData()
    Components.DataCollector { id:cpuData; relativeX:false }
    Components.DataCollector { id:ramData; relativeX:false }
    Components.Graph { id:cpu; name:"CPU"; color:Config.colors.blue; collector:cpuData }
    Components.Graph { id:ram; name:"RAM"; color:Config.colors.green; collector:ramData; visible:root.showSecond }
    ColumnLayout {
        anchors.fill:parent
        spacing:6
        Components.GraphView {
            id:plot
            Layout.fillWidth:true
            Layout.fillHeight:true
            graphs:[cpu,ram]
            showLabels:root.showLabels
            relativeX:false
            viewportMode:root.autoRange?"auto":"manual"
            viewport:({minX:0,maxX:19000,minY:0,maxY:100})
            markers:root.showMarkers?[{type:"yLine",y:50,label:"Target",color:Config.colors.yellow}]:[]
            xMarkerInterval:5000
            xMarkerLabel:function(x){return Math.round(x/1000)+"s"}
            yLabelFormat:"%1%"
        }
        RowLayout {
            Components.LegendButton {
                id:cpuLegend
                Layout.preferredWidth:100
                graphView:plot; seriesName:"CPU"; color:Config.colors.blue
                Text { text:"CPU"; color:cpuLegend.contentColor; font.bold:true }
            }
            Components.LegendButton {
                id:ramLegend
                Layout.preferredWidth:100
                graphView:plot; seriesName:"RAM"; color:Config.colors.green
                Text { text:"RAM"; color:ramLegend.contentColor; font.bold:true }
            }
        }
    }
}
