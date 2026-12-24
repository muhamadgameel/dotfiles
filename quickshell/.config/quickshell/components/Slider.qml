import QtQuick

import "../core" as Core

/**
* Slider - Horizontal slider control for adjusting values
*
* A draggable slider with smooth animations.
* Ideal for volume, brightness, and similar controls.
*
* The slider never writes `value`. Bind it to the state it controls and apply
* valueUpdated there. It used to assign `value` while dragging, which silently
* broke the caller's binding on the first drag - after that the slider stopped
* following the state, so dragging the volume slider once meant the volume keys
* no longer moved it.
*
* While dragging, and for a moment after letting go, it shows where the handle
* is (displayValue) rather than `value`, so the handle does not snap back before
* the change has made its way through the service and back.
*
* Usage:
*   // Basic slider
*   Slider {
*       value: Services.Audio.volume
*       onValueUpdated: newValue => Services.Audio.setVolume(newValue)
*   }
*
*   // Apply only on release (seeking, where every step is expensive)
*   Slider {
*       value: Services.Media.progress
*       liveUpdate: false
*       onValueUpdated: newValue => Services.Media.seekFraction(newValue)
*   }
*/
Item {
  id: root

  // === Value Properties ===
  property real value: 0
  property real minValue: 0
  property real maxValue: 1
  // What the left and right arrow keys add.
  property real step: 0.05

  // === Styling Properties ===
  property color progressColor: Core.Theme.accent
  property color handleDragColor: Core.Theme.accent
  property int trackHeight: Core.Style.px(8)
  property int handleSize: Core.Style.px(16)
  property real trackRadius: Core.Style.radiusFull
  property color trackColor: Core.Theme.surface

  // === Behavior Properties ===
  // Emit valueUpdated while dragging. False emits once, on release.
  property bool liveUpdate: true

  // Off for a value fed by a poll (the seek bar): each update would start a
  // 150 ms animation, keeping the output rendering most of the time.
  property bool animateValue: true

  // === State (readonly) ===
  readonly property bool hovered: mouseArea.containsMouse
  readonly property bool dragging: mouseArea.pressed

  // What the slider is showing: the handle's own position while it is being
  // moved or settling, the bound value otherwise.
  readonly property real displayValue: root._holding ? root._dragValue : root.value
  readonly property real normalizedValue: root.maxValue > root.minValue ? Core.Utils.clamp((root.displayValue - root.minValue) / (root.maxValue - root.minValue), 0, 1) : 0

  // === Signals ===
  signal valueUpdated(real newValue)

  // === Internal ===
  property real _dragValue: 0

  // Showing _dragValue. Set as a drag starts, and cleared once the
  // bound value catches up (or the grace period runs out) - but never mid-drag,
  // where `value` can move for unrelated reasons, a playing track's position.
  property bool _holding: false

  onValueChanged: {
    if (!root.dragging)
      root._holding = false;
  }

  Timer {
    id: holdTimer
    interval: Core.Style.animSlow * 3
    onTriggered: root._holding = false
  }

  function _hold(newValue) {
    root._dragValue = newValue;
    root._holding = true;
    holdTimer.restart();
  }

  // === Dimensions ===
  implicitWidth: Core.Style.px(200)
  implicitHeight: Math.max(trackHeight, handleSize)

  opacity: enabled ? 1.0 : Core.Style.opacityDisabled

  Behavior on opacity {
    AnimFast {}
  }

  // === Keyboard ===
  activeFocusOnTab: root.enabled

  Keys.onPressed: event => {
    const way = event.key === Qt.Key_Right ? 1 : event.key === Qt.Key_Left ? -1 : 0;
    if (way === 0 || !root.enabled)
      return;
    event.accepted = true;
    const to = Core.Utils.clamp(root.displayValue + way * root.step, root.minValue, root.maxValue);
    if (to === root.displayValue)
      return;
    root._hold(to);
    root.valueUpdated(to);
  }

  // === Track Background ===
  Rectangle {
    id: track
    anchors.centerIn: parent
    width: parent.width
    height: root.trackHeight
    radius: root.trackRadius
    color: root.trackColor

    FocusRing {
      visible: root.activeFocus
    }
  }

  // Normal range marker (100%)
  Rectangle {
    visible: root.minValue === 0 && root.maxValue > 1.0
    anchors.verticalCenter: track.verticalCenter
    width: Core.Style.px(2)
    x: track.width * (1.0 / root.maxValue) - width / 2
    height: Math.min(track.height + Core.Style.px(4), root.height)
    radius: width / 2
    color: Core.Theme.textMuted
    opacity: 0.5
  }

  // === Progress Fill ===
  // With no handle to cover its end, the fill is cut out of a full-width
  // shape, so it follows the track's corners however narrow it is.
  Item {
    anchors.left: track.left
    anchors.verticalCenter: track.verticalCenter
    width: track.width * root.normalizedValue
    height: track.height
    clip: root.handleSize === 0

    Behavior on width {
      enabled: root.animateValue && !root.dragging
      AnimFast {}
    }

    Rectangle {
      width: parent.clip ? track.width : parent.width
      height: track.height
      radius: track.radius
      color: root.progressColor
    }
  }

  // === Handle ===
  Rectangle {
    id: handle
    x: (track.width - width) * root.normalizedValue
    anchors.verticalCenter: track.verticalCenter

    Behavior on x {
      enabled: root.animateValue && !root.dragging
      AnimFast {}
    }
    width: root.handleSize
    height: root.handleSize
    radius: Core.Style.radiusFull
    color: root.dragging ? root.handleDragColor : Core.Theme.text
    scale: root.dragging ? 1.1 : (root.hovered ? 1.05 : 1.0)

    Behavior on color {
      AnimFast {}
    }

    Behavior on scale {
      AnimFast {}
    }
  }

  // === Mouse Handling ===
  MouseArea {
    id: mouseArea
    anchors.fill: parent
    enabled: root.enabled
    hoverEnabled: true
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

    onPressed: mouse => {
      root._hold(root.value);
      updateValue(mouse.x);
    }

    onPositionChanged: mouse => {
      if (pressed) {
        updateValue(mouse.x);
      }
    }

    onReleased: {
      // Restart the grace period from the release, not from the press.
      holdTimer.restart();
      if (!root.liveUpdate)
        root.valueUpdated(root._dragValue);
    }

    function updateValue(mouseX) {
      const normalized = Core.Utils.clamp(mouseX / track.width, 0, 1);
      const newValue = root.minValue + normalized * (root.maxValue - root.minValue);

      if (newValue !== root._dragValue) {
        root._dragValue = newValue;
        if (root.liveUpdate) {
          root.valueUpdated(newValue);
        }
      }
    }
  }
}
