import QtQuick

import "../../../components" as Components
import "../../../core" as Core
import "../../../services" as Services

/**
* Media - the player: its cover and, unless `compact`, the track beside it
*
* - Left click:   open the media panel
* - Middle click: play/pause
* - Right click:  next track
*
* CentreIsland takes the scroll wheel, for the player's volume.
*/
MouseArea {
  id: root

  property bool compact: false

  signal panelRequested

  readonly property string tooltipText: {
    const m = Services.Media;
    const lines = [m.trackTitle, m.trackArtist, m.trackAlbum].filter(line => line !== "");
    if (m.identity !== "")
      lines.push(`— ${m.identity}`);
    if (m.volumeSupported)
      lines.push(`Volume ${Math.round(m.volume * 100)}%`);
    lines.push("", "Middle click: play or pause", "Right click: next");
    return lines.join("\n");
  }

  implicitWidth: row.implicitWidth + row.x * 2
  implicitHeight: Core.Style.islandHeight

  hoverEnabled: true
  cursorShape: Qt.PointingHandCursor
  acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

  onClicked: mouse => {
    if (mouse.button === Qt.MiddleButton)
      Services.Media.playPause();
    else if (mouse.button === Qt.RightButton)
      Services.Media.next();
    else
      root.panelRequested();
  }

  onEntered: Services.Tooltip.show(root, root.tooltipText, "auto")
  onExited: Services.Tooltip.hide(root)
  onTooltipTextChanged: Services.Tooltip.refresh(root, root.tooltipText)
  Component.onDestruction: Services.Tooltip.forget(root)

  Row {
    id: row

    x: (Core.Style.islandHeight - cover.width) / 2
    anchors.verticalCenter: parent.verticalCenter
    spacing: Core.Style.spaceS

    Item {
      id: cover

      readonly property bool hasArt: art.status === Image.Ready

      width: Core.Style.px(24)
      height: width

      Components.RoundedImage {
        id: art

        anchors.fill: parent
        source: Services.Media.trackArtUrl
        sourceSize: Qt.size(width * 2, height * 2)
        radius: Core.Style.px(8)
        opacity: Services.Media.isPlaying ? 1 : Core.Style.opacityDisabled
      }

      Components.Icon {
        anchors.centerIn: parent
        visible: !cover.hasArt || !Services.Media.isPlaying
        icon: Services.Media.isPlaying ? "music" : "play"
        size: Core.Style.iconSize
        color: Services.Media.isPlaying ? Core.Theme.accent : Core.Theme.text
      }
    }

    Components.Text {
      visible: !root.compact
      anchors.verticalCenter: parent.verticalCenter
      width: Math.min(implicitWidth, Core.Style.px(200))
      text: Services.Media.trackTitle || Services.Media.identity
    }

    Components.Text {
      visible: !root.compact && text !== ""
      anchors.verticalCenter: parent.verticalCenter
      width: Math.min(implicitWidth, Core.Style.px(120))
      text: Services.Media.trackArtist
      weight: Core.Style.weightNormal
      color: Core.Theme.textDim
    }
  }
}
