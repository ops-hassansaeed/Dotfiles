import QtQuick
import qs

// Minimal frosted card container shared by TodoCard and RoadmapCard.
Rectangle {
    id: card

    property string title: ""
    property string icon: ""
    property color accentColor: Theme.accent
    property string badgeText: ""
    property double progress: 0
    property int maxBodyHeight: 360
    readonly property int naturalHeight: headerRow.height + 10 + progressTrack.height + 10 + bodyCol.implicitHeight + 24

    // Optional slot for header action buttons on the right
    default property alias bodyData: bodyCol.data
    property alias headerActions: actionsRow.data

    implicitWidth: parent ? parent.width : 348
    implicitHeight: headerRow.height + 10 + progressTrack.height + 10 + flick.height + 24

    radius: 10
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.90)
    border.width: 1
    border.color: Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.85)

    // Header
    Item {
        id: headerRow
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: 14; rightMargin: 12; topMargin: 12 }
        height: 22

        Row {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            spacing: 7

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: card.icon
                textFormat: Text.PlainText
                color: card.accentColor
                font.family: Theme.fontName
                font.pixelSize: Theme.fontSize - 1
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: card.title
                textFormat: Text.PlainText
                color: Theme.text
                font.family: Theme.fontName
                font.pixelSize: Theme.fontSize - 1
                font.bold: true
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: card.badgeText !== ""
                text: card.badgeText
                textFormat: Text.PlainText
                color: Theme.muted
                font.family: Theme.fontName
                font.pixelSize: Theme.fontSize - 4
            }
        }

        Row {
            id: actionsRow
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 2
        }
    }

    // Minimal 2px progress hairline
    Rectangle {
        id: progressTrack
        anchors { left: parent.left; right: parent.right; top: headerRow.bottom
                  leftMargin: 14; rightMargin: 14; topMargin: 10 }
        height: 2
        radius: 1
        color: Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.55)

        Rectangle {
            height: parent.height
            radius: 1
            width: Math.max(0, Math.min(1, card.progress)) * parent.width
            color: card.accentColor

            Behavior on width {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
        }
    }

    // Scrollable content area
    Flickable {
        id: flick
        anchors { left: parent.left; right: parent.right; top: progressTrack.bottom
                  leftMargin: 10; rightMargin: 10; topMargin: 10 }
        height: Math.min(bodyCol.implicitHeight, card.maxBodyHeight)
        contentWidth: width
        contentHeight: bodyCol.implicitHeight
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: bodyCol
            width: flick.width
            spacing: 2
        }
    }
}
