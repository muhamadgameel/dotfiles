pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core

/**
* ThemeGrid - the themes, each as a small desktop in its own colours
*/
ColumnLayout {
  id: root

  // The one under the pointer or the keyboard, whose name is read out.
  property string reached: ""

  spacing: Core.Style.spaceS

  Components.SectionLabel {
    text: "Theme"
    value: Core.Themes.label(root.reached || Core.Theme.name)
  }

  GridLayout {
    Layout.fillWidth: true
    columns: 5
    uniformCellWidths: true
    columnSpacing: Core.Style.spaceM
    rowSpacing: Core.Style.spaceM

    Repeater {
      model: Core.Themes.names

      delegate: Components.Card {
        id: swatch

        required property string modelData

        readonly property var colors: Core.Themes.get(swatch.modelData)
        readonly property bool current: Core.Theme.name === swatch.modelData
        readonly property bool reached: swatch.hovered || swatch.activeFocus

        Layout.fillWidth: true
        implicitHeight: Core.Style.px(88)
        radius: Core.Style.radiusM
        interactive: true
        backgroundColor: swatch.colors.bgDark
        hoverColor: swatch.colors.bgDark
        activeColor: swatch.colors.bgDark
        borderWidth: swatch.current ? Core.Style.px(3) : Core.Style.borderThin
        borderColor: swatch.current ? Core.Theme.accent : swatch.hovered ? Core.Theme.textMuted : Core.Theme.surfaceHover

        onClicked: Config.Settings.set("theme", swatch.modelData)

        // The next swatch's entry comes before this one's exit.
        onReachedChanged: {
          if (swatch.reached)
            root.reached = swatch.modelData;
          else if (root.reached === swatch.modelData)
            root.reached = "";
        }

        // The bar, a window and the edge of another.
        ColumnLayout {
          anchors.fill: parent
          anchors.margins: Core.Style.spaceM
          spacing: Core.Style.spaceS

          Rectangle {
            Layout.fillWidth: true
            implicitHeight: Core.Style.px(11)
            radius: height / 2
            color: swatch.colors.surface

            Rectangle {
              anchors.centerIn: parent
              width: Core.Style.px(30)
              height: Core.Style.px(5)
              radius: height / 2
              color: swatch.colors.text
            }
          }

          RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Core.Style.px(6)

            Rectangle {
              Layout.fillWidth: true
              Layout.fillHeight: true
              Layout.preferredWidth: 7
              radius: Core.Style.radiusS * 0.7
              color: swatch.colors.bg
              border.width: Core.Style.px(2)
              border.color: swatch.colors.accent

              Row {
                x: Core.Style.spaceS
                y: Core.Style.px(9)
                spacing: Core.Style.px(5)

                Repeater {
                  model: ["accent", "accentAlt", "success", "error"]

                  delegate: Rectangle {
                    required property string modelData

                    width: Core.Style.px(8)
                    height: width
                    radius: width / 2
                    color: swatch.colors[modelData]
                  }
                }
              }
            }

            Rectangle {
              Layout.fillWidth: true
              Layout.fillHeight: true
              Layout.preferredWidth: 4
              radius: Core.Style.radiusS * 0.7
              color: swatch.colors.surface
            }
          }
        }
      }
    }
  }
}
