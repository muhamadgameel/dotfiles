pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* ScreenshotPanel - the capture bar at the bottom of the screen: pictures, text and recordings
*
* One press takes it. The window goes at once, with no animation, so that a capture starts
* right away and never has the bar in it.
*/
PanelWindow {
  id: root

  readonly property bool isOpen: Services.Panels.isOpen("screenshot", Services.Panels.targetScreen)
  readonly property bool manyScreens: Quickshell.screens.length > 1

  property bool video: false
  property bool copying: false
  property int delaySeconds: 0

  // What there is to take, by its key in this bar: name, icon, what to do, the mode its
  // service takes, and the descriptions of its binds in hypr/settings/keybinds.lua, by which
  // Services.Binds finds the key that works anywhere: to a file, and to the clipboard.
  readonly property var photos: ({
      R: ["Region", "crop", "Drag an area", "region", "Screenshot region to file", "Screenshot region to clipboard"],
      W: ["Window", "window", "Click a window", "window", "Screenshot a window to file", ""],
      S: ["Screen", "monitor", "This display", "output", root.manyScreens ? "" : "Screenshot to file", root.manyScreens ? "" : "Screenshot to clipboard"],
      A: ["All", "layers", "Every display", "screen", "Screenshot to file", "Screenshot to clipboard"],
      T: ["Text", "text-scan", "Drag an area to copy the words in it", "text", "Copy the text in a region", "Copy the text in a region"]
    })
  readonly property var videos: ({
      R: ["Region", "crop", "Drag an area", "region", "Record a region, or stop recording"],
      S: ["Screen", "monitor", "This display", "screen", "Record the screen, or stop recording"]
    })
  readonly property var offers: root.video ? root.videos : root.photos

  function take(letter) {
    const mode = root.offers[letter][3];
    if (root.video) {
      // Closing destroys this window, and the recorder starts within a few frames.
      Services.Panels.closeNow();
      Services.Recorder.toggle(mode);
    } else {
      // This closes the bar, and waits until it is gone.
      Services.Screenshot.capture(mode, root.copying, root.delaySeconds);
    }
  }

  function wait() {
    const waits = [0, 3, 5, 10];
    root.delaySeconds = waits[(waits.indexOf(root.delaySeconds) + 1) % waits.length];
  }

  // When the file's name says it was taken, or "".
  function taken(path) {
    const at = /(\d{4})-(\d\d)-(\d\d)_(\d\d)-(\d\d)-(\d\d)\.[a-z0-9]+$/.exec(path);
    return at ? Services.Time.formatRelativeTime(new Date(at[1], at[2] - 1, at[3], at[4], at[5], at[6])) : "";
  }

  // === Window ===
  // Transparent room around the surfaces for their shadows.
  readonly property int inset: Math.max(Core.Style.spaceS, Core.Style.elevationRoom(2))

  // From 0, below its place and clear, to 1.
  property real shown: 0

  Behavior on shown {
    Components.AnimNormal {}
  }

  Component.onCompleted: {
    // The last capture may have been moved or deleted since.
    Services.Screenshot.verifyLastPath();
    Services.Binds.refresh();
    root.video = Services.Recorder.recording;
    Qt.callLater(() => {
      root.shown = 1;
      areas.focusFirst();
    });
  }

  screen: Services.Panels.targetScreen
  visible: root.isOpen
  color: Core.Theme.transparent

  onVisibleChanged: {
    if (!visible)
      Qt.callLater(() => Services.Panels.release("screenshot"));
  }

  // One size for whatever the bar shows: following it took a round trip to the compositor.
  implicitWidth: Math.min(Core.Style.px(1240), root.screen?.width ?? Infinity)
  implicitHeight: Core.Style.controlHeightL * 2 + Core.Style.spaceS * 3 + Core.Style.spaceXL + root.inset * 2

  anchors.bottom: true

  mask: Region {
    item: bar

    Region {
      item: last.visible ? last : null
    }
  }

  WlrLayershell.namespace: "quickshell-screenshot-panel"
  WlrLayershell.layer: WlrLayer.Overlay
  // Above the shell's bar, when that is at the bottom.
  WlrLayershell.exclusionMode: ExclusionMode.Normal
  WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

  // A Shortcut finds the key's Latin letter on any keyboard layout.
  Shortcut {
    sequence: "Escape"
    onActivated: Services.Panels.close()
  }

  Shortcut {
    sequence: "V"
    onActivated: root.video = !root.video
  }

  Shortcut {
    sequence: "C"
    enabled: !root.video
    onActivated: root.copying = !root.copying
  }

  Shortcut {
    sequence: "D"
    enabled: !root.video
    onActivated: root.wait()
  }

  Shortcut {
    sequence: "M"
    enabled: root.video && !Services.Recorder.recording
    onActivated: Config.Settings.set("recordMicrophone", !Config.Config.recordMicrophone)
  }

  Column {
    id: stack

    anchors.horizontalCenter: parent.horizontalCenter
    y: parent.height - height - root.inset - Core.Style.spaceM + Math.round((1 - root.shown) * Core.Style.spaceXL)
    opacity: root.shown
    spacing: Core.Style.spaceS

    // For Panels.dismiss(): a click on the bar is not a click away from it.
    HoverHandler {
      onHoveredChanged: Services.Panels.pointerOverPanel = hovered
    }

    Keys.onPressed: event => {
      if (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right)
        return;
      event.accepted = true;
      stack.Window.activeFocusItem?.nextItemInFocusChain(event.key === Qt.Key_Right).forceActiveFocus(Qt.TabFocusReason);
    }

    // === Last capture ===
    Surface {
      id: last

      anchors.horizontalCenter: parent.horizontalCenter
      visible: Services.Screenshot.lastPath !== ""

      Components.RoundedImage {
        Layout.preferredWidth: Core.Style.px(70)
        Layout.preferredHeight: Core.Style.controlHeightM
        radius: Core.Style.radiusS
        // A space or a # in the folder's name makes a bare "file://" + path load nothing.
        source: last.visible ? `file://${Services.Screenshot.lastPath.split("/").map(encodeURIComponent).join("/")}` : ""
        sourceSize: Qt.size(Core.Style.px(140), Core.Style.px(84))
      }

      ColumnLayout {
        Layout.rightMargin: Core.Style.spaceM
        spacing: 0

        Components.Text {
          text: "Last capture"
        }

        Components.Text {
          visible: text !== ""
          text: root.taken(Services.Screenshot.lastPath)
          size: Core.Style.fontXS
          color: Core.Theme.textDim
        }
      }

      Repeater {
        model: [["Open", "Open in the default image viewer", "openLast"], ["Edit", "Draw on it in swappy", "editLast"], ["Copy", "Put the picture on the clipboard", "copyLast"]]

        delegate: Components.Button {
          required property var modelData

          variant: "secondary"
          text: modelData[0]
          textSize: Core.Style.fontS
          tooltipText: modelData[1]
          onClicked: {
            Services.Screenshot[modelData[2]]();
            Services.Panels.close();
          }
        }
      }
    }

    // === The bar ===
    Surface {
      id: bar

      anchors.horizontalCenter: parent.horizontalCenter

      Components.Segmented {
        implicitWidth: Core.Style.px(156)
        choices: [
          {
            value: false,
            label: "Photo",
            tip: "V changes between photo and video"
          },
          {
            value: true,
            label: "Video",
            tip: "Records to ~/Pictures/Recordings\nV changes between photo and video"
          }
        ]
        current: root.video
        onChosen: value => root.video = value
      }

      RowLayout {
        id: areas

        function focusFirst() {
          (root.video && Services.Recorder.recording ? stop : tiles.itemAt(0))?.forceActiveFocus();
        }

        spacing: Core.Style.spaceXS

        Repeater {
          id: tiles

          model: root.video && Services.Recorder.recording ? [] : Object.keys(root.offers).filter(letter => letter !== "A" || root.manyScreens)

          onModelChanged: Qt.callLater(areas.focusFirst)

          delegate: Components.Card {
            id: tile

            required property string modelData

            readonly property var offer: root.offers[tile.modelData] ?? root.photos[tile.modelData]
            readonly property string keys: Services.Binds.key(tile.offer[root.copying && !root.video ? 5 : 4])

            implicitWidth: words.implicitWidth + Core.Style.spaceM * 2
            implicitHeight: Core.Style.controlHeightM
            interactive: true
            backgroundColor: Core.Theme.transparent
            onClicked: root.take(tile.modelData)
            onHoveredChanged: tile.hovered ? Services.Tooltip.show(tile, tile.offer[2], "auto") : Services.Tooltip.hide(tile)
            Component.onDestruction: Services.Tooltip.forget(tile)

            Shortcut {
              sequence: tile.modelData
              autoRepeat: false
              onActivated: root.take(tile.modelData)
            }

            RowLayout {
              id: words

              anchors.centerIn: parent
              spacing: Core.Style.spaceS

              Components.Icon {
                icon: tile.offer[1]
                size: Core.Style.fontXL
                color: root.video ? Core.Theme.error : Core.Theme.accent
              }

              ColumnLayout {
                spacing: 0

                Components.Text {
                  text: tile.offer[0]
                }

                Components.Text {
                  text: tile.keys !== "" ? `${tile.modelData}  ·  ${tile.keys}` : tile.modelData
                  size: Core.Style.fontXS
                  color: Core.Theme.textDim
                }
              }
            }
          }
        }

        // A second recording cannot start while one runs.
        Components.StatusDot {
          Layout.leftMargin: Core.Style.spaceS
          visible: stop.visible
          size: Core.Style.px(10)
          color: Core.Theme.error
        }

        Components.Text {
          readonly property int minutes: Math.floor((Services.Time.now - Services.Recorder.startedAt) / 60000)

          Layout.leftMargin: Core.Style.spaceXS
          Layout.rightMargin: Core.Style.spaceM
          visible: stop.visible
          text: Services.Recorder.startedAt === 0 || minutes < 1 ? "Recording" : `Recording for ${minutes} min`
        }

        Components.Button {
          id: stop

          implicitHeight: Core.Style.controlHeightM
          visible: root.video && Services.Recorder.recording
          padding: Core.Style.spaceM
          icon: "stop"
          text: "Stop and save"
          iconColor: Core.Theme.error
          textColor: Core.Theme.error
          backgroundColor: Core.Theme.alpha(Core.Theme.error, Core.Style.opacityTint)
          hoverColor: Core.Theme.alpha(Core.Theme.error, Core.Style.opacityTintStrong)
          tooltipText: Services.Binds.key("Record a region, or stop recording")
          onClicked: {
            Services.Panels.closeNow();
            Services.Recorder.stop();
          }
        }
      }

      Components.Segmented {
        implicitWidth: Core.Style.px(120)
        visible: !root.video
        choices: [
          {
            value: false,
            label: "Save",
            tip: "Saves to ~/Pictures/Screenshots\nC changes between saving and copying"
          },
          {
            value: true,
            label: "Copy",
            tip: "Copies the picture to the clipboard\nC changes between saving and copying"
          }
        ]
        current: root.copying
        onChosen: value => root.copying = value
      }

      Option {
        visible: !root.video
        icon: "timer"
        text: root.delaySeconds > 0 ? `${root.delaySeconds} s` : "No wait"
        chosen: root.delaySeconds > 0
        tooltipText: "Wait before the picture: 3, 5 or 10 seconds\nD changes it"
        onClicked: root.wait()
      }

      Option {
        visible: root.video && !Services.Recorder.recording
        icon: chosen ? "microphone" : "microphone-off"
        text: chosen ? "Microphone on" : "Microphone off"
        chosen: Config.Config.recordMicrophone
        tooltipText: "Whether a recording has your voice too\nM changes it"
        onClicked: Config.Settings.set("recordMicrophone", !Config.Config.recordMicrophone)
      }

      Components.Button {
        icon: "close"
        iconColor: Core.Theme.textDim
        tooltipText: "Close"
        onClicked: Services.Panels.close()
      }
    }
  }

  component Option: Components.Button {
    property bool chosen: false

    implicitHeight: Core.Style.controlHeightM
    padding: Core.Style.spaceM
    textColor: chosen ? Core.Theme.accent : Core.Theme.textDim
    iconColor: textColor
    backgroundColor: chosen ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint) : Core.Theme.cardBg
  }

  component Surface: Item {
    id: surface

    default property alias content: row.data

    width: row.implicitWidth + Core.Style.spaceM * 2
    height: Core.Style.controlHeightL

    Components.Elevation {
      surface: back
      level: 2
      radius: back.radius
    }

    Rectangle {
      id: back

      anchors.fill: parent
      radius: Core.Style.radiusL
      color: Core.Theme.panelBg
      border.color: Core.Theme.surfaceHover
      border.width: Core.Style.borderThin
    }

    RowLayout {
      id: row

      anchors.centerIn: parent
      spacing: Core.Style.spaceM
    }
  }
}
