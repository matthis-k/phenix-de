import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    default property alias cells: row.data
    property string requestedStyle: "underline"
    property string density: "standard"
    property int shapeRadius: 0
    property int unit: 4

    readonly property string effectiveStyle: {
        switch (requestedStyle) {
        case "auto":
            if (shapeRadius === 0)
                return "terminal";
            return density === "compact" ? "cell" : "underline";
        case "cell":
        case "terminal":
            return requestedStyle;
        default:
            return "underline";
        }
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    radius: effectiveStyle === "terminal" ? 0 : Math.min(unit, shapeRadius, height / 2)

    // One background owns the silhouette, even while the bar changes width.
    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 0
    }
}
