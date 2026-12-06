import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Records Edition: the dashboard (the island's Today / System / About cards) as a Records Terminal window that
// drops down from the bar. It answers rice-dashboard open / island (~/.cache/rice/island-open) while Look.records
// is on; the clock and the title on RecordsBar.qml open it too.
//   TODAY   the time, the weather and the month
//   SYSTEM  CPU, GPU, memory and disk with gold meters, how long it has been on
//   ABOUT   this computer, the shell and its updates
PanelWindow {
    id: db
    screen: Mon.screen
    property bool open: false
    property string tab: "today"
    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: db.open ? 220 : 150; easing.type: db.open ? Easing.OutCubic : Easing.InCubic } }
    function openTab(k, toggle) {
        if (toggle && open && tab === k) { open = false; return }
        tab = k; open = true
    }

    // rice-dashboard open [today|system|about] / island: "<time> <tab> [open]"
    Trigger {
        path: Look.records ? Quickshell.env("HOME") + "/.cache/rice/island-open" : ""
        every: 1500
        onFired: function(line) {
            const p = String(line).trim().split(/\s+/)
            if (p.length < 2) return
            db.openTab(p[1] === "system" || p[1] === "about" ? p[1] : "today", p[2] !== "open")
        }
    }

    // ---------- what it reads (the same sources as the island, DynIsland.qml) ----------
    property var now: new Date()
    Timer { interval: 1000; running: db.open; repeat: true; triggeredOnStart: true; onTriggered: db.now = new Date() }
    property string wCond: ""
    property string wTemp: ""
    property string wPlace: ""
    Process {
        id: wProc
        command: ["bash", "-c", "f=\"$HOME/.cache/rice/weather.txt\"; [ -n \"$(find \"$f\" -mmin -30 2>/dev/null)\" ] || \"$HOME/.local/bin/rice-weather\" >/dev/null 2>&1; cat \"$f\" 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: {
            const p = text.trim().split("|")
            if (p.length >= 2) { db.wCond = p[0].trim(); db.wTemp = p[1].trim().replace(/^\+/, ""); db.wPlace = (p[2] || "").trim() } } }
    }
    property var st: ({})
    property var disk0: null
    Process {
        running: db.open && db.tab === "system"
        command: ["bash", "-c", "exec \"$HOME/.local/bin/rice-dashboard\" stats"]
        stdout: SplitParser { onRead: function(line) {
            try { const j = JSON.parse(line); db.st = j; if (j.disks && j.disks.length > 0) db.disk0 = j.disks[0] } catch (e) { } } }
    }
    function gb(b) { return b >= 1073741824 ? (b / 1073741824).toFixed(b >= 107374182400 ? 0 : 1) + " GB" : Math.round(b / 1048576) + " MB" }
    function upText(sec) { const h = Math.floor(sec / 3600), m = Math.floor(sec / 60) % 60; return (h > 0 ? h + " H " : "") + m + " MIN" }
    property string osName: "Linux"
    property string host: ""
    property string kernel: ""
    Process {
        running: true
        command: ["bash", "-c", ". /etc/os-release 2>/dev/null; echo \"${PRETTY_NAME:-${NAME:-Linux}}\"; uname -n; uname -r"]
        stdout: StdioCollector { onStreamFinished: { const l = text.trim().split("\n"); db.osName = l[0] || "Linux"; db.host = l[1] || ""; db.kernel = l[2] || "" } }
    }
    property var up: ({ installed: "", latest: "", update: false, checked: 0 })
    property bool checking: false
    Process {
        id: upCache
        command: ["bash", "-c", "cat \"$HOME/.cache/rice/update.json\" 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { if (text.trim() !== "") db.up = JSON.parse(text) } catch (e) { } } }
    }
    Process {
        id: upProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-update\" check --json 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { if (text.trim() !== "") db.up = JSON.parse(text) } catch (e) { } db.checking = false } }
    }
    onTabChanged: if (tab === "about") upCache.running = true

    // the month shown (the arrows move it)
    property int monthOff: 0
    onOpenChanged: { if (open && !wProc.running) wProc.running = true; if (!open) monthOff = 0 }

    // ---------- the window ----------
    visible: Look.records && (open || t > 0.01)
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-records-dash"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    MouseArea { anchors.fill: parent; onClicked: db.open = false }
    Item { focus: db.open; Keys.onEscapePressed: db.open = false }

    component Lb: Text { color: Rec.gold; font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 1.4; font.weight: Font.DemiBold }
    component Val: Text { color: Rec.white; font.family: Rec.f; font.pixelSize: 13; font.letterSpacing: 0.6; font.capitalization: Font.AllUppercase; elide: Text.ElideRight }
    component Card: Rectangle { color: Qt.rgba(1, 1, 1, 0.015); border.width: 1; border.color: Rec.cardLine }
    // a measurement card: a vertical meter, its name, the big number and a line under it
    component Gauge: Card {
        id: g
        property string label: ""
        property string big: ""
        property string note: ""
        property real v: 0
        property bool none: false
        height: 92
        RecMeter { x: 10; y: 10; width: 8; height: parent.height - 20; vertical: true; value: g.none ? 0 : g.v; warn: g.v >= 0.9 }
        Column {
            x: 28; y: 8; width: parent.width - 36
            Lb { text: g.label + ":" }
            Text { text: g.none ? "—" : g.big; color: Rec.white; font.family: Rec.brand; font.pixelSize: 30; font.weight: Font.DemiBold }
            Text { width: parent.width; elide: Text.ElideRight; text: g.note; color: "#c6cede"; font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 1.2 }
        }
    }

    RecWindow {
        id: win
        width: Math.min(620, db.width - 24)
        height: 470
        x: (db.width - width) / 2
        y: 40 - 14 * (1 - db.t)
        opacity: db.t
        title: "DASHBOARD"
        icon: db.tab === "system" ? "memory" : (db.tab === "about" ? "info" : "calendar_today")
        glyph: db.tab === "system" ? "" : (db.tab === "about" ? "" : "")
        crumbs: "› " + db.tab.toUpperCase()
        closable: true
        onCloseClicked: db.open = false
        MouseArea { anchors.fill: parent }

        Rectangle {
            id: acts
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 8; rightMargin: 8; topMargin: 8 }
            height: 32
            color: Rec.slate2; border.width: 1; border.color: Rec.edge
            Row {
                x: 1; y: 1; height: 30
                RecAct { text: "TODAY"; on: db.tab === "today"; onClicked: db.tab = "today" }
                RecAct { text: "SYSTEM"; on: db.tab === "system"; onClicked: db.tab = "system" }
                RecAct { text: "ABOUT"; on: db.tab === "about"; onClicked: db.tab = "about" }
            }
            RecAct { anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: 1 } text: "CONTROL"
                     onClicked: { db.open = false; Rec.run("\"$HOME/.local/bin/rice-cc\" open") } }
        }

        Rectangle {
            anchors { left: parent.left; right: parent.right; top: acts.bottom; bottom: parent.bottom; margins: 8 }
            color: Rec.navy; border.width: 1; border.color: "#10182a"
            clip: true

            // ================= TODAY =================
            Item {
                anchors.fill: parent; anchors.margins: 12
                visible: db.tab === "today"
                RecHead { id: th; width: parent.width; title: "TODAY"; icon: "calendar_today"; glyph: ""
                          sub: Rec.day[db.now.getDay()] + " // " + Rec.two(db.now.getDate()) + " " + Rec.mon[db.now.getMonth()] + " " + db.now.getFullYear() }
                // left: the time and the weather
                Column {
                    id: leftCol
                    y: th.height + 10
                    width: (parent.width - 12) * 0.44
                    spacing: 10
                    Rectangle {
                        width: parent.width; height: 96; color: Rec.navy2
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Rec.goldDim }
                        Column {
                            x: 14; anchors.verticalCenter: parent.verticalCenter
                            Lb { text: "LOCAL TIME:" }
                            Text { text: Rec.two(db.now.getHours()) + ":" + Rec.two(db.now.getMinutes()) + ":" + Rec.two(db.now.getSeconds())
                                   color: Rec.white; font.family: Rec.brand; font.pixelSize: 42; font.weight: Font.DemiBold; font.letterSpacing: 2 }
                        }
                    }
                    Card {
                        width: parent.width; height: wcol.implicitHeight + 20
                        Column {
                            id: wcol
                            x: 12; y: 10; width: parent.width - 24; spacing: 1
                            Lb { text: "CONDITION:" }
                            Val { width: parent.width; text: db.wCond !== "" ? db.wCond : "NO SIGNAL" }
                            Lb { text: "TEMPERATURE:"; topPadding: 4 }
                            Text { text: db.wTemp !== "" ? db.wTemp : "—"; color: Rec.white; font.family: Rec.brand; font.pixelSize: 28; font.weight: Font.DemiBold }
                            Lb { text: "LOCATION:"; topPadding: 2; visible: db.wPlace !== "" }
                            Val { width: parent.width; text: db.wPlace; visible: text !== ""; font.pixelSize: 11 }
                        }
                    }
                }
                // right: the month (the arrows move it)
                Card {
                    anchors { left: leftCol.right; leftMargin: 12; right: parent.right; top: leftCol.top }
                    height: cal.implicitHeight + 22
                    Column {
                        id: cal
                        x: 10; y: 10; width: parent.width - 20; spacing: 6
                        readonly property var shown: new Date(db.now.getFullYear(), db.now.getMonth() + db.monthOff, 1)
                        readonly property int lead: (shown.getDay() + 6) % 7
                        readonly property int days: new Date(shown.getFullYear(), shown.getMonth() + 1, 0).getDate()
                        Item {
                            width: parent.width; height: 22
                            Text { anchors.verticalCenter: parent.verticalCenter; text: Rec.mon[cal.shown.getMonth()] + " " + cal.shown.getFullYear()
                                   color: Rec.gold; font.family: Rec.f; font.pixelSize: 13; font.weight: Font.DemiBold; font.letterSpacing: 3 }
                            Row {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                RecAct { implicitHeight: 22; pad: 8; text: "‹"; onClicked: db.monthOff-- }
                                RecAct { implicitHeight: 22; pad: 8; text: "NOW"; visible: db.monthOff !== 0; onClicked: db.monthOff = 0 }
                                RecAct { implicitHeight: 22; pad: 8; text: "›"; onClicked: db.monthOff++ }
                            }
                        }
                        Grid {
                            columns: 7; width: parent.width; spacing: 3
                            readonly property real cw: (width - 18) / 7
                            Repeater {
                                model: ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
                                Text { required property var modelData; width: parent.cw; horizontalAlignment: Text.AlignHCenter; text: modelData; color: Rec.gold; font.family: Rec.f; font.pixelSize: 9; font.letterSpacing: 1.2 }
                            }
                            Repeater {
                                model: cal.lead + cal.days
                                Rectangle {
                                    required property int index
                                    readonly property int d: index - cal.lead + 1
                                    readonly property bool today: db.monthOff === 0 && d === db.now.getDate()
                                    width: parent.cw; height: 26
                                    color: today ? Rec.gold : "transparent"
                                    border.width: d > 0 ? 1 : 0; border.color: today ? Rec.gold : Rec.navyLine
                                    Text { anchors.centerIn: parent; visible: parent.d > 0; text: Rec.two(parent.d); color: parent.today ? Rec.ink : Rec.white
                                           font.family: Rec.f; font.pixelSize: 11; font.weight: parent.today ? Font.Bold : Font.Normal }
                                }
                            }
                        }
                    }
                }
            }

            // ================= SYSTEM =================
            Item {
                anchors.fill: parent; anchors.margins: 12
                visible: db.tab === "system"
                RecHead { id: sh; width: parent.width; title: "SYSTEM STATUS"; icon: "memory"; glyph: ""
                          sub: db.st.uptime ? "UPTIME // " + db.upText(db.st.uptime) : "READING…" }
                Grid {
                    y: sh.height + 10
                    width: parent.width
                    columns: 2; spacing: 10
                    readonly property real cw: (width - 10) / 2
                    Gauge { width: parent.cw; label: "PROCESSOR"; v: db.st.cpu ? db.st.cpu.usage / 100 : 0
                            big: db.st.cpu ? Math.round(db.st.cpu.usage) + "%" : "—"
                            note: db.st.cpu && db.st.cpu.temp != null ? "TEMP // " + Math.round(db.st.cpu.temp) + "°C" : "CPU" }
                    Gauge { width: parent.cw; label: "GRAPHICS"; none: !db.st.gpu || db.st.gpu.usage === null
                            v: db.st.gpu && db.st.gpu.usage !== null ? db.st.gpu.usage / 100 : 0
                            big: db.st.gpu && db.st.gpu.usage !== null ? Math.round(db.st.gpu.usage) + "%" : "—"
                            note: db.st.gpu && db.st.gpu.temp != null ? "TEMP // " + Math.round(db.st.gpu.temp) + "°C" : (db.st.gpu && db.st.gpu.usage !== null ? "GPU" : "NOT READABLE") }
                    Gauge { width: parent.cw; label: "MEMORY"; v: db.st.mem ? db.st.mem.pct / 100 : 0
                            big: db.st.mem ? Math.round(db.st.mem.pct) + "%" : "—"
                            note: db.st.mem ? db.gb(db.st.mem.used) + " / " + db.gb(db.st.mem.total) : "RAM" }
                    Gauge { width: parent.cw; label: "DISK"; v: db.disk0 ? db.disk0.pct / 100 : 0
                            big: db.disk0 ? Math.round(db.disk0.pct) + "%" : "—"
                            note: db.disk0 ? (db.disk0.mount === "/" ? "SYSTEM DISK" : db.disk0.mount) + " · " + db.gb(db.disk0.used) + " / " + db.gb(db.disk0.total) : "SYSTEM DISK" }
                }
            }

            // ================= ABOUT =================
            Item {
                anchors.fill: parent; anchors.margins: 12
                visible: db.tab === "about"
                RecHead { id: ah; width: parent.width; title: "SYSTEM RECORD"; icon: "info"; glyph: ""; sub: "NODE // " + db.host.toUpperCase() }
                Rectangle {
                    y: ah.height + 10
                    width: parent.width; height: acol.implicitHeight + 28
                    color: Rec.navy2
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Rec.goldDim }
                    Column {
                        id: acol
                        x: 18; y: 14; width: parent.width - 180; spacing: 1
                        Lb { text: "OPERATING SYSTEM:" }
                        Val { width: parent.width; text: db.osName; font.pixelSize: 17 }
                        Lb { text: "KERNEL:"; topPadding: 6 }
                        Val { width: parent.width; text: db.kernel }
                        Lb { text: "SHELL:"; topPadding: 6 }
                        Val { width: parent.width; text: "DARKSHADOW'S SHELL" + (db.up.installed ? " V" + db.up.installed : "") + " // RECORDS EDITION" }
                        Lb { text: "UPDATES:"; topPadding: 6 }
                        Val { width: parent.width; color: db.up.update ? Rec.gold : Rec.white
                              text: db.checking ? "CHECKING…" : (db.up.update ? "V" + db.up.latest + " AVAILABLE" : (db.up.checked ? "UP TO DATE" : "NOT CHECKED YET")) }
                    }
                    Column {
                        anchors { right: parent.right; rightMargin: 18; top: parent.top; topMargin: 14 }
                        spacing: 10
                        Rectangle {
                            anchors.right: parent.right
                            width: stamp.implicitWidth + 20; height: stamp.implicitHeight + 8
                            color: "transparent"; border.width: 2; border.color: Rec.gold; rotation: -4; opacity: 0.85
                            Text { id: stamp; anchors.centerIn: parent; text: "CLASSIFIED"; color: Rec.gold; font.family: Rec.f; font.pixelSize: 12; font.letterSpacing: 3.6 }
                        }
                    }
                }
                Row {
                    anchors { bottom: parent.bottom; left: parent.left }
                    RecAct { gold: true; text: db.checking ? "CHECKING…" : "CHECK FOR UPDATES"; enabled: !db.checking
                             onClicked: if (!upProc.running) { db.checking = true; upProc.running = true } }
                    RecAct { text: "SETTINGS"; onClicked: { db.open = false; Rec.run("\"$HOME/.local/bin/rice-settings\"") } }
                }
            }
        }
    }
}
