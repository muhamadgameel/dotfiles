pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

import "../config" as Config
import "../services" as Services

/**
* LockScreen - what hyprlock shows of the shell: the wallpaper, and a line with the music
* that plays, the battery and the weather
*
* hyprlock is a program of its own, so that a fault in the shell can't open the screen. It
* sources the wallpaper's path when it starts, and reads the line every few seconds.
*/
Singleton {
  id: root

  readonly property string line: [Services.Media.isPlaying ? Services.Media.summary.slice(0, 60) : "", UPower.displayDevice.isLaptopBattery ? `${Math.round(UPower.displayDevice.percentage * 100)}%` : "", Services.Weather.ready ? `${Math.round(Services.Weather.temperature)}°` : ""].filter(part => part !== "").map(root.plain).join("      ")

  // hyprlock renders markup and fills in names such as $USER; a title comes from anywhere.
  function plain(text) {
    return text.replace(/\s+/g, " ").replace(/[&<>$]/g, sign => `&#${sign.charCodeAt(0)};`);
  }

  // Something has to name a singleton for it to exist.
  function start() {
  }

  function _save() {
    if (Config.Settings.directoryReady && Services.Wallpaper.current !== "")
      // A lone # starts a comment there.
      wallpaper.setText(`# Written by quickshell (services/LockScreen.qml).\n$wallpaper = ${Services.Wallpaper.current.replace(/#/g, "##")}\n`);
  }

  onLineChanged: note.setText(root.line)
  Component.onCompleted: {
    note.setText(root.line);
    root._save();
  }

  Connections {
    target: Services.Wallpaper

    function onCurrentChanged() {
      root._save();
    }
  }

  Connections {
    target: Config.Settings

    function onDirectoryReadyChanged() {
      root._save();
    }
  }

  FileView {
    id: wallpaper

    path: `${Config.Settings.directory}/hyprlock-wallpaper.conf`
    printErrors: false
  }

  // In memory: what played doesn't stay on the disk.
  FileView {
    id: note

    path: `${Quickshell.env("XDG_RUNTIME_DIR")}/quickshell-lock-line`
    printErrors: false
  }
}
