pragma Singleton

import QtQuick
import Quickshell

import "../config" as Config
import "../core" as Core
import "../services" as Services

/**
* Weather - the temperature now, the hours ahead and a week of days, for one city
*
* From open-meteo.com through curl: no key and no account. The city's name goes
* out once, to find its coordinates; after that only the coordinates do. With no
* city set nothing is asked. `qs ipc call weather city <name>` sets it.
*/
Singleton {
  id: root

  readonly property string city: Config.Config.weatherCity
  readonly property bool located: Config.Config.weatherLatitude !== 0 || Config.Config.weatherLongitude !== 0

  // Whether there is an answer, and for this city.
  readonly property bool ready: _answer !== null && _answer.hourly !== undefined && _kept.city === root.city
  readonly property real temperature: ready ? _answer.current.temperature_2m : 0
  // A WMO weather code; describe() puts it in words and icon() names a glyph.
  readonly property int code: ready ? _answer.current.weather_code : -1
  readonly property bool night: ready && _answer.current.is_day === 0
  // Today first: { date, code, min, max, rain, sunrise, sunset }. rain is the
  // day's highest chance in percent, and the sun's times are "HH:mm".
  readonly property var days: !ready ? [] : _answer.daily.time.map((date, i) => ({
        date: date,
        code: _answer.daily.weather_code[i],
        min: _answer.daily.temperature_2m_min[i],
        max: _answer.daily.temperature_2m_max[i],
        rain: _answer.daily.precipitation_probability_max[i] ?? 0,
        sunrise: _answer.daily.sunrise[i].slice(11),
        sunset: _answer.daily.sunset[i].slice(11)
      }))

  // The city's own date and time: the answer's, plus what has passed since.
  readonly property var placeNow: {
    if (!ready)
      return ({
          date: "",
          hour: 0,
          time: ""
        });
    const p = _answer.current.time.split(/[-T:]/).map(Number);
    const now = new Date(p[0], p[1] - 1, p[2], p[3], p[4] + (Services.Time.now - fetchedAt) / 60000);
    return ({
        date: Qt.formatDate(now, "yyyy-MM-dd"),
        hour: now.getHours(),
        time: Qt.formatTime(now, "HH:mm")
      });
  }

  // What comes next, when it is dry now: "rain from 6 PM", "snow on Wednesday",
  // "dry all week".
  readonly property string outlook: {
    if (!ready || code >= root._wet)
      return "";
    const h = _answer.hourly;
    const from = h.time.indexOf(`${placeNow.date}T${String(placeNow.hour).padStart(2, "0")}:00`);
    for (let i = Math.max(from, 0); i < h.time.length && h.time[i].startsWith(placeNow.date); i++) {
      if (h.weather_code[i] >= root._wet)
        return `${describe(h.weather_code[i]).toLowerCase()} from ${clock(h.time[i].slice(11), "h AP")}`;
    }
    const today = days.findIndex(d => d.date === placeNow.date);
    const next = days.findIndex(d => d.date > placeNow.date && d.code >= root._wet);
    if (next < 0)
      return "dry all week";
    const p = days[next].date.split("-");
    return `${describe(days[next].code).toLowerCase()} ${next === today + 1 ? "tomorrow" : "on " + Qt.formatDate(new Date(p[0], p[1] - 1, p[2]), "dddd")}`;
  }
  readonly property real fetchedAt: _kept.fetchedAt
  // Why the last try failed, or "".
  property string problem: ""

  readonly property string statusText: {
    if (root.city === "")
      return "no city set";
    if (root.problem !== "")
      return root.problem;
    if (!root.ready)
      return `asking about ${root.city}`;
    return `${root.city}: ${Math.round(root.temperature)}°C, ${root.describe(root.code).toLowerCase()}; checked at ${Qt.formatTime(new Date(root.fetchedAt), "HH:mm")}`;
  }

  readonly property int refreshEveryMs: 30 * 60 * 1000

  // WMO codes from here up are drizzle, rain, snow, showers and thunderstorms.
  readonly property int _wet: 51

  // Eight steps of three hours from that hour of that day: { hour, temp, rain },
  // with rain the highest chance within the step. Empty past the forecast.
  function hours(date, hour) {
    const h = ready ? _answer.hourly : null;
    const start = h ? h.time.indexOf(`${date}T${String(hour).padStart(2, "0")}:00`) : -1;
    if (start < 0)
      return [];
    const steps = [];
    for (let i = start; i < Math.min(start + 24, h.time.length); i += 3)
      steps.push({
        hour: Number(h.time[i].slice(11, 13)),
        temp: h.temperature_2m[i],
        rain: Math.max(...h.precipitation_probability.slice(i, i + 3))
      });
    return steps;
  }

  // "17:01" as the clock writes it: "5:01 PM".
  function clock(time, format) {
    const p = time.split(":");
    return Qt.formatTime(new Date(2000, 0, 1, p[0], p[1]), format ?? "h:mm AP");
  }

  function describe(code) {
    if (code === 0)
      return "Clear";
    if (code === 1)
      return "Mostly clear";
    if (code === 2)
      return "Partly cloudy";
    if (code === 3)
      return "Overcast";
    if (code <= 48)
      return "Fog";
    if (code <= 57)
      return "Drizzle";
    if (code <= 67)
      return "Rain";
    if (code <= 77)
      return "Snow";
    if (code <= 82)
      return "Showers";
    if (code <= 86)
      return "Snow showers";
    return "Thunderstorm";
  }

  function icon(code, night) {
    if (code <= 1)
      return night ? "moon" : "sun";
    if (code === 2)
      return "cloud-sun";
    if (code <= 48)
      return "cloud";
    if (code <= 67)
      return "rain";
    if (code <= 77)
      return "snow";
    if (code <= 82)
      return "rain";
    if (code <= 86)
      return "snow";
    return "storm";
  }

  function setCity(name) {
    _kept.unknown = "";
    Config.Config.setWeatherPlace(name.trim(), 0, 0);
    root.refresh();
  }

  property real _triedAt: 0

  function refresh() {
    if (root.city === "" || _find.running || _fetch.running)
      return;
    root._triedAt = Date.now();

    if (!root.located) {
      // A name nobody knew is not sent again.
      if (root.city === _kept.unknown)
        return;
      _find.command = ["curl", "-sf", "--max-time", "10", `https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&format=json&name=${encodeURIComponent(root.city)}`];
      _find.running = true;
      return;
    }

    _fetch.command = ["curl", "-sf", "--max-time", "10", `https://api.open-meteo.com/v1/forecast?latitude=${Config.Config.weatherLatitude}&longitude=${Config.Config.weatherLongitude}&current=temperature_2m,weather_code,is_day&hourly=temperature_2m,weather_code,precipitation_probability&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset&timezone=auto&forecast_days=7`];
    _fetch.running = true;
  }

  readonly property var _answer: Core.Utils.parseJson(_kept.json, null)

  // The last answer survives a reload. A restart asks again.
  PersistentProperties {
    id: _kept

    reloadableId: "weather"

    property string json: ""
    property string city: ""
    property real fetchedAt: 0
    property string unknown: ""
  }

  Core.Command {
    id: _find

    onDone: (code, out) => {
      const place = (Core.Utils.parseJson(out, ({})).results ?? [])[0];
      if (!place) {
        root.problem = code === 0 ? `could not find ${root.city}` : "open-meteo did not answer";
        if (code === 0)
          _kept.unknown = root.city;
        return;
      }
      Config.Config.setWeatherPlace(place.name, place.latitude, place.longitude);
      root.refresh();
    }
  }

  Core.Command {
    id: _fetch

    onDone: (code, out) => {
      const answer = Core.Utils.parseJson(out, ({}));
      if (!answer.current || !answer.hourly) {
        root.problem = "open-meteo did not answer";
        return;
      }
      root.problem = "";
      _kept.json = out;
      _kept.city = root.city;
      _kept.fetchedAt = Date.now();
    }
  }

  // Looks once a minute whether an answer is due, so the half hour counts from
  // the last answer and a reload does not push it back.
  Timer {
    interval: 60000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: {
      // After a failure, offline say, the next try waits five minutes, not one.
      if (root.problem !== "" && Date.now() - root._triedAt < 5 * 60000)
        return;
      if (!root.ready || Date.now() - _kept.fetchedAt >= root.refreshEveryMs)
        root.refresh();
    }
  }
}
