import QtQuick
import QtQuick.Layouts
import Quickshell
import ".." as Config
import "../services" as Services

// Hover card under the bar volume indicator: level, active output device,
// microphone state / capture apps, and active audio streams.
PopupWindow {
    id: root

    required property Item anchorItem

    readonly property var vol: Services.Volume
    readonly property int level: vol.percentage
    readonly property bool muted: vol.effectivelyMuted
    readonly property color levelColor: {
        if (muted || level <= 0)
            return Config.Theme.colMuted;
        if (level >= 75)
            return Config.Theme.colYellow;
        return Config.Theme.colHighlight;
    }
    readonly property string volumeIcon: {
        if (muted || level <= 0)
            return "volume_off";
        if (level < 35)
            return "volume_down";
        return "volume_up";
    }
    readonly property string outputName: {
        const sink = vol.audioSink;
        if (!sink)
            return "No output device";
        const props = sink.properties ?? {};
        return props["node.nick"] || sink.nickname || sink.description || sink.name || "Output device";
    }
    readonly property string micStatusText: {
        const source = vol.audioSource;
        if (!source?.audio)
            return "";
        const caps = vol.captureApplications ?? [];
        if (vol.microphoneMuted)
            return "Microphone muted";
        if (caps.length > 0) {
            const shown = caps.slice(0, 2).join(", ");
            const extra = caps.length > 2 ? " +" + (caps.length - 2) : "";
            return "Mic in use: " + shown + extra;
        }
        const props = source.properties ?? {};
        const name = props["node.nick"] || source.nickname || source.description || source.name || "Microphone";
        return "Mic: " + name;
    }
    readonly property string playingAppsText: {
        const nodes = vol.outputAppNodes ?? [];
        if (nodes.length === 0)
            return "";
        const names = [];
        const seen = new Set();
        for (const node of nodes) {
            const props = node?.properties ?? {};
            const label = String(props["application.name"] || props["media.name"]
                || node?.nickname || node?.description || node?.name || "").trim();
            if (label && !seen.has(label)) {
                seen.add(label);
                names.push(label);
            }
        }
        if (names.length === 0)
            return "";
        const shown = names.slice(0, 3).join(", ");
        const extra = names.length > 3 ? " +" + (names.length - 3) : "";
        return "Playing: " + shown + extra;
    }

    component InfoRow: RowLayout {
        id: infoRow
        required property string icon
        required property string label
        property color iconColor: Config.Theme.colHighlight
        Layout.fillWidth: true
        spacing: Config.Theme.spaceSm
        visible: label !== ""

        Text {
            text: Config.Icons.glyph(infoRow.icon)
            color: infoRow.iconColor
            font.family: Config.Icons.familyFor(text)
            font.pixelSize: Config.Theme.iconSizeXs
        }

        Text {
            Layout.fillWidth: true
            text: infoRow.label
            color: Config.Theme.colFg
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSizeSmall
            elide: Text.ElideRight
        }
    }

    anchor.item: anchorItem
    anchor.rect.x: anchorItem.width / 2
    anchor.rect.y: anchorItem.height
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 6

    implicitWidth: 256
    implicitHeight: content.implicitHeight + 2 * Config.Theme.spaceMd
    color: "transparent"

    onVisibleChanged: if (visible) popupEnter.restart()
    ParallelAnimation {
        id: popupEnter
        NumberAnimation {
            target: root.contentItem
            property: "opacity"
            from: 0
            to: 1
            duration: Config.Theme.motionFast
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Config.Theme.curveEnter
        }
        NumberAnimation {
            target: root.contentItem
            property: "scale"
            from: 0.94
            to: 1
            duration: Math.round(Config.Theme.motionFast * 1.3)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Config.Theme.curveEnter
        }
    }
    Component.onCompleted: contentItem.transformOrigin = Item.Top

    Rectangle {
        anchors.fill: parent
        radius: Config.Theme.radiusCard
        color: Config.Theme.colSurfaceRaised
        border.width: Config.Theme.borderWidth
        border.color: Config.Theme.colBorderSubtle
    }

    ColumnLayout {
        id: content

        anchors.fill: parent
        anchors.margins: Config.Theme.spaceMd
        spacing: Config.Theme.spaceSm

        RowLayout {
            Layout.fillWidth: true
            spacing: Config.Theme.spaceSm

            Text {
                text: Config.Icons.glyph(root.volumeIcon)
                color: root.levelColor
                font.family: Config.Icons.familyFor(text)
                font.pixelSize: Config.Theme.iconSizeXl
            }

            Text {
                text: root.muted ? "Muted" : root.level + "%"
                color: Config.Theme.colFg
                font.family: Config.Theme.fontFamilyDisplay
                font.pixelSize: Config.Theme.fontSizeLarge
                font.variableAxes: Config.Theme.fontAxesDisplay
                font.weight: Config.Theme.fontWeightStrong
            }

            Text {
                Layout.fillWidth: true
                text: root.muted ? (root.level + "%") : "Audio"
                color: Config.Theme.colTextSec
                font.family: Config.Theme.fontFamily
                font.weight: Config.Theme.fontWeight
                font.pixelSize: Config.Theme.fontSizeSmall
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
            }
        }

        // Volume bar
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 6
            radius: Config.Theme.scaledRadius(3)
            color: Config.Theme.alpha(Config.Theme.colTextSec, 0.18)

            Rectangle {
                width: parent.width * Math.max(0, Math.min(100, root.muted ? 0 : root.level)) / 100
                height: parent.height
                radius: parent.radius
                color: root.levelColor
            }
        }

        InfoRow {
            icon: "speaker"
            label: root.outputName
        }

        InfoRow {
            icon: root.vol.microphoneMuted ? "mic_off" : "mic"
            iconColor: root.vol.microphoneMuted ? Config.Theme.colRed : Config.Theme.colHighlight
            label: root.micStatusText
        }

        InfoRow {
            icon: "music_note"
            label: root.playingAppsText
        }

        Text {
            Layout.fillWidth: true
            text: "Scroll to adjust · Click for mixer"
            color: Config.Theme.colMuted
            font.family: Config.Theme.fontFamily
            font.weight: Config.Theme.fontWeight
            font.pixelSize: Config.Theme.fontSizeCaption
        }
    }
}
