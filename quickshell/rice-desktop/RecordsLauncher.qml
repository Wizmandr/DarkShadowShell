import Quickshell
import QtQuick

// Records Edition: the launcher drawn as Records Terminal's search window (Launcher.qml finds things; this shows
// them while Look.records is on, LauncherM3.qml otherwise). Everything works as before: type to search apps,
// files ("/" in front), sums ("2+2", "10 km in mi") and the web, ":" for emoji; arrows to move, Enter to open,
// Ctrl + D for a favorite, right click for the menu, Esc to close.
// It gives Launcher.qml the same things LauncherM3.qml does: input, card, p, cols, follow(), reset().
Item {
    id: m3
    required property var ln
    property var pal: null                     // the shell's palette (AppIcon draws themed icons with it)
    anchors.fill: parent

    readonly property alias input: input
    readonly property alias card: card
    readonly property bool home: ln.query.trim() === ""
    readonly property real cellW: 300
    readonly property int cols: Math.max(1, Math.floor((grid.width - 2) / cellW))

    // ---------- opening and closing ----------
    property real p: 0
    NumberAnimation { id: pA; target: m3; property: "p"; duration: 200; easing.type: Easing.OutCubic }
    Connections {
        target: m3.ln
        function onOpenChanged() { pA.stop(); pA.from = m3.p; pA.to = m3.ln.open ? 1 : 0; pA.duration = m3.ln.open ? 220 : 140; pA.start() }
    }
    function follow() { grid.positionViewAtIndex(ln.cur, GridView.Contain) }
    function reset() { grid.contentY = 0 }

    // what each kind of result is called on its card
    function catName(r) {
        if (!r) return ""
        if (r.kind === "app") return "APPLICATION"
        if (r.kind === "file") return r.dir ? "FOLDER" : "FILE"
        if (r.kind === "calc") return "RESULT"
        if (r.kind === "web") return "WEB SEARCH"
        if (r.kind === "emoji") return "EMOJI"
        return String(r.kind || "").toUpperCase()
    }
    function keyWords(r) {
        if (!r) return ""
        if (r.kind === "file" && r.path) { const parts = String(r.path).split("/").filter(Boolean); parts.pop(); return parts.slice(-3).join(" / ") }
        return r.sub || (r.kind === "app" ? "INSTALLED SOFTWARE" : "")
    }

    // ---------- the window ----------
    RecWindow {
        id: card
        width: Math.min(1060, m3.width * 0.78)
        height: Math.min(680, m3.height * 0.8)
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 16 * (1 - m3.p)
        opacity: m3.p
        title: "SEARCH"
        icon: "search"; glyph: ""
        crumbs: m3.ln.cat !== "" ? "› " + (m3.ln.cats.find(c => c.id === m3.ln.cat) || { name: "" }).name : ""
        closable: true
        onCloseClicked: m3.ln.hide()
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: { m3.ln.ctx = null; m3.ln.qs = false } }

        // the search row: KEY WORDS | your words | SEARCH RECORDS
        Rectangle {
            id: searchRow
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 8; rightMargin: 8; topMargin: 8 }
            height: 32
            color: Rec.slate2; border.width: 1; border.color: Rec.edge
            Text { id: kw; x: 14; anchors.verticalCenter: parent.verticalCenter; text: "KEY WORDS"; color: Rec.white; font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 2 }
            Rectangle {
                id: field
                anchors { left: kw.right; leftMargin: 14; right: go.left; top: parent.top; bottom: parent.bottom; margins: 1 }
                color: Rec.field
                Rectangle { width: 1; height: parent.height; color: Rec.edge }
                TextInput {
                    id: input
                    anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                    verticalAlignment: TextInput.AlignVCenter
                    text: m3.ln.query
                    color: Rec.ink; selectionColor: Rec.gold; selectedTextColor: Rec.ink
                    font.family: Rec.f; font.pixelSize: 14; font.letterSpacing: 0.8; font.capitalization: Font.AllUppercase
                    clip: true
                    onTextChanged: { if (text !== m3.ln.query) { m3.ln.query = text; if (activeFocus) Sfx.play("type") } }
                    Keys.onPressed: function(e) { m3.ln.keyNav(e, input) }
                    Text { visible: input.text.length === 0; anchors.verticalCenter: parent.verticalCenter
                           text: "ENTER APP, FILE, SUM OR WEB SEARCH…   : FOR EMOJI"; color: Rec.lineDim
                           font.family: Rec.f; font.pixelSize: 14; font.letterSpacing: 0.8 }
                }
            }
            RecAct {
                id: go
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: 1 }
                text: m3.home ? "SETTINGS" : "SEARCH RECORDS"
                onClicked: { if (m3.home) { m3.ln.ctx = null; m3.ln.qs = !m3.ln.qs } else m3.ln.activate(m3.ln.results[m3.ln.cur]) }
            }
        }

        // the categories, as a row of Records buttons
        Rectangle {
            id: catRow
            visible: m3.ln.cats.length > 1 && m3.ln.lay !== "spotlight"
            anchors { left: parent.left; right: parent.right; top: searchRow.bottom; leftMargin: 8; rightMargin: 8; topMargin: 6 }
            height: visible ? 32 : 0
            color: Rec.slate2; border.width: 1; border.color: Rec.edge
            clip: true
            Row {
                x: 1; y: 1; height: 30
                Repeater {
                    model: m3.ln.cats
                    RecAct {
                        required property var modelData
                        pad: 14
                        text: Tr.t(modelData.name)
                        on: m3.ln.cat === modelData.id
                        onClicked: { m3.ln.cat = on ? "" : modelData.id; input.forceActiveFocus() }
                    }
                }
            }
        }

        // the results: a navy area with a heading and a grid of record cards
        Rectangle {
            id: results
            anchors { left: parent.left; right: parent.right; top: catRow.visible ? catRow.bottom : searchRow.bottom; bottom: keys.top; margins: 8; bottomMargin: 6 }
            color: Rec.navy; border.width: 1; border.color: "#10182a"
            RecHead {
                id: head
                x: 12; width: parent.width - 24
                icon: m3.home ? "apps" : "search"; glyph: m3.home ? "" : ""
                title: m3.home ? "SOFTWARE INDEX" + (m3.ln.cat !== "" ? " — " + Tr.t((m3.ln.cats.find(c => c.id === m3.ln.cat) || { name: "" }).name) : "")
                               : "SEARCH RECORDS — " + m3.ln.query.trim().toUpperCase()
                count: m3.ln.results.length + (m3.ln.results.length === 1 ? " RECORD" : " RECORDS")
                sub: m3.home ? "MOST USED FIRST" : ""
            }
            GridView {
                id: grid
                anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: parent.bottom; leftMargin: 12; rightMargin: 4; topMargin: 10; bottomMargin: 6 }
                clip: true
                cellWidth: Math.floor((width - 2) / m3.cols)
                cellHeight: 106
                model: m3.ln.open || m3.p > 0 ? m3.ln.results : []
                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: 400
                WheelHandler { onWheel: e => { m3.ln.noScroll = true; grid.flick(0, e.angleDelta.y * 6); m3.ln.noScroll = false } }
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property var r: modelData
                    readonly property bool sel: index === m3.ln.cur
                    width: grid.cellWidth; height: grid.cellHeight
                    Rectangle {
                        anchors { fill: parent; rightMargin: 10; bottomMargin: 10 }
                        color: cell.sel || cm.containsMouse ? Rec.goldA(0.07) : Qt.rgba(1, 1, 1, 0.015)
                        border.width: cell.sel ? 2 : 1
                        border.color: cell.sel || cm.containsMouse ? Rec.gold : Rec.cardLine
                        Item {   // icon
                            id: ic
                            x: 10; y: 10; width: 50; height: 46
                            AppIcon {
                                visible: cell.r.kind === "app" || cell.r.kind === "file" || cell.r.kind === "web"
                                anchors.centerIn: parent
                                size: 40
                                name: cell.r.kind === "app" ? (cell.r.icon || "") : (cell.r.kind === "web" ? "web-browser" : (cell.r.dir ? "folder" : m3.ln.fileIcon(cell.r)))
                                keys: cell.r.kind === "app" ? [cell.r.id, cell.r.name] : []
                                look: cell.r.kind === "app" ? m3.ln.iLook : "original"
                                shape: cell.r.kind === "app" ? m3.ln.iShape : ""
                                colors: m3.pal
                                hover: cell.sel
                            }
                            Text { visible: cell.r.kind === "emoji"; anchors.centerIn: parent; text: cell.r.val || ""; font.pixelSize: 32 }
                            Text { visible: cell.r.kind === "calc"; anchors.centerIn: parent; text: "="; color: Rec.gold; font.family: Rec.brand; font.pixelSize: 36; font.weight: Font.Bold }
                        }
                        Rectangle {   // the meter (how much you use it, for apps)
                            x: ic.x + ic.width + 8; y: 10; width: 7; height: 46
                            color: "transparent"; border.width: 1; border.color: "#8a96b2"
                            readonly property real lv: cell.r.kind === "app" ? Math.min(1, 0.06 + (m3.ln.usage[cell.r.id] || 0) / 20) : Rec.level(cell.r.name || "")
                            Rectangle { x: 1; width: parent.width - 2; anchors.bottom: parent.bottom; anchors.bottomMargin: 1; height: (parent.height - 2) * parent.lv; color: Rec.gold }
                        }
                        Column {
                            x: ic.x + ic.width + 25; y: 8
                            width: parent.width - x - 10
                            Text { text: "FILE NAME:"; color: Rec.gold; font.family: Rec.f; font.pixelSize: 9; font.letterSpacing: 1.3; font.weight: Font.DemiBold }
                            Text { width: parent.width; elide: Text.ElideRight; text: cell.r.name || ""; color: Rec.white; font.family: Rec.f; font.pixelSize: 12; font.letterSpacing: 0.6; font.capitalization: Font.AllUppercase; bottomPadding: 2 }
                            Text { text: "CATEGORY:"; color: Rec.gold; font.family: Rec.f; font.pixelSize: 9; font.letterSpacing: 1.3; font.weight: Font.DemiBold }
                            Text { width: parent.width; elide: Text.ElideRight; text: m3.catName(cell.r); color: Rec.white; font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 0.6; bottomPadding: 2 }
                            Text { text: "KEY WORDS:"; color: Rec.gold; font.family: Rec.f; font.pixelSize: 9; font.letterSpacing: 1.3; font.weight: Font.DemiBold }
                            Text { width: parent.width; elide: Text.ElideRight; text: m3.keyWords(cell.r); color: Rec.white; font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 0.6; font.capitalization: Font.AllUppercase }
                        }
                        Row {   // the record line; a filled dot for a favorite
                            x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; spacing: 6
                            readonly property bool fav: cell.r.kind === "app" && m3.ln.isFav(cell.r.id)
                            Rectangle { width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter; border.width: 1; border.color: Rec.gold; color: parent.fav ? Rec.gold : "transparent" }
                            Text { text: "ID " + (cell.r.kind === "app" ? "A" : cell.r.kind === "file" ? "F" : "X") + "-" + (Rec.hash(cell.r.id || cell.r.name || "") % 9 + 1) + "/" + Rec.two(cell.index + 1) + (parent.fav ? " · FAVORITE" : "")
                                   color: "#c6cede"; font.family: Rec.f; font.pixelSize: 9; font.letterSpacing: 1.3 }
                        }
                        MouseArea {
                            id: cm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: function(m) { if (m.button === Qt.RightButton) m3.ln.menuFor(cell.r, mapToItem(card, m.x, m.y)); else m3.ln.activate(cell.r) }
                        }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    visible: grid.count === 0 && m3.p > 0.5
                    text: "NO RECORDS MATCH THESE KEY WORDS"
                    color: "#9aa7c4"; font.family: Rec.f; font.pixelSize: 13; font.letterSpacing: 3
                }
            }
        }

        // the keys, Records style
        Row {
            id: keys
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: 14; bottomMargin: 10 }
            height: 18
            spacing: 14
            Repeater {
                model: m3.home ? [["↵", "OPEN"], ["← ↑ ↓ →", "MOVE"], ["CTRL D", "FAVORITE"], ["/", "FILES"], ["2+2", "SUMS"], ["ESC", "CLOSE"]]
                               : [["↵", "OPEN"], ["← ↑ ↓ →", "MOVE"], ["CTRL D", "FAVORITE"], ["ESC", "CLOSE"]]
                Row {
                    required property var modelData
                    spacing: 6
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: kt.implicitWidth + 12; height: 18; color: Rec.bar2; border.width: 1; border.color: Rec.segLine
                        Text { id: kt; anchors.centerIn: parent; text: modelData[0]; color: Rec.gold; font.family: Rec.f; font.pixelSize: 10 } }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; color: Rec.ink; font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 1.5 }
                }
            }
        }
        Text {
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: 14; bottomMargin: 12 }
            text: "INDEX // " + m3.ln.results.length + (m3.home ? " APPS" : " FOUND")
            color: Rec.ink; font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 1.8
        }
    }
}
