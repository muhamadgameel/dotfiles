pragma ComponentBehavior: Bound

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
* It lies on its own cover, out of focus. ColorQuantizer boils the cover down to a handful
* of colours, and the most vivid of them tints the seek bar and the play button,
* cross-fading as tracks change. A cover with no usable colour (near-black, greyscale)
* falls back to the theme accent.
*
* What the player cannot do is not shown: a video page has no next or previous.
*
* `full` has the transport on a row of its own, with shuffle and repeat, and a click on the
* cover then brings the player's window forward. Without it a click anywhere is the card's.
*/
Components.Card {
  id: root

  property bool full: false

  readonly property int _coverSize: Core.Style.px(root.full ? 84 : 72)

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
    // A dark one is lifted, for the icon on it.
    return bestScore > 0.15 ? Qt.hsva(best.hsvHue, best.hsvSaturation, Math.max(best.hsvValue, 0.7), 1) : Core.Theme.accent;
  }

  property color tint: root.artColor

  Behavior on tint {
    ColorAnimation {
      duration: Core.Style.duration(Core.Style.animSlow)
      easing.type: Core.Style.easeStandard
    }
  }

  // A few pixels of the cover, drawn large: a blur that costs nothing.
  Components.RoundedImage {
    anchors.fill: parent
    anchors.margins: Core.Style.borderThin
    source: Services.Media.trackArtUrl
    sourceSize: Qt.size(12, 12)
    radius: root.radius
    opacity: root.hovered && root.interactive ? 0.4 : 0.3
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

        // As wide as its picture: a video's still is not a square.
        Layout.preferredWidth: Math.round(root._coverSize * (art.status === Image.Ready ? Core.Utils.clamp(art.aspect, 1, 16 / 9) : 1))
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
          Layout.bottomMargin: root.full ? Core.Style.spaceXXS : 0
          visible: root.full && Services.Media.trackTitle !== ""
          text: Services.Media.identity
          size: Core.Style.fontXS
          color: Core.Theme.textDim
        }

        Components.Text {
          Layout.fillWidth: true
          text: Services.Media.trackTitle || Services.Media.identity || "Unknown track"
          size: Core.Style.fontL
          weight: Core.Style.weightBold
          wrapMode: root.full ? Text.Wrap : Text.NoWrap
          maximumLineCount: root.full ? 2 : 1
        }

        Components.Text {
          Layout.fillWidth: true
          visible: text !== ""
          text: {
            const by = [Services.Media.trackArtist, Services.Media.trackAlbum].filter(part => part !== "").join(" · ");
            return by !== "" || root.full || Services.Media.trackTitle === "" ? by : Services.Media.identity;
          }
          size: Core.Style.fontS
          color: Core.Theme.textDim
        }

        Transport {
          Layout.leftMargin: -Core.Style.spaceS
          Layout.topMargin: Core.Style.spaceXXS
          visible: !root.full
        }
      }
    }

    Components.SeekBar {
      id: seek

      Layout.fillWidth: true
      tint: root.tint
      dragTint: root.artColor
      // In the media panel the arrows seek from anywhere.
      tabStop: !root.full
    }

    // Between the two times.
    Transport {
      Layout.alignment: Qt.AlignHCenter
      Layout.topMargin: seek.visible ? -Core.Style.spaceL : 0
      visible: root.full
    }
  }

  component Transport: RowLayout {
    spacing: Core.Style.spaceXS

    Components.Button {
      icon: "shuffle"
      iconSize: Core.Style.fontM
      visible: root.full && Services.Media.shuffleSupported
      iconColor: Services.Media.active?.shuffle ? root.artColor : Core.Theme.textDim
      tooltipText: "Shuffle"
      onClicked: Services.Media.toggleShuffle()
    }

    Components.Button {
      icon: "skip-previous"
      iconSize: Core.Style.fontXL
      visible: Services.Media.canGoPrevious
      tooltipText: "Previous"
      onClicked: Services.Media.previous()
    }

    Components.Button {
      implicitWidth: root.full ? Core.Style.controlHeightM : contentWidth
      implicitHeight: implicitWidth
      radius: root.full ? width / 2 : Core.Style.radiusS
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
      visible: Services.Media.canGoNext
      tooltipText: "Next"
      onClicked: Services.Media.next()
    }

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
