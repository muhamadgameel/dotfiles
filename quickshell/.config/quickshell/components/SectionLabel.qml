import QtQuick
import QtQuick.Layouts

import "../core" as Core
import "." as Components

/**
* SectionLabel - the small heading over a group, with its state at the right end
*
* Children follow the value. Outside a layout, give it a width.
*
* Usage:
*   SectionLabel {
*       text: "Night light"
*       value: "on now"
*   }
*/
RowLayout {
  id: root

  property string text: ""
  property string value: ""
  property color valueColor: Core.Theme.textDim

  // For a group whose rows start a little further in.
  property int inset: 0

  Layout.fillWidth: true
  spacing: Core.Style.spaceS

  Components.Text {
    Layout.fillWidth: true
    Layout.leftMargin: root.inset
    Layout.alignment: Qt.AlignBottom
    text: root.text
    size: Core.Style.fontS
    color: Core.Theme.textDim
  }

  Components.Text {
    Layout.alignment: Qt.AlignBottom
    visible: root.value !== ""
    text: root.value
    size: Core.Style.fontS
    color: root.valueColor
  }
}
