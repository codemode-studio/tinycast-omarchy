const assert = require("node:assert/strict")
const test = require("node:test")
const R = require("../Results.js")

const now = Date.UTC(2026, 10, 30)
const apps = [
  { id: "chromium", name: "Chromium" },
  { id: "files", name: "Files" },
  { id: "foot", name: "Foot", running: true },
]
const config = [
  { kind: "command", title: "Restart Omarchy Shell", subtitle: "omarchy restart shell", score: 1, action: { type: "run", command: "x" } },
]
const titles = (rows) => rows.map((r) => r.title)

test("an answer card comes first, then results, then the web fallback", () => {
  const rows = R.buildRoot({
    query: "f",
    answers: [{ kind: "calc", title: "4", input: "2+2", action: { type: "copy", text: "4" } }],
    apps,
    nowMs: now,
  })
  assert.equal(rows[0].type, "answer")
  assert.equal(rows[1].title, "Results")
  assert.equal(rows.at(-1).action.url, "https://www.google.com/search?q=f")
})

test("empty query lists favorites, suggestions, applications and commands", () => {
  const usage = R.recordUse({}, "window:maximize", now)
  const rows = R.buildRoot({ query: "", apps, config, usage, favorites: ["app:foot"], nowMs: now })
  const headers = rows.filter((r) => r.type === "header").map((r) => r.title)
  assert.deepEqual(headers, ["Favorites", "Suggestions", "Applications", "Commands"])
  assert.deepEqual(titles(rows.slice(0, 4)), ["Favorites", "Foot", "Suggestions", "Maximize"])
  assert.equal(rows[1].shortcut, "Ctrl 1")
  assert.ok(!titles(rows.slice(5)).includes("Foot"), "a favorite is not listed twice")
  const custom = rows.find((r) => r.title === "Restart Omarchy Shell")
  assert.equal(custom.label, "Custom Command")
})

test("items disabled in settings disappear from every list", () => {
  const items = { "app:files": { enabled: false } }
  const rows = R.buildRoot({ query: "", apps, items, nowMs: now })
  assert.ok(!titles(rows).includes("Files"))
  const searched = R.buildRoot({ query: "fi", apps, items, nowMs: now })
  assert.ok(!titles(searched).includes("Files"))
})

test("an alias puts its item first", () => {
  const rows = R.buildRoot({ query: "br", apps, items: { "app:chromium": { alias: "br" } }, nowMs: now })
  assert.equal(rows[0].title, "Chromium")
})

test("a recorded hotkey shows as keycaps", () => {
  const rows = R.buildRoot({ query: "chrom", apps, items: { "app:chromium": { hotkey: "SUPER + ALT + C" } }, nowMs: now })
  assert.equal(rows.find((r) => r.title === "Chromium").shortcut, "Super Alt C")
})

test("feature switches remove whole groups", () => {
  const on = R.buildRoot({ query: "workspace 3", apps: [], nowMs: now })
  assert.equal(on[0].title, "Switch to Workspace 3")
  const off = R.buildRoot({ query: "workspace 3", apps: [], features: { workspaces: false }, nowMs: now })
  assert.ok(!titles(off).some((t) => t.includes("Workspace 3")))
  const noClipboard = R.buildRoot({ query: "clip", apps: [], features: { clipboard: false }, nowMs: now })
  assert.ok(!titles(noClipboard).includes("Clipboard History"))
})

test("omarchy tools match multi-word queries in any order", () => {
  const omarchy = [
    { kind: "omarchy", id: "trigger.reminder.set", title: "Reminder › Set one", subtitle: "Omarchy › Trigger", label: "Omarchy", glyph: "R", action: { type: "run", command: "omarchy-reminder -i" } },
    { kind: "omarchy", id: "trigger.capture.screenrecord", title: "Capture › Screenrecord", subtitle: "Omarchy › Trigger", label: "Omarchy Menu", action: { type: "run", command: "x" } },
  ]
  assert.equal(R.buildRoot({ query: "set rem", apps: [], omarchy, nowMs: now })[0].title, "Reminder › Set one")
  const record = R.buildRoot({ query: "record", apps: [], omarchy, nowMs: now })[0]
  assert.deepEqual([record.title, record.key, record.label], ["Capture › Screenrecord", "omarchy:trigger.capture.screenrecord", "Omarchy Menu"])
})

test("hotkeys find any item in the catalog by key", () => {
  assert.equal(R.findItem({ apps }, "workspace:focus-4").title, "Switch to Workspace 4")
  assert.equal(R.findItem({ apps }, "app:foot").title, "Foot")
  assert.equal(R.findItem({ apps }, "missing"), null)
})

test("window commands match by name", () => {
  const rows = R.buildRoot({ query: "max", apps: [], nowMs: now })
  assert.equal(rows[0].title, "Maximize")
  assert.equal(rows[0].label, "Window Command")
  assert.deepEqual(rows[0].action, { type: "hypr", expr: 'hl.dsp.window.fullscreen({ mode = "maximized" })' })
  assert.ok(!titles(rows).includes("Almost Maximize"))
})

test("a quicklink keyword hit outranks apps", () => {
  const rows = R.buildRoot({
    query: "gh omarchy",
    apps,
    config: [{ kind: "quicklink", title: "Search GitHub", subtitle: "omarchy", score: 1000, action: { type: "open", url: "x" } }],
    nowMs: now,
  })
  assert.equal(rows[0].title, "Search GitHub")
})

test("a built-in command named by the query beats an app that only matched on keywords", () => {
  const rows = R.buildRoot({ query: "clip", apps: [{ id: "omacut", name: "Omacut" }], nowMs: now })
  assert.deepEqual(titles(rows.slice(0, 2)), ["Clipboard History", "Omacut"])
})

test("usage decays with a two-week half-life", () => {
  const usage = { "app:a": { count: 4, last: now - 14 * 86400000 } }
  assert.equal(R.frecency(usage, "app:a", now), 2)
})

test("a running app offers restart, quit, force quit and uninstall", () => {
  const foot = R.buildRoot({ query: "foot", apps, nowMs: now }).find((r) => r.title === "Foot")
  const actions = R.actionsFor(foot, { favorites: [], usage: {}, nowMs: now }).filter((a) => a.type !== "separator")
  assert.deepEqual(titles(actions), [
    "Open Application", "Show in Files", "Add to Favorites", "Hide from Search",
    "Restart Application", "Quit Application", "Force Quit Application", "Uninstall Application",
  ])
  assert.ok(actions.at(-1).destructive)
})

test("a stopped app skips the process actions; a used one can reset its ranking", () => {
  const files = R.buildRoot({ query: "files", apps, nowMs: now }).find((r) => r.title === "Files")
  const usage = R.recordUse({}, "app:files", now)
  const actions = titles(R.actionsFor(files, { favorites: ["app:files"], usage, nowMs: now }))
  assert.ok(actions.includes("Remove from Favorites"))
  assert.ok(actions.includes("Reset Ranking"))
  assert.ok(!actions.includes("Quit Application"))
})

test("shortcuts resolve from the selected row's actions", () => {
  const foot = R.buildRoot({ query: "foot", apps, nowMs: now }).find((r) => r.title === "Foot")
  const actions = R.actionsFor(foot, {})
  assert.equal(R.findShortcut(actions, R.comboFor({ ctrl: true, shift: true, key: "Q" })).title, "Quit Application")
  assert.equal(R.findShortcut(actions, R.comboFor({ ctrl: true, alt: true, shift: true, key: "Q" })).title, "Force Quit Application")
  assert.equal(R.findShortcut(actions, R.comboFor({ ctrl: true, key: "↵" })).title, "Show in Files")
  assert.equal(R.findShortcut(actions, "↵").title, "Open Application")
  assert.equal(R.findShortcut([{ title: "Change Model", keys: [] }], "↵"), null)
})

test("the action filter drops separators and non-matching actions", () => {
  const foot = R.buildRoot({ query: "foot", apps, nowMs: now }).find((r) => r.title === "Foot")
  assert.deepEqual(titles(R.filterActions(R.actionsFor(foot, {}), "quit")), ["Quit Application", "Force Quit Application"])
})

test("clipboard rows filter text and keep their history index", () => {
  const rows = R.clipboardRows([{ type: "text", text: "hello world" }, { type: "text", text: "other" }], "wor")
  assert.equal(rows.length, 1)
  assert.equal(rows[0].historyIndex, 0)
})

test("existing Omarchy bindings are matched to the items that run the same thing", () => {
  const data = {
    defaults: { browser: "helium", terminal: "com.mitchellh.ghostty" },
    binds: [
      { keys: ["SUPER + ALT + F"], dispatcher: "lua", arg: 'hl.dsp.window.fullscreen({ mode = "maximized" })' },
      { keys: ["SUPER + 3"], dispatcher: "lua", arg: "o.workspaces.focus(3)" },
      { keys: ["PRINT", "SUPER + SHIFT + S"], dispatcher: "exec", arg: "omarchy-capture-screenshot" },
      { keys: ["SUPER + RETURN"], dispatcher: "exec", arg: "omarchy-launch-terminal" },
      { keys: ["SUPER + SHIFT + B"], dispatcher: "exec", arg: "omarchy-launch-browser" },
      { keys: ["SUPER + SHIFT + F"], dispatcher: "exec", arg: "omarchy-launch-nautilus" },
      { keys: ["SUPER + SHIFT + O"], dispatcher: "exec", arg: "omarchy-launch-or-focus '^obsidian$' 'uwsm-app -- obsidian'" },
      { keys: ["SUPER + SHIFT + D"], dispatcher: "exec", arg: "omarchy-launch-tui 'omarchy-launch-docker-tui'" },
      { keys: ["SUPER + SHIFT + ALT + G"], dispatcher: "exec", arg: "omarchy-launch-or-focus-webapp 'WhatsApp' 'https://web.whatsapp.com/'" },
      { keys: ["SUPER + SHIFT + N"], dispatcher: "exec", arg: "omarchy-launch-editor" },
    ],
  }
  const apps = [
    { id: "helium", name: "Helium", exec: "helium %U" },
    { id: "com.mitchellh.ghostty", name: "Ghostty", exec: "ghostty" },
    { id: "org.gnome.Nautilus", name: "Files", exec: "nautilus --new-window %U" },
    { id: "obsidian", name: "Obsidian", exec: "/usr/bin/obsidian %U" },
    { id: "Docker", name: "Docker", exec: "xdg-terminal-exec --app-id=TUI.tile -e omarchy-launch-docker-tui" },
    { id: "WhatsApp", name: "WhatsApp", exec: "omarchy-launch-webapp https://web.whatsapp.com/" },
    { id: "chatgpt", name: "ChatGPT", exec: "omarchy-launch-webapp https://chatgpt.com" },
    { id: "org.gnome.TextEditor", name: "Text Editor", exec: "gnome-text-editor %U" },
  ]
  data.binds.push(
    { keys: ["SUPER + ESCAPE"], dispatcher: "lua", arg: 'hl.dsp.global("omarchy:menu.system")' },
    { keys: ["SUPER + CTRL + R"], dispatcher: "lua", arg: 'hl.dsp.global("omarchy:menu.reminder-set")' },
    { keys: ["SUPER + SHIFT + R"], dispatcher: "exec", arg: "omarchy-capture-screenrecording --stop-recording || omarchy-menu toggle trigger.capture.screenrecord" },
  )
  const omarchy = [
    { kind: "omarchy", id: "trigger.capture.screenshot", title: "Capture › Screenshot", action: { type: "run", command: "omarchy-capture-screenshot" } },
    { kind: "omarchy", id: "system", title: "System", aliases: ["power-menu"], action: { type: "run", command: "omarchy-menu toggle 'system'" } },
    { kind: "omarchy", id: "trigger.reminder.set", title: "Reminder › Set one", aliases: ["reminder-set"], action: { type: "run", command: "omarchy-reminder -i" } },
    { kind: "omarchy", id: "trigger.capture.screenrecord", title: "Capture › Screenrecord", action: { type: "run", command: "omarchy-menu toggle 'trigger.capture.screenrecord'" } },
  ]
  const rows = R.catalog({ apps, omarchy })
  const keys = (key) => R.bindingsFor(rows.find((r) => r.key === key), data)
  assert.deepEqual(keys("window:maximize"), ["SUPER + ALT + F"])
  assert.deepEqual(keys("workspace:focus-3"), ["SUPER + 3"])
  assert.deepEqual(keys("omarchy:trigger.capture.screenshot"), ["PRINT", "SUPER + SHIFT + S"])
  assert.deepEqual(keys("omarchy:system"), ["SUPER + ESCAPE"])
  assert.deepEqual(keys("omarchy:trigger.reminder.set"), ["SUPER + CTRL + R"])
  assert.deepEqual(keys("omarchy:trigger.capture.screenrecord"), ["SUPER + SHIFT + R"])
  assert.deepEqual(keys("app:com.mitchellh.ghostty"), ["SUPER + RETURN"])
  assert.deepEqual(keys("app:helium"), ["SUPER + SHIFT + B"])
  assert.deepEqual(keys("app:org.gnome.Nautilus"), ["SUPER + SHIFT + F"])
  assert.deepEqual(keys("app:obsidian"), ["SUPER + SHIFT + O"])
  assert.deepEqual(keys("app:Docker"), ["SUPER + SHIFT + D"])
  assert.deepEqual(keys("app:WhatsApp"), ["SUPER + SHIFT + ALT + G"])
  assert.deepEqual(keys("app:chatgpt"), [])
  assert.deepEqual(keys("app:org.gnome.TextEditor"), [])
  assert.deepEqual(keys("window:center"), [])
})

test("bookmarked models come first in their order and hidden ones drop out", () => {
  const models = [{ id: "a", label: "A" }, { id: "b", label: "B" }, { id: "c", label: "C" }, { id: "d", label: "D" }]
  const prefs = { favorites: ["c", "a"], hidden: ["d"] }
  const ordered = R.orderedModels(models, prefs)
  assert.deepEqual(ordered.favorites.map((m) => m.id), ["c", "a"])
  assert.deepEqual(ordered.shown.map((m) => m.id), ["b"])
  assert.deepEqual(ordered.hidden.map((m) => m.id), ["d"])
})

test("starring, hiding and reordering keep favorites and hidden consistent", () => {
  assert.deepEqual(R.toggledFavorite({ favorites: ["a"], hidden: ["b"] }, "b"), { favorites: ["a", "b"], hidden: [] })
  assert.deepEqual(R.toggledFavorite({ favorites: ["a", "b"] }, "a"), { favorites: ["b"], hidden: [] })
  assert.deepEqual(R.toggledShown({ favorites: ["a"], hidden: [] }, "a"), { favorites: [], hidden: ["a"] })
  assert.deepEqual(R.toggledShown({ hidden: ["a"] }, "a"), { favorites: [], hidden: [] })
  assert.deepEqual(R.movedFavorite({ favorites: ["a", "b", "c"] }, "c", -1), ["a", "c", "b"])
  assert.deepEqual(R.movedFavorite({ favorites: ["a", "b"] }, "a", -1), ["a", "b"])
})

test("commands you use often don't show up for queries they don't match", () => {
  const usage = R.recordUse(R.recordUse({}, "builtin:ai", now), "window:maximize", now)
  const rows = R.buildRoot({ query: "clipbo", apps: [], usage, nowMs: now })
  assert.ok(!titles(rows).includes("Ask AI"))
  assert.ok(!titles(rows).includes("Maximize"))
})

test("Omarchy's own clipboard and emoji entries give way to the built-in commands", () => {
  const omarchy = [
    { kind: "omarchy", id: "trigger.clipboard-history", title: "Clipboard History", action: { type: "run", command: "x" } },
    { kind: "omarchy", id: "trigger.emoji", title: "Emoji", action: { type: "run", command: "y" } },
    { kind: "omarchy", id: "trigger.share.clipboard", title: "Share › Clipboard", action: { type: "run", command: "z" } },
  ]
  const clip = R.buildRoot({ query: "clipbo", apps: [], omarchy, nowMs: now })
  assert.equal(clip.filter((r) => r.title === "Clipboard History").length, 1)
  assert.ok(titles(clip).includes("Share › Clipboard"))
  const emoji = R.buildRoot({ query: "emoj", apps: [], omarchy, nowMs: now })
  assert.deepEqual(titles(emoji).filter((t) => /emoji/i.test(t)), ["Search Emoji"])
})

const menu = [
  { kind: "omarchy", id: "trigger", name: "Trigger", title: "Trigger", action: { type: "run", command: "omarchy-menu toggle 'trigger'" } },
  { kind: "omarchy", id: "trigger.capture", name: "Capture", title: "Capture", aliases: ["capture"], action: { type: "run", command: "omarchy-menu toggle 'trigger.capture'" } },
  { kind: "omarchy", id: "trigger.capture.screenshot", name: "Screenshot", title: "Capture › Screenshot", subtitle: "Omarchy › Trigger", action: { type: "run", command: "omarchy-capture-screenshot" } },
  { kind: "omarchy", id: "system", name: "System", title: "System", action: { type: "run", command: "omarchy-menu toggle 'system'" } },
  { kind: "omarchy", id: "system.shutdown", name: "Shutdown", title: "Shutdown", confirm: true, action: { type: "run", command: "omarchy-system shutdown" } },
  { kind: "omarchy", id: "appearance.font", name: "Font", title: "Font", native: true, action: { type: "run", command: "omarchy-menu toggle 'appearance.font'" } },
  { kind: "omarchy", id: "apps", name: "Apps", title: "Apps", native: true, action: { type: "run", command: "x" } },
]

test("the Omarchy menu browses one level at a time and drills into submenus", () => {
  const top = R.omarchyRows(menu, "", "")
  assert.deepEqual(top.map((r) => r.title), ["Trigger", "System", "Apps"])
  assert.deepEqual(top[0].action, { type: "omarchy-open", route: "trigger" })
  const capture = R.omarchyRows(menu, "trigger.capture", "")
  assert.deepEqual(capture.map((r) => [r.title, r.action.type]), [["Screenshot", "run"]])
  assert.equal(R.omarchyBreadcrumb(menu, "trigger.capture"), "Omarchy › Trigger › Capture")
})

test("searching inside a submenu covers everything below it", () => {
  assert.deepEqual(R.omarchyRows(menu, "trigger", "shot").map((r) => r.title), ["Capture › Screenshot"])
  assert.deepEqual(R.omarchyRows(menu, "trigger", "shutdown"), [])
})

test("routes resolve by id or alias, and special menus get the right action", () => {
  assert.equal(R.resolveOmarchyRoute(menu, "capture").id, "trigger.capture")
  assert.equal(R.resolveOmarchyRoute(menu, "root"), null)
  const rows = R.omarchyRows(menu, "", "")
  assert.deepEqual(rows.find((r) => r.title === "Apps").action, { type: "view", view: "root" })
  assert.deepEqual(R.omarchyRows(menu, "appearance", "")[0].action, { type: "omarchy-native", route: "appearance.font" })
  assert.equal(R.omarchyRows(menu, "system", "")[0].confirm, true)
})

test("saved chats keep the newest first and are searchable by anything said in them", () => {
  const first = { id: "1", title: "Rust lifetimes", provider: "claude", messages: [{ role: "user", text: "Explain lifetimes" }, { role: "assistant", text: "A borrow checker concept" }] }
  const second = { id: "2", title: "Dinner", provider: "codex", messages: [{ role: "user", text: "Pasta ideas" }] }
  let chats = R.savedChats(R.savedChats([], first), second)
  assert.deepEqual(chats.map((c) => c.id), ["2", "1"])
  chats = R.savedChats(chats, { ...first, title: "Rust lifetimes", messages: first.messages.concat([{ role: "user", text: "more" }]) })
  assert.deepEqual(chats.map((c) => c.id), ["1", "2"])
  const rows = R.chatRows(chats, "borrow", { claude: "Claude Code" })
  assert.deepEqual(rows.map((r) => [r.title, r.label, r.action.id]), [["Rust lifetimes", "Claude Code", "1"]])
  assert.deepEqual(R.actionsFor(rows[0], {}).filter((a) => a.title).map((a) => a.title), ["Open Chat", "Delete Chat"])
  assert.equal(R.chatTitle("  a long question\nwith more lines"), "a long question")
})

test("the widget strip leads the empty launcher and stays out of searches", () => {
  const empty = R.buildRoot({ query: "", apps, config, widgets: true, nowMs: now })
  assert.equal(empty[0].type, "widgets")
  const searched = R.buildRoot({ query: "f", apps, config, widgets: true, nowMs: now })
  assert.ok(searched.every((r) => r.type !== "widgets"))
})

test("the widget row skips widgets with nothing to show and disappears when hidden", () => {
  const widgets = { slots: [{ id: "now-playing", span: 4 }, { id: "cpu", span: 6 }, { id: "battery", span: 3 }] }
  assert.deepEqual(R.visibleWidgets(widgets, { cpu: true, battery: true }).map((s) => s.id), ["cpu", "battery"])
  assert.deepEqual(R.visibleWidgets({ ...widgets, hidden: true }, { cpu: true, battery: true }), [])
})

test("placing, moving and resizing widgets stays within four widgets and the offered widths", () => {
  let slots = []
  for (const id of ["weather", "cpu", "memory", "network", "clocks"]) slots = R.placeWidget(slots, id)
  assert.deepEqual(slots.map((s) => s.id), ["weather", "cpu", "memory", "network"])
  assert.equal(R.placeWidget(R.removeWidget(slots, "cpu"), "weather").length, 3)
  assert.deepEqual(R.moveWidget(slots, "memory", -1).map((s) => s.id), ["weather", "memory", "cpu", "network"])
  assert.deepEqual(R.moveWidget(slots, "weather", -1).map((s) => s.id), ["weather", "cpu", "memory", "network"])
  assert.equal(R.resizeWidget(slots, "cpu", 1)[1].span, 6)
  const narrowest = R.resizeWidget(R.resizeWidget(slots, "cpu", -1), "cpu", -1)
  assert.equal(narrowest[1].span, 3)
})

test("widget actions offer only the moves and widths that exist", () => {
  const first = R.widgetActions("cpu", { index: 0, count: 3, span: 4 })
  const titles = first.filter((a) => a.title).map((a) => a.title)
  assert.deepEqual(titles, ["Open Activity", "Manage Widgets", "Move Right", "Shrink to 25%", "Grow to 50%", "Remove Widget"])
  const widest = R.widgetActions("memory", { index: 2, count: 3, span: 12 }).map((a) => a.title)
  assert.ok(widest.includes("Move Left") && !widest.includes("Move Right") && !widest.some((t) => /^Grow/.test(t)))
  assert.equal(R.findShortcut(first, R.comboFor({ ctrl: true, key: "+" })).run.op, "resize")
})

test("weather pages through the next hours from the keyboard", () => {
  const actions = R.widgetActions("weather", { pages: 4, index: 0, count: 1, span: 4 })
  assert.equal(actions[0].title, "Next Hour")
  assert.equal(R.findShortcut(actions, R.comboFor({ ctrl: true, shift: true, key: "↑" })).run.step, -1)
  assert.equal(R.widgetActions("weather", { pages: 1, index: 0, count: 1, span: 4 })[0].title, "Manage Widgets")
})

test("Now Playing follows the playing player and ignores playerctld's proxy", () => {
  const paused = { dbusName: "org.mpris.MediaPlayer2.mpv", trackTitle: "Intro", isPlaying: false }
  const proxy = { dbusName: "org.mpris.MediaPlayer2.playerctld", trackTitle: "Song", isPlaying: true }
  const spotify = { dbusName: "org.mpris.MediaPlayer2.spotify", trackTitle: "Song", isPlaying: true }
  assert.equal(R.pickPlayer([paused, proxy, spotify]), spotify)
  assert.equal(R.pickPlayer([proxy, paused]), paused)
})

test("Shift+arrows skip tracks from the Now Playing widget", () => {
  const actions = R.widgetActions("now-playing", { playing: true })
  assert.equal(actions[0].title, "Pause")
  assert.equal(R.findShortcut(actions, R.comboFor({ shift: true, key: "→" })).run.op, "next")
  assert.equal(R.findShortcut(actions, R.comboFor({ shift: true, key: "←" })).run.op, "previous")
})
