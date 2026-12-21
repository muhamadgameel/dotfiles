pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* WallpaperPanel - choose the desktop wallpaper
*
* The sizes come from the tokens the panel is built from rather than from the
* grid's measured width: a thumbnail whose sourceSize is read before layout
* has run decodes at full size, and these are 4K files.
*/
Components.SlidingPanel {
  id: root

  panelId: "wallpaper"
  panelWidth: Core.Style.panelWidthWide

  headerIcon: "image"
  headerIconColor: Core.Theme.accent
  headerTitle: Services.Wallpaper.current !== "" ? root.label(Services.Wallpaper.current) : "Wallpaper"
  headerSubtitle: {
    if (!Services.Wallpaper.shuffling)
      return "Kept until you change it";
    // The clock ticks once a minute, so right after a change this would read 61.
    const minutes = Math.min(60, Math.ceil((Services.Wallpaper.nextAt - Services.Time.now) / 60000));
    return minutes > 1 ? `A new one in ${minutes} min` : "A new one in a minute";
  }

  onOpened: {
    root.highlight = -1;
    Services.Wallpaper.refresh();
  }

  // The picture under the pointer or the arrow keys, as its place in the grid, or -1.
  property int highlight: -1
  readonly property string shown: Services.Wallpaper.wallpapers[root.highlight] ?? Services.Wallpaper.current

  readonly property int columns: 4
  readonly property int _gap: Core.Style.px(6)
  readonly property int _cellWidth: Math.floor((root.bodyWidth - root._gap * (root.columns - 1)) / root.columns)
  // Match the screen, so the thumbnail shows the crop fit_mode = cover will make.
  readonly property real _aspect: root.screen && root.screen.height > 0 ? root.screen.width / root.screen.height : 1.6
  readonly property int _cellHeight: Math.round(root._cellWidth / root._aspect)
  readonly property int _previewWidth: Core.Style.px(150)
  readonly property int _previewHeight: Math.round(root._previewWidth / root._aspect)

  function label(path) {
    const name = Services.Wallpaper.name(path);
    return name.charAt(0).toUpperCase() + name.slice(1);
  }

  function _move(to) {
    if (to >= 0 && to < Services.Wallpaper.wallpapers.length)
      root.highlight = to;
  }

  onKeyPressed: event => {
    const from = root.highlight >= 0 ? root.highlight : Services.Wallpaper.wallpapers.indexOf(Services.Wallpaper.current);
    switch (event.key) {
    case Qt.Key_Left:
      root._move(from - 1);
      break;
    case Qt.Key_Right:
      root._move(from + 1);
      break;
    case Qt.Key_Up:
      root._move(from - root.columns);
      break;
    case Qt.Key_Down:
      root._move(from + root.columns);
      break;
    case Qt.Key_Return:
    case Qt.Key_Enter:
      if (root.highlight >= 0)
        Services.Wallpaper.set(root.shown);
      break;
    case Qt.Key_N:
      Services.Wallpaper.next();
      break;
    default:
      return;
    }
    event.accepted = true;
  }

  // === The picture under the pointer, or the one on screen ===
  pinned: ColumnLayout {
    Layout.fillWidth: true
    visible: Services.Wallpaper.wallpapers.length > 0
    spacing: Core.Style.spaceS

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceM

      Rectangle {
        implicitWidth: root._previewWidth
        implicitHeight: root._previewHeight
        radius: Core.Style.radiusS
        color: Core.Theme.cardBg

        Image {
          anchors.fill: parent
          anchors.margins: Math.ceil(Core.Style.radiusS / 2)
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
          // The last picture stays until the next has loaded, so passing over the grid does not blink.
          retainWhileLoading: true
          source: root.shown !== "" ? Services.Wallpaper.url(root.shown) : ""
          sourceSize: Qt.size(root._previewWidth * 2, root._previewHeight * 2)
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Core.Style.spaceXXS

        Components.Text {
          Layout.fillWidth: true
          text: root.label(root.shown)
          weight: Core.Style.weightBold
        }

        Components.Text {
          Layout.fillWidth: true
          text: root.shown === Services.Wallpaper.current ? "On screen now" : "Click to show and keep it"
          size: Core.Style.fontS
          color: Core.Theme.textDim
        }

        Item {
          Layout.fillHeight: true
        }

        Components.Button {
          variant: "secondary"
          icon: "skip-next"
          text: "Next"
          textSize: Core.Style.fontS
          tooltipText: "Another picture now"
          onClicked: Services.Wallpaper.next()
        }
      }
    }

    Components.Segmented {
      Layout.fillWidth: true
      choices: [
        {
          value: "keep",
          label: "Keep this one"
        },
        {
          value: "hour",
          label: "Change every hour"
        }
      ]
      current: Services.Wallpaper.shuffling ? "hour" : "keep"
      onChosen: value => value === "keep" ? Services.Wallpaper.keep() : Services.Wallpaper.shuffle()
    }
  }

  Components.EmptyState {
    Layout.fillWidth: true
    visible: Services.Wallpaper.wallpapers.length === 0
    icon: "image"
    message: "No wallpapers"
    hint: "Put pictures in the folder below"
  }

  Flow {
    Layout.fillWidth: true
    visible: Services.Wallpaper.wallpapers.length > 0
    spacing: root._gap

    Repeater {
      model: Services.Wallpaper.wallpapers

      delegate: Components.Card {
        id: cell

        required property string modelData
        required property int index

        readonly property bool isCurrent: Services.Wallpaper.current === cell.modelData
        readonly property bool isHighlighted: root.highlight === cell.index

        width: root._cellWidth
        height: root._cellHeight
        radius: Core.Style.radiusS
        interactive: true
        borderColor: cell.isCurrent ? Core.Theme.accent : cell.isHighlighted ? Core.Theme.textMuted : Core.Theme.transparent
        borderWidth: cell.isCurrent ? Core.Style.borderThin * 2 : cell.isHighlighted ? Core.Style.borderThin : 0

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
          anchors.margins: Core.Style.spaceXS
          visible: cell.isCurrent
          icon: "check"
          size: Core.Style.fontM
          color: Core.Theme.accent
        }
      }
    }
  }

  footer: RowLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceS

    Components.Text {
      Layout.fillWidth: true
      text: `${Services.Wallpaper.wallpapers.length} ${Services.Wallpaper.wallpapers.length === 1 ? "picture" : "pictures"} in ${Services.Wallpaper.place}`
      size: Core.Style.fontS
      color: Core.Theme.textDim
      elide: Text.ElideMiddle
    }

    Components.Button {
      variant: "secondary"
      icon: "external-link"
      text: "Open folder"
      textSize: Core.Style.fontS
      onClicked: Services.Wallpaper.openFolder()
    }
  }
}
