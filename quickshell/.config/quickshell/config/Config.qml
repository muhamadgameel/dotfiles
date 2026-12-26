pragma Singleton

import QtQuick
import Quickshell

import "../core" as Core

/**
* Config - shell configuration
*
* Every value reads through Settings, with the default written inline. That
* means:
*
* - Defaults live here, in one readable place, and are never written to disk.
* - Anything can be changed at runtime and survives a restart.
* - Adding a key needs no migration; an older settings.json simply falls back.
*
* Settings.set("theme", "nord") changes one.
*/
Singleton {
  id: root

  // === Feature Toggles ===
  readonly property bool shadowsEnabled: Settings.get("shadowsEnabled", true)
  readonly property bool debugMode: Settings.get("debugMode", false)

  // === Bar Configuration ===
  readonly property string barPosition: Settings.get("barPosition", "top")
  readonly property bool barShowKeyboardLayout: Settings.get("barShowKeyboardLayout", true)
  readonly property bool barShowClock: Settings.get("barShowClock", true)
  readonly property bool barShowUpdates: Settings.get("barShowUpdates", true)

  readonly property bool barClockShowSeconds: Settings.get("barClockShowSeconds", false)
  readonly property bool barShowVolume: Settings.get("barShowVolume", true)
  readonly property bool barShowMicrophone: Settings.get("barShowMicrophone", true)
  readonly property bool barShowBattery: Settings.get("barShowBattery", true)
  readonly property bool barShowLauncher: Settings.get("barShowLauncher", true)
  readonly property bool barShowNotification: Settings.get("barShowNotification", true)
  readonly property bool barShowNetwork: Settings.get("barShowNetwork", true)
  readonly property bool barShowBluetooth: Settings.get("barShowBluetooth", true)
  readonly property bool barShowSystemStats: Settings.get("barShowSystemStats", true)
  readonly property bool barShowTray: Settings.get("barShowTray", true)
  readonly property bool barShowMedia: Settings.get("barShowMedia", true)
  readonly property bool barShowIdleInhibitor: Settings.get("barShowIdleInhibitor", true)
  readonly property bool barShowWindowTitle: Settings.get("barShowWindowTitle", true)

  // === Appearance ===
  readonly property string theme: Settings.get("theme", Core.Themes.defaultName)
  readonly property real uiScale: Core.Utils.clamp(Settings.get("uiScale", 1.0), 0.5, 2.0)

  readonly property string fontFamily: Settings.get("fontFamily", "Roboto")

  // "square", "soft" or "rounded", and "none", "less" or "full". services/ThemeSync.qml
  // hands both to Hyprland too.
  readonly property string corners: Settings.get("corners", "rounded")
  readonly property string motion: Settings.get("motion", "full")

  // Every time of day the shell writes, and the lock screen's: "18:05", or "6:05 PM".
  readonly property bool clock24: Settings.get("clock24", false)

  // Opacity of surfaces drawn over windows: the panels and the OSD. Kept high
  // because they carry text over whatever is open - at 0.90, white text in a
  // window behind a panel stayed readable straight through it. See Theme.qml.
  readonly property real surfaceOpacity: Settings.get("surfaceOpacity", 0.96)

  // The bar reserves its own strip, so only the wallpaper is ever behind it and
  // it can stay more translucent without costing legibility.
  readonly property real barOpacity: Settings.get("barOpacity", 0.85)

  // Each folder in it is a project in the launcher, and so is a repository further down.
  readonly property string projectsDirectory: Settings.get("projectsDirectory", "~/Projects").replace(/^~(?=\/|$)/, Quickshell.env("HOME"))

  // === OSD Configuration ===
  readonly property int osdDuration: Settings.get("osdDuration", 2000)
  readonly property bool osdEnabled: Settings.get("osdEnabled", true)

  // The panel drops to this while on battery; 240 Hz costs about 1.9 W more
  // than 60 with the screen idle. See services/Display.qml.
  readonly property bool lowRefreshOnBattery: Settings.get("lowRefreshOnBattery", true)
  readonly property int batteryRefreshRate: Settings.get("batteryRefreshRate", 60)

  // Minutes without input until the screen locks; it dims halfway there.
  readonly property int lockAfter: Core.Utils.clamp(Settings.get("lockAfter", 10), 1, 240)

  // === Windows, mouse and touchpad ===
  // For Hyprland: services/ThemeSync.qml hands them on. The gap between two windows, in
  // pixels (twice that at the edge of the screen), and how dark the ones behind get.
  readonly property int windowGaps: Core.Utils.clamp(Settings.get("windowGaps", 4), 0, 40)
  readonly property real windowDim: Core.Utils.clamp(Settings.get("windowDim", 0.15), 0, 0.9)
  // -1 to 1, a factor, and "none", "touchpad" or "both".
  readonly property real pointerSpeed: Core.Utils.clamp(Settings.get("pointerSpeed", 0.4), -1, 1)
  readonly property real scrollSpeed: Core.Utils.clamp(Settings.get("scrollSpeed", 1), 0.2, 3)
  readonly property string naturalScroll: Settings.get("naturalScroll", "touchpad")

  // === Night Light ===
  // Applied by hyprsunset; see services/NightLight.qml. nightLightAuto keeps it to the
  // hours below. Times are "HH:MM", and a start after the end runs over midnight.
  readonly property bool nightLight: Settings.get("nightLight", false)
  readonly property int nightLightTemperature: Settings.get("nightLightTemperature", 4000)
  readonly property bool nightLightAuto: Settings.get("nightLightAuto", true)
  readonly property string nightLightStart: Settings.get("nightLightStart", "20:00")
  readonly property string nightLightEnd: Settings.get("nightLightEnd", "06:30")

  // === Wallpaper ===
  // The chosen wallpaper, or "" for a new one every hour.
  // See services/Wallpaper.qml.
  readonly property string wallpaper: Settings.get("wallpaper", "")
  readonly property string wallpaperDirectory: Settings.get("wallpaperDirectory", `${Quickshell.env("HOME")}/Pictures/Wallpapers`)
  // An awww transition type; `awww img --help` lists them.
  readonly property string wallpaperTransition: Settings.get("wallpaperTransition", "fade")

  // === Screen recording ===
  // Desktop audio is always recorded; the microphone only with this on.
  readonly property bool recordMicrophone: Settings.get("recordMicrophone", false)

  // === Weather ===
  // The city services/Weather.qml asks about, and where it is. With no city
  // nothing is asked. `qs ipc call weather city <name>` sets all three.
  readonly property string weatherCity: Settings.get("weatherCity", "")
  readonly property real weatherLatitude: Settings.get("weatherLatitude", 0)
  readonly property real weatherLongitude: Settings.get("weatherLongitude", 0)

  // === Notifications ===
  readonly property bool doNotDisturb: Settings.get("doNotDisturb", false)
  // When Do Not Disturb turns itself off, in ms since the epoch; 0 for never.
  readonly property real doNotDisturbUntil: Settings.get("doNotDisturbUntil", 0)
  // How long a pop-up stays, as a factor of what services/Notification.qml gives it.
  readonly property real popupStay: Settings.get("popupStay", 1)
  // For a picture, the charger, a device and the login; see services/Sounds.qml.
  readonly property bool eventSounds: Settings.get("eventSounds", true)
  readonly property int notificationHistoryLimit: Settings.get("notificationHistoryLimit", 100)

  // === Tooltip Configuration ===
  readonly property int tooltipDelay: Settings.get("tooltipDelay", 500)

  // === System Monitor Thresholds ===
  // Where a reading turns the SystemStats icon orange (warning) or red
  // (critical). SystemStats needs a reading to fall 5 back below a threshold
  // before the status drops again.
  //
  // The temperatures are tuned to this machine, because what counts as hot
  // depends entirely on the part:
  //
  // - CPU, i9-13900HX: TjMax is 100 C, which is where Intel throttles, and HX
  //   parts are designed to run at 90-100 C under sustained load. The package
  //   sensor idles here at 69-71 C. At 90 there is little headroom left; 97 is
  //   effectively the throttle point. The old shared 70 fired at idle.
  // - GPU, RTX 4080 Max-Q: the driver's target temperature is 87 C, where it
  //   starts cutting clocks and power (`nvidia-smi -q -d TEMPERATURE`). It idles
  //   at ~56 C. Warn a few degrees before the target.
  //
  // On different hardware, start from TjMax (`/sys/class/hwmon/*/temp*_crit`)
  // and the GPU's target temperature rather than from these numbers.
  readonly property real cpuTempWarning: Settings.get("cpuTempWarning", 90)
  readonly property real cpuTempCritical: Settings.get("cpuTempCritical", 97)
  readonly property real gpuTempWarning: Settings.get("gpuTempWarning", 83)
  readonly property real gpuTempCritical: Settings.get("gpuTempCritical", 87)
  readonly property real cpuUsageWarning: Settings.get("cpuUsageWarning", 70)
  readonly property real cpuUsageCritical: Settings.get("cpuUsageCritical", 90)
  readonly property real memWarning: Settings.get("memWarning", 80)
  readonly property real memCritical: Settings.get("memCritical", 90)
  readonly property real diskWarning: Settings.get("diskWarning", 85)
  readonly property real diskCritical: Settings.get("diskCritical", 95)

  // === Games ===
  // What games get while they run; see services/GameMode.qml. gamePower is "quiet",
  // "balanced" or "performance", and a cap of 0 is none.
  readonly property string gamePower: Settings.get("gamePower", "performance")
  readonly property int gameFrameCap: Settings.get("gameFrameCap", 0)
  readonly property bool gameHoldPopups: Settings.get("gameHoldPopups", true)
  readonly property bool gameOverlay: Settings.get("gameOverlay", false)
  readonly property bool gameCooling: Settings.get("gameCooling", false)

  // === Calendar ===
  // The day a week starts on, as JavaScript counts them: 0 is Sunday, 6 Saturday.
  readonly property int calendarWeekStart: Settings.get("calendarWeekStart", 6)

  // === Network ===
  // How the shell talks to NetworkManager: "native" for Quickshell.Networking,
  // or "nmcli". See services/Network.qml.
  readonly property string networkBackend: Settings.get("networkBackend", "native")

  // === Settings that change together ===

  function setDoNotDisturb(enabled, until) {
    Settings.set("doNotDisturbUntil", enabled && until ? until : 0);
    return Settings.set("doNotDisturb", enabled);
  }

  function toggleDoNotDisturb() {
    return root.setDoNotDisturb(!root.doNotDisturb);
  }

  // The city last, so nothing sees the new name with the old place.
  function setWeatherPlace(city, latitude, longitude) {
    Settings.set("weatherLatitude", latitude);
    Settings.set("weatherLongitude", longitude);
    Settings.set("weatherCity", city);
  }
}
