cmake_minimum_required(VERSION 3.24)

project(temperance VERSION 1.1.0 LANGUAGES CXX)

set(QT_MIN_VERSION "6.9.0")
set(KF6_MIN_VERSION "6.20.0")

find_package(ECM ${KF6_MIN_VERSION} REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

include(KDEInstallDirs6)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
include(ECMQtDeclareLoggingCategory)

find_package(Qt6 ${QT_MIN_VERSION} REQUIRED COMPONENTS Concurrent Core DBus Gui GuiPrivate Network Quick Widgets)
find_package(KF6 ${KF6_MIN_VERSION} REQUIRED COMPONENTS
    CalendarCore Config CoreAddons IconThemes I18n ItemModels JobWidgets KIO
    Service StatusNotifierItem WindowSystem XmlGui
)
find_package(Plasma REQUIRED)
find_package(PlasmaQuick REQUIRED)
find_package(LibNotificationManager REQUIRED)
find_package(LibKWorkspace REQUIRED)
find_package(KF6PulseAudioQt REQUIRED)
find_package(KF6Screen REQUIRED)

# Every object depends on the Plasma and Qt it was compiled against. A package
# update keeps its headers' old timestamps, so an existing build directory
# would link stale objects against the new libraries; naming the versions on
# every compile line makes a change of either rebuild everything.
add_compile_definitions(
    TEMPERANCE_BUILD_STACK="plasma-${Plasma_VERSION}-workspace-${LibNotificationManager_VERSION}-qt-${Qt6_VERSION}")

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# This first target is explicitly KDE Wayland-only. Keeping the switch local
# makes the inherited tray code build without depending on workspace internals.
configure_file(config-X11.h.in config-X11.h)

set(libdbusmenu_SRCS
    libdbusmenuqt/dbusmenuimporter.cpp
    libdbusmenuqt/dbusmenushortcut_p.cpp
    libdbusmenuqt/dbusmenutypes_p.cpp
    libdbusmenuqt/utils.cpp
)

ecm_qt_declare_logging_category(libdbusmenu_SRCS
    HEADER libdbusmenuqt/debug.h
    IDENTIFIER DBUSMENUQT
    CATEGORY_NAME co.goodinput.temperance.dbusmenu
    DEFAULT_SEVERITY Info
)

set_source_files_properties(libdbusmenuqt/com.canonical.dbusmenu.xml PROPERTIES
    NO_NAMESPACE true
    INCLUDE "dbusmenutypes_p.h"
    CLASSNAME DBusMenuInterface
)
qt_add_dbus_interface(libdbusmenu_SRCS
    libdbusmenuqt/com.canonical.dbusmenu.xml dbusmenu_interface)

add_library(temperance_dbusmenu STATIC ${libdbusmenu_SRCS})
set_property(TARGET temperance_dbusmenu PROPERTY POSITION_INDEPENDENT_CODE ON)
target_include_directories(temperance_dbusmenu PUBLIC
    libdbusmenuqt ${CMAKE_CURRENT_BINARY_DIR} ${CMAKE_CURRENT_BINARY_DIR}/libdbusmenuqt)
target_link_libraries(temperance_dbusmenu PRIVATE Qt6::DBus Qt6::Widgets)

set(statusarea_SRCS
    src/dbusserviceobserver.cpp
    src/plasmoidregistry.cpp
    src/statusnotifieritemhost.cpp
    src/statusnotifieritemsource.cpp
    src/systemtraysettings.cpp
    src/systemtraytypes.cpp
    src/systemtraymodel.cpp
    src/sortedsystemtraymodel.cpp
)

qt_add_dbus_interface(statusarea_SRCS
    ${KSTATUSNOTIFIERITEM_DBUS_INTERFACES_DIR}/kf6_org.kde.StatusNotifierWatcher.xml
    statusnotifierwatcher_interface)
qt_add_dbus_interface(statusarea_SRCS
    ${CMAKE_CURRENT_SOURCE_DIR}/dbus/org.freedesktop.DBus.Properties.xml
    dbusproperties)

set(statusnotifieritem_xml
    ${KSTATUSNOTIFIERITEM_DBUS_INTERFACES_DIR}/kf6_org.kde.StatusNotifierItem.xml)
set_source_files_properties(${statusnotifieritem_xml} PROPERTIES
    NO_NAMESPACE false
    INCLUDE "systemtraytypes.h"
    CLASSNAME OrgKdeStatusNotifierItem
)
qt_add_dbus_interface(statusarea_SRCS ${statusnotifieritem_xml} statusnotifieritem_interface)

ecm_qt_declare_logging_category(statusarea_SRCS
    HEADER src/debug.h
    IDENTIFIER SYSTEM_TRAY
    CATEGORY_NAME co.goodinput.temperance
    DEFAULT_SEVERITY Info
)

add_library(temperance_core STATIC ${statusarea_SRCS})
set_property(TARGET temperance_core PROPERTY POSITION_INDEPENDENT_CODE ON)
target_include_directories(temperance_core PUBLIC
    src libdbusmenuqt ${CMAKE_CURRENT_BINARY_DIR} ${CMAKE_CURRENT_BINARY_DIR}/src)
target_link_libraries(temperance_core PUBLIC
    Qt6::DBus Qt6::Gui Qt6::GuiPrivate Qt6::Quick
    KF6::ConfigCore KF6::IconThemes KF6::I18n KF6::ItemModels
    KF6::JobWidgets KF6::KIOGui KF6::Service KF6::WindowSystem KF6::XmlGui
    Plasma::Plasma Plasma::PlasmaQuick temperance_dbusmenu
)

plasma_add_applet(co.goodinput.temperance
    CPP_SOURCES src/systemtray.cpp src/audiostatus.cpp src/calendarfeeds.cpp src/clockextent.cpp
        src/performancecontroller.cpp src/screenrefresh.cpp src/sessionactions.cpp src/keepawake.cpp src/corefocus.cpp
        src/sharingquiet.cpp src/timedquiet.h
    QML_SOURCES
        qml/AbstractItem.qml
        qml/BackgroundAppItem.qml
        qml/BellGlyph.qml
        qml/BoltGlyph.qml
        qml/CalendarPage.qml
        qml/CompactApplet.qml
        qml/ConfigAppearance.qml
        qml/ConfigCalendar.qml
        qml/ConfigGeneral.qml
        qml/ControlCenterPage.qml
        qml/CurrentItemHighLight.qml
        qml/EthernetGlyph.qml
        qml/ExpandedRepresentation.qml
        qml/ExpanderArrow.qml
        qml/HiddenItemsView.qml
        qml/LevelReading.qml
        qml/ItemLoader.qml
        qml/NotificationHistoryPage.qml
        qml/OrganizedTrayPage.qml
        qml/PanelPopupAnchor.qml
        qml/PerformancePage.qml
        qml/PlasmoidItem.qml
        qml/PlasmoidPopupsContainer.qml
        qml/PulseAnimation.qml
        qml/StatusColors.qml
        qml/StatusMagnifier.qml
        qml/StatusClock.qml
        qml/StatusNotifierItem.qml
        qml/SuiteIcon.qml
        qml/SystemTrayState.qml
        qml/TodayEvents.qml
        qml/TrayGlyph.qml
        qml/WeatherReading.qml
        qml/config.qml
        qml/main.qml
        qml/NotificationRail.qml
        qml/AlertBanners.qml
        qml/StatusIconButton.qml
        qml/StatusFace.qml
        qml/StatusGlyphs.js
        qml/DisplayChoice.js
    RESOURCES
        main.xml
        assets/icons/lucide/ellipsis-vertical.svg
        assets/icons/lucide/settings.svg
        assets/icons/lucide/plus.svg
        assets/icons/lucide/pin.svg
        assets/icons/lucide/trash-2.svg
        assets/icons/lucide/chevron-up.svg
        assets/icons/lucide/chevron-down.svg
        assets/icons/lucide/chevron-left.svg
        assets/icons/lucide/chevron-right.svg
        assets/icons/lucide/lock.svg
        assets/icons/lucide/log-out.svg
        assets/icons/lucide/rotate-cw.svg
        assets/icons/lucide/power.svg
        assets/icons/lucide/moon.svg
        assets/icons/lucide/users.svg
        assets/icons/lucide/sliders-horizontal.svg
        assets/icons/lucide/sun.svg
        assets/icons/lucide/volume-2.svg
        assets/icons/lucide/volume-x.svg
        assets/icons/lucide/keyboard.svg
        assets/icons/lucide/mic.svg
        assets/icons/lucide/mic-off.svg
        assets/icons/lucide/cloud-sun.svg
        assets/icons/lucide/gauge.svg
        assets/icons/lucide/coffee.svg
        # The suite's own window set: a panel grows and shrinks by chevrons.
        assets/icons/suite/shuffle-expand.svg
        assets/icons/suite/shuffle-make-smaller.svg
        # Status icons from Colloid, copied by tools/status-glyphs.py.
        assets/icons/colloid/nm-signal-0-symbolic.svg
        assets/icons/colloid/nm-signal-0-secure-symbolic.svg
        assets/icons/colloid/nm-signal-25-symbolic.svg
        assets/icons/colloid/nm-signal-25-secure-symbolic.svg
        assets/icons/colloid/nm-signal-50-symbolic.svg
        assets/icons/colloid/nm-signal-50-secure-symbolic.svg
        assets/icons/colloid/nm-signal-75-symbolic.svg
        assets/icons/colloid/nm-signal-75-secure-symbolic.svg
        assets/icons/colloid/nm-signal-100-symbolic.svg
        assets/icons/colloid/nm-signal-100-secure-symbolic.svg
        assets/icons/colloid/network-wireless-acquiring-symbolic.svg
        assets/icons/colloid/network-wireless-offline-symbolic.svg
        assets/icons/colloid/network-wireless-disabled-symbolic.svg
        assets/icons/colloid/network-wireless-no-route-symbolic.svg
        assets/icons/colloid/network-wireless-hotspot-symbolic.svg
        assets/icons/colloid/network-wired-offline-symbolic.svg
        assets/icons/colloid/network-wired-no-route-symbolic.svg
        assets/icons/colloid/network-vpn-symbolic.svg
        assets/icons/colloid/airplane-mode-symbolic.svg
        assets/icons/colloid/network-cellular-signal-none-symbolic.svg
        assets/icons/colloid/network-cellular-signal-low-symbolic.svg
        assets/icons/colloid/network-cellular-signal-ok-symbolic.svg
        assets/icons/colloid/network-cellular-signal-good-symbolic.svg
        assets/icons/colloid/network-cellular-signal-excellent-symbolic.svg
        assets/icons/colloid/network-cellular-offline-symbolic.svg
        assets/icons/colloid/network-cellular-no-route-symbolic.svg
        assets/icons/colloid/audio-volume-muted-symbolic.svg
        assets/icons/colloid/audio-volume-low-symbolic.svg
        assets/icons/colloid/audio-volume-medium-symbolic.svg
        assets/icons/colloid/audio-volume-high-symbolic.svg
        assets/icons/colloid/audio-volume-overamplified-symbolic.svg
        assets/icons/colloid/audio-input-microphone-low-symbolic.svg
        assets/icons/colloid/audio-input-microphone-medium-symbolic.svg
        assets/icons/colloid/audio-input-microphone-high-symbolic.svg
        assets/icons/colloid/microphone-sensitivity-muted-symbolic.svg
        assets/icons/colloid/bluetooth-active-symbolic.svg
        assets/icons/colloid/bluetooth-disabled-symbolic.svg
        assets/icons/colloid/battery-level-10-symbolic.svg
        assets/icons/colloid/battery-level-20-symbolic.svg
        assets/icons/colloid/battery-level-30-symbolic.svg
        assets/icons/colloid/battery-level-50-symbolic.svg
        assets/icons/colloid/battery-level-70-symbolic.svg
        assets/icons/colloid/battery-level-90-symbolic.svg
        assets/icons/colloid/battery-level-10-charging-symbolic.svg
        assets/icons/colloid/battery-level-30-charging-symbolic.svg
        assets/icons/colloid/battery-level-70-charging-symbolic.svg
        assets/icons/colloid/battery-level-90-charging-symbolic.svg
        assets/icons/colloid/battery-full-symbolic.svg
        assets/icons/colloid/battery-full-charging-symbolic.svg
        assets/icons/colloid/battery-missing-symbolic.svg
        assets/icons/colloid/power-profile-balanced-symbolic.svg
        assets/icons/colloid/night-light-symbolic.svg
        assets/icons/colloid/edit-paste-symbolic.svg
        assets/icons/colloid/notification-symbolic.svg
        assets/icons/colloid/notification-disabled-symbolic.svg
        assets/icons/colloid/printer-symbolic.svg
        assets/icons/colloid/drive-harddisk-symbolic.svg
        assets/icons/colloid/drive-removable-media-usb-symbolic.svg
)

# Translations, as po/<language>/plasma_applet_co.goodinput.temperance.po;
# python3 tools/messages.py --templates po makes the template.
ki18n_install(po)

install(FILES assets/co.goodinput.temperance.png
    DESTINATION ${KDE_INSTALL_ICONDIR}/hicolor/512x512/apps)

# The Plasma and Qt this build runs on; on another the Status Bar leaves their
# private parts alone and says it needs an update (src/buildmatch.h).
target_compile_definitions(co.goodinput.temperance PRIVATE
    TRANSLATION_DOMAIN="plasma_applet_co.goodinput.temperance"
    TEMPERANCE_BUILT_PLASMA="${LibNotificationManager_VERSION}"
    TEMPERANCE_BUILT_QT="${Qt6_VERSION}")
target_include_directories(co.goodinput.temperance PRIVATE
    src ${CMAKE_CURRENT_BINARY_DIR} ${CMAKE_CURRENT_BINARY_DIR}/src)
target_link_libraries(co.goodinput.temperance PRIVATE
    temperance_core KF6::CalendarCore KF6::CoreAddons KF6::PulseAudioQt KF6::Screen Qt6::Concurrent Qt6::Network
    PW::LibNotificationManager PW::KWorkspace)

add_test(NAME temperance_source_sanity
    COMMAND ${CMAKE_COMMAND}
        -DSOURCE_DIR=${CMAKE_CURRENT_SOURCE_DIR}
        -P ${CMAKE_CURRENT_SOURCE_DIR}/tests/source_sanity.cmake)

if(BUILD_TESTING)
    find_package(Qt6 REQUIRED COMPONENTS Test)
    add_executable(temperance-notification-interaction-test tests/NotificationInteractionTest.cpp)
    target_link_libraries(temperance-notification-interaction-test PRIVATE
        Qt6::Widgets Qt6::Quick Qt6::Test Qt6::DBus KF6::I18n PW::LibNotificationManager)
    target_compile_definitions(temperance-notification-interaction-test PRIVATE
        HISTORY_QML="${CMAKE_CURRENT_SOURCE_DIR}/qml/NotificationHistoryPage.qml")
    add_test(NAME temperance_notification_interaction
        COMMAND bash ${CMAKE_CURRENT_SOURCE_DIR}/tests/run-panel-test.sh
            $<TARGET_FILE:temperance-notification-interaction-test>
            ${CMAKE_CURRENT_BINARY_DIR}/bin)
    set_tests_properties(temperance_notification_interaction PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software" TIMEOUT 120)
    add_executable(temperance-clock-test tests/ClockTest.cpp)
    target_link_libraries(temperance-clock-test PRIVATE Qt6::Gui Qt6::Qml Qt6::Quick)
    target_compile_definitions(temperance-clock-test PRIVATE
        STATUS_CLOCK_QML="${CMAKE_CURRENT_SOURCE_DIR}/qml/StatusClock.qml")
    add_test(NAME temperance_clock COMMAND temperance-clock-test)
    set_tests_properties(temperance_clock PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software" TIMEOUT 60)
    add_executable(temperance-calendar-feeds-test tests/CalendarFeedsTest.cpp src/calendarfeeds.cpp)
    target_include_directories(temperance-calendar-feeds-test PRIVATE src)
    target_link_libraries(temperance-calendar-feeds-test PRIVATE
        Qt6::Concurrent Qt6::Core Qt6::Network KF6::CalendarCore KF6::I18n)
    target_compile_definitions(temperance-calendar-feeds-test PRIVATE
        FIXTURES_DIR="${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures" TRANSLATION_DOMAIN="plasma_applet_co.goodinput.temperance")
    add_test(NAME temperance_calendar_feeds COMMAND temperance-calendar-feeds-test)
    set_tests_properties(temperance_calendar_feeds PROPERTIES TIMEOUT 60)
    add_executable(temperance-calendar-test tests/CalendarTest.cpp src/calendarfeeds.cpp)
    target_include_directories(temperance-calendar-test PRIVATE src)
    target_link_libraries(temperance-calendar-test PRIVATE
        Qt6::Concurrent Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Network KF6::CalendarCore KF6::I18n)
    target_compile_definitions(temperance-calendar-test PRIVATE
        CALENDAR_PAGE_QML="${CMAKE_CURRENT_SOURCE_DIR}/qml/CalendarPage.qml"
        FIXTURES_DIR="${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures" TRANSLATION_DOMAIN="plasma_applet_co.goodinput.temperance")
    add_test(NAME temperance_calendar COMMAND temperance-calendar-test)
    set_tests_properties(temperance_calendar PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software" TIMEOUT 60)
    file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/fast-animation/kdeglobals
        "[KDE]\nAnimationDurationFactor=0.25\n")
    add_test(NAME temperance_clock_fast_animation COMMAND temperance-clock-test --fast-animation)
    set_tests_properties(temperance_clock_fast_animation PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software;QT_QUICK_CONTROLS_STYLE=org.kde.desktop;XDG_CONFIG_HOME=${CMAKE_CURRENT_BINARY_DIR}/fast-animation"
        TIMEOUT 60)
    add_executable(temperance-clock-extent-test tests/ClockExtentTest.cpp src/clockextent.cpp)
    target_include_directories(temperance-clock-extent-test PRIVATE src)
    target_link_libraries(temperance-clock-extent-test PRIVATE Qt6::DBus Qt6::Test)
    add_test(NAME temperance_clock_extent
        COMMAND bash ${CMAKE_CURRENT_SOURCE_DIR}/tests/run-panel-test.sh
            $<TARGET_FILE:temperance-clock-extent-test>
            ${CMAKE_CURRENT_BINARY_DIR}/bin)
    set_tests_properties(temperance_clock_extent PROPERTIES TIMEOUT 30)
    add_executable(temperance-session-action-test tests/SessionActionTest.cpp)
    target_include_directories(temperance-session-action-test PRIVATE src)
    target_link_libraries(temperance-session-action-test PRIVATE Qt6::DBus)
    add_test(NAME temperance_session_actions COMMAND temperance-session-action-test)
    add_executable(temperance-core-focus-test tests/CoreFocusTest.cpp src/corefocus.cpp)
    target_include_directories(temperance-core-focus-test PRIVATE src)
    target_link_libraries(temperance-core-focus-test PRIVATE Qt6::DBus Qt6::Test)
    add_test(NAME temperance_core_focus COMMAND dbus-run-session -- $<TARGET_FILE:temperance-core-focus-test>)
    add_executable(temperance-sharing-quiet-test tests/SharingQuietTest.cpp src/sharingquiet.cpp)
    target_include_directories(temperance-sharing-quiet-test PRIVATE src)
    target_link_libraries(temperance-sharing-quiet-test PRIVATE Qt6::Core Qt6::Test)
    add_test(NAME temperance_sharing_quiet COMMAND temperance-sharing-quiet-test)
    add_executable(temperance-timed-quiet-test tests/TimedQuietTest.cpp src/timedquiet.h)
    target_include_directories(temperance-timed-quiet-test PRIVATE src)
    target_link_libraries(temperance-timed-quiet-test PRIVATE Qt6::Core Qt6::Test)
    add_test(NAME temperance_timed_quiet COMMAND temperance-timed-quiet-test)
    add_executable(temperance-keep-awake-test tests/KeepAwakeTest.cpp src/keepawake.cpp)
    target_include_directories(temperance-keep-awake-test PRIVATE src)
    target_link_libraries(temperance-keep-awake-test PRIVATE Qt6::DBus Qt6::Gui Qt6::Test KF6::I18n)
    target_compile_definitions(temperance-keep-awake-test PRIVATE TRANSLATION_DOMAIN="plasma_applet_co.goodinput.temperance")
    add_test(NAME temperance_keep_awake COMMAND dbus-run-session -- $<TARGET_FILE:temperance-keep-awake-test>)
    set_tests_properties(temperance_keep_awake PROPERTIES TIMEOUT 30)
    add_executable(temperance-build-match-test tests/BuildMatchTest.cpp)
    target_include_directories(temperance-build-match-test PRIVATE src)
    target_link_libraries(temperance-build-match-test PRIVATE Qt6::Core)
    add_test(NAME temperance_build_match COMMAND temperance-build-match-test)
    add_executable(temperance-today-events-test tests/TodayEventsTest.cpp)
    target_link_libraries(temperance-today-events-test PRIVATE Qt6::Gui Qt6::Qml KF6::I18n)
    target_compile_definitions(temperance-today-events-test PRIVATE
        TODAY_EVENTS_QML="${CMAKE_CURRENT_SOURCE_DIR}/qml/TodayEvents.qml")
    add_test(NAME temperance_today_events COMMAND temperance-today-events-test)
    set_tests_properties(temperance_today_events PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen" TIMEOUT 30)
    add_executable(temperance-weather-contract-test tests/WeatherContractTest.cpp)
    target_link_libraries(temperance-weather-contract-test PRIVATE Qt6::Core)
    add_test(NAME temperance_weather_contract COMMAND temperance-weather-contract-test)
    set_tests_properties(temperance_weather_contract PROPERTIES SKIP_RETURN_CODE 77 TIMEOUT 30)
    add_executable(temperance-fan-curve-test tests/FanCurveTest.cpp)
    target_include_directories(temperance-fan-curve-test PRIVATE src)
    target_link_libraries(temperance-fan-curve-test PRIVATE Qt6::Core)
    add_test(NAME temperance_fan_curve COMMAND temperance-fan-curve-test)
    find_package(KF6Package REQUIRED)
    add_executable(temperance-panel-load-test tests/PanelLoadTest.cpp)
    target_link_libraries(temperance-panel-load-test PRIVATE
        Qt6::Widgets Qt6::Quick Plasma::Plasma Plasma::PlasmaQuick KF6::Package)
    add_dependencies(temperance-panel-load-test co.goodinput.temperance)
    add_test(NAME temperance_panel_load
        COMMAND bash ${CMAKE_CURRENT_SOURCE_DIR}/tests/run-panel-test.sh
            $<TARGET_FILE:temperance-panel-load-test>
            ${CMAKE_CURRENT_BINARY_DIR}/bin)
    set_tests_properties(temperance_panel_load PROPERTIES TIMEOUT 30)
    add_executable(temperance-first-open-test tests/FirstOpenTest.cpp)
    target_link_libraries(temperance-first-open-test PRIVATE
        Qt6::Widgets Qt6::Quick Qt6::Test KF6::ConfigGui Plasma::Plasma Plasma::PlasmaQuick KF6::Package)
    add_dependencies(temperance-first-open-test co.goodinput.temperance)
    foreach(page tray notifications control calendar)
        add_test(NAME temperance_first_open_${page}
            COMMAND bash ${CMAKE_CURRENT_SOURCE_DIR}/tests/run-panel-test.sh
                $<TARGET_FILE:temperance-first-open-test>
                ${CMAKE_CURRENT_BINARY_DIR}/bin)
        set_tests_properties(temperance_first_open_${page} PROPERTIES
            ENVIRONMENT "TEMPERANCE_FIRST_OPEN_PAGE=${page}" TIMEOUT 30)
    endforeach()
endif()

if(BUILD_TESTING)
    find_package(LayerShellQt REQUIRED)
    add_executable(temperance-ticker-panel-test tests/TickerPanelTest.cpp)
    target_link_libraries(temperance-ticker-panel-test PRIVATE Qt6::Widgets Qt6::Quick Qt6::Test
        Qt6::DBus Plasma::Plasma Plasma::PlasmaQuick KF6::Package LayerShellQt::Interface
        PW::LibNotificationManager)
    add_dependencies(temperance-ticker-panel-test co.goodinput.temperance)
    # The real-panel fixture pairs Temperance with a separately built Tette plugin.
endif()
