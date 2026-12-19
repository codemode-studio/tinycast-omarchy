import QtQuick
import qs.Commons

Rectangle {
  id: card

  property string kind: ""
  property var model: ({})
  property int page: 0
  property bool active: false
  property bool interactive: true
  property color foreground: "white"
  property color muted: Util.alpha(card.foreground, 0.55)
  property color up: "#30D158"
  property color danger: "#FF453A"
  property color activeBorder: Util.alpha(card.foreground, 0.45)
  property string fontFamily: Style.font.family

  signal pointerMoved(var mouse)
  signal pressed(var mouse)
  signal media(string op)

  readonly property var info: card.model || ({})
  readonly property var series: ({ cpu: "#30D5C8", memory: "#D16BF2", down: "#3D9BFF", up: "#FF9F40" })
  readonly property int pageCount: card.kind === "weather" ? (card.info.pages || []).length : 0

  radius: Math.max(Style.cornerRadius, Style.space(10))
  color: Util.alpha(card.foreground, card.active ? 0.08 : 0.04)
  border.color: card.active ? card.activeBorder : "transparent"
  border.width: Math.max(1, Style.spacing.hairline)

  MouseArea {
    id: cardArea
    anchors.fill: parent
    enabled: card.interactive
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onPositionChanged: function(mouse) { card.pointerMoved(mouse) }
    onClicked: function(mouse) { card.pressed(mouse) }
  }

  Loader {
    id: content
    anchors.fill: parent
    anchors.leftMargin: Style.spacing.xxl
    anchors.rightMargin: card.pageCount > 1 ? Style.spacing.xxl * 2 : Style.spacing.xxl
    anchors.topMargin: Style.spacing.lg
    anchors.bottomMargin: Style.spacing.lg
    sourceComponent: ({
      "now-playing": nowPlaying,
      "ai-usage": usage,
      battery: battery,
      clocks: clocks,
      weather: weather,
      stocks: stocks,
      cpu: meter,
      memory: meter,
      network: network
    })[card.kind] || null
  }

  Column {
    visible: card.pageCount > 1
    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.lg
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(4)

    Repeater {
      model: card.pageCount
      Rectangle {
        required property int index
        width: Style.space(4)
        height: width
        radius: width / 2
        color: index === card.page % Math.max(1, card.pageCount) ? card.foreground : Util.alpha(card.foreground, 0.3)
      }
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: card.foreground
    font.family: card.fontFamily
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  component Control: Label {
    id: control
    property bool available: true
    property string op: ""
    color: !control.available ? Util.alpha(card.foreground, 0.3) : (controlArea.containsMouse ? card.foreground : Util.alpha(card.foreground, 0.75))
    font.pixelSize: Style.font.iconLarge
    elide: Text.ElideNone

    MouseArea {
      id: controlArea
      anchors.fill: parent
      anchors.margins: -Style.spacing.xs
      enabled: card.interactive
      hoverEnabled: true
      cursorShape: control.available ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: if (control.available) card.media(control.op)
    }
  }

  component Line: Item {
    property alias label: lineLabel.text
    property alias value: lineValue.text
    property color valueColor: card.foreground
    width: parent ? parent.width : 0
    height: lineLabel.implicitHeight

    Label {
      id: lineLabel
      anchors.left: parent.left
      anchors.right: lineValue.left
      anchors.rightMargin: Style.spacing.md
      color: card.muted
    }

    Label {
      id: lineValue
      anchors.right: parent.right
      color: parent.valueColor
      elide: Text.ElideNone
    }
  }

  component Rate: Item {
    id: rate
    property string arrow: ""
    property color arrowColor: card.foreground
    property string value: ""
    property bool trailing: false
    width: parent ? (parent.width - Style.spacing.md) / 2 : 0
    height: rateRow.height

    Row {
      id: rateRow
      anchors.left: rate.trailing ? undefined : parent.left
      anchors.right: rate.trailing ? parent.right : undefined
      spacing: Style.spacing.xs

      Label { id: rateArrow; text: rate.arrow; color: rate.arrowColor; elide: Text.ElideNone }
      Label { width: Math.min(implicitWidth, rate.width - rateArrow.width - rateRow.spacing); text: rate.value }
    }
  }

  component Chart: Canvas {
    id: chart
    property var points: []
    property real window: 60
    property color stroke: card.foreground
    property color lowerStroke: "transparent"
    property bool mirrored: false
    onPointsChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function trace(ctx, column, baseline, reach, color) {
      var x = function(point) { return chart.width * (1 - Math.min(point[0], chart.window) / chart.window) }
      var y = function(point) { return baseline - Math.max(0, Math.min(1, point[column])) * reach }
      var run = []
      var flush = function() {
        if (run.length === 0) return
        ctx.beginPath()
        ctx.moveTo(x(run[0]), baseline)
        run.forEach(function(point) { ctx.lineTo(x(point), y(point)) })
        ctx.lineTo(x(run[run.length - 1]), baseline)
        ctx.closePath()
        ctx.fillStyle = Qt.rgba(color.r, color.g, color.b, 0.22)
        ctx.fill()
        ctx.beginPath()
        run.forEach(function(point, i) { if (i === 0) ctx.moveTo(x(point), y(point)); else ctx.lineTo(x(point), y(point)) })
        ctx.strokeStyle = color
        ctx.stroke()
        run = []
      }
      for (var i = 0; i < chart.points.length; i++) {
        if (run.length > 0 && run[run.length - 1][0] - chart.points[i][0] > 2.5) flush()
        run.push(chart.points[i])
      }
      var last = run[run.length - 1]
      flush()
      if (!last || last[0] > 2.5) return
      ctx.beginPath()
      ctx.arc(x(last), y(last), ctx.lineWidth * 1.5, 0, Math.PI * 2)
      ctx.fillStyle = color
      ctx.fill()
    }

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      ctx.lineWidth = Math.max(1, Style.space(1.5))
      ctx.lineJoin = "round"
      var pad = ctx.lineWidth * 2
      var baseline = chart.mirrored ? chart.height / 2 : chart.height - ctx.lineWidth / 2
      ctx.fillStyle = Util.alpha(card.foreground, 0.15)
      ctx.fillRect(0, baseline - ctx.lineWidth / 4, chart.width, Math.max(1, ctx.lineWidth / 2))
      trace(ctx, 1, baseline, baseline - pad, chart.stroke)
      if (chart.mirrored) trace(ctx, 2, baseline, -(chart.height - baseline - pad), chart.lowerStroke)
    }
  }

  Component {
    id: nowPlaying

    Item {
      Rectangle {
        id: artBox
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        visible: parent.width > parent.height * 2.6
        width: visible ? parent.height : 0
        height: width
        radius: Math.max(Style.cornerRadius, Style.space(6))
        color: Util.alpha(card.foreground, 0.08)
        clip: true

        Image {
          id: artImage
          anchors.fill: parent
          visible: artImage.status === Image.Ready
          source: card.info.art || ""
          sourceSize.width: width * Screen.devicePixelRatio
          sourceSize.height: height * Screen.devicePixelRatio
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
        }

        Label {
          anchors.centerIn: parent
          visible: !artImage.visible
          text: "󰝚"
          color: card.muted
          font.pixelSize: Style.font.iconLarge
        }
      }

      Column {
        anchors.left: artBox.right
        anchors.leftMargin: artBox.visible ? Style.spacing.xxl : 0
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.spacing.xs

        Label {
          width: parent.width
          text: card.info.title || ""
          font.bold: true
        }

        Label {
          width: parent.width
          visible: text !== ""
          text: card.info.artist || ""
          color: card.muted
          font.pixelSize: Style.font.caption
        }

        Item {
          width: parent.width
          height: controls.height

          Row {
            id: controls
            spacing: Style.spacing.lg
            Control { text: "󰒮"; op: "previous"; available: !!card.info.canPrevious }
            Control { text: card.info.playing ? "󰏤" : "󰐊"; op: "toggle"; available: !!card.info.canToggle }
            Control { text: "󰒭"; op: "next"; available: !!card.info.canNext }
          }

          Rectangle {
            visible: card.info.progress !== undefined
            anchors.left: controls.right
            anchors.leftMargin: Style.spacing.lg
            anchors.right: parent.right
            anchors.verticalCenter: controls.verticalCenter
            height: Math.max(2, Style.space(3))
            radius: height / 2
            color: Util.alpha(card.foreground, 0.15)

            Rectangle {
              width: parent.width * (card.info.progress || 0)
              height: parent.height
              radius: parent.radius
              color: card.foreground
            }
          }
        }
      }
    }
  }

  Component {
    id: usage

    Item {
      Column {
        id: usageRows
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: Style.spacing.sm

        Repeater {
          model: card.info.rows || []

          Item {
            required property var modelData
            width: usageRows.width
            height: usageName.implicitHeight

            Label {
              id: usageName
              width: parent.width * 0.34
              text: modelData.name
            }

            Rectangle {
              anchors.left: usageName.right
              anchors.leftMargin: Style.spacing.md
              anchors.right: usagePercent.left
              anchors.rightMargin: Style.spacing.md
              anchors.verticalCenter: parent.verticalCenter
              height: Math.max(2, Style.space(4))
              radius: height / 2
              color: Util.alpha(card.foreground, 0.12)

              Rectangle {
                width: parent.width * modelData.percent
                height: parent.height
                radius: parent.radius
                color: modelData.percent >= 0.9 ? card.danger : card.foreground
              }
            }

            Label {
              id: usagePercent
              anchors.right: parent.right
              width: Style.space(40)
              horizontalAlignment: Text.AlignRight
              text: Math.round(modelData.percent * 100) + "%"
              color: card.muted
            }
          }
        }
      }
    }
  }

  Component {
    id: clocks

    Item {
      Column {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: Style.spacing.xs

        Repeater {
          model: card.info.rows || []
          Line { required property var modelData; label: modelData.label; value: modelData.time }
        }
      }
    }
  }

  Component {
    id: battery

    Item {
      Label {
        id: batteryLevel
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: card.info.level || ""
        font.pixelSize: Style.font.display
        elide: Text.ElideNone
      }

      Column {
        anchors.left: batteryLevel.right
        anchors.leftMargin: Style.spacing.xxl
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter

        Label {
          width: parent.width
          text: card.info.status || ""
        }

        Label {
          width: parent.width
          visible: text !== ""
          text: card.info.detail || ""
          color: card.muted
          font.pixelSize: Style.font.caption
        }
      }
    }
  }

  Component {
    id: weather

    Item {
      id: weatherCard
      readonly property var pages: card.info.pages || []
      readonly property var current: pages.length > 0 ? pages[card.page % pages.length] : null

      Label {
        visible: !weatherCard.current
        anchors.fill: parent
        verticalAlignment: Text.AlignVCenter
        text: card.info.error || "Loading weather…"
        color: card.muted
        wrapMode: Text.Wrap
      }

      Label {
        id: weatherGlyph
        visible: !!weatherCard.current
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: weatherCard.current ? weatherCard.current.glyph : ""
        font.pixelSize: Style.font.display * 1.4
        elide: Text.ElideNone
      }

      Column {
        visible: !!weatherCard.current
        anchors.left: weatherGlyph.right
        anchors.leftMargin: Style.spacing.xxl
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.spacing.xs

        Label {
          width: parent.width
          text: card.info.place || ""
          font.bold: true
        }

        Row {
          width: parent.width
          spacing: Style.spacing.md

          Label {
            id: temperature
            text: weatherCard.current ? weatherCard.current.temperature : ""
            font.pixelSize: Style.font.title
            font.bold: true
            elide: Text.ElideNone
          }

          Label {
            anchors.baseline: temperature.baseline
            width: Math.max(0, parent.width - temperature.width - parent.spacing)
            text: weatherCard.current ? weatherCard.current.hour : ""
            color: card.muted
            font.pixelSize: Style.font.caption
          }
        }
      }
    }
  }

  Component {
    id: stocks

    Item {
      id: stocksCard
      readonly property var quotes: card.info.quotes || []
      readonly property var first: stocksCard.quotes[0] || ({ closes: [] })

      function trendColor(change) {
        return change > 0 ? card.up : (change < 0 ? card.danger : card.muted)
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

            Label {
              id: symbolText
              text: modelData.label
              elide: Text.ElideNone
            }

            Label {
              id: changeLabel
              anchors.right: parent.right
              text: stocksCard.changeText(modelData.change)
              color: stocksCard.trendColor(modelData.change)
              elide: Text.ElideNone
            }

            Label {
              anchors.right: changeLabel.left
              anchors.rightMargin: Style.spacing.md
              anchors.left: symbolText.right
              anchors.leftMargin: Style.spacing.md
              horizontalAlignment: Text.AlignRight
              visible: width >= implicitWidth
              text: modelData.price
              color: card.muted
            }
          }
        }
      }

      Item {
        visible: stocksCard.quotes.length === 1
        anchors.fill: parent

        Line {
          id: quoteLine
          anchors.top: parent.top
          label: stocksCard.first.label || ""
          value: (stocksCard.first.price || "") + "  " + stocksCard.changeText(stocksCard.first.change || 0)
          valueColor: stocksCard.trendColor(stocksCard.first.change || 0)
        }

        Canvas {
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
    id: meter

    Item {
      Row {
        id: meterTitle
        anchors.left: parent.left
        anchors.top: parent.top
        height: meterValue.height
        spacing: Style.spacing.sm

        Label {
          anchors.verticalCenter: parent.verticalCenter
          text: card.kind === "cpu" ? "󰻠" : "󰍛"
          color: card.muted
          font.pixelSize: Style.font.title
          elide: Text.ElideNone
        }

        Label {
          anchors.verticalCenter: parent.verticalCenter
          text: card.kind === "cpu" ? "CPU" : "Memory"
          color: card.muted
          elide: Text.ElideNone
        }
      }

      Label {
        id: meterValue
        anchors.right: parent.right
        anchors.top: parent.top
        text: card.info.value || ""
        font.bold: true
        elide: Text.ElideNone
      }

      Chart {
        anchors.top: meterTitle.bottom
        anchors.topMargin: Style.spacing.md
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        points: card.info.points || []
        window: card.info.window || 60
        stroke: card.kind === "cpu" ? card.series.cpu : card.series.memory
      }
    }
  }

  Component {
    id: network

    Item {
      Rate {
        id: downLabel
        anchors.left: parent.left
        arrow: "↓"
        arrowColor: card.series.down
        value: card.info.down || "–"
      }

      Rate {
        anchors.right: parent.right
        arrow: "↑"
        arrowColor: card.series.up
        value: card.info.up || "–"
        trailing: true
      }

      Chart {
        anchors.top: downLabel.bottom
        anchors.topMargin: Style.spacing.sm
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        points: card.info.points || []
        window: card.info.window || 60
        mirrored: true
        stroke: card.series.down
        lowerStroke: card.series.up
      }
    }
  }
}
