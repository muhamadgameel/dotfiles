/**
* Launcher - opens the launcher, as SUPER+D does
*/

BarButton {
  id: root

  signal panelRequested

  icon: "apps"
  tooltipText: "Applications"
  onClicked: root.panelRequested()
}
