import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "johnkattenhorn.twingate"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Avoid colliding with QML Item built-ins (state, visible, enabled, etc.).
  property string vpnStatus: "not-running"
  property string networkName: ""
  property bool cliAvailable: true
  property bool busy: false
  property string busyAction: ""
  property string lastError: ""
  property var resourceLines: []
  property bool popupOpen: false

  readonly property int configuredPollMs: {
    var sec = Number(root.widgetConfig && root.widgetConfig.pollIntervalSec)
    if (!isFinite(sec) || sec < 5) sec = 10
    if (sec > 120) sec = 120
    return Math.round(sec * 1000)
  }

  readonly property bool isConnected: cliAvailable && vpnStatus === "online"
  readonly property bool isAuthNeeded: cliAvailable && vpnStatus === "authenticating"
  readonly property bool isTransitional: cliAvailable && (busy || vpnStatus === "initializing" || vpnStatus === "starting")
  readonly property string toggleScriptPath: Qt.resolvedUrl("scripts/twingate-toggle.sh").toString().replace(/^file:\/\//, "")

  function close() {
    popupOpen = false
  }

  function sanitizeLine(s) {
    return String(s || "").replace(/[\r\n\t]+/g, " ").trim().slice(0, 120)
  }

  function sanitizeTooltip(s) {
    return String(s || "").replace(/[<>]/g, "").slice(0, 200)
  }

  function statusLabel() {
    if (!cliAvailable) return strings.t("status.missing")
    if (busy) {
      return busyAction === "disconnect" ? strings.t("status.disconnecting") : strings.t("status.connecting")
    }
    if (vpnStatus === "online") return strings.t("status.online")
    if (vpnStatus === "authenticating") return strings.t("status.authenticating")
    if (vpnStatus === "initializing" || vpnStatus === "starting") return strings.t("status.connecting")
    if (vpnStatus === "not-running" || vpnStatus === "offline" || vpnStatus === "stopped") return strings.t("status.offline")
    return sanitizeLine(vpnStatus) || strings.t("status.unknown")
  }

  function glyphForStatus() {
    if (isTransitional) return "󱆢"       // md-shield_sync
    if (isAuthNeeded) return "󰻍"         // md-shield_alert_outline
    if (isConnected) return "󰕥"          // md-shield_check
    return "󰦜"                           // md-shield_off_outline
  }

  function tooltipForStatus() {
    if (!cliAvailable) return strings.t("tooltip.missing")
    if (isTransitional) return sanitizeTooltip(strings.t("tooltip.busy").arg(statusLabel()))
    if (isConnected) {
      if (networkName.length > 0) {
        return sanitizeTooltip(strings.t("tooltip.online").arg(networkName))
      }
      return strings.t("tooltip.onlineNoNet")
    }
    return strings.t("tooltip.offline")
  }

  function refreshStatus() {
    if (!statusProc.running) statusProc.running = true
  }

  function refreshResources() {
    if (isConnected && !resourcesProc.running) resourcesProc.running = true
  }

  function toggleConnection(notify) {
    if (!cliAvailable || busy || toggleProc.running) return
    lastError = ""
    var stopping = isConnected || isAuthNeeded || vpnStatus === "initializing"
    busy = true
    busyAction = stopping ? "disconnect" : "connect"
    toggleProc.notifyOnDone = !!notify
    toggleProc.targetStopping = stopping
    toggleProc.command = ["bash", root.toggleScriptPath, stopping ? "stop" : "start"]
    toggleProc.running = true
  }

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Component.onCompleted: {
    netProc.running = true
    refreshStatus()
  }

  Timer {
    id: pollTimer
    interval: root.busy ? 1500 : (root.popupOpen ? 4000 : root.configuredPollMs)
    running: root.cliAvailable
    repeat: true
    onTriggered: root.refreshStatus()
  }

  Process {
    id: netProc
    command: ["sh", "-c", "cat /etc/twingate/network.conf 2>/dev/null || true"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var name = root.sanitizeLine(text)
        if (name.length > 0) root.networkName = name
      }
    }
  }

  Process {
    id: statusProc
    command: ["sh", "-c", "command -v twingate >/dev/null 2>&1 || exit 127; twingate status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var raw = root.sanitizeLine(text).toLowerCase()
        if (raw.length > 0) root.vpnStatus = raw
        if (root.popupOpen && root.vpnStatus === "online") {
          root.refreshResources()
        } else if (root.vpnStatus !== "online") {
          root.resourceLines = []
        }
      }
    }
    onExited: function(exitCode) {
      if (exitCode === 127) {
        root.cliAvailable = false
        root.vpnStatus = "not-running"
        root.resourceLines = []
      } else {
        root.cliAvailable = true
        if (exitCode !== 0 && root.vpnStatus === "") {
          root.vpnStatus = "not-running"
        }
      }
    }
  }

  Process {
    id: resourcesProc
    command: ["twingate", "resources"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var lines = String(text || "").split("\n")
        var out = []
        for (var i = 0; i < lines.length && out.length < 12; i++) {
          var line = root.sanitizeLine(lines[i])
          if (line.length === 0) continue
          if (line.indexOf("RESOURCE") === 0 || line.indexOf("NAME") === 0 || line.indexOf("---") === 0) continue
          out.push(line)
        }
        root.resourceLines = out
      }
    }
  }

  Process {
    id: toggleProc
    property bool notifyOnDone: false
    property bool targetStopping: false
    property string errText: ""
    property string outText: ""

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: toggleProc.outText = root.sanitizeLine(text)
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: toggleProc.errText = root.sanitizeLine(text)
    }
    onExited: function(exitCode) {
      root.busy = false
      root.busyAction = ""
      if (exitCode !== 0) {
        root.lastError = toggleProc.errText || toggleProc.outText || ("twingate exited " + exitCode)
        if (toggleProc.notifyOnDone) {
          Quickshell.execDetached(["omarchy-notification-send", "Twingate", root.lastError])
        }
      } else {
        root.lastError = ""
        if (toggleProc.targetStopping) {
          root.vpnStatus = "not-running"
          root.resourceLines = []
        }
        if (toggleProc.notifyOnDone) {
          var connectMsg = root.networkName.length > 0
            ? ("Connecting to " + root.networkName)
            : "Connecting"
          Quickshell.execDetached([
            "omarchy-notification-send",
            "Twingate",
            toggleProc.targetStopping ? "Disconnected" : connectMsg
          ])
        }
      }
      toggleProc.errText = ""
      toggleProc.outText = ""
      root.refreshStatus()
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    centerFigures: false
    text: root.glyphForStatus()
    active: root.isConnected || root.isAuthNeeded
    activeColor: root.isAuthNeeded
      ? (root.bar ? root.bar.urgent : Commons.Color.urgent)
      : Commons.Color.accent
    dimmed: false
    tooltipText: root.tooltipForStatus()
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.toggleConnection(true)
      } else {
        root.popupOpen = !root.popupOpen
        if (root.popupOpen) {
          root.refreshStatus()
          if (root.isConnected) root.refreshResources()
        }
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(280))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      Row {
        width: parent.width
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          text: root.glyphForStatus()
          color: root.isConnected ? Commons.Color.accent : Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
        }

        Column {
          width: parent.width - Style.space(28)
          spacing: Style.space(2)

          Text {
            textFormat: Text.PlainText
            text: root.networkName.length > 0
              ? (strings.t("title") + " · " + root.networkName)
              : strings.t("title")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
            elide: Text.ElideRight
            width: parent.width
          }

          Text {
            textFormat: Text.PlainText
            text: root.statusLabel()
            color: root.isConnected
              ? Commons.Color.accent
              : (root.isAuthNeeded ? Commons.Color.urgent : Commons.Color.popups.text)
            opacity: root.isConnected || root.isAuthNeeded ? 1.0 : 0.72
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
          }
        }
      }

      Text {
        visible: !root.cliAvailable
        width: parent.width
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: strings.t("hint.install")
        color: Commons.Color.popups.text
        opacity: 0.75
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }

      Text {
        visible: root.lastError.length > 0
        width: parent.width
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: root.lastError
        color: Commons.Color.urgent
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }

      Row {
        visible: root.cliAvailable
        width: parent.width
        spacing: Style.space(6)

        Button {
          width: parent.width - refreshBtn.implicitWidth - Style.space(6)
          bordered: true
          active: root.isConnected
          text: root.busy
            ? root.statusLabel()
            : (root.isConnected || root.isAuthNeeded ? strings.t("action.disconnect") : strings.t("action.connect"))
          onClicked: root.toggleConnection(false)
        }

        Button {
          id: refreshBtn
          bordered: true
          text: "󰑓"
          tooltipText: strings.t("action.refresh")
          onClicked: {
            root.refreshStatus()
            if (root.isConnected) root.refreshResources()
          }
        }
      }

      Column {
        visible: root.isConnected && root.resourceLines.length > 0
        width: parent.width
        spacing: Style.space(3)

        Text {
          textFormat: Text.PlainText
          text: strings.t("resources.heading")
          color: Commons.Color.popups.text
          opacity: 0.65
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }

        Repeater {
          model: root.resourceLines
          delegate: Text {
            width: column.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: "• " + modelData
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
          }
        }
      }

      Text {
        visible: root.cliAvailable
        width: parent.width
        textFormat: Text.PlainText
        text: strings.t("hint.rightClick")
        color: Commons.Color.popups.text
        opacity: 0.55
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }
}
