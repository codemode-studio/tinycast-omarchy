import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Results.js" as Results

Item {
  id: settings

  property var app: null
  property bool shown: false
  property string page: "general"
  property string pageFilter: ""
  property string listFilter: ""
  property var binds: []
  property string editing: ""
  property var draft: ({})

  readonly property var config: app ? app.settings : ({})
  readonly property var meta: app ? app.settingsMeta : ({})
  readonly property var features: (config && config.features) || ({})
  readonly property var items: (config && config.items) || ({})
  readonly property var widgets: (config && config.widgets) || ({})

  readonly property color background: Qt.rgba(Commons.Color.menu.background.r, Commons.Color.menu.background.g, Commons.Color.menu.background.b, 1)
  readonly property color sidebar: Qt.darker(settings.background, 1.15)
  readonly property color surface: Qt.lighter(settings.background, 1.3)
  readonly property color foreground: Commons.Color.menu.text
  readonly property color muted: Util.alpha(Commons.Color.menu.text, 0.55)
  readonly property color hairline: Util.alpha(Commons.Color.menu.text, 0.1)
  readonly property color accent: Commons.Color.accent
  readonly property color danger: Commons.Color.urgent
  readonly property string fontFamily: Style.font.family
  readonly property int rowHeight: Math.max(Style.space(52), Style.font.title + Style.spacing.xxl * 2)
  readonly property int fieldWidth: Style.space(150)

  readonly property var pages: [
    { id: "general", color: "#8E8E93", title: "General", glyph: "󰒓", group: "General" },
    { id: "applications", color: "#0A84FF", title: "Applications", glyph: "󰀻", group: "Launcher" },
    { id: "commands", color: "#48484A", title: "Commands", glyph: "󰆍", group: "Launcher" },
    { id: "quicklinks", color: "#2F7CF6", title: "Quicklinks", glyph: "󰌹", group: "Launcher" },
    { id: "snippets", color: "#A2845E", title: "Snippets", glyph: "󰪸", group: "Launcher" },
    { id: "fallbacks", color: "#8E8E93", title: "Fallbacks", glyph: "󰖟", group: "Launcher" },
    { id: "widgets", color: "#FF6B3D", title: "Widgets", glyph: "󰕮", group: "Launcher" },
    { id: "providers", color: "#E8457A", title: "AI Providers", glyph: "󰚩", group: "Features" },
    { id: "clipboard", color: "#8E5CF7", title: "Clipboard", glyph: "󰅇", group: "Features" },
    { id: "calculator", color: "#FF9F0A", title: "Calculator", glyph: "󰃬", group: "Features" },
    { id: "window", color: "#2FB5A5", title: "Window Management", glyph: "󰖯", group: "Features" },
    { id: "workspaces", color: "#5E5CE6", title: "Workspaces", glyph: "󱇙", group: "Features" },
    { id: "omarchy", color: "#30B94D", title: "Omarchy", glyph: "󱓞", group: "Features" },
    { id: "about", color: "#8E8E93", title: "About", glyph: "󰋽", group: "Tinycast" }
  ]
  readonly property var visiblePages: settings.pages.filter(function(p) {
    return !settings.pageFilter || p.title.toLowerCase().indexOf(settings.pageFilter.toLowerCase()) >= 0
  })
  readonly property var currentPage: settings.pages.filter(function(p) { return p.id === settings.page })[0] || settings.pages[0]
  readonly property color pageColor: settings.currentPage.color

  readonly property var placedWidgets: settings.widgets.slots || []
  readonly property var widgetCatalog: [
    { id: "weather", title: "Weather", glyph: "󰖕", tint: "#3D9BFF", description: "Hourly forecast from Open-Meteo, fetched while the launcher is open.",
      sample: { place: "Lisbon", pages: [{ temperature: "24°C", glyph: "\u{F0595}", hour: "" }] } },
    { id: "now-playing", title: "Now Playing", glyph: "󰝚", tint: "#FF375F", description: "See and control what's playing.",
      sample: { title: "Nocturne Op. 9 No. 2", artist: "Frédéric Chopin", playing: true, canPrevious: true, canToggle: true, canNext: true, progress: 0.4 } },
    { id: "clocks", title: "World Clocks", glyph: "󰥔", tint: "#FF9F0A", description: "Compare the time in other cities.",
      sample: { rows: [{ label: "London", time: "09:00" }, { label: "Tokyo", time: "18:00" }, { label: "New York", time: "04:00" }] } },
    { id: "ai-usage", title: "AI Usage", glyph: "󰚩", tint: "#E8457A", description: "Weekly plan limits from Omarchy's agent usage.",
      sample: { rows: [{ name: "Claude", percent: 0.38 }, { name: "Codex", percent: 0.12 }] } },
    { id: "stocks", title: "Stocks", glyph: "󰄪", tint: "#30B94D", description: "Quotes from Yahoo Finance, fetched while the launcher is open.",
      sample: { quotes: [{ label: "AAPL", price: "231.40", change: 1.24 }, { label: "MSFT", price: "448.12", change: -0.53 }] } },
    { id: "battery", title: "Battery", glyph: "󰁹", tint: "#30D158", description: "Charge level and time remaining.",
      sample: { level: "82%", status: "󰂄 Charging", detail: "0h 40m to full" } },
    { id: "network", title: "Network", glyph: "󰛳", tint: "#3D9BFF", description: "Track download and upload speeds.",
      sample: { down: "847 kB/s", up: "606 kB/s", window: 60, points: settings.sampleSeries(function(i) { return [0.45 + 0.25 * Math.sin(i / 3), 0.35 + 0.2 * Math.cos(i / 4)] }) } },
    { id: "memory", title: "Memory Usage", glyph: "󰍛", tint: "#BF5AF2", description: "See how much physical memory is in use.",
      sample: { value: "10.93 GB", window: 60, points: settings.sampleSeries(function(i) { return [0.55 + 0.04 * Math.sin(i / 6)] }) } },
    { id: "cpu", title: "CPU Usage", glyph: "󰻠", tint: "#2FB5A5", description: "Follow CPU activity across all cores.",
      sample: { value: "22%", window: 60, points: settings.sampleSeries(function(i) { return [0.25 + 0.2 * Math.max(0, Math.sin(i / 2.5)) + 0.05 * Math.cos(i)] }) } }
  ]

  function sampleSeries(valuesAt) {
    var points = []
    for (var i = 0; i <= 60; i++) points.push([60 - i].concat(valuesAt(i)))
    return points
  }

  function widgetInfo(id) {
    return settings.widgetCatalog.filter(function(w) { return w.id === id })[0] || { title: id, glyph: "󰕮", tint: "#8E8E93" }
  }

  function isPlaced(id) {
    return settings.placedWidgets.some(function(slot) { return slot.id === id })
  }

  function setWidgetSlots(change) {
    settings.update(function(next) {
      next.widgets = next.widgets || {}
      next.widgets.slots = change(next.widgets.slots || [])
    })
  }

  readonly property var searchEngines: [
    { label: "Google", value: "https://www.google.com/search?q={query}" },
    { label: "DuckDuckGo", value: "https://duckduckgo.com/?q={query}" },
    { label: "Brave Search", value: "https://search.brave.com/search?q={query}" },
    { label: "Kagi", value: "https://kagi.com/search?q={query}" },
    { label: "Bing", value: "https://www.bing.com/search?q={query}" }
  ]

  function open(pageId) {
    if (pageId) settings.page = pageId
    settings.listFilter = ""
    settings.editing = ""
    settings.shown = true
    bindsProcess.running = true
    settings.app.send({ id: 0, op: "keybindings" })
    settings.app.send({ id: 0, op: "ai-models" })
  }

  function clone(value) {
    return JSON.parse(JSON.stringify(value || {}))
  }

  function update(mutate) {
    var next = settings.clone(settings.config)
    next.features = next.features || {}
    next.items = next.items || {}
    mutate(next)
    settings.app.saveSettings(next)
  }

  function setFeature(name, value) {
    settings.update(function(next) { next.features[name] = value })
  }

  function setItem(row, field, value) {
    settings.update(function(next) {
      var entry = next.items[row.key] || {}
      entry[field] = value
      entry.name = row.title
      if (!entry.alias && !entry.hotkey && entry.enabled !== false) delete next.items[row.key]
      else next.items[row.key] = entry
    })
  }

  function setWidgets(field, value) {
    settings.update(function(next) {
      next.widgets = next.widgets || {}
      next.widgets[field] = value
    })
  }

  function commaList(text) {
    return text.split(",").map(function(part) { return part.trim() }).filter(function(part) { return part })
  }

  function item(key) {
    return settings.items[key] || {}
  }

  function rowsFor(pageId) {
    var all = settings.app ? settings.app.catalogRows() : []
    var kinds = {
      applications: ["app"],
      commands: ["builtin", "command"],
      quicklinks: ["quicklink"],
      snippets: ["snippet"],
      clipboard: [],
      window: ["window"],
      workspaces: ["workspace"],
      omarchy: ["omarchy"]
    }[pageId] || []
    var filter = settings.listFilter.toLowerCase()
    return all.filter(function(r) {
      if (kinds.indexOf(r.kind) < 0) return false
      if (pageId === "commands" && r.kind === "builtin" && ["builtin:clipboard", "builtin:emoji", "builtin:snippets", "builtin:quicklinks"].indexOf(r.key) >= 0) return false
      if (!filter) return true
      return (r.title + " " + r.subtitle).toLowerCase().indexOf(filter) >= 0
    })
  }

  function builtinRows(keys) {
    var all = settings.app ? settings.app.catalogRows() : []
    return all.filter(function(r) { return keys.indexOf(r.key) >= 0 })
  }

  function conflict(hotkey, ownKey) {
    var parts = String(hotkey).split(" + ")
    var key = parts.pop().toLowerCase()
    var masks = { SHIFT: 1, CTRL: 4, ALT: 8, SUPER: 64 }
    var mask = parts.reduce(function(sum, part) { return sum + (masks[part] || 0) }, 0)
    for (var i = 0; i < settings.binds.length; i++) {
      var bind = settings.binds[i]
      var description = String(bind.description || "")
      if (description.indexOf("Tinycast") === 0) continue
      if (bind.modmask === mask && String(bind.key || "").toLowerCase() === key) return description || "another binding"
    }
    var launcher = settings.config.hotkey || "SUPER + SPACE"
    if (ownKey !== "launcher" && launcher === hotkey) return "the Tinycast launcher"
    for (var k in settings.items) {
      if (k !== ownKey && settings.items[k].hotkey === hotkey) return settings.items[k].name || k
    }
    return ""
  }

  function startEdit(kind, index) {
    var list = settings.config[kind] || []
    var empty = { quicklinks: { name: "", keyword: "", url: "" }, snippets: { name: "", keyword: "", text: "" }, commands: { name: "", run: "" } }[kind]
    settings.draft = index >= 0 ? settings.clone(list[index]) : empty
    settings.editing = kind + ":" + index
  }

  function saveEdit(kind, index) {
    var draft = settings.clone(settings.draft)
    settings.update(function(next) {
      next[kind] = next[kind] || []
      if (index >= 0) next[kind][index] = draft
      else next[kind].push(draft)
    })
    settings.editing = ""
  }

  function removeEntry(kind, index) {
    settings.update(function(next) { next[kind].splice(index, 1) })
    settings.editing = ""
  }

  function setProvider(provider, field, value) {
    settings.update(function(next) {
      next.providers = next.providers || {}
      var entry = next.providers[provider] || {}
      if (value === "" || value === true && field === "enabled") delete entry[field]
      else entry[field] = value
      if (Object.keys(entry).length === 0) delete next.providers[provider]
      else next.providers[provider] = entry
    })
  }

  function setProviderModels(provider, change) {
    settings.update(function(next) {
      next.providers = next.providers || {}
      var entry = next.providers[provider] || {}
      var updated = change(entry)
      for (var key in updated) {
        if (Array.isArray(updated[key]) && updated[key].length === 0) delete entry[key]
        else entry[key] = updated[key]
      }
      if (Object.keys(entry).length === 0) delete next.providers[provider]
      else next.providers[provider] = entry
    })
  }

  function providerLine(provider) {
    var status = settings.app ? settings.app.providerStatus(provider) : null
    if (!status) return { headline: "Checking provider status", detail: "", tone: "neutral" }
    if (!status.installed) return { headline: "Not found", detail: status.message, tone: "error" }
    if (!settings.app.providerEnabled(provider)) return { headline: "Disabled", detail: "", tone: "disabled" }
    if (status.auth === "unauthenticated") return { headline: "Not authenticated", detail: status.message, tone: "warning" }
    if (status.auth === "authenticated") return { headline: "Authenticated" + (status.account ? " · " + status.account : ""), detail: "", tone: "ready" }
    return { headline: "Available", detail: status.message, tone: "ready" }
  }

  function toneColor(tone) {
    return { ready: "#30D158", warning: "#FF9F0A", error: "#FF453A" }[tone] || settings.muted
  }

  function relativeTime(seconds) {
    if (!seconds) return "Never"
    var minutes = Math.round((Date.now() / 1000 - seconds) / 60)
    if (minutes < 1) return "Just now"
    if (minutes < 60) return minutes + " min ago"
    var hours = Math.round(minutes / 60)
    if (hours < 48) return hours + " h ago"
    return Math.round(hours / 24) + " days ago"
  }

  Process {
    id: bindsProcess
    command: ["hyprctl", "binds", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { settings.binds = JSON.parse(text) || [] } catch (e) { settings.binds = [] }
      }
    }
  }

  Connections {
    target: settings.app
    function onSettingsSaved() { bindsProcess.running = true }
  }

  FloatingWindow {
    id: window
    title: "Tinycast Settings"
    visible: settings.shown
    color: settings.background
    implicitWidth: 1100
    implicitHeight: 760
    minimumSize: Qt.size(1100, 760)
    maximumSize: Qt.size(1100, 760)
    onVisibleChanged: if (!visible) settings.shown = false

    Rectangle {
      id: side
      anchors.left: parent.left
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: Style.space(250)
      color: settings.sidebar

      Controls.TextField {
        id: pageSearch
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Style.spacing.huge
        placeholderText: "Search"
        font.family: settings.fontFamily
        font.pixelSize: Style.font.title
        color: settings.foreground
        placeholderTextColor: settings.muted
        leftPadding: Style.spacing.huge + Style.font.title
        onTextChanged: settings.pageFilter = text
        background: Rectangle {
          radius: Style.space(8)
          color: Util.alpha(settings.foreground, 0.06)
          border.color: pageSearch.activeFocus ? settings.accent : settings.hairline
          border.width: Style.spacing.hairline
        }

        Text {
          anchors.left: parent.left
          anchors.leftMargin: Style.spacing.lg
          anchors.verticalCenter: parent.verticalCenter
          text: "󰍉"
          color: settings.muted
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.title
        }
      }

      ListView {
        anchors.top: pageSearch.bottom
        anchors.topMargin: Style.spacing.lg
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Style.spacing.lg
        anchors.rightMargin: Style.spacing.lg
        clip: true
        model: settings.visiblePages
        section.property: "group"
        section.delegate: Text {
          required property string section
          textFormat: Text.PlainText
          width: ListView.view ? ListView.view.width : 0
          height: implicitHeight + Style.spacing.xxl
          verticalAlignment: Text.AlignBottom
          leftPadding: Style.spacing.lg
          bottomPadding: Style.spacing.sm
          text: section
          color: settings.muted
          font.family: settings.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
        }
        delegate: Rectangle {
          required property var modelData
          readonly property bool current: modelData.id === settings.page
          width: ListView.view.width
          height: Style.space(38)
          radius: Style.space(8)
          color: current ? Util.alpha(settings.foreground, 0.1) : (pageHover.containsMouse ? Util.alpha(settings.foreground, 0.05) : "transparent")

          IconTile {
            id: pageIcon
            anchors.left: parent.left
            anchors.leftMargin: Style.spacing.lg
            anchors.verticalCenter: parent.verticalCenter
            size: Style.space(26)
            glyph: modelData.glyph
            tint: modelData.color
          }

          Text {
            textFormat: Text.PlainText
            anchors.left: pageIcon.right
            anchors.leftMargin: Style.spacing.xxl
            anchors.verticalCenter: parent.verticalCenter
            text: modelData.title
            color: settings.foreground
            font.family: settings.fontFamily
            font.pixelSize: Style.font.title
          }

          MouseArea {
            id: pageHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              settings.page = modelData.id
              settings.listFilter = ""
              settings.editing = ""
            }
          }
        }
      }
    }

    Item {
      id: main
      anchors.left: side.right
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.bottom: parent.bottom

      Text {
        id: pageTitle
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.leftMargin: Style.space(32)
        anchors.topMargin: Style.space(22)
        text: settings.currentPage.title
        color: settings.foreground
        font.family: settings.fontFamily
        font.pixelSize: Style.font.display
        font.bold: true
      }

      Text {
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.rightMargin: Style.space(32)
        anchors.verticalCenter: pageTitle.verticalCenter
        visible: !!settings.app && !!settings.app.settingsError
        text: settings.app ? settings.app.settingsError : ""
        color: settings.danger
        font.family: settings.fontFamily
        font.pixelSize: Style.font.body
        elide: Text.ElideLeft
        width: parent.width * 0.5
        horizontalAlignment: Text.AlignRight
      }

      ListView {
        id: pageList
        anchors.top: pageTitle.bottom
        anchors.topMargin: Style.spacing.huge
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Style.space(28)
        anchors.rightMargin: Style.space(28)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        spacing: 0
        bottomMargin: Style.space(28)
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        model: settings.rowsFor(settings.page)
        header: Loader {
          width: ListView.view.width
          sourceComponent: {
            switch (settings.page) {
            case "general": return generalPage
            case "applications": return listHeader
            case "commands": return commandsPage
            case "quicklinks": return quicklinksPage
            case "snippets": return snippetsPage
            case "fallbacks": return fallbacksPage
            case "widgets": return widgetsPage
            case "providers": return providersPage
            case "clipboard": return clipboardPage
            case "calculator": return calculatorPage
            case "window": return windowPage
            case "workspaces": return workspacesPage
            case "omarchy": return omarchyPage
            case "about": return aboutPage
            }
            return null
          }
        }
        delegate: CommandRow {
          required property var modelData
          required property int index
          width: ListView.view.width
          row: modelData
          first: index === 0
          last: index === pageList.count - 1
          editable: ["quicklink", "snippet", "command"].indexOf(modelData.kind) >= 0
        }
      }
    }
  }

  // ------------------------------------------------------------------ pieces

  component ProviderCard: Rectangle {
    id: card
    property string provider: ""
    readonly property var status: settings.app ? settings.app.providerStatus(provider) : null
    readonly property var prefs: (settings.config.providers || {})[provider] || {}
    readonly property var line: settings.providerLine(provider)
    property bool expanded: false
    width: parent ? parent.width : 0
    implicitHeight: cardColumn.implicitHeight
    radius: Style.space(12)
    color: settings.surface

    Column {
      id: cardColumn
      width: parent.width

      Item {
        width: parent.width
        height: Math.max(Style.space(64), Style.font.title * 2 + Style.spacing.xxl * 2)

        Item {
          id: providerLogo
          anchors.left: parent.left
          anchors.leftMargin: Style.space(16)
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(30)
          height: width

          Image {
            anchors.fill: parent
            visible: !!settings.app.aiLogos[card.provider]
            source: settings.app.aiLogos[card.provider] ? Util.fileUrl(settings.app.pluginDir + "/" + settings.app.aiLogos[card.provider]) : ""
            sourceSize.width: width * 2
            sourceSize.height: height * 2
            fillMode: Image.PreserveAspectFit
          }

          IconTile {
            anchors.fill: parent
            visible: !settings.app.aiLogos[card.provider]
            size: parent.width
            glyph: "󰏿"
            tint: "#636366"
          }
        }

        Column {
          anchors.left: providerLogo.right
          anchors.leftMargin: Style.space(14)
          anchors.right: providerSwitch.left
          anchors.rightMargin: Style.space(14)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.spacing.xs

          Row {
            spacing: Style.spacing.lg

            Text {
              textFormat: Text.PlainText
              text: settings.app.aiNames[card.provider] || card.provider
              color: settings.foreground
              font.family: settings.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
            }

            Text {
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              visible: !!card.status && !!card.status.version
              text: card.status ? "v" + card.status.version : ""
              color: settings.muted
              font.family: settings.fontFamily
              font.pixelSize: Style.font.caption
            }
          }

          Row {
            width: parent.width
            spacing: Style.spacing.md

            Rectangle {
              visible: ["warning", "error"].indexOf(card.line.tone) >= 0 || card.line.tone === "ready"
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(7)
              height: width
              radius: width / 2
              color: settings.toneColor(card.line.tone)
            }

            Text {
              textFormat: Text.PlainText
              width: parent.width - Style.space(16)
              text: card.line.headline + (card.line.detail ? " · " + card.line.detail : "")
              color: settings.muted
              font.family: settings.fontFamily
              font.pixelSize: Style.font.body
              elide: Text.ElideRight
            }
          }
        }

        MouseArea {
          anchors.fill: parent
          anchors.rightMargin: providerSwitch.width + Style.space(32)
          cursorShape: Qt.PointingHandCursor
          onClicked: card.expanded = !card.expanded
        }

        ToggleSwitch {
          id: providerSwitch
          anchors.right: parent.right
          anchors.rightMargin: Style.space(16)
          anchors.verticalCenter: parent.verticalCenter
          interactive: !!card.status && card.status.installed
          checked: card.prefs.enabled !== false
          onToggled: settings.setProvider(card.provider, "enabled", !checked)
        }
      }

      Separator { visible: card.expanded }

      SettingRow {
        visible: card.expanded
        title: "Binary"
        description: "Leave empty to find `" + card.provider + "` on PATH."
        Field {
          width: Style.space(260)
          anchors.verticalCenter: parent.verticalCenter
          placeholderText: card.provider
          text: card.prefs.binary_path || ""
          onEditingFinished: settings.setProvider(card.provider, "binary_path", text.trim())
        }
      }

      SettingRow {
        visible: card.expanded
        title: "Launch Arguments"
        description: "Added to every session Tinycast starts."
        Field {
          width: Style.space(260)
          anchors.verticalCenter: parent.verticalCenter
          text: card.prefs.launch_args || ""
          onEditingFinished: settings.setProvider(card.provider, "launch_args", text.trim())
        }
      }

      ModelManager {
        visible: card.expanded
        provider: card.provider
      }
    }
  }

  component ModelManager: Column {
    id: manager
    property string provider: ""
    readonly property var prefs: (settings.config.providers || {})[provider] || {}
    readonly property var ordered: settings.app ? settings.app.orderedModels(provider) : ({ all: [], favorites: [], shown: [], hidden: [] })
    readonly property var rows: {
      var out = []
      if (ordered.favorites.length > 0) {
        out.push({ type: "header", title: "Favorites" })
        ordered.favorites.forEach(function(m, i) { out.push({ type: "model", model: m, favorite: true, shown: true, first: i === 0, last: i === ordered.favorites.length - 1 }) })
      }
      if (ordered.shown.length > 0) {
        out.push({ type: "header", title: ordered.favorites.length > 0 ? "Shown in picker" : "Models" })
        ordered.shown.forEach(function(m) { out.push({ type: "model", model: m, favorite: false, shown: true }) })
      }
      if (ordered.hidden.length > 0) {
        out.push({ type: "header", title: "Hidden from picker" })
        ordered.hidden.forEach(function(m) { out.push({ type: "model", model: m, favorite: false, shown: false }) })
      }
      return out
    }
    width: parent ? parent.width : 0
    bottomPadding: Style.spacing.lg

    Separator {}

    Text {
      visible: manager.ordered.all.length === 0
      textFormat: Text.PlainText
      leftPadding: Style.space(16)
      topPadding: Style.spacing.xxl
      text: "No models reported for this provider yet."
      color: settings.muted
      font.family: settings.fontFamily
      font.pixelSize: Style.font.body
    }

    Repeater {
      model: manager.rows

      Item {
        id: modelRow
        required property var modelData
        width: manager.width
        height: modelData.type === "header" ? Style.space(34) : Style.space(36)

        Text {
          visible: modelRow.modelData.type === "header"
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.leftMargin: Style.space(16)
          anchors.bottom: parent.bottom
          anchors.bottomMargin: Style.spacing.md
          text: modelRow.modelData.title || ""
          color: settings.muted
          font.family: settings.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
        }

        Item {
          visible: modelRow.modelData.type === "model"
          anchors.fill: parent
          opacity: modelRow.modelData.shown ? 1 : 0.5

          Text {
            id: star
            anchors.left: parent.left
            anchors.leftMargin: Style.space(16)
            anchors.verticalCenter: parent.verticalCenter
            text: modelRow.modelData.favorite ? "󰓎" : "󰓒"
            color: modelRow.modelData.favorite ? "#FF9F0A" : settings.muted
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.title

            MouseArea {
              anchors.fill: parent
              anchors.margins: -Style.spacing.sm
              cursorShape: Qt.PointingHandCursor
              onClicked: settings.setProviderModels(manager.provider, function(entry) { return Results.toggledFavorite(entry, modelRow.modelData.model.id) })
            }
          }

          Text {
            id: modelName
            textFormat: Text.PlainText
            anchors.left: star.right
            anchors.leftMargin: Style.spacing.xxl
            anchors.verticalCenter: parent.verticalCenter
            text: modelRow.modelData.model ? modelRow.modelData.model.label : ""
            color: settings.foreground
            font.family: settings.fontFamily
            font.pixelSize: Style.font.title
          }

          Text {
            textFormat: Text.PlainText
            anchors.left: modelName.right
            anchors.leftMargin: Style.spacing.lg
            anchors.right: rowControls.left
            anchors.rightMargin: Style.spacing.lg
            anchors.verticalCenter: parent.verticalCenter
            visible: !!modelRow.modelData.model && modelRow.modelData.model.label !== modelRow.modelData.model.id
            text: modelRow.modelData.model ? modelRow.modelData.model.id : ""
            color: settings.muted
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }

          Row {
            id: rowControls
            anchors.right: parent.right
            anchors.rightMargin: Style.space(16)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.spacing.lg

            Repeater {
              model: modelRow.modelData.favorite ? [{ glyph: "󰁝", delta: -1, enabled: !modelRow.modelData.first }, { glyph: "󰁅", delta: 1, enabled: !modelRow.modelData.last }] : []

              Text {
                required property var modelData
                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                text: modelData.glyph
                color: modelData.enabled ? settings.foreground : Util.alpha(settings.foreground, 0.25)
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.body

                MouseArea {
                  anchors.fill: parent
                  anchors.margins: -Style.spacing.sm
                  enabled: parent.modelData.enabled
                  cursorShape: Qt.PointingHandCursor
                  onClicked: settings.setProviderModels(manager.provider, function(entry) {
                    return { favorites: Results.movedFavorite(entry, modelRow.modelData.model.id, parent.modelData.delta) }
                  })
                }
              }
            }

            ToggleSwitch {
              anchors.verticalCenter: parent.verticalCenter
              checked: !!modelRow.modelData.shown
              onToggled: settings.setProviderModels(manager.provider, function(entry) { return Results.toggledShown(entry, modelRow.modelData.model.id) })
            }
          }
        }
      }
    }
  }

  component IconTile: Rectangle {
    id: tile
    property string glyph: ""
    property color tint: "#8E8E93"
    property real size: Style.space(26)
    width: size
    height: size
    radius: Math.round(size * 0.24)
    gradient: Gradient {
      GradientStop { position: 0.0; color: Qt.lighter(tile.tint, 1.22) }
      GradientStop { position: 1.0; color: tile.tint }
    }

    Text {
      anchors.centerIn: parent
      text: tile.glyph
      color: "white"
      font.family: Style.font.menuFamily
      font.pixelSize: Math.round(tile.size * 0.58)
    }
  }

  component Card: Rectangle {
    default property alias content: column.data
    width: parent ? parent.width : 0
    implicitHeight: column.implicitHeight
    radius: Style.space(12)
    color: settings.surface

    Column {
      id: column
      width: parent.width
    }
  }

  component SectionTitle: Text {
    textFormat: Text.PlainText
    width: parent ? parent.width : 0
    topPadding: Style.space(24)
    bottomPadding: Style.spacing.lg
    leftPadding: Style.spacing.lg
    color: settings.muted
    font.family: settings.fontFamily
    font.pixelSize: Style.font.title
    font.bold: true
  }

  component Separator: Rectangle {
    width: parent ? parent.width - Style.space(32) : 0
    x: Style.space(16)
    height: Style.spacing.hairline
    color: settings.hairline
  }

  component SettingRow: Item {
    id: settingRow
    property string title: ""
    property string description: ""
    property string glyph: ""
    default property alias trailing: trailingBox.data
    width: parent ? parent.width : 0
    height: Math.max(settings.rowHeight, labels.implicitHeight + Style.spacing.xxl * 2)

    IconTile {
      id: rowIcon
      visible: settingRow.glyph !== ""
      anchors.left: parent.left
      anchors.leftMargin: Style.space(16)
      anchors.verticalCenter: parent.verticalCenter
      size: Style.space(34)
      glyph: settingRow.glyph
      tint: settings.pageColor
    }

    Column {
      id: labels
      anchors.left: rowIcon.visible ? rowIcon.right : parent.left
      anchors.leftMargin: Style.space(16)
      anchors.right: trailingBox.left
      anchors.rightMargin: Style.space(16)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacing.xs

      Text {
        textFormat: Text.PlainText
        width: parent.width
        text: settingRow.title
        color: settings.foreground
        font.family: settings.fontFamily
        font.pixelSize: Style.font.title
        font.bold: settingRow.glyph !== ""
        elide: Text.ElideRight
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        visible: text !== ""
        text: settingRow.description
        color: settings.muted
        font.family: settings.fontFamily
        font.pixelSize: Style.font.body
        wrapMode: Text.Wrap
      }
    }

    Row {
      id: trailingBox
      anchors.right: parent.right
      anchors.rightMargin: Style.space(16)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacing.lg
    }
  }

  component FeatureToggle: SettingRow {
    property string feature: ""
    ToggleSwitch {
      anchors.verticalCenter: parent.verticalCenter
      checked: settings.features[feature] !== false
      onToggled: settings.setFeature(feature, !checked)
    }
  }

  component Field: Controls.TextField {
    id: field
    width: settings.fieldWidth
    height: Style.space(34)
    leftPadding: Style.spacing.lg
    rightPadding: Style.spacing.lg
    font.family: settings.fontFamily
    font.pixelSize: Style.font.body
    color: settings.foreground
    placeholderTextColor: settings.muted
    selectByMouse: true
    background: Rectangle {
      radius: Style.space(8)
      color: Util.alpha(settings.foreground, 0.04)
      border.color: field.activeFocus ? settings.accent : settings.hairline
      border.width: Style.spacing.hairline
    }
  }

  component CheckBox: Rectangle {
    id: check
    property bool checked: true
    signal toggled()
    width: Style.space(22)
    height: width
    radius: Style.space(6)
    color: checked ? Util.alpha(settings.accent, 0.25) : "transparent"
    border.color: checked ? settings.accent : Util.alpha(settings.foreground, 0.3)
    border.width: Style.spacing.hairline

    Text {
      anchors.centerIn: parent
      visible: check.checked
      text: "󰄬"
      color: settings.accent
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.body
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: check.toggled()
    }
  }

  component HotkeyField: Rectangle {
    id: recorder
    property string hotkey: ""
    property var existing: []
    property string ownKey: ""
    property bool recording: false
    property string problem: ""
    signal recorded(string hotkey)
    width: settings.fieldWidth + Style.space(20)
    height: Style.space(34)
    radius: Style.space(8)
    color: recording ? Util.alpha(settings.accent, 0.12) : Util.alpha(settings.foreground, 0.04)
    border.color: problem ? settings.danger : (recording ? settings.accent : settings.hairline)
    border.width: Style.spacing.hairline
    focus: recording

    function modifiers(event) {
      var out = []
      if (event.modifiers & Qt.MetaModifier) out.push("SUPER")
      if (event.modifiers & Qt.ControlModifier) out.push("CTRL")
      if (event.modifiers & Qt.AltModifier) out.push("ALT")
      if (event.modifiers & Qt.ShiftModifier) out.push("SHIFT")
      return out
    }

    function keyName(event) {
      var k = event.key
      if (k >= Qt.Key_A && k <= Qt.Key_Z) return String.fromCharCode(k)
      if (k >= Qt.Key_0 && k <= Qt.Key_9) return String.fromCharCode(k)
      if (k >= Qt.Key_F1 && k <= Qt.Key_F12) return "F" + (k - Qt.Key_F1 + 1)
      var names = {}
      names[Qt.Key_Space] = "SPACE"; names[Qt.Key_Return] = "RETURN"; names[Qt.Key_Enter] = "RETURN"
      names[Qt.Key_Tab] = "TAB"; names[Qt.Key_Left] = "LEFT"; names[Qt.Key_Right] = "RIGHT"
      names[Qt.Key_Up] = "UP"; names[Qt.Key_Down] = "DOWN"; names[Qt.Key_Home] = "Home"; names[Qt.Key_End] = "End"
      names[Qt.Key_Comma] = "comma"; names[Qt.Key_Period] = "period"; names[Qt.Key_Slash] = "slash"
      names[Qt.Key_Minus] = "minus"; names[Qt.Key_Equal] = "equal"; names[Qt.Key_Semicolon] = "semicolon"
      names[Qt.Key_Apostrophe] = "apostrophe"; names[Qt.Key_QuoteLeft] = "grave"; names[Qt.Key_Backslash] = "backslash"
      names[Qt.Key_BracketLeft] = "bracketleft"; names[Qt.Key_BracketRight] = "bracketright"
      return names[k] || ""
    }

    Keys.onPressed: function(event) {
      event.accepted = true
      if (event.key === Qt.Key_Escape) { recorder.recording = false; return }
      var mods = recorder.modifiers(event)
      if ((event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) && mods.length === 0) {
        recorder.recording = false
        recorder.problem = ""
        recorder.recorded("")
        return
      }
      var key = recorder.keyName(event)
      if (!key) return
      if (mods.length === 0 && key.charAt(0) !== "F") { recorder.problem = "Add a modifier"; return }
      var combo = mods.concat([key]).join(" + ")
      if (recorder.existing.indexOf(combo) >= 0) { recorder.recording = false; recorder.problem = ""; return }
      var taken = settings.conflict(combo, recorder.ownKey)
      if (taken) { recorder.problem = "Used by " + taken; return }
      recorder.problem = ""
      recorder.recording = false
      recorder.recorded(combo)
    }

    Text {
      textFormat: Text.PlainText
      anchors.fill: parent
      anchors.leftMargin: Style.spacing.lg
      anchors.rightMargin: Style.spacing.lg
      verticalAlignment: Text.AlignVCenter
      readonly property string shown: recorder.hotkey || (recorder.existing.length > 0 ? recorder.existing[0] : "")
      readonly property string extra: !recorder.hotkey && recorder.existing.length > 1 ? "  +" + (recorder.existing.length - 1) : ""
      text: recorder.problem ? recorder.problem : (recorder.recording ? "Press keys…" : (shown ? Results.hotkeyCaps(shown).split(" ").join(" + ") + extra : "Record Hotkey"))
      color: recorder.problem ? settings.danger : (shown && !recorder.recording ? settings.foreground : settings.muted)
      font.family: settings.fontFamily
      font.pixelSize: Style.font.body
      elide: Text.ElideRight
    }

    PanelToolTip {
      visible: recorderHover.containsMouse && !recorder.hotkey && recorder.existing.length > 0 && !recorder.recording
      text: "Set by Omarchy: " + recorder.existing.map(function(k) { return Results.hotkeyCaps(k).split(" ").join(" + ") }).join(", ")
    }

    MouseArea {
      id: recorderHover
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        recorder.problem = ""
        recorder.recording = !recorder.recording
        if (recorder.recording) recorder.forceActiveFocus()
      }
    }
  }

  component CommandRow: Item {
    id: commandRow
    property var row: ({})
    property bool first: false
    property bool last: false
    property bool editable: false
    readonly property var prefs: settings.item(row.key)
    readonly property var omarchyKeys: settings.app ? Results.bindingsFor(row, settings.app.keybindings) : []
    height: settings.rowHeight

    Rectangle {
      anchors.fill: parent
      topLeftRadius: commandRow.first ? Style.space(12) : 0
      topRightRadius: commandRow.first ? Style.space(12) : 0
      bottomLeftRadius: commandRow.last ? Style.space(12) : 0
      bottomRightRadius: commandRow.last ? Style.space(12) : 0
      color: settings.surface
    }

    Rectangle {
      visible: !commandRow.first
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: Style.space(16)
      anchors.rightMargin: Style.space(16)
      height: Style.spacing.hairline
      color: settings.hairline
    }

    Item {
      id: commandIcon
      anchors.left: parent.left
      anchors.leftMargin: Style.space(16)
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(28)
      height: width

      Image {
        anchors.fill: parent
        visible: !!commandRow.row.icon
        source: commandRow.row.icon && settings.app ? settings.app.iconSource(commandRow.row.icon) : ""
        sourceSize.width: width * 2
        sourceSize.height: height * 2
        fillMode: Image.PreserveAspectFit
        asynchronous: true
      }

      IconTile {
        anchors.centerIn: parent
        visible: !commandRow.row.icon
        size: parent.width
        glyph: commandRow.row.glyph || ""
        tint: settings.pageColor
      }
    }

    Column {
      anchors.left: commandIcon.right
      anchors.leftMargin: Style.space(14)
      anchors.right: controls.left
      anchors.rightMargin: Style.space(14)
      anchors.verticalCenter: parent.verticalCenter

      Text {
        textFormat: Text.PlainText
        width: parent.width
        text: commandRow.row.title || ""
        color: commandRow.prefs.enabled === false ? settings.muted : settings.foreground
        font.family: settings.fontFamily
        font.pixelSize: Style.font.title
        elide: Text.ElideRight
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        visible: text !== ""
        text: commandRow.row.subtitle || ""
        color: settings.muted
        font.family: settings.fontFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }

    Row {
      id: controls
      anchors.right: parent.right
      anchors.rightMargin: Style.space(16)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spacing.lg

      Field {
        anchors.verticalCenter: parent.verticalCenter
        placeholderText: "Add Alias"
        text: commandRow.prefs.alias || ""
        onEditingFinished: if (text !== (commandRow.prefs.alias || "")) settings.setItem(commandRow.row, "alias", text.trim())
      }

      HotkeyField {
        anchors.verticalCenter: parent.verticalCenter
        hotkey: commandRow.prefs.hotkey || ""
        existing: commandRow.omarchyKeys
        ownKey: commandRow.row.key || ""
        onRecorded: function(combo) { settings.setItem(commandRow.row, "hotkey", combo) }
      }

      CheckBox {
        anchors.verticalCenter: parent.verticalCenter
        checked: commandRow.prefs.enabled !== false
        onToggled: settings.setItem(commandRow.row, "enabled", !checked)
      }

      Text {
        visible: commandRow.editable
        anchors.verticalCenter: parent.verticalCenter
        text: "󰏫"
        color: editHover.containsMouse ? settings.foreground : settings.muted
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.heading

        MouseArea {
          id: editHover
          anchors.fill: parent
          anchors.margins: -Style.spacing.sm
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            var kind = { quicklink: "quicklinks", snippet: "snippets", command: "commands" }[commandRow.row.kind]
            var list = settings.config[kind] || []
            for (var i = 0; i < list.length; i++) if (list[i].name === commandRow.row.title) { settings.startEdit(kind, i); break }
            pageList.positionViewAtBeginning()
          }
        }
      }
    }
  }

  component FilterField: Controls.TextField {
    width: parent ? parent.width : 0
    height: Style.space(38)
    leftPadding: Style.spacing.xxl
    rightPadding: Style.spacing.xxl
    placeholderText: "Filter"
    text: settings.listFilter
    font.family: settings.fontFamily
    font.pixelSize: Style.font.title
    color: settings.foreground
    placeholderTextColor: settings.muted
    onTextChanged: settings.listFilter = text
    background: Rectangle {
      radius: Style.space(8)
      color: Util.alpha(settings.foreground, 0.05)
      border.color: settings.hairline
      border.width: Style.spacing.hairline
    }
  }

  component Editor: Card {
    id: editor
    property string kind: ""
    property int index: -1
    readonly property var fields: ({
      quicklinks: [["name", "Name"], ["keyword", "Keyword"], ["url", "URL — {query} is replaced by what you type"]],
      snippets: [["name", "Name"], ["keyword", "Keyword"], ["text", "Text — {date}, {time} and {datetime} are filled in"]],
      commands: [["name", "Name"], ["run", "Command (runs with bash)"]]
    })[kind] || []

    Item { width: 1; height: Style.spacing.lg }

    Repeater {
      model: editor.fields

      Item {
        required property var modelData
        width: parent ? parent.width : 0
        height: (modelData[0] === "text" ? Style.space(130) : Style.space(40)) + Style.spacing.lg

        Controls.TextArea {
          visible: modelData[0] === "text"
          anchors.fill: parent
          anchors.leftMargin: Style.space(16)
          anchors.rightMargin: Style.space(16)
          anchors.bottomMargin: Style.spacing.lg
          placeholderText: modelData[1]
          text: settings.draft[modelData[0]] || ""
          wrapMode: TextEdit.Wrap
          font.family: settings.fontFamily
          font.pixelSize: Style.font.body
          color: settings.foreground
          placeholderTextColor: settings.muted
          onTextChanged: if (visible) settings.draft[modelData[0]] = text
          background: Rectangle {
            radius: Style.space(8)
            color: Util.alpha(settings.foreground, 0.05)
            border.color: settings.hairline
            border.width: Style.spacing.hairline
          }
        }

        Controls.TextField {
          visible: modelData[0] !== "text"
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.space(16)
          anchors.rightMargin: Style.space(16)
          height: Style.space(40)
          placeholderText: modelData[1]
          text: settings.draft[modelData[0]] || ""
          font.family: settings.fontFamily
          font.pixelSize: Style.font.title
          color: settings.foreground
          placeholderTextColor: settings.muted
          onTextChanged: if (visible) settings.draft[modelData[0]] = text
          background: Rectangle {
            radius: Style.space(8)
            color: Util.alpha(settings.foreground, 0.05)
            border.color: parent.activeFocus ? settings.accent : settings.hairline
            border.width: Style.spacing.hairline
          }
        }
      }
    }

    Item {
      width: parent ? parent.width : 0
      height: Style.space(52)

      Button {
        visible: editor.index >= 0
        anchors.left: parent.left
        anchors.leftMargin: Style.space(16)
        anchors.verticalCenter: parent.verticalCenter
        text: "Delete"
        bordered: true
        foreground: settings.danger
        onClicked: settings.removeEntry(editor.kind, editor.index)
      }

      Row {
        anchors.right: parent.right
        anchors.rightMargin: Style.space(16)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.spacing.lg

        Button {
          text: "Cancel"
          bordered: true
          onClicked: settings.editing = ""
        }

        Button {
          text: "Save"
          bordered: true
          foreground: settings.accent
          onClicked: settings.saveEdit(editor.kind, editor.index)
        }
      }
    }
  }

  component EntryList: Column {
    id: entryList
    property string kind: ""
    property string addLabel: ""
    width: parent ? parent.width : 0
    spacing: Style.spacing.lg

    Editor {
      visible: settings.editing.indexOf(entryList.kind + ":") === 0
      kind: entryList.kind
      index: visible ? Number(settings.editing.split(":")[1]) : -1
    }

    Button {
      visible: settings.editing.indexOf(entryList.kind + ":") !== 0
      text: entryList.addLabel
      iconText: "󰐕"
      bordered: true
      onClicked: settings.startEdit(entryList.kind, -1)
    }
  }

  // ------------------------------------------------------------------ pages

  Component {
    id: listHeader

    Column {
      width: parent ? parent.width : 0
      spacing: Style.spacing.lg
      bottomPadding: Style.spacing.lg
      FilterField {}
    }
  }

  Component {
    id: generalPage

    Column {
      width: parent ? parent.width : 0

      Card {
        SettingRow {
          glyph: "󰌌"
          title: "Launcher Hotkey"
          description: "Opens Tinycast from anywhere."
          HotkeyField {
            anchors.verticalCenter: parent.verticalCenter
            hotkey: settings.config.hotkey || "SUPER + SPACE"
            ownKey: "launcher"
            onRecorded: function(combo) { settings.update(function(next) { if (combo) next.hotkey = combo; else delete next.hotkey }) }
          }
        }
      }

      SectionTitle { text: "Appearance" }

      Card {
        SettingRow {
          title: "Clock"
          Dropdown {
            width: Style.space(180)
            showLabel: false
            value: settings.config.clock || "auto"
            options: [{ label: "Follow Locale", value: "auto" }, { label: "24-hour", value: "24h" }, { label: "12-hour", value: "12h" }]
            onChanged: function(value) { settings.update(function(next) { if (value === "auto") delete next.clock; else next.clock = value }) }
          }
        }
      }

      SectionTitle { text: "Data" }

      Card {
        SettingRow {
          title: "Rankings"
          description: "Suggestions come from what you open most."
          Button {
            text: "Reset All Rankings"
            bordered: true
            onClicked: settings.app.run({ type: "reset-all" }, null)
          }
        }
        Separator {}
        SettingRow {
          title: "Hidden Items"
          description: Object.keys(settings.items).filter(function(k) { return settings.items[k].enabled === false }).length + " hidden from search"
          Button {
            text: "Show All"
            bordered: true
            onClicked: settings.update(function(next) {
              for (var k in next.items) {
                delete next.items[k].enabled
                if (!next.items[k].alias && !next.items[k].hotkey) delete next.items[k]
              }
            })
          }
        }
        Separator {}
        SettingRow {
          title: "Config File"
          description: settings.meta.configPath || ""
          Button {
            text: "Open in Editor"
            bordered: true
            onClicked: Util.execArgv(["omarchy-launch-editor", settings.meta.configPath])
          }
        }
      }
    }
  }

  Component {
    id: commandsPage

    Column {
      width: parent ? parent.width : 0
      spacing: Style.spacing.lg
      bottomPadding: Style.spacing.lg

      FeatureToggle {
        feature: "commands"
        title: "Custom Commands"
        description: "Your own shell commands, searchable from the launcher."
      }

      EntryList { kind: "commands"; addLabel: "Add Command" }

      FilterField {}
    }
  }

  Component {
    id: quicklinksPage

    Column {
      width: parent ? parent.width : 0
      spacing: Style.spacing.lg
      bottomPadding: Style.spacing.lg

      Card {
        FeatureToggle {
          feature: "quicklinks"
          glyph: "󰌹"
          title: "Enable Quicklinks"
          description: "Open saved links and searches from the launcher. Type a keyword, a space and your search."
        }
      }

      Repeater {
        model: settings.builtinRows(["builtin:quicklinks"])
        CommandRow { required property var modelData; width: parent.width; row: modelData; first: true; last: true }
      }

      EntryList { kind: "quicklinks"; addLabel: "Add Quicklink" }
    }
  }

  Component {
    id: snippetsPage

    Column {
      width: parent ? parent.width : 0
      spacing: Style.spacing.lg
      bottomPadding: Style.spacing.lg

      Card {
        FeatureToggle {
          feature: "snippets"
          glyph: "󰪸"
          title: "Enable Snippets"
          description: "Paste saved text into the window you came from."
        }
      }

      Repeater {
        model: settings.builtinRows(["builtin:snippets"])
        CommandRow { required property var modelData; width: parent.width; row: modelData; first: true; last: true }
      }

      EntryList { kind: "snippets"; addLabel: "Add Snippet" }
    }
  }

  Component {
    id: fallbacksPage

    Column {
      width: parent ? parent.width : 0

      Card {
        SettingRow {
          glyph: "󰖟"
          title: "Web Search"
          description: "Offered at the bottom of every search."
          Dropdown {
            width: Style.space(200)
            showLabel: false
            value: settings.config.search_engine || settings.searchEngines[0].value
            options: settings.searchEngines
            onChanged: function(value) { settings.update(function(next) { next.search_engine = value }) }
          }
        }
        Separator {}
        SettingRow {
          glyph: "󰚩"
          title: "Quick AI"
          description: "Tab sends your search to this assistant and streams the answer in Tinycast."
          Dropdown {
            width: Style.space(200)
            showLabel: false
            value: settings.config.quick_ai_provider || settings.app.aiProviderChoice()
            options: (settings.app ? settings.app.aiProviderOrder : []).filter(function(p) { return settings.app.providerAvailable(p) })
              .map(function(p) { return { label: settings.app.aiNames[p], value: p } })
              .concat([{ label: "Browser", value: "browser" }])
            onChanged: function(value) { settings.update(function(next) { next.quick_ai_provider = value; delete next.quick_ai_model }) }
          }
        }
        Separator {}
        SettingRow {
          visible: (settings.config.quick_ai_provider || settings.app.aiProviderChoice()) !== "browser"
          title: "Model"
          description: "Leave empty for the assistant's own default. OpenCode takes provider/model."
          Field {
            width: Style.space(240)
            anchors.verticalCenter: parent.verticalCenter
            placeholderText: "Default"
            text: settings.config.quick_ai_model || ""
            onEditingFinished: settings.update(function(next) { if (text.trim()) next.quick_ai_model = text.trim(); else delete next.quick_ai_model })
          }
        }
        SettingRow {
          visible: (settings.config.quick_ai_provider || settings.app.aiProviderChoice()) === "browser"
          title: "Address"
          description: "{query} is replaced by what you typed."
          Field {
            width: Style.space(320)
            anchors.verticalCenter: parent.verticalCenter
            placeholderText: "https://claude.ai/new?q={query}"
            text: settings.config.quick_ai_url || ""
            onEditingFinished: settings.update(function(next) { if (text.trim()) next.quick_ai_url = text.trim(); else delete next.quick_ai_url })
          }
        }
      }
    }
  }

  component IconButton: Button {
    foreground: settings.foreground
    background: Util.alpha(settings.foreground, 0.08)
    opacity: enabled ? 1 : 0.35
  }

  Component {
    id: widgetsPage

    Column {
      id: widgetsColumn
      width: parent ? parent.width : 0
      readonly property real rowSpan: settings.placedWidgets.reduce(function(sum, slot) { return sum + slot.span }, 0)

      Card {
        SettingRow {
          title: "Show Widgets"
          ToggleSwitch {
            anchors.verticalCenter: parent.verticalCenter
            checked: !settings.widgets.hidden
            onToggled: settings.setWidgets("hidden", checked)
          }
        }

        Item {
          visible: settings.placedWidgets.length > 0
          width: parent.width
          height: visible ? Style.space(76) : 0

          Row {
            id: previewStrip
            anchors.fill: parent
            anchors.leftMargin: Style.space(16)
            anchors.rightMargin: Style.space(16)
            anchors.bottomMargin: Style.space(16)
            spacing: Style.spacing.md
            opacity: settings.widgets.hidden ? 0.4 : 1

            Repeater {
              model: settings.placedWidgets

              Rectangle {
                required property var modelData
                readonly property var info: settings.widgetInfo(modelData.id)
                width: (previewStrip.width - previewStrip.spacing * (settings.placedWidgets.length - 1)) * modelData.span / Math.max(1, widgetsColumn.rowSpan)
                height: previewStrip.height
                radius: Style.space(10)
                color: Util.alpha(settings.foreground, 0.06)

                Column {
                  anchors.centerIn: parent
                  width: parent.width - Style.spacing.lg * 2
                  spacing: Style.spacing.sm

                  IconTile {
                    anchors.horizontalCenter: parent.horizontalCenter
                    glyph: parent.parent.info.glyph
                    tint: parent.parent.info.tint
                  }

                  Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: parent.parent.info.title
                    color: settings.foreground
                    font.family: settings.fontFamily
                    font.pixelSize: Style.font.body
                    elide: Text.ElideRight
                  }
                }
              }
            }
          }
        }

        Repeater {
          model: settings.placedWidgets

          Column {
            required property var modelData
            required property int index
            readonly property var info: settings.widgetInfo(modelData.id)
            width: parent.width

            Separator {}

            Item {
              width: parent.width
              height: settings.rowHeight

              IconTile {
                id: placedIcon
                anchors.left: parent.left
                anchors.leftMargin: Style.space(16)
                anchors.verticalCenter: parent.verticalCenter
                glyph: parent.parent.info.glyph
                tint: parent.parent.info.tint
              }

              Text {
                textFormat: Text.PlainText
                anchors.left: placedIcon.right
                anchors.leftMargin: Style.space(12)
                anchors.right: placedControls.left
                anchors.rightMargin: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                text: parent.parent.info.title
                color: settings.foreground
                font.family: settings.fontFamily
                font.pixelSize: Style.font.title
                elide: Text.ElideRight
              }

              Row {
                id: placedControls
                anchors.right: parent.right
                anchors.rightMargin: Style.space(16)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.spacing.md

                Text {
                  textFormat: Text.PlainText
                  anchors.verticalCenter: parent.verticalCenter
                  width: Style.space(44)
                  horizontalAlignment: Text.AlignRight
                  text: Results.spanLabel(modelData.span)
                  color: settings.foreground
                  font.family: settings.fontFamily
                  font.pixelSize: Style.font.title
                }

                IconButton {
                  iconText: "󰍴"
                  tooltipText: "Narrower"
                  enabled: modelData.span > Results.WIDGET_SPANS[0]
                  onClicked: settings.setWidgetSlots(function(slots) { return Results.resizeWidget(slots, modelData.id, -1) })
                }

                IconButton {
                  iconText: "󰐕"
                  tooltipText: "Wider"
                  enabled: modelData.span < Results.WIDGET_SPANS[Results.WIDGET_SPANS.length - 1]
                  onClicked: settings.setWidgetSlots(function(slots) { return Results.resizeWidget(slots, modelData.id, 1) })
                }

                IconButton {
                  iconText: Commons.I18n.rightToLeft ? "󰅂" : "󰅁"
                  tooltipText: "Move Left"
                  enabled: index > 0
                  onClicked: settings.setWidgetSlots(function(slots) { return Results.moveWidget(slots, modelData.id, -1) })
                }

                IconButton {
                  iconText: Commons.I18n.rightToLeft ? "󰅁" : "󰅂"
                  tooltipText: "Move Right"
                  enabled: index < settings.placedWidgets.length - 1
                  onClicked: settings.setWidgetSlots(function(slots) { return Results.moveWidget(slots, modelData.id, 1) })
                }

                IconButton {
                  iconText: "󰍷"
                  tooltipText: "Remove"
                  onClicked: settings.setWidgetSlots(function(slots) { return Results.removeWidget(slots, modelData.id) })
                }
              }
            }
          }
        }
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        topPadding: Style.spacing.lg
        leftPadding: Style.spacing.lg
        text: "Choose up to four widgets.\nWith search empty, press ↑ for widgets or ↓ for results."
        color: settings.muted
        font.family: settings.fontFamily
        font.pixelSize: Style.font.body
        lineHeight: 1.3
      }

      SectionTitle { visible: settings.isPlaced("weather"); text: "Weather" }

      Card {
        visible: settings.isPlaced("weather")
        SettingRow {
          title: "Location"
          Field {
            width: Style.space(280)
            anchors.verticalCenter: parent.verticalCenter
            placeholderText: "Omarchy's location"
            text: settings.widgets.location || ""
            onEditingFinished: settings.setWidgets("location", text.trim())
          }
        }
      }

      SectionTitle { visible: settings.isPlaced("clocks"); text: "World Clocks" }

      Card {
        visible: settings.isPlaced("clocks")
        SettingRow {
          title: "Cities"
          description: "Separate cities with commas."
          Field {
            width: Style.space(280)
            anchors.verticalCenter: parent.verticalCenter
            placeholderText: "Omarchy's World Clock"
            text: (settings.widgets.clocks || []).join(", ")
            onEditingFinished: settings.setWidgets("clocks", settings.commaList(text))
          }
        }
      }

      SectionTitle { visible: settings.isPlaced("stocks"); text: "Stocks" }

      Card {
        visible: settings.isPlaced("stocks")
        SettingRow {
          title: "Symbols"
          description: "Up to three, separated by commas."
          Field {
            width: Style.space(280)
            anchors.verticalCenter: parent.verticalCenter
            placeholderText: "AAPL, MSFT"
            text: (settings.widgets.stocks || []).join(", ")
            onEditingFinished: settings.setWidgets("stocks", settings.commaList(text))
          }
        }
      }

      SectionTitle { text: "Widget Gallery" }

      Card {
        Grid {
          id: gallery
          x: Style.space(16)
          width: parent.width - Style.space(32)
          topPadding: Style.space(16)
          bottomPadding: Style.space(8)
          columns: 2
          columnSpacing: Style.space(16)
          rowSpacing: Style.space(8)

          Repeater {
            model: settings.widgetCatalog

            Column {
              id: entry
              required property var modelData
              readonly property bool placed: settings.isPlaced(modelData.id)
              width: (gallery.width - gallery.columnSpacing) / 2
              spacing: Style.spacing.md
              bottomPadding: Style.space(12)

              WidgetCard {
                width: parent.width
                height: settings.app ? settings.app.widgetHeight : Style.space(78)
                kind: entry.modelData.id
                model: entry.modelData.sample
                interactive: false
                active: entry.placed
                activeBorder: settings.accent
                foreground: settings.foreground
                muted: settings.muted
                up: settings.app ? settings.app.up : settings.accent
                danger: settings.danger
                fontFamily: Style.font.menuFamily
              }

              Item {
                width: parent.width
                height: Math.max(entryTitle.implicitHeight, entryButton.height)

                Text {
                  id: entryCheck
                  visible: entry.placed
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  text: "󰄴"
                  color: settings.accent
                  font.family: Style.font.menuFamily
                  font.pixelSize: Style.font.title
                }

                Text {
                  id: entryTitle
                  textFormat: Text.PlainText
                  anchors.left: entry.placed ? entryCheck.right : parent.left
                  anchors.leftMargin: entry.placed ? Style.spacing.md : 0
                  anchors.right: entryButton.left
                  anchors.rightMargin: Style.spacing.md
                  anchors.verticalCenter: parent.verticalCenter
                  text: entry.modelData.title
                  color: settings.foreground
                  font.family: settings.fontFamily
                  font.pixelSize: Style.font.title
                  font.bold: true
                  elide: Text.ElideRight
                }

                IconButton {
                  id: entryButton
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  text: entry.placed ? "Remove" : "Add"
                  enabled: entry.placed || settings.placedWidgets.length < Results.MAX_WIDGETS
                  onClicked: settings.setWidgetSlots(function(slots) {
                    return entry.placed ? Results.removeWidget(slots, entry.modelData.id) : Results.placeWidget(slots, entry.modelData.id)
                  })
                }
              }

              Text {
                textFormat: Text.PlainText
                width: parent.width
                text: entry.modelData.description
                color: settings.muted
                font.family: settings.fontFamily
                font.pixelSize: Style.font.body
                wrapMode: Text.Wrap
              }
            }
          }
        }
      }
    }
  }

  Component {
    id: providersPage

    Column {
      width: parent ? parent.width : 0
      spacing: Style.spacing.lg
      bottomPadding: Style.spacing.lg

      Item {
        width: parent.width
        height: Style.space(40)

        Button {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          text: settings.app && settings.app.aiChecking ? "Checking…" : "Refresh Status"
          iconText: "󰑐"
          bordered: true
          onClicked: {
            settings.app.aiChecking = true
            settings.app.send({ id: 0, op: "ai-models", args: { refresh: true } })
          }
        }
      }

      Repeater {
        model: settings.app ? settings.app.aiProviderOrder.filter(function(p) {
          var status = settings.app.providerStatus(p)
          return !!status && status.installed
        }) : []
        ProviderCard { required property var modelData; provider: modelData }
      }
    }
  }

  Component {
    id: clipboardPage

    Column {
      width: parent ? parent.width : 0
      spacing: Style.spacing.lg

      Card {
        FeatureToggle {
          feature: "clipboard"
          glyph: "󰅇"
          title: "Enable Clipboard History"
          description: "Browse what Omarchy saved from your clipboard. Enter pastes, Ctrl+Enter copies."
        }
      }

      Repeater {
        model: settings.builtinRows(["builtin:clipboard"])
        CommandRow { required property var modelData; width: parent.width; row: modelData; first: true; last: true }
      }

      SectionTitle { text: "Emoji" }

      Card {
        FeatureToggle {
          feature: "emoji"
          glyph: "󰇵"
          title: "Enable Emoji Search"
        }
      }

      Repeater {
        model: settings.builtinRows(["builtin:emoji"])
        CommandRow { required property var modelData; width: parent.width; row: modelData; first: true; last: true }
      }
    }
  }

  Component {
    id: calculatorPage

    Column {
      width: parent ? parent.width : 0

      Card {
        FeatureToggle {
          feature: "calculator"
          glyph: "󰃬"
          title: "Enable Calculator"
          description: "Math, units, currency, time zones and dates as you type."
        }
        Separator {}
        FeatureToggle {
          feature: "stocks"
          title: "Stocks and Crypto"
          description: "Quotes for $AAPL, “apple stock” or “0.5 btc”, fetched from Yahoo Finance."
        }
      }

      SectionTitle { text: "Currency" }

      Card {
        SettingRow {
          title: "Default Currency"
          description: "What bare amounts like “100 usd” and crypto convert to."
          Field {
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(90)
            placeholderText: "Auto"
            text: settings.config.default_currency || ""
            onEditingFinished: settings.update(function(next) {
              var code = text.trim().toUpperCase()
              if (code) next.default_currency = code; else delete next.default_currency
            })
          }
        }
        Separator {}
        SettingRow {
          title: "Exchange Rates"
          description: "Updated " + settings.relativeTime(settings.meta.ratesUpdated).toLowerCase() + " from open.er-api.com."
          Button {
            text: "Refresh Now"
            bordered: true
            onClicked: settings.app.send({ id: 0, op: "refresh-rates" })
          }
        }
      }
    }
  }

  Component {
    id: windowPage

    Column {
      width: parent ? parent.width : 0
      spacing: Style.spacing.lg
      bottomPadding: Style.spacing.lg

      Card {
        FeatureToggle {
          feature: "window_management"
          glyph: "󰖯"
          title: "Enable Window Management"
          description: "Resize, move, float and tile the focused window through Hyprland."
        }
      }

      FilterField {}
    }
  }

  Component {
    id: workspacesPage

    Column {
      width: parent ? parent.width : 0
      spacing: Style.spacing.lg
      bottomPadding: Style.spacing.lg

      Card {
        FeatureToggle {
          feature: "workspaces"
          glyph: "󱇙"
          title: "Enable Workspaces"
          description: "Switch workspaces, move windows between them and change their layout."
        }
      }

      FilterField {}
    }
  }

  Component {
    id: omarchyPage

    Column {
      width: parent ? parent.width : 0
      spacing: Style.spacing.lg
      bottomPadding: Style.spacing.lg

      Card {
        FeatureToggle {
          feature: "omarchy"
          glyph: "󱓞"
          title: "Enable Omarchy Tools"
          description: "Everything in the Omarchy menu: capture, reminders, toggles, setup, install and more."
        }
      }

      FilterField {}
    }
  }

  Component {
    id: aboutPage

    Column {
      width: parent ? parent.width : 0

      Card {
        SettingRow {
          glyph: "󰋽"
          title: "Tinycast " + (settings.app ? settings.app.version : "")
          description: "A Tinycast-style launcher for Omarchy."
        }
        Separator {}
        SettingRow {
          title: "Settings"
          description: settings.meta.configPath || ""
        }
        Separator {}
        SettingRow {
          title: "Hotkeys"
          description: settings.meta.hotkeysPath || ""
        }
        Separator {}
        SettingRow {
          title: "Data Sources"
          description: "Exchange rates from open.er-api.com. Stock and crypto quotes from Yahoo Finance. Weather from Open-Meteo, only with the Weather widget on."
        }
      }
    }
  }
}
