pragma Singleton

import QtQuick
import Quickshell

import "../config" as Config

/**
* Time - the clock, and formatting that depends on it
*
* Two SystemClocks, split by how often what they drive actually changes:
*
* - `minuteClock` drives everything shown to the minute: the bar clock by
*   default, the date, and relative notification timestamps. One wakeup a
*   minute.
* - `secondClock` drives `timeLong` alone, and only runs while something is
*   showing seconds: the bar with barClockShowSeconds on.
*
* A single seconds-precision clock used to drive all of it. The bar redrew and
* committed a frame 86,400 times a day to show a minute that changes 1,440
* times, and both date strings were rebuilt every second along with it.
*
* Every widget binds these strings rather than running a timer of its own, so
* there is one wakeup per precision no matter how many clocks are on screen.
*
* Usage:
*   Services.Time.timeShort  // "6:05 PM"
*   Services.Time.age(ms)    // "2 m"
*/
Singleton {
  id: root

  // === Formatted Strings (reactive) ===
  readonly property string timeShort: root.clock(minuteClock.date)
  readonly property string dateLong: Qt.formatDate(minuteClock.date, "dddd, MMMM d, yyyy")
  readonly property string dateShort: Qt.formatDate(minuteClock.date, "ddd, MMMM d")
  readonly property string dateBrief: Qt.formatDate(minuteClock.date, "ddd d MMM")

  // Current only while secondsWanted. Read it only from something that is
  // itself counted in secondsWanted, or it shows a frozen time.
  readonly property string timeLong: Qt.formatTime(secondClock.date, Config.Config.clock24 ? "HH:mm:ss" : "h:mm:ss AP")

  // Minutes since midnight, for anything that acts at a time of day rather
  // than displaying one.
  readonly property int minuteOfDay: minuteClock.date.getHours() * 60 + minuteClock.date.getMinutes()
  // The time as of the last minute, in ms since the epoch: read it to be re-run each minute.
  readonly property real now: minuteClock.date.getTime()

  // Whether anything on screen shows seconds right now.
  readonly property bool secondsWanted: Config.Config.barClockShowSeconds

  SystemClock {
    id: minuteClock

    precision: SystemClock.Minutes
  }

  SystemClock {
    id: secondClock

    precision: SystemClock.Seconds
    enabled: root.secondsWanted
  }

  // A time of day as the owner reads it, from a Date, from ms since the epoch or from "17:01".
  // `hour` leaves the minutes out of a 12-hour one: "5 PM".
  function clock(time, hour) {
    const parts = typeof time === "string" ? time.split(":") : null;
    const date = parts ? new Date(2000, 0, 1, parts[0], parts[1]) : new Date(time);
    return Qt.formatTime(date, Config.Config.clock24 ? "HH:mm" : hour ? "h AP" : "h:mm AP");
  }

  // How long ago, short enough to stand under an icon. In ms since the epoch.
  function age(time) {
    const minutes = Math.floor((root.now - time) / 60000);
    if (minutes < 1)
      return "now";
    if (minutes < 60)
      return `${minutes} m`;
    if (minutes < 1440)
      return `${Math.floor(minutes / 60)} h`;
    return minutes < 10080 ? `${Math.floor(minutes / 1440)} d` : Qt.formatDate(new Date(time), "MMM d");
  }
}
