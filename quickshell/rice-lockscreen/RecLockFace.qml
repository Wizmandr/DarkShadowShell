import Quickshell
import QtQuick

// Records Edition: the lock screen in the style of Records Terminal ("AUTHENTICATION"), shown over the wallpaper
// while Look.records is on (LockView.qml then hides its own clock and cards).
// It only shows things: LockView.qml still takes every key (its hidden password field) and shell.qml checks the
// password with PAM, so typing, the fingerprint, the waits after a wrong password and the hyprlock way out all
// work exactly as before. Clicks on empty space pass through to LockView (it gives the field the keyboard).
Item {
    id: f
    property var lv: null                // LockView.qml (it sets this when the face loads)
    readonly property var r: lv ? lv.root : null
    readonly property int typed: r ? r.pass.length : 0
    readonly property string phase: r ? r.phase : "idle"
    readonly property bool wrong: phase === "wrong"

    opacity: 1 - (lv ? lv.gone : 0)

    // the Records desk: a faint grid over the blurred wallpaper
    Rectangle { anchors.fill: parent; color: Qt.rgba(0.29, 0.33, 0.4, 0.35) }
    Canvas {
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d"); c.clearRect(0, 0, width, height)
            c.strokeStyle = "rgba(255,255,255,0.06)"; c.lineWidth = 1; c.beginPath()
            for (let x = 0.5; x < width; x += 28) { c.moveTo(x, 0); c.lineTo(x, height) }
            for (let y = 0.5; y < height; y += 28) { c.moveTo(0, y); c.lineTo(width, y) }
            c.stroke()
        }
        onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
    }
    // clicks on empty space: LockView takes them (it focuses its password field)
    MouseArea { anchors.fill: parent; onPressed: m => { f.lv.activate(); if (f.r && f.r.fpAgain) f.r.fpAgain(); m.accepted = false } }

    // ---------- the top strip ----------
    Rectangle {
        id: top
        width: parent.width; height: 32
        color: Rec.bar
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#000000" }
        Row {
            x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            RecSeg { text: "RT-01"; clickable: false }
            RecSeg { label: "NODE"; text: Quickshell.env("HOSTNAME") || "LOCAL"; clickable: false }
        }
        Text { anchors.centerIn: parent; text: "RECORDS TERMINAL"; color: Rec.gold; font.family: Rec.brand; font.pixelSize: 15; font.weight: Font.DemiBold; font.letterSpacing: 5.5 }
        Row {
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } spacing: 6
            RecSeg { label: "SESSION"; text: "LOCKED"; active: true; clickable: false }
            RecSeg { visible: !!f.lv && f.lv.hasBatt; label: "PWR"; text: f.lv ? Math.round(f.lv.battPct * 100) + "%" : ""; level: f.lv ? f.lv.battPct : 0; clickable: false }
            RecSeg { text: f.lv ? Rec.two(f.lv.now.getHours()) + ":" + Rec.two(f.lv.now.getMinutes()) + ":" + Rec.two(f.lv.now.getSeconds()) : ""; clickable: false }
        }
    }

    // ---------- the window in the middle ----------
    RecWindow {
        id: win
        width: Math.min(640, parent.width - 48)
        height: col.implicitHeight + 60
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 10
        title: "AUTHENTICATION"
        icon: "lock"; glyph: ""
        crumbs: "› SECURE CHANNEL"

        Column {
            id: col
            x: 10; y: 10
            width: parent.width - 20
            spacing: 10

            // the record: who is at the terminal
            Rectangle {
                width: parent.width; height: 132
                color: Rec.navy2
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Rec.goldDim }
                Rectangle {   // your picture (~/.face), framed like a record's photo
                    id: face
                    x: 18; anchors.verticalCenter: parent.verticalCenter
                    width: 84; height: 96; color: "#0f1626"; border.width: 1; border.color: "#8a96b2"
                    visible: !!f.lv && f.lv.v("avatar", true) !== false
                    Image { anchors.fill: parent; anchors.margins: 2; fillMode: Image.PreserveAspectCrop; asynchronous: true
                            source: f.lv && f.lv.v("has_face", false) ? "file://" + Quickshell.env("HOME") + "/.face" : ""; visible: status === Image.Ready }
                    MIcon { anchors.centerIn: parent; size: 40; name: "person"; glyph: ""; color: "#dfe5ee"
                            visible: !(f.lv && f.lv.v("has_face", false)) }
                }
                Column {
                    x: face.visible ? face.x + face.width + 16 : 18; y: 14
                    width: parent.width - x - 150
                    component Lb: Text { color: Rec.gold; font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 1.6; font.weight: Font.DemiBold }
                    component V: Text { width: parent.width; elide: Text.ElideRight; color: Rec.white; font.family: Rec.f; font.pixelSize: 17; font.letterSpacing: 0.8; font.capitalization: Font.AllUppercase; bottomPadding: 6 }
                    Lb { text: "OPERATOR:" }
                    V { text: Quickshell.env("USER") || "OPERATOR"; font.pixelSize: 22 }
                    Lb { text: "STATUS:" }
                    V { text: f.phase === "checking" ? "VERIFYING…" : (f.phase === "done" ? "ACCESS GRANTED" : "AWAITING CLEARANCE")
                        color: f.phase === "done" ? Rec.gold : Rec.white }
                }
                Column {
                    anchors { right: parent.right; rightMargin: 18; top: parent.top; topMargin: 14 }
                    spacing: 8
                    Text { anchors.right: parent.right; text: f.lv ? f.lv.hh + ":" + f.lv.mm : ""; color: Rec.white; font.family: Rec.brand; font.pixelSize: 48; font.weight: Font.DemiBold; font.letterSpacing: 2 }
                    Text { anchors.right: parent.right; text: f.lv ? Rec.day[f.lv.now.getDay()] + " // " + Rec.two(f.lv.now.getDate()) + " " + Rec.mon[f.lv.now.getMonth()] : ""
                           color: "#c6cede"; font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 1.6 }
                }
                Rectangle {
                    anchors { right: parent.right; rightMargin: 150; bottom: parent.bottom; bottomMargin: 14 }
                    width: stamp.implicitWidth + 20; height: stamp.implicitHeight + 8
                    color: "transparent"; border.width: 2; border.color: f.wrong ? Rec.red : Rec.gold; rotation: -4; opacity: 0.85
                    Text { id: stamp; anchors.centerIn: parent; text: f.wrong ? "DENIED" : "CLASSIFIED"; color: f.wrong ? Rec.red : Rec.gold
                           font.family: Rec.f; font.pixelSize: 12; font.letterSpacing: 3.6 }
                }
            }

            // the passcode row: PASSCODE | ■■■■■ | ACCESS
            Rectangle {
                id: passRow
                width: parent.width; height: 36
                color: Rec.slate2; border.width: 1; border.color: f.wrong ? Rec.red : Rec.edge
                // a little shake after a wrong one
                property real shake: 0
                transform: Translate { x: passRow.shake }
                SequentialAnimation {
                    id: shakeA
                    NumberAnimation { target: passRow; property: "shake"; to: 10; duration: 50 }
                    NumberAnimation { target: passRow; property: "shake"; to: -10; duration: 80 }
                    NumberAnimation { target: passRow; property: "shake"; to: 6; duration: 70 }
                    NumberAnimation { target: passRow; property: "shake"; to: 0; duration: 60 }
                }
                Connections { target: f; function onWrongChanged() { if (f.wrong) shakeA.restart() } }
                Text { id: pl; x: 14; anchors.verticalCenter: parent.verticalCenter; text: "PASSCODE"; color: Rec.white; font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 2 }
                Rectangle {
                    anchors { left: pl.right; leftMargin: 14; right: acc.left; top: parent.top; bottom: parent.bottom; margins: 1 }
                    color: Rec.field
                    Row {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Repeater {
                            model: Math.min(f.typed, 32)
                            Rectangle { width: 10; height: 14; color: Rec.ink }
                        }
                        Rectangle {   // the cursor
                            width: 2; height: 18; color: Rec.ink; anchors.verticalCenter: parent.verticalCenter
                            visible: f.phase !== "checking" && f.phase !== "done"
                            SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: 0; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
                        }
                    }
                    Text {
                        visible: f.typed === 0
                        x: 30; anchors.verticalCenter: parent.verticalCenter
                        text: f.lv ? f.lv.hint().toUpperCase() : ""
                        color: Rec.lineDim; font.family: Rec.f; font.pixelSize: 13; font.letterSpacing: 0.8
                    }
                }
                RecAct {
                    id: acc
                    anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: 1 }
                    text: f.phase === "checking" ? "VERIFYING…" : "ACCESS"
                    enabled: f.typed > 0 && f.phase !== "checking"
                    onClicked: { if (f.r) f.r.submit(); f.lv.activate() }
                }
            }

            // the status line: a wrong password, the wait, the finger
            Item {
                width: parent.width; height: 22
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        if (!f.r) return ""
                        if (f.wrong) return "ACCESS DENIED — " + (f.r.msg || "THAT IS NOT THE PASSWORD").toUpperCase()
                        if (f.r.wait > 0) return "LOCKOUT // WAIT " + f.r.wait + " S"
                        if (f.r.msg) return f.r.msg.toUpperCase()
                        if (f.lv.fpShown) return f.lv.fpState === "wrong" ? "FINGERPRINT NOT RECOGNIZED — TRY AGAIN" : "PASSCODE OR FINGERPRINT ACCEPTED"
                        return f.lv.isPreview ? "PREVIEW // ESC CLOSES" : "ENTER YOUR PASSCODE AND PRESS ENTER"
                    }
                    color: f.wrong || (f.r && f.r.wait > 0) ? Rec.red : Rec.ink
                    font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 1.8
                }
                Text {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: f.lv && f.lv.notifs !== "" && f.lv.notifs !== "0" ? "TRANSMISSIONS // " + f.lv.notifs : ""
                    color: Rec.ink; font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 1.8
                }
            }
        }
    }

    // ---------- power (Restart and Shut down need a second click) ----------
    Rectangle {
        id: pwr
        visible: !!f.lv && f.lv.v("power", true) !== false
        anchors { right: parent.right; bottom: parent.bottom; margins: 24 }
        width: pwrRow.implicitWidth + 2; height: 32
        color: Rec.slate2; border.width: 1; border.color: Rec.edge
        property string armed: ""
        Timer { id: disarm; interval: 3000; onTriggered: pwr.armed = "" }
        function act(k, cmd) {
            if (k !== "suspend" && armed !== k) { armed = k; disarm.restart(); return }
            armed = ""
            if (!f.lv.isPreview) Quickshell.execDetached(["bash", "-c", cmd])
        }
        Row {
            id: pwrRow
            x: 1; y: 1; height: 30
            RecAct { text: "SLEEP"; onClicked: pwr.act("suspend", "\"$HOME/.local/bin/rice-sys\" suspend") }
            RecAct { text: pwr.armed === "reboot" ? "CONFIRM RESTART" : "RESTART"; on: pwr.armed === "reboot"
                     onClicked: pwr.act("reboot", "\"$HOME/.local/bin/rice-sys\" reboot") }
            RecAct { text: pwr.armed === "poweroff" ? "CONFIRM SHUT DOWN" : "SHUT DOWN"; on: pwr.armed === "poweroff"
                     onClicked: pwr.act("poweroff", "\"$HOME/.local/bin/rice-sys\" poweroff") }
        }
    }

    // ---------- the way out when the keyboard does not reach the lock screen ----------
    RecAct {
        visible: !!f.lv && !f.lv.isPreview && f.lv.first && !f.lv.anyKey && (f.lv.clicked || f.lv.waited) && f.lv.v("has_hyprlock", false) === true
        anchors { left: parent.left; bottom: parent.bottom; margins: 24 }
        gold: true
        text: "KEYBOARD NOT WORKING? USE THE CLASSIC LOCK (HYPRLOCK)"
        onClicked: if (f.r) f.r.fallback()
    }
    // rice-lock test: it unlocks itself
    RecSeg {
        visible: !!f.r && f.r.testMode === true && f.lv.first
        anchors { horizontalCenter: parent.horizontalCenter; top: top.bottom; topMargin: 16 }
        label: "TEST"; text: f.r ? "UNLOCKS ITSELF IN " + f.r.testLeft + " S" : ""; active: true; clickable: false
    }
}
