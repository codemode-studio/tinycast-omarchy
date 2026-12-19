var DAY_MS = 24 * 60 * 60 * 1000
var HALF_LIFE_DAYS = 14
var APP_LIMIT = 8
var SUGGESTION_LIMIT = 5
var FAVORITE_SHORTCUTS = 9

var GLYPHS = {
  calc: "󰃬",
  currency: "󰄔",
  time: "󰅐",
  date: "󰃭",
  stock: "󰄪",
  quicklink: "󰌹",
  snippet: "󰧭",
  command: "󰆍",
  clipboard: "󰅇",
  emoji: "󰇵",
  config: "󰢻",
  web: "󰖟",
  error: "󰀦",
  image: "󰋩",
  app: "󰘔",
  folder: "󰉖",
  star: "󰓒",
  unstar: "󱕛",
  reset: "󰦛",
  hide: "󰛑",
  unhide: "󰛐",
  restart: "󰜉",
  quit: "󰐥",
  forceQuit: "󰅚",
  trash: "󰩺",
  copy: "󰆏",
  open: "󰏌",
  paste: "󰆒",
  run: "󰐊",
  ai: "󱙺",
  update: "󰇚",
  changelog: "󰋚",
  about: "󰋽",
  widgets: "󰕮"
}

var TYPE_LABELS = {
  app: "Application",
  builtin: "Command",
  window: "Window Command",
  workspace: "Workspace Command",
  omarchy: "Omarchy",
  command: "Custom Command",
  quicklink: "Quicklink",
  snippet: "Snippet",
  web: "Search",
  error: "Config"
}

var BUILTINS = [
  { id: "clipboard", title: "Clipboard History", glyph: GLYPHS.clipboard, action: { type: "view", view: "clipboard" } },
  { id: "emoji", title: "Search Emoji", glyph: GLYPHS.emoji, action: { type: "view", view: "emoji" } },
  { id: "snippets", title: "Snippets", glyph: GLYPHS.snippet, action: { type: "view", view: "scoped", scope: "snippets" } },
  { id: "quicklinks", title: "Quicklinks", glyph: GLYPHS.quicklink, action: { type: "view", view: "scoped", scope: "quicklinks" } },
  { id: "ai", title: "Ask AI", glyph: GLYPHS.ai, action: { type: "ai-open" } },
  { id: "chats", title: "Chat History", glyph: "󰭹", action: { type: "view", view: "chats" } },
  { id: "omarchy", title: "Omarchy Menu", glyph: "󰍜", action: { type: "omarchy-open", route: "" } },
  { id: "config", title: "Tinycast Settings", glyph: GLYPHS.config, action: { type: "config" } },
  { id: "widgets", title: "Manage Widgets", glyph: GLYPHS.widgets, action: { type: "config", page: "widgets" } },
  { id: "update", title: "Check for Updates", glyph: GLYPHS.update, action: { type: "update" } }
]

function hypr(expr) { return { type: "hypr", expr: expr } }
function later(command) { return { type: "later", command: command } }
function windowOp(op) { return { type: "window", op: op } }

var WINDOW_COMMANDS = [
  { id: "maximize", title: "Maximize", glyph: "󰖯", action: hypr('hl.dsp.window.fullscreen({ mode = "maximized" })') },
  { id: "reasonable-size", title: "Reasonable Size", glyph: "󰨤", action: windowOp("reasonable-size") },
  { id: "center", title: "Center", glyph: "󰘞", action: windowOp("center") },
  { id: "left-half", title: "Left Half", glyph: "󱂪", action: windowOp("left-half") },
  { id: "right-half", title: "Right Half", glyph: "󱂫", action: windowOp("right-half") },
  { id: "top-half", title: "Top Half", glyph: "󱔓", action: windowOp("top-half") },
  { id: "bottom-half", title: "Bottom Half", glyph: "󱂩", action: windowOp("bottom-half") },
  { id: "fullscreen", title: "Toggle Fullscreen", glyph: "󰊓", action: hypr('hl.dsp.window.fullscreen({ mode = "fullscreen" })') },
  { id: "tiled-fullscreen", title: "Toggle Tiled Fullscreen", glyph: "󰊓", action: later("omarchy-hyprland-window-tiled-fullscreen-toggle") },
  { id: "toggle-floating", title: "Toggle Floating", glyph: "󰹗", action: hypr('hl.dsp.window.float({ action = "toggle" })') },
  { id: "pop-out", title: "Pop Out Window", glyph: "󰶭", action: later("omarchy-hyprland-window-pop") },
  { id: "minimize", title: "Minimize to Dock", glyph: "󰖰", action: later("omarchy-hyprland-window-minimize") },
  { id: "close", title: "Close Window", glyph: "󰅘", action: hypr("hl.dsp.window.close()") },
  { id: "pseudo", title: "Pseudo Tile", glyph: "󱒎", action: hypr("hl.dsp.window.pseudo()") },
  { id: "toggle-split", title: "Toggle Split", glyph: "󰤼", action: hypr('hl.dsp.layout("togglesplit")') },
  { id: "toggle-group", title: "Toggle Window Group", glyph: "󰋃", action: hypr("hl.dsp.group.toggle()") },
  { id: "swap-left", title: "Swap Window Left", glyph: "󰜳", action: hypr('hl.dsp.window.swap({ direction = "l" })') },
  { id: "swap-right", title: "Swap Window Right", glyph: "󰜶", action: hypr('hl.dsp.window.swap({ direction = "r" })') },
  { id: "swap-up", title: "Swap Window Up", glyph: "󰜹", action: hypr('hl.dsp.window.swap({ direction = "u" })') },
  { id: "swap-down", title: "Swap Window Down", glyph: "󰜰", action: hypr('hl.dsp.window.swap({ direction = "d" })') },
  { id: "next-display", title: "Move to Next Display", glyph: "󱒃", action: windowOp("next-display") },
  { id: "left-monitor", title: "Move Window to Left Monitor", glyph: "󰍹", action: hypr('o.workspaces.move_window_to_monitor("l")') },
  { id: "right-monitor", title: "Move Window to Right Monitor", glyph: "󰍹", action: hypr('o.workspaces.move_window_to_monitor("r")') },
  { id: "to-scratchpad", title: "Move Window to Scratchpad", glyph: "󰄠", action: hypr('hl.dsp.window.move({ workspace = "special:scratchpad", follow = false })') },
  { id: "transparency", title: "Toggle Window Transparency", glyph: "󰗌", action: later("omarchy hyprland window transparency toggle") },
  { id: "gaps", title: "Toggle Window Gaps", glyph: "󰢤", action: later("omarchy hyprland window gaps toggle") },
  { id: "save-width", title: "Save Window Width", glyph: "󰠘", action: later("omarchy-hyprland-window-width save") },
  { id: "restore-width", title: "Restore Window Width", glyph: "󰁯", action: later("omarchy-hyprland-window-width restore") }
]

var WORKSPACE_COMMANDS = (function() {
  var out = []
  for (var n = 1; n <= 10; n++) {
    out.push({ id: "focus-" + n, title: "Switch to Workspace " + n, glyph: "󱇙", action: hypr("o.workspaces.focus(" + n + ")") })
  }
  for (var m = 1; m <= 10; m++) {
    out.push({ id: "move-" + m, title: "Move Window to Workspace " + m, glyph: "󰳠", action: hypr("o.workspaces.move_window(" + m + ")") })
  }
  for (var k = 1; k <= 10; k++) {
    out.push({ id: "send-" + k, title: "Send Window to Workspace " + k, glyph: "󰳠", action: hypr("o.workspaces.move_window(" + k + ", false)") })
  }
  return out.concat([
    { id: "next", title: "Next Workspace", glyph: "󰳠", action: hypr('hl.dsp.focus({ workspace = "m+1" })') },
    { id: "previous", title: "Previous Workspace", glyph: "󰳞", action: hypr('hl.dsp.focus({ workspace = "m-1" })') },
    { id: "former", title: "Former Workspace", glyph: "󰋚", action: hypr('hl.dsp.focus({ workspace = "previous_per_monitor" })') },
    { id: "scratchpad", title: "Toggle Scratchpad", glyph: "󰄠", action: hypr('hl.dsp.workspace.toggle_special("scratchpad")') },
    { id: "quake", title: "Toggle Quake Console", glyph: "󰞷", action: hypr('hl.dsp.workspace.toggle_special("qconsole")') },
    { id: "layout-next", title: "Cycle Workspace Layout", glyph: "󱒇", action: later("omarchy-hyprland-workspace-layout-toggle") },
    { id: "layout-back", title: "Cycle Workspace Layout Back", glyph: "󱒇", action: later("omarchy-hyprland-workspace-layout-toggle back") },
    { id: "default-dwindle", title: "Default Layout: Dwindle", glyph: "󰨝", action: later("omarchy hyprland workspace layout default dwindle") },
    { id: "default-scrolling", title: "Default Layout: Scrolling", glyph: "󰨝", action: later("omarchy hyprland workspace layout default scrolling") },
    { id: "default-floating", title: "Default Layout: Floating", glyph: "󰨝", action: later("omarchy hyprland workspace layout default floating") },
    { id: "to-left-monitor", title: "Move Workspace to Left Monitor", glyph: "󰍹", action: hypr('o.workspaces.move_to_monitor("l")') },
    { id: "to-right-monitor", title: "Move Workspace to Right Monitor", glyph: "󰍹", action: hypr('o.workspaces.move_to_monitor("r")') },
    { id: "next-monitor", title: "Focus Next Monitor", glyph: "󰍹", action: hypr('hl.dsp.focus({ monitor = "+1" })') },
    { id: "previous-monitor", title: "Focus Previous Monitor", glyph: "󰍹", action: hypr('hl.dsp.focus({ monitor = "-1" })') }
  ])
})()

function frecency(usage, key, nowMs) {
  var entry = usage ? usage[key] : null
  if (!entry || !entry.count) return 0
  var ageDays = Math.max(0, (nowMs - Number(entry.last || 0)) / DAY_MS)
  return Number(entry.count) * Math.pow(0.5, ageDays / HALF_LIFE_DAYS)
}

function recordUse(usage, key, nowMs) {
  var next = {}
  for (var k in usage) next[k] = usage[k]
  next[key] = { count: frecency(usage, key, nowMs) + 1, last: nowMs }
  return next
}

function withoutKey(map, key) {
  var next = {}
  for (var k in map) if (k !== key) next[k] = map[k]
  return next
}

function toggled(list, key) {
  var values = (list || []).slice()
  var index = values.indexOf(key)
  if (index >= 0) values.splice(index, 1)
  else values.push(key)
  return values
}

function matchScore(query, title) {
  var q = String(query || "").toLowerCase().trim()
  var t = String(title || "").toLowerCase()
  if (!q) return 1
  if (t === q) return 900
  if (t.indexOf(q) === 0) return 800
  var words = t.split(/\s+/)
  for (var i = 0; i < words.length; i++) if (words[i].indexOf(q) === 0) return 700
  var acronym = words.map(function(w) { return w.charAt(0) }).join("")
  if (q.length > 1 && acronym.indexOf(q) === 0) return 650
  if (q.length >= 3 && t.indexOf(q) >= 0) return 500
  var terms = q.split(/\s+/)
  if (terms.length > 1 && terms.every(function(term) {
    return words.some(function(w) { return w.indexOf(term) === 0 || (term.length >= 3 && w.indexOf(term) >= 0) })
  })) return 600
  return -1
}

function row(fields) {
  var out = {
    type: "row", key: "", kind: "", title: "", subtitle: "", icon: "", glyph: "", label: "",
    input: "", inputCaption: "", trend: "", running: false, shortcut: "", action: null, alt: null
  }
  for (var k in fields) out[k] = fields[k]
  return out
}

function appRow(app) {
  return row({
    key: "app:" + app.id,
    kind: "app",
    title: app.name,
    subtitle: app.subtitle || "",
    icon: app.icon || "",
    glyph: GLYPHS.app,
    label: TYPE_LABELS.app,
    running: !!app.running,
    app: app,
    action: { type: "launch", id: app.id, name: app.name },
    alt: { type: "app", op: "reveal", id: app.id }
  })
}

var WINDOW_ROWS = WINDOW_COMMANDS.map(windowRow)
var WORKSPACE_ROWS = WORKSPACE_COMMANDS.map(workspaceRow)

function builtinRow(command) {
  return row({
    key: "builtin:" + command.id,
    kind: "builtin",
    title: command.title,
    glyph: command.glyph,
    label: TYPE_LABELS.builtin,
    action: command.action
  })
}

function windowRow(command) {
  return row({ key: "window:" + command.id, kind: "window", title: command.title, glyph: command.glyph, label: TYPE_LABELS.window, action: command.action })
}

function workspaceRow(command) {
  return row({ key: "workspace:" + command.id, kind: "workspace", title: command.title, glyph: command.glyph, label: TYPE_LABELS.workspace, action: command.action })
}

function coreRow(item) {
  var kind = String(item.kind || "")
  return row({
    key: kind + ":" + (item.id || item.title),
    kind: kind,
    title: String(item.title || ""),
    subtitle: String(item.subtitle || ""),
    glyph: item.glyph || GLYPHS[kind] || GLYPHS.command,
    label: item.label || TYPE_LABELS[kind] || "",
    action: item.action || null,
    alt: item.alt_action || null,
    id: String(item.id || ""),
    aliases: item.aliases || []
  })
}

function answerRow(item) {
  var out = coreRow(item)
  out.type = "answer"
  out.key = "answer:" + out.kind + ":" + out.title + ":" + (item.input || "")
  out.input = String(item.input || "")
  out.inputCaption = String(item.input_caption || "")
  out.trend = String(item.trend || "")
  out.label = ""
  return out
}

function header(title) {
  return { type: "header", key: "header:" + title, title: title }
}

function webRow(query, engine) {
  var template = engine || "https://www.google.com/search?q={query}"
  return row({
    key: "web",
    kind: "web",
    title: "Search the web for “" + query + "”",
    glyph: GLYPHS.web,
    label: TYPE_LABELS.web,
    action: { type: "open", url: template.split("{query}").join(encodeURIComponent(query)) },
    alt: { type: "copy", text: query }
  })
}

var BUILTIN_EQUIVALENTS = ["omarchy:trigger.clipboard-history", "omarchy:trigger.emoji"]

var FAVORITABLE = ["app", "builtin", "window", "workspace", "omarchy", "command", "quicklink", "snippet"]

var BUILTIN_FEATURES = { clipboard: "clipboard", emoji: "emoji", snippets: "snippets", quicklinks: "quicklinks", omarchy: "omarchy" }

function featureOn(features, name) {
  return !features || features[name] !== false
}

function allowed(r, features) {
  if (BUILTIN_EQUIVALENTS.indexOf(r.key) >= 0) return false
  if (r.kind === "window") return featureOn(features, "window_management")
  if (r.kind === "workspace") return featureOn(features, "workspaces")
  if (r.kind === "omarchy") return featureOn(features, "omarchy")
  if (r.kind === "builtin") {
    var feature = BUILTIN_FEATURES[r.key.slice("builtin:".length)]
    return !feature || featureOn(features, feature)
  }
  return true
}

function itemSettings(input, key) {
  return (input.items && input.items[key]) || {}
}

function isEnabled(input, r) {
  return itemSettings(input, r.key).enabled !== false && allowed(r, input.features)
}

function hotkeyCaps(hotkey) {
  return String(hotkey || "").split(" + ").map(function(part) {
    return part.length > 1 ? part.charAt(0) + part.slice(1).toLowerCase() : part
  }).join(" ")
}

function isFavoritable(r) {
  return !!r && FAVORITABLE.indexOf(r.kind) >= 0
}

function catalog(input) {
  var rows = (input.apps || []).map(appRow)
  BUILTINS.forEach(function(c) { rows.push(builtinRow(c)) })
  rows = rows.concat(WINDOW_ROWS, WORKSPACE_ROWS, omarchySearchRows(input.omarchy))
  ;(input.config || []).forEach(function(item) {
    if (item.kind !== "error") rows.push(coreRow(item))
  })
  return rows
}

function findItem(input, key) {
  var rows = catalog(input)
  for (var i = 0; i < rows.length; i++) if (rows[i].key === key) return rows[i]
  return null
}

function favoriteRows(input) {
  var byKey = {}
  catalog(input).forEach(function(r) { byKey[r.key] = r })
  return (input.favorites || []).map(function(key) { return byKey[key] }).filter(function(r) { return !!r && isEnabled(input, r) })
}

function markShortcuts(rows, favorites, input) {
  rows.forEach(function(r) {
    if (r.type !== "row") return
    var index = favorites.indexOf(r.key)
    if (index >= 0 && index < FAVORITE_SHORTCUTS) r.shortcut = "Ctrl " + (index + 1)
    else if (itemSettings(input, r.key).hotkey) r.shortcut = hotkeyCaps(itemSettings(input, r.key).hotkey)
    else r.shortcut = ""
  })
}

function buildRoot(input) {
  var query = String(input.query || "").trim()
  var nowMs = input.nowMs || Date.now()
  var usage = input.usage || {}
  var favorites = input.favorites || []
  var visible = function(r) { return isEnabled(input, r) }
  var rows = []

  var answers = (input.answers || []).concat(input.market || [])
  answers.forEach(function(item) { rows.push(answerRow(item)) })
  var config = input.config || []

  if (!query) {
    var everything = catalog(input).filter(visible)
    var favored = favoriteRows(input).filter(visible)
    if (favored.length > 0) {
      rows.push(header("Favorites"))
      favored.forEach(function(r) { rows.push(r) })
    }
    var suggestions = everything
      .filter(function(r) { return favorites.indexOf(r.key) < 0 && frecency(usage, r.key, nowMs) > 0 })
      .sort(function(a, b) { return frecency(usage, b.key, nowMs) - frecency(usage, a.key, nowMs) })
      .slice(0, SUGGESTION_LIMIT)
    if (suggestions.length > 0) {
      rows.push(header("Suggestions"))
      suggestions.forEach(function(r) { rows.push(r) })
    }
    var listed = favorites.concat(suggestions.map(function(r) { return r.key }))
    var rest = everything.filter(function(r) { return listed.indexOf(r.key) < 0 })
    var apps = rest.filter(function(r) { return r.kind === "app" })
    var commands = rest.filter(function(r) { return ["builtin", "command", "quicklink", "snippet"].indexOf(r.kind) >= 0 })
    if (apps.length > 0) {
      rows.push(header("Applications"))
      apps.forEach(function(r) { rows.push(r) })
    }
    if (commands.length > 0) {
      rows.push(header("Commands"))
      commands.forEach(function(r) { rows.push(r) })
    }
    if (input.widgets) rows.unshift({ type: "widgets", key: "widgets", title: "Widgets" })
    config.filter(function(item) { return item.kind === "error" }).forEach(function(item) { rows.unshift(coreRow(item)) })
    markShortcuts(rows, favorites, input)
    return rows
  }

  var lowered = query.toLowerCase()
  var aliasKeys = Object.keys(input.items || {}).filter(function(key) {
    var alias = String(input.items[key].alias || "").toLowerCase()
    return alias && (alias === lowered || alias.indexOf(lowered) === 0)
  })
  var aliased = aliasKeys.length === 0 ? [] : catalog(input).filter(function(r) { return aliasKeys.indexOf(r.key) >= 0 && visible(r) })

  var direct = config.filter(function(item) { return item.score >= 900 || item.kind === "error" })
  var weakConfig = config.filter(function(item) { return !(item.score >= 900 || item.kind === "error") })

  var apps = rankApps(input.apps || [], query, usage, nowMs, APP_LIMIT)
  var named = apps.filter(function(app) { return matchScore(query, app.name) >= 700 })
  var unnamed = apps.filter(function(app) { return matchScore(query, app.name) < 700 })
  var commandRows = BUILTINS.map(builtinRow)
    .concat(WINDOW_ROWS, WORKSPACE_ROWS, omarchySearchRows(input.omarchy))
    .map(function(r) { return { row: r, score: matchScore(query, r.title) } })
    .filter(function(entry) { return entry.score >= 0 })
    .map(function(entry) { return { row: entry.row, score: entry.score + Math.min(50, frecency(usage, entry.row.key, nowMs) * 5) } })
    .sort(function(a, b) { return b.score - a.score })
  var strong = commandRows.filter(function(entry) { return entry.score >= 700 })
  var weak = commandRows.filter(function(entry) { return entry.score < 700 })

  var results = aliased.concat(direct.map(coreRow))
  named.forEach(function(app) { results.push(appRow(app)) })
  strong.forEach(function(entry) { results.push(entry.row) })
  unnamed.forEach(function(app) { results.push(appRow(app)) })
  weak.forEach(function(entry) { results.push(entry.row) })
  weakConfig.forEach(function(item) { results.push(coreRow(item)) })
  var seen = {}
  results = results.filter(function(r) {
    if (seen[r.key] || !visible(r)) return false
    seen[r.key] = true
    return true
  })

  if (results.length > 0 && answers.length > 0) rows.push(header("Results"))
  results.forEach(function(r) { rows.push(r) })
  rows.push(header("Fallback"))
  rows.push(webRow(query, input.searchEngine))
  markShortcuts(rows, favorites, input)
  return rows
}

function rankApps(apps, query, usage, nowMs, limit) {
  var q = String(query || "").toLowerCase().trim()
  var ranked = apps.slice(0, Math.max(limit * 3, 20)).map(function(app, index) {
    var boost = 0
    if (!q || String(app.name).toLowerCase().indexOf(q) === 0) boost = frecency(usage, "app:" + app.id, nowMs)
    return { app: app, index: index, boost: boost }
  })
  ranked.sort(function(a, b) {
    if (b.boost !== a.boost) return b.boost - a.boost
    return a.index - b.index
  })
  return ranked.slice(0, limit).map(function(r) { return r.app })
}

function buildScoped(config) {
  return (config || []).filter(function(item) { return item.kind !== "error" }).map(coreRow)
}

function clipboardRows(history, query) {
  var q = String(query || "").toLowerCase().trim()
  var rows = []
  for (var i = 0; i < history.length; i++) {
    var entry = history[i]
    if (!entry) continue
    var base = {
      key: "clip:" + i,
      kind: "clipboard",
      historyIndex: i,
      action: { type: "clipboard", mode: "paste" },
      alt: { type: "clipboard", mode: "copy" }
    }
    if (entry.type === "image") {
      if (q && "image".indexOf(q) !== 0) continue
      rows.push(row(Object.assign(base, {
        title: "Image", subtitle: String(entry.capturedAt || ""), glyph: GLYPHS.image,
        entryType: "image", path: String(entry.path || ""), mime: String(entry.mime || "image/png"), preview: ""
      })))
      continue
    }
    var text = String(entry.text || "")
    if (q && text.toLowerCase().indexOf(q) < 0) continue
    var firstLine = text.replace(/^\s+/, "").split("\n")[0]
    rows.push(row(Object.assign(base, {
      title: firstLine.length > 120 ? firstLine.slice(0, 120) + "…" : firstLine,
      glyph: GLYPHS.clipboard, entryType: "text", path: "", mime: "",
      preview: text.length > 4000 ? text.slice(0, 4000) + "…" : text
    })))
  }
  return rows
}

function emojiMatches(emojis, query, limit) {
  var q = String(query || "").toLowerCase().trim()
  var out = []
  for (var i = 0; i < emojis.length && out.length < limit; i++) {
    var item = emojis[i]
    if (!item || !item.e) continue
    if (!q || String(item.k || "").toLowerCase().indexOf(q) >= 0) out.push(item)
  }
  return out
}

function primaryTitle(r) {
  if (!r || !r.action) return ""
  switch (r.action.type) {
  case "launch": return "Open Application"
  case "view": return "Open Command"
  case "config": return "Open Settings"
  case "chat-open": return "Open Chat"
  case "window": case "hypr": return r.kind === "workspace" ? "Run Workspace Command" : "Run Window Command"
  case "later": return r.kind === "window" ? "Run Window Command" : "Run Command"
  case "run": case "update": return "Run Command"
  case "copy": return r.type === "answer" ? "Copy Answer" : "Copy"
  case "paste": return r.kind === "snippet" ? "Paste Snippet" : "Paste"
  case "clipboard": return "Paste to Active App"
  case "emoji": return "Paste Emoji"
  case "open": return r.kind === "quicklink" ? "Open Quicklink" : (r.kind === "web" ? "Search the Web" : "Open")
  }
  return "Open"
}

function altTitle(r) {
  if (!r || !r.alt) return ""
  switch (r.alt.type) {
  case "app": return "Show in Files"
  case "copy": return r.kind === "quicklink" ? "Copy URL" : (r.kind === "web" ? "Copy Query" : "Copy to Clipboard")
  case "paste": return "Paste to Active App"
  case "open": return r.kind === "stock" ? "Open in Yahoo Finance" : "Open"
  case "clipboard": return "Copy to Clipboard"
  case "emoji": return "Copy Emoji"
  }
  return "Secondary Action"
}

function glyphFor(action) {
  switch (action.type) {
  case "copy": case "clipboard": return GLYPHS.copy
  case "paste": return GLYPHS.paste
  case "open": return GLYPHS.open
  case "app": return GLYPHS.folder
  case "launch": return GLYPHS.app
  }
  return GLYPHS.run
}

function actionsFor(r, context) {
  if (!r || r.type === "header") return []
  var ctx = context || {}
  var out = []
  if (r.action) out.push({ title: primaryTitle(r), glyph: glyphFor(r.action), keys: ["↵"], run: r.action })
  if (r.alt) out.push({ title: altTitle(r), glyph: glyphFor(r.alt), keys: ["Ctrl", "↵"], run: r.alt })
  if (r.kind === "chat") {
    out.push({ type: "separator" })
    out.push({ title: "Delete Chat", glyph: "󰩺", keys: ["Ctrl", "D"], destructive: true, run: { type: "chat-delete", id: r.action.id } })
  }
  if (r.kind === "clipboard" && r.entryType === "text") {
    out.push({ title: "Open in Editor", glyph: GLYPHS.open, keys: ["Ctrl", "O"], run: { type: "clipboard-open", historyIndex: r.historyIndex } })
  }

  if (isFavoritable(r)) {
    var favorite = (ctx.favorites || []).indexOf(r.key) >= 0
    out.push({ type: "separator" })
    out.push({
      title: favorite ? "Remove from Favorites" : "Add to Favorites",
      glyph: favorite ? GLYPHS.unstar : GLYPHS.star,
      keys: ["Ctrl", "Shift", "F"],
      run: { type: "favorite", key: r.key }
    })
    if (frecency(ctx.usage || {}, r.key, ctx.nowMs || Date.now()) > 0) {
      out.push({ title: "Reset Ranking", glyph: GLYPHS.reset, keys: [], run: { type: "reset-ranking", key: r.key } })
    }
    out.push({ title: "Hide from Search", glyph: GLYPHS.hide, keys: ["Ctrl", "Shift", "H"], run: { type: "hide", key: r.key } })
  }

  if (r.kind === "app") {
    if (r.running) {
      out.push({ type: "separator" })
      out.push({ title: "Restart Application", glyph: GLYPHS.restart, keys: ["Ctrl", "R"], run: { type: "app", op: "restart", id: r.app.id } })
      out.push({ title: "Quit Application", glyph: GLYPHS.quit, keys: ["Ctrl", "Shift", "Q"], run: { type: "app", op: "quit", id: r.app.id } })
      out.push({ title: "Force Quit Application", glyph: GLYPHS.forceQuit, keys: ["Ctrl", "Alt", "Shift", "Q"], run: { type: "app", op: "force-quit", id: r.app.id } })
    }
    out.push({ type: "separator" })
    out.push({ title: "Uninstall Application", glyph: GLYPHS.trash, keys: [], destructive: true, run: { type: "uninstall", id: r.app.id, name: r.app.name } })
  }
  return out
}

var WIDGET_SPANS = [3, 4, 6, 8, 9, 12]
var MAX_WIDGETS = 4

function visibleWidgets(widgets, available) {
  if (!widgets || widgets.hidden) return []
  return (widgets.slots || []).filter(function(slot) { return !!available[slot.id] })
}

function spanLabel(span) {
  return Math.round(span / 12 * 100) + "%"
}

function nextSpan(span, step) {
  var index = WIDGET_SPANS.indexOf(span)
  if (index < 0) index = WIDGET_SPANS.indexOf(4)
  return WIDGET_SPANS[index + step] || 0
}

function placeWidget(slots, id) {
  var current = slots || []
  if (current.length >= MAX_WIDGETS || current.some(function(slot) { return slot.id === id })) return current
  return current.concat([{ id: id, span: 4 }])
}

function removeWidget(slots, id) {
  return (slots || []).filter(function(slot) { return slot.id !== id })
}

function moveWidget(slots, id, step) {
  var next = (slots || []).slice()
  var from = next.findIndex(function(slot) { return slot.id === id })
  var to = from + step
  if (from < 0 || to < 0 || to >= next.length) return next
  next.splice(to, 0, next.splice(from, 1)[0])
  return next
}

function resizeWidget(slots, id, step) {
  return (slots || []).map(function(slot) {
    var span = slot.id === id ? nextSpan(slot.span, step) : 0
    return span ? { id: slot.id, span: span } : slot
  })
}

function isProxyPlayer(player) {
  return String(player.dbusName || "").toLowerCase().indexOf("playerctld") >= 0
}

function pickPlayer(players) {
  var shown = (players || []).filter(function(p) { return p && !isProxyPlayer(p) && (p.trackTitle || p.trackArtist) })
  return shown.filter(function(p) { return p.isPlaying })[0] || shown[0] || null
}

function widgetActions(id, context) {
  var ctx = context || {}
  var out = []
  if (id === "now-playing") {
    out.push({ title: ctx.playing ? "Pause" : "Play", glyph: ctx.playing ? "󰏤" : "󰐊", keys: ["↵"], run: { type: "media", op: "toggle" } })
    out.push({ title: "Next Track", glyph: "󰒭", keys: ["Shift", "→"], run: { type: "media", op: "next" } })
    out.push({ title: "Previous Track", glyph: "󰒮", keys: ["Shift", "←"], run: { type: "media", op: "previous" } })
  } else if (id === "weather" && ctx.pages > 1) {
    out.push({ title: "Next Hour", glyph: "󰖕", keys: ["↵"], run: { type: "widget-page", step: 1 } })
    out.push({ title: "Previous Page", glyph: "󰅃", keys: ["Ctrl", "Shift", "↑"], run: { type: "widget-page", step: -1 } })
    out.push({ title: "Next Page", glyph: "󰅀", keys: ["Ctrl", "Shift", "↓"], run: { type: "widget-page", step: 1 } })
  } else if (id === "stocks" && ctx.symbol) {
    out.push({ title: "Open in Yahoo Finance", glyph: GLYPHS.open, keys: ["↵"], run: { type: "open", url: "https://finance.yahoo.com/quote/" + encodeURIComponent(ctx.symbol) } })
  } else if (id === "cpu" || id === "memory" || id === "network") {
    out.push({ title: "Open Activity", glyph: "󰓅", keys: ["↵"], run: { type: "run", command: "omarchy-launch-or-focus-tui btop" } })
  }
  if (out.length > 0) out.push({ type: "separator" })
  out.push({ title: "Manage Widgets", glyph: GLYPHS.widgets, keys: out.length > 0 ? [] : ["↵"], run: { type: "config", page: "widgets" } })
  if (ctx.index > 0) out.push({ title: "Move Left", glyph: "󰁍", keys: [], run: { type: "widget-layout", op: "move", step: -1 } })
  if (ctx.index < ctx.count - 1) out.push({ title: "Move Right", glyph: "󰁔", keys: [], run: { type: "widget-layout", op: "move", step: 1 } })
  var narrower = nextSpan(ctx.span, -1)
  var wider = nextSpan(ctx.span, 1)
  if (narrower) out.push({ title: "Shrink to " + spanLabel(narrower), glyph: "󰘕", keys: ["Ctrl", "-"], run: { type: "widget-layout", op: "resize", step: -1 } })
  if (wider) out.push({ title: "Grow to " + spanLabel(wider), glyph: "󰘖", keys: ["Ctrl", "+"], run: { type: "widget-layout", op: "resize", step: 1 } })
  out.push({ title: "Remove Widget", glyph: "󰆴", keys: [], destructive: true, run: { type: "widget-layout", op: "remove" } })
  return out
}

function menuActions(homepage) {
  return [
    { title: "Check for Updates", glyph: GLYPHS.update, keys: [], run: { type: "update" } },
    { title: "Changelog", glyph: GLYPHS.changelog, keys: [], run: { type: "open", url: homepage + "/commits" } },
    { type: "separator" },
    { title: "About Tinycast", glyph: GLYPHS.about, keys: [], run: { type: "open", url: homepage } },
    { title: "Settings", glyph: GLYPHS.config, keys: ["Ctrl", ","], run: { type: "config" } },
    { type: "separator" },
    { title: "Show All Hidden Items", glyph: GLYPHS.unhide, keys: [], run: { type: "unhide-all" } },
    { title: "Reset All Rankings", glyph: GLYPHS.reset, keys: [], run: { type: "reset-all" } }
  ]
}

function filterActions(actions, query) {
  var q = String(query || "").trim()
  if (!q) return actions
  return actions.filter(function(a) { return a.type !== "separator" && matchScore(q, a.title) >= 0 })
}

function comboFor(event) {
  var parts = []
  if (event.ctrl) parts.push("Ctrl")
  if (event.alt) parts.push("Alt")
  if (event.shift) parts.push("Shift")
  parts.push(event.key)
  return parts.join("+")
}

function findShortcut(actions, combo) {
  for (var i = 0; i < actions.length; i++) {
    var a = actions[i]
    if (a.keys && a.keys.length > 0 && a.keys.join("+") === combo) return a
  }
  return null
}

var EXEC_WRAPPERS = ["env", "uwsm-app", "uwsm", "app2unit", "xdg-terminal-exec", "flatpak", "run", "sh", "bash",
  "omarchy-launch-tui", "omarchy-launch-or-focus-tui", "omarchy-launch-webapp", "omarchy-launch-or-focus-webapp"]

function execTokens(text) {
  return String(text || "").split(/[\s'"]+/).filter(function(t) { return t && !/^%[a-zA-Z]$/.test(t) })
}

function basename(path) {
  return String(path).split("/").pop().toLowerCase()
}

function executable(app) {
  var tokens = execTokens(app.exec)
  for (var i = 0; i < tokens.length; i++) {
    var t = tokens[i]
    if (EXEC_WRAPPERS.indexOf(basename(t)) >= 0 || t.charAt(0) === "-" || t.indexOf("=") >= 0) continue
    return basename(t)
  }
  return ""
}

function sameCommand(a, b) {
  return String(a || "").replace(/\s+/g, " ").trim() === String(b || "").replace(/\s+/g, " ").trim()
}

function appBound(app, bind, defaults) {
  if (bind.dispatcher !== "exec") return false
  var arg = String(bind.arg || "")
  var id = String(app.id || "").toLowerCase()
  var urls = arg.match(/https?:\/\/[^\s'"]+/g)
  if (urls) {
    var exec = String(app.exec || "").toLowerCase()
    return urls.some(function(u) { return exec.indexOf(u.toLowerCase().replace(/\/+$/, "")) >= 0 })
  }
  var named = /^omarchy-launch-([a-z0-9]+)$/.exec(arg)
  if (named) {
    var name = named[1]
    if (name === "browser" || name === "terminal") return !!defaults[name] && id === String(defaults[name]).toLowerCase()
    if (name === "editor") return false
    return id.indexOf(name) >= 0 || executable(app).indexOf(name) >= 0
  }
  var bin = executable(app)
  return !!bin && execTokens(arg).map(basename).indexOf(bin) >= 0
}

function menuRoute(bind) {
  var arg = String(bind.arg || "")
  var global = /hl\.dsp\.global\("omarchy:menu\.([^"]+)"\)/.exec(arg)
  if (global) return global[1]
  var toggle = /omarchy-menu toggle '?([A-Za-z0-9._-]+)'?\s*$/.exec(arg)
  return toggle ? toggle[1] : ""
}

function bindingsFor(r, data) {
  if (!r || !data || !Array.isArray(data.binds)) return []
  var action = r.action || {}
  var defaults = data.defaults || {}
  var out = []
  data.binds.forEach(function(bind) {
    var match = false
    var route = r.kind === "omarchy" ? menuRoute(bind) : ""
    if (r.kind === "app" && r.app) match = appBound(r.app, bind, defaults)
    else if (route) match = route === r.id || (r.aliases || []).indexOf(route) >= 0
    else if (action.type === "hypr") match = bind.dispatcher === "lua" && sameCommand(bind.arg, action.expr)
    else if (action.type === "later" || action.type === "run") match = bind.dispatcher === "exec" && sameCommand(bind.arg, action.command)
    if (match) out = out.concat(bind.keys || [])
  })
  return out
}

function orderedModels(models, prefs) {
  var preferences = prefs || {}
  var favorites = preferences.favorites || []
  var hidden = preferences.hidden || []
  var all = (models || []).slice()
  var byId = {}
  all.forEach(function(m) { byId[m.id] = m })
  return {
    all: all,
    favorites: favorites.filter(function(id) { return !!byId[id] }).map(function(id) { return byId[id] }),
    shown: all.filter(function(m) { return favorites.indexOf(m.id) < 0 && hidden.indexOf(m.id) < 0 }),
    hidden: all.filter(function(m) { return hidden.indexOf(m.id) >= 0 && favorites.indexOf(m.id) < 0 })
  }
}

function toggledFavorite(prefs, id) {
  var favorites = (prefs.favorites || []).slice()
  var hidden = (prefs.hidden || []).filter(function(h) { return h !== id })
  var index = favorites.indexOf(id)
  if (index >= 0) favorites.splice(index, 1)
  else favorites.push(id)
  return { favorites: favorites, hidden: hidden }
}

function toggledShown(prefs, id) {
  var hidden = (prefs.hidden || []).slice()
  var favorites = (prefs.favorites || []).filter(function(f) { return f !== id })
  var index = hidden.indexOf(id)
  if (index >= 0) hidden.splice(index, 1)
  else hidden.push(id)
  return { favorites: favorites, hidden: hidden }
}

function movedFavorite(prefs, id, delta) {
  var favorites = (prefs.favorites || []).slice()
  var from = favorites.indexOf(id)
  var to = from + delta
  if (from < 0 || to < 0 || to >= favorites.length) return favorites
  favorites.splice(from, 1)
  favorites.splice(to, 0, id)
  return favorites
}

function omarchyParent(id) {
  var dot = String(id).lastIndexOf(".")
  return dot < 0 ? "" : String(id).slice(0, dot)
}

function omarchyParents(items) {
  var parents = Object.create(null)
  for (var i = 0; i < items.length; i++) parents[omarchyParent(items[i].id)] = true
  return parents
}

function resolveOmarchyRoute(items, input) {
  var route = String(input || "")
  if (!route || route === "root") return null
  for (var i = 0; i < items.length; i++) if (items[i].id === route) return items[i]
  for (var j = 0; j < items.length; j++) if ((items[j].aliases || []).indexOf(route) >= 0) return items[j]
  return null
}

function omarchyAction(item, items) {
  return omarchyActionWith(item, omarchyParents(items))
}

function omarchyActionWith(item, parents) {
  if (item.native) return item.id === "apps" ? { type: "view", view: "root" } : { type: "omarchy-native", route: item.id }
  if (item.target) return { type: "omarchy-open", route: item.target }
  var command = item.action && item.action.command ? item.action.command : ""
  if (parents[item.id] && (!command || command.indexOf("omarchy-menu toggle") === 0)) {
    return { type: "omarchy-open", route: item.id }
  }
  return item.action
}

var omarchySearchCache = { items: null, rows: [] }

function omarchySearchRows(items) {
  var list = items || []
  if (omarchySearchCache.items !== list) {
    var parents = omarchyParents(list)
    omarchySearchCache = { items: list, rows: list.map(function(item) { return omarchyRow(item, parents, false) }) }
  }
  return omarchySearchCache.rows
}

function omarchyRow(item, parents, browsing) {
  var out = coreRow(item)
  var submenu = !!parents[item.id] || !!item.target || !!item.native
  out.action = omarchyActionWith(item, parents)
  out.confirm = !!item.confirm
  out.checked = !!item.checked
  if (browsing) {
    out.title = item.name || item.title
    out.subtitle = ""
    out.label = item.checked ? "✓" : (submenu ? "›" : "")
  }
  return out
}

function omarchyRows(items, route, query) {
  var list = items || []
  var q = String(query || "").trim()
  var parents = omarchyParents(list)
  if (!q) {
    return list.filter(function(item) { return omarchyParent(item.id) === route }).map(function(item) { return omarchyRow(item, parents, true) })
  }
  var prefix = route ? route + "." : ""
  return list
    .filter(function(item) { return !prefix || item.id.indexOf(prefix) === 0 })
    .map(function(item) {
      var score = Math.max(matchScore(q, item.name || ""), matchScore(q, item.title || ""), matchScore(q, (item.subtitle || "") + " " + (item.title || "")))
      return { item: item, score: score }
    })
    .filter(function(entry) { return entry.score >= 0 })
    .sort(function(a, b) { return b.score - a.score })
    .map(function(entry) { return omarchyRow(entry.item, parents, false) })
}

function omarchyBreadcrumb(items, route) {
  var names = []
  var id = route
  while (id) {
    var item = null
    for (var i = 0; i < items.length; i++) if (items[i].id === id) { item = items[i]; break }
    names.unshift(item ? (item.name || item.title) : id)
    id = omarchyParent(id)
  }
  return ["Omarchy"].concat(names).join(" › ")
}

var CHAT_LIMIT = 100

function chatTitle(text) {
  var line = String(text || "").trim().split("\n")[0]
  return line.length > 80 ? line.slice(0, 80) + "…" : line
}

function savedChats(chats, chat) {
  var rest = (chats || []).filter(function(c) { return c.id !== chat.id })
  return [chat].concat(rest).slice(0, CHAT_LIMIT)
}

function chatRows(chats, query, names) {
  var q = String(query || "").toLowerCase().trim()
  return (chats || []).filter(function(chat) {
    if (!q) return true
    return (chat.messages || []).some(function(m) { return String(m.text || "").toLowerCase().indexOf(q) >= 0 })
  }).map(function(chat) {
    return row({
      key: "chat:" + chat.id,
      kind: "chat",
      title: chat.title || "Untitled",
      glyph: "󰭹",
      label: (names && names[chat.provider]) || chat.provider || "",
      action: { type: "chat-open", id: chat.id }
    })
  })
}

if (typeof module !== "undefined") {
  module.exports = {
    BUILTINS: BUILTINS,
    WINDOW_COMMANDS: WINDOW_COMMANDS,
    WORKSPACE_COMMANDS: WORKSPACE_COMMANDS,
    catalog: catalog,
    findItem: findItem,
    hotkeyCaps: hotkeyCaps,
    bindingsFor: bindingsFor,
    orderedModels: orderedModels,
    toggledFavorite: toggledFavorite,
    toggledShown: toggledShown,
    movedFavorite: movedFavorite,
    omarchyRows: omarchyRows,
    omarchyBreadcrumb: omarchyBreadcrumb,
    resolveOmarchyRoute: resolveOmarchyRoute,
    omarchyParent: omarchyParent,
    chatTitle: chatTitle,
    savedChats: savedChats,
    chatRows: chatRows,
    omarchyAction: omarchyAction,
    allowed: allowed,
    frecency: frecency,
    recordUse: recordUse,
    withoutKey: withoutKey,
    toggled: toggled,
    matchScore: matchScore,
    rankApps: rankApps,
    buildRoot: buildRoot,
    buildScoped: buildScoped,
    clipboardRows: clipboardRows,
    emojiMatches: emojiMatches,
    favoriteRows: favoriteRows,
    actionsFor: actionsFor,
    menuActions: menuActions,
    filterActions: filterActions,
    comboFor: comboFor,
    findShortcut: findShortcut,
    primaryTitle: primaryTitle,
    WIDGET_SPANS: WIDGET_SPANS,
    MAX_WIDGETS: MAX_WIDGETS,
    visibleWidgets: visibleWidgets,
    spanLabel: spanLabel,
    placeWidget: placeWidget,
    removeWidget: removeWidget,
    moveWidget: moveWidget,
    resizeWidget: resizeWidget,
    pickPlayer: pickPlayer,
    widgetActions: widgetActions
  }
}
