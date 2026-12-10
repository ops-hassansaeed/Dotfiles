import QtQuick
import qs

MouseArea {
    id: btn
    property string glyph: ""
    property bool active: false
    property color activeColor: Theme.accent
    signal triggered()

    width: 22
    height: 22
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: triggered()

    Rectangle {
        anchors.fill: parent
        radius: 5
        color: btn.containsMouse
               ? Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.55)
               : "transparent"
    }

    Text {
        anchors.centerIn: parent
        text: btn.glyph
        textFormat: Text.PlainText
        color: btn.containsMouse ? Theme.hover
             : (btn.active ? btn.activeColor : Theme.muted)
        font.family: Theme.fontName
        font.pixelSize: Theme.fontSize - 2
    }
}
