import QtQuick

import "../../../components" as Components
import "../../../core" as Core

/**
* BarButton - a button at the bar's height, round like the pills it sits in
*
* `dot` shows a small pulsing dot under the icon in that colour; transparent
* shows none. `dotLoops` is how many times it pulses when it appears.
*
* `shown` lets it grow into the bar and shrink out of it, where `visible` would shove its
* neighbours in one frame.
*/
Components.Button {
  id: root

  property color dot: Core.Theme.transparent
  property alias dotLoops: statusDot.pulseLoops

  property bool shown: true

  visible: root.shown || root.implicitWidth > 0
  opacity: root.shown ? 1 : 0
  clip: root.implicitWidth !== root.contentWidth

  iconSize: Core.Style.iconSize
  implicitWidth: root.shown ? root.contentWidth : 0
  implicitHeight: Core.Style.widgetSize

  // Its words come and go too.
  Behavior on implicitWidth {
    Components.AnimFast {}
  }
  radius: Core.Style.pill(height)

  Components.StatusDot {
    id: statusDot
    anchors.bottom: parent.bottom
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottomMargin: Core.Style.spaceXXS
    visible: root.dot.a > 0
    pulse: true
    color: root.dot
  }
}
