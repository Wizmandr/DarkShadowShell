import QtQuick

// Records Edition: a section heading like Records Terminal's ".rhead": a gold icon, a gold title in spaced capitals,
// a white count, grey small text on the right, and a navy line under it.
Item {
    id: h
    property string title: ""
    property string count: ""
    property string sub: ""
    property string icon: ""
    property string glyph: ""
    default property alias buttons: rightRow.data    // buttons on the right (instead of sub)
    implicitHeight: 40

    Row {
        id: left
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12
        MIcon { visible: h.icon !== "" || h.glyph !== ""; size: 18; name: h.icon; glyph: h.glyph; color: Rec.gold; anchors.verticalCenter: parent.verticalCenter }
        Text { text: h.title; color: Rec.gold; font.family: Rec.f; font.pixelSize: 14; font.weight: Font.DemiBold; font.letterSpacing: 2.8; anchors.verticalCenter: parent.verticalCenter
               font.capitalization: Font.AllUppercase }
        Text { visible: h.count !== ""; text: h.count; color: Rec.white; font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 1.8; anchors.verticalCenter: parent.verticalCenter
               font.capitalization: Font.AllUppercase }
    }
    Text {
        visible: h.sub !== "" && rightRow.children.length === 0
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: Math.max(0, Math.min(implicitWidth, h.width - left.implicitWidth - 20)); elide: Text.ElideLeft
        text: h.sub; color: Rec.dim; font.family: Rec.f; font.pixelSize: 10; font.letterSpacing: 1.8; font.capitalization: Font.AllUppercase
    }
    Row { id: rightRow; anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 0 }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Rec.navyLine }
}
