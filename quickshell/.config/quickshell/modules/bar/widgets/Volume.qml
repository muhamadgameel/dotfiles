import QtQuick

import "../../../components" as Components
import "../../../core" as Core
import "../../../services" as Services

/**
* Volume - Bar widget for the default audio output
*
* - Left click:  open the media panel
* - Right click: mute or unmute
* - Scroll:      volume
*/
BarButton {
  id: root

  signal panelRequested

  icon: {
    if (Services.Audio.isHeadphones)
      return (Services.Audio.muted || Services.Audio.volume === 0) ? "headphones-off" : "headphones";
    return Services.Audio.volumeIcon;
  }

  iconColor: Services.Audio.muted ? Core.Theme.textMuted : Core.Theme.text

  // The figure only past 100%, where clipping starts; the icon says the rest.
  text: {
    if (!Services.Audio.hasSink)
      return "No output";
    return !Services.Audio.muted && Services.Audio.isBoosted(Services.Audio.volume) ? Math.round(Services.Audio.volume * 100) + "%" : "";
  }

  textColor: {
    if (Services.Audio.muted)
      return Core.Theme.textMuted;
    // Above unity gain is where clipping starts, so it is worth flagging.
    return Services.Audio.isBoosted(Services.Audio.volume) ? Core.Theme.warning : Core.Theme.text;
  }

  tooltipText: {
    if (!Services.Audio.hasSink)
      return "No sound output";
    const state = Services.Audio.muted ? "Muted" : `Volume ${Math.round(Services.Audio.volume * 100)}%`;
    return `${state} · ${Services.Audio.shortName(Services.Audio.sink)}\n\nRight click: mute\nScroll: volume`;
  }

  acceptedButtons: Qt.LeftButton | Qt.RightButton
  onClicked: function (button) {
    if (button === Qt.LeftButton) {
      root.panelRequested();
    } else if (button === Qt.RightButton) {
      Services.Audio.toggleMute();
    }
  }

  Components.WheelSteps {
    onScrolled: steps => Services.Audio.setVolume(Services.Audio.volume + steps * 0.05)
  }
}
