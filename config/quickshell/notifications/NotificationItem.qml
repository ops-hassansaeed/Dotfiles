import QtQuick
import Quickshell.Services.Notifications
import qs

Item {
    id: item

    required property var notif
    property bool inCenter: false   // true: lives in the center list. false: toast
    property bool card: false       // draw a bordered card (toasts)

    implicitHeight: col.implicitHeight + 24

    readonly property var extraActions: {
        const out = [];
        if (!item.notif) return out;
        const a = item.notif.actions;
        for (let i = 0; i < a.length; i++)
            if (a[i].identifier !== "default") out.push(a[i]);
        return out;
    }

    function close() {
        if (!notif) return;
        if (inCenter) notif.dismiss();
        else Notifs.expirePopup(notif);
    }

    function activate() {
        if (!notif) return;
        const a = notif.actions;
        for (let i = 0; i < a.length; i++)
            if (a[i].identifier === "default") a[i].invoke();
        close();
    }

    // Background
    Rectangle {
        anchors.fill: parent
        visible: item.card
        radius: 4
        color: Theme.surface
        border.width: 1
        border.color: Theme.overlay
    }
    Rectangle {
        visible: !item.card
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 1
        color: Theme.overlay
    }

    // Urgency stripe
    Rectangle {
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom
                  topMargin: 10; bottomMargin: 10; leftMargin: item.card ? 6 : 0 }
        width: 2
        radius: 1
        color: item.notif && item.notif.urgency === NotificationUrgency.Critical ? Theme.red : Theme.accent
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: item.activate()
    }

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top
                  leftMargin: 16; rightMargin: 12; topMargin: 12 }
        spacing: 3

        // App name + close
        Item {
            width: parent.width
            height: Math.max(appName.implicitHeight, closeBtn.implicitHeight)

            Text {
                id: appName
                anchors { left: parent.left; right: closeBtn.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                text: item.notif ? (item.notif.appName || "Notification") : ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.muted
                font.family: Theme.fontName
                font.pixelSize: Theme.fontSize - 3
            }

            Text {
                id: closeBtn
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: "×"
                color: closeArea.containsMouse ? Theme.red : Theme.muted
                font.family: Theme.fontName
                font.pixelSize: Theme.fontSize
                MouseArea {
                    id: closeArea
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: item.close()
                }
            }
        }

        Text {
            width: parent.width
            visible: text !== ""
            text: item.notif ? item.notif.summary : ""
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            color: Theme.text
            font.family: Theme.fontName
            font.pixelSize: Theme.fontSize - 1
            font.bold: true
        }

        Text {
            width: parent.width
            visible: text !== ""
            text: item.notif ? item.notif.body : ""
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            color: Theme.inactive
            font.family: Theme.fontName
            font.pixelSize: Theme.fontSize - 2
        }

        Row {
            visible: item.extraActions.length > 0
            spacing: 14
            topPadding: 4

            Repeater {
                model: item.extraActions
                delegate: Text {
                    required property var modelData
                    text: modelData.text
                    textFormat: Text.PlainText
                    color: actionArea.containsMouse ? Theme.hover : Theme.accent
                    font.family: Theme.fontName
                    font.pixelSize: Theme.fontSize - 2
                    font.bold: true
                    MouseArea {
                        id: actionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { modelData.invoke(); item.close(); }
                    }
                }
            }
        }
    }
}
