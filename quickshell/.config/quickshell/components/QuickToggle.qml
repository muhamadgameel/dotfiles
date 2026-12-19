import QtQuick
import QtQuick.Layouts
import "../core" as Core

import "." as Components

/**
* QuickToggle - a quick-settings tile
*
* Tap the tile to toggle the setting; tap the chevron (or right-click) to open
* the full panel for it. While on, the tile is tinted with the accent and its
* icon sits on an accent square, so the state reads at a glance without a grid
* of them turning into a block of colour.
*
* Usage:
*   QuickToggle {
*       icon: "wifi"
*       label: "Wi-Fi"
*       subtitle: "Home network"
*       active: Services.Network.wifiEnabled
*       hasDetails: true
*       onToggled: Services.Network.setWifiEnabled(!active)
*       onDetailsRequested: Services.Panels.open("network", screen)
*   }
*/
Components.Card {
  id: root

  property string icon: ""
  property string label: ""
  property string subtitle: ""
  property bool active: false

  // Waiting on the change to land (a systemctl call, say): the icon gives way
  // to a spinner, and further taps are refused until it does.
  property bool busy: false

  // Show the chevron that opens the full panel for this setting.
  property bool hasDetails: false

  signal toggled
  signal detailsRequested

  readonly property int _pad: (Core.Style.controlHeightL - Core.Style.controlHeightS) / 2

  implicitHeight: Core.Style.controlHeightL
  radius: Core.Style.radiusM

  interactive: !root.busy
  opacity: root.enabled ? 1 : Core.Style.opacityDisabled

  backgroundColor: root.active ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint) : Core.Theme.cardBg
  hoverColor: root.active ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : Core.Theme.surface
  activeColor: root.active ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong + Core.Style.opacityHover) : Core.Theme.surfaceActive

  acceptedButtons: Qt.LeftButton | Qt.RightButton
  onClicked: button => {
    if (button === Qt.RightButton && root.hasDetails)
      root.detailsRequested();
    else if (button === Qt.LeftButton)
      root.toggled();
  }

  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: root._pad
    anchors.rightMargin: root.hasDetails ? Core.Style.spaceXS : root._pad
    spacing: Core.Style.spaceS

    Rectangle {
      Layout.preferredWidth: Core.Style.controlHeightS
      Layout.preferredHeight: Core.Style.controlHeightS
      radius: Core.Style.radiusM
      color: root.active ? Core.Theme.accent : Core.Theme.alpha(Core.Theme.text, Core.Style.opacityHover)

      Behavior on color {
        Components.AnimFast {}
      }

      Components.Icon {
        anchors.centerIn: parent
        visible: !root.busy
        icon: root.icon
        size: Core.Style.fontXL
        color: root.active ? Core.Theme.bg : Core.Theme.textDim
      }

      Components.Spinner {
        anchors.centerIn: parent
        visible: root.busy
        size: Core.Style.fontL
        color: root.active ? Core.Theme.bg : Core.Theme.accent
      }
    }

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 0

      Components.Text {
        Layout.fillWidth: true
        text: root.label
        weight: Core.Style.weightMedium
      }

      Components.Text {
        Layout.fillWidth: true
        visible: root.subtitle !== ""
        text: root.subtitle
        size: Core.Style.fontXS
        color: Core.Theme.textDim
      }
    }

    Components.Button {
      visible: root.hasDetails
      Layout.preferredHeight: Core.Style.controlHeightS
      icon: "chevron-right"
      iconSize: Core.Style.fontM
      iconColor: Core.Theme.textDim
      padding: Core.Style.spaceXS
      tooltipText: "More settings"
      onClicked: root.detailsRequested()
    }
  }
}
