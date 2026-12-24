import QtQuick
import QtQuick.Layouts

import "../core" as Core
import "." as Components

/**
* ForgetButton - the bin at the end of a Tile, there while the tile is reached
*
* Its click should ask first and set the tile's `armed`.
*
* Usage:
*   Tile {
*       id: tile
*       armed: confirm.pending === name
*
*       ForgetButton {
*           owner: tile
*           onClicked: root.forget(name)
*       }
*   }
*/
Components.Button {
  id: root

  required property Components.Tile owner

  Layout.preferredWidth: Core.Style.px(22)
  Layout.preferredHeight: Core.Style.px(22)
  icon: "trash"
  iconSize: Core.Style.fontM
  iconColor: Core.Theme.textDim
  padding: Core.Style.spaceXXS

  // Only when it can be used: a half-width tile has no room to keep its place free.
  visible: root.owner.reached && !root.owner.busy && !root.owner.armed

  // It goes once the tile is armed: the second Enter lands on the tile.
  onClicked: {
    if (root.activeFocus)
      root.owner.forceActiveFocus();
  }
}
