import "../../../core" as Core

/**
* Launcher - opens the launcher, as SUPER+D does
*/

BarButton {
  id: root

  signal panelRequested

  icon: "apps"
  iconColor: Core.Theme.accent
  tooltipText: "Applications"
  onClicked: root.panelRequested()
}
