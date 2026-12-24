import QtQuick

import "../core" as Core

/**
* Text - a label in the shell's font, sizes and colours
*
* Usage:
*   Text { text: "Hello" }
*
*   Text { text: "CPU"; size: Style.fontXL; weight: Font.Bold }
*
*   // Multi-line with wrap (give it a width via Layout.fillWidth)
*   Text { Layout.fillWidth: true; text: "Long..."; wrapMode: Text.Wrap }
*/
Text {
  id: root

  property real size: Core.Style.fontM
  // Small print is lighter, so that it does not compete with what it explains.
  property int weight: root.size < Core.Style.fontM ? Core.Style.weightNormal : Core.Style.weightMedium

  font.family: Core.Style.fontFamily
  font.pixelSize: root.size
  font.weight: root.weight
  color: Core.Theme.text
  elide: Text.ElideRight
  textFormat: Text.PlainText
  verticalAlignment: Text.AlignVCenter

  Behavior on color {
    AnimFast {}
  }
}
