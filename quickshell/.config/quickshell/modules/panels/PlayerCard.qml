import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* PlayerCard - the player on show: its cover, the track, the transport and a seek bar
*
* It takes its colour from the album art: ColorQuantizer boils the cover down to a handful
* of colours, and the most vivid of them tints the card, the seek bar and the play button,
* cross-fading as tracks change. A cover with no usable colour (near-black, greyscale)
* falls back to the theme accent.
*
* `full` adds shuffle and repeat, and a click on the cover then brings the player's window
* forward. Without it a click anywhere is the card's.
*/
Components.Card {
  id: root

  property bool full: false

  readonly property int _coverSize: Core.Style.px(root.full ? 88 : 72)

  visible: Services.Media.hasPlayer
  implicitHeight: column.implicitHeight + Core.Style.spaceM * 2
  radius: Core.Style.radiusL
  interactive: !root.full
  backgroundColor: Core.Theme.alpha(root.tint, 0.16)
  hoverColor: Core.Theme.alpha(root.tint, root.full ? 0.16 : 0.22)
  activeColor: Core.Theme.alpha(root.tint, 0.28)
  borderColor: Core.Theme.alpha(root.tint, 0.3)
  borderWidth: Core.Style.borderThin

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

  ColumnLayout {
    id: column

    anchors {
      left: parent.left
      right: parent.right
      top: parent.top
      margins: Core.Style.spaceM
    }
    spacing: Core.Style.spaceS

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceM

      Components.Card {
        id: cover

        Layout.preferredWidth: root._coverSize
        Layout.preferredHeight: root._coverSize
        radius: Core.Style.radiusM
        backgroundColor: Core.Theme.surface
        hoverColor: Core.Theme.surface
        activeColor: Core.Theme.surface
        interactive: root.full && (Services.Media.active?.canRaise ?? false)
        enabled: root.full
        onClicked: Services.Media.raise()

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
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        Components.Text {
          Layout.fillWidth: true
          text: Services.Media.trackTitle || Services.Media.identity || "Unknown track"
          size: Core.Style.fontL
          weight: Core.Style.weightBold
        }

        Components.Text {
          Layout.fillWidth: true
          visible: text !== ""
          text: {
            const by = [Services.Media.trackArtist, Services.Media.trackAlbum].filter(part => part !== "").join(" · ");
            return by !== "" || Services.Media.trackTitle === "" ? by : Services.Media.identity;
          }
          size: Core.Style.fontS
          color: Core.Theme.textDim
        }

        RowLayout {
          Layout.fillWidth: true
          Layout.leftMargin: root.full ? 0 : -Core.Style.spaceS
          Layout.topMargin: Core.Style.spaceXXS
          spacing: Core.Style.spaceXS

          Components.Button {
            icon: "shuffle"
            iconSize: Core.Style.fontM
            visible: root.full && Services.Media.shuffleSupported
            iconColor: Services.Media.active?.shuffle ? root.artColor : Core.Theme.textDim
            tooltipText: "Shuffle"
            onClicked: Services.Media.toggleShuffle()
          }

          Components.Spacer {
            visible: root.full
          }

          Components.Button {
            icon: "skip-previous"
            iconSize: Core.Style.fontXL
            enabled: Services.Media.canGoPrevious
            tooltipText: "Previous"
            onClicked: Services.Media.previous()
          }

          Components.Button {
            icon: Services.Media.statusIcon
            iconSize: Core.Style.fontXL
            iconColor: root.full ? Core.Theme.bg : Core.Theme.text
            backgroundColor: root.full ? root.artColor : Core.Theme.transparent
            hoverColor: root.full ? Qt.lighter(root.artColor, 1.15) : Core.Theme.surfaceHover
            tooltipText: Services.Media.isPlaying ? "Pause" : "Play"
            enabled: Services.Media.isPlaying ? Services.Media.canPause : Services.Media.canPlay
            onClicked: Services.Media.playPause()
          }

          Components.Button {
            icon: "skip-next"
            iconSize: Core.Style.fontXL
            enabled: Services.Media.canGoNext
            tooltipText: "Next"
            onClicked: Services.Media.next()
          }

          Components.Spacer {}

          Components.Button {
            icon: (Services.Media.active?.loopState ?? MprisLoopState.None) === MprisLoopState.Track ? "repeat-one" : "repeat"
            iconSize: Core.Style.fontM
            visible: root.full && Services.Media.loopSupported
            iconColor: (Services.Media.active?.loopState ?? MprisLoopState.None) !== MprisLoopState.None ? root.artColor : Core.Theme.textDim
            tooltipText: "Repeat"
            onClicked: Services.Media.cycleLoop()
          }
        }
      }
    }

    Components.SeekBar {
      Layout.fillWidth: true
      tint: root.tint
      dragTint: root.artColor
      // On the Sound page the arrows seek from anywhere.
      tabStop: !root.full
    }
  }
}
