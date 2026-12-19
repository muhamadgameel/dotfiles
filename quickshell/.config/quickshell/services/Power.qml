pragma Singleton

import QtQuick
import Quickshell

import "../core" as Core

/**
* Power - session and power actions
*
* Commands mirror the ones already bound in hypr/settings/keybinds.lua, so the
* menu and the keybinds do the same thing: logind to lock, `uwsm stop` to log
* out (the session is uwsm-managed), systemctl for the rest.
*
* Actions run detached - the shell is about to go away in most of these cases,
* so nothing should be waiting on a child process.
*/
Singleton {
  id: root

  readonly property var actions: [
    {
      id: "lock",
      label: "Lock",
      icon: "lock",
      key: "L",
      destructive: false,
      // hypridle answers with its lock_cmd, so hyprlock never runs inside the shell's unit.
      command: ["loginctl", "lock-session"]
    },
    {
      id: "suspend",
      label: "Suspend",
      icon: "moon",
      key: "S",
      destructive: false,
      command: ["systemctl", "suspend"]
    },
    {
      id: "logout",
      label: "Log out",
      icon: "logout",
      key: "O",
      destructive: true,
      command: ["uwsm", "stop"]
    },
    {
      id: "reboot",
      label: "Restart",
      icon: "refresh",
      key: "R",
      destructive: true,
      command: ["systemctl", "reboot"]
    },
    {
      id: "poweroff",
      label: "Shut down",
      icon: "power",
      key: "P",
      destructive: true,
      command: ["systemctl", "poweroff"]
    }
  ]

  function find(id) {
    return actions.find(a => a.id === id) ?? null;
  }

  /**
  * Run a power action by id.
  *
  * Callers are responsible for confirming destructive actions first - see
  * PowerPanel, which requires a second press for anything that ends the
  * session.
  */
  function run(id) {
    const action = find(id);
    if (!action) {
      Core.Logger.w("Power", `Unknown action: ${id}`);
      return false;
    }

    Core.Logger.i("Power", `Running: ${action.label}`);
    Quickshell.execDetached(action.command);
    return true;
  }
}
