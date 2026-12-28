pragma Singleton

// Current weather and a five-day forecast, for the panel next to the calendar.
//
// From Open-Meteo, which needs no account or API key. The request carries the
// coordinates below and nothing else, and they are the city's rather than this
// desk's: the forecast grid is kilometres wide, so anything finer would give an
// address away without changing the answer.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // Where the forecast is for. Moving house is these three lines.
    readonly property string place: "Montevideo"
    readonly property real latitude: -34.90
    readonly property real longitude: -56.19

    readonly property int refreshMs: 15 * 60 * 1000
    readonly property int staleMs: 60 * 60 * 1000

    // { temp, feels, humidity, wind, icon, text }, or null until a fetch lands.
    property var current: null
    // [{ date, icon, rain, min, max }], today first. `rain` is null when the
    // model has no probability for that day.
    property var days: []

    property date now: new Date()
    property date fetchedAt: new Date(0)
    // Old enough that the panel should say when it is from.
    readonly property bool stale: root.current !== null && root.now - root.fetchedAt > root.staleMs

    // WMO weather codes, as Open-Meteo reports them. Only the codes whose icon
    // has a night version look at `day`.
    function describe(code: int, day: bool): var {
        switch (code) {
        case 0:
            return { icon: day ? "󰖙" : "󰖔", text: "Clear" };
        case 1:
            return { icon: day ? "󰖙" : "󰖔", text: "Mostly clear" };
        case 2:
            return { icon: day ? "󰖕" : "󰼱", text: "Partly cloudy" };
        case 3:
            return { icon: "󰖐", text: "Overcast" };
        case 45:
        case 48:
            return { icon: "󰖑", text: "Fog" };
        case 51:
        case 53:
        case 55:
            return { icon: "󰖗", text: "Drizzle" };
        case 56:
        case 57:
            return { icon: "󰙿", text: "Freezing drizzle" };
        case 61:
            return { icon: "󰖗", text: "Light rain" };
        case 63:
            return { icon: "󰖗", text: "Rain" };
        case 65:
            return { icon: "󰖖", text: "Heavy rain" };
        case 66:
        case 67:
            return { icon: "󰙿", text: "Freezing rain" };
        case 71:
            return { icon: "󰖘", text: "Light snow" };
        case 73:
        case 77:
            return { icon: "󰖘", text: "Snow" };
        case 75:
            return { icon: "󰼶", text: "Heavy snow" };
        case 80:
        case 81:
            return { icon: "󰖗", text: "Showers" };
        case 82:
            return { icon: "󰖖", text: "Heavy showers" };
        case 85:
        case 86:
            return { icon: "󰼶", text: "Snow showers" };
        case 95:
            return { icon: "󰙾", text: "Thunderstorm" };
        case 96:
        case 99:
            return { icon: "󰖒", text: "Hailstorm" };
        default:
            return { icon: "󰖐", text: "" };
        }
    }

    // "2026-12-23" as local midnight. `new Date(string)` would read it as UTC,
    // which west of Greenwich is the evening of the day before.
    function localDate(iso: string): date {
        const [y, m, d] = iso.split("-").map(Number);
        return new Date(y, m - 1, d);
    }

    function load(d: var): void {
        const c = d.current;
        const sky = root.describe(c.weather_code, c.is_day === 1);
        const days = d.daily.time.map((iso, i) => ({
            date: root.localDate(iso),
            icon: root.describe(d.daily.weather_code[i], true).icon,
            rain: d.daily.precipitation_probability_max[i],
            min: Math.round(d.daily.temperature_2m_min[i]),
            max: Math.round(d.daily.temperature_2m_max[i])
        }));

        root.current = {
            temp: Math.round(c.temperature_2m),
            feels: Math.round(c.apparent_temperature),
            humidity: Math.round(c.relative_humidity_2m),
            wind: Math.round(c.wind_speed_10m),
            icon: sky.icon,
            text: sky.text
        };
        root.days = days;
        root.fetchedAt = new Date();
        root.now = root.fetchedAt;
    }

    Process {
        id: proc

        command: ["curl", "-fsS", "-m", "15", "https://api.open-meteo.com/v1/forecast" + `?latitude=${root.latitude}&longitude=${root.longitude}` + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,is_day,weather_code,wind_speed_10m" + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max" + "&timezone=auto&forecast_days=5"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.load(JSON.parse(this.text));
                } catch (e) {
                    // Offline, or not the answer that was asked for. Keep the last
                    // good forecast; `stale` owns up to its age.
                }
            }
        }
    }

    // Ticks every minute but fetches only when the forecast is due. A single
    // 15-minute timer would stop counting while the machine is suspended and
    // then show last night's weather for up to 15 minutes; this compares wall
    // clocks instead. It is also the retry: a failed fetch leaves `fetchedAt`
    // alone, so the next tick tries again.
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.now = new Date();
            if (root.now - root.fetchedAt >= root.refreshMs)
                proc.running = true;
        }
    }
}
