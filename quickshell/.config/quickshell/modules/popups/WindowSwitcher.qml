pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

import "../../components" as Components
import "../../core" as Core
import "../ipc" as Ipc

/**
* WindowSwitcher - the Alt+Tab row of window previews
*
* Hyprland's config (hypr settings/keybinds.lua) keeps the order and the pick,
* and focuses the window itself when Alt is let go. This only draws what its
* "switcher" event reports: the pick's place, then the window addresses by last
* use. An event with no addresses closes the row.
*/
PanelWindow {
  id: root

  property var addresses: []
  property int selected: 0
  property bool shown: false

  // Up to six in a row, then up to three even rows of narrower cards.
  readonly property int rows: Math.max(1, Math.min(3, Math.ceil(root.addresses.length / 6)))
  readonly property int columns: Math.ceil(root.addresses.length / root.rows)
  readonly property int cardWidth: Math.min(Core.Style.px(220), ((root.screen?.width ?? 1920) * 0.9 - 2 * Core.Style.spaceM) / Math.max(1, root.columns) - Core.Style.spaceS)

  function toplevel(address) {
    return Hyprland.toplevels.values.find(toplevel => "0x" + toplevel.address === address) ?? null;
  }

  function close() {
    reveal.stop();
    root.shown = false;
    root.addresses = [];
  }

  screen: Ipc.Targets.focusedScreen
  visible: root.shown
  color: Core.Theme.transparent
  implicitWidth: Core.Style.windowLength(frame.width)
  implicitHeight: Core.Style.windowLength(frame.height)

  // The keys are Hyprland's, and a click goes to what is under the row.
  mask: Region {}

  WlrLayershell.namespace: "quickshell-switcher-panel"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.exclusionMode: ExclusionMode.Ignore
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  Connections {
    target: Hyprland

    function onRawEvent(event) {
      // A reload forgets the pick, so nothing would close the row.
      if (event.name === "configreloaded")
        root.close();
      if (event.name !== "custom")
        return;

      const [tag, selected, ...addresses] = event.data.split(" ");
      if (tag !== "switcher")
        return;
      if (addresses.length === 0) {
        root.close();
        return;
      }

      root.addresses = addresses;
      root.selected = selected - 1;
      if (!root.shown)
        reveal.start();
    }
  }

  // A quick Alt+Tab has swapped two windows before the row could be read.
  Timer {
    id: reveal

    interval: 150
    onTriggered: root.shown = true
  }

  Rectangle {
    id: frame

    x: Core.Style.snap((parent.width - width) / 2, root.devicePixelRatio)
    y: Core.Style.snap((parent.height - height) / 2, root.devicePixelRatio)
    width: Core.Style.snap(grid.width + 2 * Core.Style.spaceM, root.devicePixelRatio)
    height: Core.Style.snap(grid.height + 2 * Core.Style.spaceM, root.devicePixelRatio)
    radius: Core.Style.radiusL
    color: Core.Theme.panelBg

    border {
      color: Core.Theme.surfaceHover
      width: Core.Style.borderThin
    }

    Grid {
      id: grid

      anchors.centerIn: parent
      columns: root.columns
      spacing: Core.Style.spaceS

      Repeater {
        model: root.shown ? root.addresses : []

        delegate: Rectangle {
          id: card

          required property string modelData
          required property int index

          readonly property var toplevel: root.toplevel(card.modelData)
          readonly property bool current: card.index === root.selected
          readonly property string appId: card.toplevel?.wayland?.appId ?? ""
          readonly property string iconPath: {
            const entry = card.appId !== "" && DesktopEntries.applications.values.length > 0 ? DesktopEntries.heuristicLookup(card.appId) : null;
            return Quickshell.iconPath(entry?.icon || card.appId, true);
          }

          width: root.cardWidth
          height: column.implicitHeight + 2 * Core.Style.spaceS
          radius: Core.Style.radiusM
          color: card.current ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : Core.Theme.transparent

          border {
            color: card.current ? Core.Theme.accent : Core.Theme.transparent
            width: Core.Style.px(2)
          }

          ColumnLayout {
            id: column

            anchors {
              left: parent.left
              right: parent.right
              top: parent.top
              margins: Core.Style.spaceS
            }

            spacing: Core.Style.spaceS

            Item {
              id: box

              Layout.fillWidth: true
              Layout.preferredHeight: Math.round(width * 10 / 16)

              ScreencopyView {
                id: preview

                readonly property real ratio: sourceSize.height > 0 ? sourceSize.width / sourceSize.height : 1.6

                anchors.centerIn: parent
                width: Math.min(box.width, box.height * ratio)
                height: width / ratio
                captureSource: card.toplevel?.wayland ?? null
                live: card.current
              }
            }

            RowLayout {
              Layout.fillWidth: true
              Layout.minimumHeight: Core.Style.iconSize
              spacing: Core.Style.spaceXS

              IconImage {
                implicitSize: Core.Style.iconSize
                visible: card.iconPath !== ""
                source: card.iconPath
              }

              Components.Text {
                Layout.fillWidth: true
                text: card.toplevel?.title ?? ""
                size: Core.Style.fontS
                color: card.current ? Core.Theme.text : Core.Theme.textDim
              }

              Components.Text {
                text: (card.toplevel?.workspace?.name ?? "").replace("special:", "")
                size: Core.Style.fontXS
                color: Core.Theme.textMuted
              }
            }
          }
        }
      }
    }
  }
}
