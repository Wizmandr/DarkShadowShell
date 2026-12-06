import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import QtQuick

// Records Edition: the control center (ALERTS on the bar, SUPER + N, rice-cc) as a Records Terminal window.
// It does everything ControlCenter.qml does (that one stays shut while Look.records is on):
//   CONTROL   brightness, volume and microphone meters, Wi-Fi and Bluetooth, the quick switches, the music and your
//             notifications ("transmissions", one record card each, grouped by app)
//   OVERVIEW  the time, this month, and how busy the computer is
PanelWindow {
    id: cc
    screen: Mon.screen
    property var nf: null                      // Notifs.qml
    property bool open: false
    property string tab: "control"
    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: cc.open ? 240 : 160; easing.type: cc.open ? Easing.OutCubic : Easing.InCubic } }
    onOpenChanged: if (open) refresh()

    // ---------- data (the same sources as ControlCenter.qml) ----------
    property var sv: ({})
    property string ssid: ""
    property string btDev: ""
    property int bright: -1
    property bool recording: false
    property real recStart: 0
    property var now: new Date()
    readonly property var st: Stats.st
    StatsHold { on: cc.open && cc.tab === "overview" }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [cc.sink, cc.source] }
    readonly property string recTime: {
        const s = Math.max(0, Math.floor(now.getTime() / 1000 - recStart))
        return Rec.two(Math.floor(s / 3600)) + ":" + Rec.two(Math.floor(s / 60) % 60) + ":" + Rec.two(s % 60)
    }
    Process {
        id: svProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-services\" state 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { cc.sv = JSON.parse(text) } catch (e) { } } }
    }
    Process {
        id: netProc
        command: ["bash", "-c", [
            "echo \"ssid=$(nmcli -t -f active,ssid dev wifi 2>/dev/null | sed -n 's/^yes://p' | head -1)\"",
            "echo \"bt=$(bluetoothctl devices Connected 2>/dev/null | head -1 | cut -d' ' -f3-)\"",
            "command -v brightnessctl >/dev/null && echo \"br=$(brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d %)\""
        ].join("; ")]
        stdout: StdioCollector {
            onStreamFinished: {
                text.split("\n").forEach(function(l) {
                    const i = l.indexOf("="); if (i < 0) return
                    const k = l.substring(0, i), v = l.substring(i + 1).trim()
                    if (k === "ssid") cc.ssid = v
                    else if (k === "bt") cc.btDev = v
                    else if (k === "br") { const n = parseInt(v); cc.bright = isNaN(n) ? -1 : n }
                })
            }
        }
    }
    Trigger {
        path: Quickshell.env("HOME") + "/.cache/rice/record.json"
        every: 2000
        onContent: function(t) {
            let j = null
            try { j = t.trim() !== "" ? JSON.parse(t) : null } catch (e) { j = null }
            cc.recording = j !== null
            if (j) cc.recStart = j.start || Date.now() / 1000
        }
    }
    function refresh() { if (!svProc.running) svProc.running = true; if (!netProc.running) netProc.running = true; now = new Date() }
    Timer { interval: 4000; running: cc.open; repeat: true; onTriggered: cc.refresh() }
    Timer { interval: 1000; running: cc.open; repeat: true; onTriggered: cc.now = new Date() }
    Timer { id: again; interval: 900; onTriggered: cc.refresh() }
    function bin(a) { Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/" + a[0] + "\" \"${@}\"", "_"].concat(a.slice(1))) }
    function sh(c) { Quickshell.execDetached(["bash", "-c", c]) }
    function flip(key) {
        const n = Object.assign({}, sv); n[key] = !sv[key]; sv = n
        if (key === "dnd" && nf && nf.shellMode) nf.setDnd(n.dnd)
        else bin(["rice-services", "set", key, n[key] ? "on" : "off"])
        again.restart()
    }
    // the same "cc-open" message the bell, SUPER + N and rice-cc send (ControlCenter.qml ignores it in Records)
    Trigger {
        name: "cc-open"; fresh: true
        onFired: function(o) {
            if (!Look.records) return
            const w = o.split(" ")[1] || "toggle"
            cc.open = w === "open" ? true : (w === "close" ? false : !cc.open)
        }
    }

    // notifications in groups, one per app, the newest first (as ControlCenter.qml)
    property var openGroups: ({})
    readonly property var groups: {
        if (!nf || !nf.shellMode) return []
        const l = nf.list.slice().reverse()
        const by = {}, out = []
        for (const n of l) {
            const a = String(n.appName || "") || "Other"
            if (!by[a]) { by[a] = { app: a, items: [] }; out.push(by[a]) }
            by[a].items.push(n)
        }
        return out
    }

    // ---------- the window ----------
    visible: Look.records && (open || t > 0.01)
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-cc"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    MouseArea { anchors.fill: parent; onClicked: cc.open = false }
    Item { id: focusSink; focus: cc.open; Keys.onEscapePressed: cc.open = false }

    // ---------- pieces ----------
    component Lb: Text { color: Rec.gold; font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 1.4; font.weight: Font.DemiBold }
    component Val: Text { color: Rec.white; font.family: Rec.f; font.pixelSize: 12; font.letterSpacing: 0.6; font.capitalization: Font.AllUppercase; elide: Text.ElideRight }
    // a meter you drag: BRIGHTNESS ▮▮▮▮▯▯ 62%  [MUTE]
    component Level: Item {
        id: lv
        property string label: ""
        property real v: 0
        property bool off: false
        property string toggleText: ""
        signal moved(real v)
        signal toggled()
        height: 26
        Lb { id: lvl; width: 92; anchors.verticalCenter: parent.verticalCenter; text: lv.label; font.pixelSize: 10 }
        RecMeter {
            anchors { left: lvl.right; right: pct.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            height: 10; interactive: true; value: lv.v; off: lv.off
            onMoved: x => lv.moved(x)
        }
        Text {
            id: pct
            anchors { right: tgl.left; rightMargin: tgl.visible ? 8 : 0; verticalCenter: parent.verticalCenter }
            width: 42; horizontalAlignment: Text.AlignRight
            text: lv.off ? "OFF" : Math.round(lv.v * 100) + "%"
            color: lv.off ? Rec.red : Rec.white; font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 1
        }
        RecAct { id: tgl; visible: lv.toggleText !== ""; anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                 implicitHeight: 22; pad: 8; text: lv.toggleText; on: lv.off; onClicked: lv.toggled() }
    }
    // a link card (Wi-Fi, Bluetooth): click to turn it on or off, › opens its menu
    component Link: Rectangle {
        id: lk
        property string label: ""
        property string value: ""
        property string state_: ""
        property bool on: false
        signal clicked()
        signal more()
        height: 64
        color: lm.containsMouse ? Rec.goldA(0.06) : Qt.rgba(1, 1, 1, 0.015)
        border.width: 1; border.color: lm.containsMouse || lk.on ? Rec.gold : Rec.cardLine
        MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play(lk.on ? "switch-off" : "switch-on"); lk.clicked() } }
        Column {
            x: 10; y: 8; width: parent.width - 48
            Lb { text: lk.label + ":" }
            Val { width: parent.width; text: lk.value }
            Lb { text: "STATUS:"; topPadding: 2 }
            Val { width: parent.width; text: lk.state_; font.pixelSize: 11; color: lk.on ? Rec.gold : Rec.dim }
        }
        Rectangle {
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: 34
            color: mm.containsMouse ? Rec.goldA(0.16) : "transparent"
            Rectangle { width: 1; height: parent.height; color: Rec.cardLine }
            Text { anchors.centerIn: parent; text: "›"; color: Rec.gold; font.pixelSize: 22 }
            MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); lk.more() } }
        }
    }
    // a quick switch, like a Records side button: its name over a meter that is full while it is on
    component Switch: Rectangle {
        id: sw
        property string label: ""
        property string note: ""
        property bool on: false
        property bool toggle: true
        signal clicked()
        height: 42
        color: Rec.bar2
        border.width: 1; border.color: sw.on ? Rec.gold : (swm.containsMouse ? Rec.line : Rec.sideLine)
        Rectangle { visible: sw.on; width: 3; height: parent.height; color: Rec.gold }
        Column {
            x: 8; y: 7; width: parent.width - 14; spacing: 5
            Text { width: parent.width; elide: Text.ElideRight; text: sw.label + (sw.note ? "  " + sw.note : ""); color: sw.on ? Rec.gold : Rec.white
                   font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 1 }
            Rectangle {
                width: parent.width; height: 3; color: Rec.meterGround
                Rectangle { width: parent.width * (sw.toggle ? (sw.on ? 1 : 0.12) : Rec.level(sw.label)); height: parent.height; color: Rec.gold
                            Behavior on width { NumberAnimation { duration: 200 } } }
            }
        }
        MouseArea { id: swm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { Sfx.play(sw.toggle ? (sw.on ? "switch-off" : "switch-on") : "click"); sw.clicked() } }
    }

    // ---------- the panel: a Records window that slides in from the right ----------
    RecWindow {
        id: panel
        width: Math.min(470, cc.width - 24)
        x: cc.width - width - 12 + 40 * (1 - cc.t)
        anchors { top: parent.top; bottom: parent.bottom; topMargin: 42; bottomMargin: 12 }
        opacity: cc.t
        title: cc.tab === "control" ? "CONTROL" : "OVERVIEW"
        icon: cc.tab === "control" ? "tune" : "dashboard"
        glyph: cc.tab === "control" ? "" : ""
        closable: true
        onCloseClicked: cc.open = false
        MouseArea { anchors.fill: parent }

        // the action row (like Records' ◂ BACK / OPEN / COPY PATH row)
        Rectangle {
            id: acts
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 8; rightMargin: 8; topMargin: 8 }
            height: 32
            color: Rec.slate2; border.width: 1; border.color: Rec.edge
            Row {
                x: 1; y: 1; height: 30
                RecAct { text: "CONTROL"; on: cc.tab === "control"; onClicked: cc.tab = "control" }
                RecAct { text: "OVERVIEW"; on: cc.tab === "overview"; onClicked: cc.tab = "overview" }
                RecAct { text: "SETTINGS"; onClicked: { cc.open = false; cc.bin(["rice-settings", "10"]) } }
            }
        }

        // the navy area with everything in it
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: acts.bottom; bottom: parent.bottom; margins: 8 }
            color: Rec.navy
            border.width: 1; border.color: "#10182a"
            clip: true
            Flickable {
                id: fl
                anchors.fill: parent
                anchors.margins: 12
                anchors.rightMargin: 8
                contentHeight: cc.tab === "control" ? ctl.implicitHeight : ov.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                // ================= CONTROL =================
                Column {
                    id: ctl
                    visible: cc.tab === "control"
                    width: fl.width - 4
                    spacing: 10

                    RecHead { width: parent.width; title: "SYSTEM CONTROLS"; icon: "tune"; glyph: ""; sub: "NODE // " + (cc.sv.host || "LOCAL") }
                    Level {
                        width: parent.width
                        visible: cc.bright >= 0
                        label: "BRIGHTNESS"; v: cc.bright / 100
                        onMoved: x => { const p = Math.max(1, Math.round(x * 100)); cc.bright = p; cc.sh("brightnessctl -q set " + p + "%") }
                    }
                    Level {
                        width: parent.width
                        readonly property bool mt: cc.sink && cc.sink.audio ? cc.sink.audio.muted : false
                        label: "VOLUME"; v: Vol.of(cc.sink); off: mt; toggleText: "MUTE"
                        onMoved: x => Vol.set(cc.sink, x)
                        onToggled: if (cc.sink && cc.sink.audio) cc.sink.audio.muted = !cc.sink.audio.muted
                    }
                    Level {
                        width: parent.width
                        readonly property bool mt: cc.source && cc.source.audio ? cc.source.audio.muted : false
                        label: "MICROPHONE"; v: cc.source && cc.source.audio ? cc.source.audio.volume : 0; off: mt; toggleText: "MUTE"
                        onMoved: x => { if (cc.source && cc.source.audio) { cc.source.audio.muted = false; cc.source.audio.volume = x } }
                        onToggled: cc.bin(["rice-volume", "mic"])
                    }
                    Row {
                        width: parent.width
                        spacing: 10
                        Link {
                            width: (parent.width - 10) / 2
                            label: "NETWORK"; on: cc.sv.wifi === true
                            value: cc.sv.wifi === true && cc.ssid !== "" ? cc.ssid : "WI-FI"
                            state_: cc.sv.wifi === true ? (cc.ssid !== "" ? "CONNECTED" : "ON") : "OFF"
                            onClicked: cc.flip("wifi")
                            onMore: { cc.open = false; cc.bin(["rice-wifi", String(Math.round(cc.width - 300))]) }
                        }
                        Link {
                            width: (parent.width - 10) / 2
                            label: "BLUETOOTH"; on: cc.sv.bluetooth === true
                            value: cc.btDev !== "" ? cc.btDev : (cc.sv.bluetooth === true ? "NO DEVICE" : "BLUETOOTH")
                            state_: cc.sv.bluetooth === true ? (cc.btDev !== "" ? "CONNECTED" : "ON") : "OFF"
                            onClicked: cc.flip("bluetooth")
                            onMore: { cc.open = false; cc.bin(["rice-bluetooth", String(Math.round(cc.width - 300))]) }
                        }
                    }
                    Grid {
                        width: parent.width
                        columns: 4
                        spacing: 7
                        readonly property real tw: (width - 3 * 7) / 4
                        Switch { width: parent.tw; label: "DND"; on: cc.nf && cc.nf.shellMode ? cc.nf.dnd : cc.sv.dnd === true; onClicked: cc.flip("dnd") }
                        Switch { width: parent.tw; label: "NIGHT LIGHT"; on: cc.sv.nightlight === true; onClicked: cc.flip("nightlight") }
                        Switch { width: parent.tw; label: "KEEP AWAKE"; on: cc.sv.awake === true; onClicked: cc.flip("awake") }
                        Switch { width: parent.tw; label: "AIRPLANE"; on: cc.sv.airplane === true; onClicked: cc.flip("airplane") }
                        Switch { width: parent.tw; label: "SCREENSHOT"; toggle: false; onClicked: { cc.open = false; shotT.restart() } }
                        Switch { width: parent.tw; label: cc.recording ? "STOP " + cc.recTime : "RECORD"; on: cc.recording
                                 onClicked: { cc.bin(["rice-hotcorner", "record", cc.recording ? "stop" : "full"]); if (cc.recording) cc.recording = false; else cc.open = false } }
                        Switch {
                            width: parent.tw
                            readonly property string p: cc.sv.profile || ""
                            visible: !!(cc.sv.have && cc.sv.have.powerprofilesctl === true)
                            label: "POWER"; note: p === "performance" ? "HIGH" : (p === "power-saver" ? "LOW" : "MED"); on: p === "performance"
                            onClicked: {
                                const next = p === "power-saver" ? "balanced" : (p === "balanced" ? "performance" : "power-saver")
                                const n = Object.assign({}, cc.sv); n.profile = next; cc.sv = n
                                cc.bin(["rice-services", "profile", next]); again.restart()
                            }
                        }
                        Switch { width: parent.tw; label: "TERMINAL"; toggle: false; onClicked: { cc.open = false; cc.sh("kitty >/dev/null 2>&1 &") } }
                    }
                    Timer { id: shotT; interval: 450; onTriggered: cc.bin(["rice-hotcorner", "shot", "region"]) }

                    // ---- now playing: a record card for the music
                    RecHead { width: parent.width; visible: Player.has; title: "NOW PLAYING"; icon: "music_note"; glyph: ""; sub: Player.playing ? "SIGNAL // LIVE" : "SIGNAL // PAUSED" }
                    Rectangle {
                        width: parent.width; height: 118
                        visible: Player.has
                        color: Qt.rgba(1, 1, 1, 0.015); border.width: 1; border.color: Rec.cardLine
                        Instantiator { model: cc.open && cc.tab === "control" ? 1 : 0
                                       delegate: QtObject { Component.onCompleted: Player.hold(); Component.onDestruction: Player.release() } }
                        Rectangle {
                            id: cover
                            x: 10; anchors.verticalCenter: parent.verticalCenter
                            width: 96; height: 96; color: "#0f1626"; border.width: 1; border.color: "#8a96b2"
                            Image { anchors.fill: parent; anchors.margins: 1; source: Player.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: status === Image.Ready }
                            MIcon { anchors.centerIn: parent; visible: Player.art === ""; size: 34; name: "music_note"; glyph: ""; color: "#dfe5ee" }
                        }
                        Column {
                            x: cover.x + cover.width + 12; y: 8
                            width: parent.width - x - 10
                            spacing: 1
                            Lb { text: "TITLE:" }
                            Val { width: parent.width; text: Player.title }
                            Lb { text: "ARTIST:"; visible: Player.artist !== "" }
                            Val { width: parent.width; text: Player.artist; visible: Player.artist !== ""; font.pixelSize: 11 }
                            Item { width: 1; height: 5 }
                            RecMeter { width: parent.width; height: 8; interactive: true; value: Player.frac; onMoved: v => Player.seekTo(v) }
                            Row {
                                topPadding: 6
                                spacing: 0
                                RecAct { pad: 9; implicitHeight: 24; text: "◂◂"; onClicked: Player.prev() }
                                RecAct { pad: 9; implicitHeight: 24; text: "-10"; onClicked: Player.seekBy(-10) }
                                RecAct { pad: 12; implicitHeight: 24; gold: true; text: Player.playing ? "PAUSE" : "PLAY"; onClicked: Player.toggle() }
                                RecAct { pad: 9; implicitHeight: 24; text: "+10"; onClicked: Player.seekBy(10) }
                                RecAct { pad: 9; implicitHeight: 24; text: "▸▸"; onClicked: Player.next() }
                            }
                        }
                        Text { anchors { right: parent.right; top: parent.top; margins: 8 } visible: Player.length > 0
                               text: Player.clock(Player.pos) + " / " + Player.clock(Player.length); color: "#c6cede"; font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 1.2 }
                    }

                    // ---- notifications: "transmissions", one record card each
                    RecHead {
                        width: parent.width
                        title: "TRANSMISSIONS"; icon: "notifications"; glyph: ""
                        count: cc.nf && cc.nf.shellMode ? cc.nf.count + (cc.nf.count === 1 ? " RECORD" : " RECORDS") : ""
                        RecAct { visible: !!cc.nf && cc.nf.shellMode && cc.nf.count > 0; implicitHeight: 24; pad: 10; text: "CLEAR ALL"
                                 onClicked: { Sfx.play("remove"); cc.nf.clearAll() } }
                    }
                    Repeater {
                        model: cc.groups
                        delegate: Column {
                            id: grp
                            required property var modelData
                            readonly property bool many: modelData.items.length > 1
                            readonly property bool opened: cc.openGroups[modelData.app] === true
                            width: ctl.width
                            spacing: 6
                            Item {   // the app's line: name, how many, show all, clear
                                visible: grp.many
                                width: parent.width; height: 24
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                    Text { text: grp.modelData.app.toUpperCase() + " //"; color: Rec.gold; font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 1.6; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: grp.modelData.items.length + " RECORDS"; color: Rec.white; font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 1.4; anchors.verticalCenter: parent.verticalCenter }
                                }
                                Row {
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                    RecAct { implicitHeight: 22; pad: 8; text: grp.opened ? "SHOW LESS" : "SHOW ALL"
                                             onClicked: { const o = Object.assign({}, cc.openGroups); o[grp.modelData.app] = !grp.opened; cc.openGroups = o } }
                                    RecAct { implicitHeight: 22; pad: 8; text: "×"
                                             onClicked: { Sfx.play("remove"); const l = grp.modelData.items.slice(); for (const n of l) cc.nf.dismiss(n) } }
                                }
                            }
                            Repeater {
                                model: grp.many && !grp.opened ? [grp.modelData.items[0]] : grp.modelData.items
                                delegate: Rectangle {
                                    id: card
                                    required property var modelData
                                    readonly property var n: modelData
                                    width: grp.width
                                    height: cardCol.implicitHeight + 34
                                    color: Qt.rgba(1, 1, 1, 0.015)
                                    border.width: 1; border.color: n && n.urgency === 2 ? Rec.red : Rec.cardLine
                                    Rectangle {   // the app's picture, like a card's icon
                                        id: nIco
                                        x: 10; y: 10; width: 42; height: 42; color: "#0f1626"; border.width: 1; border.color: "#8a96b2"
                                        Image { anchors.fill: parent; anchors.margins: 1; fillMode: Image.PreserveAspectCrop; asynchronous: true
                                                source: card.n ? (card.n.image || Icons.src(card.n.appIcon || "")) : ""; visible: status === Image.Ready }
                                        MIcon { anchors.centerIn: parent; size: 20; name: "notifications"; glyph: ""; color: "#dfe5ee"
                                                visible: parent.children[0].status !== Image.Ready }
                                    }
                                    Column {
                                        id: cardCol
                                        x: nIco.x + nIco.width + 12; y: 8
                                        width: parent.width - x - 34
                                        spacing: 1
                                        Lb { text: "SOURCE:" }
                                        Val { width: parent.width; text: card.n ? (card.n.appName || "UNKNOWN") : "" }
                                        Lb { text: "SUBJECT:"; visible: !!card.n && card.n.summary !== "" }
                                        Val { width: parent.width; text: card.n ? card.n.summary : ""; visible: text !== "" }
                                        Lb { text: "CONTENT:"; visible: !!card.n && card.n.body !== "" }
                                        Text { width: parent.width; text: card.n ? card.n.body : ""; visible: text !== ""; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight
                                               textFormat: Text.StyledText; color: "#dfe5ee"; font.family: Rec.f; font.pixelSize: 12 }
                                        Row {
                                            visible: !!card.n && card.n.actions && card.n.actions.some(a => a.text && a.text.trim() !== "")
                                            topPadding: 6
                                            Repeater {
                                                // actions with a name (the unnamed "default" one is what clicking the pop-up does)
                                                model: card.n && card.n.actions ? card.n.actions.filter(a => a.text && a.text.trim() !== "") : []
                                                RecAct { required property var modelData; implicitHeight: 24; pad: 10; text: modelData.text
                                                         onClicked: { modelData.invoke(); cc.nf.dismiss(card.n) } }
                                            }
                                        }
                                    }
                                    Row {   // the record line
                                        x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; spacing: 6
                                        Rectangle { width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter; border.width: 1; border.color: Rec.gold
                                                    color: card.n && card.n.urgency === 2 ? Rec.gold : "transparent" }
                                        Text { text: "ID T-" + (Rec.hash((card.n ? card.n.appName + card.n.summary : "")) % 9 + 1) + "/" + Rec.two(cc.now.getDate()) + "." + (cc.now.getMonth() + 1)
                                               + (card.n && card.n.urgency === 2 ? " · PRIORITY" : "")
                                               color: "#c6cede"; font.family: Rec.f; font.pixelSize: 9; font.letterSpacing: 1.3 }
                                    }
                                    Text {   // dismiss
                                        anchors { right: parent.right; top: parent.top; margins: 6 }
                                        text: "×"; font.pixelSize: 18; color: xm.containsMouse ? Rec.gold : Rec.lineDim
                                        MouseArea { id: xm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                    onClicked: { Sfx.play("remove"); cc.nf.dismiss(card.n) } }
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        visible: !!cc.nf && cc.nf.shellMode && cc.nf.count === 0
                        width: parent.width; horizontalAlignment: Text.AlignHCenter
                        topPadding: 18; bottomPadding: 18
                        text: "NO TRANSMISSIONS — ALL CAUGHT UP"
                        color: "#9aa7c4"; font.family: Rec.f; font.pixelSize: 12; font.letterSpacing: 3
                    }
                    Column {   // swaync shows them
                        visible: !(cc.nf && cc.nf.shellMode)
                        width: parent.width; spacing: 8
                        Text { width: parent.width; wrapMode: Text.Wrap; color: "#dfe5ee"; font.family: Rec.f; font.pixelSize: 12
                               text: "SWAYNC SHOWS YOUR NOTIFICATIONS NOW. LET THE SHELL SHOW THEM HERE, WITH ITS OWN POP-UPS?" }
                        Row {
                            RecAct { gold: true; text: "USE THE SHELL"; onClicked: cc.bin(["rice-cc", "engine", "shell"]) }
                            RecAct { text: "OPEN SWAYNC"; onClicked: { cc.open = false; cc.sh("swaync-client -t -sw") } }
                        }
                    }
                }

                // ================= OVERVIEW =================
                Column {
                    id: ov
                    visible: cc.tab === "overview"
                    width: fl.width - 4
                    spacing: 12

                    RecHead { width: parent.width; title: "SYSTEM OVERVIEW"; icon: "dashboard"; glyph: ""; sub: Rec.day[cc.now.getDay()] + " // " + Rec.two(cc.now.getDate()) + " " + Rec.mon[cc.now.getMonth()] + " " + cc.now.getFullYear() }
                    // the time, as a record
                    Rectangle {
                        width: parent.width; height: 104
                        color: Rec.navy2
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Rec.goldDim }
                        Column {
                            x: 18; anchors.verticalCenter: parent.verticalCenter
                            Lb { text: "LOCAL TIME:"; font.pixelSize: 11 }
                            Text { text: Rec.two(cc.now.getHours()) + ":" + Rec.two(cc.now.getMinutes()) + ":" + Rec.two(cc.now.getSeconds())
                                   color: Rec.white; font.family: Rec.brand; font.pixelSize: 46; font.weight: Font.DemiBold; font.letterSpacing: 3 }
                        }
                        Rectangle {
                            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                            width: stamp.implicitWidth + 20; height: stamp.implicitHeight + 8
                            color: "transparent"; border.width: 2; border.color: Rec.gold; rotation: -4; opacity: 0.85
                            Text { id: stamp; anchors.centerIn: parent; text: Rec.day[cc.now.getDay()]; color: Rec.gold; font.family: Rec.f; font.pixelSize: 13; font.letterSpacing: 4 }
                        }
                    }
                    // this month
                    Rectangle {
                        width: parent.width; height: cal.implicitHeight + 24
                        color: Qt.rgba(1, 1, 1, 0.015); border.width: 1; border.color: Rec.cardLine
                        Column {
                            id: cal
                            x: 12; y: 12; width: parent.width - 24; spacing: 6
                            readonly property var first: new Date(cc.now.getFullYear(), cc.now.getMonth(), 1)
                            readonly property int lead: (first.getDay() + 6) % 7
                            readonly property int days: new Date(cc.now.getFullYear(), cc.now.getMonth() + 1, 0).getDate()
                            Text { text: Rec.mon[cc.now.getMonth()] + " " + cc.now.getFullYear(); color: Rec.gold; font.family: Rec.f; font.pixelSize: 13; font.weight: Font.DemiBold; font.letterSpacing: 3 }
                            Grid {
                                columns: 7
                                width: parent.width
                                spacing: 3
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
                                        readonly property bool today: d === cc.now.getDate()
                                        width: parent.cw; height: 28
                                        color: today ? Rec.gold : "transparent"
                                        border.width: d > 0 ? 1 : 0; border.color: today ? Rec.gold : Rec.navyLine
                                        Text { anchors.centerIn: parent; visible: parent.d > 0; text: Rec.two(parent.d); color: parent.today ? Rec.ink : Rec.white
                                               font.family: Rec.f; font.pixelSize: 12; font.weight: parent.today ? Font.Bold : Font.Normal }
                                    }
                                }
                            }
                        }
                    }
                    // how busy the computer is: a record card each, with a size meter
                    Row {
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: [{ k: "cpu", n: "CPU", f: "PROCESSOR" }, { k: "ram", n: "RAM", f: "MEMORY" }, { k: "gpu", n: "GPU", f: "GRAPHICS" }]
                            Rectangle {
                                required property var modelData
                                readonly property int pct: cc.st[modelData.k] || 0
                                width: (ov.width - 16) / 3; height: 84
                                color: Qt.rgba(1, 1, 1, 0.015); border.width: 1; border.color: Rec.cardLine
                                RecMeter { x: 10; y: 10; width: 8; height: 62; vertical: true; value: parent.pct / 100; warn: parent.pct >= 90 }
                                Column {
                                    x: 28; y: 9
                                    Lb { text: modelData.n + ":" }
                                    Text { text: parent.parent.pct + "%"; color: Rec.white; font.family: Rec.brand; font.pixelSize: 28; font.weight: Font.DemiBold }
                                    Text { text: modelData.f; color: "#c6cede"; font.family: Rec.f; font.pixelSize: 9; font.letterSpacing: 1.3 }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
