import QtQuick
import QtQuick.Layouts
import qs.services

ColumnLayout {
    id: root

    property var player: null
    property bool compact: false
    property bool monitoring: false
    property int playerCount: 1
    signal openAudioRequested()

    spacing: Config.spacing.xs
    visible: player !== null

    function timeLabel(seconds) {
        const value = Math.max(0, Math.floor(seconds || 0));
        return Math.floor(value / 60) + ":" + String(value % 60).padStart(2, "0");
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Config.spacing.xs

        Item {
            visible: !root.compact
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48

            Icon {
                anchors.centerIn: parent
                iconName: "audio-x-generic-symbolic"
                implicitSize: 32
                color: Config.styling.text1
                visible: artwork.status !== Image.Ready
            }

            Image {
                id: artwork
                anchors.fill: parent
                source: !root.compact && root.player ? root.player.trackArtUrl : ""
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 96
                sourceSize.height: 96
            }
        }

        ActionButton {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: 42
            backgroundColor: "transparent"
            enabled: root.compact || !!root.player?.canRaise
            accessibleName: root.compact ? qsTr("Open audio controls") : qsTr("Open media player")
            accessibleDescription: root.player?.trackTitle || ""
            onClicked: {
                if (root.compact)
                    root.openAudioRequested();
                else if (root.player?.canRaise)
                    root.player.raise();
            }

            contentItem: ColumnLayout {
                spacing: Config.spacing.xxs

                Text {
                    Layout.fillWidth: true
                    text: root.player?.trackTitle || root.player?.identity || qsTr("Media")
                    font.pixelSize: 14
                    font.bold: true
                    color: Config.styling.text0
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: (root.player?.trackArtist || root.player?.identity || "")
                        + (root.compact && root.playerCount > 1 ? " · +" + (root.playerCount - 1) : "")
                    color: Config.styling.text1
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }
        }

        DashboardIconButton {
            iconName: "media-skip-backward-symbolic"
            accessibleName: qsTr("Previous track")
            enabled: !!root.player?.canGoPrevious
            onClicked: root.player.previous()
        }

        DashboardIconButton {
            iconName: root.player?.isPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
            accessibleName: root.player?.isPlaying ? qsTr("Pause") : qsTr("Play")
            enabled: !!root.player?.canTogglePlaying
            onClicked: root.player.togglePlaying()
        }

        DashboardIconButton {
            iconName: "media-skip-forward-symbolic"
            accessibleName: qsTr("Next track")
            enabled: !!root.player?.canGoNext
            onClicked: root.player.next()
        }
    }

    LabeledSlider {
        Layout.fillWidth: true
        visible: !root.compact && !!root.player?.lengthSupported && !!root.player?.positionSupported
        enabled: !!root.player?.canSeek
        label: qsTr("Playback")
        from: 0
        to: Math.max(1, root.player?.length || 0)
        value: root.player?.position || 0
        valueText: root.timeLabel(value) + " / " + root.timeLabel(root.player?.length)
        onValueCommitted: value => {
            if (root.player?.canSeek && root.player.positionSupported)
                root.player.position = value;
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.monitoring && root.visible && !root.compact && !!root.player?.isPlaying
        onTriggered: root.player.positionChanged()
    }
}
