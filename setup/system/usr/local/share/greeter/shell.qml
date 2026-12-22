import QtQuick
import Quickshell
import Quickshell.Wayland

// The login screen that greetd starts. It runs as a user of its own, which cannot
// read any home folder, so it uses nothing from the desktop's shell.
//
// .claude/skills/quickshell-dev/scripts/greeter-test shows it in a window, against
// a pretend login.
ShellRoot {
  id: root

  readonly property bool inWindow: Quickshell.env("GREETER_WINDOW") !== null

  Variants {
    model: root.inWindow ? [] : Quickshell.screens

    PanelWindow {
      id: panel

      required property var modelData

      // The password goes to one screen; the others show the same background.
      readonly property bool asks: panel.modelData === Quickshell.screens[0]

      screen: panel.modelData
      color: "#1a1b26"

      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.exclusionMode: ExclusionMode.Ignore
      WlrLayershell.keyboardFocus: panel.asks ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

      Login {
        anchors.fill: parent
        asks: panel.asks
      }
    }
  }

  LazyLoader {
    active: root.inWindow

    FloatingWindow {
      title: "Login screen test"
      implicitWidth: 1280
      implicitHeight: 800
      color: "#1a1b26"
      onClosed: Qt.quit()

      Login {
        anchors.fill: parent
        asks: true
      }
    }
  }
}
