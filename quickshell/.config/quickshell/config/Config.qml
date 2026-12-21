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
* Use the setters below rather than assigning, so the change is persisted.
*/
Singleton {
  id: root

  // === Feature Toggles ===
  readonly property bool animationsEnabled: Settings.get("animationsEnabled", true)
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
  readonly property real uiScale: Settings.get("uiScale", 1.0)

  readonly property string fontFamily: Settings.get("fontFamily", "Roboto")

  // Opacity of surfaces drawn over windows: the panels and the OSD. Kept high
  // because they carry text over whatever is open - at 0.90, white text in a
  // window behind a panel stayed readable straight through it. See Theme.qml.
  readonly property real surfaceOpacity: Settings.get("surfaceOpacity", 0.96)

  // The bar reserves its own strip, so only the wallpaper is ever behind it and
  // it can stay more translucent without costing legibility.
  readonly property real barOpacity: Settings.get("barOpacity", 0.85)

  // === OSD Configuration ===
  readonly property int osdDuration: Settings.get("osdDuration", 2000)
  readonly property bool osdEnabled: Settings.get("osdEnabled", true)

  // The panel drops to this while on battery; 240 Hz costs about 1.9 W more
  // than 60 with the screen idle. See services/Display.qml.
  readonly property bool lowRefreshOnBattery: Settings.get("lowRefreshOnBattery", true)
  readonly property int batteryRefreshRate: Settings.get("batteryRefreshRate", 60)

  // === Night Light ===
  // Applied by hyprsunset; see services/NightLight.qml. The schedule is off by
  // default - a screen that turns orange on its own at 20:00 should be asked
  // for. Times are "HH:MM", and a start after the end runs over midnight.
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

  // === Workspaces ===
  // By default the bar shows only the workspaces that exist on its monitor -
  // Hyprland keeps one alive while it has windows or focus. Turn this on to get
  // a fixed row of workspaceCount slots instead, which never reflows but is
  // permanently there.
  readonly property bool workspaceShowEmpty: Settings.get("workspaceShowEmpty", false)

  // Slot count for the fixed row above; ignored unless workspaceShowEmpty.
  readonly property int workspaceCount: Settings.get("workspaceCount", 5)

  // === Calendar ===
  // The day a week starts on, as JavaScript counts them: 0 is Sunday, 6 Saturday.
  readonly property int calendarWeekStart: Settings.get("calendarWeekStart", 6)

  // === Network ===
  // How the shell talks to NetworkManager: "native" for Quickshell.Networking,
  // or "nmcli". See services/Network.qml.
  readonly property string networkBackend: Settings.get("networkBackend", "native")

  // === Setters ===
  // Assigning to the readonly properties above is not possible by design -
  // route changes through here so they persist.

  // A settings UI names a setting by its key. Reading it back through the
  // property keeps its default declared in one place, and a key that is not a
  // boolean setting is refused rather than written to a file nothing reads.
  function flag(key) {
    return typeof root[key] === "boolean" ? root[key] : false;
  }

  function setFlag(key, value) {
    if (typeof root[key] !== "boolean") {
      Core.Logger.w("Config", `no boolean setting named ${key}`);
      return;
    }
    Settings.set(key, !!value);
  }

  function setTheme(name) {
    Settings.set("theme", name);
  }

  function setUiScale(scale) {
    Settings.set("uiScale", Core.Utils.clamp(scale, 0.5, 2.0));
  }

  function setDoNotDisturb(enabled, until) {
    Settings.set("doNotDisturbUntil", enabled && until ? until : 0);
    return Settings.set("doNotDisturb", enabled);
  }

  function toggleDoNotDisturb() {
    return root.setDoNotDisturb(!root.doNotDisturb);
  }

  function setNetworkBackend(name) {
    Settings.set("networkBackend", name);
  }

  function setCalendarWeekStart(day) {
    Settings.set("calendarWeekStart", day);
  }

  function setWallpaper(path) {
    Settings.set("wallpaper", path);
  }

  function setWallpaperTransition(type) {
    Settings.set("wallpaperTransition", type);
  }

  // The city last, so nothing sees the new name with the old place.
  function setWeatherPlace(city, latitude, longitude) {
    Settings.set("weatherLatitude", latitude);
    Settings.set("weatherLongitude", longitude);
    Settings.set("weatherCity", city);
  }

  function setNightLight(enabled) {
    Settings.set("nightLight", enabled);
  }

  function setNightLightTemperature(kelvin) {
    Settings.set("nightLightTemperature", kelvin);
  }

  function setNightLightAuto(enabled) {
    Settings.set("nightLightAuto", enabled);
  }

  // Both as "HH:mm".
  function setNightLightHours(start, end) {
    Settings.set("nightLightStart", start);
    Settings.set("nightLightEnd", end);
  }

  function setBarPosition(position) {
    Settings.set("barPosition", position);
  }
}
