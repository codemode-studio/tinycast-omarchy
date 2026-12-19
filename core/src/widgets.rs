use crate::calc::format_number;
use crate::clock;
use crate::config;
use crate::market::{self, Intraday};
use crate::net;
use serde::Deserialize;
use serde_json::{json, Value};
use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;
use std::time::{Duration, Instant};

const WEATHER_FRESH: Duration = Duration::from_secs(30 * 60);
const STOCKS_FRESH: Duration = Duration::from_secs(5 * 60);
const FAILED_RETRY: Duration = Duration::from_secs(5 * 60);
const USAGE_ORDER: &[&str] = &["claude", "codex", "agy", "opencode"];
const USAGE_ROWS: usize = 3;
const STOCK_ROWS: usize = 3;
const CLOCK_ROWS: usize = 3;
const FALLBACK_CLOCKS: &[&str] = &["London", "New York", "Tokyo"];
const FORECAST_HOURS: usize = 3;

pub struct Paths {
    pub usage: PathBuf,
    pub weather_location: PathBuf,
    pub shell_config: PathBuf,
}

#[derive(Clone, Debug, PartialEq)]
struct Weather {
    place: String,
    fahrenheit: bool,
    now: Hour,
    hours: Vec<Hour>,
}

#[derive(Clone, Debug, PartialEq)]
struct Hour {
    time: String,
    temperature: f64,
    code: u32,
    day: bool,
}

struct Cached<T> {
    at: Instant,
    key: String,
    value: Result<T, String>,
}

impl<T> Cached<T> {
    fn fresh(&self, key: &str, fresh_for: Duration) -> bool {
        let limit = if self.value.is_ok() { fresh_for } else { FAILED_RETRY };
        self.key == key && self.at.elapsed() < limit
    }
}

pub struct Widgets {
    paths: Paths,
    weather: Mutex<Option<Cached<Weather>>>,
    stocks: Mutex<HashMap<String, Cached<Intraday>>>,
    pub refreshing: AtomicBool,
    pub launcher_open: AtomicBool,
}

impl Widgets {
    pub fn new(paths: Paths) -> Self {
        Widgets { paths, weather: Mutex::default(), stocks: Mutex::default(), refreshing: AtomicBool::new(false), launcher_open: AtomicBool::new(false) }
    }

    pub fn payload(&self, widgets: &config::Widgets, env: &clock::Env) -> Value {
        let mut out = json!({ "id": 0, "group": "widgets" });
        if widgets.placed("clocks") {
            out["clocks"] = self
                .clocks(widgets, env)
                .into_iter()
                .take(CLOCK_ROWS)
                .map(|city| json!({ "label": city.label, "time": city.time }))
                .collect();
        }
        if widgets.placed("ai-usage") {
            out["usage"] = usage(&self.paths.usage).into();
        }
        if widgets.placed("weather") {
            let key = self.location_key(widgets);
            out["weather"] = match self.weather.lock().ok().as_deref().and_then(|c| c.as_ref().filter(|c| c.key == key)) {
                Some(Cached { value: Ok(weather), .. }) => weather_json(weather, env.h24),
                Some(Cached { value: Err(error), .. }) => json!({ "error": error }),
                None if key.is_empty() => json!({ "error": "Set a location in Manage Widgets" }),
                None => Value::Null,
            };
        }
        if widgets.placed("stocks") {
            let cache = self.stocks.lock().ok();
            out["stocks"] = symbols(widgets)
                .iter()
                .filter_map(|symbol| cache.as_ref()?.get(symbol)?.value.as_ref().ok())
                .map(stock_json)
                .collect();
        }
        out
    }

    pub fn stale(&self, widgets: &config::Widgets) -> bool {
        let key = self.location_key(widgets);
        let weather_stale = widgets.placed("weather")
            && !key.is_empty()
            && !self.weather.lock().ok().as_deref().and_then(Option::as_ref).is_some_and(|c| c.fresh(&key, WEATHER_FRESH));
        let stocks_stale = widgets.placed("stocks")
            && self.stocks.lock().is_ok_and(|cache| symbols(widgets).iter().any(|s| !cache.get(s).is_some_and(|c| c.fresh(s, STOCKS_FRESH))));
        weather_stale || stocks_stale
    }

    fn launcher_open(&self) -> bool {
        self.launcher_open.load(Ordering::SeqCst)
    }

    pub fn refresh(&self, widgets: &config::Widgets) {
        if widgets.placed("weather") && self.launcher_open() {
            let key = self.location_key(widgets);
            let fresh = self.weather.lock().ok().as_deref().and_then(Option::as_ref).is_some_and(|c| c.fresh(&key, WEATHER_FRESH));
            if !key.is_empty() && !fresh {
                let value = self.fetch_weather(widgets);
                if !self.launcher_open() {
                    return;
                }
                if let Ok(mut slot) = self.weather.lock() {
                    *slot = Some(Cached { at: Instant::now(), key, value });
                }
            }
        }
        if widgets.placed("stocks") {
            for symbol in symbols(widgets) {
                let fresh = self.stocks.lock().is_ok_and(|cache| cache.get(&symbol).is_some_and(|c| c.fresh(&symbol, STOCKS_FRESH)));
                if fresh {
                    continue;
                }
                if !self.launcher_open() {
                    return;
                }
                let value = market::intraday(&symbol);
                if let Ok(mut cache) = self.stocks.lock() {
                    cache.insert(symbol.clone(), Cached { at: Instant::now(), key: symbol, value });
                }
            }
        }
    }

    fn location_key(&self, widgets: &config::Widgets) -> String {
        let configured = widgets.location.trim();
        if !configured.is_empty() {
            return configured.to_string();
        }
        std::fs::read_to_string(&self.paths.weather_location).map(|raw| raw.trim().to_string()).unwrap_or_default()
    }

    fn fetch_weather(&self, widgets: &config::Widgets) -> Result<Weather, String> {
        let place = self.place(widgets)?;
        if !self.launcher_open() {
            return Err("Launcher closed".into());
        }
        let units = if place.fahrenheit { "&temperature_unit=fahrenheit" } else { "" };
        let url = format!(
            "https://api.open-meteo.com/v1/forecast?latitude={}&longitude={}&current=temperature_2m,weather_code,is_day&hourly=temperature_2m,weather_code,is_day&timezone=auto&forecast_hours={}{units}",
            place.latitude,
            place.longitude,
            FORECAST_HOURS + 1
        );
        let forecast: Forecast = net::get_json(&url).map_err(|_| "Weather unavailable".to_string())?;
        Ok(forecast.into_weather(place.name, place.fahrenheit))
    }

    fn place(&self, widgets: &config::Widgets) -> Result<Place, String> {
        let configured = widgets.location.trim();
        if !configured.is_empty() {
            return geocode(configured);
        }
        let raw = std::fs::read_to_string(&self.paths.weather_location).map_err(|_| "Set a location in Manage Widgets".to_string())?;
        let saved: SavedLocation = serde_json::from_str(&raw).map_err(|_| "Set a location in Manage Widgets".to_string())?;
        let fahrenheit = saved.country.as_deref().is_some_and(uses_fahrenheit);
        match (saved.latitude, saved.longitude) {
            (Some(latitude), Some(longitude)) => Ok(Place { name: saved.name, latitude, longitude, fahrenheit }),
            _ => geocode(&saved.name),
        }
    }

    fn clocks(&self, widgets: &config::Widgets, env: &clock::Env) -> Vec<clock::CityTime> {
        if widgets.clocks.is_empty() {
            let world_clock = world_clock_cities(&self.paths.shell_config);
            if !world_clock.is_empty() {
                return world_clock.into_iter().map(|(name, tz)| clock::zone_time(name, tz, env)).collect();
            }
        }
        let names: Vec<&str> = if widgets.clocks.is_empty() { FALLBACK_CLOCKS.to_vec() } else { widgets.clocks.iter().map(String::as_str).collect() };
        names.into_iter().filter_map(|name| clock::city_time(name, env)).collect()
    }
}

#[derive(Deserialize)]
struct WorldClockCity {
    name: String,
    zone: String,
}

fn world_clock_cities(shell_config: &std::path::Path) -> Vec<(String, chrono_tz::Tz)> {
    let Some(shell) = std::fs::read_to_string(shell_config).ok().and_then(|raw| serde_json::from_str::<Value>(&raw).ok()) else {
        return Vec::new();
    };
    let Some(cities) = find_entry(&shell, "omarchy.elsewhen").and_then(|entry| entry.get("cities")) else {
        return Vec::new();
    };
    let cities: Vec<WorldClockCity> = serde_json::from_value(cities.clone()).unwrap_or_default();
    cities.into_iter().filter_map(|city| Some((city.name, city.zone.parse().ok()?))).collect()
}

fn find_entry<'a>(value: &'a Value, id: &str) -> Option<&'a Value> {
    match value {
        Value::Object(map) if map.get("id").and_then(Value::as_str) == Some(id) => Some(value),
        Value::Object(map) => map.values().find_map(|child| find_entry(child, id)),
        Value::Array(items) => items.iter().find_map(|child| find_entry(child, id)),
        _ => None,
    }
}

struct Place {
    name: String,
    latitude: f64,
    longitude: f64,
    fahrenheit: bool,
}

#[derive(Deserialize)]
struct SavedLocation {
    name: String,
    latitude: Option<f64>,
    longitude: Option<f64>,
    country: Option<String>,
}

#[derive(Deserialize)]
struct Geocoding {
    #[serde(default)]
    results: Vec<GeoResult>,
}

#[derive(Deserialize)]
struct GeoResult {
    name: String,
    latitude: f64,
    longitude: f64,
    country_code: Option<String>,
}

#[derive(Deserialize)]
struct Forecast {
    current: Current,
    #[serde(default)]
    hourly: Hourly,
}

#[derive(Deserialize)]
struct Current {
    temperature_2m: f64,
    weather_code: u32,
    is_day: u8,
}

#[derive(Deserialize, Default)]
struct Hourly {
    time: Vec<String>,
    temperature_2m: Vec<f64>,
    weather_code: Vec<u32>,
    is_day: Vec<u8>,
}

impl Forecast {
    fn into_weather(self, place: String, fahrenheit: bool) -> Weather {
        let hourly = self.hourly;
        let hours = (1..hourly.time.len().min(hourly.temperature_2m.len()).min(hourly.weather_code.len()))
            .take(FORECAST_HOURS)
            .map(|i| Hour {
                time: hourly.time[i].clone(),
                temperature: hourly.temperature_2m[i],
                code: hourly.weather_code[i],
                day: hourly.is_day.get(i).is_none_or(|day| *day != 0),
            })
            .collect();
        let now = Hour { time: String::new(), temperature: self.current.temperature_2m, code: self.current.weather_code, day: self.current.is_day != 0 };
        Weather { place, fahrenheit, now, hours }
    }
}

fn geocode(name: &str) -> Result<Place, String> {
    let url = format!("https://geocoding-api.open-meteo.com/v1/search?name={}&count=1&language=en&format=json", net::encode(name));
    let found: Geocoding = net::get_json(&url).map_err(|_| "Weather unavailable".to_string())?;
    let result = found.results.into_iter().next().ok_or_else(|| format!("No place called {name}"))?;
    Ok(Place {
        fahrenheit: result.country_code.as_deref().is_some_and(uses_fahrenheit),
        name: result.name,
        latitude: result.latitude,
        longitude: result.longitude,
    })
}

fn uses_fahrenheit(country: &str) -> bool {
    matches!(country.to_uppercase().as_str(), "US" | "LR" | "MM" | "BS" | "BZ" | "KY" | "PW")
}

fn condition(code: u32, day: bool) -> (&'static str, &'static str) {
    match code {
        0 if day => ("Clear", "\u{F0599}"),
        0 => ("Clear", "\u{F0594}"),
        1 | 2 => ("Partly Cloudy", "\u{F0595}"),
        3 => ("Cloudy", "\u{F0590}"),
        45 | 48 => ("Fog", "\u{F0591}"),
        51..=57 => ("Drizzle", "\u{F0597}"),
        61..=67 => ("Rain", "\u{F0596}"),
        71..=77 | 85 | 86 => ("Snow", "\u{F0598}"),
        80..=82 => ("Showers", "\u{F0597}"),
        95..=99 => ("Thunderstorm", "\u{F0593}"),
        _ => ("", "\u{F0590}"),
    }
}

fn weather_json(weather: &Weather, h24: bool) -> Value {
    let unit = if weather.fahrenheit { "°F" } else { "°C" };
    let page = |hour: &Hour| {
        let (label, glyph) = condition(hour.code, hour.day);
        json!({
            "temperature": format!("{}{unit}", hour.temperature.round()),
            "condition": label,
            "glyph": glyph,
            "hour": hour_label(&hour.time, h24),
        })
    };
    json!({
        "place": weather.place,
        "pages": std::iter::once(&weather.now).chain(&weather.hours).map(page).collect::<Vec<_>>(),
    })
}

fn hour_label(time: &str, h24: bool) -> String {
    let Some(hour) = time.split_once('T').and_then(|(_, clock)| clock.get(..2)?.parse::<u32>().ok()) else {
        return String::new();
    };
    match (h24, hour) {
        (true, _) => format!("{hour:02}:00"),
        (false, 0) => "12 AM".into(),
        (false, 1..=11) => format!("{hour} AM"),
        (false, 12) => "12 PM".into(),
        (false, _) => format!("{} PM", hour - 12),
    }
}

fn stock_json(quote: &Intraday) -> Value {
    let change = if quote.previous_close != 0.0 { (quote.price - quote.previous_close) / quote.previous_close * 100.0 } else { 0.0 };
    let digits = if quote.price.abs() < 1.0 { 4 } else { 2 };
    json!({
        "symbol": quote.symbol,
        "label": quote.symbol.trim_end_matches("-USD"),
        "price": format_number(&format!("{}", quote.price), Some(digits)),
        "currency": quote.currency,
        "change": (change * 100.0).round() / 100.0,
        "closes": quote.closes,
    })
}

fn symbols(widgets: &config::Widgets) -> Vec<String> {
    widgets.stocks.iter().map(|s| s.trim().trim_start_matches('$').to_uppercase()).filter(|s| !s.is_empty()).take(STOCK_ROWS).collect()
}

#[derive(Deserialize)]
struct UsageRecord {
    id: String,
    name: String,
    #[serde(default)]
    ready: bool,
    #[serde(default)]
    limits: Vec<Limit>,
}

#[derive(Deserialize)]
struct Limit {
    percent: f64,
    #[serde(default)]
    label: String,
}

fn weekly_percent(limits: &[Limit]) -> f64 {
    let weekly = limits.iter().find(|limit| {
        let label = limit.label.to_lowercase();
        label.contains("week") || label.contains("7-day")
    });
    weekly.unwrap_or(&limits[0]).percent.clamp(0.0, 1.0)
}

fn usage(dir: &PathBuf) -> Vec<Value> {
    let mut records: Vec<UsageRecord> = std::fs::read_dir(dir)
        .map(|entries| {
            entries
                .flatten()
                .filter(|e| e.path().extension().is_some_and(|ext| ext == "json"))
                .filter_map(|e| serde_json::from_str::<UsageRecord>(&std::fs::read_to_string(e.path()).ok()?).ok())
                .filter(|r| r.ready && !r.limits.is_empty())
                .collect()
        })
        .unwrap_or_default();
    let rank = |id: &str| USAGE_ORDER.iter().position(|known| *known == id).unwrap_or(USAGE_ORDER.len());
    records.sort_by(|a, b| rank(&a.id).cmp(&rank(&b.id)).then_with(|| a.name.cmp(&b.name)));
    records
        .into_iter()
        .take(USAGE_ROWS)
        .map(|r| json!({ "name": r.name, "percent": weekly_percent(&r.limits) }))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use chrono::{TimeZone, Utc};

    fn store(dir: &std::path::Path) -> Widgets {
        Widgets::new(Paths { usage: dir.join("usage"), weather_location: dir.join("weather.json"), shell_config: dir.join("shell.json") })
    }

    fn env() -> clock::Env {
        clock::Env { now: Utc.with_ymd_and_hms(2026, 12, 10, 15, 0, 0).unwrap(), local: chrono_tz::UTC, h24: true, month_first: false }
    }

    fn temp_dir(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("tinycast-widgets-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(dir.join("usage")).unwrap();
        dir
    }

    #[test]
    fn local_widgets_never_need_the_network() {
        let dir = temp_dir("local");
        let widgets = config::Widgets::default();
        assert!(!store(&dir).stale(&widgets));
        let payload = store(&dir).payload(&widgets, &env());
        assert!(payload.get("weather").is_none() && payload.get("stocks").is_none());
        assert_eq!(payload["clocks"][2], json!({ "label": "Tokyo", "time": "00:00" }));
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn clocks_follow_omarchy_world_clock_unless_cities_are_set() {
        let dir = temp_dir("world-clock");
        std::fs::write(
            dir.join("shell.json"),
            r#"{"bar": {"layout": {"centerEnd": [{"id": "omarchy.elsewhen", "cities": [
                {"name": "Sao Paulo", "zone": "America/Sao_Paulo"},
                {"name": "Dubai", "zone": "Asia/Dubai"},
                {"name": "Nowhere", "zone": "Not/AZone"},
                {"name": "Tokyo", "zone": "Asia/Tokyo"},
                {"name": "Los Angeles", "zone": "America/Los_Angeles"}
            ]}]}}}"#,
        )
        .unwrap();
        let mut widgets = config::Widgets::default();
        let labels = |payload: Value| payload["clocks"].as_array().unwrap().iter().map(|c| c["label"].as_str().unwrap().to_string()).collect::<Vec<_>>();
        let payload = store(&dir).payload(&widgets, &env());
        assert_eq!(labels(payload.clone()), ["Sao Paulo", "Dubai", "Tokyo"]);
        assert_eq!(payload["clocks"][0]["time"], "12:00");
        widgets.clocks = vec!["London".into()];
        assert_eq!(labels(store(&dir).payload(&widgets, &env())), ["London"]);
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn placing_weather_or_stocks_asks_for_a_fetch() {
        let dir = temp_dir("network");
        std::fs::write(dir.join("weather.json"), r#"{"name": "Jurere", "latitude": -27.4, "longitude": -48.5}"#).unwrap();
        let mut widgets = config::Widgets::default();
        widgets.slots[1].id = "weather".into();
        assert!(store(&dir).stale(&widgets));
        widgets.slots[1].id = "stocks".into();
        assert!(store(&dir).stale(&widgets));
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn a_closed_launcher_starts_no_fetch() {
        let dir = temp_dir("closed");
        let mut widgets = config::Widgets::default();
        widgets.slots[0].id = "stocks".into();
        let widgets_store = store(&dir);
        widgets_store.refresh(&widgets);
        assert!(widgets_store.stocks.lock().unwrap().is_empty());
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn weather_without_any_location_says_how_to_set_one() {
        let dir = temp_dir("nowhere");
        let mut widgets = config::Widgets::default();
        widgets.slots[0].id = "weather".into();
        let widgets_store = store(&dir);
        assert!(!widgets_store.stale(&widgets));
        assert_eq!(widgets_store.payload(&widgets, &env())["weather"]["error"], "Set a location in Manage Widgets");
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn weather_pages_through_the_next_hours() {
        let forecast: Forecast = serde_json::from_str(
            r#"{"current": {"temperature_2m": 24.5, "weather_code": 3, "is_day": 1},
                "hourly": {"time": ["2026-12-19T18:00", "2026-12-19T19:00", "2026-12-19T20:00", "2026-12-19T21:00"],
                           "temperature_2m": [24.4, 24.0, 23.5, 23.2], "weather_code": [3, 3, 2, 2], "is_day": [1, 1, 0, 0]}}"#,
        )
        .unwrap();
        let weather = weather_json(&forecast.into_weather("Florianópolis".into(), false), true);
        let pages = weather["pages"].as_array().unwrap();
        assert_eq!(pages.len(), 4);
        assert_eq!((pages[0]["temperature"].as_str(), pages[0]["hour"].as_str()), (Some("25°C"), Some("")));
        assert_eq!((pages[3]["temperature"].as_str(), pages[3]["hour"].as_str()), (Some("23°C"), Some("21:00")));
        assert_eq!(hour_label("2026-12-19T21:00", false), "9 PM");
    }

    #[test]
    fn usage_lists_ready_agents_weekly_limit_in_provider_order() {
        let dir = temp_dir("usage");
        let write = |id: &str, body: &str| std::fs::write(dir.join("usage").join(format!("{id}.json")), body).unwrap();
        write("codex", r#"{"id": "codex", "name": "Codex", "ready": true, "limits": [{"label": "Weekly", "percent": 0.05}]}"#);
        write("claude", r#"{"id": "claude", "name": "Claude", "ready": true, "limits": [{"label": "Session (5-hour)", "percent": 0.35}, {"label": "Weekly (7-day)", "percent": 0.54}]}"#);
        write("cursor", r#"{"id": "cursor", "name": "Cursor", "ready": false, "limits": []}"#);
        assert_eq!(usage(&dir.join("usage")), vec![json!({ "name": "Claude", "percent": 0.54 }), json!({ "name": "Codex", "percent": 0.05 })]);
        let _ = std::fs::remove_dir_all(&dir);
    }
}
