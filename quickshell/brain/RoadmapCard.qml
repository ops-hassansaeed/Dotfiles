import QtQuick
import QtQuick.Layouts
import qs

CardShell {
    id: root

    title: "Roadmap"
    icon: "󰘬"
    accentColor: Theme.wifi
    badgeText: BrainStore.roadmapTotal > 0 ? (Math.round(BrainStore.roadmapProgress * 100) + "%") : ""
    progress: BrainStore.roadmapProgress

    // Per-phase manual expand/collapse overrides keyed by phase title
    property var expandedOverrides: ({})

    function isPhaseExpanded(title, status) {
        if (BrainStore.expandAllRoadmap) return true;
        if (expandedOverrides[title] !== undefined) return expandedOverrides[title];
        return status === "active";
    }

    function togglePhase(title, status) {
        const next = Object.assign({}, expandedOverrides);
        next[title] = !isPhaseExpanded(title, status);
        expandedOverrides = next;
    }

    headerActions: [
        HeaderIcon {
            glyph: BrainStore.expandAllRoadmap ? "󰁝" : "󰁅"
            active: BrainStore.expandAllRoadmap
            activeColor: Theme.wifi
            onTriggered: {
                BrainStore.expandAllRoadmap = !BrainStore.expandAllRoadmap;
                root.expandedOverrides = ({});
            }
        },
        HeaderIcon {
            glyph: "󰏫"
            onTriggered: BrainStore.openInEditor(BrainStore.roadmapPath)
        }
    ]

    // Error / Empty state
    Text {
        visible: BrainStore.roadmapError !== "" || BrainStore.roadmapPhases.length === 0
        width: parent.width
        padding: 10
        horizontalAlignment: Text.AlignHCenter
        text: BrainStore.roadmapError !== "" ? BrainStore.roadmapError : "No milestones yet"
        textFormat: Text.PlainText
        color: Theme.muted
        font.family: Theme.fontName
        font.pixelSize: Theme.fontSize - 2
    }

    Repeater {
        model: BrainStore.roadmapPhases

        delegate: Item {
            id: phaseRow
            required property var modelData
            required property int index

            readonly property string st: modelData.status
            readonly property bool expanded: root.isPhaseExpanded(modelData.title, st)
            readonly property bool isFirst: index === 0
            readonly property bool isLast: index === BrainStore.roadmapPhases.length - 1

            width: parent ? parent.width : 300
            implicitHeight: phaseCol.implicitHeight

            // Left timeline rail & node
            Item {
                id: rail
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; leftMargin: 4 }
                width: 18

                // Upper connector
                Rectangle {
                    visible: !phaseRow.isFirst
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.bottom: node.top
                    width: 1
                    color: Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.75)
                }

                // Lower connector
                Rectangle {
                    visible: !phaseRow.isLast
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: node.bottom
                    anchors.bottom: parent.bottom
                    width: 1
                    color: Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.75)
                }

                // Milestone node
                Rectangle {
                    id: node
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 9
                    width: phaseRow.st === "active" ? 12 : 10
                    height: width
                    radius: width / 2

                    color: phaseRow.st === "done" ? Theme.accent : Theme.surface
                    border.width: phaseRow.st === "done" ? 0 : 1.5
                    border.color: phaseRow.st === "active" ? Theme.hover
                                : (phaseRow.st === "next" ? Theme.wifi : Theme.muted)

                    Rectangle {
                        anchors.centerIn: parent
                        visible: phaseRow.st === "active"
                        width: 5
                        height: 5
                        radius: 2.5
                        color: Theme.hover
                    }
                }
            }

            // Right phase header + items
            Column {
                id: phaseCol
                anchors { left: rail.right; right: parent.right; leftMargin: 6; rightMargin: 4 }
                spacing: 2

                MouseArea {
                    id: phaseHeaderArea
                    width: parent.width
                    height: phaseHeaderRow.implicitHeight + 8
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.togglePhase(phaseRow.modelData.title, phaseRow.st)

                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        color: phaseHeaderArea.containsMouse
                               ? Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.3)
                               : "transparent"
                    }

                    RowLayout {
                        id: phaseHeaderRow
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                                  leftMargin: 4; rightMargin: 4 }
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            text: phaseRow.modelData.title
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: phaseRow.st === "done" ? Theme.muted
                                 : (phaseRow.st === "active" ? Theme.text : Theme.inactive)
                            font.family: Theme.fontName
                            font.pixelSize: Theme.fontSize - 3
                            font.bold: phaseRow.st === "active"
                        }

                        // Compact status / progress pill
                        Rectangle {
                            visible: phaseRow.modelData.totalCount > 0 || phaseRow.st === "active"
                            height: statusLbl.implicitHeight + 2
                            width: statusLbl.implicitWidth + 10
                            radius: 4
                            color: phaseRow.st === "active"
                                   ? Qt.rgba(Theme.hover.r, Theme.hover.g, Theme.hover.b, 0.16)
                                   : Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.42)

                            Text {
                                id: statusLbl
                                anchors.centerIn: parent
                                text: phaseRow.modelData.totalCount > 0
                                      ? (phaseRow.modelData.doneCount + "/" + phaseRow.modelData.totalCount)
                                      : phaseRow.st
                                textFormat: Text.PlainText
                                color: phaseRow.st === "active" ? Theme.hover
                                     : (phaseRow.st === "done" ? Theme.accent : Theme.muted)
                                font.family: Theme.fontName
                                font.pixelSize: Math.max(9, Theme.fontSize - 5)
                            }
                        }
                    }
                }

                // Milestone checklist items
                Column {
                    visible: phaseRow.expanded && phaseRow.modelData.items.length > 0
                    width: parent.width
                    bottomPadding: 6
                    spacing: 1

                    Repeater {
                        model: phaseRow.modelData.items

                        delegate: MouseArea {
                            id: itemArea
                            required property var modelData

                            width: parent ? parent.width : 260
                            implicitHeight: itemRow.implicitHeight + 6
                            hoverEnabled: modelData.isCheckbox
                            cursorShape: modelData.isCheckbox ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (modelData.isCheckbox)
                                    BrainStore.cycleRoadmapItem(modelData.lineIndex);
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 5
                                color: itemArea.containsMouse
                                       ? Qt.rgba(Theme.overlay.r, Theme.overlay.g, Theme.overlay.b, 0.28)
                                       : "transparent"
                            }

                            RowLayout {
                                id: itemRow
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                                          leftMargin: 6; rightMargin: 6 }
                                spacing: 7

                                Text {
                                    Layout.alignment: Qt.AlignTop
                                    Layout.topMargin: 1
                                    readonly property string ist: itemArea.modelData.state
                                    text: ist === "done" ? "󰄬" : (ist === "active" ? "▸" : "○")
                                    textFormat: Text.PlainText
                                    color: ist === "done" ? Theme.accent
                                         : (ist === "active" ? Theme.hover : Theme.muted)
                                    font.family: Theme.fontName
                                    font.pixelSize: Theme.fontSize - 4
                                    font.bold: ist === "active"
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: itemArea.modelData.text
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                    color: itemArea.modelData.state === "done" ? Theme.muted
                                         : (itemArea.modelData.state === "active" ? Theme.text : Theme.inactive)
                                    font.family: Theme.fontName
                                    font.pixelSize: Theme.fontSize - 4
                                    font.strikeout: itemArea.modelData.state === "done"
                                    opacity: itemArea.modelData.state === "done" ? 0.72 : 1.0
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
