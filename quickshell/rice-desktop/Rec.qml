pragma Singleton
import Quickshell
import QtQuick

// Records Edition: the look of Records Terminal (github.com/Wizmandr/RecordsTerminal, public/app.css), for every
// screen of the shell that has a Records version. On while Look.records is (Settings, or: rice-records on).
// Colors, fonts and the small helpers the Records screens share live here, so the style is set in one place.
Singleton {
    id: rec
    // ---------- palette (app.css :root) ----------
    readonly property color slate: "#4b5566"        // the desk behind everything (with a faint grid)
    readonly property color slate2: "#3e4756"       // window headers, button rows
    readonly property color grid: Qt.rgba(1, 1, 1, 0.07)
    readonly property color bar: "#1c222c"          // the top bar
    readonly property color bar2: "#262e3b"         // segments and side buttons
    readonly property color segLine: "#485264"      // a segment's edge
    readonly property color sideLine: "#5d6879"     // a side button's edge
    readonly property color line: "#c9d0da"         // window frames, hover edges
    readonly property color lineDim: "#7d889a"
    readonly property color panel: "#b8c3d2"        // the light window body
    readonly property color navy: "#1e2a44"         // results, cards' ground
    readonly property color navy2: "#26355a"        // record headers
    readonly property color navyLine: "#3a4a6e"
    readonly property color cardLine: "#56658a"
    readonly property color gold: "#f0b92a"         // labels, meters, the brand, what is chosen
    readonly property color goldDim: "#a5801d"
    readonly property color ink: "#17233b"          // text on the light body
    readonly property color white: "#f3f5f8"
    readonly property color text: "#cfd6e0"         // text in segments
    readonly property color dim: "#8e9bb8"
    readonly property color red: "#d9534f"
    readonly property color field: "#dfe5ee"        // text boxes
    readonly property color edge: "#2d3542"
    readonly property color meterGround: "#11151c"
    function goldA(a) { return Qt.rgba(0.94, 0.725, 0.165, a) }

    // ---------- fonts: Windows uses Bahnschrift; these are the closest that ship with Linux ----------
    readonly property var fams: Qt.fontFamilies()
    function has(n) { return fams.indexOf(n) >= 0 }
    readonly property string f: has("DejaVu Sans Condensed") ? "DejaVu Sans Condensed" : Fonts.main
    readonly property string brand: has("Big Shoulders Display") ? "Big Shoulders Display" : f
    readonly property string mono: Fonts.mono

    // ---------- helpers (the same as public/app.js) ----------
    function hash(s) { let h = 2166136261; s = String(s); for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619) } return h >>> 0 }
    // a meter level that stays the same for the same name (the decorative bars under side buttons)
    function level(name) { return (20 + hash(name) % 75) / 100 }
    function two(n) { return n < 10 ? "0" + n : "" + n }
    readonly property var mon: ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    readonly property var day: ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    function run(cmd) { Quickshell.execDetached(["bash", "-c", cmd]) }
}
