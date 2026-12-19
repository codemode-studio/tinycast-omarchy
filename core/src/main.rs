mod ai;
mod calc;
mod clock;
mod config;
mod currency;
mod hotkeys;
mod keybinds;
mod market;
mod models;
mod net;
mod omarchy;
mod protocol;
mod rates;
mod system;
mod widgets;

use chrono::Utc;
use chrono_tz::Tz;
use protocol::{Action, Item, Output, Request};
use std::io::BufRead;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::Arc;
use std::time::Duration;

const MARKET_DEBOUNCE: Duration = Duration::from_millis(250);
const CONFIG_RESULTS: usize = 8;
const PROVIDER_CACHE: Duration = Duration::from_secs(30 * 60);

fn xdg_dir(var: &str, fallback: &str) -> PathBuf {
    std::env::var_os(var)
        .map(PathBuf::from)
        .filter(|p| p.is_absolute())
        .unwrap_or_else(|| PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(fallback))
}

fn local_zone() -> Tz {
    let from_env = std::env::var("TZ").ok().map(|tz| tz.trim_start_matches(':').to_string());
    let from_link = std::fs::read_link("/etc/localtime").ok().and_then(|path| {
        let text = path.to_string_lossy().into_owned();
        text.split_once("zoneinfo/").map(|(_, name)| name.to_string())
    });
    from_env.or(from_link).and_then(|name| name.parse().ok()).unwrap_or(chrono_tz::UTC)
}

fn locale() -> String {
    ["LC_ALL", "LC_TIME", "LANG"]
        .iter()
        .filter_map(|var| std::env::var(var).ok())
        .find(|value| !value.is_empty())
        .unwrap_or_default()
}

fn currency_for_zone(zone: Tz) -> Option<&'static str> {
    let name = zone.name();
    let by_zone = [
        ("America/Sao_Paulo", "BRL"), ("America/Fortaleza", "BRL"), ("America/Recife", "BRL"), ("America/Bahia", "BRL"),
        ("America/Manaus", "BRL"), ("America/Belem", "BRL"), ("Europe/London", "GBP"), ("Asia/Tokyo", "JPY"),
        ("Asia/Kolkata", "INR"), ("America/Mexico_City", "MXN"), ("America/Toronto", "CAD"), ("America/Vancouver", "CAD"),
        ("Australia/Sydney", "AUD"), ("Australia/Melbourne", "AUD"), ("Europe/Zurich", "CHF"),
        ("America/Argentina/Buenos_Aires", "ARS"), ("America/New_York", "USD"), ("America/Chicago", "USD"),
        ("America/Denver", "USD"), ("America/Los_Angeles", "USD"), ("America/Phoenix", "USD"),
    ];
    if let Some((_, code)) = by_zone.iter().find(|(zone, _)| *zone == name) {
        return Some(code);
    }
    let euro = ["Paris", "Berlin", "Madrid", "Rome", "Lisbon", "Amsterdam", "Brussels", "Vienna", "Dublin", "Helsinki", "Athens"];
    if name.starts_with("Europe/") && euro.iter().any(|city| name.ends_with(city)) {
        return Some("EUR");
    }
    None
}

struct Settings {
    default_currency: String,
    h24: bool,
    month_first: bool,
    local: Tz,
}

fn settings(config: &config::Config, local: Tz) -> Settings {
    let locale = locale();
    let us_locale = locale.starts_with("en_US");
    let default_currency = config
        .default_currency
        .as_deref()
        .and_then(currency::code_for)
        .or_else(|| currency_for_zone(local))
        .unwrap_or("USD")
        .to_string();
    let h24 = match config.clock.as_deref() {
        Some("12h") => false,
        Some("24h") => true,
        _ => !us_locale,
    };
    Settings { default_currency, h24, month_first: us_locale, local }
}

fn scope(name: Option<&str>) -> config::Scope {
    match name {
        Some("quicklinks") => config::Scope::Quicklinks,
        Some("snippets") => config::Scope::Snippets,
        Some("commands") => config::Scope::Commands,
        _ => config::Scope::All,
    }
}

struct Paths {
    hotkeys: PathBuf,
    bindings: PathBuf,
    menu: PathBuf,
    user_menu: PathBuf,
}

fn refresh_omarchy(output: &Output, paths: &Arc<Paths>, running: &Arc<AtomicBool>, last: &Arc<std::sync::Mutex<Option<Vec<Item>>>>) {
    if running.swap(true, Ordering::SeqCst) {
        return;
    }
    let (output, paths, running, last) = (output.clone(), paths.clone(), running.clone(), last.clone());
    std::thread::spawn(move || {
        let entries = omarchy::load(&paths.menu, &paths.user_menu);
        let evaluation = omarchy::evaluate(&entries);
        let items = omarchy::items_with(&entries, &evaluation.visible, &evaluation.checked);
        if let Ok(mut last) = last.lock() {
            if last.as_ref() != Some(&items) {
                output.send(0, "omarchy", &items);
                *last = Some(items);
            }
        }
        running.store(false, Ordering::SeqCst);
    });
}

fn send_settings(output: &Output, id: u64, configs: &mut config::ConfigStore, rates: &rates::RateStore, paths: &Paths) {
    let config = configs.current().clone();
    output.send_value(&serde_json::json!({
        "id": id,
        "group": "settings",
        "settings": config,
        "meta": {
            "configPath": configs.path(),
            "hotkeysPath": paths.hotkeys,
            "defaultHotkey": hotkeys::DEFAULT_LAUNCHER,
            "ratesUpdated": rates.get().map(|r| r.fetched_at),
            "error": configs.error,
        },
    }));
}

fn main() {
    let output = Output::new();
    let config_home = xdg_dir("XDG_CONFIG_HOME", ".config");
    let omarchy_path = PathBuf::from(std::env::var("OMARCHY_PATH").unwrap_or_else(|_| "/usr/share/omarchy".into()));
    let paths = Arc::new(Paths {
        hotkeys: config_home.join("hypr/tinycast.lua"),
        bindings: config_home.join("hypr/bindings.lua"),
        menu: omarchy_path.join("default/omarchy/omarchy-menu.jsonc"),
        user_menu: config_home.join("omarchy/extensions/omarchy-menu.jsonc"),
    });
    let mut configs = config::ConfigStore::new(config_home.join("tinycast/config.toml"));
    let rates = rates::RateStore::load(xdg_dir("XDG_CACHE_HOME", ".cache").join("tinycast/rates.json"));
    let market = Arc::new(market::Market::new());
    let latest = Arc::new(AtomicU64::new(0));
    let omarchy_running = Arc::new(AtomicBool::new(false));
    let omarchy_last: Arc<std::sync::Mutex<Option<Vec<Item>>>> = Arc::default();
    let assistant = ai::spawn_worker(output.clone());
    let provider_cache: Arc<std::sync::Mutex<Option<(std::time::Instant, serde_json::Value)>>> = Arc::default();
    let local = local_zone();
    let home = PathBuf::from(std::env::var_os("HOME").unwrap_or_default());
    let widgets = Arc::new(widgets::Widgets::new(widgets::Paths {
        usage: xdg_dir("XDG_STATE_HOME", ".local/state").join("omarchy/agents/usage"),
        weather_location: home.join(".local/state/omarchy/settings/weather.json"),
        shell_config: home.join(".config/omarchy/shell.json"),
    }));

    refresh_omarchy(&output, &paths, &omarchy_running, &omarchy_last);

    if rates.is_stale() {
        let (rates, output) = (rates.clone(), output.clone());
        std::thread::spawn(move || match rates.refresh() {
            Ok(()) => output.send(0, "rates", &[]),
            Err(error) => eprintln!("tinycast: exchange rates unavailable: {error}"),
        });
    }

    let mut system = system::System::default();
    let stdin = std::io::stdin();
    for line in stdin.lock().lines() {
        let Ok(line) = line else { break };
        let Ok(request) = serde_json::from_str::<Request>(&line) else { continue };

        match request.op.as_deref() {
            Some("settings") => {
                send_settings(&output, request.id, &mut configs, &rates, &paths);
                continue;
            }
            Some("save") => {
                let result = request
                    .settings
                    .clone()
                    .ok_or_else(|| "nothing to save".to_string())
                    .and_then(|value| serde_json::from_value::<config::Config>(value).map_err(|e| e.to_string()))
                    .and_then(|config| configs.save(config.clone()).map(|_| config))
                    .and_then(|config| hotkeys::write(&config, &paths.hotkeys, &paths.bindings));
                output.send_value(&serde_json::json!({
                    "id": request.id,
                    "group": "saved",
                    "ok": result.is_ok(),
                    "error": result.err(),
                }));
                send_settings(&output, request.id, &mut configs, &rates, &paths);
                continue;
            }
            Some("refresh-rates") => {
                let (rates, output) = (rates.clone(), output.clone());
                std::thread::spawn(move || match rates.refresh() {
                    Ok(()) => output.send(0, "rates", &[]),
                    Err(error) => eprintln!("tinycast: exchange rates unavailable: {error}"),
                });
                continue;
            }
            Some("omarchy") => {
                refresh_omarchy(&output, &paths, &omarchy_running, &omarchy_last);
                continue;
            }
            Some("ai-ask") => {
                let args = &request.args;
                let text = |key: &str| args[key].as_str().unwrap_or_default().to_string();
                let provider = text("provider");
                let preferences = configs.current().providers.get(&provider).cloned().unwrap_or_default();
                let wanted = preferences.binary(&provider).to_string();
                let binary = ai::resolve(&wanted).map(|p| p.display().to_string()).unwrap_or(wanted);
                let launch = ai::Launch { binary, extra: preferences.extra_args() };
                let _ = assistant.send(ai::AiCommand::Ask {
                    launch,
                    conversation: args["conversation"].as_u64().unwrap_or(0),
                    provider: text("provider"),
                    model: text("model"),
                    effort: text("effort"),
                    prompt: text("prompt"),
                    session: text("session"),
                });
                continue;
            }
            Some("ai-cancel") => {
                let _ = assistant.send(ai::AiCommand::Cancel);
                continue;
            }
            Some("ai-close") => {
                let _ = assistant.send(ai::AiCommand::Close);
                continue;
            }
            Some("ai-models") => {
                let config = configs.current().clone();
                let providers: Vec<(String, String)> = ai::PROVIDERS
                    .iter()
                    .map(|p| (p.to_string(), config.providers.get(*p).map(|s| s.binary(p).to_string()).unwrap_or_else(|| p.to_string())))
                    .collect();
                let installed = ai::installed_map(&providers);
                let fresh = provider_cache.lock().ok().and_then(|cache| {
                    cache.as_ref().filter(|(at, value)| {
                        at.elapsed() < PROVIDER_CACHE
                            && value["providers"].as_array().is_some_and(|list| list.iter().all(|p| installed[p["provider"].as_str().unwrap_or_default()] == p["installed"]))
                    })
                    .map(|(_, value)| value.clone())
                });
                match fresh {
                    Some(value) if request.args["refresh"] != true => output.send_value(&value),
                    _ => {
                        let (output, cache) = (output.clone(), provider_cache.clone());
                        std::thread::spawn(move || {
                            let value = serde_json::json!({ "id": 0, "group": "ai-models", "providers": models::fetch(&providers) });
                            if let Ok(mut slot) = cache.lock() {
                                *slot = Some((std::time::Instant::now(), value.clone()));
                            }
                            output.send_value(&value);
                        });
                    }
                }
                continue;
            }
            Some("widgets") => {
                let config = configs.current().clone();
                let settings = settings(&config, local);
                let env = move || clock::Env { now: Utc::now(), local: settings.local, h24: settings.h24, month_first: settings.month_first };
                widgets.launcher_open.store(true, Ordering::SeqCst);
                output.send_value(&widgets.payload(&config.widgets, &env()));
                if widgets.stale(&config.widgets) && !widgets.refreshing.swap(true, Ordering::SeqCst) {
                    let (widgets, output) = (widgets.clone(), output.clone());
                    std::thread::spawn(move || {
                        widgets.refresh(&config.widgets);
                        widgets.refreshing.store(false, Ordering::SeqCst);
                        output.send_value(&widgets.payload(&config.widgets, &env()));
                    });
                }
                continue;
            }
            Some("system") => {
                let now_ms = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(0, |d| d.as_millis() as u64);
                system.sample(now_ms, &system::Sources::read());
                output.send_value(&system.payload(now_ms));
                continue;
            }
            Some("widgets-closed") => {
                widgets.launcher_open.store(false, Ordering::SeqCst);
                continue;
            }
            Some("keybindings") => {
                let (output, omarchy_path, config_home) = (output.clone(), omarchy_path.clone(), config_home.clone());
                std::thread::spawn(move || {
                    let mut value = keybinds::fetch(&omarchy_path, &config_home);
                    value["id"] = serde_json::json!(0);
                    value["group"] = serde_json::json!("keybindings");
                    output.send_value(&value);
                });
                continue;
            }
            _ => {}
        }

        latest.store(request.id, Ordering::SeqCst);
        let config = configs.current().clone();
        let settings = settings(&config, local);
        let current_rates = rates.get();
        let now = Utc::now();
        let q = request.q.trim();
        if request.scope.as_deref() == Some("ai") {
            output.send(request.id, "ai", &[config::quick_ai(&config, q)]);
            continue;
        }
        let scoped = request.scope.is_some();

        let mut answers = Vec::new();
        if !scoped && config.features.calculator {
            let clock_env = clock::Env { now, local: settings.local, h24: settings.h24, month_first: settings.month_first };
            let calc_env = calc::Env { rates: current_rates.as_ref(), default_currency: &settings.default_currency };
            if let Some(item) = clock::answer(q, &clock_env).or_else(|| calc::answer(q, &calc_env)) {
                answers.push(item);
            }
        }
        output.send(request.id, "answer", &answers);

        let mut extras: Vec<Item> = config::matches(&config, q, scope(request.scope.as_deref()), now, settings.local)
            .into_iter()
            .take(if scoped || q.is_empty() { usize::MAX } else { CONFIG_RESULTS })
            .map(|(score, mut item)| {
                item.score = score;
                item
            })
            .collect();
        if let Some(error) = &configs.error {
            let path = configs.path().display().to_string();
            extras.insert(
                0,
                Item::new("error", "Tinycast config has an error", error.clone(), Action::Run { command: format!("omarchy-launch-editor {}", shell_quote(&path)) }),
            );
        }
        output.send(request.id, "config", &extras);

        let parsed = if scoped || !config.features.stocks { None } else { market::parse(q) };
        match parsed {
            Some(query) => {
                if query.is_explicit() {
                    output.send(request.id, "market", &[market::pending_item(&query)]);
                } else {
                    output.send(request.id, "market", &[]);
                }
                let (market, latest, output) = (market.clone(), latest.clone(), output.clone());
                let (rates, default_currency, id) = (rates.clone(), settings.default_currency.clone(), request.id);
                std::thread::spawn(move || {
                    std::thread::sleep(MARKET_DEBOUNCE);
                    if latest.load(Ordering::SeqCst) != id {
                        return;
                    }
                    match market.resolve(&query, rates.get().as_ref(), &default_currency) {
                        Ok(item) => output.send(id, "market", &[item]),
                        Err(_) if query.is_explicit() => output.send(id, "market", &[market::missing_item(&query)]),
                        Err(_) => output.send(id, "market", &[]),
                    }
                });
            }
            None => output.send(request.id, "market", &[]),
        }
    }
}

fn shell_quote(value: &str) -> String {
    format!("'{}'", value.replace('\'', "'\\''"))
}

#[cfg(test)]
mod tests {
    #[test]
    fn core_version_matches_the_plugin_manifest() {
        let manifest: serde_json::Value = serde_json::from_str(include_str!("../../manifest.json")).unwrap();
        assert_eq!(manifest["version"], env!("CARGO_PKG_VERSION"));
    }
}
