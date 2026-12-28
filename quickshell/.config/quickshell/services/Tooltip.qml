pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

import "../services" as Services

/**
* Tooltip - shell-wide tooltip controller
*
* Drives the one tooltip window the whole shell shares. The window is built in
* shell.qml and handed over through `window`, the same way shell.qml pushes
* Logger its level. Building it here meant this service importing modules/popups
* - a service reaching up into the view layer - so it is built where the OSD and
* notification popups already are.
*
* A panel opens under the bar, where the bar's tooltips are. So opening one takes the
* tooltip away, and the bar shows none while it is open.
*/
Singleton {
  id: root

  // The shared TooltipWindow, set by shell.qml. Until then show() does nothing.
  property var window: null

  // The item the tooltip is currently following, if any.
  property Item _target: null

  function show(target, text, direction) {
    if (!target || !text || !root.window)
      return;

    if (Services.Panels.openPanel !== "" && target.QsWindow.window?.WlrLayershell.namespace === "quickshell-bar")
      return;

    // Re-entering the same item (including while it is animating out) must not
    // restart the reveal.
    if (root._target === target)
      return;

    root._target = target;
    root.window.showFor(target, text, direction);
  }

  Connections {
    target: Services.Panels

    function onOpenPanelChanged() {
      root.hide(root._target);
    }
  }

  // Change the text of the tooltip `target` is showing. Anyone else's is left alone.
  function refresh(target, text) {
    if (root._target === target)
      root.window.refresh(target, text);
  }

  // Hide the tooltip `target` is showing. Moving from one item to the next, Qt
  // delivers the new item's enter before the old one's exit, which would
  // otherwise hide the tooltip that had just moved to the new item.
  function hide(target) {
    if (root._target !== target)
      return;

    root._target = null;
    if (root.window)
      root.window.hide();
  }

  /**
  * Forget a target that is going away.
  *
  * Repeater and Variants delegates are destroyed while still hovered. Without
  * this the service keeps comparing against a dead item, and a recycled
  * delegate that lands on the same address is mistaken for "already showing".
  */
  function forget(target) {
    if (root._target !== target)
      return;

    root._target = null;
    if (root.window)
      root.window.release();
  }
}
