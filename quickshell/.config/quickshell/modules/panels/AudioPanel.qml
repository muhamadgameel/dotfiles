pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* AudioPanel - every volume as one bar: the output, the microphone, each app
*
* Devices sit under their bar as chips, and only when there is a choice.
*/
Components.SlidingPanel {
  id: root

  panelId: "audio"
  contentSpacing: Core.Style.spaceM

  // Apps recording from a microphone, by name.
  readonly property var _listeners: Services.Privacy.micUsers

  headerIcon: Services.Audio.muted ? "volume-mute" : Services.Audio.isHeadphones ? "headphones" : Services.Audio.getVolumeIcon()
  headerIconColor: Services.Audio.muted ? Core.Theme.error : Core.Theme.accent
  headerTitle: !Services.Audio.hasSink ? "No sound output" : Services.Audio.muted ? "Muted" : `Volume ${Math.round(Services.Audio.volume * 100)}%`
  headerSubtitle: {
    const device = Services.Audio.hasSink ? Services.Audio.shortName(Services.Audio.sink) : "";
    let mic = "";
    if (root._listeners.length > 0)
      mic = `${root._listeners.join(", ")} ${root._listeners.length === 1 ? "is" : "are"} listening`;
    else if (Services.Audio.hasSource)
      mic = Services.Audio.micMuted ? "microphone muted" : "microphone idle";
    return [device, mic].filter(part => part !== "").join(" · ");
  }
  headerSubtitleColor: root._listeners.length > 0 ? Core.Theme.error : Core.Theme.textDim

  onKeyPressed: event => {
    switch (event.key) {
    case Qt.Key_Up:
      Services.Audio.setVolume(Services.Audio.volume + 0.05);
      break;
    case Qt.Key_Down:
      Services.Audio.setVolume(Services.Audio.volume - 0.05);
      break;
    case Qt.Key_M:
      Services.Audio.toggleMute();
      break;
    default:
      return;
    }
    event.accepted = true;
  }

  // Past unity gain is where clipping starts, so it is worth flagging.
  function _tint(volume, muted) {
    return muted ? Core.Theme.error : Services.Audio.isBoosted(volume) ? Core.Theme.warning : Core.Theme.accent;
  }

  // === Output ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Audio.hasSink
    spacing: Core.Style.spaceXS

    SectionLabel {
      text: "Output"
    }

    Components.BarSlider {
      Layout.fillWidth: true
      icon: Services.Audio.muted ? "volume-mute" : Services.Audio.getVolumeIcon()
      iconColor: Services.Audio.muted ? Core.Theme.error : Core.Theme.text
      iconTooltip: Services.Audio.muted ? "Unmute" : "Mute"
      label: Services.Audio.shortName(Services.Audio.sink)
      value: Services.Audio.volume
      maxValue: Services.Audio.maxVolume
      tint: root._tint(Services.Audio.volume, Services.Audio.muted)
      valueText: Services.Audio.muted ? "Muted" : `${Math.round(Services.Audio.volume * 100)}%`
      onIconClicked: Services.Audio.toggleMute()
      onValueUpdated: value => Services.Audio.setVolume(value)
    }

    DeviceChips {
      devices: Services.Audio.sinkDevices
      current: Services.Audio.sink
      onPicked: node => Services.Audio.setDefaultSink(node)
    }
  }

  // === Microphone ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Audio.hasSource
    spacing: Core.Style.spaceXS

    SectionLabel {
      text: "Microphone"
    }

    Components.BarSlider {
      Layout.fillWidth: true
      icon: Services.Audio.getMicIcon()
      iconColor: Services.Audio.micMuted ? Core.Theme.error : Core.Theme.text
      iconTooltip: Services.Audio.micMuted ? "Unmute the microphone" : "Mute the microphone"
      label: Services.Audio.shortName(Services.Audio.source)
      value: Services.Audio.micVolume
      tint: root._tint(Services.Audio.micVolume, Services.Audio.micMuted)
      valueText: Services.Audio.micMuted ? "Muted" : `${Math.round(Services.Audio.micVolume * 100)}%`
      onIconClicked: Services.Audio.toggleMicMute()
      onValueUpdated: value => Services.Audio.setMicVolume(value)
    }

    DeviceChips {
      devices: Services.Audio.sourceDevices
      current: Services.Audio.source
      onPicked: node => Services.Audio.setDefaultSource(node)
    }
  }

  // === Apps ===
  ColumnLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    SectionLabel {
      text: "Apps"
    }

    Repeater {
      model: ScriptModel {
        values: Services.Audio.sinkStreams
      }

      delegate: AppBar {}
    }

    Repeater {
      model: ScriptModel {
        values: Services.Audio.sourceStreams
      }

      delegate: AppBar {
        recording: true
      }
    }

    Components.Text {
      Layout.fillWidth: true
      Layout.leftMargin: Core.Style.spaceXS
      visible: Services.Audio.sinkStreams.length === 0 && Services.Audio.sourceStreams.length === 0
      text: "Nothing is playing"
      color: Core.Theme.textMuted
    }
  }

  component SectionLabel: Components.Text {
    Layout.leftMargin: Core.Style.spaceXS
    size: Core.Style.fontS
    color: Core.Theme.textMuted
  }

  // The devices to choose from, under their bar. With one device there is no choice to show.
  component DeviceChips: GridLayout {
    id: chips

    property var devices: []
    property var current: null

    signal picked(var node)

    Layout.fillWidth: true
    visible: chips.devices.length > 1
    columns: 2
    columnSpacing: Core.Style.spaceXS
    rowSpacing: Core.Style.spaceXS
    uniformCellWidths: true

    Repeater {
      model: ScriptModel {
        values: chips.devices
      }

      delegate: Components.Card {
        id: chip

        required property var modelData
        required property int index

        readonly property bool active: chips.current?.id === chip.modelData.id

        Layout.fillWidth: true
        // The odd one left over gets the full width.
        Layout.columnSpan: chips.devices.length % 2 === 1 && chip.index === chips.devices.length - 1 ? 2 : 1
        implicitHeight: Core.Style.controlHeightS
        radius: Core.Style.radiusM

        interactive: !chip.active
        backgroundColor: chip.active ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint) : Core.Theme.cardBg
        hoverColor: chip.active ? chip.backgroundColor : Core.Theme.surface

        onClicked: chips.picked(chip.modelData)

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: Core.Style.spaceS
          anchors.rightMargin: Core.Style.spaceS
          spacing: Core.Style.spaceS

          Components.Icon {
            icon: Services.Audio.deviceIcon(chip.modelData)
            size: Core.Style.fontL
            color: chip.active ? Core.Theme.accent : Core.Theme.textDim
          }

          Components.Text {
            Layout.fillWidth: true
            text: Services.Audio.shortName(chip.modelData)
            color: chip.active ? Core.Theme.accent : Core.Theme.text
          }
        }
      }
    }
  }

  // One app's stream: its icon mutes it, the bar sets its volume.
  component AppBar: Components.BarSlider {
    id: app

    required property var modelData
    property bool recording: false

    readonly property var node: app.modelData
    readonly property real volume: app.node?.audio?.volume ?? 0
    readonly property bool muted: app.node?.audio?.muted ?? false
    readonly property string name: Services.Audio.streamName(app.node)
    readonly property bool listening: app.recording && root._listeners.includes(app.name)

    Layout.fillWidth: true
    icon: app.recording ? (app.muted ? "microphone-off" : "microphone") : app.muted ? "volume-mute" : Services.Audio.streamIcon(app.node)
    iconColor: app.muted || app.listening ? Core.Theme.error : Core.Theme.text
    iconTooltip: app.muted ? "Unmute" : "Mute"
    label: app.listening ? `${app.name} is listening` : app.recording ? `${app.name} is recording` : app.name
    labelColor: app.listening ? Core.Theme.error : Core.Theme.text
    value: app.volume
    maxValue: 1.5
    tint: app.listening && !app.muted ? Core.Theme.error : root._tint(app.volume, app.muted)
    valueText: app.muted ? "Muted" : `${Math.round(app.volume * 100)}%`
    onIconClicked: {
      if (app.node?.audio)
        app.node.audio.muted = !app.node.audio.muted;
    }
    onValueUpdated: value => {
      if (app.node?.audio)
        app.node.audio.volume = Core.Utils.clamp(value, 0, 1.5);
    }
  }
}
