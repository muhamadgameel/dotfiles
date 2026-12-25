import QtQuick
import QtQuick.Layouts

import "../core" as Core
import "../services" as Services
import "." as Components

/**
* SeekBar - where the track on show is, and how long it is
*/
ColumnLayout {
  id: root

  property color tint: Core.Theme.accent
  property color dragTint: root.tint
  // Off where the arrows seek from anywhere.
  property alias tabStop: bar.activeFocusOnTab

  visible: Services.Media.lengthSupported
  spacing: Core.Style.spaceXS

  // Seeks once, on release. Seeking on every step of a drag sent a
  // SetPosition per pixel, and the position poll dragged the handle back
  // under the pointer between them.
  Components.Slider {
    id: bar

    Layout.fillWidth: true
    enabled: Services.Media.canSeek
    value: Services.Media.progress
    liveUpdate: false
    animateValue: false
    trackColor: Core.Theme.alpha(Core.Theme.text, Core.Style.opacityTint)
    progressColor: root.tint
    handleDragColor: root.dragTint
    trackHeight: Core.Style.px(6)
    handleSize: Core.Style.px(12)
    onValueUpdated: value => Services.Media.seekFraction(value)
  }

  RowLayout {
    Layout.fillWidth: true

    // Follows the handle while dragging, so the time you will land on
    // shows before you let go.
    Components.Text {
      text: Core.Utils.formatClock(bar.displayValue * Services.Media.length)
      size: Core.Style.fontXS
      color: bar.dragging ? root.dragTint : Core.Theme.textDim
    }

    Components.Spacer {}

    Components.Text {
      text: Core.Utils.formatClock(Services.Media.length)
      size: Core.Style.fontXS
      color: Core.Theme.textDim
    }
  }
}
