// SPDX-License-Identifier: LicenseRef-KTasks-Proprietary
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.components as Components
import app.ktasks.backend

Item {
    id: page

    // Kept for Main.qml compatibility (home screen is now Welcome + Routine).
    signal navigateRequested(string section)
    signal openViewRequested(string view)
    signal taskActivated(var taskId)
    signal journalRequested(var entryId, bool editMode)
    signal settingsRequested()

    readonly property string pageTitle: i18nc("@title", "Today's Routine")
    readonly property var sched: App.summary.nextSchedule

    property list<Kirigami.Action> pageActions: [
        Kirigami.Action {
            icon.name: "list-add"
            text: i18nc("@action:button", "New Task")
            onTriggered: App.trigger("quick_add_window")
        },
        Kirigami.Action {
            icon.name: "view-refresh"
            text: App.sync.hasAccounts ? i18nc("@action:button", "Sync & Refresh") : i18nc("@action:button", "Refresh")
            onTriggered: {
                App.summary.refresh();
                if (App.sync.hasAccounts) {
                    App.sync.syncNow();
                }
            }
        }
    ]

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing

        // ---------- Welcome banner ----------
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: welcomeRow.implicitHeight + Kirigami.Units.largeSpacing * 1.6
            radius: Kirigami.Units.cornerRadius * 1.5
            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.08)
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.22)

            RowLayout {
                id: welcomeRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Kirigami.Units.largeSpacing * 0.9
                spacing: Kirigami.Units.largeSpacing

                Components.Avatar {
                    source: App.effectiveAvatarUrl
                    name: App.effectiveProfileName
                    implicitWidth: Kirigami.Units.iconSizes.large
                    implicitHeight: Kirigami.Units.iconSizes.large
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Kirigami.Heading {
                        Layout.fillWidth: true
                        level: 2
                        text: App.summary.greetingText
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Chip {
                            text: App.summary.weekdayText
                            iconName: "view-calendar-day"
                            filled: true
                            tint: Kirigami.Theme.highlightColor
                        }
                        QQC2.Label {
                            Layout.fillWidth: true
                            text: App.summary.fullDateText
                            font: Kirigami.Theme.smallFont
                            color: Kirigami.Theme.disabledTextColor
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // ---------- Single full-height card: Today's Routine ----------
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Kirigami.Units.cornerRadius * 1.5
            color: Kirigami.Theme.backgroundColor
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Kirigami.Units.largeSpacing * 0.85
                spacing: Kirigami.Units.smallSpacing

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Icon {
                        source: "chronometer"
                        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                        Layout.preferredHeight: Layout.preferredWidth
                        color: "#27ae60"
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Kirigami.Heading {
                            Layout.fillWidth: true
                            level: 3
                            text: i18nc("@title:group", "Today's Routine")
                            elide: Text.ElideRight
                        }
                        QQC2.Label {
                            Layout.fillWidth: true
                            text: i18nc("card sub", "Time-blocked habits & planned blocks")
                            font: Kirigami.Theme.smallFont
                            color: Kirigami.Theme.disabledTextColor
                            elide: Text.ElideRight
                        }
                    }
                    QQC2.Label {
                        visible: App.summary.todayRoutines.length > 0
                        text: i18nc("routine count", "%1 blocks", App.summary.todayRoutines.length)
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                    }
                }

                Kirigami.Separator { Layout.fillWidth: true }

                // Spotlight: Next Up / Current block / Free window / Overlap alert
                Rectangle {
                    visible: !!page.sched.available
                    Layout.fillWidth: true
                    implicitHeight: schedRow.implicitHeight + Kirigami.Units.smallSpacing * 1.4
                    radius: Kirigami.Units.cornerRadius
                    color: page.sched.isConflict
                           ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.09)
                           : Qt.alpha(page.sched.isNow ? "#27ae60" : Kirigami.Theme.highlightColor, 0.09)
                    border.width: 1
                    border.color: page.sched.isConflict
                                  ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.30)
                                  : Qt.alpha(page.sched.isNow ? "#27ae60" : Kirigami.Theme.highlightColor, 0.25)

                    RowLayout {
                        id: schedRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Icon {
                            source: page.sched.isConflict ? "data-warning"
                                  : page.sched.isNow ? "chronometer" : "view-calendar-agenda"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                            Layout.preferredHeight: Layout.preferredWidth
                            color: page.sched.isConflict ? Kirigami.Theme.negativeTextColor
                                 : page.sched.isNow ? "#27ae60" : Kirigami.Theme.highlightColor
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Chip {
                                    text: page.sched.badgeText ?? ""
                                    filled: !!page.sched.isNow
                                    tint: page.sched.isNow ? "#27ae60" : Kirigami.Theme.highlightColor
                                }
                                QQC2.Label {
                                    Layout.fillWidth: true
                                    text: (page.sched.title ?? "") + " (" + (page.sched.timeRange ?? "") + ")"
                                    textFormat: Text.PlainText
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                            }
                            QQC2.Label {
                                visible: (page.sched.freeWindowText ?? "") !== "" || !!page.sched.isConflict
                                Layout.fillWidth: true
                                font: Kirigami.Theme.smallFont
                                color: page.sched.isConflict ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.disabledTextColor
                                text: page.sched.isConflict
                                      ? i18nc("schedule conflict note", "Schedule overlap detected with an external appointment.")
                                      : (page.sched.freeWindowText ?? "")
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }

                // Empty state
                QQC2.Label {
                    visible: App.summary.todayRoutines.length === 0
                    Layout.fillWidth: true
                    Layout.topMargin: Kirigami.Units.largeSpacing
                    horizontalAlignment: Text.AlignHCenter
                    color: Kirigami.Theme.disabledTextColor
                    wrapMode: Text.Wrap
                    text: i18nc("empty routine", "No routine blocks scheduled for today.")
                }

                // Scrollable list of today's routine blocks (fills the rest of the card)
                QQC2.ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    clip: true
                    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                    ColumnLayout {
                        width: parent.width
                        spacing: Kirigami.Units.smallSpacing

                        Repeater {
                            model: App.summary.todayRoutines
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: rRow.implicitHeight + Kirigami.Units.smallSpacing * 1.4
                                radius: Kirigami.Units.cornerRadius
                                color: rHover.hovered ? Kirigami.Theme.alternateBackgroundColor : "transparent"
                                border.width: 1
                                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.08)

                                RowLayout {
                                    id: rRow
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: Kirigami.Units.smallSpacing
                                    anchors.rightMargin: Kirigami.Units.smallSpacing
                                    spacing: Kirigami.Units.smallSpacing

                                    Rectangle {
                                        Layout.preferredWidth: 4
                                        Layout.preferredHeight: 22
                                        radius: 2
                                        color: modelData.color !== "" ? modelData.color : "#3daee9"
                                    }
                                    QQC2.CheckBox {
                                        checked: modelData.status === 1
                                        onToggled: App.routine.setBlockStatus(modelData.id, checked ? 1 : 0)
                                    }
                                    Chip {
                                        text: modelData.timeRange
                                        tint: modelData.color !== "" ? modelData.color : "#3daee9"
                                    }
                                    QQC2.Label {
                                        Layout.fillWidth: true
                                        text: modelData.title
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        font.strikeout: modelData.status === 1 || modelData.status === 2
                                        opacity: modelData.status === 0 ? 1.0 : 0.6
                                    }
                                    Kirigami.Icon {
                                        visible: !!modelData.hasConflict
                                        source: "data-warning"
                                        Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                        Layout.preferredHeight: Layout.preferredWidth
                                        color: Kirigami.Theme.negativeTextColor
                                        QQC2.ToolTip.text: i18nc("@info:tooltip", "Overlaps external event: %1", modelData.conflictWith ?? "")
                                        QQC2.ToolTip.visible: confHover.hovered
                                        HoverHandler { id: confHover }
                                    }
                                }
                                HoverHandler { id: rHover }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }
    }
}
