pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* WallpaperGrid - the pictures to choose from
*
* One Tab stop: the arrows move over the pictures, Enter shows one and N is another one now.
* `room` is its width, known before layout has run: a thumbnail whose sourceSize is read
* later decodes at full size, and these are 4K files.
*/
ColumnLayout {
  id: root

  required property int room
  required property var screen

  // The picture under the pointer or the arrow keys, as its place in the grid, or -1.
  property int highlight: -1
  readonly property string shown: Services.Wallpaper.wallpapers[root.highlight] ?? Services.Wallpaper.current
  readonly property int count: Services.Wallpaper.wallpapers.length

  readonly property int columns: 4
  readonly property int _gap: Core.Style.spaceS
  readonly property int _cellWidth: Math.floor((root.room - root._gap * (root.columns - 1)) / root.columns)
  // Match the screen, so the thumbnail shows the crop fit_mode = cover will make.
  readonly property real _aspect: root.screen && root.screen.height > 0 ? root.screen.width / root.screen.height : 1.6
  readonly property int _cellHeight: Math.round(root._cellWidth / root._aspect)

  function label(path) {
    const name = Services.Wallpaper.name(path);
    return name.charAt(0).toUpperCase() + name.slice(1);
  }

  function focusGrid() {
    grid.forceActiveFocus(Qt.TabFocusReason);
  }

  Component.onCompleted: Services.Wallpaper.refresh()

  spacing: Core.Style.spaceS

  RowLayout {
    Layout.fillWidth: true
    visible: root.count > 0
    spacing: Core.Style.spaceS

    Components.Text {
      text: root.shown !== "" ? root.label(root.shown) : "Pictures"
      weight: Core.Style.weightBold
      Layout.maximumWidth: Math.round(root.room / 2)
    }

    Components.Text {
      Layout.fillWidth: true
      text: root.shown === Services.Wallpaper.current ? "On screen now" : "Click to show and keep it"
      size: Core.Style.fontS
      color: Core.Theme.textDim
    }

    Components.Button {
      variant: "secondary"
      icon: "skip-next"
      text: "Next"
      textSize: Core.Style.fontS
      tooltipText: "Another picture now (N)"
      onClicked: Services.Wallpaper.next()
    }

    Components.Button {
      variant: "secondary"
      icon: "external-link"
      text: "Open folder"
      textSize: Core.Style.fontS
      onClicked: Services.Wallpaper.openFolder()
    }
  }

  Components.EmptyState {
    Layout.fillWidth: true
    visible: root.count === 0
    icon: "image"
    message: "No wallpapers"
    hint: `Put pictures in ${Services.Wallpaper.place}`
  }

  Rectangle {
    id: grid

    function move(to) {
      if (to < 0 || to >= root.count)
        return;
      root.highlight = to;
      // Not the pointer: what the keyboard reaches may be out of view.
      cells.itemAt(to)?.forceActiveFocus();
    }

    Layout.fillWidth: true
    implicitHeight: flow.implicitHeight
    visible: root.count > 0
    color: Core.Theme.transparent
    radius: Core.Style.radiusS
    activeFocusOnTab: true

    Components.FocusRing {}

    Keys.onPressed: event => {
      const from = root.highlight >= 0 ? root.highlight : Services.Wallpaper.wallpapers.indexOf(Services.Wallpaper.current);
      const step = ({
          [Qt.Key_Left]: -1,
          [Qt.Key_Right]: 1,
          [Qt.Key_Up]: -root.columns,
          [Qt.Key_Down]: root.columns
        })[event.key];
      if (step !== undefined)
        grid.move(from + step);
      else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.highlight >= 0)
        Services.Wallpaper.set(root.shown);
      else if (event.key === Qt.Key_N)
        Services.Wallpaper.next();
      else
        return;
      event.accepted = true;
    }

    Flow {
      id: flow

      width: parent.width
      spacing: root._gap

      Repeater {
        id: cells

        model: Services.Wallpaper.wallpapers

        delegate: Components.Card {
          id: cell

          required property string modelData
          required property int index

          readonly property bool isCurrent: Services.Wallpaper.current === cell.modelData

          width: root._cellWidth
          height: root._cellHeight
          interactive: true
          // The grid is the stop.
          activeFocusOnTab: false
          borderColor: cell.isCurrent ? Core.Theme.accent : Core.Theme.textMuted
          borderWidth: cell.isCurrent ? Core.Style.px(3) : root.highlight === cell.index ? Core.Style.borderThin : 0

          onClicked: Services.Wallpaper.set(cell.modelData)

          // The next cell's entry comes before this one's exit.
          onHoveredChanged: {
            if (cell.hovered)
              root.highlight = cell.index;
            else if (root.highlight === cell.index)
              root.highlight = -1;
          }

          // Not RoundedImage: its mask layer per thumbnail kept memory on every panel open.
          Image {
            anchors.fill: parent
            anchors.margins: Math.ceil(Core.Style.radiusS / 2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            source: Services.Wallpaper.url(cell.modelData)
            sourceSize: Qt.size(root._cellWidth, root._cellHeight)
          }

          Components.Icon {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Core.Style.spaceS
            visible: cell.isCurrent
            icon: "check"
            size: Core.Style.fontXL
            color: Core.Theme.accent
          }
        }
      }
    }
  }

  Components.Text {
    visible: root.count > 0
    text: `${root.count} ${root.count === 1 ? "picture" : "pictures"} in ${Services.Wallpaper.place}`
    size: Core.Style.fontS
    color: Core.Theme.textDim
  }
}
