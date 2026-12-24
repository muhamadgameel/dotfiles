import QtQuick
import QtQuick.Layouts

import "../core" as Core
import "." as Components

/**
* Tile - an icon on a square beside a label and a small line
*
* What a click does is up to the caller. Children sit at the right end.
*
* Usage:
*   Tile {
*       icon: "wifi"
*       label: "Home network"
*       subtitle: "Saved, tap to join"
*       onClicked: join()
*   }
*/
Components.Card {
  id: root

  property string icon: ""
  property string label: ""
  property string subtitle: ""

  // On: tinted with the accent, the icon's square filled with it.
  property bool active: false
  // The icon gives way to a spinner, and clicks are refused.
  property bool busy: false
  // Waiting for a second click: red, the words too.
  property bool armed: false

  property int endMargin: Core.Style.spaceS
  default property alias trailing: row.data

  // The pointer is on the tile, or the keyboard is on it or on a button in it.
  readonly property bool reached: {
    for (let item = root.Window.activeFocusItem; item; item = item.parent) {
      if (item === root)
        return true;
    }
    return root.hovered;
  }

  readonly property bool _lit: root.active || root.armed
  readonly property color _tone: root.armed ? Core.Theme.error : Core.Theme.accent

  implicitHeight: Core.Style.controlHeightL
  radius: Core.Style.radiusM

  interactive: !root.busy
  opacity: root.enabled ? 1 : Core.Style.opacityDisabled

  backgroundColor: root._lit ? Core.Theme.alpha(root._tone, Core.Style.opacityTint) : Core.Theme.cardBg
  hoverColor: root._lit ? Core.Theme.alpha(root._tone, Core.Style.opacityTintStrong) : Core.Theme.surface
  activeColor: root._lit ? Core.Theme.alpha(root._tone, Core.Style.opacityTintStrong + Core.Style.opacityHover) : Core.Theme.surfaceActive

  RowLayout {
    id: row

    anchors.fill: parent
    anchors.leftMargin: (Core.Style.controlHeightL - Core.Style.controlHeightS) / 2
    anchors.rightMargin: root.endMargin
    spacing: Core.Style.spaceS

    Rectangle {
      Layout.preferredWidth: Core.Style.controlHeightS
      Layout.preferredHeight: Core.Style.controlHeightS
      radius: Core.Style.radiusM
      color: root._lit ? root._tone : Core.Theme.alpha(Core.Theme.text, Core.Style.opacityHover)

      Behavior on color {
        Components.AnimFast {}
      }

      Components.Icon {
        anchors.centerIn: parent
        visible: !root.busy
        icon: root.icon
        size: Core.Style.fontXL
        color: root._lit ? Core.Theme.bg : Core.Theme.textDim
      }

      Components.Spinner {
        anchors.centerIn: parent
        visible: root.busy
        size: Core.Style.fontL
        color: root._lit ? Core.Theme.bg : Core.Theme.accent
      }
    }

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 0

      Components.Text {
        Layout.fillWidth: true
        text: root.label
        weight: Core.Style.weightMedium
        color: root.armed ? Core.Theme.error : Core.Theme.text
      }

      Components.Text {
        Layout.fillWidth: true
        visible: root.subtitle !== ""
        text: root.subtitle
        size: Core.Style.fontXS
        color: root.armed ? Core.Theme.error : Core.Theme.textDim
      }
    }
  }
}
