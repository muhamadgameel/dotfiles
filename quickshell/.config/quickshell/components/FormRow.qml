import QtQuick
import QtQuick.Layouts
import "../core" as Core

import "." as Components

/**
* FormRow - Row with label and optional control (toggle/value)
*
* Usage:
*   FormRow {
*       label: "Enable notifications"
*       toggleChecked: settings.notifications
*       onToggled: settings.notifications = checked
*   }
*
*   FormRow {
*       label: "Version"
*       hasToggle: false
*       valueText: "1.0.0"
*   }
*/
Components.Card {
  id: root

  property string icon: ""
  property string label: "Label"
  property bool hasToggle: true
  property bool toggleChecked: false
  property string valueText: ""

  signal toggled(bool checked)

  Layout.fillWidth: true
  implicitHeight: Core.Style.controlHeightM

  RowLayout {
    anchors.fill: parent
    anchors.leftMargin: Core.Style.spaceM
    anchors.rightMargin: Core.Style.spaceM
    spacing: Core.Style.spaceM

    Components.Icon {
      visible: root.icon !== ""
      icon: root.icon
      size: Core.Style.iconSize
      color: Core.Theme.textDim
    }

    Components.Text {
      text: root.label
      Layout.fillWidth: true
    }

    Components.Text {
      visible: root.valueText !== ""
      text: root.valueText
      color: Core.Theme.textDim
    }

    Components.Toggle {
      visible: root.hasToggle
      checked: root.toggleChecked
      onToggled: checked => root.toggled(checked)
    }
  }
}
