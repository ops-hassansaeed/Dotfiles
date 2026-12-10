import QtQuick
import QtQuick.Layouts
import qs

CardShell {
    id: root

    title: "To-Do"
    icon: "󰄳"
    accentColor: Theme.accent
    badgeText: BrainStore.todoTotal > 0 ? (BrainStore.todoDone + "/" + BrainStore.todoTotal) : ""
    progress: BrainStore.todoTotal > 0 ? (BrainStore.todoDone / BrainStore.todoTotal) : 0

    headerActions: [
        HeaderIcon {
            glyph: BrainStore.hideDoneTodos ? "󰈉" : "󰈈"
            active: BrainStore.hideDoneTodos
            onTriggered: BrainStore.hideDoneTodos = !BrainStore.hideDoneTodos
        },
        HeaderIcon {
            glyph: "󰏫"
            onTriggered: BrainStore.openInEditor(BrainStore.todoPath)
        },
        HeaderIcon {
            glyph: "󰐃"
            active: BrainStore.pinnedTop
            activeColor: Theme.hover
            onTriggered: BrainStore.pinnedTop = !BrainStore.pinnedTop
        }
    ]

    readonly property int visibleCount: {
        let count = 0;
        const secs = BrainStore.todoSections;
        for (let i = 0; i < secs.length; i++) {
            for (let j = 0; j < secs[i].items.length; j++) {
                if (!BrainStore.hideDoneTodos || !secs[i].items[j].done) count++;
            }
        }
        return count;
    }

    // Error / Empty state
    Text {
        visible: BrainStore.todoError !== "" || root.visibleCount === 0
        width: parent.width
        padding: 10
        horizontalAlignment: Text.AlignHCenter
        text: BrainStore.todoError !== "" ? BrainStore.todoError : "All clear 󰄬"
        textFormat: Text.PlainText
        color: Theme.muted
        font.family: Theme.fontName
        font.pixelSize: Theme.fontSize - 2
    }

    Repeater {
        model: BrainStore.todoSections

        delegate: Column {
            id: secCol
            required property var modelData
            required property int index

            readonly property var filteredItems: {
                const out = [];
                for (let i = 0; i < modelData.items.length; i++) {
                    const it = modelData.items[i];
                    if (!BrainStore.hideDoneTodos || !it.done) out.push(it);
                }
                return out;
            }

            visible: filteredItems.length > 0
            width: parent ? parent.width : 300
            spacing: 2

            // Section header with hairline rule
            Item {
                width: parent.width
                height: secCol.index === 0 ? 18 : 24
                visible: BrainStore.todoSections.length > 1 || secCol.modelData.title !== "Tasks"

                RowLayout {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                              leftMargin: 6; rightMargin: 6; bottomMargin: 2 }
                    spacing: 8

                    Text {
                        text: secCol.modelData.title.toUpperCase()
                        textFormat: Text.PlainText
                        color: Theme.muted
                        font.family: Theme.fontName
                        font.pixelSize: Math.max(9, Theme.fontSize - 5)
                        font.bold: true
                        font.letterSpacing: 0.8
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.45)
                    }
                }
            }

            Repeater {
                model: secCol.filteredItems

                delegate: MouseArea {
                    id: rowArea
                    required property var modelData

                    width: secCol.width
                    implicitHeight: rowContent.implicitHeight + 10
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        BrainStore.toggleTodo(modelData.lineIndex, mouse.button === Qt.RightButton);
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        color: rowArea.containsMouse
                               ? Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.35)
                               : "transparent"
                    }

                    RowLayout {
                        id: rowContent
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            leftMargin: 6 + rowArea.modelData.indent * 14
                            rightMargin: 6
                        }
                        spacing: 9

                        // Minimal rounded checkbox
                        Rectangle {
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 2
                            width: 14
                            height: 14
                            radius: 4

                            readonly property string st: rowArea.modelData.state
                            color: st === "done" ? Theme.accent : "transparent"
                            border.width: 1.5
                            border.color: st === "done" ? Theme.accent
                                        : (rowArea.containsMouse ? Theme.hover
                                        : (st === "active" ? Theme.hover
                                        : (rowArea.modelData.priority === "urgent" ? Theme.red : Theme.muted)))

                            // Checkmark when done
                            Text {
                                anchors.centerIn: parent
                                visible: rowArea.modelData.state === "done"
                                text: "󰄬"
                                textFormat: Text.PlainText
                                color: Theme.accentText
                                font.family: Theme.fontName
                                font.pixelSize: 10
                                font.bold: true
                            }

                            // Center dot when in-progress [/]
                            Rectangle {
                                anchors.centerIn: parent
                                visible: rowArea.modelData.state === "active"
                                width: 6
                                height: 6
                                radius: 3
                                color: Theme.hover
                            }
                        }

                        // Text + subtle tags
                        Column {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                width: parent.width
                                text: rowArea.modelData.text
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                color: rowArea.modelData.done ? Theme.muted : Theme.text
                                font.family: Theme.fontName
                                font.pixelSize: Theme.fontSize - 3
                                font.strikeout: rowArea.modelData.done
                                opacity: rowArea.modelData.done ? 0.72 : 1.0
                            }

                            Flow {
                                width: parent.width
                                spacing: 4
                                visible: rowArea.modelData.tags.length > 0 && !rowArea.modelData.done

                                Repeater {
                                    model: rowArea.modelData.tags

                                    delegate: Rectangle {
                                        required property string modelData
                                        height: tagLbl.implicitHeight + 2
                                        width: tagLbl.implicitWidth + 8
                                        radius: 4
                                        color: Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.42)

                                        Text {
                                            id: tagLbl
                                            anchors.centerIn: parent
                                            text: modelData
                                            textFormat: Text.PlainText
                                            color: Theme.inactive
                                            font.family: Theme.fontName
                                            font.pixelSize: Math.max(9, Theme.fontSize - 6)
                                        }
                                    }
                                }
                            }
                        }

                        // Priority indicator dot
                        Rectangle {
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 6
                            visible: !rowArea.modelData.done && rowArea.modelData.priority !== "normal"
                            width: 6
                            height: 6
                            radius: 3
                            color: rowArea.modelData.priority === "urgent" ? Theme.red : Theme.hover
                        }
                    }
                }
            }
        }
    }
}
