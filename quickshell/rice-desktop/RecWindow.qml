import QtQuick

// Records Edition: a window in Records Terminal's style (".win" in app.css): a light frame, a slate header with an
// icon, a title in spaced capitals and three rings, and a body. Put the content in it; it fills the body.
Rectangle {
    id: w
    property string title: ""
    property string icon: ""                 // a Material Symbols name (MIcon), or ""
    property string glyph: ""                // the Nerd Font fallback for it
    property string crumbs: ""               // grey text after the title (e.g. a path or a count)
    property bool closable: false
    signal closeClicked()
    default property alias content: body.data
    readonly property alias body: body

    color: Rec.panel
    border.width: 2
    border.color: Rec.line
    // the dark line just outside the frame, and its shadow (box-shadow in app.css)
    Rectangle { anchors.fill: parent; anchors.margins: -1; z: -1; color: "transparent"; border.width: 1; border.color: Rec.edge }

    Rectangle {
        id: head
        x: 2; y: 2; width: parent.width - 4; height: 30
        color: Rec.slate2
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Rec.line }
        Row {
            x: 8; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -1
            spacing: 10
            MIcon { visible: w.icon !== "" || w.glyph !== ""; size: 16; name: w.icon; glyph: w.glyph; color: Rec.white; anchors.verticalCenter: parent.verticalCenter }
            Text { text: w.title; color: Rec.white; font.family: Rec.f; font.pixelSize: 12; font.letterSpacing: 2.4; anchors.verticalCenter: parent.verticalCenter }
            Text {
                visible: w.crumbs !== ""
                text: w.crumbs; color: "#d5dbe4"
                width: Math.min(implicitWidth, w.width - 260); elide: Text.ElideRight
                font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 0.9; font.capitalization: Font.AllUppercase
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        Row {
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter; verticalCenterOffset: -1 }
            spacing: 6
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    readonly property bool closer: w.closable && index === 2
                    width: 13; height: 13; radius: 7
                    color: closer && xm.containsMouse ? Rec.gold : "transparent"
                    border.width: 1.5; border.color: closer && xm.containsMouse ? Rec.gold : Rec.line
                    MouseArea { id: xm; anchors.fill: parent; anchors.margins: -4; enabled: parent.closer; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: w.closeClicked() }
                }
            }
        }
    }
    Item {
        id: body
        anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: parent.bottom; margins: 2 }
    }
}
