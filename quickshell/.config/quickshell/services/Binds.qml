pragma Singleton

import QtQuick
import Quickshell

import "../core" as Core

/**
* Binds - the keys Hyprland has bound, to show beside what they do
*
* A bind is found by its description, the one written in
* hypr/settings/keybinds.lua: a key changed there shows here after the next
* refresh(), and a description reworded there loses its key here.
*
* Usage:
*   Services.Binds.key("Screenshot region to file")  // "Print", or ""
*/
Singleton {
  id: root

  // description → "Super+Shift+Print"
  property var _keys: ({})

  // Hyprland's modifier mask, in the order a chord is said.
  readonly property var _mods: ({
      Super: 64,
      Ctrl: 4,
      Alt: 8,
      Shift: 1
    })

  function key(description) {
    return root._keys[description] ?? "";
  }

  function refresh() {
    _list.running = true;
  }

  Component.onCompleted: root.refresh()

  Core.Command {
    id: _list

    command: ["hyprctl", "binds", "-j"]

    onDone: (code, out) => {
      const keys = {};
      for (const bind of Core.Utils.parseJson(out, [])) {
        if (!bind.description)
          continue;
        const mods = Object.keys(root._mods).filter(name => bind.modmask & root._mods[name]);
        keys[bind.description] = mods.concat(bind.key).join("+");
      }
      root._keys = keys;
    }
  }
}
