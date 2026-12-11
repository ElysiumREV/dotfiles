import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../." as Config
import "../services" as Services
import "../widgets" as Widgets

Item {
    id: root

    property date today: new Date()
    property date viewedMonth: new Date(today.getFullYear(), today.getMonth(), 1)
    property date selectedDate: today
    property bool addingTask: false
    property bool active: false
    property bool collapsed: false
    property bool compact: false
    readonly property real bodyHeight: collapsed ? 0 : calendarBody.implicitHeight
    readonly property int firstDayOffset: new Date(
        viewedMonth.getFullYear(), viewedMonth.getMonth(), 1
    ).getDay()
    readonly property var selectedTasks: Services.CalendarTasks.tasksFor(selectedDate)
    readonly property int selectedPendingCount: Services.CalendarTasks.pendingCountFor(selectedDate)
    readonly property int todayPendingCount: Services.CalendarTasks.pendingCountFor(today)
    readonly property bool isSelectedToday: sameDay(selectedDate, today)
    signal collapseToggled(bool collapsed)

    function sameDay(a, b) {
        return a.getDate() === b.getDate()
            && a.getMonth() === b.getMonth()
            && a.getFullYear() === b.getFullYear();
    }

    readonly property bool viewingCurrentMonth: viewedMonth.getFullYear() === today.getFullYear()
        && viewedMonth.getMonth() === today.getMonth()

    function changeMonth(offset) {
        viewedMonth = new Date(viewedMonth.getFullYear(), viewedMonth.getMonth() + offset, 1);
    }

    function showToday() {
        today = new Date();
        selectedDate = today;
        viewedMonth = new Date(today.getFullYear(), today.getMonth(), 1);
    }

    function selectDay(date) {
        selectedDate = date;
        if (date.getMonth() !== viewedMonth.getMonth() || date.getFullYear() !== viewedMonth.getFullYear())
            viewedMonth = new Date(date.getFullYear(), date.getMonth(), 1);
    }

    implicitHeight: calendarContent.implicitHeight + 20
    Behavior on implicitHeight {
        NumberAnimation {
            duration: Config.Theme.motionDefault
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Config.Theme.curveSpatialDefault
        }
    }

    // "today" only changes at midnight: refresh on open and right after midnight,
    // instead of every second (each change re-evaluates the 42 day cells).
    function msUntilMidnight() {
        const now = new Date();
        const midnight = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
        return midnight.getTime() - now.getTime() + 500;
    }

    onActiveChanged: {
        if (active) {
            today = new Date();
            midnightTimer.interval = msUntilMidnight();
            midnightTimer.restart();
        } else {
            midnightTimer.stop();
            addingTask = false;
        }
    }
    onCollapsedChanged: if (collapsed) addingTask = false

    Timer {
        id: midnightTimer
        repeat: false
        onTriggered: {
            root.today = new Date();
            interval = root.msUntilMidnight();
            restart();
        }
    }

    Widgets.WheelAccumulator { id: wheelSteps }

    // Wheel over the calendar changes the month (down = next), like end-4's.
    WheelHandler {
        enabled: !root.collapsed
        onWheel: event => {
            const steps = wheelSteps.feed(event.angleDelta.y);
            if (steps !== 0)
                root.changeMonth(-steps);
        }
    }

    // Page Up/Down work while focus is anywhere in the calendar (e.g. its buttons).
    Keys.onPressed: event => {
        if (root.collapsed)
            return;
        if (event.key === Qt.Key_PageUp) {
            root.changeMonth(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_PageDown) {
            root.changeMonth(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Home) {
            root.showToday();
            event.accepted = true;
        }
    }

    Widgets.SurfaceCard {
        anchors.fill: parent

        ColumnLayout {
            id: calendarContent
            anchors.fill: parent
            anchors.margins: root.compact ? Config.Theme.spaceXs : Config.Theme.spaceSm
            spacing: root.compact ? 2 : Config.Theme.spaceXs

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Widgets.IconButton {
                    iconName: "expand_less"
                    iconSize: Config.Theme.iconSizeMd
                    buttonRadius: Config.Theme.radiusControl
                    iconRotation: root.collapsed ? 180 : 0
                    implicitWidth: Config.Theme.controlMinSize
                    implicitHeight: Config.Theme.controlMinSize
                    Accessible.name: root.collapsed ? "Show calendar" : "Collapse calendar"
                    onClicked: root.collapseToggled(!root.collapsed)
                }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: 28

                    Text {
                        anchors.fill: parent
                        // "•" marks that another month is shown; clicking returns to today.
                        text: root.viewedMonth.toLocaleDateString(Qt.locale(), "MMMM yyyy")
                            + (root.viewingCurrentMonth ? "" : "  •")
                        color: Config.Theme.colFg
                        font.family: Config.Theme.fontFamily
                        font.pixelSize: Config.Theme.fontSize
                        font.weight: Config.Theme.fontWeightStrong
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        opacity: root.collapsed ? 0 : 1
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Config.Theme.motionFast
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Config.Theme.curveEffects
                            }
                        }
                    }

                    Text {
                        anchors.fill: parent
                        text: root.today.toLocaleDateString(Qt.locale(), "dd MMMM yyyy")
                            + (root.todayPendingCount > 0 ? "  ·  " + root.todayPendingCount + (root.todayPendingCount === 1 ? " task" : " tasks") : "")
                        color: Config.Theme.colFg
                        font.family: Config.Theme.fontFamily
                        font.pixelSize: Config.Theme.fontSizeSmall
                        font.weight: Config.Theme.fontWeightStrong
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        opacity: root.collapsed ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Config.Theme.motionFast
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Config.Theme.curveEffects
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.collapsed && !root.viewingCurrentMonth
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.showToday()
                    }
                }

                RowLayout {
                    spacing: 2
                    visible: !root.collapsed
                    opacity: root.collapsed ? 0 : 1
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Config.Theme.motionFast
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Config.Theme.curveEffects
                        }
                    }

                    Widgets.IconButton {
                        iconName: "chevron_left"
                        iconSize: Config.Theme.iconSizeSm
                        buttonRadius: Config.Theme.radiusControl
                        implicitWidth: Config.Theme.controlMinSize
                        implicitHeight: Config.Theme.controlMinSize
                        Accessible.name: "Previous month"
                        onClicked: root.changeMonth(-1)
                    }

                    Widgets.IconButton {
                        iconName: "chevron_right"
                        iconSize: Config.Theme.iconSizeSm
                        buttonRadius: Config.Theme.radiusControl
                        implicitWidth: Config.Theme.controlMinSize
                        implicitHeight: Config.Theme.controlMinSize
                        Accessible.name: "Next month"
                        onClicked: root.changeMonth(1)
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.bodyHeight
                clip: true

                Behavior on Layout.preferredHeight {
                    NumberAnimation {
                        duration: Config.Theme.motionDefault
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Config.Theme.curveSpatialDefault
                    }
                }

                ColumnLayout {
                    id: calendarBody
                    width: parent.width
                    spacing: 6

                    Grid {
                        id: weekdays
                        Layout.fillWidth: true
                        columns: 7
                        columnSpacing: 2

                        Repeater {
                            model: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]

                            delegate: Text {
                                required property string modelData
                                width: (weekdays.width - weekdays.columnSpacing * 6) / 7
                                height: root.compact ? 15 : 18
                                text: modelData
                                color: Config.Theme.colMuted
                                font.family: Config.Theme.fontFamily
                                font.pixelSize: Config.Theme.fontSizeSmall
                                font.weight: Config.Theme.fontWeightStrong
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }

                    Grid {
                        id: daysGrid
                        Layout.fillWidth: true
                        columns: 7
                        columnSpacing: 2
                        rowSpacing: 2

                        Repeater {
                            model: 42

                            delegate: Item {
                                required property int index
                                readonly property date cellDate: new Date(
                                    root.viewedMonth.getFullYear(), root.viewedMonth.getMonth(),
                                    index - root.firstDayOffset + 1
                                )
                                readonly property bool inViewedMonth:
                                    cellDate.getMonth() === root.viewedMonth.getMonth()
                                readonly property bool isToday: root.sameDay(cellDate, root.today)
                                readonly property bool isSelected: root.sameDay(cellDate, root.selectedDate)
                                readonly property int totalTasks: Services.CalendarTasks.totalCountFor(cellDate)
                                readonly property int pendingTasks: Services.CalendarTasks.pendingCountFor(cellDate)

                                width: (daysGrid.width - daysGrid.columnSpacing * 6) / 7
                                height: root.compact ? 25 : 29

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: root.compact ? 23 : 27
                                    height: root.compact ? 23 : 27
                                    radius: Config.Theme.scaledRadius(width / 2)
                                    color: isToday
                                        ? Config.Theme.colHighlight
                                        : (isSelected
                                            ? Config.Theme.colHighlightContainer
                                            : (dayMouse.containsMouse
                                                ? Config.Theme.alpha(Config.Theme.colTextSec, 0.12)
                                                : "transparent"))
                                    border.width: isSelected && !isToday ? 1 : 0
                                    border.color: Config.Theme.colHighlight
                                }

                                Text {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: totalTasks > 0 ? -2 : 0
                                    text: cellDate.getDate()
                                    color: isToday
                                        ? Config.Theme.colOnHighlight
                                        : (isSelected
                                            ? Config.Theme.colOnHighlightContainer
                                            : (inViewedMonth ? Config.Theme.colFg : Config.Theme.colMuted))
                                    font.family: Config.Theme.fontFamily
                                    font.pixelSize: Config.Theme.fontSizeSmall
                                    font.weight: (isToday || isSelected) ? Config.Theme.fontWeightStrong : Config.Theme.fontWeight
                                }

                                Rectangle {
                                    visible: totalTasks > 0
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: root.compact ? 2 : 3
                                    width: 4
                                    height: 4
                                    radius: Config.Theme.scaledRadius(2)
                                    color: isToday
                                        ? Config.Theme.colOnHighlight
                                        : (pendingTasks > 0 ? Config.Theme.colHighlight : Config.Theme.colMuted)
                                }

                                MouseArea {
                                    id: dayMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectDay(cellDate)
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: Config.Theme.alpha(Config.Theme.colTextSec, 0.16)
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Config.Theme.spaceXs

                        Text {
                            Layout.fillWidth: true
                            text: (root.isSelectedToday
                                    ? "Today"
                                    : root.selectedDate.toLocaleDateString(Qt.locale(), "ddd, dd MMM"))
                                + (root.selectedTasks.length > 0
                                    ? " · " + root.selectedPendingCount + "/" + root.selectedTasks.length
                                    : "")
                            color: Config.Theme.colTextSec
                            font.family: Config.Theme.fontFamily
                            font.weight: Config.Theme.fontWeightStrong
                            font.pixelSize: Config.Theme.fontSizeCaption
                            elide: Text.ElideRight
                        }

                        Widgets.IconButton {
                            iconName: root.addingTask ? "close" : "add"
                            iconSize: Config.Theme.iconSizeXs
                            buttonRadius: Config.Theme.radiusSmall
                            implicitWidth: 24
                            implicitHeight: 24
                            Accessible.name: root.addingTask ? "Cancel new task" : "Add task for selected day"
                            onClicked: {
                                root.addingTask = !root.addingTask;
                                if (root.addingTask)
                                    Qt.callLater(() => taskField.forceActiveFocus());
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.addingTask
                        spacing: Config.Theme.spaceXs

                        Widgets.ThemedTextField {
                            id: taskField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            placeholderText: "Add task…"
                            fieldRadius: Config.Theme.radiusSmall
                            font.pixelSize: Config.Theme.fontSizeSmall
                            horizontalTextPadding: 8
                            onAccepted: {
                                if (Services.CalendarTasks.addTask(root.selectedDate, text))
                                    text = "";
                            }
                            Keys.onEscapePressed: event => {
                                root.addingTask = false;
                                text = "";
                                event.accepted = true;
                            }
                        }

                        Widgets.IconButton {
                            iconName: "arrow_forward"
                            prominent: true
                            filled: true
                            iconSize: Config.Theme.iconSizeXs
                            buttonRadius: Config.Theme.radiusSmall
                            implicitWidth: 30
                            implicitHeight: 30
                            enabled: taskField.text.trim() !== ""
                            Accessible.name: "Save task"
                            onClicked: {
                                if (Services.CalendarTasks.addTask(root.selectedDate, taskField.text)) {
                                    taskField.text = "";
                                    taskField.forceActiveFocus();
                                }
                            }
                        }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        visible: root.selectedTasks.length > 0
                        Layout.preferredHeight: Math.min(taskColumn.implicitHeight, root.compact ? 84 : 116)
                        clip: true
                        contentWidth: width
                        contentHeight: taskColumn.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: Widgets.ThemeScrollBar {}

                        ColumnLayout {
                            id: taskColumn
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: root.selectedTasks
                                delegate: RowLayout {
                                    id: taskRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: Config.Icons.glyph(taskRow.modelData.done ? "check_circle" : "circle")
                                        color: taskRow.modelData.done ? Config.Theme.colGreen : Config.Theme.colMuted
                                        font.family: Config.Icons.familyFor(text)
                                        font.pixelSize: Config.Theme.iconSizeSm
                                        font.variableAxes: Config.Icons.axes(taskRow.modelData.done)
                                        renderType: Config.Icons.renderType(taskRow.modelData.done)

                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.margins: -3
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Services.CalendarTasks.toggleTask(root.selectedDate, taskRow.modelData.id)
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: taskRow.modelData.text
                                        color: taskRow.modelData.done ? Config.Theme.colMuted : Config.Theme.colFg
                                        font.family: Config.Theme.fontFamily
                                        font.weight: Config.Theme.fontWeight
                                        font.pixelSize: Config.Theme.fontSizeSmall
                                        font.strikeout: taskRow.modelData.done
                                        elide: Text.ElideRight

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Services.CalendarTasks.toggleTask(root.selectedDate, taskRow.modelData.id)
                                        }
                                    }

                                    Widgets.IconButton {
                                        iconName: "close"
                                        iconSize: Config.Theme.iconSizeXs
                                        buttonRadius: Config.Theme.radiusSmall
                                        implicitWidth: 22
                                        implicitHeight: 22
                                        Accessible.name: "Remove task " + taskRow.modelData.text
                                        onClicked: Services.CalendarTasks.removeTask(root.selectedDate, taskRow.modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: root.selectedTasks.length === 0 && !root.addingTask
                        text: "No tasks for this day"
                        color: Config.Theme.colMuted
                        font.family: Config.Theme.fontFamily
                        font.weight: Config.Theme.fontWeight
                        font.pixelSize: Config.Theme.fontSizeCaption
                    }
                }
            }
        }
    }
}
