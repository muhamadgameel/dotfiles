pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

/**
* Utils - helpers that are not tied to any one service
*
* The rule for what belongs here: it takes plain values in and returns plain
* values out, and at least two unrelated places want it.
*/
Singleton {
  id: root

  // === String Utilities ===

  /**
  * Drop HTML-ish markup. Notification bodies arrive with it and Text would
  * otherwise render the tags literally when richText is off.
  */
  function stripTags(text) {
    if (!text)
      return "";
    // A tag starts with a letter; "I <3 you" has none.
    return text.replace(/<\/?[a-zA-Z][^<>]*>/g, '');
  }

  function capitalize(text) {
    if (!text)
      return "";
    return text.charAt(0).toUpperCase() + text.slice(1);
  }

  /**
  * Turn a desktop-entry or bus name into something worth showing a person:
  * "org.mozilla.firefox" becomes "Firefox".
  */
  function formatAppName(name) {
    if (!name || name.trim() === "")
      return "Unknown";
    name = name.trim();

    // Handle flatpak/desktop entry style names (com.foo.Bar, org.app.Name)
    if (name.includes(".") && (name.startsWith("com.") || name.startsWith("org.") || name.startsWith("io."))) {
      const parts = name.split(".");
      let appPart = parts[parts.length - 1];

      // Skip generic endings
      if (!appPart || appPart === "app" || appPart === "desktop") {
        appPart = parts[parts.length - 2] || parts[0];
      }
      if (appPart)
        name = appPart;
    }

    return capitalize(name);
  }

  // === JSON Utilities ===

  /**
  * Parse, or return the fallback. Command output is the usual caller, and a
  * process that failed hands back an empty string or a diagnostic.
  */
  function parseJson(jsonString, fallback) {
    try {
      return jsonString ? JSON.parse(jsonString) : (fallback !== undefined ? fallback : []);
    } catch (e) {
      return fallback !== undefined ? fallback : [];
    }
  }

  // === Starting Apps ===

  /**
  * What Quickshell.execDetached() takes to start an app: in a scope of its own,
  * so that it outlives the shell, and without the MALLOC_CONF that
  * quickshell.service sets for the shell alone.
  */
  function app(command, directory) {
    return {
      command: ["uwsm-app", "--", ...command],
      workingDirectory: directory ?? "",
      environment: {
        MALLOC_CONF: null
      }
    };
  }

  // A space or a # in a name makes a bare "file://" + path load nothing.
  function fileUrl(path) {
    return `file://${String(path).split("/").map(encodeURIComponent).join("/")}`;
  }

  // === Value Utilities ===

  function clamp(value, min, max) {
    // NaN would pass through Math.min and Math.max untouched.
    if (isNaN(value))
      return min;
    return Math.max(min, Math.min(max, value));
  }

  // === Size Formatting ===

  /**
  * Human-readable byte count, binary units. formatBytes(1536) is "1.5 KB".
  */
  function formatBytes(bytes, decimals) {
    if (!bytes || bytes < 1)
      return "0 B";
    const k = 1024;
    const dm = decimals !== undefined ? decimals : 1;
    const sizes = ["B", "KB", "MB", "GB", "TB", "PB"];
    const i = Math.min(sizes.length - 1, Math.floor(Math.log(bytes) / Math.log(k)));
    return parseFloat((bytes / Math.pow(k, i)).toFixed(dm)) + " " + sizes[i];
  }

  /**
  * As formatBytes, per second.
  */
  function formatSpeed(bytesPerSecond, decimals) {
    return formatBytes(bytesPerSecond, decimals) + "/s";
  }

  function formatTemp(celsius) {
    return Math.round(celsius) + "°C";
  }

  // === Time Formatting ===

  /**
  * Rough remaining/elapsed time: "2h 15m", or "15 min" spelled out.
  */
  function formatDuration(seconds, shortAnnotation) {
    if (seconds <= 0)
      return "";
    const hours = Math.floor(seconds / 3600);
    const minutes = Math.floor((seconds % 3600) / 60);
    if (shortAnnotation) {
      return hours > 0 ? hours + "h " + minutes + "m" : minutes + "m";
    }
    return hours > 0 ? hours + "h " + minutes + "m" : minutes + " min";
  }

  /**
  * A battery in words: "Battery 80%, charging", or "Battery 80%, 2h 15m left".
  */
  function batteryText(battery, onBattery) {
    if (battery?.type !== UPowerDeviceType.Battery || !battery.ready)
      return "";
    const charge = `Battery ${Math.round(battery.percentage * 100)}%`;
    if (!onBattery)
      return `${charge}, ${battery.state === UPowerDeviceState.Charging ? "charging" : "plugged in"}`;
    return battery.timeToEmpty > 0 ? `${charge}, ${root.formatDuration(battery.timeToEmpty)} left` : charge;
  }

  /**
  * A clock speed given in MHz: "3.2 GHz", or "938 MHz" below a gigahertz.
  */
  function formatFrequency(mhz) {
    if (!mhz || mhz <= 0)
      return "";
    return mhz >= 1000 ? (mhz / 1000).toFixed(1) + " GHz" : Math.round(mhz) + " MHz";
  }

  /**
  * How long something has been up, at day resolution: "3d 4h", "5h 12m".
  */
  function formatUptime(seconds) {
    if (seconds <= 0)
      return "";
    const days = Math.floor(seconds / 86400);
    if (days > 0)
      return `${days}d ${Math.floor((seconds % 86400) / 3600)}h`;
    return formatDuration(seconds, true);
  }

  /**
  * Playback-style timestamp: m:ss, or h:mm:ss past an hour.
  */
  function formatClock(seconds) {
    if (!seconds || seconds < 0 || !isFinite(seconds))
      return "0:00";

    const total = Math.floor(seconds);
    const s = total % 60;
    const m = Math.floor(total / 60) % 60;
    const h = Math.floor(total / 3600);

    const ss = s < 10 ? `0${s}` : `${s}`;
    if (h > 0)
      return `${h}:${m < 10 ? "0" + m : m}:${ss}`;
    return `${m}:${ss}`;
  }
}
