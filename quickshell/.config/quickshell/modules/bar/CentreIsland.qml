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
* A level that just changed has the island for a moment, and so has a picture just taken,
* with what to do with it. A reminder that went off has it
* until you are done with it, and a recording for as long as it lasts; both keep the time
* at their end. Beside it wait, as dots, the next reminder with the time left, and the
* player. With the pointer on the player, and for a moment when the song changes, the
* island opens up around it to show the track.
*
* Nothing in it moves by itself: an animation that runs as long as the music redraws the
* bar at the screen's full rate.
*/
Item {
  id: root

  signal panelRequested(string panelId)

  readonly property string lasting: Services.Reminders.due.length > 0 ? "reminder" : Services.Recorder.recording ? "recording" : "clock"
  readonly property string showing: Services.OSD.showing ? "level" : Services.Screenshot.news !== "" ? "shot" : (root.peeking || root._songIsNews) && Services.Media.hasPlayer ? "music" : root.lasting

  // The island without its dots: this is what stands in the middle of the screen. What it
  // is wider than `rest` goes to both sides, so that the dots stay where they are.
  property real screenWidth: 0
  x: Math.round((root.screenWidth - root.rest) / 2) + (root.rest - main.width) / 2

  // What the calendar grows out of.
  readonly property alias clock: main

  // From one dot to the next.
  readonly property int _step: Core.Style.islandHeight + Core.Style.spaceS

  // The width of what lasts, also while something else has the island. The dots go by it, so
  // that the island opens up around them.
  property real rest: 0

  Behavior on rest {
    id: settle

    enabled: root.isStep(settle.targetValue, root.rest)

    Components.AnimNormal {}
  }

  // Not for a few pixels, as a figure that counts makes.
  function isStep(to, from) {
    return Math.abs(to - from) > Core.Style.spaceM;
  }

  // Where the dots end, from the island's left end.
  readonly property real _dotsEnd: (main.width + root.rest) / 2 + root._step * (countdown.out + player.out)

  // === The player, under the pointer ===
  // Its button stays where it is, and the island grows both ways until it ends around it.
  property bool peeking: false
  readonly property real _peekWidth: root.rest + (root._step * (countdown.out + player.out) + (Services.Media.canGoNext ? Core.Style.islandHeight : 0)) * 2

  HoverHandler {
    id: over

    // On its way to a song that is news: that stays then.
    onHoveredChanged: root.peeking = over.hovered && root._songIsNews
  }

  // Not for a pointer on its way past.
  Timer {
    interval: 100
    running: media.containsMouse
    onTriggered: root.peeking = true
  }

  // === The next song, for a moment ===
  readonly property bool _songIsNews: news.running && root.lasting === "clock" && Config.Config.barShowMedia

  Timer {
    id: news

    interval: 4000
  }

  Connections {
    target: Services.Media

    function onSongStarted() {
      news.restart();
    }
  }

  width: Math.max(main.width, root._dotsEnd)
  height: Core.Style.islandHeight

  // === What waits: each from behind the island ===
  Island {
    id: countdown

    property real out: Services.Reminders.pending.length > 0 ? 1 : 0

    Behavior on out {
      Components.AnimNormal {}
    }

    x: root._dotsEnd - width - root._step * player.out
    width: height
    padding: 0
    visible: countdown.opacity > 0
    opacity: root.showing === root.lasting ? countdown.out : 0

    Behavior on opacity {
      Components.AnimFast {}
    }

    Widgets.Countdown {}
  }

  Island {
    id: player

    property real out: Config.Config.barShowMedia && Services.Media.hasPlayer ? 1 : 0

    Behavior on out {
      Components.AnimNormal {}
    }

    x: root._dotsEnd - width
    // From behind the island as it comes, and on it while that is around it.
    z: player.out < 1 ? 0 : 1
    padding: 0
    visible: player.opacity > 0
    opacity: ["level", "shot"].includes(root.showing) ? 0 : player.out

    Behavior on opacity {
      Components.AnimFast {}
    }

    Widgets.Media {
      id: media

      open: root.peeking
    }
  }

  Island {
    id: main

    // The width of what it shows, which that says itself.
    property real wanted: 0

    width: main.visible ? main.wanted : 0
    padding: 0
    visible: root.showing !== "clock" || Config.Config.barShowClock

    Behavior on width {
      id: morph

      enabled: root.isStep(morph.targetValue, main.width)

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
        model: ["clock", "level", "shot", "reminder", "recording", "music"]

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
              shot: shotFace,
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
            // Even, so that both ends and the dots stay on whole pixels.
            value: Math.ceil((face.item?.implicitWidth ?? 0) / 2) * 2 // qmllint disable missing-property
            when: face.shown && face.item !== null
            restoreMode: Binding.RestoreNone
          }

          Binding {
            target: root
            property: "rest"
            value: face.modelData === "clock" && !Config.Config.barShowClock ? 0 : main.wanted
            when: root.lasting === face.modelData && face.shown && face.item !== null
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
    id: shotFace

    RowLayout {
      id: shot

      // What it last showed, while it goes.
      property string news: ""
      property string url: ""

      spacing: 0

      Binding {
        target: shot
        property: "news"
        value: Services.Screenshot.news
        when: Services.Screenshot.news !== ""
        restoreMode: Binding.RestoreNone
      }

      Binding {
        target: shot
        property: "url"
        // A space or a # in the folder's name makes a bare "file://" + path load nothing.
        value: Services.Screenshot.newsFile ? `file://${Services.Screenshot.lastPath.split("/").map(encodeURIComponent).join("/")}` : ""
        when: Services.Screenshot.news !== ""
        restoreMode: Binding.RestoreNone
      }

      HoverHandler {
        id: overShot
      }

      Binding {
        target: Services.Screenshot
        property: "held"
        value: true
        // Not grip.drag.active: the release goes to the window it is dropped on, so that stays true.
        when: overShot.hovered || picture.Drag.active
      }

      Components.RoundedImage {
        id: picture

        Layout.preferredWidth: Core.Style.px(50)
        Layout.preferredHeight: Core.Style.px(28)
        Layout.leftMargin: Core.Style.spaceXS
        visible: shot.url !== ""
        source: shot.url
        sourceSize: Qt.size(Core.Style.px(100), Core.Style.px(56))
        radius: Core.Style.radiusS

        Drag.active: grip.drag.active
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.mimeData: ({
            "text/uri-list": `${shot.url}\r\n`
          })

        MouseArea {
          id: grip

          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          drag.target: Item {}
          onClicked: Services.Screenshot.openLast()
          onPressed: picture.grabToImage(result => picture.Drag.imageSource = result.url)
          onEntered: Services.Tooltip.show(picture, "Click: open it\nDrag it into another window", "auto")
          onExited: Services.Tooltip.hide(picture)
        }

        Component.onDestruction: Services.Tooltip.forget(picture)
      }

      Components.Icon {
        Layout.leftMargin: Core.Style.spaceL
        visible: shot.url === ""
        icon: shot.news === "Deleted" ? "trash" : "copy"
        size: Core.Style.iconSize
        color: Core.Theme.accent
      }

      Components.Text {
        Layout.leftMargin: Core.Style.spaceS
        Layout.rightMargin: shot.url === "" ? Core.Style.spaceL : Core.Style.spaceS
        text: shot.news
      }

      Repeater {
        model: shot.url === "" ? [] : [["copy", "Copy it", "copyLast"], ["pencil", "Draw on it", "editLast"], ["folder", "Open its folder", "showLast"], ["trash", "Move it to the trash", "trashLast"]]

        delegate: Widgets.BarButton {
          required property var modelData

          Layout.rightMargin: modelData[0] === "trash" ? Core.Style.spaceS : 0
          icon: modelData[0]
          tooltipText: modelData[1]
          onClicked: Services.Screenshot[modelData[2]]()
        }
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
        tooltipText: `${Services.Reminders.due.map(row => `${Services.Time.clock(row.time)}  ${row.summary}`).join("\n")}\n\nClick: open the notifications`
        onClicked: root.panelRequested("notifications")
      }

      Components.Button {
        implicitHeight: Core.Style.px(24)
        radius: Core.Style.pill(height)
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
        radius: Core.Style.pill(height)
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

    MouseArea {
      implicitWidth: root._peekWidth
      cursorShape: Qt.PointingHandCursor
      onClicked: Services.Media.playPause()

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Core.Style.spaceL
        // The player's own button.
        anchors.rightMargin: Core.Style.islandHeight * (Services.Media.canGoNext ? 2 : 1) + Core.Style.spaceXS
        spacing: Core.Style.spaceXS

        ColumnLayout {
          Layout.fillWidth: true
          spacing: 0

          Components.Text {
            Layout.fillWidth: true
            text: Services.Media.trackTitle || Services.Media.identity
            size: Core.Style.fontS
            weight: Core.Style.weightBold
          }

          Components.Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: Services.Media.trackArtist
            size: Core.Style.fontXS
            color: Core.Theme.textDim
          }
        }

        Widgets.BarButton {
          visible: Services.Media.canGoPrevious
          icon: "skip-previous"
          tooltipText: "Previous"
          onClicked: Services.Media.previous()
        }
      }

      Widgets.BarButton {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.rightMargin: (Core.Style.islandHeight - width) / 2
        visible: Services.Media.canGoNext
        icon: "skip-next"
        tooltipText: "Next"
        onClicked: Services.Media.next()
      }
    }
  }
}
