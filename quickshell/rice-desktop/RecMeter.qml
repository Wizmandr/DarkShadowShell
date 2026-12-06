import QtQuick

// Records Edition: a gold meter (the bars under Records Terminal's side buttons and on its cards).
// interactive: drag or scroll it to set the value (then it is a slider: brightness, volume ...); moved(v) says where.
// vertical: fills from the bottom (like the size meter on a record card).
Item {
    id: mt
    property real value: 0
    property bool interactive: false
    property bool vertical: false
    property bool warn: false
    property bool off: false                  // muted: the fill turns grey
    signal moved(real v)

    implicitHeight: vertical ? 44 : 8
    implicitWidth: vertical ? 8 : 120
    Rectangle {
        anchors.fill: parent
        color: Rec.meterGround
        border.width: 1; border.color: mt.vertical ? "#8a96b2" : (ma.containsMouse && mt.interactive ? Rec.lineDim : Rec.edge)
        Rectangle {
            readonly property real v: Math.max(0, Math.min(1, mt.value))
            x: 1
            y: mt.vertical ? parent.height - 1 - height : 1
            width: mt.vertical ? parent.width - 2 : (parent.width - 2) * v
            height: mt.vertical ? (parent.height - 2) * v : parent.height - 2
            color: mt.off ? Rec.lineDim : (mt.warn ? Rec.red : Rec.gold)
            Behavior on width { enabled: !ma.pressed; NumberAnimation { duration: 140 } }
            Behavior on height { NumberAnimation { duration: 140 } }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        anchors.margins: -6
        enabled: mt.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        function at(m) { return mt.vertical ? 1 - (m.y - 6) / mt.height : (m.x - 6) / mt.width }
        onPressed: m => mt.moved(Math.max(0, Math.min(1, at(m))))
        onPositionChanged: m => { if (pressed) mt.moved(Math.max(0, Math.min(1, at(m)))) }
        onWheel: w => mt.moved(Math.max(0, Math.min(1, mt.value + Look.notches(w) * 0.05)))
    }
}
