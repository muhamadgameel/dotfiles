pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* MediaPanel - what is playing, and its controls
*
* The header names the track. The card takes its colour from the album art:
* ColorQuantizer boils the cover down to a handful of colours, and the most
* vivid of them tints the card, the seek bar and the play button, cross-fading
* as tracks change. A cover with no usable colour (near-black, greyscale) falls
* back to the theme accent. Other players are listed under the card.
*/
Components.SlidingPanel {
  id: root

  panelId: "media"
  contentSpacing: Core.Style.spaceM

  readonly property int _coverSize: Core.Style.px(88)

  headerIcon: !Services.Media.hasPlayer ? "music" : Services.Media.isPlaying ? "play" : "pause"
  headerIconColor: Services.Media.isPlaying ? root.artColor : Core.Theme.textDim
  headerTitle: !Services.Media.hasPlayer ? "Nothing playing" : Services.Media.trackTitle || Services.Media.identity || "Unknown track"
  headerSubtitle: {
    if (!Services.Media.hasPlayer)
      return "";
    const by = [Services.Media.trackArtist, Services.Media.trackAlbum].filter(part => part !== "").join(" · ");
    return by !== "" || Services.Media.trackTitle === "" ? by : Services.Media.identity;
  }

  onKeyPressed: event => {
    if (!Services.Media.hasPlayer)
      return;
    switch (event.key) {
    case Qt.Key_Space:
      Services.Media.playPause();
      break;
    case Qt.Key_Left:
      Services.Media.seekBy(-5);
      break;
    case Qt.Key_Right:
      Services.Media.seekBy(5);
      break;
    case Qt.Key_Up:
      Services.Media.setVolume(Services.Media.volume + 0.05);
      break;
    case Qt.Key_Down:
      Services.Media.setVolume(Services.Media.volume - 0.05);
      break;
    default:
      return;
    }
    event.accepted = true;
  }

  // === Album-art colour ===
  ColorQuantizer {
    id: artColors

    source: Services.Media.trackArtUrl
    depth: 3
    rescaleSize: 64
  }

  // The most vivid quantized colour, not the most common: that is often the
  // cover's near-black background, which would tint nothing.
  readonly property color artColor: {
    let best = Core.Theme.accent;
    let bestScore = 0;
    for (const c of artColors.colors) {
      const score = c.hsvSaturation * c.hsvValue;
      if (score > bestScore) {
        best = c;
        bestScore = score;
      }
    }
    return bestScore > 0.15 ? best : Core.Theme.accent;
  }

  property color tint: root.artColor

  Behavior on tint {
    ColorAnimation {
      duration: Core.Style.duration(Core.Style.animSlow)
      easing.type: Core.Style.easeStandard
    }
  }

  Components.EmptyState {
    Layout.fillWidth: true
    visible: !Services.Media.hasPlayer
    icon: "music"
    message: "Start a player and it shows here"
  }

  // === Now playing ===
  Rectangle {
    Layout.fillWidth: true
    visible: Services.Media.hasPlayer
    implicitHeight: hero.implicitHeight + Core.Style.spaceM * 2

    radius: Core.Style.radiusL
    border.width: Core.Style.borderThin
    border.color: Core.Theme.alpha(root.tint, 0.3)

    gradient: Gradient {
      GradientStop {
        position: 0.0
        color: Core.Theme.alpha(root.tint, 0.3)
      }

      GradientStop {
        position: 1.0
        color: Core.Theme.alpha(root.tint, 0.05)
      }
    }

    RowLayout {
      id: hero

      anchors {
        left: parent.left
        right: parent.right
        verticalCenter: parent.verticalCenter
        margins: Core.Style.spaceM
      }
      spacing: Core.Style.spaceM

      // --- Album art: a click brings the player's window forward ---
      Item {
        Layout.preferredWidth: root._coverSize
        Layout.preferredHeight: root._coverSize

        Rectangle {
          anchors.fill: parent
          radius: Core.Style.radiusM
          color: Core.Theme.surface
        }

        // Placeholder while there is no art (or it failed to load)
        Components.Icon {
          anchors.centerIn: parent
          opacity: art.opacity > 0 ? 0 : 1
          icon: "music"
          size: Core.Style.fontXXXL
          color: Core.Theme.overlay

          Behavior on opacity {
            Components.AnimNormal {}
          }
        }

        Components.RoundedImage {
          id: art

          anchors.fill: parent
          radius: Core.Style.radiusM
          source: Services.Media.trackArtUrl
          // Album covers can be much larger than the tile; bound decoded size.
          sourceSize: Qt.size(root._coverSize * 2, root._coverSize * 2)

          // A new track's art fades in over the old frame instead of flashing
          // the placeholder between the two.
          opacity: status === Image.Ready ? 1 : 0

          Behavior on opacity {
            Components.AnimNormal {}
          }
        }

        MouseArea {
          anchors.fill: parent
          enabled: Services.Media.active?.canRaise ?? false
          cursorShape: Qt.PointingHandCursor
          onClicked: Services.Media.raise()
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: Core.Style.spaceXS

        // --- Seek bar ---
        // Seeks once, on release. Seeking on every step of a drag sent a
        // SetPosition per pixel, and the position poll dragged the handle back
        // under the pointer between them.
        Components.Slider {
          id: seekBar

          Layout.fillWidth: true
          visible: Services.Media.lengthSupported
          enabled: Services.Media.canSeek
          value: Services.Media.progress
          liveUpdate: false
          animateValue: false
          progressColor: root.tint
          handleDragColor: root.artColor
          trackHeight: Core.Style.px(6)
          handleSize: Core.Style.px(12)
          onValueUpdated: v => Services.Media.seekFraction(v)
        }

        RowLayout {
          Layout.fillWidth: true
          visible: Services.Media.lengthSupported

          // Follows the handle while dragging, so the time you will land on
          // shows before you let go.
          Components.Text {
            text: Core.Utils.formatClock(seekBar.displayValue * Services.Media.length)
            size: Core.Style.fontXS
            color: seekBar.dragging ? root.artColor : Core.Theme.textMuted
          }

          Components.Spacer {}

          Components.Text {
            text: Core.Utils.formatClock(Services.Media.length)
            size: Core.Style.fontXS
            color: Core.Theme.textMuted
          }
        }

        // --- Transport ---
        RowLayout {
          Layout.fillWidth: true
          spacing: Core.Style.spaceXS

          Components.Button {
            icon: "shuffle"
            iconSize: Core.Style.fontM
            visible: Services.Media.shuffleSupported
            iconColor: Services.Media.active?.shuffle ? root.artColor : Core.Theme.textDim
            tooltipText: "Shuffle"
            onClicked: Services.Media.toggleShuffle()
          }

          Components.Spacer {}

          Components.Button {
            icon: "skip-previous"
            iconSize: Core.Style.fontL
            enabled: Services.Media.canGoPrevious
            tooltipText: "Previous"
            onClicked: Services.Media.previous()
          }

          Components.Button {
            variant: "primary"
            icon: Services.Media.statusIcon
            iconSize: Core.Style.fontL
            backgroundColor: root.artColor
            hoverColor: Qt.lighter(root.artColor, 1.15)
            tooltipText: Services.Media.isPlaying ? "Pause" : "Play"
            enabled: Services.Media.isPlaying ? Services.Media.canPause : Services.Media.canPlay
            onClicked: Services.Media.playPause()
          }

          Components.Button {
            icon: "skip-next"
            iconSize: Core.Style.fontL
            enabled: Services.Media.canGoNext
            tooltipText: "Next"
            onClicked: Services.Media.next()
          }

          Components.Spacer {}

          Components.Button {
            icon: (Services.Media.active?.loopState ?? MprisLoopState.None) === MprisLoopState.Track ? "repeat-one" : "repeat"
            iconSize: Core.Style.fontM
            visible: Services.Media.loopSupported
            iconColor: (Services.Media.active?.loopState ?? MprisLoopState.None) !== MprisLoopState.None ? root.artColor : Core.Theme.textDim
            tooltipText: "Repeat"
            onClicked: Services.Media.cycleLoop()
          }
        }
      }
    }
  }

  // === The player's own volume ===
  // The player's PipeWire stream, so it is the one volume control that works
  // for a player that ignores MPRIS Volume (see the note in services/Media.qml).
  Components.Slider {
    id: volumeBar

    Layout.fillWidth: true
    visible: Services.Media.hasPlayer && Services.Media.volumeSupported
    value: Services.Media.volume
    maxValue: 1.0
    trackHeight: Core.Style.px(34)
    handleSize: 0
    trackRadius: Core.Style.radiusM
    trackColor: Core.Theme.cardBg
    progressColor: Core.Theme.alpha(Services.Media.volumeMuted ? Core.Theme.error : root.tint, 0.3)
    onValueUpdated: newValue => Services.Media.setVolume(newValue)

    Components.Button {
      id: muteButton

      anchors.left: parent.left
      anchors.leftMargin: Core.Style.px(2)
      anchors.verticalCenter: parent.verticalCenter
      icon: Services.Media.volumeMuted ? "volume-mute" : "volume-high"
      iconColor: Services.Media.volumeMuted ? Core.Theme.error : Core.Theme.text
      tooltipText: Services.Media.volumeMuted ? "Unmute this player" : "Mute this player"
      enabled: Services.Media.stream !== null
      // Keep the icon at full strength when it is not a button here.
      opacity: 1
      onClicked: Services.Media.toggleVolumeMute()
    }

    Components.Text {
      anchors.left: muteButton.right
      anchors.right: volumeText.left
      anchors.rightMargin: Core.Style.spaceS
      anchors.verticalCenter: parent.verticalCenter
      text: Services.Media.identity
    }

    Components.Text {
      id: volumeText

      anchors.right: parent.right
      anchors.rightMargin: Core.Style.spaceM
      anchors.verticalCenter: parent.verticalCenter
      text: Services.Media.volumeMuted ? "Muted" : `${Math.round(Services.Media.volume * 100)}%`
      size: Core.Style.fontS
      color: Core.Theme.textDim
    }
  }

  // === The other players ===
  ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Media.others.length > 0
    spacing: Core.Style.spaceXXS

    Components.Text {
      Layout.leftMargin: Core.Style.spaceXS
      Layout.bottomMargin: Core.Style.spaceXXS
      text: "Also open"
      size: Core.Style.fontS
      color: Core.Theme.textMuted
    }

    Repeater {
      model: ScriptModel {
        values: Services.Media.others
      }

      delegate: Rectangle {
        id: other

        required property var modelData

        Layout.fillWidth: true
        implicitHeight: otherCells.implicitHeight + Core.Style.spaceXS * 2
        radius: Core.Style.radiusS
        color: otherHover.hovered ? Core.Theme.surface : Core.Theme.transparent

        // A click moves this player into the card.
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: Services.Media.selectPlayer(other.modelData.dbusName)
        }

        RowLayout {
          id: otherCells

          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          anchors.leftMargin: Core.Style.spaceXS
          anchors.rightMargin: Core.Style.spaceS
          spacing: Core.Style.spaceS

          Components.Button {
            variant: "secondary"
            icon: other.modelData.isPlaying ? "pause" : "play"
            iconSize: Core.Style.fontM
            padding: Core.Style.spaceXS
            tooltipText: other.modelData.isPlaying ? "Pause" : "Play"
            onClicked: other.modelData.togglePlaying()
          }

          Components.Text {
            Layout.fillWidth: true
            text: other.modelData.trackTitle || other.modelData.identity
            weight: Core.Style.weightBold
          }

          Components.Text {
            visible: other.modelData.trackTitle !== ""
            text: other.modelData.identity
            size: Core.Style.fontS
            color: Core.Theme.textMuted
          }
        }

        HoverHandler {
          id: otherHover
        }
      }
    }
  }
}
