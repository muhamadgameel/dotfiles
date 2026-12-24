import QtQuick

/**
* Confirm - the second press that something final waits for
*
* The first ask() marks what is asked about as pending and returns false; the next
* one, for the same thing within five seconds, returns true.
*
* Usage:
*   Core.Confirm {
*       id: confirm
*   }
*
*   text: confirm.pending === app.name ? "Click again" : "End"
*   onClicked: {
*       if (confirm.ask(app.name))
*           end(app);
*   }
*/
Timer {
  id: root

  // null while nothing waits.
  property var pending: null
  property real _askedAt: 0

  interval: 5000
  onTriggered: root.cancel()

  function ask(what): bool {
    if (root.pending !== what) {
      root.pending = what;
      root._askedAt = Date.now();
      root.restart();
      return false;
    }

    // The second click of a double-click, and a key that bounces, land here too.
    if (Date.now() - root._askedAt < Application.styleHints.mouseDoubleClickInterval)
      return false;

    root.cancel();
    return true;
  }

  function cancel() {
    root.stop();
    root.pending = null;
  }
}
