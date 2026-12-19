<h1 align="center">
  <img src="assets/logo.svg" alt="Tinycast for Omarchy" width="520">
</h1>

<p align="center">
  A Tinycast port for Omarchy. Keyboard-driven and themed by your desktop.
</p>

<p align="center">
  <a href="#features"><strong>Features</strong></a> ·
  <a href="#install"><strong>Install</strong></a> ·
  <a href="#configure"><strong>Configure</strong></a> ·
  <a href="https://tinycast.dev"><strong>The original Tinycast</strong></a>
</p>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/OMARCHY-4.5%2B.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=archlinux" /><img alt="Omarchy 4.5 or later" src="https://shieldcn.dev/badge/OMARCHY-4.5%2B.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=archlinux" /></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/RUST-QML.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=rust&amp;valueColor=FB923C" /><img alt="Rust and QML" src="https://shieldcn.dev/badge/RUST-QML.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=rust&amp;valueColor=EA580C" /></picture>
  <a href="LICENSE"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/LICENSE-MIT.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Scale" /><img alt="License: MIT" src="https://shieldcn.dev/badge/LICENSE-MIT.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Scale" /></picture></a>
</p>

<p align="center">
  <img src="docs/launcher.png" alt="Tinycast for Omarchy command palette">
</p>

An Omarchy shell plugin in QML with a Rust helper. No Electron, no account, no telemetry. It
replaces the Omarchy menu, so `Super+Space`, the bar logo and every `omarchy-menu` shortcut
open it.

This is an unofficial port of [Tinycast](https://tinycast.dev) for macOS, with no shared code
and no affiliation with its author.

## Features

**Natural-language calculator.** Math, units, currency, percentages, time zones and dates:
`100 bucks in reais`, `15% off 80`, `10am pt in london`, `days until christmas`.

<p align="center"><img src="docs/calculator.png" alt="Currency conversion"></p>

**Stocks and crypto.** `$AAPL`, `apple stock`, `0.5 btc in brl`.

<p align="center"><img src="docs/stocks.png" alt="Stock quote"></p>

**Actions.** `Ctrl+K` on any result: favorite or hide items, and reveal, restart, quit or uninstall apps.

<p align="center"><img src="docs/actions.png" alt="Actions panel"></p>

**Quick AI.** `Tab` sends your search to an installed agent CLI (Claude Code, Codex, OpenCode, Pi
or Antigravity) and streams the answer as Markdown. Pick the model and effort, ask follow-ups,
reopen saved chats or continue in the terminal.

<p align="center"><img src="docs/quick-ai.png" alt="Quick AI answer"></p>

**Widgets.** Up to four cards above the empty search, each at its own width: Now Playing with
track controls, AI usage limits, world clocks, battery, CPU, memory and network charts, plus
opt-in hourly weather and stocks. `↑` from the first result selects the row, `←`/`→` moves between
cards, `Enter` acts and `Ctrl+K` moves, resizes or removes the selected card. Pick widgets from
the gallery in Manage Widgets.

**Omarchy menu.** Browse and search every entry, with confirmation before destructive actions.

<p align="center"><img src="docs/omarchy-menu.png" alt="Omarchy menu"></p>

**Settings.** Aliases and hotkeys for any item, existing Omarchy keybindings shown in place,
per-feature switches, AI provider status and favorite models.

<p align="center"><img src="docs/settings.png" alt="Settings window"></p>

Also: app launching with favorites and suggestions, Hyprland window and workspace commands,
clipboard history, emoji search, snippets, quicklinks and custom commands.

## Install

Requires Omarchy 4.5+ and a Rust toolchain (`cargo`):

```sh
omarchy plugin add https://github.com/codemode-studio/tinycast-omarchy --enable
```

The first time it starts, Tinycast builds its helper from `core/` into `~/.cache/tinycast`. That
takes about a minute and downloads the crates in `core/Cargo.lock`; a notification says when it
is ready. Tinycast checks its git origin for a new commit once a day and shows "Update available"
in the corner. Check for Updates, in the menu or the search, names the new commit. Install Update
opens Omarchy's plugin updater, which shows the changes and installs them only if you confirm.

To go back to the stock menu:

```sh
omarchy plugin remove donnes.tinycast
```

If you recorded hotkeys, also delete the `require("hypr.tinycast")` line from
`~/.config/hypr/bindings.lua` and the file `~/.config/hypr/tinycast.lua`.

## Configure

Open **Tinycast Settings** with `Ctrl+,` in the launcher. Settings live in
`~/.config/tinycast/config.toml`.

Recording a hotkey writes `~/.config/hypr/tinycast.lua` and, the first time, adds
`require("hypr.tinycast")` to `~/.config/hypr/bindings.lua`. Tinycast changes no Hyprland file
until then.

Exchange rates come from open.er-api.com (cached locally for 12 hours); stock and crypto quotes
come from Yahoo Finance only when a search asks for them. The Weather and Stocks widgets are off
by default; once placed, they fetch from Open-Meteo and Yahoo Finance while the launcher is open. Quick AI talks to your agent CLIs
directly, and chats are saved in `~/.local/state/tinycast/chats.json`.

## Develop

```sh
cargo test --manifest-path core/Cargo.toml
node --test tests/
scripts/dev-install
```

`scripts/dev-install` copies the checkout over the installed plugin and restarts the shell.

## Feature parity

How this port compares with [Tinycast](https://tinycast.dev)'s feature list.

| Tinycast feature | Status | Notes |
|---|---|---|
| App launching with favorites | ✅ | Favorites on `Ctrl+1`–`9`, suggestions from usage, hide from search |
| Inline calculator | ✅ | Plus units, currency, time zones, dates, stocks and crypto |
| Clipboard history | ✅ | Reads Omarchy's clipboard history |
| AI chat | ✅ | Runs on installed agent CLIs; Markdown answers, saved chats |
| Actions panel | ✅ | `Ctrl+K` |
| Window management | ✅ | Hyprland window and workspace commands |
| Per-app hotkeys | ✅ | Any item, written to Hyprland |
| Quicklinks | ✅ | One `{query}` argument; no import or export |
| Custom commands | ✅ | |
| App uninstaller | ✅ | Uses Omarchy's uninstall flow |
| Settings window | ✅ | |
| Snippets | 🟡 | Launcher only; no expansion while typing in other apps |
| Emoji and symbol search | 🟡 | Emoji only |
| File search | ❌ | |
| Floating notes | ❌ | |
| Calendar and meetings | ❌ | |
| Raycast extensions | ❌ | |
| Raycast settings import | ❌ | |

## License

Tinycast for Omarchy is licensed under the [MIT license](LICENSE). Third-party marks are listed in
[NOTICE.md](NOTICE.md).
