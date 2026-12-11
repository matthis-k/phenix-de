import QtQuick
import QtQuick.Layouts
import qs.services

GridLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Config.spacing.xs
    Layout.rightMargin: Config.spacing.xs
    Layout.topMargin: Config.spacing.xs
    Layout.bottomMargin: Config.spacing.xs
    columns: Math.max(1, Math.floor((width + columnSpacing) / (108 + columnSpacing)))
    columnSpacing: Config.spacing.xs
    rowSpacing: Config.spacing.xs
    uniformCellWidths: true
}
