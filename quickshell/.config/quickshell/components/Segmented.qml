pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "../core" as Core
import "." as Components

/**
* Segmented - one choice out of a few, side by side
*
* choices are { value, label }, with an optional tip for the tooltip and
* hidden to leave one out.
*/
Rectangle {
  id: root

  property var choices: []
  property var current

  signal chosen(var value)

  implicitHeight: Core.Style.controlHeightM
  radius: Core.Style.radiusM
  color: Core.Theme.cardBg

  RowLayout {
    anchors.fill: parent
    anchors.margins: Core.Style.px(3)
    spacing: 0
    uniformCellSizes: true

    Repeater {
      model: root.choices

      delegate: Components.Button {
        id: choice

        required property var modelData

        readonly property bool current: root.current === choice.modelData.value

        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: !choice.modelData.hidden
        backgroundColor: choice.current ? Core.Theme.accent : Core.Theme.transparent
        hoverColor: choice.current ? Core.Theme.accentHover : Core.Theme.transparent
        text: choice.modelData.label
        textColor: choice.current ? Core.Theme.bg : Core.Theme.textDim
        tooltipText: choice.modelData.tip ?? ""
        onClicked: root.chosen(choice.modelData.value)
      }
    }
  }
}
