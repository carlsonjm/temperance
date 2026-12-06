/*
    SPDX-FileCopyrightText: 2016 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2020 Nate Graham <nate@kde.org>
    SPDX-FileCopyrightText: 2026 carlsonjm
    SPDX-License-Identifier: LGPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasmoid

Item {
    id: popup

    StatusColors {
        id: tone
        theme: popup.Kirigami.Theme
    }

    readonly property int nativePagePadding: 12
    readonly property int contentSafety: 4
    readonly property int headerSafety: 4
    // Every page lines up on one margin line 16 px in from each edge: the
    // title, each page's content, and the header's controls, whose last one
    // ends on it. Pages sit 4 px in, so they place content 12 px in.
    readonly property int marginLine: 16
    readonly property int pageInset: marginLine - contentSafety
    readonly property real notificationPageHeightLimit: Math.max(1,
        root.notificationPopupHeightLimit - heading.implicitHeight
        - headingBackground.bottomPadding - contentSafety * 2 - headerSafety)
    readonly property bool calendarShown: !systemTrayState.activeApplet
        && systemTrayState.page === "calendar"
    // The month beside the days, unless the calendar was made smaller.
    readonly property bool calendarWide: calendarShown && !Plasmoid.configuration.calendarCompact
    // The Z13's Performance page, opened from Control Center's profile entry.
    readonly property bool performanceShown: !systemTrayState.activeApplet
        && systemTrayState.page === "performance"
    // Control Center's session actions. Shut down always shows; the rest
    // follow their switches, and Sleep also needs a machine that can sleep.
    readonly property var sessionActionInfo: ({
        "sleep": { "id": "sleep", "glyph": "moon", "text": i18n("Sleep") },
        "lock": { "id": "lock", "glyph": "lock", "text": i18n("Lock") },
        "restart": { "id": "restart", "glyph": "rotate-cw", "text": i18n("Restart") },
        "logout": { "id": "logout", "glyph": "log-out", "text": i18n("Log out") },
        "switchUser": { "id": "switchUser", "glyph": "users", "text": i18n("Switch user") },
        "shutdown": { "id": "shutdown", "glyph": "power", "text": i18n("Shut down") }
    })
    readonly property var sessionOrder: ["sleep", "lock", "restart", "logout", "switchUser", "shutdown"]
    readonly property int sessionSpacing: 4
    readonly property int sessionPillWidth: 42
    readonly property int sessionMoreWidth: 30
    function sessionShown(id) {
        const config = Plasmoid.configuration;
        switch (id) {
        case "sleep": return config.showSleep && Plasmoid.session.canSleep();
        case "lock": return config.showLock;
        case "restart": return config.showRestart;
        case "logout": return config.showLogout;
        case "switchUser": return config.showSwitchUser;
        case "shutdown": return true;
        }
        return false;
    }
    function sessionText(id) {
        return sessionActionInfo[id].text;
    }
    // What fits beside the title, at its full width.
    TextMetrics {
        id: titleMetrics
        font: pageHeading.font
        text: i18n("Control Center")
    }
    // Taken from Control Center's fixed width, not the header's live one:
    // the row is the header's own content, and a header whose content
    // followed its width would change while it was being laid out.
    readonly property real sessionRoom: pageWidth - headerSafety - pageInset
        - titleMetrics.advanceWidth - Kirigami.Units.largeSpacing - heading.spacing
    // The row and the menu, as ids: the row in the order chosen, Shut down
    // last when it was not placed, and never more than sessionRowCap.
    // Whatever the row has no room for moves to the front of the menu, from
    // the row's end, never Shut down, so the menu keeps the chosen order;
    // shown actions never placed follow in the fixed order.
    readonly property var sessionLayout: {
        const placed = (Plasmoid.configuration.sessionRow || []).filter(
            (id, index, list) => sessionActionInfo[id] && list.indexOf(id) === index && sessionShown(id));
        if (placed.indexOf("shutdown") < 0) placed.push("shutdown");
        let menu = sessionOrder.filter(id => sessionShown(id) && placed.indexOf(id) < 0);
        const fits = (count, withMore) => count * sessionPillWidth + (count - 1) * sessionSpacing
            + (withMore ? sessionSpacing + sessionMoreWidth : 0) <= sessionRoom;
        const cap = Math.max(1, Plasmoid.configuration.sessionRowCap);
        while (placed.length > 1 && (placed.length > cap || !fits(placed.length, menu.length > 0))) {
            let last = placed.length - 1;
            if (placed[last] === "shutdown") --last;
            menu.unshift(placed.splice(last, 1)[0]);
        }
        return { "row": placed, "menu": menu };
    }
    // The row as text, so the pills are rebuilt only when the row changes.
    readonly property string sessionRowIds: sessionLayout.row.join(" ")
    function inSessionMenu(id) {
        return sessionLayout.menu.indexOf(id) >= 0;
    }
    // How many of the menu's shown lines stand above this one, in the
    // menu's fixed order.
    function sessionMenuLine(id) {
        const order = ["sleep", "lock", "restart", "logout", "switchUser"];
        return order.slice(0, order.indexOf(id)).filter(other => inSessionMenu(other)).length;
    }

    readonly property real pageWidth: Kirigami.Units.gridUnit * 24
    readonly property real desiredWidth: calendarShown
        ? calendarPage.implicitWidth + contentSafety * 2
        : pageWidth
            + (systemTrayState.activeApplet ? nativePagePadding * 2 : 0)
            + contentSafety * 2
    // Room under the header for the More menu, so it always opens straight
    // under the power row: a short Control Center, on a computer with no
    // battery or brightness, would otherwise push it up over the row. The
    // items, the padding, the gap above and 8 px of window below.
    readonly property real sessionMenuRoom: sessionLayout.menu.length > 0
        ? sessionLayout.menu.length * 36 + 2 * 6 + 4 + 8 : 0
    readonly property real desiredHeight: {
        if (systemTrayState.activeApplet) {
            return Kirigami.Units.gridUnit * 22 + nativePagePadding * 2
                + contentSafety * 2 + headerSafety;
        }
        const pageHeight = systemTrayState.page === "control" ? Math.max(controlPage.implicitHeight, sessionMenuRoom)
            : systemTrayState.page === "notifications" ? notificationPage.implicitHeight
            : systemTrayState.page === "calendar" ? calendarPage.implicitHeight
            : systemTrayState.page === "performance" ? performancePage.implicitHeight
            : organizedPage.implicitHeight;
        return pageHeight + heading.implicitHeight + headingBackground.bottomPadding
            + contentSafety * 2 + headerSafety;
    }
    implicitWidth: desiredWidth
    implicitHeight: desiredHeight
    Layout.minimumWidth: desiredWidth
    Layout.preferredWidth: desiredWidth
    Layout.maximumWidth: desiredWidth
    Layout.minimumHeight: desiredHeight
    Layout.preferredHeight: desiredHeight
    Layout.maximumHeight: desiredHeight

    property real presentationOffset: 24
    property real presentationOpacity: 0
    // The page comes out of the panel: up from one along the bottom, down
    // from one along the top.
    readonly property bool belowPanel: Plasmoid.location === PlasmaCore.Types.TopEdge
    opacity: presentationOpacity
    scale: 0.985 + (1 - Math.min(1, presentationOffset / 24)) * 0.015
    transformOrigin: belowPanel ? Item.Top : Item.Bottom
    transform: Translate { y: popup.belowPanel ? -popup.presentationOffset : popup.presentationOffset }

    property alias hiddenLayout: compatibilityLayout
    property alias plasmoidContainer: container

    function playEntrance() {
        entranceMotion.stop();
        if (Kirigami.Units.longDuration <= 0) {
            presentationOffset = 0;
            presentationOpacity = 1;
            return;
        }
        presentationOffset = 24;
        presentationOpacity = 0;
        entranceMotion.restart();
    }

    Component.onCompleted: {
        if (systemTrayState.expanded) Qt.callLater(playEntrance);
    }

    // The performance preset can change outside Temperance, so read it each
    // time Control Center or the Performance page comes into view rather than
    // polling for it.
    function refreshControlCenter() {
        if (systemTrayState.expanded
                && (systemTrayState.page === "control" || systemTrayState.page === "performance"))
            Plasmoid.performance.refresh();
        if (popup.performanceShown && systemTrayState.expanded) performancePage.open();
    }

    Connections {
        target: systemTrayState
        function onExpandedChanged() {
            if (!systemTrayState.expanded) {
                sessionMenu.close();
                controlPage.closeMenus();
            }
            if (systemTrayState.expanded) Qt.callLater(popup.playEntrance);
            if (systemTrayState.expanded && systemTrayState.page === "calendar") calendarPage.reset();
            if (systemTrayState.expanded && systemTrayState.page === "notifications")
                Qt.callLater(notificationPage.openArrivalGroups);
            popup.refreshControlCenter();
        }
        function onPageChanged() {
            sessionMenu.close();
            controlPage.closeMenus();
            if (systemTrayState.expanded && systemTrayState.page === "calendar") calendarPage.reset();
            popup.refreshControlCenter();
        }
    }

    ParallelAnimation {
        id: entranceMotion
        SpringAnimation {
            target: popup
            property: "presentationOffset"
            to: 0
            spring: 4.2
            damping: 0.48
            epsilon: 0.08
        }
        NumberAnimation {
            target: popup
            property: "presentationOpacity"
            from: 0
            to: 1
            duration: Kirigami.Units.longDuration
            easing.type: Easing.OutCubic
        }
    }

    Rectangle {
        anchors.fill: parent
        color: tone.surface
        // Shuffle's note corner: it floats above everything and closes.
        radius: 12
        border.width: 1
        border.color: tone.line
        z: -10000
    }

    function pageTitle() {
        if (systemTrayState.activeApplet) return systemTrayState.activeApplet.plasmoid.title;
        if (systemTrayState.page === "tray") return i18n("System Tray");
        if (systemTrayState.page === "notifications") return i18n("Notifications & Events");
        if (systemTrayState.page === "calendar") return calendarPage.title;
        if (systemTrayState.page === "performance") return i18n("Performance");
        return i18n("Control Center");
    }

    component HeaderToolTip: PlasmaComponents.ToolTip {
        // Header controls sit at the window edge: keep labels inside the surface.
        readonly property real anchorX: parent ? parent.mapToItem(popup, 0, 0).x : 0
        y: parent ? parent.height + 4 : 0
        x: parent ? Math.max(10 - anchorX,
            Math.min((parent.width - implicitWidth) / 2,
                popup.width - 10 - anchorX - implicitWidth)) : 0
    }

    // Plasma's buttons stop hearing the pointer in tablet mode, though a mouse
    // or a trackpad may still be in use, so the header's own buttons watch for
    // one themselves. A finger is left out: a tap would leave a hover behind.
    component PointerHover: HoverHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
    }

    // The calendar's month arrows: no boundary at rest, since the chevron is
    // the whole affordance, and the header family's 30 px height and radius.
    component CalendarArrow: PlasmaComponents.ToolButton {
        id: arrow
        required property string glyph
        Layout.preferredWidth: 30
        Layout.preferredHeight: 30
        padding: 6
        display: PlasmaComponents.AbstractButton.IconOnly
        Accessible.name: text
        contentItem: SuiteIcon {
            glyph: arrow.glyph
            implicitWidth: 18
            implicitHeight: 18
        }
        background: Rectangle {
            radius: height / 2
            color: arrow.down ? tone.wash(0.18)
                : arrowHover.hovered ? tone.wash(0.12) : "transparent"
            border.width: arrow.visualFocus ? 1 : 0
            border.color: tone.text
            Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }
        PointerHover { id: arrowHover }
        HeaderToolTip { text: arrow.text }
    }

    // The header's button: a grey pill as large as its 42 x 30 touch, with a
    // 14 px glyph and no outline, lighter under the pointer, lighter again
    // pressed or on. Every header control but the calendar's takes this grey.
    component HeaderPill: PlasmaComponents.ToolButton {
        id: powerPill
        required property string glyph
        objectName: "temperance-header-" + glyph
        Layout.preferredWidth: 42
        Layout.minimumWidth: 42
        Layout.maximumWidth: 42
        Layout.preferredHeight: 30
        Layout.minimumHeight: 30
        Layout.maximumHeight: 30
        leftPadding: 12
        rightPadding: 12
        topPadding: 6
        bottomPadding: 6
        Accessible.name: text
        contentItem: SuiteIcon {
            glyph: powerPill.glyph
            // ToolButton expands its contentItem to the available 18 px box.
            // Inset the rendered image so the visible glyph is truly 14 px.
            glyphInset: 2
            implicitWidth: 18
            implicitHeight: 18
        }
        background: Rectangle {
            radius: height / 2
            color: powerPill.down || powerPill.checked ? tone.controlPressed
                : pillHover.hovered ? tone.controlHover : tone.control
            border.width: powerPill.visualFocus ? 1 : 0
            border.color: tone.text
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        PointerHover { id: pillHover }
        HeaderToolTip { text: powerPill.text }
    }

    // The header's grey as a 30 px circle, for what moves around the header
    // rather than acting: back, and the session menu.
    component HeaderCircle: PlasmaComponents.ToolButton {
        id: headerCircle
        required property string glyph
        // Held lit while what it opened is open.
        property bool held: false
        Layout.preferredWidth: 30
        Layout.preferredHeight: 30
        Layout.maximumWidth: 30
        Layout.maximumHeight: 30
        padding: 6
        display: PlasmaComponents.AbstractButton.IconOnly
        Accessible.name: text
        contentItem: SuiteIcon {
            glyph: headerCircle.glyph
            glyphInset: 1
            implicitWidth: 18
            implicitHeight: 18
        }
        background: Rectangle {
            radius: height / 2
            color: headerCircle.down || headerCircle.held ? tone.controlPressed
                : circleHover.hovered ? tone.controlHover : tone.control
            border.width: headerCircle.visualFocus ? 1 : 0
            border.color: tone.text
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        PointerHover { id: circleHover }
        HeaderToolTip { text: headerCircle.text }
    }

    // A line of the session menu; hidden, it takes no room. Lit under the
    // pointer or with keyboard focus; chosen by click, tap, Enter or Space.
    // Each line is placed by its own rule rather than by a Column, which
    // places its lines only before the next frame: opened and tapped
    // before then, every line stood at the top, the menu measured no
    // height, and the tap went through to the brightness slider under it.
    component SessionMenuItem: QQC2.AbstractButton {
        id: sessionOption
        required property string actionId
        objectName: "temperance-session-menu-" + actionId
        visible: popup.inSessionMenu(actionId)
        y: popup.sessionMenuLine(actionId) * 36
        text: popup.sessionText(actionId)
        Accessible.role: Accessible.MenuItem
        Accessible.name: text
        implicitWidth: 150 - 2 * 6
        implicitHeight: visible ? 36 : 0
        focusPolicy: Qt.StrongFocus
        // Lit by a pointer moving over it since the menu opened, not by one
        // left over from before, and by focus only when it came from the
        // keyboard: opened by a click or tap, no line is lit yet.
        property bool pointedAt: false
        readonly property bool highlighted: pointedAt || visualFocus
        contentItem: PlasmaComponents.Label {
            text: sessionOption.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: height / 2
            color: sessionOption.highlighted ? tone.wash(0.12) : "transparent"
        }
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        onClicked: sessionMenu.choose(actionId)
        PointerHover {
            id: optionHover
            onHoveredChanged: sessionOption.pointedAt = hovered
            onPointChanged: if (hovered) sessionOption.pointedAt = true
        }
    }

    PlasmaExtras.PlasmoidHeading {
        id: headingBackground
        opacity: 0
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: heading.height + bottomPadding + container.headingHeight
        Behavior on height {
            NumberAnimation { duration: Kirigami.Units.shortDuration / 2; easing.type: Easing.InOutQuad }
        }
    }

    ColumnLayout {
        id: pageColumn
        anchors.fill: parent
        anchors.margins: popup.contentSafety
        spacing: headingBackground.bottomPadding

        // The header is laid out on its own rather than as a row inside the
        // page column. Most of what it shows changes while the popup is
        // closed, as a tap chooses the page before the popup opens, and a
        // row nested in another layout that changes as it is placed can be
        // left unplaced until its own size changes: buttons drawn over the
        // title, Do not disturb at no width.
        Item {
            id: headerBox
            // Above the page, so the More menu it holds draws over the pills.
            z: 1
            Layout.fillWidth: true
            Layout.leftMargin: popup.headerSafety
            // On the calendar the arrows end on the grid's 16 px margin line;
            // on the wide one the header covers the month alone.
            Layout.rightMargin: popup.calendarWide ? pageColumn.width - calendarPage.monthRight : popup.pageInset
            Layout.topMargin: popup.headerSafety
            implicitHeight: heading.implicitHeight

            RowLayout {
                id: heading
                anchors.fill: parent

                // A page an entry opens, Networks or Performance say, goes back
                // to the page it was opened from.
                HeaderCircle {
                    objectName: "temperance-header-back"
                    visible: systemTrayState.activeApplet !== null || popup.performanceShown
                    glyph: "chevron-left"
                    text: i18n("Back")
                    onClicked: {
                        if (systemTrayState.activeApplet) systemTrayState.setActiveApplet(null);
                        else systemTrayState.page = "control";
                    }
                }

                Kirigami.Heading {
                    id: pageHeading
                    objectName: "temperance-page-heading"
                    Layout.fillWidth: true
                    leftPadding: Kirigami.Units.largeSpacing
                    level: 1
                    text: popup.pageTitle()
                    maximumLineCount: 1
                    elide: Text.ElideRight
                }

                RowLayout {
                    id: calendarNavigation
                    visible: popup.calendarShown
                    spacing: 8

                    PlasmaComponents.ToolButton {
                        id: calendarToday
                        visible: !calendarPage.showingCurrentMonth
                        Layout.preferredHeight: 30
                        leftPadding: 12
                        rightPadding: 12
                        text: i18nc("@action:button go to the current month", "Today")
                        contentItem: PlasmaComponents.Label {
                            text: calendarToday.text
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: tone.text
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            radius: height / 2
                            color: calendarToday.down ? tone.wash(0.18)
                                : todayHover.hovered ? tone.wash(0.12) : "transparent"
                            border.width: 1
                            border.color: calendarToday.visualFocus ? tone.text : tone.divider
                            Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                        onClicked: calendarPage.reset()
                        PointerHover { id: todayHover }
                    }

                    RowLayout {
                        spacing: 4
                        CalendarArrow {
                            glyph: "chevron-left"
                            text: i18n("Previous month")
                            onClicked: calendarPage.showMonth(-1)
                        }
                        CalendarArrow {
                            glyph: "chevron-right"
                            text: i18n("Next month")
                            onClicked: calendarPage.showMonth(1)
                        }
                        CalendarArrow {
                            objectName: "temperance-calendar-larger"
                            visible: !popup.calendarWide
                            glyph: "shuffle-expand"
                            text: i18n("Larger calendar")
                            onClicked: Plasmoid.configuration.calendarCompact = false
                        }
                    }
                }

                RowLayout {
                    id: sessionActions
                    // Over the rest of the header, for the More menu it holds.
                    z: 1
                    visible: systemTrayState.page === "control" && !systemTrayState.activeApplet
                    spacing: popup.sessionSpacing
                    // The actions placed in the row stand here, as many as fit
                    // beside the title; every other shown one waits behind the
                    // ellipsis. Shut down always stands in the row.
                    Repeater {
                        model: popup.sessionRowIds.split(" ")
                        delegate: HeaderPill {
                            required property string modelData
                            glyph: popup.sessionActionInfo[modelData].glyph
                            text: popup.sessionText(modelData)
                            onClicked: controlPage.requestSessionAction(modelData)
                        }
                    }
                    HeaderCircle {
                        id: sessionMore
                        objectName: "temperance-session-more"
                        visible: popup.sessionLayout.menu.length > 0
                        glyph: "ellipsis-vertical"
                        icon.source: "qrc:/qt/qml/plasma/applet/co/goodinput/temperance/ellipsis-vertical.svg"
                        held: sessionMenu.visible
                        text: i18n("More session options")
                        onClicked: sessionMenu.visible ? sessionMenu.close() : sessionMenu.open()
                        onVisibleChanged: if (!visible) sessionMenu.close()
                    }
                    onVisibleChanged: if (!visible) sessionMenu.close()
                }

                HeaderPill {
                    visible: systemTrayState.page === "tray" && !systemTrayState.activeApplet
                    glyph: "settings"
                    icon.source: "qrc:/qt/qml/plasma/applet/co/goodinput/temperance/settings.svg"
                    text: i18n("Open system settings")
                    onClicked: {
                        systemTrayState.expanded = false;
                        KCM.KCMLauncher.openSystemSettings("kcm_landingpage");
                    }
                }

                HeaderPill {
                    visible: systemTrayState.page === "tray" && !systemTrayState.activeApplet
                    glyph: "sliders-horizontal"
                    text: i18n("Configure system tray icons")
                    onClicked: Plasmoid.internalAction("configure").trigger()
                }

                PlasmaComponents.ToolButton {
                    id: addBluetoothDevice
                    objectName: "addBluetoothDevice"
                    visible: systemTrayState.activeApplet
                        && systemTrayState.activeApplet.Plasmoid.pluginName === "org.kde.plasma.bluetooth"
                    text: i18n("Add new device")
                    icon.source: "qrc:/qt/qml/plasma/applet/co/goodinput/temperance/plus.svg"
                    icon.color: tone.text
                    contentItem: Row {
                        spacing: 6
                        SuiteIcon {
                            glyph: "plus"
                            width: 18; height: 18
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        PlasmaComponents.Label {
                            text: addBluetoothDevice.text
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    Layout.minimumHeight: 44
                    leftPadding: 12
                    rightPadding: 12
                    background: Item {
                        Rectangle {
                            objectName: "bluetoothPairingPill"
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 30
                            radius: height / 2
                            color: addBluetoothDevice.down ? tone.controlPressed
                                : addBluetoothHover.hovered ? tone.controlHover : tone.control
                            border.width: addBluetoothDevice.visualFocus ? 1 : 0
                            border.color: tone.text
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }
                    }
                    onClicked: {
                        Plasmoid.launchApplication("org.kde.bluedevilwizard");
                        systemTrayState.expanded = false;
                    }
                    PointerHover { id: addBluetoothHover }
                    HeaderToolTip { text: parent.text }
                }

                HeaderPill {
                    readonly property bool isWeather: systemTrayState.activeApplet
                        && systemTrayState.activeApplet.Plasmoid.pluginName === "org.kde.plasma.weather"
                    visible: isWeather && String(Plasmoid.configuration.weatherApplication || "").length > 0
                    glyph: "cloud-sun"
                    text: i18n("Open weather")
                    onClicked: {
                        systemTrayState.expanded = false;
                        Plasmoid.launchApplication(Plasmoid.configuration.weatherApplication);
                    }
                }

                // One pill that names itself: grey while off, filled with the
                // accent and the bell struck through while on.
                Rectangle {
                    id: doNotDisturbPill
                    objectName: "temperance-do-not-disturb"
                    visible: systemTrayState.page === "notifications" && !systemTrayState.activeApplet
                    readonly property bool checked: NotificationManager.Server.inhibited
                    readonly property color ink: checked
                        ? ((root.accentColor.r * 0.299 + root.accentColor.g * 0.587 + root.accentColor.b * 0.114) > 0.58
                            ? "#102729" : "#FFFFFF")
                        : tone.text
                    function toggle() { root.setDoNotDisturb(!NotificationManager.Server.inhibited) }
                    Layout.preferredWidth: doNotDisturbContent.implicitWidth + 22
                    Layout.minimumWidth: Layout.preferredWidth
                    Layout.maximumWidth: Layout.preferredWidth
                    Layout.preferredHeight: 30
                    Layout.maximumHeight: 30
                    radius: height / 2
                    clip: true
                    color: checked
                        ? (dndTap.pressed || dndHover.hovered ? Qt.lighter(root.accentColor, 1.12) : root.accentColor)
                        : dndTap.pressed ? tone.controlPressed : dndHover.hovered ? tone.controlHover : tone.control
                    border.width: activeFocus ? 1 : 0
                    border.color: tone.text
                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: i18n("Do not disturb")
                    Accessible.checkable: true
                    Accessible.checked: checked
                    Accessible.onPressAction: toggle()
                    Accessible.onToggleAction: toggle()
                    Keys.onReturnPressed: toggle()
                    Keys.onEnterPressed: toggle()
                    Keys.onSpacePressed: toggle()

                    Row {
                        id: doNotDisturbContent
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        BellGlyph {
                            width: 16
                            height: 16
                            anchors.verticalCenter: parent.verticalCenter
                            glyphColor: doNotDisturbPill.ink
                            slashed: doNotDisturbPill.checked
                            strokeWidth: 1.55
                        }
                        PlasmaComponents.Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: i18n("Do not disturb")
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: doNotDisturbPill.ink
                        }
                    }

                    PointerHover { id: dndHover }
                    TapHandler {
                        id: dndTap
                        onTapped: doNotDisturbPill.toggle()
                    }
                }

                HeaderPill {
                    visible: Plasmoid.configuration.showPinButton
                    checkable: true
                    checked: Plasmoid.configuration.pin
                    onToggled: Plasmoid.configuration.pin = checked
                    glyph: "pin"
                    text: i18n("Keep open")
                }
            }
        }

        ControlCenterPage {
            id: controlPage
            objectName: "temperance-control-page"
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !systemTrayState.activeApplet && systemTrayState.page === "control"
            activateAppletById: itemId => root.activateAppletById(itemId)
            controlCenterModel: root.controlCenterModel
            performancePresets: Plasmoid.performance.presets
            activePerformancePreset: Plasmoid.performance.activePreset
            openPerformancePage: () => { systemTrayState.page = "performance"; }
            accentColor: root.accentColor
            outputName: root.outputName
            outputModel: root.outputModel
        }

        PerformancePage {
            id: performancePage
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: popup.performanceShown
            accentColor: root.accentColor
            maximumHeight: popup.notificationPageHeightLimit
        }

        OrganizedTrayPage {
            id: organizedPage
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !systemTrayState.activeApplet && systemTrayState.page === "tray"
        }

        CalendarPage {
            id: calendarPage
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: popup.calendarShown
            wide: popup.calendarWide
            headerReach: y - headerBox.y
            onResizeAsked: Plasmoid.configuration.calendarCompact = true
            today: systemClock.dateTime
            accentColor: root.accentColor
            feeds: Plasmoid.calendarFeeds
            formatTime: value => statusClock.timeString(value)
        }

        NotificationHistoryPage {
            id: notificationPage
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !systemTrayState.activeApplet && systemTrayState.page === "notifications"
            notificationModel: root.notificationHistoryModel
            maximumHeight: popup.notificationPageHeightLimit
            launchApplication: desktopEntry => Plasmoid.launchApplication(desktopEntry)
            demoNotificationVisible: root.demoNotificationVisible
            clearHistory: () => root.clearNotificationHistory()
            resolveApplicationIcon: (applicationName, desktopEntry, fallbackIcon) =>
                Plasmoid.resolveApplicationIcon(applicationName, desktopEntry, fallbackIcon)
            events: root.todayEvents
            dismissEvent: key => root.dismissEvent(key)
            // The owner is read only when the service is not Temperance's,
            // since asking for it starts watching the other program.
            serviceAvailable: NotificationManager.Server.valid
            serviceOwner: {
                if (NotificationManager.Server.valid) return "";
                const owner = NotificationManager.Server.currentOwner;
                return owner && owner.name ? [owner.vendor, owner.name].filter(part => !!part).join(" ") : "";
            }
            formatTime: value => statusClock.timeString(value)
            focusArrivals: root.focusArrivals
            cameDuringFocus: (model, modelIndex) => root.cameDuringFocus(model, modelIndex)
            Connections {
                target: root
                function onFocusArrivalsShown() { Qt.callLater(notificationPage.showArrivals) }
            }
        }

        PlasmoidPopupsContainer {
            id: container
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: systemTrayState.activeApplet !== null
            Layout.topMargin: mergeHeadings ? 0 : dialog.topPadding
            Layout.leftMargin: popup.nativePagePadding
            Layout.rightMargin: popup.nativePagePadding
            Layout.bottomMargin: popup.nativePagePadding
        }

        // Inherited item delegates use this cursor for hover bookkeeping. The
        // categorized page owns the actual visible layout.
        Item {
            id: compatibilityLayout
            property int currentIndex: -1
            visible: false
            Layout.preferredHeight: 0
            Layout.preferredWidth: 0
        }
    }

    // Where the More button stands in the window, for its menu.
    readonly property real sessionMoreX: sessionMore.x + sessionActions.x + heading.x + headerBox.x + pageColumn.x
    readonly property real sessionMoreY: sessionMore.y + sessionActions.y + heading.y + headerBox.y + pageColumn.y

    // Any press outside the More menu closes it and goes no further.
    MouseArea {
        objectName: "temperance-session-menu-outside"
        visible: sessionMenu.visible
        z: 100
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: mouse => {
            mouse.accepted = true;
            sessionMenu.close();
        }
        onWheel: wheel => { wheel.accepted = true; }
    }
    // The More menu stands 4 px under its button, right edges flush, and
    // moves only with it. It is not a popup, which places itself and could
    // open lower while Control Center was still opening or measuring. It
    // is drawn here, over the whole window, rather than inside the button:
    // newer Qt sends a press only to what stands within its holder's
    // bounds, and held in the header, the menu's lines stood below it, so
    // taps went through to the brightness slider.
    FocusScope {
        id: sessionMenu
        objectName: "temperance-session-menu"
        visible: false
        z: 101
        x: popup.sessionMoreX + sessionMore.width - width
        y: popup.sessionMoreY + sessionMore.height + 4
        width: 150
        height: sessionMenuItems.height + 2 * 6
        Accessible.role: Accessible.PopupMenu
        function shownItems() {
            const shown = [];
            for (let i = 0; i < sessionMenuItems.children.length; ++i)
                if (sessionMenuItems.children[i].visible) shown.push(sessionMenuItems.children[i]);
            return shown;
        }
        function open() {
            for (let i = 0; i < sessionMenuItems.children.length; ++i)
                sessionMenuItems.children[i].pointedAt = false;
            visible = true;
            const shown = shownItems();
            // Opened from the keyboard, the first line shows its focus.
            const reason = sessionMore.visualFocus ? Qt.TabFocusReason : Qt.PopupFocusReason;
            if (shown.length > 0) shown[0].forceActiveFocus(reason);
            else forceActiveFocus(reason);
        }
        function close() {
            if (!visible) return;
            const hadFocus = activeFocus;
            visible = false;
            if (hadFocus && sessionMore.visible) sessionMore.forceActiveFocus(Qt.PopupFocusReason);
        }
        // Closes before acting: an action that hides
        // Control Center or covers the screen must not
        // leave the menu open behind it.
        function choose(id) {
            close();
            controlPage.requestSessionAction(id);
        }
        function step(delta) {
            const shown = shownItems();
            if (shown.length === 0) return;
            let at = -1;
            for (let i = 0; i < shown.length; ++i)
                if (shown[i].activeFocus) at = i;
            shown[(at + delta + shown.length) % shown.length].forceActiveFocus(Qt.TabFocusReason);
        }
        Keys.onEscapePressed: close()
        Keys.onUpPressed: step(-1)
        Keys.onDownPressed: step(1)
        Keys.onTabPressed: step(1)
        Keys.onBacktabPressed: step(-1)
        Rectangle {
            anchors.fill: parent
            color: tone.surface
            radius: 12
            border.width: 1
            border.color: tone.divider
        }
        // Presses on the menu's own padding stay with it.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: wheel => { wheel.accepted = true; }
        }
        Item {
            id: sessionMenuItems
            x: 6
            y: 6
            width: sessionMenu.width - 2 * 6
            height: popup.sessionLayout.menu.length * 36
            SessionMenuItem { actionId: "sleep" }
            SessionMenuItem { actionId: "lock" }
            SessionMenuItem { actionId: "restart" }
            SessionMenuItem { actionId: "logout" }
            SessionMenuItem { actionId: "switchUser" }
        }
    }

    PlasmaExtras.PlasmoidHeading {
        position: PlasmaComponents.ToolBar.Footer
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        visible: container.appletHasFooter
        height: container.footerHeight
        z: -9999
        opacity: 0
    }
}
