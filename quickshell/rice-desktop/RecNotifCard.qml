import Quickshell
import QtQuick

// Records Edition: one notification pop-up as a Records Terminal record card ("INCOMING TRANSMISSION").
// It behaves exactly like NotifCard.qml (Notifs.qml uses this one while Look.records is on): it slides in from its
// side, stays as long as it should (the gold meter along the bottom runs out), waits while the pointer is on it,
// keeps urgent ones, and has the notification's buttons and a close button.
Item {
    id: nc
    property var n: null
    property var nf: null                // Notifs.qml: timeout, side, sticky
    property bool popup: true
    property bool out: false
    signal closed()
    signal timedOut()
    readonly property bool urgent: n && n.urgency === 2
    readonly property var made: new Date()
    readonly property bool fromRight: !nf || nf.posX !== "left"
    readonly property string img: n && n.image && (!nf || nf.images) ? n.image : ""
    implicitHeight: head.height + body.implicitHeight + 30
    height: implicitHeight

    // in and out
    property real t: 0
    Component.onCompleted: { t = 1; if (waits) lifeAnim.restart() }
    onOutChanged: if (out) t = 0
    Behavior on t { NumberAnimation { duration: nc.out ? 180 : 260; easing.type: Easing.OutCubic } }
    opacity: t
    transform: Translate { x: (1 - nc.t) * (nc.fromRight ? 50 : -50) }

    // how long it stays (as NotifCard.qml)
    readonly property int life: n && n.expireTimeout > 0 ? Math.max(3000, n.expireTimeout) : (nf ? nf.timeout * 1000 : 6000)
    readonly property bool waits: nc.popup && !nc.out && !hov.hovered && !(nc.urgent && (!nf || nf.sticky))
    property real remain: 1
    NumberAnimation { id: lifeAnim; target: nc; property: "remain"; to: 0; duration: nc.life }
    onWaitsChanged: { if (waits) { lifeAnim.duration = Math.max(400, nc.life * remain); lifeAnim.restart() } else lifeAnim.stop() }
    onRemainChanged: if (remain <= 0.001 && nc.waits) nc.timedOut()
    HoverHandler { id: hov }

    readonly property string iconSrc: {
        const n = nc.n
        if (!n) return ""
        if (n.appIcon && n.appIcon !== "") return n.appIcon.indexOf("/") === 0 ? "file://" + n.appIcon : Icons.get(n.appIcon, true)
        return Icons.get((n.appName || "dialog-information").toLowerCase(), true)
    }

    Rectangle {
        id: bg
        anchors.fill: parent
        color: Rec.navy
        border.width: nc.urgent ? 2 : 1
        border.color: nc.urgent ? Rec.red : (hov.hovered ? Rec.gold : Rec.cardLine)
        // the dark line outside and a shadow, like Records' windows
        Rectangle { anchors.fill: parent; anchors.margins: -1; z: -1; color: "transparent"; border.width: 1; border.color: Rec.edge }

        // header: INCOMING TRANSMISSION ............ 16:45  ×
        Rectangle {
            id: head
            x: 1; y: 1; width: parent.width - 2; height: 24
            color: Rec.navy2
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: nc.urgent ? Rec.red : Rec.goldDim }
            Row {
                x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Rectangle { width: 7; height: 7; radius: 4; anchors.verticalCenter: parent.verticalCenter; color: nc.urgent ? Rec.red : Rec.gold }
                Text { text: nc.urgent ? "PRIORITY TRANSMISSION" : "INCOMING TRANSMISSION"; color: nc.urgent ? Rec.red : Rec.gold
                       font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 2.2; anchors.verticalCenter: parent.verticalCenter }
            }
            Text { anchors { right: xb.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                   text: Rec.two(nc.made.getHours()) + ":" + Rec.two(nc.made.getMinutes()); color: "#c6cede"; font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 1.4 }
            Text {
                id: xb
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: "×"; font.pixelSize: 17; color: xm.containsMouse ? Rec.gold : Rec.lineDim
                MouseArea { id: xm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("remove"); nc.closed() } }
            }
        }

        // the app's picture in a framed square
        Rectangle {
            id: ic
            x: 12; y: head.height + 12; width: 46; height: 46
            color: "#0f1626"; border.width: 1; border.color: "#8a96b2"
            Image { id: icImg; anchors.fill: parent; anchors.margins: 6; sourceSize.width: 64; sourceSize.height: 64; source: nc.iconSrc
                    fillMode: Image.PreserveAspectFit; visible: status === Image.Ready }
            MIcon { anchors.centerIn: parent; size: 20; filled: true; name: nc.urgent ? "warning" : "notifications"; glyph: ""
                    color: nc.urgent ? Rec.red : "#dfe5ee"; visible: icImg.status !== Image.Ready }
        }
        Column {
            id: body
            x: ic.x + ic.width + 12; y: head.height + 8
            width: parent.width - x - 12
            spacing: 1
            component Lb: Text { color: Rec.gold; font.family: Rec.f; font.pixelSize: 9; font.letterSpacing: 1.3; font.weight: Font.DemiBold }
            Lb { text: "SOURCE:" }
            Text { width: parent.width; elide: Text.ElideRight; text: nc.n ? (nc.n.appName || "UNKNOWN") : ""; color: Rec.white
                   font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 0.6; font.capitalization: Font.AllUppercase; bottomPadding: 2 }
            Lb { text: "SUBJECT:"; visible: subj.text !== "" }
            Text { id: subj; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; visible: text !== ""
                   text: nc.n ? (nc.n.summary || "") : ""; color: Rec.white; font.family: Rec.f; font.pixelSize: 13; font.letterSpacing: 0.4
                   font.capitalization: Font.AllUppercase; bottomPadding: 2 }
            Lb { text: "CONTENT:"; visible: cont.text !== "" }
            Text { id: cont; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: nc.popup ? 3 : 6; elide: Text.ElideRight; visible: text !== ""
                   textFormat: Text.StyledText; linkColor: Rec.gold
                   text: nc.n ? (nc.n.body || "") : ""; color: "#dfe5ee"; font.family: Rec.f; font.pixelSize: 12
                   onLinkActivated: function(l) { Quickshell.execDetached(["xdg-open", l]) } }
            Rectangle {   // a picture it sent, framed with gold corners
                visible: nc.img !== ""
                width: parent.width; height: visible ? 120 : 0
                color: "#0f1626"; border.width: 1; border.color: Rec.navyLine
                Image { anchors.fill: parent; anchors.margins: 4; source: nc.img; fillMode: Image.PreserveAspectCrop; asynchronous: true }
            }
            Flow {
                width: parent.width
                topPadding: 6
                readonly property var acts: nc.n && nc.n.actions ? nc.n.actions.filter(a => a.text && a.text.trim() !== "") : []
                visible: acts.length > 0
                Repeater {
                    model: parent.acts
                    RecAct { required property var modelData; implicitHeight: 24; pad: 10; text: modelData.text
                             onClicked: { modelData.invoke(); nc.closed() } }
                }
            }
        }
        // the time it has left: a gold meter along the bottom
        Rectangle {
            visible: nc.popup && !(nc.urgent && (!nc.nf || nc.nf.sticky))
            x: 1; anchors.bottom: parent.bottom; anchors.bottomMargin: 1
            width: parent.width - 2; height: 3; color: Rec.meterGround
            Rectangle { width: parent.width * nc.remain; height: parent.height; color: Rec.gold }
        }
    }
}
