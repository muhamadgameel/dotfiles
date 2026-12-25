import QtQuick
import QtQuick.Layouts
import "../core" as Core

import "." as Components

/**
* PanelHeader - a panel's title and live status
*
* Every panel colours its icon by state - accent while connected or on, grey
* while off, red while muted - so the icon sits in a chip tinted with that same
* colour. A bare grey glyph on a dark panel read as unstyled rather than as
* "off"; a tinted chip reads as state before the title does.
*
* The subtitle is the panel's live status (uptime, network, output device), so
* it is set to be read rather than to recede.
*
* Usage:
*   PanelHeader {
*       icon: "settings"
*       iconColor: Theme.accent
*       title: "Settings"
*       subtitle: "Configure your preferences"
*       onCloseClicked: panel.close()
*   }
*/
RowLayout {
  id: root

  property string icon: ""
  property color iconColor: Core.Theme.text
  property string title: ""
  property string subtitle: ""
  property color subtitleColor: Core.Theme.textDim

  // On a page opened over another one: a way back, in the icon's place.
  property bool nested: false

  // What goes before the close button.
  property alias tools: toolRow.data

  signal closeClicked
  signal backClicked

  // Prevent expanding in parent ColumnLayout
  Layout.fillHeight: false
  Layout.fillWidth: true

  Layout.margins: Core.Style.panelPadding

  spacing: Core.Style.spaceM

  Components.Button {
    Layout.leftMargin: -Core.Style.spaceS
    Layout.rightMargin: -Core.Style.spaceS
    visible: root.nested
    icon: "chevron-left"
    iconSize: Core.Style.fontXL
    tooltipText: "Back"
    tooltipDirection: "right"
    onClicked: root.backClicked()
  }

  Rectangle {
    visible: root.icon !== "" && !root.nested
    Layout.preferredWidth: Core.Style.controlHeightM
    Layout.preferredHeight: Core.Style.controlHeightM
    radius: Core.Style.radiusM
    color: Core.Theme.alpha(root.iconColor, Core.Style.opacityTint)

    Behavior on color {
      Components.AnimFast {}
    }

    Components.Icon {
      anchors.centerIn: parent
      icon: root.icon
      size: Core.Style.fontXL
      color: root.iconColor
    }
  }

  ColumnLayout {
    Layout.fillWidth: true
    spacing: 0

    Components.Text {
      Layout.fillWidth: true
      text: root.title
      size: Core.Style.fontXL
      font.weight: Core.Style.weightBold
      wrapMode: Text.Wrap
      maximumLineCount: 2
    }

    Components.Text {
      Layout.fillWidth: true
      visible: root.subtitle !== ""
      text: root.subtitle
      size: Core.Style.fontM
      color: root.subtitleColor
    }
  }

  RowLayout {
    id: toolRow

    // In line with the close button, whatever their height.
    Layout.alignment: Qt.AlignTop
    Layout.preferredHeight: closeButton.height
    visible: children.length > 0
    spacing: Core.Style.spaceS
  }

  // Neutral, not the danger variant: closing a panel loses nothing, and a red
  // hover read as a destructive action.
  Components.Button {
    id: closeButton

    Layout.alignment: Qt.AlignTop
    icon: "close"
    iconColor: Core.Theme.textDim
    tooltipText: "Close"
    tooltipDirection: "left"
    onClicked: root.closeClicked()
  }
}
