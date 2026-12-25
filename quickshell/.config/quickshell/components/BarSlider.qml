import QtQuick

import "../core" as Core
import "." as Components

/**
* BarSlider - a slider drawn as a filled bar, with its icon, name and figure on it
*
* The icon is a button when iconTooltip is set, and hasDetails puts a chevron at the end
* that opens the full panel.
*
* Usage:
*   BarSlider {
*       icon: "volume-high"
*       iconTooltip: "Mute"
*       label: "Speakers"
*       value: Services.Audio.volume
*       onIconClicked: Services.Audio.toggleMute()
*       onValueUpdated: value => Services.Audio.setVolume(value)
*   }
*/
Components.Slider {
  id: root

  property string icon: ""
  property color iconColor: Core.Theme.text
  property string iconTooltip: ""
  property string label: ""
  property color labelColor: Core.Theme.text
  property color tint: Core.Theme.accent
  property string valueText: Math.round(root.value * 100) + "%"

  property bool hasDetails: false

  signal iconClicked
  signal detailsRequested

  trackHeight: Core.Style.controlHeightM
  handleSize: 0
  trackRadius: Core.Style.radiusM
  trackColor: Core.Theme.cardBg
  progressColor: Core.Theme.alpha(root.tint, 0.3)

  Components.Button {
    id: iconButton

    anchors.left: parent.left
    anchors.leftMargin: Core.Style.px(2)
    anchors.verticalCenter: parent.verticalCenter
    icon: root.icon
    iconColor: root.iconColor
    tooltipText: root.iconTooltip
    enabled: root.iconTooltip !== ""
    // Keep the icon at full strength when it is not a button here.
    opacity: 1
    onClicked: root.iconClicked()
  }

  Components.Text {
    anchors.left: iconButton.right
    anchors.right: figure.left
    anchors.rightMargin: Core.Style.spaceS
    anchors.verticalCenter: parent.verticalCenter
    visible: root.label !== ""
    text: root.label
    color: root.labelColor
  }

  Components.Text {
    id: figure

    anchors.right: root.hasDetails ? details.left : parent.right
    anchors.rightMargin: root.hasDetails ? 0 : Core.Style.spaceM
    anchors.verticalCenter: parent.verticalCenter
    text: root.valueText
    size: Core.Style.fontS
    color: Core.Theme.textDim
  }

  Components.Button {
    id: details

    anchors.right: parent.right
    anchors.rightMargin: Core.Style.spaceXXS
    anchors.verticalCenter: parent.verticalCenter
    visible: root.hasDetails
    icon: "chevron-right"
    iconSize: Core.Style.fontM
    iconColor: Core.Theme.textDim
    tooltipText: "More settings"
    onClicked: root.detailsRequested()
  }
}
