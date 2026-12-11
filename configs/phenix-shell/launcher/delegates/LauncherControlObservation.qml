import QtQuick
import QtQml
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.services

QtObject {
    id: root

    property var control: null
    property var fixtureEnvironment: null
    property bool fallbackSwitchState: false
    property string fallbackIconName: ""
    property var fallbackIconColor: undefined
    // Nested rows previously showed the live volume icon; root rows preserve
    // their provider's icon. Keep this explicit presentation choice.
    property bool liveAudioIcon: false

    readonly property string target: control ? String(control.target || "") : ""
    readonly property bool hasSlider: !!control && control.kind === "slider"
    readonly property bool powerProfile: target === "power-profile"
    readonly property var audioNode: {
        if (target !== "pipewire" && target !== "pipewire-mute")
            return null;
        return (Pipewire.nodes.values || []).find(node => String(node.id) === String(root.control.nodeId)) || null;
    }
    readonly property var audio: audioNode ? audioNode.audio : null
    readonly property bool muted: !!audio && audio.muted === true
    readonly property real volume: audio ? Number(audio.volume || 0) : 0
    readonly property string volumeIcon: muted || volume <= 0.001 ? "audio-volume-muted-symbolic"
        : volume < 0.34 ? "audio-volume-low-symbolic"
        : volume < 0.67 ? "audio-volume-medium-symbolic" : "audio-volume-high-symbolic"
    readonly property bool switchState: audio && (target === "pipewire-mute" || target === "pipewire")
        ? muted : fallbackSwitchState
    readonly property real sliderValue: {
        if (!hasSlider) return 0;
        if (fixtureEnvironment) return fixtureEnvironment.read(control);
        switch (target) {
        case "brightness": return Brightness.percent;
        case "pipewire": return audio ? Math.round(volume * 100) : Number(control.value || 0);
        case "power-profile":
            switch (PowerProfiles.profile) {
            case PowerProfile.PowerSaver: return 0;
            case PowerProfile.Performance: return 2;
            default: return 1;
            }
        default: return Number(control.value || 0);
        }
    }
    readonly property bool sliderEnabled: hasSlider && (!!fixtureEnvironment
        || (target === "brightness" ? Brightness.available : powerProfile || !!audio))
    readonly property string iconName: powerProfile ? PowerService.profileIconName(PowerService.profile)
        : liveAudioIcon && target === "pipewire" && audioNode ? volumeIcon : fallbackIconName
    readonly property var iconColor: powerProfile ? PowerService.profileColor(PowerService.profile)
        : liveAudioIcon && target === "pipewire" && audio
            ? (muted ? Config.styling.critical : Config.styling.secondaryAccent) : fallbackIconColor
    readonly property color sliderIconColor: muted ? Config.styling.critical : Config.styling.text0
    readonly property color sliderAccentColor: muted ? Config.styling.critical : Config.colors.blue
}
