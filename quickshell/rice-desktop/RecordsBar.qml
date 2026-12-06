import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick

// Records Edition: the top bar in the style of Records Terminal's header (a dark strip of bordered segments,
// "LABEL // VALUE", the brand in gold in the middle). Shown instead of Bar.qml / VBar.qml while Look.records is on.
// It shows the same things and opens the same menus as the DarkShadow bar (the rice-* scripts), so everything
// still works the same way; only the look and layout are Records Terminal's.
//   left:   RT-01 (launcher)  WS // 1 2 3 4 5  NODE // the active window
//   middle: RECORDS TERMINAL (the dashboard)
//   right:  tray  VOL  NET  BT  PWR  ALERTS  date  clock  ⏻
PanelWindow {
    id: rb
    property var nf: null                        // Notifs.qml (for the ALERTS count)
    screen: Mon.screen
    visible: Look.records
    color: "transparent"
    anchors { top: true; left: true; right: true }
    implicitHeight: 32
    exclusiveZone: 32
    WlrLayershell.namespace: "rice-records-bar"
    WlrLayershell.layer: WlrLayer.Top

    // ---------- the same settings and services as the DarkShadow bar ----------
    property var bc: ({})
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/bar.json"
        watchChanges: true; onFileChanged: reload()
        onLoaded: { try { rb.bc = JSON.parse(text()) } catch (e) { rb.bc = {} } }
    }
    readonly property int nws: bc.workspaces ? bc.workspaces : 5
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: [rb.sink] }
    readonly property real vol: Vol.of(sink)
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)
    readonly property var batt: UPower.displayDevice
    readonly property bool hasBatt: !!(batt && batt.isLaptopBattery)
    readonly property real battPct: hasBatt ? batt.percentage : 0
    readonly property bool charging: hasBatt && (batt.state === UPowerDeviceState.Charging || batt.state === UPowerDeviceState.FullyCharged)
    readonly property var svc: BarSvc.state     // network, Wi-Fi, Bluetooth, Do not disturb (asked while Look.records)
    function at(item) { return Math.round(item.mapToItem(null, item.width / 2, 0).x) }

    // the clock ticks every second (like Records Terminal's)
    property date now: new Date()
    Timer { interval: 1000; running: rb.visible; repeat: true; triggeredOnStart: true; onTriggered: rb.now = new Date() }

    // ---------- the strip ----------
    Rectangle {
        anchors.fill: parent
        color: Rec.bar
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#000000" }
        Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 1; width: parent.width; height: 1; color: Rec.goldA(0.18) }
    }

    // left
    Row {
        id: left
        x: 8; anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        RecSeg {
            id: rtSeg
            text: "RT-01"
            onClicked: { Sfx.play("click"); Rec.run("\"$HOME/.local/bin/rice-launch\"") }
        }
        RecSeg {   // workspaces
            id: wsSeg
            label: "WS"
            clickable: false
            Repeater {
                model: Wm.maxWs(rb.nws)
                Rectangle {
                    required property int index
                    readonly property int wid: index + 1
                    readonly property bool cur: Wm.focusedId === wid
                    readonly property bool used: Wm.occupied(wid)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 14
                    color: cur ? Rec.gold : (wsm.containsMouse ? Rec.goldA(0.18) : "transparent")
                    border.width: 1
                    border.color: cur ? Rec.gold : (used ? Rec.lineDim : Rec.edge)
                    Text {
                        anchors.centerIn: parent
                        text: parent.wid
                        color: parent.cur ? Rec.ink : (parent.used ? Rec.white : Rec.lineDim)
                        font.family: Rec.f; font.pixelSize: 10; font.weight: parent.cur ? Font.Bold : Font.Normal
                    }
                    MouseArea { id: wsm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Wm.goWs(parent.wid) }
                }
            }
        }
        RecSeg {   // the active window: as long as fits before the brand in the middle (or the right side)
            readonly property var tl: ToplevelManager.activeToplevel
            readonly property real room: Math.min(brand.visible ? brand.x : right.x, right.x) - left.x - rtSeg.width - wsSeg.width - 2 * left.spacing - 90
            label: "NODE"
            text: tl && tl.title ? tl.title : "DESKTOP"
            maxText: Math.min(420, room)
            clickable: false
            visible: room > 70
        }
    }

    // middle: the brand (opens the dashboard)
    Item {
        id: brand
        anchors.centerIn: parent
        width: brandRow.implicitWidth + 24; height: parent.height
        visible: rb.width > 900 && right.x - 12 > (rb.width + width) / 2      // hidden only if the right side needs the room
        Row {
            id: brandRow
            anchors.centerIn: parent
            spacing: 10
            Text { text: "RECORDS TERMINAL"; color: bm.containsMouse ? Rec.white : Rec.gold; font.family: Rec.brand; font.pixelSize: 15; font.weight: Font.DemiBold; font.letterSpacing: 5.5; anchors.verticalCenter: parent.verticalCenter }
        }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); Rec.run("\"$HOME/.local/bin/rice-dashboard\" island today") } }
    }

    // right
    Row {
        id: right
        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
        spacing: 6
        RecSeg {   // tray
            visible: SystemTray.items.values.length > 0
            clickable: false
            pad: 6
            Repeater {
                model: SystemTray.items.values
                Item {
                    id: ti
                    required property var modelData
                    width: 16; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    IconImage { anchors.fill: parent; source: Icons.src(ti.modelData.icon); opacity: tm.containsMouse ? 1 : 0.85 }
                    MouseArea {
                        id: tm
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: m => {
                            if (m.button === Qt.RightButton || ti.modelData.onlyMenu) {
                                const p = ti.mapToItem(null, 0, ti.height + 6);
                                ti.modelData.display(rb, p.x, p.y);
                            } else if (m.button === Qt.MiddleButton) ti.modelData.secondaryActivate();
                            else ti.modelData.activate();
                        }
                    }
                }
            }
        }
        RecSeg {
            id: volSeg
            label: "VOL"
            text: rb.muted ? "MUTED" : Math.round(rb.vol * 100) + "%"
            warn: rb.muted
            level: rb.muted ? 0 : rb.vol
            onClicked: m => {
                if (m.button === Qt.RightButton) { if (rb.sink && rb.sink.audio) rb.sink.audio.muted = !rb.sink.audio.muted; return }
                Rec.run("\"$HOME/.local/bin/rice-volume\" menu " + rb.at(volSeg))
            }
            onWheel: w => Vol.nudge(rb.sink, Look.notches(w) * 0.04)
        }
        RecSeg {
            id: netSeg
            label: "NET"
            text: rb.svc.network ? (rb.svc.wifi ? "WIFI" : "WIRED") : "OFFLINE"
            warn: rb.svc.network === false
            onClicked: Rec.run("\"$HOME/.local/bin/rice-wifi\" " + rb.at(netSeg))
        }
        RecSeg {
            id: btSeg
            label: "BT"
            text: rb.svc.bluetooth ? "ON" : "OFF"
            visible: rb.width > 1450              // narrow screens: the brand keeps its room
            onClicked: Rec.run("\"$HOME/.local/bin/rice-bluetooth\" " + rb.at(btSeg))
        }
        RecSeg {
            visible: rb.hasBatt
            label: "PWR"
            text: Math.round(rb.battPct * 100) + "%" + (rb.charging ? " ▲" : "")
            warn: !rb.charging && rb.battPct < 0.15
            level: rb.battPct
            onClicked: Rec.run("\"$HOME/.local/bin/rice-dashboard\" island system")
        }
        RecSeg {
            label: "ALERTS"
            text: rb.svc.dnd ? "DND" : String(rb.nf ? rb.nf.count : 0)
            active: !!rb.nf && rb.nf.count > 0 && !rb.svc.dnd
            onClicked: m => { Rec.run(m.button === Qt.RightButton ? "\"$HOME/.local/bin/rice-cc\" dnd toggle" : "\"$HOME/.local/bin/rice-cc\" toggle"); BarSvc.refreshSoon() }
        }
        RecSeg {
            text: Rec.day[rb.now.getDay()] + " " + Rec.two(rb.now.getDate()) + " " + Rec.mon[rb.now.getMonth()]
            visible: rb.width > 1600              // narrow screens: the clock stays, the date goes first
            onClicked: Rec.run("\"$HOME/.local/bin/rice-dashboard\" island today")
        }
        RecSeg {
            text: Rec.two(rb.now.getHours()) + ":" + Rec.two(rb.now.getMinutes()) + ":" + Rec.two(rb.now.getSeconds())
            onClicked: Rec.run("\"$HOME/.local/bin/rice-dashboard\" island today")
        }
        RecSeg {
            id: pwrSeg
            text: "⏻"
            pad: 8
            onClicked: Rec.run("\"$HOME/.local/bin/rice-power\" " + rb.at(pwrSeg))
        }
    }
}
