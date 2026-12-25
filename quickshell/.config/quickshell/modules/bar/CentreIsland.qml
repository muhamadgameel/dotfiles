pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services
import "widgets" as Widgets

/**
* CentreIsland - the clock, and what takes its place while it matters
*
* A level that just changed has the island for a moment. A reminder that went off has it
* until you are done with it; a recording, or else the music that plays, for as long as it
* lasts. All three keep the time at their end. Beside it wait, as dots, the next reminder
* with the time left, and the player while something else has the island or it is paused.
*
* Nothing in it moves by itself: an animation that runs as long as the music redraws the
* bar at the screen's full rate.
*/
Item {
  id: root

  signal panelRequested(string panelId)
  signal reminderRequested

  readonly property string lasting: Services.Reminders.due.length > 0 ? "reminder" : Services.Recorder.recording ? "recording" : root._music ? "music" : "clock"
  readonly property string showing: Services.OSD.showing ? "level" : root.lasting

  // The island without its dots: this is what stands in the middle of the screen.
  readonly property real mainWidth: main.width

  // What a panel grows out of.
  function origin(id) {
    return id === "media" && player.visible ? player : main;
  }

  function changeVolume(steps) {
    Services.Media.setVolume(Services.Media.volume + steps * 0.05);
  }

  // A moment late both ways: a player stops between two tracks, and a page can chirp.
  readonly property bool _playing: Config.Config.barShowMedia && Services.Media.isPlaying
  property bool _music: root._playing

  on_PlayingChanged: settle.restart()

  Timer {
    id: settle
    interval: 800
    onTriggered: root._music = root._playing
  }

  // From one dot to the next.
  readonly property int _step: Core.Style.islandHeight + Core.Style.spaceS

  width: main.width + root._step * (countdown.out + player.out)
  height: Core.Style.islandHeight

  // === What waits: each from behind the island ===
  Island {
    id: countdown

    property real out: Services.Reminders.pending.length > 0 ? 1 : 0

    Behavior on out {
      Components.AnimNormal {}
    }

    x: main.width - width + root._step * countdown.out
    width: height
    padding: 0
    visible: countdown.out > 0
    opacity: countdown.out

    Widgets.Countdown {
      onClicked: root.reminderRequested()
    }
  }

  Island {
    id: player

    property real out: Config.Config.barShowMedia && Services.Media.hasPlayer && root.lasting !== "music" ? 1 : 0

    Behavior on out {
      Components.AnimNormal {}
    }

    x: main.width - width + root._step * (countdown.out + player.out)
    width: height
    padding: 0
    visible: player.out > 0
    opacity: player.out

    Components.WheelSteps {
      enabled: Services.Media.volumeSupported
      onScrolled: steps => root.changeVolume(steps)
    }

    Widgets.Media {
      compact: true
      onPanelRequested: root.panelRequested("media")
    }
  }

  Island {
    id: main

    // The width of what it shows, which that says itself.
    property real wanted: 0

    width: main.visible ? main.wanted : 0
    padding: 0
    visible: root.showing !== "clock" || Config.Config.barShowClock

    // Here and not on the track: the level that a first step shows takes the track's
    // place, and the next step would find nothing there.
    Components.WheelSteps {
      enabled: root.lasting === "music" && Services.Media.volumeSupported
      onScrolled: steps => root.changeVolume(steps)
    }

    // Not for a few pixels, as a figure that counts makes.
    Behavior on width {
      id: morph

      enabled: Math.abs(morph.targetValue - main.width) > Core.Style.spaceM

      Components.AnimNormal {}
    }

    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: main.width !== main.wanted

      Components.WarningOverlay {
        radius: main.radius
        active: root.lasting === "reminder"
      }

      Repeater {
        model: ["clock", "level", "reminder", "recording", "music"]

        delegate: Loader {
          id: face

          required property string modelData
          readonly property bool shown: root.showing === face.modelData

          anchors.horizontalCenter: parent.horizontalCenter
          height: parent.height
          active: face.shown || face.opacity > 0
          visible: face.opacity > 0
          enabled: face.shown
          opacity: face.shown ? 1 : 0
          sourceComponent: ({
              clock: clockFace,
              level: levelFace,
              reminder: reminderFace,
              recording: recordingFace,
              music: musicFace
            })[face.modelData]

          Behavior on opacity {
            Components.AnimFast {}
          }

          Binding {
            target: main
            property: "wanted"
            value: face.item?.implicitWidth ?? 0 // qmllint disable missing-property
            when: face.shown && face.item !== null
            restoreMode: Binding.RestoreNone
          }
        }
      }
    }
  }

  Component {
    id: clockFace

    Widgets.Clock {
      onCalendarRequested: root.panelRequested("calendar")
    }
  }

  Component {
    id: levelFace

    Item {
      implicitWidth: row.width + Core.Style.spaceL * 2

      Components.ProgressRow {
        id: row

        // One width for every level, so the island does not breathe as the figure grows.
        width: row.maxValue > 0 ? Core.Style.px(268) : implicitWidth
        anchors.centerIn: parent
        icon: Services.OSD.payload.icon ?? ""
        iconColor: Services.OSD.payload.iconColor ?? Core.Theme.text
        value: Services.OSD.payload.value ?? 0
        maxValue: Services.OSD.payload.maxValue ?? 1
        progressColor: Services.OSD.payload.progressColor ?? Core.Theme.accent
        valueText: Services.OSD.payload.valueText ?? ""
      }
    }
  }

  Component {
    id: reminderFace

    RowLayout {
      id: reminder

      // What it last showed, while it goes.
      property var row: null
      readonly property int more: Services.Reminders.due.length - 1
      readonly property string text: reminder.row?.summary ?? ""

      spacing: 0

      Binding {
        target: reminder
        property: "row"
        value: Services.Reminders.due[0]
        when: Services.Reminders.due.length > 0
        restoreMode: Binding.RestoreNone
      }

      Widgets.BarButton {
        Layout.leftMargin: Core.Style.spaceXS
        icon: "bell"
        iconColor: Core.Theme.warning
        text: (reminder.text.length > 42 ? `${reminder.text.slice(0, 40).trim()}…` : reminder.text) + (reminder.more > 0 ? `  +${reminder.more}` : "")
        tooltipText: `${Services.Reminders.due.map(row => `${Qt.formatTime(new Date(row.time), "h:mm AP")}  ${row.summary}`).join("\n")}\n\nClick: open the notifications`
        onClicked: root.panelRequested("notifications")
      }

      Components.Button {
        implicitHeight: Core.Style.px(24)
        radius: height / 2
        icon: "check"
        iconColor: Core.Theme.success
        backgroundColor: Core.Theme.alpha(Core.Theme.success, Core.Style.opacityTintStrong)
        hoverColor: Core.Theme.alpha(Core.Theme.success, 0.35)
        tooltipText: "Done"
        onClicked: Services.Reminders.done(reminder.row.id)
      }

      Widgets.Clock {
        Layout.fillHeight: true
        visible: Config.Config.barShowClock
        brief: true
        onCalendarRequested: root.panelRequested("calendar")
      }
    }
  }

  Component {
    id: recordingFace

    RowLayout {
      id: recording

      property int seconds: 0

      function count() {
        recording.seconds = Services.Recorder.startedAt > 0 ? Math.max(0, Math.floor((Date.now() - Services.Recorder.startedAt) / 1000)) : 0;
      }

      spacing: Core.Style.spaceS

      Timer {
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: recording.count()
      }

      Components.StatusDot {
        Layout.leftMargin: Core.Style.spaceL
        size: Core.Style.px(10)
        color: Core.Theme.error
      }

      Components.Text {
        text: "Recording"
      }

      Components.Text {
        text: Core.Utils.formatClock(recording.seconds)
        weight: Core.Style.weightBold
        color: Core.Theme.error
      }

      Components.Button {
        implicitHeight: Core.Style.px(24)
        radius: height / 2
        icon: "stop"
        iconColor: Core.Theme.error
        backgroundColor: Core.Theme.alpha(Core.Theme.error, Core.Style.opacityTintStrong)
        hoverColor: Core.Theme.alpha(Core.Theme.error, 0.35)
        tooltipText: "Stop and save"
        onClicked: Services.Recorder.stop()
      }

      Widgets.Clock {
        Layout.fillHeight: true
        Layout.leftMargin: -Core.Style.spaceS
        visible: Config.Config.barShowClock
        brief: true
        onCalendarRequested: root.panelRequested("calendar")
      }
    }
  }

  Component {
    id: musicFace

    RowLayout {
      spacing: 0

      Widgets.Media {
        onPanelRequested: root.panelRequested("media")
      }

      Widgets.BarButton {
        icon: Services.Media.statusIcon
        tooltipText: Services.Media.isPlaying ? "Pause" : "Play"
        onClicked: Services.Media.playPause()
      }

      Widgets.Clock {
        Layout.fillHeight: true
        visible: Config.Config.barShowClock
        brief: true
        onCalendarRequested: root.panelRequested("calendar")
      }
    }
  }
}
