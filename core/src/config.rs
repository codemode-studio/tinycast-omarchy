use crate::net;
use crate::protocol::{Action, Item};
use chrono::{DateTime, Utc};
use chrono_tz::Tz;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;
use std::path::PathBuf;
use std::time::SystemTime;

pub const STARTER: &str = r#"# Tinycast for Omarchy. Changes apply the next time you type.

# Currency that bare amounts ("100 usd") and crypto convert to.
# Defaults to the currency of your time zone, or USD.
# default_currency = "BRL"

# "24h" or "12h". Defaults to your locale.
# clock = "24h"

# Where Tab (Quick AI) sends your query.
# quick_ai_url = "https://claude.ai/new?q={query}"

[[quicklinks]]
name = "Search Google"
keyword = "g"
url = "https://www.google.com/search?q={query}"

[[quicklinks]]
name = "Search GitHub"
keyword = "gh"
url = "https://github.com/search?q={query}&type=repositories"

[[quicklinks]]
name = "Search YouTube"
keyword = "yt"
url = "https://www.youtube.com/results?search_query={query}"

[[quicklinks]]
name = "Arch Wiki"
keyword = "aw"
url = "https://wiki.archlinux.org/index.php?search={query}"

[[quicklinks]]
name = "AUR Packages"
keyword = "aur"
url = "https://aur.archlinux.org/packages?K={query}"

# Snippets paste their text into the window you came from.
# {date}, {time} and {datetime} are filled in when you use one.
[[snippets]]
name = "Today's Date"
keyword = ";date"
text = "{date}"

# Commands run with bash.
[[commands]]
name = "Restart Omarchy Shell"
run = "omarchy restart shell"
"#;

fn yes() -> bool {
    true
}

fn is_true(value: &bool) -> bool {
    *value
}

#[derive(Serialize, Deserialize, Default, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Config {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub hotkey: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub default_currency: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub clock: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub quick_ai_url: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub quick_ai_provider: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub quick_ai_model: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub quick_ai_effort: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub search_engine: Option<String>,
    #[serde(default)]
    pub features: Features,
    #[serde(default)]
    pub widgets: Widgets,
    #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
    pub providers: BTreeMap<String, ProviderSettings>,
    #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
    pub items: BTreeMap<String, ItemSettings>,
    #[serde(default)]
    pub quicklinks: Vec<Quicklink>,
    #[serde(default)]
    pub snippets: Vec<Snippet>,
    #[serde(default)]
    pub commands: Vec<Command>,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Features {
    #[serde(default = "yes")]
    pub calculator: bool,
    #[serde(default = "yes")]
    pub stocks: bool,
    #[serde(default = "yes")]
    pub quicklinks: bool,
    #[serde(default = "yes")]
    pub snippets: bool,
    #[serde(default = "yes")]
    pub commands: bool,
    #[serde(default = "yes")]
    pub clipboard: bool,
    #[serde(default = "yes")]
    pub emoji: bool,
    #[serde(default = "yes")]
    pub window_management: bool,
    #[serde(default = "yes")]
    pub workspaces: bool,
    #[serde(default = "yes")]
    pub omarchy: bool,
    #[serde(default = "yes")]
    pub confirm_destructive: bool,
}

impl Default for Features {
    fn default() -> Self {
        Features {
            calculator: true,
            stocks: true,
            quicklinks: true,
            snippets: true,
            commands: true,
            clipboard: true,
            emoji: true,
            window_management: true,
            workspaces: true,
            omarchy: true,
            confirm_destructive: true,
        }
    }
}

pub const WIDGETS: &[&str] = &["now-playing", "ai-usage", "battery", "clocks", "weather", "stocks", "cpu", "memory", "network"];
pub const MAX_WIDGETS: usize = 4;
pub const ROW_SPAN: u8 = 12;
pub const SPANS: &[u8] = &[3, 4, 6, 8, 9, 12];
const DEFAULT_SPAN: u8 = 4;

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Slot {
    pub id: String,
    #[serde(default = "default_span")]
    pub span: u8,
}

fn default_span() -> u8 {
    DEFAULT_SPAN
}

#[derive(Deserialize)]
#[serde(untagged)]
enum StoredSlot {
    Placed(Slot),
    Stacked(Vec<String>),
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Widgets {
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub hidden: bool,
    #[serde(default = "default_slots", deserialize_with = "slots_or_stacks")]
    pub slots: Vec<Slot>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub clocks: Vec<String>,
    #[serde(default = "default_stocks")]
    pub stocks: Vec<String>,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub location: String,
}

fn default_slots() -> Vec<Slot> {
    ["now-playing", "ai-usage", "clocks"].into_iter().map(|id| Slot { id: id.into(), span: DEFAULT_SPAN }).collect()
}

fn slots_or_stacks<'de, D: serde::Deserializer<'de>>(deserializer: D) -> Result<Vec<Slot>, D::Error> {
    let stored = Vec::<StoredSlot>::deserialize(deserializer)?;
    if stored.iter().all(|slot| matches!(slot, StoredSlot::Placed(_))) {
        return Ok(stored.into_iter().filter_map(|slot| if let StoredSlot::Placed(slot) = slot { Some(slot) } else { None }).collect());
    }
    let ids: Vec<String> = stored
        .into_iter()
        .flat_map(|slot| match slot {
            StoredSlot::Placed(slot) => vec![slot.id],
            StoredSlot::Stacked(ids) => ids,
        })
        .take(MAX_WIDGETS)
        .collect();
    let span = SPANS.iter().rev().copied().find(|span| *span as usize * ids.len() <= ROW_SPAN as usize).unwrap_or(SPANS[0]);
    Ok(ids.into_iter().map(|id| Slot { id, span }).collect())
}

fn default_stocks() -> Vec<String> {
    vec!["AAPL".into(), "MSFT".into()]
}

impl Default for Widgets {
    fn default() -> Self {
        Widgets { hidden: false, slots: default_slots(), clocks: Vec::new(), stocks: default_stocks(), location: String::new() }
    }
}

impl Widgets {
    pub fn placed(&self, id: &str) -> bool {
        !self.hidden && self.slots.iter().any(|slot| slot.id == id)
    }
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(deny_unknown_fields)]
pub struct ProviderSettings {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub enabled: Option<bool>,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub binary_path: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub launch_args: String,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub favorites: Vec<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub hidden: Vec<String>,
}

impl ProviderSettings {
    pub fn binary<'a>(&'a self, default: &'a str) -> &'a str {
        if self.binary_path.trim().is_empty() { default } else { self.binary_path.trim() }
    }

    pub fn extra_args(&self) -> Vec<String> {
        self.launch_args.split_whitespace().map(str::to_string).collect()
    }
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct ItemSettings {
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub name: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub alias: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub hotkey: String,
    #[serde(default = "yes", skip_serializing_if = "is_true")]
    pub enabled: bool,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Quicklink {
    pub name: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub keyword: String,
    pub url: String,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Snippet {
    pub name: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub keyword: String,
    pub text: String,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Command {
    pub name: String,
    pub run: String,
}

const SAVED_HEADER: &str = "# Tinycast for Omarchy. Tinycast Settings rewrites this file; hand edits are kept but comments are not.\n\n";

pub struct ConfigStore {
    path: PathBuf,
    modified: Option<SystemTime>,
    config: Config,
    pub error: Option<String>,
}

impl ConfigStore {
    pub fn new(path: PathBuf) -> Self {
        if !path.exists() {
            if let Some(dir) = path.parent() {
                let _ = std::fs::create_dir_all(dir);
            }
            let _ = std::fs::write(&path, STARTER);
        }
        let mut store = ConfigStore { path, modified: None, config: Config::default(), error: None };
        store.reload_if_changed();
        store
    }

    pub fn path(&self) -> &PathBuf {
        &self.path
    }

    pub fn current(&mut self) -> &Config {
        self.reload_if_changed();
        &self.config
    }

    pub fn save(&mut self, config: Config) -> Result<(), String> {
        validate(&config)?;
        let body = toml::to_string_pretty(&config).map_err(|e| e.to_string())?;
        let temporary = self.path.with_extension("toml.tmp");
        std::fs::write(&temporary, format!("{SAVED_HEADER}{body}")).map_err(|e| e.to_string())?;
        std::fs::rename(&temporary, &self.path).map_err(|e| e.to_string())?;
        self.config = config;
        self.error = None;
        self.modified = std::fs::metadata(&self.path).and_then(|m| m.modified()).ok();
        Ok(())
    }

    fn reload_if_changed(&mut self) {
        let modified = std::fs::metadata(&self.path).and_then(|m| m.modified()).ok();
        if modified == self.modified {
            return;
        }
        self.modified = modified;
        match std::fs::read_to_string(&self.path).map_err(|e| e.to_string()).and_then(|raw| toml::from_str::<Config>(&raw).map_err(|e| e.to_string())) {
            Ok(config) => {
                self.config = config;
                self.error = None;
            }
            Err(error) => self.error = Some(error.lines().next().unwrap_or("invalid config").to_string()),
        }
    }
}

pub fn validate(config: &Config) -> Result<(), String> {
    let hotkeys = config.hotkey.iter().chain(config.items.values().map(|item| &item.hotkey)).filter(|h| !h.is_empty());
    let mut seen = std::collections::HashSet::new();
    for hotkey in hotkeys {
        if !crate::hotkeys::is_valid(hotkey) {
            return Err(format!("“{hotkey}” is not a hotkey Hyprland understands"));
        }
        if !seen.insert(hotkey.to_uppercase()) {
            return Err(format!("{hotkey} is assigned twice"));
        }
    }
    if config.items.keys().any(|key| key.chars().any(char::is_control)) {
        return Err("item keys cannot contain control characters".into());
    }
    for link in &config.quicklinks {
        if link.name.trim().is_empty() || link.url.trim().is_empty() {
            return Err("every quicklink needs a name and a URL".into());
        }
    }
    for snippet in &config.snippets {
        if snippet.name.trim().is_empty() {
            return Err("every snippet needs a name".into());
        }
    }
    for command in &config.commands {
        if command.name.trim().is_empty() || command.run.trim().is_empty() {
            return Err("every command needs a name and something to run".into());
        }
    }
    let slots = &config.widgets.slots;
    if slots.len() > MAX_WIDGETS {
        return Err(format!("the launcher shows at most {MAX_WIDGETS} widgets"));
    }
    for (index, slot) in slots.iter().enumerate() {
        if !WIDGETS.contains(&slot.id.as_str()) {
            return Err(format!("“{}” is not a widget", slot.id));
        }
        if slots[..index].iter().any(|earlier| earlier.id == slot.id) {
            return Err(format!("“{}” is placed twice", slot.id));
        }
        if !SPANS.contains(&slot.span) {
            return Err(format!("“{}” has a width Tinycast doesn't offer", slot.id));
        }
    }
    Ok(())
}

fn score(query: &str, name: &str, keyword: &str) -> Option<u32> {
    let q = query.to_lowercase();
    let n = name.to_lowercase();
    let k = keyword.to_lowercase();
    if q.is_empty() {
        return Some(1);
    }
    if !k.is_empty() && k == q {
        return Some(950);
    }
    if n == q {
        return Some(900);
    }
    if n.starts_with(&q) {
        return Some(800);
    }
    if !k.is_empty() && k.starts_with(&q) {
        return Some(750);
    }
    if n.split_whitespace().any(|w| w.starts_with(&q)) {
        return Some(700);
    }
    let acronym: String = n.split_whitespace().filter_map(|w| w.chars().next()).collect();
    if acronym.starts_with(&q) && q.len() > 1 {
        return Some(650);
    }
    if n.contains(&q) {
        return Some(500);
    }
    None
}

pub fn quick_ai(config: &Config, query: &str) -> Item {
    let template = config.quick_ai_url.as_deref().unwrap_or("https://claude.ai/new?q={query}");
    let url = template.replace("{query}", &net::encode(query.trim()));
    Item::new("ai", "Quick AI", query.trim().to_string(), Action::Open { url })
}

pub fn expand(text: &str, now: DateTime<Utc>, local: Tz) -> String {
    let local_now = now.with_timezone(&local);
    text.replace("{datetime}", &local_now.format("%Y-%m-%d %H:%M").to_string())
        .replace("{date}", &local_now.format("%Y-%m-%d").to_string())
        .replace("{time}", &local_now.format("%H:%M").to_string())
}

pub enum Scope {
    All,
    Quicklinks,
    Snippets,
    Commands,
}

pub fn matches(config: &Config, query: &str, scope: Scope, now: DateTime<Utc>, local: Tz) -> Vec<(u32, Item)> {
    let query = query.trim();
    let mut out = Vec::new();

    if config.features.quicklinks && matches!(scope, Scope::All | Scope::Quicklinks) {
        for link in &config.quicklinks {
            let takes_query = link.url.contains("{query}");
            let argument = (!link.keyword.is_empty() && takes_query)
                .then(|| query.strip_prefix(&link.keyword).and_then(|rest| rest.strip_prefix(' ')))
                .flatten()
                .filter(|rest| !rest.trim().is_empty());
            if let Some(argument) = argument {
                let url = link.url.replace("{query}", &net::encode(argument.trim()));
                out.push((1000, Item::new("quicklink", link.name.clone(), argument.trim().to_string(), Action::Open { url: url.clone() }).with_alt(Action::Copy { text: url })));
                continue;
            }
            if let Some(s) = score(query, &link.name, &link.keyword) {
                let url = link.url.replace("{query}", "");
                let hint = if takes_query && !link.keyword.is_empty() { format!("{} <query>", link.keyword) } else { short_url(&link.url) };
                out.push((s, Item::new("quicklink", link.name.clone(), hint, Action::Open { url: url.clone() }).with_alt(Action::Copy { text: url })));
            }
        }
    }

    if config.features.snippets && matches!(scope, Scope::All | Scope::Snippets) {
        for snippet in &config.snippets {
            if let Some(s) = score(query, &snippet.name, &snippet.keyword) {
                let text = expand(&snippet.text, now, local);
                let preview: String = text.lines().next().unwrap_or("").chars().take(80).collect();
                out.push((
                    s,
                    Item::new("snippet", snippet.name.clone(), preview, Action::Paste { text: text.clone() })
                        .with_alt(Action::Copy { text }),
                ));
            }
        }
    }

    if config.features.commands && matches!(scope, Scope::All | Scope::Commands) {
        for command in &config.commands {
            if let Some(s) = score(query, &command.name, "") {
                out.push((s, Item::new("command", command.name.clone(), command.run.clone(), Action::Run { command: command.run.clone() })));
            }
        }
    }

    out.sort_by(|a, b| b.0.cmp(&a.0));
    out
}

fn short_url(url: &str) -> String {
    url.trim_start_matches("https://").trim_start_matches("http://").split('/').next().unwrap_or(url).to_string()
}

#[cfg(test)]
mod tests {
    use super::*;
    use chrono::TimeZone;

    fn config() -> Config {
        toml::from_str(STARTER).expect("starter config parses")
    }

    fn titles(query: &str) -> Vec<(String, String)> {
        let now = Utc.with_ymd_and_hms(2026, 11, 30, 15, 0, 0).unwrap();
        matches(&config(), query, Scope::All, now, "America/Sao_Paulo".parse().unwrap())
            .into_iter()
            .map(|(_, item)| (item.title, item.subtitle))
            .collect()
    }

    #[test]
    fn quicklink_keyword_takes_the_rest_as_query() {
        let now = Utc.with_ymd_and_hms(2026, 11, 30, 15, 0, 0).unwrap();
        let found = matches(&config(), "gh tinycast omarchy", Scope::All, now, chrono_tz::UTC);
        assert_eq!(found[0].1.action, Action::Open { url: "https://github.com/search?q=tinycast%20omarchy&type=repositories".into() });
    }

    #[test]
    fn names_match_by_prefix_word_and_acronym() {
        assert_eq!(titles("arch")[0].0, "Arch Wiki");
        assert_eq!(titles("wiki")[0].0, "Arch Wiki");
        assert_eq!(titles("ros")[0].0, "Restart Omarchy Shell");
        assert!(titles("zzz").is_empty());
    }

    #[test]
    fn empty_query_lists_everything_for_favorites_and_suggestions() {
        assert_eq!(titles("").len(), 7);
    }

    #[test]
    fn quick_ai_fills_the_configured_url() {
        let item = quick_ai(&config(), "what is rust?");
        assert_eq!(item.action, Action::Open { url: "https://claude.ai/new?q=what%20is%20rust%3F".into() });
    }

    #[test]
    fn saved_config_round_trips_through_toml() {
        let mut config = config();
        config.hotkey = Some("SUPER + SPACE".into());
        config.features.stocks = false;
        config.items.insert(
            "app:chromium".into(),
            ItemSettings { name: "Chromium".into(), alias: "ch".into(), hotkey: "SUPER + ALT + C".into(), enabled: true },
        );
        config.items.insert("window:center".into(), ItemSettings { name: String::new(), alias: String::new(), hotkey: String::new(), enabled: false });
        let dir = std::env::temp_dir().join(format!("tinycast-test-{}", std::process::id()));
        let _ = std::fs::create_dir_all(&dir);
        let mut store = ConfigStore::new(dir.join("config.toml"));
        store.save(config.clone()).expect("saves");
        let raw = std::fs::read_to_string(dir.join("config.toml")).unwrap();
        assert!(raw.starts_with("# Tinycast for Omarchy."));
        assert_eq!(toml::from_str::<Config>(&raw).unwrap(), config);
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn provider_model_preferences_round_trip() {
        let raw = r#"
[providers.codex]
favorites = ["gpt-6.2-astra", "gpt-6.2-sol"]
hidden = ["gpt-5.6-luna"]
"#;
        let config: Config = toml::from_str(raw).expect("parses");
        let codex = &config.providers["codex"];
        assert_eq!(codex.favorites, vec!["gpt-6.2-astra", "gpt-6.2-sol"]);
        assert_eq!(codex.binary("codex"), "codex");
        let back: Config = toml::from_str(&toml::to_string(&config).unwrap()).unwrap();
        assert_eq!(back, config);
    }

    #[test]
    fn rejects_bad_and_duplicate_hotkeys() {
        let mut config = Config::default();
        config.items.insert("a".into(), ItemSettings { name: String::new(), alias: String::new(), hotkey: "SUPER + ALT + C".into(), enabled: true });
        assert!(validate(&config).is_ok());
        config.hotkey = Some("SUPER + ALT + C".into());
        assert!(validate(&config).unwrap_err().contains("twice"));
        config.hotkey = Some("SUPER + ".into());
        assert!(validate(&config).is_err());
    }

    #[test]
    fn widgets_default_to_local_ones_and_reject_unknown_ids() {
        let config = config();
        assert!(config.widgets.placed("now-playing"));
        assert!(!config.widgets.placed("weather") && !config.widgets.placed("stocks"));
        let mut bad = config.clone();
        bad.widgets.slots[0].id = "radar".into();
        assert!(validate(&bad).unwrap_err().contains("radar"));
    }

    #[test]
    fn stacked_widget_slots_from_older_releases_become_one_row() {
        let raw = r#"
[widgets]
slots = [
    ["now-playing"],
    ["ai-usage"],
    [
    "clocks",
    "battery",
],
]
"#;
        let config: Config = toml::from_str(raw).expect("old stacked slots still load");
        let placed: Vec<(&str, u8)> = config.widgets.slots.iter().map(|slot| (slot.id.as_str(), slot.span)).collect();
        assert_eq!(placed, [("now-playing", 3), ("ai-usage", 3), ("clocks", 3), ("battery", 3)]);
        assert!(validate(&config).is_ok());
        let back: Config = toml::from_str(&toml::to_string_pretty(&config).unwrap()).unwrap();
        assert_eq!(back.widgets, config.widgets);
    }

    #[test]
    fn disabled_features_return_nothing() {
        let mut config = config();
        config.features.quicklinks = false;
        let now = Utc.with_ymd_and_hms(2026, 11, 30, 15, 0, 0).unwrap();
        assert!(matches(&config, "gh omarchy", Scope::All, now, chrono_tz::UTC).iter().all(|(_, item)| item.kind != "quicklink"));
    }

    #[test]
    fn snippets_expand_placeholders() {
        assert_eq!(titles(";date")[0], ("Today's Date".into(), "2026-11-30".into()));
    }
}
