pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import "../core" as Core
import "../services" as Services

/**
* Reminders - what you asked the launcher to remind you of
*
* Each is a timer of the user's systemd, so it outlives the shell but not the session. It
* sends a critical notification when its time comes, and the island in the middle of the
* bar shows that until you are done with it.
*/
Singleton {
  id: root

  // Still to come, soonest first: { id, text, at, set }, the times in ms since the epoch.
  property var pending: []
  // When that was read. What counts down goes by this, once a minute.
  property real now: 0

  // Gone off and not done with, newest first: rows of the notification history, which a
  // reload keeps.
  readonly property var due: Services.Notification.history.filter(row => root.isReminder(row))

  function isReminder(row) {
    return row.appName === "Reminder" && row.urgent;
  }

  // `when` is a time as systemd writes it, such as "10min" or "1h30m". Left to itself
  // systemd fires up to a minute late, and takes a text that starts with $ for a variable
  // and drops it.
  function set(when, text) {
    _set.command = ["systemd-run", "--user", "--quiet", `--unit=reminder-${Date.now()}`, `--description=${text}`, `--on-active=${when}`, "--timer-property=AccuracySec=1s", "--expand-environment=no", "notify-send", "-u", "critical", "-t", "0", "-a", "Reminder", "--", text];
    _set.running = true;
  }

  // One that is still to come.
  function cancel(id) {
    _set.command = ["systemctl", "--user", "stop", id];
    _set.running = true;
  }

  // Until it ends, or nothing is due any more.
  function ring() {
    _alarm.running = true;
  }

  onDueChanged: {
    if (root.due.length === 0)
      _alarm.running = false;
  }

  function done(id) {
    Services.Notification.hidePopup(id);
    Services.Notification.remove([id]);
  }

  // The minutes left, rounded up, or whole hours or days: "18", "2h", "3d".
  function timeLeft(reminder) {
    const minutes = Math.max(1, Math.ceil((reminder.at - root.now) / 60000));
    if (minutes < 60)
      return String(minutes);
    return minutes < 1440 ? `${Math.round(minutes / 60)}h` : `${Math.round(minutes / 1440)}d`;
  }

  Component.onCompleted: _list.running = true

  // With this role its volume is remembered apart from the music's.
  Process {
    id: _alarm
    command: ["pw-play", "--media-role", "Notification", "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"]
  }

  Core.Command {
    id: _set
    tag: "Reminders"
    onDone: _list.running = true
  }

  Core.Command {
    id: _list

    tag: "Reminders"
    command: ["sh", "-c", "systemctl --user list-timers 'reminder-*' -o json; systemctl --user show 'reminder-*.timer' --timestamp=unix -p Id -p Description -p ActiveEnterTimestamp"]
    onDone: (code, out) => {
      const [timers, ...rest] = out.split("\n");
      const units = rest.join("\n").split("\n\n").map(block => {
        const field = name => new RegExp(`^${name}=(.*)$`, "m").exec(block)?.[1] ?? "";
        return {
          id: field("Id"),
          text: field("Description"),
          set: Number(field("ActiveEnterTimestamp").slice(1)) * 1000
        };
      });
      root.now = Date.now();
      // One that goes off between the two answers is only in the first.
      root.pending = (timers ? JSON.parse(timers) : []).map(timer => Object.assign({
          id: timer.unit,
          text: "",
          at: timer.next / 1000,
          set: root.now
        }, units.find(unit => unit.id === timer.unit))).sort((a, b) => a.at - b.at);

      // On the first one's next whole minute, or in a second if it is just going off.
      if (root.pending.length > 0) {
        tick.interval = Math.max(1000, (root.pending[0].at - root.now - 1) % 60000 + 1);
        tick.restart();
      }
    }
  }

  // Asking again shows one that was stopped by hand, too.
  Timer {
    id: tick
    onTriggered: _list.running = true
  }
}
