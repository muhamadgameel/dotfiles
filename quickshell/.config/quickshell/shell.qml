//@ pragma UseQApplication
// Required by the system tray: QsMenuAnchor.open() renders a platform menu,
// which needs QApplication rather than the default QGuiApplication. Without
// this the right-click menu silently refuses to open and only says so in the
// log

import QtQuick
import Quickshell

import "config" as Config
import "core" as Core
import "modules/bar" as Bar
import "modules/ipc" as Ipc
import "modules/popups" as Popups
import "services" as Services

/**
* shell.qml - entry point
*
* Builds the six things that exist for the whole session: the bar (one window
* per screen, which owns the panels), the OSD, the notification popups, the
* window switcher, the password prompt and the external-control surfaces.
* Everything else is a service singleton pulled in on first use, or a panel
* built lazily by BarWindow.
*
* This is also where Logger's level is set. Logger cannot read Config itself -
* Config reads Settings, and Settings logs - so the dependency is pushed from
* here, where nothing else depends on the result.
*/
ShellRoot {
  id: shell

  // Config.debugMode is persisted, so this follows a `qs ipc call` change to it
  // without a restart.
  Binding {
    target: Core.Logger
    property: "level"
    value: Config.Config.debugMode ? Core.Logger.levelDebug : Core.Logger.levelInfo
  }

  // Quickshell's "Config reloaded" popup blocks `qs ipc` while it is up, and it
  // stays up for as long as the pointer is on it. A failed reload keeps its popup.
  Connections {
    target: Quickshell

    function onReloadCompleted() {
      Quickshell.inhibitReloadPopup();
    }
  }

  Component.onCompleted: {
    // Nothing else reads it, and a singleton only exists once something does.
    Services.ThemeSync.sync();
    Services.Display.apply();
    Services.NightLight.apply();
    Services.Wallpaper.apply();
    Services.LockScreen.start();
    Services.Brightness.ready;
    Services.Sounds.start();
  }

  // === Bar (one per screen), which owns the panels ===
  Bar.BarWindow {}

  // === On-screen display for volume, brightness and friends ===
  Popups.OSD {}

  // === Transient notification popups ===
  Popups.NotificationPopups {}

  // === Alt+Tab's row of window previews ===
  Popups.WindowSwitcher {}

  // === The password prompt: the session's polkit agent ===
  Popups.PasswordPrompt {}

  // === The shared tooltip ===
  // Built here and handed to Services.Tooltip, so that service never has to
  // import the view layer to create it.
  Popups.TooltipWindow {
    id: tooltipWindow
  }

  Binding {
    target: Services.Tooltip
    property: "window"
    value: tooltipWindow
  }

  // === External control: `qs ipc call ...` and Hyprland global shortcuts ===
  Ipc.Ipc {}

  Ipc.Shortcuts {}
}
