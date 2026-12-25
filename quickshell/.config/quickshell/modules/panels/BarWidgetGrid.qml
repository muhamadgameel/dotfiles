pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core

/**
* BarWidgetGrid - the bar's widgets as tiles in bar order: a click hides or shows one
*/
ColumnLayout {
  id: root

  // For each flag: what its tile says, its icon, and when a widget that is on still stays
  // hidden, which matches a condition in modules/bar/Bar.qml.
  readonly property var widgets: ({
      barShowLauncher: ["Launcher", "apps", ""],
      barShowWindowTitle: ["Title", "window", ""],
      barShowClock: ["Clock", "clock", ""],
      barShowMedia: ["Media", "music", "while a player is open"],
      barShowTray: ["Tray", "grid", "when it holds an icon"],
      barShowKeyboardLayout: ["Layout", "keyboard", "unless the first layout is active"],
      barShowUpdates: ["Updates", "refresh", "when updates wait"],
      barShowIdleInhibitor: ["Stay awake", "eye", "while it is on"],
      barShowMicrophone: ["Microphone", "microphone", "while an app records"],
      barShowSystemStats: ["System", "cpu", ""],
      barShowNetwork: ["Network", "wifi", ""],
      barShowBluetooth: ["Bluetooth", "bluetooth", ""],
      barShowVolume: ["Volume", "volume", ""],
      barShowBattery: ["Battery", "battery", "on battery or charging"],
      barShowNotification: ["Bell", "bell", ""]
    })
  readonly property var keys: Object.keys(root.widgets)
  readonly property int hiddenCount: root.keys.filter(key => !Config.Config[key]).length

  // The flag under the pointer or the keyboard, for the line that reads it out.
  property string reached: ""

  spacing: Core.Style.spaceS

  // What the tile under the pointer does to the bar.
  Components.SectionLabel {
    readonly property var about: root.widgets[root.reached] ?? null

    text: about ? about[0] : "Widgets, in bar order"
    value: {
      if (!about)
        return root.hiddenCount > 0 ? `${root.hiddenCount} hidden` : "all on";
      if (!Config.Config[root.reached])
        return "hidden";
      return about[2] !== "" ? `shows ${about[2]}` : "always shows";
    }
  }

  GridLayout {
    Layout.fillWidth: true
    columns: 5
    uniformCellWidths: true
    columnSpacing: Core.Style.spaceS
    rowSpacing: Core.Style.spaceS

    Repeater {
      model: root.keys

      delegate: Components.Card {
        id: tile

        required property string modelData

        readonly property var about: root.widgets[tile.modelData]
        readonly property bool on: Config.Config[tile.modelData]
        readonly property bool reached: tile.hovered || tile.activeFocus

        Layout.fillWidth: true
        implicitHeight: Core.Style.controlHeightM
        radius: Core.Style.radiusM
        interactive: true
        backgroundColor: tile.on ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint) : Core.Theme.transparent
        borderColor: Core.Theme.surface
        borderWidth: tile.on ? 0 : Core.Style.borderThin
        hoverColor: tile.on ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : Core.Theme.surface
        activeColor: tile.on ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong + Core.Style.opacityHover) : Core.Theme.surfaceActive

        onClicked: Config.Settings.set(tile.modelData, !tile.on)

        // The next tile's entry comes before this one's exit.
        onReachedChanged: {
          if (tile.reached)
            root.reached = tile.modelData;
          else if (root.reached === tile.modelData)
            root.reached = "";
        }

        RowLayout {
          anchors.fill: parent
          anchors.leftMargin: Core.Style.spaceM
          anchors.rightMargin: Core.Style.spaceXS
          spacing: Core.Style.spaceS

          Components.Icon {
            icon: tile.about[1]
            size: Core.Style.fontL
            color: tile.on ? Core.Theme.accent : Core.Theme.textMuted
          }

          Components.Text {
            Layout.fillWidth: true
            text: tile.about[0]
            color: tile.on ? Core.Theme.text : Core.Theme.textMuted
          }
        }
      }
    }
  }
}
