import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Results.js" as Results
import "Markdown.js" as Markdown

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null
  readonly property var appLibrary: root.shell ? root.shell.appLibrary : null

  property bool opened: false
  onOpenedChanged: if (!root.opened) root.send({ id: 0, op: "widgets-closed" })
  property string view: "root"
  property string scope: ""
  property string viewTitle: ""
  property string query: ""
  property int selectedIndex: 0
  property var rows: []
  property var emojiRows: []

  property bool nativeActive: false
  property string pendingNative: ""
  property string pendingConfirm: ""
  property bool actionsOpen: false
  property string actionsMode: "item"
  property string actionsQuery: ""
  property int actionsIndex: 0
  property bool updateAvailable: false

  property int requestId: 0
  property int aiRequestId: -1
  property var groups: ({ answer: [], config: [], market: [] })
  property var configAll: []
  property var usage: ({})
  property var favorites: []
  property var settings: ({})
  property var settingsMeta: ({})
  property string settingsError: ""
  property var omarchyItems: []
  property var keybindings: ({})
  property int aiConversation: 0
  property var aiMessages: []
  property string aiProvider: ""
  property string aiResume: ""
  property string aiSession: ""
  property string aiChatId: ""
  property var chats: []
  readonly property var markdownTheme: ({ link: String(root.up), codeBackground: String(root.surface) })
  property bool aiChecking: false
  readonly property var aiProviderOrder: ["claude", "codex", "opencode", "pi", "agy"]
  readonly property bool aiStreaming: root.aiMessages.length > 0 && root.aiMessages[root.aiMessages.length - 1].state === "streaming"
  readonly property var aiNames: ({ claude: "Claude Code", codex: "Codex", opencode: "OpenCode", pi: "Pi", agy: "Antigravity", browser: "Browser" })
  readonly property var aiLogos: ({ claude: "assets/claude.svg", codex: "assets/codex.svg", opencode: "assets/opencode.svg", agy: "assets/agy.svg" })
  readonly property var effortLabels: ({ none: "None", minimal: "Minimal", low: "Low", medium: "Medium", high: "High", xhigh: "Extra high", max: "Max", ultra: "Ultra" })
  property var aiModels: []
  property string aiModel: ""
  property string aiEffort: ""
  property string aiPicker: ""
  property string aiPickerQuery: ""
  property int aiPickerIndex: 0
  readonly property var aiCurrentModel: root.findModel(root.aiProvider, root.aiModel)
  readonly property var aiPickerRows: root.aiPicker === "model" ? root.modelRows(root.aiPickerQuery) : (root.aiPicker === "effort" ? root.effortRows(root.aiPickerQuery) : [])
  signal settingsSaved()
  property var clipboardHistory: []
  property var emojis: []
  property var widgetData: ({})
  property int widgetIndex: 0
  property var widgetPages: ({})
  readonly property var mediaPlayer: Results.pickPlayer(Mpris.players ? Mpris.players.values : [])
  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: !!root.battery && root.battery.isLaptopBattery
  readonly property var widgetSlots: Results.visibleSlots((root.settings.widgets || {}).slots || [], {
    "now-playing": !!root.mediaPlayer,
    "ai-usage": (root.widgetData.usage || []).length > 0,
    battery: root.hasBattery,
    clocks: (root.widgetData.clocks || []).length > 0,
    weather: root.widgetData.weather !== undefined,
    stocks: (root.widgetData.stocks || []).length > 0
  })
  readonly property string widgetSlotsKey: JSON.stringify(root.widgetSlots)
  readonly property bool onWidgets: !!root.selectedRow && root.selectedRow.type === "widgets"
  readonly property string selectedWidget: root.widgetAt(Math.min(root.widgetIndex, root.widgetSlots.length - 1))
  onWidgetSlotsKeyChanged: if (root.opened && root.view === "root" && !root.query) root.rebuild(false)

  readonly property string pluginDir: decodeURIComponent(String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "")).replace(/\/$/, "")
  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/tinycast"
  readonly property string configPath: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/tinycast/config.toml"
  readonly property string pasteText: omarchyPath + "/bin/omarchy-clipboard-paste-text"
  readonly property string pasteFile: omarchyPath + "/bin/omarchy-clipboard-paste-file"
  readonly property string version: root.manifest && root.manifest.version ? root.manifest.version : ""

  readonly property color background: Commons.Color.menu.background
  readonly property color surface: Qt.lighter(Qt.rgba(root.background.r, root.background.g, root.background.b, 1), 1.35)
  readonly property color foreground: Commons.Color.menu.text
  readonly property color muted: Util.alpha(Commons.Color.menu.text, 0.55)
  readonly property color hairline: Util.alpha(Commons.Color.menu.text, 0.12)
  readonly property color selectedBackground: Commons.Color.menu.selectedBackground
  readonly property color selectedText: Commons.Color.menu.selectedText
  readonly property color up: Commons.Color.accent
  readonly property color danger: Commons.Color.urgent
  readonly property var borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
  readonly property string fontFamily: Style.font.menuFamily
  readonly property int pad: Style.spacing.panelPadding
  readonly property int rowHeight: Math.max(Style.space(40), Style.font.title + Style.spacing.rowPaddingX * 2)
  readonly property int answerHeight: Math.max(Style.space(92), Style.font.display * 2 + Style.font.caption * 2 + Style.spacing.lg * 2)
  readonly property int headerRowHeight: Math.max(Style.space(28), Style.font.caption + Style.spacing.lg * 2)
  readonly property int emojiCell: Math.max(Style.space(48), Style.font.display + Style.spacing.xxl * 2)
  readonly property int pillHeight: Math.max(Style.space(38), Style.font.body + Style.spacing.lg * 2 + Style.spacing.md)
  readonly property int widgetHeight: Math.max(Style.space(78), Style.font.title * 3 + Style.spacing.xxl * 2)

  readonly property var selectedRow: root.view === "emoji" ? null : (root.rows[root.selectedIndex] || null)
  readonly property var selectedEmoji: root.view === "emoji" ? (root.emojiRows[root.selectedIndex] || null) : null
  readonly property var itemActions: {
    if (root.view === "ai") return root.aiActions()
    if (root.onWidgets) {
      return Results.widgetActions(root.selectedWidget, {
        playing: !!root.mediaPlayer && root.mediaPlayer.isPlaying,
        symbol: ((root.widgetData.stocks || [])[0] || {}).symbol || "",
        stacked: (root.widgetSlots[Math.min(root.widgetIndex, root.widgetSlots.length - 1)] || []).length > 1
      })
    }
    if (root.selectedEmoji) {
      return [
        { title: "Paste Emoji", glyph: "󰆒", keys: ["↵"], run: { type: "emoji", mode: "paste" } },
        { title: "Copy Emoji", glyph: "󰆏", keys: ["Ctrl", "↵"], run: { type: "emoji", mode: "copy" } }
      ]
    }
    return Results.actionsFor(root.selectedRow, { favorites: root.favorites, usage: root.usage, nowMs: Date.now() })
  }
  readonly property var panelActions: Results.filterActions(root.actionsMode === "menu" ? Results.menuActions(root.manifest ? root.manifest.homepage : "") : root.itemActions, root.actionsQuery)
  readonly property var primaryAction: root.itemActions.length > 0 && root.itemActions[0].keys.length === 1 ? root.itemActions[0] : null

  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") || {} } catch (e) { payload = {} }
    if (payload.mode === "select" || payload.mode === "input") {
      root.openNative(payloadJson)
      return
    }
    var route = payload.initialMenu || payload.menu
    if (route && route !== "root") {
      var entry = Results.resolveOmarchyRoute(root.omarchyItems, route)
      if (!entry) {
        root.openNative(payloadJson)
        return
      }
      var action = Results.omarchyAction(entry, root.omarchyItems)
      if (action.type === "omarchy-open") {
        root.showPalette("omarchy", action.route, "")
      } else if (action.type === "omarchy-native") {
        root.openNative(JSON.stringify({ menu: action.route }))
      } else if (action.type === "view") {
        root.showPalette("root", "", "")
      } else {
        root.opened = true
        root.run(action, null)
      }
      return
    }
    var views = ["clipboard", "emoji", "scoped", "omarchy", "chats"]
    root.showPalette(views.indexOf(payload.view) >= 0 ? payload.view : "root", payload.scope || "", payload.title || "")
  }

  function showPalette(view, scope, title) {
    root.nativeActive = false
    root.opened = true
    root.closeActions()
    if (root.appLibrary) root.appLibrary.refreshIcons()
    root.send({ id: 0, op: "omarchy" })
    root.send({ id: 0, op: "widgets" })
    root.enterView(view, scope, title)
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  function openNative(payloadJson) {
    root.closeActions()
    root.nativeActive = true
    root.opened = true
    if (nativeLoader.item) nativeLoader.item.open(payloadJson)
    else {
      root.pendingNative = payloadJson
      nativeLoader.active = true
    }
  }

  function close() {
    if (root.nativeActive && nativeLoader.item && nativeLoader.item.opened) nativeLoader.item.close()
    root.nativeActive = false
    root.opened = false
  }

  function dismiss() {
    root.opened = false
    root.actionsOpen = false
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "donnes.tinycast")
  }

  function refresh() {
    root.send({ id: 0, op: "omarchy" })
    return "ok"
  }

  function ping() {
    return "ok"
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  function enterView(view, scope, title) {
    root.closeActions()
    root.view = view
    root.scope = scope || ""
    root.viewTitle = title || ""
    root.groups = { answer: [], config: [], market: [] }
    if (view === "clipboard") clipboardFile.reload()
    root.setQuery("")
  }

  function back() {
    if (root.view === "omarchy" && root.scope) root.enterView("omarchy", Results.omarchyParent(root.scope), "")
    else root.enterView("root", "", "")
  }

  function setQuery(text) {
    root.query = text
    if (searchInput.text !== text) searchInput.text = text
    root.requestCore()
    root.rebuild(true)
  }

  function send(request) {
    if (core.running) core.write(JSON.stringify(request) + "\n")
  }

  function requestCore() {
    if (root.view !== "root" && root.view !== "scoped") return
    root.requestId += 1
    var request = { id: root.requestId, q: root.query }
    if (root.view === "scoped") request.scope = root.scope
    root.send(request)
  }

  function quickAi() {
    var provider = root.aiProviderChoice()
    if (provider === "browser") {
      root.requestId += 1
      root.aiRequestId = root.requestId
      root.send({ id: root.requestId, q: root.query, scope: "ai" })
      return
    }
    var prompt = root.query
    root.aiConversation += 1
    root.aiProvider = provider
    root.aiModel = provider === root.settings.quick_ai_provider ? (root.settings.quick_ai_model || "") : ""
    root.aiEffort = provider === root.settings.quick_ai_provider ? (root.settings.quick_ai_effort || "") : ""
    root.aiPicker = ""
    if (root.aiModels.length === 0) root.send({ id: 0, op: "ai-models" })
    root.aiResume = ""
    root.aiSession = ""
    root.aiChatId = ""
    root.aiMessages = []
    root.enterView("ai", "", root.aiNames[provider] || provider)
    if (prompt.trim()) root.aiAsk(prompt)
  }

  function saveChat() {
    if (!root.aiChatId || root.aiMessages.length === 0) return
    root.chats = Results.savedChats(root.chats, {
      id: root.aiChatId,
      title: Results.chatTitle(root.aiMessages[0].text),
      provider: root.aiProvider,
      model: root.aiCurrentModel ? root.aiCurrentModel.id : root.aiModel,
      effort: root.effectiveEffort(),
      session: root.aiSession,
      resume: root.aiResume,
      messages: root.aiMessages
    })
    chatsFile.setText(JSON.stringify(root.chats))
  }

  function openChat(id) {
    var chat = null
    for (var i = 0; i < root.chats.length; i++) if (root.chats[i].id === id) chat = root.chats[i]
    if (!chat) return
    root.send({ id: 0, op: "ai-close" })
    root.aiConversation += 1
    root.aiProvider = chat.provider
    root.aiModel = chat.model || ""
    root.aiEffort = chat.effort || ""
    root.aiSession = chat.session || ""
    root.aiResume = chat.resume || ""
    root.aiChatId = chat.id
    root.aiMessages = (chat.messages || []).map(function(m) {
      return m.state === "streaming" ? { role: m.role, text: m.text, state: "done" } : m
    })
    if (root.aiModels.length === 0) root.send({ id: 0, op: "ai-models" })
    root.enterView("ai", "", root.aiNames[chat.provider] || chat.provider)
    Qt.callLater(function() { aiList.positionViewAtEnd() })
  }

  function providerPrefs(provider) {
    return (root.settings.providers || {})[provider] || {}
  }

  function orderedModels(provider) {
    var status = root.providerStatus(provider)
    return Results.orderedModels(status ? status.models : [], root.providerPrefs(provider))
  }

  function findModel(provider, id) {
    var ordered = root.orderedModels(provider)
    for (var j = 0; j < ordered.all.length; j++) if (ordered.all[j].id === id) return ordered.all[j]
    if (id) return null
    return ordered.favorites[0] || ordered.shown[0] || ordered.all[0] || null
  }

  function modelLabel() {
    var model = root.aiCurrentModel
    return model ? model.label : (root.aiNames[root.aiProvider] || root.aiProvider)
  }

  function effectiveEffort() {
    var model = root.aiCurrentModel
    var efforts = (model && model.efforts) || []
    if (efforts.length === 0) return ""
    if (root.aiEffort && efforts.indexOf(root.aiEffort) >= 0) return root.aiEffort
    if (model.default_effort && efforts.indexOf(model.default_effort) >= 0) return model.default_effort
    return efforts.indexOf("high") >= 0 ? "high" : efforts[Math.floor(efforts.length / 2)]
  }

  function effortLabel() {
    var value = root.effectiveEffort()
    return root.effortLabels[value] || value
  }

  function modelRows(filter) {
    var q = String(filter || "").toLowerCase().trim()
    var rows = []
    root.aiModels.forEach(function(group) {
      if (!root.providerAvailable(group.provider)) return
      var name = root.aiNames[group.provider] || group.provider
      var ordered = root.orderedModels(group.provider)
      var favoriteIds = ordered.favorites.map(function(m) { return m.id })
      var models = ordered.favorites.concat(ordered.shown).filter(function(m) {
        return !q || m.label.toLowerCase().indexOf(q) >= 0 || name.toLowerCase().indexOf(q) >= 0
      })
      var note = group.auth === "unauthenticated" ? group.message : ""
      if (models.length === 0 && !note) return
      rows.push({ type: "header", title: name, provider: group.provider })
      if (note && !q) rows.push({ type: "note", title: note, provider: group.provider })
      models.forEach(function(m) { rows.push({ type: "model", title: m.label, provider: group.provider, id: m.id, favorite: favoriteIds.indexOf(m.id) >= 0 }) })
    })
    return rows
  }

  function effortRows(filter) {
    var model = root.aiCurrentModel
    var q = String(filter || "").toLowerCase().trim()
    return ((model && model.efforts) || []).map(function(value) {
      return { type: "effort", title: root.effortLabels[value] || value, value: value }
    }).filter(function(r) { return !q || r.title.toLowerCase().indexOf(q) >= 0 })
  }

  function openPicker(kind) {
    if (kind === "effort" && root.effortRows("").length === 0) return
    root.closeActions()
    root.aiPicker = kind
    root.aiPickerQuery = ""
    pickerInput.text = ""
    root.aiPickerIndex = root.firstPickerRow(0, 1)
    if (kind === "model" && root.aiModels.length === 0) root.send({ id: 0, op: "ai-models" })
    Qt.callLater(function() { pickerInput.forceActiveFocus() })
  }

  function closePicker() {
    if (!root.aiPicker) return
    root.aiPicker = ""
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  function firstPickerRow(from, step) {
    var rows = root.aiPickerRows
    for (var i = from; i >= 0 && i < rows.length; i += step) if (rows[i].type === "model" || rows[i].type === "effort") return i
    return -1
  }

  function movePicker(step) {
    var next = root.firstPickerRow(root.aiPickerIndex + step, step)
    if (next >= 0) {
      root.aiPickerIndex = next
      pickerList.positionViewAtIndex(next, ListView.Contain)
    }
  }

  function choosePicker(row) {
    if (!row) return
    if (row.type === "model") {
      if (row.provider !== root.aiProvider && root.aiMessages.length > 0) {
        root.send({ id: 0, op: "ai-close" })
        root.aiConversation += 1
        root.aiMessages = []
        root.aiResume = ""
      }
      var model = root.findModel(row.provider, row.id)
      root.aiProvider = row.provider
      root.aiModel = row.id
      if (root.aiEffort && !(model && model.efforts.indexOf(root.aiEffort) >= 0)) root.aiEffort = ""
      root.viewTitle = root.aiNames[row.provider] || row.provider
    } else if (row.type === "effort") {
      root.aiEffort = row.value
    } else {
      return
    }
    root.updateSettings(function(next) {
      next.quick_ai_provider = root.aiProvider
      next.quick_ai_model = root.aiModel
      if (root.aiEffort) next.quick_ai_effort = root.aiEffort
      else delete next.quick_ai_effort
    })
    root.closePicker()
  }

  function aiProviderChoice() {
    if (root.settings.quick_ai_provider) return root.settings.quick_ai_provider
    var order = root.aiProviderOrder
    for (var i = 0; i < order.length; i++) if (root.providerAvailable(order[i])) return order[i]
    return "browser"
  }

  function providerStatus(provider) {
    for (var i = 0; i < root.aiModels.length; i++) if (root.aiModels[i].provider === provider) return root.aiModels[i]
    return null
  }

  function providerEnabled(provider) {
    var prefs = (root.settings.providers || {})[provider] || {}
    return prefs.enabled !== false
  }

  function providerAvailable(provider) {
    var status = root.providerStatus(provider)
    return !!status && status.installed && root.providerEnabled(provider)
  }

  function lastAnswer() {
    for (var i = root.aiMessages.length - 1; i >= 0; i--) {
      var message = root.aiMessages[i]
      if (message.role === "assistant" && message.text) return message.text
    }
    return ""
  }

  function aiAsk(text) {
    var prompt = String(text || "").trim()
    if (!prompt) return
    if (!root.aiChatId) root.aiChatId = String(Date.now())
    root.aiMessages = root.aiMessages.concat([{ role: "user", text: prompt }, { role: "assistant", text: "", state: "streaming" }])
    var model = root.aiCurrentModel ? root.aiCurrentModel.id : root.aiModel
    var effort = root.effectiveEffort()
    root.send({ id: 0, op: "ai-ask", args: { conversation: root.aiConversation, provider: root.aiProvider, model: model, effort: effort, session: root.aiSession, prompt: prompt } })
    if (root.settings.quick_ai_provider !== root.aiProvider || root.settings.quick_ai_model !== model || (root.settings.quick_ai_effort || "") !== effort) {
      root.updateSettings(function(next) {
        next.quick_ai_provider = root.aiProvider
        next.quick_ai_model = model
        if (effort) next.quick_ai_effort = effort
        else delete next.quick_ai_effort
      })
    }
    root.setQuery("")
    Qt.callLater(function() { aiList.positionViewAtEnd() })
  }

  function updateLastAnswer(change) {
    if (root.aiMessages.length === 0) return
    var messages = root.aiMessages.slice()
    var last = Object.assign({}, messages[messages.length - 1])
    change(last)
    messages[messages.length - 1] = last
    root.aiMessages = messages
  }

  function aiActions() {
    var answer = root.lastAnswer()
    var name = root.aiNames[root.aiProvider] || root.aiProvider
    var list = []
    if (root.query.trim()) list.push({ title: "Send", glyph: "󰚩", keys: ["↵"], run: { type: "ai-ask" } })
    else if (answer) list.push({ title: "Copy Answer", glyph: "󰆏", keys: ["↵"], run: { type: "copy", text: answer } })
    if (answer) list.push({ title: "Paste Answer", glyph: "󰆒", keys: ["Ctrl", "↵"], run: { type: "paste", text: answer } })
    if (root.aiStreaming) list.push({ title: "Stop", glyph: "󰓛", keys: [], run: { type: "ai-stop" } })
    if (root.aiResume) list.push({ title: "Continue in Terminal", glyph: "󰆍", keys: ["Ctrl", "T"], run: { type: "ai-terminal" } })
    if (root.aiMessages.length > 0) list.push({ title: "New Conversation", glyph: "󰐕", keys: [], run: { type: "ai-new" } })
    if (root.chats.length > 0) list.push({ title: "Chat History", glyph: "󰭹", keys: ["Ctrl", "H"], run: { type: "view", view: "chats" } })
    list.push({ title: "Change Model", glyph: "󰚩", keys: [], run: { type: "ai-picker", kind: "model" } })
    if (root.effortRows("").length > 0) list.push({ title: "Change Effort", glyph: "󰧑", keys: [], run: { type: "ai-picker", kind: "effort" } })
    return list
  }

  function receive(line) {
    var message = null
    try { message = JSON.parse(line) } catch (e) { return }
    if (!message) return
    if (message.group === "rates") {
      root.send({ id: 0, op: "settings" })
      if (root.opened) root.requestCore()
      return
    }
    if (message.group === "omarchy") {
      root.omarchyItems = message.items
      if (root.opened) root.rebuild(false)
      return
    }
    if (message.group === "settings") {
      root.settings = message.settings || {}
      root.settingsMeta = message.meta || {}
      if (root.opened) {
        root.send({ id: 0, op: "widgets" })
        root.rebuild(false)
      }
      return
    }
    if (message.group === "widgets") {
      root.widgetData = message
      return
    }
    if (message.group === "ai-models") {
      root.aiModels = message.providers || []
      root.aiChecking = false
      return
    }
    if (message.group === "assistant") {
      if (message.conversation !== root.aiConversation) return
      if (message.event === "started" || message.event === "resume") {
        if (message.resume) root.aiResume = message.resume
        if (message.session) root.aiSession = message.session
        root.saveChat()
        return
      }
      root.updateLastAnswer(function(last) {
        if (message.event === "delta") last.text = (last.text || "") + message.text
        else if (message.event === "done") last.state = "done"
        else if (message.event === "error") { last.state = "error"; last.error = message.message }
      })
      if (message.event !== "delta") root.saveChat()
      if (root.view === "ai") Qt.callLater(function() { aiList.positionViewAtEnd() })
      return
    }
    if (message.group === "keybindings") {
      root.keybindings = { binds: message.binds || [], defaults: message.defaults || {} }
      return
    }
    if (message.group === "saved") {
      root.settingsError = message.ok ? "" : String(message.error || "Could not save")
      root.settingsSaved()
      return
    }
    if (message.group === "ai") {
      if (message.id === root.aiRequestId && message.items.length > 0) root.run(message.items[0].action, null)
      return
    }
    if (message.id !== root.requestId || !Array.isArray(message.items)) return
    var listing = message.group === "config" && root.view === "root" && root.query === ""
    var before = listing ? root.configAll : root.groups[message.group]
    var changed = JSON.stringify(before || []) !== JSON.stringify(message.items)
    if (listing && changed) root.configAll = message.items
    var next = {}
    for (var key in root.groups) next[key] = root.groups[key]
    next[message.group] = message.items
    root.groups = next
    if (changed) Qt.callLater(root.rebuildFromCore)
  }

  function rebuildFromCore() {
    root.rebuild(false)
  }

  function runningAppIds() {
    var ids = {}
    var toplevels = ToplevelManager.toplevels.values || []
    for (var i = 0; i < toplevels.length; i++) {
      var appId = String(toplevels[i].appId || "").toLowerCase()
      if (appId) ids[appId] = true
    }
    return ids
  }

  function windowClasses(entry, running) {
    var candidates = [String(entry.id || ""), String(entry.startupClass || "")]
    var id = String(entry.id || "")
    if (id.indexOf(".") >= 0) candidates.push(id.slice(id.lastIndexOf(".") + 1))
    var out = []
    for (var i = 0; i < candidates.length; i++) {
      var value = candidates[i].toLowerCase()
      if (value && running[value] && out.indexOf(value) < 0) out.push(value)
    }
    return out
  }

  function currentApps(query) {
    if (!root.appLibrary) return []
    var running = root.runningAppIds()
    return root.appLibrary.sortedEntries(query).map(function(row) {
      var entry = row.entry
      var classes = root.windowClasses(entry, running)
      return {
        id: String(entry.id || ""),
        name: root.appLibrary.entryName(entry),
        subtitle: root.appLibrary.entrySubtext(entry),
        icon: String(entry.icon || ""),
        exec: String(entry.execString || ""),
        running: classes.length > 0
      }
    }).filter(function(app) { return app.id.length > 0 })
  }

  function rebuild(resetSelection) {
    if (resetSelection) root.pendingConfirm = ""
    if (root.view === "ai") {
      root.rows = []
      return
    }
    var previousKey = !resetSelection && root.rows[root.selectedIndex] ? root.rows[root.selectedIndex].key : ""
    if (root.view === "emoji") {
      root.emojiRows = Results.emojiMatches(root.emojis, root.query, 800)
      root.selectedIndex = 0
      emojiGrid.positionViewAtBeginning()
      return
    }
    if (root.view === "chats") {
      root.rows = Results.chatRows(root.chats, root.query, root.aiNames)
    } else if (root.view === "clipboard") {
      root.rows = Results.clipboardRows(root.clipboardHistory, root.query)
    } else if (root.view === "omarchy") {
      root.rows = Results.omarchyRows(root.omarchyItems, root.scope, root.query)
    } else if (root.view === "scoped") {
      root.rows = Results.buildScoped(root.groups.config)
    } else {
      root.rows = Results.buildRoot({
        query: root.query,
        answers: root.groups.answer,
        market: root.groups.market,
        config: root.query ? root.groups.config : root.configAll,
        apps: root.currentApps(root.query),
        omarchy: root.omarchyItems,
        usage: root.usage,
        favorites: root.favorites,
        items: root.settings.items || {},
        features: root.settings.features || {},
        searchEngine: root.settings.search_engine || "",
        widgets: root.widgetSlots.length > 0,
        nowMs: Date.now()
      })
    }
    var index = -1
    if (previousKey) {
      for (var i = 0; i < root.rows.length; i++) if (root.rows[i].key === previousKey) { index = i; break }
    }
    root.selectedIndex = index >= 0 ? index : root.firstSelectable()
    pointerGate.reset()
    if (root.selectedIndex <= root.firstSelectable()) resultList.positionViewAtBeginning()
    else root.reveal(root.selectedIndex)
  }

  function reveal(index) {
    resultList.positionViewAtIndex(index, ListView.Contain)
    var item = resultList.itemAtIndex(index)
    if (!item) return
    var overlap = item.y + item.height - (resultList.contentY + resultList.height - resultList.bottomMargin)
    if (overlap > 0) resultList.contentY += overlap
  }

  function selectable(index) {
    return index >= 0 && index < root.rows.length && root.rows[index].type !== "header"
  }

  function firstSelectable() {
    for (var i = 0; i < root.rows.length; i++) if (root.selectable(i) && root.rows[i].type !== "widgets") return i
    return 0
  }

  function widgetAt(slotIndex) {
    var slot = root.widgetSlots[slotIndex] || []
    return slot.length > 0 ? slot[(root.widgetPages[slotIndex] || 0) % slot.length] : ""
  }

  function selectWidget(rowIndex, slotIndex) {
    root.selectedIndex = rowIndex
    root.widgetIndex = slotIndex
  }

  function moveWidget(step) {
    root.widgetIndex = Math.max(0, Math.min(root.widgetSlots.length - 1, root.widgetIndex + step))
  }

  function flipWidget(step) {
    var index = Math.min(root.widgetIndex, root.widgetSlots.length - 1)
    var count = (root.widgetSlots[index] || []).length
    if (count < 2) return
    var pages = Object.assign({}, root.widgetPages)
    pages[index] = ((pages[index] || 0) + step + count) % count
    root.widgetPages = pages
  }

  function media(op) {
    var player = root.mediaPlayer
    if (!player) return
    if (op === "next") player.next()
    else if (op === "previous") player.previous()
    else player.togglePlaying()
  }

  function move(delta) {
    root.pendingConfirm = ""
    if (root.view === "emoji") {
      if (root.emojiRows.length === 0) return
      root.selectedIndex = Math.max(0, Math.min(root.emojiRows.length - 1, root.selectedIndex + delta))
      emojiGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain)
      return
    }
    var count = root.rows.length
    if (count === 0) return
    var step = delta > 0 ? 1 : -1
    var remaining = Math.abs(delta)
    var index = root.selectedIndex
    while (remaining > 0) {
      var next = index + step
      while (next >= 0 && next < count && !root.selectable(next)) next += step
      if (next < 0 || next >= count) break
      index = next
      remaining -= 1
    }
    root.selectedIndex = index
    root.reveal(index)
  }

  function activate(useAlt) {
    var row = root.selectedRow
    var confirming = row && row.confirm && (root.settings.features || {}).confirm_destructive !== false
    if (!useAlt && confirming && root.pendingConfirm !== row.key) {
      root.pendingConfirm = row.key
      return
    }
    root.pendingConfirm = ""
    var match = Results.findShortcut(root.itemActions, useAlt ? "Ctrl+↵" : "↵")
    if (match) root.runAction(match)
  }

  function runAction(action) {
    if (!action || !action.run) return
    var row = root.selectedRow
    root.closeActions()
    if (action.keys && action.keys.join("+") === "↵") root.remember(row)
    root.run(action.run, row)
  }

  function catalogInput() {
    return {
      apps: root.currentApps(""),
      config: root.configAll,
      omarchy: root.omarchyItems,
      favorites: root.favorites,
      items: root.settings.items || {},
      features: root.settings.features || {}
    }
  }

  function catalogRows() {
    return Results.catalog(root.catalogInput())
  }

  function iconSource(icon) {
    return root.appLibrary ? root.appLibrary.iconSource(icon) : ""
  }

  function favoriteAt(index) {
    var target = Results.favoriteRows(root.catalogInput())[index]
    if (!target) return
    root.remember(target)
    root.run(target.action, target)
  }

  function runItem(key) {
    var target = Results.findItem(root.catalogInput(), String(key || ""))
    if (!target) return "unknown"
    root.remember(target)
    root.run(target.action, target)
    return "ok"
  }

  function openSettings(pageId) {
    root.dismiss()
    root.send({ id: 0, op: "settings" })
    settingsWindow.open(pageId || "")
  }

  function saveSettings(next) {
    root.send({ id: 0, op: "save", settings: next })
  }

  function updateSettings(mutate) {
    var next = JSON.parse(JSON.stringify(root.settings || {}))
    next.items = next.items || {}
    mutate(next)
    root.saveSettings(next)
  }

  function saveState() {
    stateFile.setText(JSON.stringify({ usage: root.usage, favorites: root.favorites }))
  }

  function remember(row) {
    if (!row || !row.key || ["app", "builtin", "window", "command", "quicklink", "snippet"].indexOf(row.kind) < 0) return
    root.usage = Results.recordUse(root.usage, row.key, Date.now())
    root.saveState()
  }

  function copy(text) {
    Util.execArgv([root.pasteText, "--copy-only", String(text)])
    Quickshell.execDetached(["omarchy-shell", "osd", "show", JSON.stringify({ icon: "󰆏", message: "Copied to Clipboard", duration: 1000 })])
  }

  function script(name, args) {
    Util.execArgv([root.pluginDir + "/scripts/" + name].concat(args))
  }

  function run(action, row) {
    if (!action) return
    switch (action.type) {
    case "launch":
      root.dismiss()
      if (root.appLibrary) root.appLibrary.launch(action.id, action.name)
      return
    case "view":
      if (root.opened) root.enterView(action.view, action.scope, row ? row.title : "")
      else if (root.shell) root.shell.summon((root.manifest && root.manifest.id) || "donnes.tinycast", JSON.stringify({ view: action.view, scope: action.scope || "", title: row ? row.title : "" }))
      return
    case "config":
      root.openSettings(action.page || "")
      return
    case "media":
      root.media(action.op)
      return
    case "widget-flip":
      root.flipWidget(1)
      return
    case "copy":
      root.dismiss()
      root.copy(action.text)
      return
    case "paste":
      root.dismiss()
      Util.execArgv([root.pasteText, "--shift-insert", String(action.text)])
      return
    case "open":
      root.dismiss()
      Util.execArgv(["xdg-open", String(action.url)])
      return
    case "run":
      root.dismiss()
      Util.execDetached(String(action.command))
      return
    case "update":
      root.closeActions()
      root.script("update", [])
      return
    case "window":
      root.dismiss()
      Util.execArgv(["bash", "-c", 'sleep 0.15; exec "$0" "$1"', root.pluginDir + "/scripts/window", action.op])
      return
    case "hypr":
      root.dismiss()
      Util.execArgv(["bash", "-c", 'sleep 0.15; exec hyprctl dispatch "$0"', String(action.expr)])
      return
    case "later":
      root.dismiss()
      Util.execArgv(["bash", "-c", 'sleep 0.15; eval "$0"', String(action.command)])
      return
    case "app":
      root.dismiss()
      var entry = DesktopEntries.byId(action.id)
      root.script("app", [action.op, action.id].concat(entry ? root.windowClasses(entry, root.runningAppIds()) : []))
      return
    case "uninstall":
      root.dismiss()
      if (root.appLibrary) root.appLibrary.remove(action.id, action.name)
      return
    case "ai-open":
      if (!root.opened && root.shell) root.shell.summon((root.manifest && root.manifest.id) || "donnes.tinycast", "{}")
      root.quickAi()
      return
    case "ai-ask":
      root.aiAsk(root.query)
      return
    case "omarchy-open":
      if (root.opened && !root.nativeActive) root.enterView("omarchy", action.route || "", "")
      else if (root.shell) root.shell.summon((root.manifest && root.manifest.id) || "donnes.tinycast", JSON.stringify({ view: "omarchy", scope: action.route || "" }))
      return
    case "omarchy-native":
      root.openNative(JSON.stringify({ menu: action.route }))
      return
    case "ai-picker":
      root.openPicker(action.kind)
      return
    case "ai-stop":
      root.send({ id: 0, op: "ai-cancel" })
      return
    case "chat-open":
      root.openChat(action.id)
      return
    case "chat-delete":
      root.chats = root.chats.filter(function(c) { return c.id !== action.id })
      chatsFile.setText(JSON.stringify(root.chats))
      if (root.aiChatId === action.id) root.aiChatId = ""
      root.rebuild(false)
      return
    case "ai-new":
      root.send({ id: 0, op: "ai-close" })
      root.aiConversation += 1
      root.aiMessages = []
      root.aiResume = ""
      root.aiSession = ""
      root.aiChatId = ""
      root.setQuery("")
      return
    case "ai-terminal":
      var resume = root.aiResume
      root.send({ id: 0, op: "ai-close" })
      root.aiResume = ""
      root.dismiss()
      Util.execArgv(["xdg-terminal-exec", "--dir=" + root.home, "bash", "-lc", resume])
      return
    case "favorite":
      root.favorites = Results.toggled(root.favorites, action.key)
      root.saveState()
      root.rebuild(false)
      return
    case "hide":
      root.updateSettings(function(next) {
        var entry = next.items[action.key] || {}
        entry.enabled = false
        entry.name = row ? row.title : action.key
        next.items[action.key] = entry
      })
      return
    case "reset-ranking":
      root.usage = Results.withoutKey(root.usage, action.key)
      root.saveState()
      root.rebuild(false)
      return
    case "unhide-all":
      root.updateSettings(function(next) {
        for (var k in next.items) {
          delete next.items[k].enabled
          if (!next.items[k].alias && !next.items[k].hotkey) delete next.items[k]
        }
      })
      return
    case "reset-all":
      root.usage = ({})
      root.saveState()
      root.rebuild(false)
      return
    case "clipboard":
      root.dismiss()
      var copyOnly = action.mode === "copy"
      if (row.entryType === "image") {
        Util.execArgv(copyOnly ? [root.pasteFile, "--copy-only", row.mime, row.path] : [root.pasteFile, row.mime, row.path])
      } else {
        Util.execArgv(copyOnly
          ? [root.pasteText, "--copy-only", "--history-index", String(row.historyIndex)]
          : [root.pasteText, "--shift-insert", "--history-index", String(row.historyIndex)])
      }
      return
    case "clipboard-open":
      root.dismiss()
      Util.execArgv([root.omarchyPath + "/bin/omarchy-clipboard-open", "--history-index", String(action.historyIndex)])
      return
    case "emoji":
      var emoji = root.selectedEmoji
      if (!emoji) return
      root.dismiss()
      if (action.mode === "copy") root.copy(emoji.e)
      else Util.execArgv([root.omarchyPath + "/bin/omarchy-menu-emoji-insert", emoji.e])
      return
    }
  }

  function openActions(mode) {
    if (mode === "item" && root.itemActions.length === 0) return
    root.actionsMode = mode
    root.actionsQuery = ""
    actionsInput.text = ""
    root.actionsOpen = true
    root.actionsIndex = root.firstAction(0, 1)
    Qt.callLater(function() { actionsInput.forceActiveFocus() })
  }

  function closeActions() {
    if (!root.actionsOpen) return
    root.actionsOpen = false
    Qt.callLater(function() { searchInput.forceActiveFocus() })
  }

  function firstAction(from, step) {
    var list = root.panelActions
    for (var i = from; i >= 0 && i < list.length; i += step) if (list[i].type !== "separator") return i
    return -1
  }

  function moveAction(step) {
    var next = root.firstAction(root.actionsIndex + step, step)
    if (next >= 0) {
      root.actionsIndex = next
      actionList.positionViewAtIndex(next, ListView.Contain)
    }
  }

  function combo(event) {
    var key = ""
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) key = "↵"
    else if (event.key >= Qt.Key_A && event.key <= Qt.Key_Z) key = String.fromCharCode(event.key)
    else if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) key = String.fromCharCode(event.key)
    else if (event.key === Qt.Key_Comma) key = ","
    else if (event.key === Qt.Key_Left) key = "←"
    else if (event.key === Qt.Key_Right) key = "→"
    else if (event.key === Qt.Key_Up) key = "↑"
    else if (event.key === Qt.Key_Down) key = "↓"
    else return ""
    return Results.comboFor({
      ctrl: (event.modifiers & Qt.ControlModifier) !== 0,
      alt: (event.modifiers & Qt.AltModifier) !== 0,
      shift: (event.modifiers & Qt.ShiftModifier) !== 0,
      key: key
    })
  }

  function runShortcut(event, actions) {
    var match = Results.findShortcut(actions, root.combo(event))
    if (!match) return false
    root.runAction(match)
    return true
  }

  function completeKeyword() {
    var row = root.selectedRow
    if (!row || row.kind !== "quicklink") return false
    var match = /^(\S+) <query>$/.exec(String(row.subtitle || ""))
    if (!match) return false
    root.setQuery(match[1] + " ")
    return true
  }

  function placeholder() {
    if (root.view === "ai") return root.aiMessages.length > 0 ? "Ask a follow-up…" : "Ask anything…"
    if (root.view === "omarchy") return "Search Omarchy…"
    if (root.view === "chats") return "Search chats…"
    if (root.view === "clipboard") return "Search clipboard history…"
    if (root.view === "emoji") return "Search emoji…"
    if (root.view === "scoped") return "Search " + root.viewTitle.toLowerCase() + "…"
    return "Search for apps and commands…"
  }

  Component.onCompleted: Quickshell.execDetached(["install", "-d", "-m", "700", root.stateDir])

  Process {
    id: core
    command: [root.pluginDir + "/scripts/core"]
    running: true
    stdinEnabled: true
    stdout: SplitParser { onRead: function(line) { root.receive(line) } }
    stderr: SplitParser { onRead: function(line) { console.warn("tinycast-core:", line) } }
    onStarted: {
      root.send({ id: 0, op: "ai-models" })
      root.send({ id: 0, q: "" })
      root.send({ id: 0, op: "settings" })
      if (root.opened) root.requestCore()
    }
    onExited: restartCore.restart()
  }

  Timer {
    interval: 30 * 1000
    repeat: true
    running: root.opened && root.view === "root"
    onTriggered: root.send({ id: 0, op: "widgets" })
  }

  Timer {
    interval: 1000
    repeat: true
    running: root.opened && root.view === "root" && !!root.mediaPlayer && root.mediaPlayer.isPlaying
    onTriggered: root.mediaPlayer.positionChanged()
  }

  Timer {
    id: restartCore
    interval: 2000
    onTriggered: core.running = true
  }

  Timer {
    interval: 60 * 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: updateCheck.running = true
  }

  Process {
    id: updateCheck
    command: [root.pluginDir + "/scripts/update", "check"]
    stdout: StdioCollector { onStreamFinished: root.updateAvailable = text.trim() === "available" }
  }

  FileView {
    path: root.stateDir + "/update-check"
    watchChanges: true
    printErrors: false
    onFileChanged: if (!updateCheck.running) updateCheck.running = true
  }

  FileView {
    id: chatsFile
    path: root.stateDir + "/chats.json"
    printErrors: false
    atomicWrites: true
    onLoaded: {
      try {
        var parsed = JSON.parse(text())
        root.chats = Array.isArray(parsed) ? parsed : []
      } catch (e) {
        root.chats = []
      }
    }
  }

  FileView {
    id: stateFile
    path: root.stateDir + "/state.json"
    printErrors: false
    atomicWrites: true
    onLoaded: {
      var state = {}
      try { state = JSON.parse(text()) || {} } catch (e) { state = {} }
      root.usage = state.usage || {}
      root.favorites = Array.isArray(state.favorites) ? state.favorites : []
    }
  }

  FileView {
    id: clipboardFile
    path: root.home + "/.local/state/omarchy/clipboard-history.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try {
        var parsed = JSON.parse(text())
        root.clipboardHistory = Array.isArray(parsed) ? parsed : []
      } catch (e) {
        root.clipboardHistory = []
      }
      if (root.opened && root.view === "clipboard") root.rebuild(false)
    }
  }

  FileView {
    path: root.omarchyPath + "/shell/plugins/emojis/emojis.json"
    printErrors: false
    onLoaded: {
      try { root.emojis = JSON.parse(text()) || [] } catch (e) { root.emojis = [] }
    }
  }

  Connections {
    target: root.appLibrary
    function onAppsChanged() { if (root.opened && root.view === "root") root.rebuild(false) }
  }

  PointerMoveGate {
    id: pointerGate
    referenceItem: card
  }

  Settings {
    id: settingsWindow
    app: root
  }

  Loader {
    id: nativeLoader
    active: false
    source: Util.fileUrl(root.omarchyPath + "/shell/plugins/menu/Menu.qml")
    onLoaded: {
      item.omarchyPath = root.omarchyPath
      item.shell = root.shell
      item.manifest = root.manifest
      if (root.pendingNative) {
        item.open(root.pendingNative)
        root.pendingNative = ""
      }
    }
  }

  Connections {
    target: nativeLoader.item
    ignoreUnknownSignals: true
    function onOpenedChanged() {
      if (nativeLoader.item.opened || !root.nativeActive) return
      root.nativeActive = false
      root.dismiss()
    }
  }

  OverlayWindow {
    id: panel
    shown: root.opened && !root.nativeActive
    WlrLayershell.namespace: "omarchy-menu"

    Rectangle {
      anchors.fill: parent
      color: Commons.Color.menu.scrim
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    BorderSurface {
      id: card
      width: Math.min(Style.space(760), panel.width - Style.gapsOut * 2)
      height: Math.min(Style.space(500), panel.height - Style.gapsOut * 2)
      anchors.horizontalCenter: parent.horizontalCenter
      y: Math.max(Style.gapsOut, Math.round(panel.height * 0.18))
      radius: Style.cornerRadius
      color: root.background
      borderSpec: root.borderSpec

      MouseArea {
        anchors.fill: parent
        onClicked: {
          root.closeActions()
          root.closePicker()
        }
      }

      Item {
        id: keyCatcher
        Keys.onPressed: function(event) {
          var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
          var grid = root.view === "emoji"
          var columns = Math.max(1, Math.floor(emojiGrid.width / root.emojiCell))
          if (event.key === Qt.Key_Escape) {
            if (root.view === "ai" && root.aiStreaming) root.send({ id: 0, op: "ai-cancel" })
            else if (root.query) root.setQuery("")
            else if (root.view !== "root") root.back()
            else root.dismiss()
          } else if (event.key === Qt.Key_Backspace && !root.query && root.view !== "root") {
            root.back()
          } else if (ctrl && event.key === Qt.Key_K) {
            root.openActions("item")
          } else if (ctrl && event.key === Qt.Key_Comma) {
            root.run({ type: "config" }, null)
          } else if (ctrl && !(event.modifiers & (Qt.ShiftModifier | Qt.AltModifier)) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && root.view === "root") {
            root.favoriteAt(event.key - Qt.Key_1)
          } else if (root.onWidgets && !ctrl && !(event.modifiers & Qt.ShiftModifier) && (Util.readingKey(event) === Qt.Key_Left || Util.readingKey(event) === Qt.Key_Right)) {
            root.moveWidget(Util.readingKey(event) === Qt.Key_Right ? 1 : -1)
          } else if (root.onWidgets && ctrl && (event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
            root.flipWidget(event.key === Qt.Key_Down ? 1 : -1)
          } else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_N)) {
            root.move(grid ? columns : 1)
          } else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_P)) {
            root.move(grid ? -columns : -1)
          } else if (grid && Util.readingKey(event) === Qt.Key_Right) {
            root.move(1)
          } else if (grid && Util.readingKey(event) === Qt.Key_Left) {
            root.move(-1)
          } else if (event.key === Qt.Key_PageDown) {
            root.move(grid ? columns * 4 : 6)
          } else if (event.key === Qt.Key_PageUp) {
            root.move(grid ? -columns * 4 : -6)
          } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !ctrl && !(event.modifiers & Qt.AltModifier)) {
            root.activate(false)
          } else if (event.key === Qt.Key_Tab && root.view === "root") {
            if (!root.completeKeyword()) root.quickAi()
          } else if (!root.runShortcut(event, root.itemActions)) {
            return
          }
          event.accepted = true
        }
      }

      Item {
        id: actionsKeys
        Keys.onPressed: function(event) {
          var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
          if (event.key === Qt.Key_Escape || (ctrl && event.key === Qt.Key_K)) {
            if (root.actionsQuery && event.key === Qt.Key_Escape) actionsInput.text = ""
            else root.closeActions()
          } else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_N)) {
            root.moveAction(1)
          } else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_P)) {
            root.moveAction(-1)
          } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !ctrl) {
            root.runAction(root.panelActions[root.actionsIndex])
          } else if (!root.runShortcut(event, root.panelActions)) {
            return
          }
          event.accepted = true
        }
      }

      Item {
        id: pickerKeys
        Keys.onPressed: function(event) {
          var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
          if (event.key === Qt.Key_Escape) {
            if (root.aiPickerQuery) pickerInput.text = ""
            else root.closePicker()
          } else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_N)) {
            root.movePicker(1)
          } else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_P)) {
            root.movePicker(-1)
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.choosePicker(root.aiPickerRows[root.aiPickerIndex])
          } else {
            return
          }
          event.accepted = true
        }
      }

      Item {
        id: content
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset

        Item {
          id: searchBar
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: Math.max(Style.space(60), Style.font.heading + Style.spacing.huge * 2)

          Text {
            id: searchGlyph
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.leftMargin: root.pad
            anchors.verticalCenter: parent.verticalCenter
            text: root.view === "root" ? "󰍉" : (Commons.I18n.rightToLeft ? "󰁔" : "󰁍")
            color: root.muted
            font.family: root.fontFamily
            font.pixelSize: Style.font.display

            MouseArea {
              anchors.fill: parent
              anchors.margins: -Style.spacing.md
              enabled: root.view !== "root"
              cursorShape: Qt.PointingHandCursor
              onClicked: root.back()
            }
          }

          SearchField {
            id: searchInput
            keyHandler: keyCatcher
            anchors.left: searchGlyph.right
            anchors.leftMargin: Style.spacing.xxl
            anchors.right: trailing.left
            anchors.rightMargin: root.pad
            anchors.verticalCenter: parent.verticalCenter
            color: root.foreground
            selectionColor: Style.selectionFill
            font.family: root.fontFamily
            font.pixelSize: Style.font.display
            onTextChanged: if (text !== root.query) root.setQuery(text)

            Text {
              textFormat: Text.PlainText
              anchors.fill: parent
              verticalAlignment: Text.AlignVCenter
              visible: !searchInput.text
              text: root.placeholder()
              color: root.muted
              font: searchInput.font
              elide: Text.ElideRight
            }
          }

          Row {
            id: trailing
            anchors.right: parent.right
            anchors.rightMargin: root.pad
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.spacing.lg

            PickerButton {
              visible: root.view === "ai"
              anchors.verticalCenter: parent.verticalCenter
              logo: root.aiLogos[root.aiProvider] || ""
              glyph: root.aiProvider === "pi" ? "󰏿" : "󰚩"
              label: root.modelLabel()
              open: root.aiPicker === "model"
              onClicked: root.aiPicker === "model" ? root.closePicker() : root.openPicker("model")
            }

            PickerButton {
              visible: root.view === "ai" && root.effortRows("").length > 0
              anchors.verticalCenter: parent.verticalCenter
              glyph: "󰧑"
              label: root.effortLabel()
              open: root.aiPicker === "effort"
              onClicked: root.aiPicker === "effort" ? root.closePicker() : root.openPicker("effort")
            }

            Rectangle {
              visible: root.view !== "root" && root.view !== "ai"
              anchors.verticalCenter: parent.verticalCenter
              height: chipText.implicitHeight + Style.spacing.sm * 2
              width: chipText.implicitWidth + Style.spacing.lg * 2
              radius: Style.cornerRadius
              color: root.selectedBackground

              Text {
                id: chipText
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: root.view === "chats" ? "Chat History" : root.view === "omarchy" ? Results.omarchyBreadcrumb(root.omarchyItems, root.scope) : (root.view === "clipboard" ? "Clipboard History" : (root.view === "emoji" ? "Emoji" : root.viewTitle))
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
              }
            }

            Row {
              visible: root.view === "root"
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.spacing.md

              Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: "Quick AI"
                color: root.muted
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }

              Keycaps { keys: ["Tab"]; anchors.verticalCenter: parent.verticalCenter }
            }
          }

          MouseArea {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: trailing.width + root.pad
            visible: root.view === "root"
            cursorShape: Qt.PointingHandCursor
            onClicked: root.quickAi()
          }
        }

        Rectangle {
          id: topRule
          anchors.top: searchBar.bottom
          anchors.left: parent.left
          anchors.right: parent.right
          height: Style.spacing.hairline
          color: root.hairline
        }

        Item {
          id: body
          anchors.top: topRule.bottom
          anchors.bottom: parent.bottom
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.spacing.lg
          anchors.rightMargin: Style.spacing.lg
          anchors.topMargin: Style.spacing.sm

          ListView {
            id: resultList
            visible: root.view !== "emoji" && root.view !== "ai"
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            width: root.view === "clipboard" ? Math.round(parent.width * 0.42) : parent.width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            bottomMargin: root.pillHeight + Style.spacing.xxl * 2
            model: root.rows
            delegate: Loader {
              required property var modelData
              required property int index
              width: ListView.view.width
              sourceComponent: modelData.type === "header" ? headerRow : (modelData.type === "answer" ? answerRow : (modelData.type === "widgets" ? widgetsRow : itemRow))
            }
          }

          Item {
            id: clipboardPreview
            visible: root.view === "clipboard"
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.pillHeight + Style.spacing.xxl * 2
            anchors.left: resultList.right
            anchors.right: parent.right
            anchors.leftMargin: Style.spacing.lg
            readonly property var row: root.view === "clipboard" ? root.rows[root.selectedIndex] || null : null

            Rectangle {
              anchors.left: parent.left
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              width: Style.spacing.hairline
              color: root.hairline
            }

            Flickable {
              anchors.fill: parent
              anchors.leftMargin: root.pad
              anchors.topMargin: Style.spacing.md
              visible: !!clipboardPreview.row && clipboardPreview.row.entryType === "text"
              contentHeight: previewText.paintedHeight
              clip: true
              boundsBehavior: Flickable.StopAtBounds

              Text {
                id: previewText
                textFormat: Text.PlainText
                width: parent.width
                text: (clipboardPreview.row && clipboardPreview.row.preview) || ""
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                wrapMode: Text.WrapAnywhere
              }
            }

            Image {
              anchors.fill: parent
              anchors.margins: root.pad
              visible: !!clipboardPreview.row && clipboardPreview.row.entryType === "image"
              source: clipboardPreview.row && clipboardPreview.row.entryType === "image" ? Util.fileUrl(clipboardPreview.row.path) : ""
              fillMode: Image.PreserveAspectFit
              asynchronous: true
            }
          }

          ListView {
            id: aiList
            visible: root.view === "ai"
            anchors.fill: parent
            anchors.bottomMargin: root.pillHeight + Style.spacing.xxl * 2
            clip: true
            spacing: Style.spacing.huge
            boundsBehavior: Flickable.StopAtBounds
            model: root.aiMessages
            delegate: Column {
              required property var modelData
              width: ListView.view.width
              spacing: Style.spacing.sm
              leftPadding: Style.spacing.xxl
              rightPadding: Style.spacing.xxl
              topPadding: Style.spacing.lg

              Text {
                textFormat: Text.PlainText
                text: modelData.role === "user" ? "You" : root.viewTitle
                color: root.muted
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                font.bold: true
              }

              Text {
                readonly property bool rendered: modelData.role === "assistant" && modelData.state !== "error" && !!modelData.text
                textFormat: rendered ? Text.RichText : Text.PlainText
                width: parent.width - parent.leftPadding - parent.rightPadding
                wrapMode: Text.Wrap
                onLinkActivated: function(link) { if (/^https?:\/\//.test(link)) Util.execArgv(["xdg-open", link]) }
                text: rendered ? Markdown.toHtml(modelData.text, root.markdownTheme)
                  : modelData.state === "error" ? (modelData.error || "") : (modelData.text || (modelData.state === "streaming" ? "…" : ""))
                color: modelData.state === "error" ? root.danger : (modelData.role === "user" ? root.muted : root.foreground)
                font.family: root.fontFamily
                font.pixelSize: modelData.role === "user" ? Style.font.body : Style.font.title
                lineHeight: 1.15
              }
            }
          }

          Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -root.pillHeight / 2
            visible: root.view === "ai" && root.aiMessages.length === 0
            spacing: Style.spacing.xxl

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: "󰙴"
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: Style.font.displayLarge
            }

            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: Style.spacing.md

              Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: "Send a message"
                color: root.muted
                font.family: root.fontFamily
                font.pixelSize: Style.font.title
              }

              Keycaps { keys: ["↵"]; anchors.verticalCenter: parent.verticalCenter }
            }
          }

          GridView {
            id: emojiGrid
            visible: root.view === "emoji"
            anchors.fill: parent
            anchors.bottomMargin: root.pillHeight + Style.spacing.xxl * 2
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: width / Math.max(1, Math.floor(width / root.emojiCell))
            cellHeight: root.emojiCell
            model: root.emojiRows
            delegate: Rectangle {
              required property var modelData
              required property int index
              width: emojiGrid.cellWidth
              height: emojiGrid.cellHeight
              radius: Style.cornerRadius
              color: index === root.selectedIndex ? root.selectedBackground : "transparent"

              Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: modelData.e
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
              }

              MouseArea {
                id: emojiHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: function(mouse) { if (pointerGate.moved(emojiHover, mouse)) root.selectedIndex = index }
                onClicked: { root.selectedIndex = index; root.activate(false) }
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            visible: root.view === "ai" ? false : (root.view === "emoji" ? root.emojiRows.length === 0 : root.rows.length === 0)
            text: root.view === "clipboard" && root.clipboardHistory.length === 0 ? "Nothing copied yet" : "No results"
            color: root.muted
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
          }

          Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: root.pillHeight + Style.spacing.xxl * 3
            gradient: Gradient {
              GradientStop { position: 0.0; color: Util.alpha(root.background, 0) }
              GradientStop { position: 0.55; color: Util.alpha(root.background, 0.92) }
              GradientStop { position: 1.0; color: root.background }
            }
          }
        }

        Rectangle {
          id: menuButton
          anchors.left: parent.left
          anchors.bottom: parent.bottom
          anchors.margins: Style.spacing.xxl
          width: root.pillHeight
          height: root.pillHeight
          radius: height / 2
          color: menuHover.containsMouse || (root.actionsOpen && root.actionsMode === "menu") ? Qt.lighter(root.surface, 1.2) : root.surface
          border.color: root.hairline
          border.width: Style.spacing.hairline

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "󰍜"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.iconLarge
          }

          MouseArea {
            id: menuHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.actionsOpen && root.actionsMode === "menu" ? root.closeActions() : root.openActions("menu")
          }
        }

        Rectangle {
          visible: root.updateAvailable
          anchors.left: menuButton.right
          anchors.leftMargin: Style.spacing.md
          anchors.verticalCenter: menuButton.verticalCenter
          width: updateRow.implicitWidth + Style.spacing.huge * 2
          height: root.pillHeight
          radius: height / 2
          color: updateHover.containsMouse ? Qt.lighter(root.surface, 1.2) : root.surface
          border.color: root.hairline
          border.width: Style.spacing.hairline

          Row {
            id: updateRow
            anchors.centerIn: parent
            spacing: Style.spacing.md

            Text {
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              text: "󰇚"
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.iconLarge
            }

            Text {
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              text: "Update available"
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }
          }

          MouseArea {
            id: updateHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.run({ type: "update" })
          }
        }

        Rectangle {
          id: footerPill
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.margins: Style.spacing.xxl
          height: root.pillHeight
          width: pillRow.implicitWidth + Style.spacing.huge * 2
          radius: height / 2
          color: root.surface
          border.color: root.hairline
          border.width: Style.spacing.hairline

          Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: Style.spacing.huge

            Row {
              visible: !!root.primaryAction
              spacing: Style.spacing.md
              anchors.verticalCenter: parent.verticalCenter

              Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                readonly property bool confirming: !!root.pendingConfirm && !!root.selectedRow && root.pendingConfirm === root.selectedRow.key
                text: confirming ? "Confirm " + root.selectedRow.title : (root.primaryAction ? root.primaryAction.title : "")
                color: confirming ? root.danger : root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }

              Keycaps { keys: ["↵"]; anchors.verticalCenter: parent.verticalCenter }
            }

            Rectangle {
              visible: !!root.primaryAction
              width: Style.spacing.hairline
              height: root.pillHeight * 0.45
              anchors.verticalCenter: parent.verticalCenter
              color: root.hairline
            }

            Row {
              spacing: Style.spacing.md
              anchors.verticalCenter: parent.verticalCenter

              Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: "Actions"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }

              Keycaps { keys: ["Ctrl", "K"]; anchors.verticalCenter: parent.verticalCenter }
            }
          }

          MouseArea {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width / 2
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activate(false)
          }

          MouseArea {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width / 2
            cursorShape: Qt.PointingHandCursor
            onClicked: root.actionsOpen && root.actionsMode === "item" ? root.closeActions() : root.openActions("item")
          }
        }

        MouseArea {
          anchors.fill: parent
          z: 5
          visible: root.aiPicker !== "" || root.actionsOpen
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          onPressed: function(mouse) {
            root.closePicker()
            root.closeActions()
          }
        }

        Rectangle {
          id: pickerPanel
          visible: root.aiPicker !== ""
          z: 10
          anchors.top: searchBar.bottom
          anchors.right: parent.right
          anchors.rightMargin: Style.spacing.xxl
          width: Math.min(Style.space(380), parent.width * 0.55)
          height: Math.min(parent.height * 0.62, pickerSearch.height + pickerList.contentHeight + Style.spacing.lg * 2)
          radius: Math.max(Style.cornerRadius, Style.space(10))
          color: root.surface
          border.color: root.hairline
          border.width: Style.spacing.hairline
          clip: true

          MouseArea { anchors.fill: parent; onClicked: {} }

          Item {
            id: pickerSearch
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.max(Style.space(44), Style.font.title + Style.spacing.xxl * 2)

            SearchField {
              id: pickerInput
              keyHandler: pickerKeys
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: Style.spacing.huge
              anchors.rightMargin: Style.spacing.huge
              anchors.verticalCenter: parent.verticalCenter
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.title
              onTextChanged: {
                root.aiPickerQuery = text
                root.aiPickerIndex = root.firstPickerRow(0, 1)
              }

              Text {
                textFormat: Text.PlainText
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: !pickerInput.text
                text: "Search…"
                color: root.muted
                font: pickerInput.font
              }
            }

            Rectangle {
              anchors.bottom: parent.bottom
              anchors.left: parent.left
              anchors.right: parent.right
              height: Style.spacing.hairline
              color: root.hairline
            }
          }

          ListView {
            id: pickerList
            anchors.top: pickerSearch.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Style.spacing.md
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.aiPickerRows
            delegate: Item {
              id: pickerRow
              required property var modelData
              required property int index
              readonly property bool choosable: modelData.type === "model" || modelData.type === "effort"
              readonly property bool current: modelData.type === "model"
                ? modelData.provider === root.aiProvider && !!root.aiCurrentModel && root.aiCurrentModel.id === modelData.id
                : modelData.type === "effort" && modelData.value === root.effectiveEffort()
              width: ListView.view.width
              height: modelData.type === "header" ? root.headerRowHeight + Style.spacing.sm : (modelData.type === "note" ? Style.space(28) : root.rowHeight)

              Text {
                visible: pickerRow.modelData.type === "header" || pickerRow.modelData.type === "note"
                textFormat: Text.PlainText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.spacing.lg
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Style.spacing.sm
                text: pickerRow.modelData.title || ""
                color: pickerRow.modelData.type === "note" ? root.danger : root.muted
                font.family: root.fontFamily
                font.pixelSize: pickerRow.modelData.type === "note" ? Style.font.caption : Style.font.body
                font.bold: pickerRow.modelData.type === "header"
                elide: Text.ElideRight
              }

              Rectangle {
                visible: pickerRow.choosable
                anchors.fill: parent
                radius: Style.cornerRadius
                color: pickerRow.index === root.aiPickerIndex ? root.selectedBackground : "transparent"

                ProviderLogo {
                  id: rowLogo
                  visible: pickerRow.modelData.type === "model"
                  anchors.left: parent.left
                  anchors.leftMargin: Style.spacing.lg
                  anchors.verticalCenter: parent.verticalCenter
                  provider: pickerRow.modelData.provider || ""
                }

                Text {
                  textFormat: Text.PlainText
                  anchors.left: rowLogo.visible ? rowLogo.right : parent.left
                  anchors.leftMargin: Style.spacing.lg
                  anchors.right: favoriteStar.visible ? favoriteStar.left : checkMark.left
                  anchors.verticalCenter: parent.verticalCenter
                  text: pickerRow.modelData.title || ""
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                  elide: Text.ElideRight
                }

                Text {
                  id: favoriteStar
                  anchors.right: checkMark.left
                  anchors.rightMargin: Style.spacing.md
                  anchors.verticalCenter: parent.verticalCenter
                  visible: !!pickerRow.modelData.favorite
                  text: "󰓎"
                  color: "#FF9F0A"
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }

                Text {
                  id: checkMark
                  anchors.right: parent.right
                  anchors.rightMargin: Style.spacing.lg
                  anchors.verticalCenter: parent.verticalCenter
                  text: pickerRow.current ? "󰄬" : ""
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onEntered: root.aiPickerIndex = pickerRow.index
                  onClicked: root.choosePicker(pickerRow.modelData)
                }
              }
            }
          }
        }

        Rectangle {
          id: actionsPanel
          z: 10
          visible: root.actionsOpen
          anchors.bottom: footerPill.top
          anchors.bottomMargin: Style.spacing.lg
          anchors.right: root.actionsMode === "item" ? parent.right : undefined
          anchors.left: root.actionsMode === "menu" ? parent.left : undefined
          anchors.leftMargin: Style.spacing.xxl
          anchors.rightMargin: Style.spacing.xxl
          width: Math.min(Style.space(380), parent.width * 0.55)
          height: Math.min(parent.height * 0.7, actionsHeader.height + actionList.contentHeight + actionsFilter.height + Style.spacing.lg * 2)
          radius: Math.max(Style.cornerRadius, Style.space(10))
          color: root.surface
          border.color: root.hairline
          border.width: Style.spacing.hairline
          clip: true

          MouseArea { anchors.fill: parent; onClicked: {} }

          Text {
            id: actionsHeader
            textFormat: Text.PlainText
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: Style.spacing.lg
            anchors.leftMargin: Style.spacing.huge
            anchors.rightMargin: Style.spacing.huge
            height: implicitHeight + Style.spacing.md
            text: root.actionsMode === "menu" ? ("Tinycast" + (root.version ? " v" + root.version : "")) : (root.selectedEmoji ? root.selectedEmoji.e : (root.selectedRow ? root.selectedRow.title : ""))
            color: root.muted
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }

          ListView {
            id: actionList
            anchors.top: actionsHeader.bottom
            anchors.bottom: actionsFilter.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Style.spacing.md
            anchors.rightMargin: Style.spacing.md
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.panelActions
            delegate: Item {
              id: actionRow
              required property var modelData
              required property int index
              readonly property bool separator: modelData.type === "separator"
              readonly property bool selected: index === root.actionsIndex
              width: ListView.view.width
              height: separator ? Style.spacing.lg * 2 + Style.spacing.hairline : root.rowHeight

              Rectangle {
                visible: actionRow.separator
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.spacing.lg
                anchors.rightMargin: Style.spacing.lg
                height: Style.spacing.hairline
                color: root.hairline
              }

              Rectangle {
                visible: !actionRow.separator
                anchors.fill: parent
                radius: Style.cornerRadius
                color: actionRow.selected ? root.selectedBackground : "transparent"

                Text {
                  id: actionGlyph
                  textFormat: Text.PlainText
                  anchors.left: parent.left
                  anchors.leftMargin: Style.spacing.lg
                  anchors.verticalCenter: parent.verticalCenter
                  width: Style.font.iconLarge + Style.spacing.sm
                  text: actionRow.modelData.glyph || ""
                  color: actionRow.modelData.destructive ? root.danger : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.iconLarge
                }

                Text {
                  textFormat: Text.PlainText
                  anchors.left: actionGlyph.right
                  anchors.leftMargin: Style.spacing.lg
                  anchors.right: actionKeys.left
                  anchors.rightMargin: Style.spacing.lg
                  anchors.verticalCenter: parent.verticalCenter
                  text: actionRow.modelData.title || ""
                  color: actionRow.modelData.destructive ? root.danger : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                  elide: Text.ElideRight
                }

                Keycaps {
                  id: actionKeys
                  anchors.right: parent.right
                  anchors.rightMargin: Style.spacing.lg
                  anchors.verticalCenter: parent.verticalCenter
                  keys: actionRow.modelData.keys || []
                }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onEntered: root.actionsIndex = actionRow.index
                  onClicked: root.runAction(actionRow.modelData)
                }
              }
            }
          }

          Item {
            id: actionsFilter
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.max(Style.space(44), Style.font.title + Style.spacing.xxl * 2)

            Rectangle {
              anchors.top: parent.top
              anchors.left: parent.left
              anchors.right: parent.right
              height: Style.spacing.hairline
              color: root.hairline
            }

            SearchField {
              id: actionsInput
              keyHandler: actionsKeys
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.leftMargin: Style.spacing.huge
              anchors.rightMargin: Style.spacing.huge
              anchors.verticalCenter: parent.verticalCenter
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.title
              onTextChanged: {
                root.actionsQuery = text
                root.actionsIndex = root.firstAction(0, 1)
              }

              Text {
                textFormat: Text.PlainText
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: !actionsInput.text
                text: "Search for actions…"
                color: root.muted
                font: actionsInput.font
              }
            }
          }
        }
      }
    }
  }

  component SearchField: TextInput {
    id: field
    property Item keyHandler: null
    property bool caretOn: true
    focus: true
    clip: true
    selectByMouse: true
    selectionColor: Style.selectionFill
    selectedTextColor: Commons.Color.menu.text
    Keys.priority: Keys.BeforeItem
    Keys.forwardTo: keyHandler ? [keyHandler] : []
    Keys.onPressed: function(event) {
      if (event.modifiers & (Qt.AltModifier | Qt.MetaModifier)) event.accepted = true
    }
    onTextChanged: caretBlink.kick()
    onCursorPositionChanged: caretBlink.kick()

    cursorDelegate: Rectangle {
      width: Math.max(2, Style.space(2))
      color: Commons.Color.accent
      visible: field.activeFocus && field.caretOn
    }

    Timer {
      id: caretBlink
      interval: 530
      repeat: true
      running: field.activeFocus && Style.duration(530) > 0
      onRunningChanged: field.caretOn = true
      onTriggered: field.caretOn = !field.caretOn
      function kick() {
        field.caretOn = true
        if (running) { stop(); start() }
      }
    }
  }

  component ProviderLogo: Item {
    property string provider: ""
    width: Style.font.iconLarge + Style.spacing.xs
    height: width

    Image {
      anchors.fill: parent
      visible: !!root.aiLogos[parent.provider]
      source: root.aiLogos[parent.provider] ? Qt.resolvedUrl(root.aiLogos[parent.provider]) : ""
      sourceSize.width: width * 2
      sourceSize.height: height * 2
      fillMode: Image.PreserveAspectFit
    }

    Text {
      anchors.centerIn: parent
      visible: !root.aiLogos[parent.provider]
      text: parent.provider === "pi" ? "󰏿" : "󰚩"
      color: Commons.Color.menu.text
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.iconLarge
    }
  }

  component PickerButton: Rectangle {
    id: button
    property string logo: ""
    property string glyph: ""
    property string label: ""
    property bool open: false
    signal clicked()
    height: Math.max(Style.space(34), Style.font.title + Style.spacing.lg * 2)
    width: buttonRow.implicitWidth + Style.spacing.xxl * 2
    radius: Math.max(Style.cornerRadius, Style.space(8))
    color: open || buttonHover.containsMouse ? Util.alpha(Commons.Color.menu.text, 0.08) : "transparent"

    Row {
      id: buttonRow
      anchors.centerIn: parent
      spacing: Style.spacing.md

      Item {
        width: Style.font.iconLarge
        height: width
        anchors.verticalCenter: parent.verticalCenter

        Image {
          anchors.fill: parent
          visible: button.logo !== ""
          source: button.logo ? Qt.resolvedUrl(button.logo) : ""
          sourceSize.width: width * 2
          sourceSize.height: height * 2
          fillMode: Image.PreserveAspectFit
        }

        Text {
          anchors.centerIn: parent
          visible: button.logo === ""
          text: button.glyph
          color: Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.iconLarge
        }
      }

      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        text: button.label
        color: Commons.Color.menu.text
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.title
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: button.open ? "󰅃" : "󰅀"
        color: Util.alpha(Commons.Color.menu.text, 0.6)
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
      }
    }

    MouseArea {
      id: buttonHover
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: button.clicked()
    }
  }

  component Keycaps: Row {
    id: caps
    property var keys: []
    spacing: Style.spacing.xs

    Repeater {
      model: caps.keys.length > 0 ? [caps.keys.join("+")] : []

      Rectangle {
        required property var modelData
        height: Math.max(Style.space(22), Style.font.caption + Style.spacing.md * 2)
        width: Math.max(height, capText.implicitWidth + Style.spacing.md * 2)
        radius: Math.max(Style.cornerRadius, Style.space(5))
        color: "transparent"
        border.color: Util.alpha(Commons.Color.menu.text, 0.22)
        border.width: Style.spacing.hairline

        Text {
          id: capText
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: parent.modelData
          color: Util.alpha(Commons.Color.menu.text, 0.6)
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
        }
      }
    }
  }

  component WidgetCard: Rectangle {
    id: widgetCard
    property int rowIndex: -1
    property int slotIndex: 0
    property bool active: false
    readonly property var slot: root.widgetSlots[slotIndex] || []
    readonly property string widget: root.widgetAt(slotIndex)
    radius: Math.max(Style.cornerRadius, Style.space(10))
    color: Util.alpha(root.foreground, widgetCard.active ? 0.08 : 0.04)
    border.color: widgetCard.active ? Util.alpha(root.foreground, 0.45) : "transparent"
    border.width: Math.max(1, Style.spacing.hairline)

    onWidgetChanged: flipIn.restart()

    MouseArea {
      id: cardHover
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      onPositionChanged: function(mouse) { if (pointerGate.moved(cardHover, mouse)) root.selectWidget(widgetCard.rowIndex, widgetCard.slotIndex) }
      onClicked: function(mouse) {
        root.selectWidget(widgetCard.rowIndex, widgetCard.slotIndex)
        if (mouse.button === Qt.RightButton) root.openActions("item")
        else root.activate(false)
      }
    }

    Loader {
      id: widgetContent
      anchors.fill: parent
      anchors.leftMargin: Style.spacing.xxl
      anchors.rightMargin: widgetCard.slot.length > 1 ? Style.spacing.xxl * 2 : Style.spacing.xxl
      anchors.topMargin: Style.spacing.lg
      anchors.bottomMargin: Style.spacing.lg
      sourceComponent: ({
        "now-playing": nowPlayingWidget,
        "ai-usage": usageWidget,
        battery: batteryWidget,
        clocks: clocksWidget,
        weather: weatherWidget,
        stocks: stocksWidget
      })[widgetCard.widget] || null
      transform: Translate { id: flipShift }
    }

    ParallelAnimation {
      id: flipIn
      NumberAnimation { target: widgetContent; property: "opacity"; from: 0; to: 1; duration: Style.duration(160); easing.type: Easing.OutCubic }
      NumberAnimation { target: flipShift; property: "y"; from: Style.space(6); to: 0; duration: Style.duration(160); easing.type: Easing.OutCubic }
    }

    Column {
      visible: widgetCard.slot.length > 1
      anchors.right: parent.right
      anchors.rightMargin: Style.spacing.lg
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(4)

      Repeater {
        model: widgetCard.slot.length
        Rectangle {
          required property int index
          width: Style.space(4)
          height: width
          radius: width / 2
          color: widgetCard.slot[index] === widgetCard.widget ? root.foreground : Util.alpha(root.foreground, 0.3)
        }
      }
    }
  }

  component WidgetButton: Text {
    id: widgetButton
    property bool available: true
    signal clicked()
    textFormat: Text.PlainText
    color: !widgetButton.available ? Util.alpha(root.foreground, 0.3) : (buttonArea.containsMouse ? root.foreground : Util.alpha(root.foreground, 0.75))
    font.family: root.fontFamily
    font.pixelSize: Style.font.iconLarge

    MouseArea {
      id: buttonArea
      anchors.fill: parent
      anchors.margins: -Style.spacing.xs
      hoverEnabled: true
      cursorShape: widgetButton.available ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: if (widgetButton.available) widgetButton.clicked()
    }
  }

  component WidgetLine: Item {
    property alias label: lineLabel.text
    property alias value: lineValue.text
    property color valueColor: root.foreground
    width: parent ? parent.width : 0
    height: lineLabel.implicitHeight

    Text {
      id: lineLabel
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.right: lineValue.left
      anchors.rightMargin: Style.spacing.md
      color: root.muted
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      elide: Text.ElideRight
    }

    Text {
      id: lineValue
      textFormat: Text.PlainText
      anchors.right: parent.right
      color: parent.valueColor
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
    }
  }

  Component {
    id: widgetsRow

    Item {
      id: strip
      readonly property int rowIndex: parent ? parent.index : -1
      readonly property bool selected: rowIndex === root.selectedIndex
      height: root.widgetHeight + Style.spacing.md

      Row {
        id: cards
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: root.widgetHeight
        spacing: Style.spacing.md

        Repeater {
          model: root.widgetSlots.length

          WidgetCard {
            required property int index
            rowIndex: strip.rowIndex
            slotIndex: index
            active: strip.selected && Math.min(root.widgetIndex, root.widgetSlots.length - 1) === index
            width: (cards.width - cards.spacing * (root.widgetSlots.length - 1)) / root.widgetSlots.length
            height: cards.height
          }
        }
      }
    }
  }

  Component {
    id: nowPlayingWidget

    Item {
      id: nowPlaying
      readonly property var player: root.mediaPlayer
      readonly property string art: root.opened && nowPlaying.player ? String(nowPlaying.player.trackArtUrl || "") : ""
      readonly property real progress: nowPlaying.player && nowPlaying.player.length > 0 ? Math.min(1, nowPlaying.player.position / nowPlaying.player.length) : 0

      Rectangle {
        id: artBox
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: parent.height
        height: width
        radius: Math.max(Style.cornerRadius, Style.space(6))
        color: Util.alpha(root.foreground, 0.08)
        clip: true

        Image {
          id: artImage
          anchors.fill: parent
          visible: artImage.status === Image.Ready
          source: nowPlaying.art
          sourceSize.width: width * Screen.devicePixelRatio
          sourceSize.height: height * Screen.devicePixelRatio
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
        }

        Text {
          anchors.centerIn: parent
          visible: !artImage.visible
          text: "󰝚"
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: Style.font.iconLarge
        }
      }

      Column {
        anchors.left: artBox.right
        anchors.leftMargin: Style.spacing.xxl
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.spacing.xs

        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: nowPlaying.player ? (nowPlaying.player.trackTitle || nowPlaying.player.identity || "") : ""
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          visible: text !== ""
          text: nowPlaying.player ? (nowPlaying.player.trackArtist || "") : ""
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }

        Item {
          width: parent.width
          height: controls.height

          Row {
            id: controls
            spacing: Style.spacing.lg

            WidgetButton {
              text: "󰒮"
              available: !!nowPlaying.player && nowPlaying.player.canGoPrevious
              onClicked: root.media("previous")
            }

            WidgetButton {
              text: nowPlaying.player && nowPlaying.player.isPlaying ? "󰏤" : "󰐊"
              available: !!nowPlaying.player && nowPlaying.player.canTogglePlaying
              onClicked: root.media("toggle")
            }

            WidgetButton {
              text: "󰒭"
              available: !!nowPlaying.player && nowPlaying.player.canGoNext
              onClicked: root.media("next")
            }
          }

          Rectangle {
            visible: !!nowPlaying.player && nowPlaying.player.length > 0
            anchors.left: controls.right
            anchors.leftMargin: Style.spacing.lg
            anchors.right: parent.right
            anchors.verticalCenter: controls.verticalCenter
            height: Math.max(2, Style.space(3))
            radius: height / 2
            color: Util.alpha(root.foreground, 0.15)

            Rectangle {
              width: parent.width * nowPlaying.progress
              height: parent.height
              radius: parent.radius
              color: root.foreground
            }
          }
        }
      }
    }
  }

  Component {
    id: usageWidget

    Item {
      Column {
        id: usageRows
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: Style.spacing.sm

        Repeater {
          model: root.widgetData.usage || []

          Item {
            required property var modelData
            width: usageRows.width
            height: usageName.implicitHeight

            Text {
              id: usageName
              textFormat: Text.PlainText
              width: parent.width * 0.34
              text: modelData.name
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              elide: Text.ElideRight
            }

            Rectangle {
              anchors.left: usageName.right
              anchors.leftMargin: Style.spacing.md
              anchors.right: usagePercent.left
              anchors.rightMargin: Style.spacing.md
              anchors.verticalCenter: parent.verticalCenter
              height: Math.max(2, Style.space(4))
              radius: height / 2
              color: Util.alpha(root.foreground, 0.12)

              Rectangle {
                width: parent.width * modelData.percent
                height: parent.height
                radius: parent.radius
                color: modelData.percent >= 0.9 ? root.danger : root.foreground
              }
            }

            Text {
              id: usagePercent
              textFormat: Text.PlainText
              anchors.right: parent.right
              width: Style.space(40)
              horizontalAlignment: Text.AlignRight
              text: Math.round(modelData.percent * 100) + "%"
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }
          }
        }
      }
    }
  }

  Component {
    id: clocksWidget

    Item {
      Column {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: Style.spacing.xs

        Repeater {
          model: root.widgetData.clocks || []
          WidgetLine { required property var modelData; label: modelData.label; value: modelData.time }
        }
      }
    }
  }

  Component {
    id: batteryWidget

    Item {
      id: batteryCard
      readonly property var device: root.battery
      readonly property bool charging: !!batteryCard.device && batteryCard.device.state === UPowerDeviceState.Charging
      readonly property bool full: !!batteryCard.device && batteryCard.device.state === UPowerDeviceState.FullyCharged
      readonly property int seconds: !batteryCard.device ? 0 : (batteryCard.charging ? batteryCard.device.timeToFull : batteryCard.device.timeToEmpty)

      function duration(total) {
        var minutes = Math.round(total / 60)
        return Math.floor(minutes / 60) + "h " + (minutes % 60) + "m"
      }

      Text {
        id: batteryLevel
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: batteryCard.device ? Math.round(batteryCard.device.percentage * 100) + "%" : ""
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.display
      }

      Column {
        anchors.left: batteryLevel.right
        anchors.leftMargin: Style.spacing.xxl
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter

        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: batteryCard.full ? "󰁹 Full" : (batteryCard.charging ? "󰂄 Charging" : "󰁹 Battery")
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          visible: !batteryCard.full && batteryCard.seconds > 0
          text: batteryCard.duration(batteryCard.seconds) + (batteryCard.charging ? " to full" : " left")
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }
      }
    }
  }

  Component {
    id: weatherWidget

    Item {
      id: weatherCard
      readonly property var weather: root.widgetData.weather || null
      readonly property bool ready: !!weatherCard.weather && !weatherCard.weather.error

      Text {
        textFormat: Text.PlainText
        visible: !weatherCard.ready
        anchors.fill: parent
        verticalAlignment: Text.AlignVCenter
        text: weatherCard.weather ? weatherCard.weather.error : "Loading weather…"
        color: root.muted
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        wrapMode: Text.Wrap
        elide: Text.ElideRight
      }

      Text {
        id: temperature
        textFormat: Text.PlainText
        visible: weatherCard.ready
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: weatherCard.ready ? weatherCard.weather.temperature + "°" : ""
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.display
      }

      Column {
        visible: weatherCard.ready
        anchors.left: temperature.right
        anchors.leftMargin: Style.spacing.xxl
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter

        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: weatherCard.ready ? weatherCard.weather.glyph + " " + weatherCard.weather.place : ""
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          width: parent.width
          text: weatherCard.ready ? [weatherCard.weather.condition, "H" + weatherCard.weather.high + "° L" + weatherCard.weather.low + "°"].filter(function(part) { return part }).join(" · ") : ""
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }
      }
    }
  }

  Component {
    id: stocksWidget

    Item {
      id: stocksCard
      readonly property var quotes: root.widgetData.stocks || []
      readonly property var first: stocksCard.quotes[0] || ({ closes: [] })

      function trendColor(change) {
        return change > 0 ? root.up : (change < 0 ? root.danger : root.muted)
      }

      function changeText(change) {
        return (change > 0 ? "+" : "") + Number(change).toFixed(2) + "%"
      }

      Column {
        visible: stocksCard.quotes.length > 1
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: Style.spacing.xs

        Repeater {
          model: stocksCard.quotes

          Item {
            required property var modelData
            width: parent.width
            height: symbolText.implicitHeight

            Text {
              id: symbolText
              textFormat: Text.PlainText
              text: modelData.label
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }

            Text {
              id: changeText
              textFormat: Text.PlainText
              anchors.right: parent.right
              text: stocksCard.changeText(modelData.change)
              color: stocksCard.trendColor(modelData.change)
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }

            Text {
              textFormat: Text.PlainText
              anchors.right: changeText.left
              anchors.rightMargin: Style.spacing.md
              text: modelData.price
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }
          }
        }
      }

      Item {
        visible: stocksCard.quotes.length === 1
        anchors.fill: parent

        WidgetLine {
          id: quoteLine
          anchors.top: parent.top
          label: stocksCard.first.label || ""
          value: (stocksCard.first.price || "") + "  " + stocksCard.changeText(stocksCard.first.change || 0)
          valueColor: stocksCard.trendColor(stocksCard.first.change || 0)
        }

        Canvas {
          id: sparkline
          anchors.top: quoteLine.bottom
          anchors.topMargin: Style.spacing.md
          anchors.bottom: parent.bottom
          anchors.left: parent.left
          anchors.right: parent.right
          property var points: stocksCard.first.closes || []
          property color stroke: stocksCard.trendColor(stocksCard.first.change || 0)
          onPointsChanged: requestPaint()
          onStrokeChanged: requestPaint()
          onWidthChanged: requestPaint()
          onHeightChanged: requestPaint()
          onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            if (points.length < 2) return
            var low = Math.min.apply(null, points)
            var span = Math.max.apply(null, points) - low || 1
            ctx.strokeStyle = stroke
            ctx.lineWidth = Math.max(1, Style.space(1.5))
            ctx.beginPath()
            for (var i = 0; i < points.length; i++) {
              var x = i / (points.length - 1) * width
              var y = height - (points[i] - low) / span * (height - ctx.lineWidth) - ctx.lineWidth / 2
              if (i === 0) ctx.moveTo(x, y)
              else ctx.lineTo(x, y)
            }
            ctx.stroke()
          }
        }
      }
    }
  }

  Component {
    id: headerRow

    Item {
      readonly property var row: parent ? parent.modelData : ({})
      height: row.title ? root.headerRowHeight : 0

      Text {
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.leftMargin: Style.spacing.xxl
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.spacing.sm
        text: parent.row.title || ""
        color: root.muted
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
      }
    }
  }

  Component {
    id: answerRow

    Rectangle {
      id: answer
      readonly property var row: parent ? parent.modelData : ({})
      readonly property int rowIndex: parent ? parent.index : -1
      readonly property bool selected: rowIndex === root.selectedIndex
      readonly property bool hasInput: !!row.input
      readonly property color trendColor: row.trend === "up" ? root.up : (row.trend === "down" ? root.danger : root.muted)
      height: root.answerHeight + Style.spacing.sm
      color: "transparent"

      Rectangle {
        anchors.fill: parent
        anchors.bottomMargin: Style.spacing.sm
        radius: Style.cornerRadius
        color: answer.selected ? root.selectedBackground : Util.alpha(root.foreground, 0.03)

        Item {
          visible: answer.hasInput
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          width: parent.width / 2

          Column {
            anchors.centerIn: parent
            width: parent.width - root.pad * 2
            spacing: Style.spacing.sm

            Text {
              textFormat: Text.PlainText
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: answer.row.input || ""
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.display
              fontSizeMode: Text.HorizontalFit
              minimumPixelSize: Style.font.title
              elide: Text.ElideRight
            }

            Text {
              textFormat: Text.PlainText
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              visible: text.length > 0
              text: answer.row.inputCaption || ""
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }
          }
        }

        Text {
          textFormat: Text.PlainText
          visible: answer.hasInput
          anchors.centerIn: parent
          text: Commons.I18n.rightToLeft ? "󰁍" : "󰁔"
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: Style.font.iconLarge
        }

        Item {
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          width: answer.hasInput ? parent.width / 2 : parent.width

          Column {
            anchors.centerIn: parent
            width: parent.width - root.pad * 2
            spacing: Style.spacing.sm

            Text {
              textFormat: Text.PlainText
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: answer.row.title || ""
              color: answer.selected ? root.selectedText : root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.display
              font.bold: true
              fontSizeMode: Text.HorizontalFit
              minimumPixelSize: Style.font.title
              elide: Text.ElideRight
            }

            Text {
              textFormat: Text.PlainText
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              visible: text.length > 0
              text: answer.row.subtitle || ""
              color: answer.trendColor
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }
          }
        }

        MouseArea {
          id: answerHover
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onPositionChanged: function(mouse) { if (pointerGate.moved(answerHover, mouse)) root.selectedIndex = answer.rowIndex }
          onClicked: { root.selectedIndex = answer.rowIndex; root.activate(false) }
        }
      }
    }
  }

  Component {
    id: itemRow

    Rectangle {
      id: item
      readonly property var row: parent ? parent.modelData : ({})
      readonly property int rowIndex: parent ? parent.index : -1
      readonly property bool selected: rowIndex === root.selectedIndex
      height: root.rowHeight + Style.spacing.md
      radius: Style.cornerRadius
      color: selected ? root.selectedBackground : "transparent"

      Item {
        id: iconBox
        anchors.left: parent.left
        anchors.leftMargin: Style.spacing.xxl
        anchors.verticalCenter: parent.verticalCenter
        width: Style.font.display + Style.spacing.sm
        height: width

        Image {
          anchors.fill: parent
          visible: !!item.row.icon
          source: item.row.icon && root.appLibrary ? root.appLibrary.iconSource(item.row.icon) : ""
          sourceSize.width: width * Screen.devicePixelRatio
          sourceSize.height: height * Screen.devicePixelRatio
          fillMode: Image.PreserveAspectFit
          asynchronous: true
        }

        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          visible: !item.row.icon
          text: item.row.glyph || ""
          color: item.selected ? root.selectedText : root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.iconLarge
        }

        Rectangle {
          visible: !!item.row.running
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.top: parent.bottom
          anchors.topMargin: Style.spacing.xxs
          width: Style.space(4)
          height: width
          radius: width / 2
          color: root.muted
        }
      }

      Text {
        id: titleText
        textFormat: Text.PlainText
        anchors.left: iconBox.right
        anchors.leftMargin: Style.spacing.xxl
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, parent.width * 0.55)
        text: item.row.title || ""
        color: item.selected ? root.selectedText : root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        elide: Text.ElideRight
      }

      Text {
        textFormat: Text.PlainText
        anchors.left: titleText.right
        anchors.leftMargin: Style.spacing.lg
        anchors.right: trailingInfo.left
        anchors.rightMargin: Style.spacing.lg
        anchors.verticalCenter: parent.verticalCenter
        text: item.row.subtitle || ""
        color: root.muted
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        elide: Text.ElideRight
      }

      Item {
        id: trailingInfo
        anchors.right: parent.right
        anchors.rightMargin: Style.spacing.xxl
        anchors.verticalCenter: parent.verticalCenter
        width: item.row.shortcut ? shortcutCaps.width : typeLabel.implicitWidth
        height: parent.height

        Keycaps {
          id: shortcutCaps
          visible: !!item.row.shortcut
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          keys: item.row.shortcut ? item.row.shortcut.split(" ") : []
        }

        Text {
          id: typeLabel
          textFormat: Text.PlainText
          visible: !item.row.shortcut
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          text: item.row.label || ""
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
        }
      }

      MouseArea {
        id: rowHover
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: function(mouse) { if (pointerGate.moved(rowHover, mouse)) root.selectedIndex = item.rowIndex }
        onClicked: function(mouse) {
          root.selectedIndex = item.rowIndex
          if (mouse.button === Qt.RightButton) root.openActions("item")
          else root.activate(false)
        }
      }
    }
  }
}
