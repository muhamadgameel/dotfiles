import QtQuick

import "../../../components" as Components
import "../../../core" as Core
import "../../../services" as Services

/**
* Media - the player as a round play or pause button on its cover
*
* CentreIsland opens up around it while the pointer is there.
*/
MouseArea {
  id: root

  // The island shows the track.
  property bool open: false

  readonly property string tooltipText: {
    const m = Services.Media;
    const lines = [m.trackTitle, m.trackArtist, m.trackAlbum].filter(line => line !== "");
    if (m.identity !== "")
      lines.push(`— ${m.identity}`);
    lines.push("", "Click: play or pause");
    return lines.join("\n");
  }

  implicitWidth: Core.Style.islandHeight
  implicitHeight: Core.Style.islandHeight

  hoverEnabled: true
  cursorShape: Qt.PointingHandCursor

  onClicked: Services.Media.playPause()

  onOpenChanged: root.open ? Services.Tooltip.show(root, root.tooltipText, "auto") : Services.Tooltip.hide(root)
  onTooltipTextChanged: Services.Tooltip.refresh(root, root.tooltipText)
  Component.onDestruction: Services.Tooltip.forget(root)

  Components.RoundedImage {
    anchors.fill: parent
    anchors.margins: Core.Style.px(3)
    source: Services.Media.trackArtUrl
    sourceSize: Qt.size(width * 2, height * 2)
    radius: Core.Style.pill(height)
    opacity: Core.Style.opacityDisabled
  }

  Components.Icon {
    anchors.centerIn: parent
    icon: Services.Media.statusIcon
    size: Core.Style.iconSize
  }
}
