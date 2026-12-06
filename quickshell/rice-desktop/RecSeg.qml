import QtQuick

// Records Edition: a segment of the top bar, like Records Terminal's ".seg" (RT-01, NODE // ..., INDEX // ...).
// label: the gold part before "//" (optional); text: the value. level >= 0 draws a thin gold meter along the bottom.
// active: chosen/on (gold edge). warn: something needs attention (red value).
Rectangle {
    id: seg
    property string label: ""
    property string text: ""
    property real level: -1
    property bool active: false
    property bool warn: false
    property bool clickable: true
    property int pad: 10
    property real maxText: 0                    // > 0: the value is cut short with "…" past this width
    property alias hovered: mouse.containsMouse
    property alias contentRow: row
    default property alias extra: row.data
    signal clicked(var mouse)
    signal wheel(var wheel)

    implicitWidth: row.implicitWidth + pad * 2
    implicitHeight: 20
    color: Rec.bar2
    border.width: 1
    border.color: active ? Rec.gold : (mouse.containsMouse && clickable ? Rec.line : Rec.segLine)
    Behavior on border.color { ColorAnimation { duration: 120 } }

    Row {
        id: row
        anchors.centerIn: parent
        anchors.verticalCenterOffset: seg.level >= 0 ? -1 : 0
        spacing: 6
        Text {
            visible: seg.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: seg.label + " //"
            color: Rec.gold
            font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 1.3
        }
        Text {
            visible: seg.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: seg.maxText > 0 ? Math.min(implicitWidth, seg.maxText) : implicitWidth
            elide: Text.ElideRight
            text: seg.text
            color: seg.warn ? Rec.red : (mouse.containsMouse && seg.clickable ? Rec.gold : Rec.text)
            font.family: Rec.f; font.pixelSize: 11; font.letterSpacing: 1.3
            font.capitalization: Font.AllUppercase
        }
    }
    Rectangle {   // meter
        visible: seg.level >= 0
        x: 1; y: parent.height - 3; width: parent.width - 2; height: 2
        color: Rec.meterGround
        Rectangle { width: parent.width * Math.max(0, Math.min(1, seg.level)); height: parent.height; color: seg.warn ? Rec.red : Rec.gold }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: seg.clickable
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => seg.clicked(m)
        onWheel: w => seg.wheel(w)
    }
}
