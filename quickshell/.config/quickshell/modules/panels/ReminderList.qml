pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* ReminderList - what you will be reminded of, soonest first, with a way to add one
*/
ColumnLayout {
  id: root

  readonly property var _all: Services.Reminders.pending
  readonly property int _room: 2
  property bool open: false

  spacing: Core.Style.spaceS

  function add() {
    Services.Panels.open("launcher", Services.Panels.targetScreen, "remind ");
  }

  // "10:05 AM, in 24 min", with the day when it is not today.
  function _when(reminder) {
    const at = new Date(reminder.at);
    const today = Qt.formatDate(at, "yyyyMMdd") === Qt.formatDate(new Date(Services.Reminders.now), "yyyyMMdd");
    return `${today ? "" : Qt.formatDate(at, "ddd") + " "}${Services.Time.clock(at)}, in ${Core.Utils.formatDuration(Math.max(60, Math.ceil((reminder.at - Services.Reminders.now) / 60000) * 60))}`;
  }

  Core.Confirm {
    id: confirm
  }

  Components.SectionLabel {
    text: "Reminders"
    inset: Core.Style.spaceXS

    Components.Button {
      icon: "plus"
      iconSize: Core.Style.fontM
      iconColor: Core.Theme.textDim
      padding: Core.Style.spaceXS
      tooltipText: "Set a reminder"
      tooltipDirection: "left"
      onClicked: root.add()
    }
  }

  Repeater {
    model: ScriptModel {
      values: (root.open ? root._all : root._all.slice(0, root._room)).map(reminder => reminder.id)
    }

    delegate: Components.Tile {
      id: tile

      required property string modelData

      readonly property var reminder: root._all.find(reminder => reminder.id === tile.modelData) ?? null

      Layout.fillWidth: true
      icon: tile.armed ? "trash" : "bell"
      label: tile.reminder?.text ?? ""
      subtitle: tile.armed ? "Drop it? Click again" : tile.reminder ? root._when(tile.reminder) : ""
      armed: confirm.pending === tile.modelData
      interactive: tile.armed
      // From the keyboard, Enter and Delete do what the button does.
      activeFocusOnTab: true

      onClicked: root._drop(tile.modelData)
      Keys.onDeletePressed: root._drop(tile.modelData)

      Components.ForgetButton {
        owner: tile
        tooltipText: "Drop this reminder"
        onClicked: root._drop(tile.modelData)
      }
    }
  }

  function _drop(id) {
    if (confirm.ask(id))
      Services.Reminders.cancel(id);
  }

  Components.FoldRow {
    Layout.fillWidth: true
    visible: root._all.length > root._room
    open: root.open
    text: root.open ? "Show less" : `${root._all.length - root._room} more`
    onClicked: root.open = !root.open
  }

  Components.HoverRow {
    Layout.fillWidth: true
    visible: root._all.length === 0
    onClicked: root.add()

    Components.Text {
      Layout.fillWidth: true
      text: "None set. A click asks for one"
      color: Core.Theme.textMuted
    }
  }
}
