pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* PowerPanel - session actions, as a row in the middle of the screen
*
* Anything that ends the session needs a second, explicit press. A misclick or
* a stray key should not log you out of a full desktop.
*/
PanelWindow {
  id: root

  readonly property bool isOpen: Services.Panels.isOpen("power", Services.Panels.targetScreen)
  property int selected: 0
  // id of the destructive action awaiting confirmation, "" when none.
  property string pendingAction: ""

  function trigger(index) {
    const action = Services.Power.actions[index];
    root.selected = index;
    if (action.destructive && root.pendingAction !== action.id) {
      root.pendingAction = action.id;
      confirmTimeout.restart();
      return;
    }

    Services.Panels.close();
    Services.Power.run(action.id);
  }

  function move(step) {
    const count = Services.Power.actions.length;
    root.pendingAction = "";
    root.selected = (root.selected + step + count) % count;
  }

  screen: Services.Panels.targetScreen
  visible: root.isOpen
  color: Core.Theme.transparent

  // Never reopen already armed. The window goes at once, with no animation: a
  // session lock freezes one in flight until the screen is unlocked.
  onVisibleChanged: {
    root.selected = 0;
    root.pendingAction = "";
    if (!visible)
      Qt.callLater(() => Services.Panels.release("power"));
  }

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  WlrLayershell.namespace: "quickshell-power-panel"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.exclusionMode: ExclusionMode.Ignore
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

  // Disarm on its own, so a forgotten confirmation does not stay live.
  Timer {
    id: confirmTimeout
    interval: 5000
    onTriggered: root.pendingAction = ""
  }

  Rectangle {
    anchors.fill: parent
    color: Core.Theme.alpha(Core.Theme.shadow, 0.4)

    Components.AnimFast on opacity {
      from: 0
      to: 1
    }

    MouseArea {
      anchors.fill: parent
      onClicked: Services.Panels.close()
    }

    // A Shortcut finds the key's Latin letter on any keyboard layout. autoRepeat
    // is off so that a held key cannot confirm what it has just armed.
    Shortcut {
      sequence: "Escape"
      onActivated: Services.Panels.close()
    }

    Shortcut {
      sequences: ["Left", "Shift+Tab"]
      onActivated: root.move(-1)
    }

    Shortcut {
      sequences: ["Right", "Tab"]
      onActivated: root.move(1)
    }

    Shortcut {
      sequences: ["Return", "Enter", "Space"]
      autoRepeat: false
      onActivated: root.trigger(root.selected)
    }

    Rectangle {
      anchors.centerIn: parent
      width: column.implicitWidth + Core.Style.spaceM * 2
      height: column.implicitHeight + Core.Style.spaceM * 2
      radius: Core.Style.radiusL
      color: Core.Theme.panelBg

      border {
        color: Core.Theme.surfaceHover
        width: Core.Style.borderThin
      }

      // For Panels.dismiss(): a click on the row is not a click away from it.
      HoverHandler {
        onHoveredChanged: Services.Panels.pointerOverPanel = hovered
      }

      MouseArea {
        anchors.fill: parent
      }

      Column {
        id: column

        anchors.centerIn: parent
        spacing: Core.Style.spaceM

        Row {
          spacing: Core.Style.spaceS

          Repeater {
            model: Services.Power.actions

            delegate: Rectangle {
              id: actionButton

              required property var modelData
              required property int index

              readonly property bool current: root.selected === actionButton.index
              readonly property color tint: root.pendingAction === actionButton.modelData.id ? Core.Theme.error : Core.Theme.accent

              width: Core.Style.px(84)
              height: content.implicitHeight + Core.Style.spaceM * 2
              radius: Core.Style.radiusM
              color: actionButton.current ? Core.Theme.alpha(actionButton.tint, Core.Style.opacityTintStrong) : mouseArea.containsMouse ? Core.Theme.alpha(Core.Theme.text, Core.Style.opacityHover) : Core.Theme.transparent

              Behavior on color {
                Components.AnimFast {}
              }

              Column {
                id: content

                anchors.centerIn: parent
                spacing: Core.Style.spaceS

                Components.Icon {
                  anchors.horizontalCenter: parent.horizontalCenter
                  icon: actionButton.modelData.icon
                  size: Core.Style.px(26)
                  color: actionButton.current ? actionButton.tint : Core.Theme.textDim
                }

                Components.Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: actionButton.modelData.label
                }

                Rectangle {
                  anchors.horizontalCenter: parent.horizontalCenter
                  width: keyLabel.implicitWidth + Core.Style.spaceS * 2
                  height: keyLabel.implicitHeight + Core.Style.spaceXS
                  radius: Core.Style.radiusS
                  color: Core.Theme.surfaceHover

                  Components.Text {
                    id: keyLabel

                    anchors.centerIn: parent
                    text: actionButton.modelData.key
                    size: Core.Style.fontS
                    color: Core.Theme.textDim
                  }
                }
              }

              MouseArea {
                id: mouseArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.trigger(actionButton.index)
              }

              Shortcut {
                sequence: actionButton.modelData.key
                autoRepeat: false
                onActivated: root.trigger(actionButton.index)
              }
            }
          }
        }

        Components.Text {
          readonly property string verb: Services.Power.actions[root.selected].label.toLowerCase()

          anchors.horizontalCenter: parent.horizontalCenter
          text: root.pendingAction !== "" ? `Press again to ${verb}` : `Enter to ${verb}`
          size: Core.Style.fontS
          color: root.pendingAction !== "" ? Core.Theme.error : Core.Theme.textDim
        }
      }
    }
  }
}
