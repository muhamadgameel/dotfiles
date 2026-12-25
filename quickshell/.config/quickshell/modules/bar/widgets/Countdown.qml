import QtQuick
import QtQuick.Shapes

import "../../../components" as Components
import "../../../core" as Core
import "../../../services" as Services

/**
* Countdown - the time left until the next reminder, in a ring that runs down
*
* The tooltip names them all. A click asks for another one.
*/
MouseArea {
  id: root

  // What it last showed, while it goes.
  property var next: null

  Binding {
    target: root
    property: "next"
    value: Services.Reminders.pending[0]
    when: Services.Reminders.pending.length > 0
    restoreMode: Binding.RestoreNone
  }

  readonly property string tooltipText: [...Services.Reminders.pending.map(reminder => `${Qt.formatTime(new Date(reminder.at), "h:mm AP")}  ${reminder.text}`), "", "Click: set another reminder"].join("\n")

  implicitWidth: Core.Style.islandHeight
  implicitHeight: Core.Style.islandHeight

  hoverEnabled: true
  cursorShape: Qt.PointingHandCursor

  onEntered: Services.Tooltip.show(root, root.tooltipText, "auto")
  onExited: Services.Tooltip.hide(root)
  onTooltipTextChanged: Services.Tooltip.refresh(root, root.tooltipText)
  Component.onDestruction: Services.Tooltip.forget(root)

  Shape {
    id: ring

    readonly property real share: root.next ? Core.Utils.clamp((root.next.at - Services.Reminders.now) / (root.next.at - root.next.set), 0, 1) : 0

    anchors.centerIn: parent
    width: Core.Style.px(28)
    height: width
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: Core.Theme.alpha(Core.Theme.success, Core.Style.opacityTintStrong)
      strokeWidth: Core.Style.px(2)
      fillColor: Core.Theme.transparent

      PathAngleArc {
        centerX: ring.width / 2
        centerY: ring.height / 2
        radiusX: ring.width / 2 - Core.Style.px(1)
        radiusY: radiusX
        sweepAngle: 360
      }
    }

    ShapePath {
      strokeColor: Core.Theme.success
      strokeWidth: Core.Style.px(2)
      fillColor: Core.Theme.transparent
      capStyle: ShapePath.RoundCap

      PathAngleArc {
        centerX: ring.width / 2
        centerY: ring.height / 2
        radiusX: ring.width / 2 - Core.Style.px(1)
        radiusY: radiusX
        startAngle: -90
        sweepAngle: 360 * ring.share
      }
    }
  }

  Components.Text {
    anchors.centerIn: parent
    text: root.next ? Services.Reminders.timeLeft(root.next) : ""
    size: Core.Style.fontXS
    weight: Core.Style.weightBold
  }
}
