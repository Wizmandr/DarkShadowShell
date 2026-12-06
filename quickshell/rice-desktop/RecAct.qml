import QtQuick

// Records Edition: an action button like Records Terminal's ".act" / "#go" (◂ BACK, OPEN IN FILES, SEARCH RECORDS):
// spaced capitals on slate, gold on hover. on: chosen (gold text and a gold line under it, like a tab).
// gold: the main action (navy with gold text, like "OPEN IN WINDOWS" on a record).
Rectangle {
    id: a
    property string text: ""
    property bool on: false
    property bool gold: false
    property bool enabled: true
    property int pad: 18
    signal clicked(var mouse)

    implicitWidth: label.implicitWidth + pad * 2
    implicitHeight: 30
    opacity: enabled ? 1 : 0.45
    color: gold ? Rec.navy : (m.containsMouse && enabled ? Qt.lighter(Rec.slate2, 1.12) : Rec.slate2)
    border.width: gold && m.containsMouse ? 1 : 0
    border.color: Rec.gold
    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Rec.edge; visible: !a.gold }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Rec.gold; visible: a.on }
    Text {
        id: label
        anchors.centerIn: parent
        text: a.text
        color: a.gold || a.on || (m.containsMouse && a.enabled) ? Rec.gold : Rec.white
        font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 2
        font.capitalization: Font.AllUppercase
    }
    MouseArea {
        id: m
        anchors.fill: parent
        hoverEnabled: true
        enabled: a.enabled
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mm => { try { Sfx.play("click") } catch (e) { } a.clicked(mm) }   // no Sfx in the lock screen
    }
}
