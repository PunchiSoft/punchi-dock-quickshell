cmake_minimum_required(VERSION 3.22)
# CMake accepts only a numeric project version. Keep the release display version
# here and let scripts-dev/check-version.py verify the base and the suffix.
set(PUNCHI_VERSION_BASE 0.2.0)
set(PUNCHI_DISPLAY_VERSION "0.2.0-beta.1")
project(punchi-dock-quickshell VERSION ${PUNCHI_VERSION_BASE} LANGUAGES C CXX)
include(GNUInstallDirs)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
find_package(Qt6 REQUIRED COMPONENTS Quick Qml DBus Concurrent Network)
find_package(KF6KIO REQUIRED)
find_package(KF6Service REQUIRED)
find_package(KF6CoreAddons REQUIRED)
find_package(KF6Config REQUIRED)
find_package(KF6GlobalAccel REQUIRED)
find_package(KF6Holidays REQUIRED)
find_package(KF6WindowSystem 6.13 REQUIRED)
find_package(PlasmaActivitiesStats REQUIRED)
find_package(PlasmaActivities REQUIRED)
find_package(PkgConfig REQUIRED)
pkg_check_modules(WaylandClient REQUIRED IMPORTED_TARGET wayland-client)
pkg_check_modules(PipeWire QUIET IMPORTED_TARGET libpipewire-0.3)
find_program(WAYLAND_SCANNER_EXECUTABLE wayland-scanner REQUIRED)
set(PROTOCOL_DIR ${CMAKE_BINARY_DIR}/protocols)
file(MAKE_DIRECTORY ${PROTOCOL_DIR})
set(EDGE_PROTOCOL_SOURCES)
foreach(protocol kde-screen-edge-v1 plasma-window-management wlr-layer-shell-unstable-v1 xdg-shell)
    set(protocol_xml ${CMAKE_SOURCE_DIR}/adapters/kde/protocols/${protocol}.xml)
    foreach(kind client-header server-header private-code)
        if(kind STREQUAL "private-code")
            set(output ${PROTOCOL_DIR}/${protocol}.c)
        elseif(kind STREQUAL "client-header")
            set(output ${PROTOCOL_DIR}/${protocol}-client.h)
        else()
            set(output ${PROTOCOL_DIR}/${protocol}-server.h)
        endif()
        add_custom_command(OUTPUT ${output}
            COMMAND ${WAYLAND_SCANNER_EXECUTABLE} ${kind} ${protocol_xml} ${output}
            DEPENDS ${protocol_xml} VERBATIM)
        list(APPEND EDGE_PROTOCOL_SOURCES ${output})
    endforeach()
endforeach()
add_library(punchi_edge_protocols STATIC ${EDGE_PROTOCOL_SOURCES})
set_target_properties(punchi_edge_protocols PROPERTIES POSITION_INDEPENDENT_CODE ON)
target_include_directories(punchi_edge_protocols PUBLIC ${PROTOCOL_DIR})
target_link_libraries(punchi_edge_protocols PUBLIC PkgConfig::WaylandClient)
qt_standard_project_setup()
qt_policy(SET QTP0001 NEW)
qt_add_qml_module(punchikde
    URI Punchi.Kde
    VERSION 1.0
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/Punchi/Kde
    SOURCES adapters/kde/native/applications/desktoplauncher.h adapters/kde/native/applications/desktoplauncher.cpp
        adapters/kde/native/appearance/popupblurcontroller.h adapters/kde/native/appearance/popupblurcontroller.cpp
        adapters/kde/native/appearance/iconthemerefresh.h adapters/kde/native/appearance/iconthemerefresh.cpp
        adapters/kde/native/appearance/iconthemecatalog.h adapters/kde/native/appearance/iconthemecatalog.cpp
        adapters/kde/native/appearance/decorationbuttonprovider.h adapters/kde/native/appearance/decorationbuttonprovider.cpp
        adapters/kde/native/files/foldercontents.h adapters/kde/native/files/foldercontents.cpp
        adapters/kde/native/files/folderprefetch.h adapters/kde/native/files/folderprefetch.cpp
        adapters/kde/native/files/filedragsource.h adapters/kde/native/files/filedragsource.cpp
        adapters/kde/native/applications/desktopentry.h
        adapters/kde/native/files/recentdocuments.h adapters/kde/native/files/recentdocuments.cpp
        adapters/kde/native/applications/recentapplicationsadapter.h adapters/kde/native/applications/recentapplicationsadapter.cpp
        adapters/kde/native/applications/recentapplicationsmodel.h adapters/kde/native/applications/recentapplicationsmodel.cpp
        adapters/kde/native/files/fileplaces.h adapters/kde/native/files/fileplaces.cpp
        adapters/kde/native/applications/applicationcatalog.h adapters/kde/native/applications/applicationcatalog.cpp
        adapters/kde/native/applications/dockitemcatalog.h adapters/kde/native/applications/dockitemcatalog.cpp
        adapters/kde/native/files/trashstate.h adapters/kde/native/files/trashstate.cpp
        adapters/kde/native/updates/updatestate.h adapters/kde/native/updates/updatestate.cpp
        adapters/kde/native/applications/dockapplicationsmodel.h adapters/kde/native/applications/dockapplicationsmodel.cpp
        adapters/kde/native/applications/runningapplications.h adapters/kde/native/applications/runningapplications.cpp
        adapters/kde/native/windows/windowvisibilitystate.h adapters/kde/native/windows/windowvisibilitystate.cpp
        adapters/kde/native/windows/windowactivation.h adapters/kde/native/windows/windowactivation.cpp
        adapters/kde/native/windows/thumbnailimageprovider.h adapters/kde/native/windows/thumbnailimageprovider.cpp
        adapters/kde/native/windows/autohideedge.h adapters/kde/native/windows/autohideedge.cpp
        adapters/kde/native/windows/screeninfo.h adapters/kde/native/windows/screeninfo.cpp
        adapters/kde/native/shortcuts/menushortcutcontroller.h adapters/kde/native/shortcuts/menushortcutcontroller.cpp
        adapters/kde/native/shortcuts/globalshortcuthints.h adapters/kde/native/shortcuts/globalshortcuthints.cpp
        adapters/kde/native/windows/kwinminimizeeffect.h adapters/kde/native/windows/kwinminimizeeffect.cpp
        adapters/kde/native/windows/kwinradialswitcher.h adapters/kde/native/windows/kwinradialswitcher.cpp
        adapters/kde/native/windows/kwintilingeditor.h adapters/kde/native/windows/kwintilingeditor.cpp
        adapters/kde/native/windows/virtualdesktopcontrol.h adapters/kde/native/windows/virtualdesktopcontrol.cpp
        adapters/kde/native/windows/desktoppeekcontrol.h adapters/kde/native/windows/desktoppeekcontrol.cpp
        adapters/kde/native/profile/profilefile.h adapters/kde/native/profile/profilefile.cpp
        adapters/kde/native/profile/translationcontroller.h adapters/kde/native/profile/translationcontroller.cpp
        adapters/kde/native/profile/distributioninfo.h adapters/kde/native/profile/distributioninfo.cpp
        adapters/kde/native/brightness/screenbrightnesscontrol.h adapters/kde/native/brightness/screenbrightnesscontrol.cpp
        adapters/kde/native/brightness/keyboardbrightnesscontrol.h adapters/kde/native/brightness/keyboardbrightnesscontrol.cpp
        adapters/kde/native/brightness/nightlightcontrol.h adapters/kde/native/brightness/nightlightcontrol.cpp
        adapters/kde/native/desktop/audiopreferences.h adapters/kde/native/desktop/audiopreferences.cpp
        adapters/kde/native/desktop/audiomixer.h adapters/kde/native/desktop/audiomixer.cpp
        adapters/kde/native/desktop/clipboardcontrol.h adapters/kde/native/desktop/clipboardcontrol.cpp
        adapters/kde/native/desktop/kdetoollauncher.h adapters/kde/native/desktop/kdetoollauncher.cpp
        adapters/kde/native/desktop/keyboardlayoutcontrol.h adapters/kde/native/desktop/keyboardlayoutcontrol.cpp
        adapters/kde/native/desktop/kdeconnectcontrol.h adapters/kde/native/desktop/kdeconnectcontrol.cpp
        adapters/kde/native/desktop/plasmavaultcontrol.h adapters/kde/native/desktop/plasmavaultcontrol.cpp
        adapters/kde/native/desktop/cameramonitorcontrol.h adapters/kde/native/desktop/cameramonitorcontrol.cpp
        adapters/kde/native/desktop/printercontrol.h adapters/kde/native/desktop/printercontrol.cpp
        adapters/kde/native/desktop/keyboardlockscontrol.h adapters/kde/native/desktop/keyboardlockscontrol.cpp
        adapters/kde/native/desktop/runtimememorycontrol.h adapters/kde/native/desktop/runtimememorycontrol.cpp
        adapters/kde/native/desktop/thememodecontrol.h adapters/kde/native/desktop/thememodecontrol.cpp
        adapters/kde/native/desktop/wificonnector.h adapters/kde/native/desktop/wificonnector.cpp
        adapters/kde/native/desktop/networkradiocontrol.h adapters/kde/native/desktop/networkradiocontrol.cpp
        adapters/kde/native/media/spectrumanalyzer.h adapters/kde/native/media/spectrumanalyzer.cpp
        adapters/kde/native/media/pipewireaudiobackend.h adapters/kde/native/media/pipewireaudiobackend.cpp
        adapters/kde/native/media/audiospectrumcontrol.h adapters/kde/native/media/audiospectrumcontrol.cpp
        adapters/kde/native/media/audioequalizercontrol.h adapters/kde/native/media/audioequalizercontrol.cpp
        adapters/kde/native/media/audiodeviceobserver.h adapters/kde/native/media/audiodeviceobserver.cpp
        adapters/kde/native/media/punchisoundtransition.h
        adapters/kde/native/media/punchisoundstream.h adapters/kde/native/media/punchisoundstream.cpp
        adapters/kde/native/media/punchisounddsp.h adapters/kde/native/media/punchisounddsp.cpp
        adapters/kde/native/notifications/notificationhistorylauncher.h adapters/kde/native/notifications/notificationhistorylauncher.cpp
        adapters/kde/native/notifications/notificationstatecontrol.h adapters/kde/native/notifications/notificationstatecontrol.cpp
        adapters/kde/native/notifications/notificationfallbackserver.h adapters/kde/native/notifications/notificationfallbackserver.cpp
        adapters/kde/native/power/energycontrol.h adapters/kde/native/power/energycontrol.cpp
        adapters/kde/native/power/energyparser.h adapters/kde/native/power/energyparser.cpp
        adapters/kde/native/power/inhibitionlease.h adapters/kde/native/power/inhibitionlease.cpp
        adapters/kde/native/storage/storagecontrol.h adapters/kde/native/storage/storagecontrol.cpp
        adapters/kde/native/storage/storageparser.h adapters/kde/native/storage/storageparser.cpp
        adapters/kde/native/telemetry/telemetryparser.h adapters/kde/native/telemetry/telemetryparser.cpp
        adapters/kde/native/telemetry/systemtelemetrycontrol.h adapters/kde/native/telemetry/systemtelemetrycontrol.cpp
        adapters/kde/native/tray/trayparser.h adapters/kde/native/tray/trayparser.cpp
        adapters/kde/native/tray/systemtrayitemmodel.h adapters/kde/native/tray/systemtrayitemmodel.cpp
        adapters/kde/native/tray/systemtrayhostcontrol.h adapters/kde/native/tray/systemtrayhostcontrol.cpp
        adapters/kde/native/tray/systemtraymenu.cpp
        adapters/kde/native/weather/weatherparser.h adapters/kde/native/weather/weatherparser.cpp
        adapters/kde/native/weather/weatherclient.h adapters/kde/native/weather/weatherclient.cpp
        adapters/kde/native/calendar/holidayprovider.h adapters/kde/native/calendar/holidayprovider.cpp)
target_link_libraries(punchikde PRIVATE Qt6::Quick Qt6::DBus Qt6::Concurrent Qt6::Network KF6::KIOGui KF6::KIOFileWidgets KF6::Service KF6::WindowSystem KF6::ConfigCore KF6::CoreAddons KF6::GlobalAccel KF6::Holidays Plasma::ActivitiesStats Plasma::Activities)
# The QML plugin loads the implementation library from a relative path so that
# the user-local copy and the packaging layout never resolve it through the
# source build directory, which is replaced on every rebuild.
set_target_properties(punchikdeplugin PROPERTIES
    INSTALL_RPATH "$ORIGIN:$ORIGIN/../../.."
    BUILD_WITH_INSTALL_RPATH ON)
# The native adapter sources are grouped by domain, and a few headers include one
# from another group. Every group stays on the include path so a quoted include
# resolves without a `../` chain, and the tests below inherit the same list.
set(PUNCHI_NATIVE_INCLUDE_DIRS
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/appearance
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/applications
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/brightness
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/calendar
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/desktop
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/files
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/media
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/notifications
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/power
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/profile
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/shortcuts
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/storage
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/telemetry
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/tray
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/updates
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/weather
    ${CMAKE_SOURCE_DIR}/adapters/kde/native/windows)
include_directories(${PUNCHI_NATIVE_INCLUDE_DIRS})
target_link_libraries(punchikde PRIVATE punchi_edge_protocols)
if(PipeWire_FOUND)
    target_compile_definitions(punchikde PRIVATE PUNCHI_HAS_PIPEWIRE)
    target_link_libraries(punchikde PRIVATE PkgConfig::PipeWire)
endif()
add_executable(punchi-window-state adapters/kde/window-state/main.cpp
    adapters/kde/window-state/registration.cpp adapters/kde/window-state/activationdecision.cpp
    adapters/kde/window-state/windowtaskactions.cpp
    adapters/kde/window-state/minimizegeometry.h adapters/kde/window-state/minimizegeometry.cpp
    adapters/kde/window-state/thumbnailcapture.h adapters/kde/window-state/thumbnailcapture.cpp
    adapters/kde/native/windows/kwinminimizeeffect.h adapters/kde/native/windows/kwinminimizeeffect.cpp
    adapters/kde/native/windows/kwinradialswitcher.h adapters/kde/native/windows/kwinradialswitcher.cpp)
target_link_libraries(punchi-window-state PRIVATE Qt6::Gui Qt6::Qml Qt6::DBus KF6::ConfigCore KF6::Service KF6::WindowSystem PkgConfig::WaylandClient punchi_edge_protocols)
add_library(punchi_task_identity STATIC adapters/kde/window-state/taskidentity.cpp)
target_link_libraries(punchi_task_identity PUBLIC Qt6::Gui KF6::Service KF6::CoreAddons)
target_link_libraries(punchi-window-state PRIVATE punchi_task_identity)
function(punchi_radial_manifest target)
    qt_add_resources(${target} "radial_manifest" PREFIX "/punchi"
        BASE kwin FILES kwin/radial-ui.sha256)
endfunction()
punchi_radial_manifest(punchikde)
punchi_radial_manifest(punchi-window-state)
qt_add_resources(punchi-window-state "window_models" PREFIX "/"
    FILES adapters/kde/window-state/PunchiWindowModels.qml)

set(PUNCHI_INSTALL_DATADIR "${CMAKE_INSTALL_DATADIR}/punchi-dock-quickshell")
install(SCRIPT kwin/validate-radial.cmake)
install(FILES shell.qml DESTINATION "${PUNCHI_INSTALL_DATADIR}")
install(DIRECTORY modules components services config assets
    DESTINATION "${PUNCHI_INSTALL_DATADIR}")
install(DIRECTORY adapters/kde
    DESTINATION "${PUNCHI_INSTALL_DATADIR}/adapters"
    FILES_MATCHING PATTERN "*.qml")
install(DIRECTORY "${CMAKE_BINARY_DIR}/qml/Punchi"
    DESTINATION "${PUNCHI_INSTALL_DATADIR}/qml")
install(TARGETS punchikde
    LIBRARY DESTINATION "${PUNCHI_INSTALL_DATADIR}/qml/Punchi/Kde")
install(TARGETS punchi-window-state
    RUNTIME DESTINATION "${CMAKE_INSTALL_LIBEXECDIR}/punchi-dock-quickshell")
install(FILES
    scripts-user/start.sh
    scripts-user/restore-kde.sh
    scripts-user/settings.sh
    scripts-user/launcher.sh
    DESTINATION "${PUNCHI_INSTALL_DATADIR}/scripts-user"
    PERMISSIONS OWNER_READ OWNER_WRITE OWNER_EXECUTE
        GROUP_READ GROUP_EXECUTE WORLD_READ WORLD_EXECUTE)
# start.sh and restore-kde.sh load their shared runtime helpers from this
# directory, so an installed tree must carry all of them.
install(FILES
    scripts-user/lib/build-dir.sh
    scripts-user/lib/session-detect.sh
    scripts-user/lib/notice-dialog.sh
    scripts-user/lib/distro.sh
    scripts-user/lib/qml-modules.sh
    DESTINATION "${PUNCHI_INSTALL_DATADIR}/scripts-user/lib"
    PERMISSIONS OWNER_READ OWNER_WRITE GROUP_READ WORLD_READ)
install(PROGRAMS scripts-user/installed-launcher.sh
    DESTINATION "${CMAKE_INSTALL_BINDIR}"
    RENAME punchi-dock-quickshell)
install(FILES scripts-user/punchi-dock-quickshell.desktop
    DESTINATION "${CMAKE_INSTALL_DATADIR}/applications")
install(FILES assets/icons/punchi-dock-quickshell.svg
    DESTINATION "${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps")
install(DIRECTORY kwin/punchi_radial
    DESTINATION "${CMAKE_INSTALL_DATADIR}/kwin/tabbox")
install(FILES README.md LICENSE NOTICE.md CHANGELOG.md CONTRIBUTING.md SECURITY.md
    DESTINATION "${PUNCHI_INSTALL_DATADIR}")

find_program(LRELEASE_EXECUTABLE NAMES lrelease-qt6 lrelease lrelease6
    HINTS /usr/lib64/qt6/bin /usr/lib/qt6/bin)
file(GLOB PUNCHI_TS_FILES CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/translations/punchi_*.ts")
set(PUNCHI_QM_FILES)
if(PUNCHI_TS_FILES AND LRELEASE_EXECUTABLE)
    set(PUNCHI_TRANSLATIONS_BUILD_DIR "${CMAKE_BINARY_DIR}/translations")
    file(MAKE_DIRECTORY "${PUNCHI_TRANSLATIONS_BUILD_DIR}")
    foreach(ts_file ${PUNCHI_TS_FILES})
        get_filename_component(ts_name "${ts_file}" NAME_WE)
        set(qm_file "${PUNCHI_TRANSLATIONS_BUILD_DIR}/${ts_name}.qm")
        add_custom_command(OUTPUT "${qm_file}"
            COMMAND "${LRELEASE_EXECUTABLE}" -silent -nounfinished "${ts_file}" -qm "${qm_file}"
            DEPENDS "${ts_file}"
            VERBATIM)
        list(APPEND PUNCHI_QM_FILES "${qm_file}")
    endforeach()
    add_custom_target(punchi_translations ALL DEPENDS ${PUNCHI_QM_FILES})
    install(FILES ${PUNCHI_QM_FILES} DESTINATION "${PUNCHI_INSTALL_DATADIR}/translations")
elseif(PUNCHI_TS_FILES)
    message(STATUS "lrelease not found; translation catalogs will not be compiled")
endif()

configure_file("${CMAKE_SOURCE_DIR}/cmake/cmake_uninstall.cmake.in"
    "${CMAKE_BINARY_DIR}/cmake_uninstall.cmake" @ONLY)
add_custom_target(uninstall
    COMMAND ${CMAKE_COMMAND} -P "${CMAKE_BINARY_DIR}/cmake_uninstall.cmake")

include(CTest)

if(BUILD_TESTING)
    find_package(Qt6 REQUIRED COMPONENTS Test)
    find_package(Python3 REQUIRED COMPONENTS Interpreter)
    add_executable(folder_contents_test tests/folder_contents_test.cpp adapters/kde/native/files/foldercontents.cpp)
    target_include_directories(folder_contents_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(folder_contents_test PRIVATE Qt6::Test Qt6::Widgets Qt6::Qml KF6::KIOFileWidgets)
    add_test(NAME folder_contents COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:folder_contents_test>)
    set_tests_properties(folder_contents PROPERTIES TIMEOUT 45)
    add_executable(desktop_launcher_drop_test tests/desktop_launcher_drop_test.cpp)
    target_include_directories(desktop_launcher_drop_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(desktop_launcher_drop_test PRIVATE punchikde Qt6::Test Qt6::Quick Qt6::DBus KF6::KIOFileWidgets KF6::Service)
    add_test(NAME desktop_launcher_drop COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:desktop_launcher_drop_test>)
    set_tests_properties(desktop_launcher_drop PROPERTIES TIMEOUT 45)
    add_executable(folder_prefetch_test tests/folder_prefetch_test.cpp
        adapters/kde/native/files/folderprefetch.cpp adapters/kde/native/files/foldercontents.cpp)
    target_include_directories(folder_prefetch_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(folder_prefetch_test PRIVATE Qt6::Concurrent Qt6::Test Qt6::Widgets Qt6::Qml KF6::KIOFileWidgets)
    add_test(NAME folder_prefetch COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:folder_prefetch_test>)
    set_tests_properties(folder_prefetch PROPERTIES TIMEOUT 60)
    add_executable(trash_state_test tests/trash_state_test.cpp
        adapters/kde/native/files/trashstate.cpp adapters/kde/native/applications/dockitemcatalog.cpp
        adapters/kde/native/applications/applicationcatalog.cpp adapters/kde/native/applications/dockapplicationsmodel.cpp)
    target_include_directories(trash_state_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(trash_state_test PRIVATE Qt6::Test Qt6::Gui Qt6::Qml KF6::KIOCore KF6::Service)
    add_test(NAME trash_state COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:trash_state_test>)
    set_tests_properties(trash_state PROPERTIES TIMEOUT 45)
    add_executable(update_state_test tests/update_state_test.cpp adapters/kde/native/updates/updatestate.cpp)
    target_include_directories(update_state_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(update_state_test PRIVATE Qt6::Test Qt6::DBus)
    add_test(NAME update_state COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} -- $<TARGET_FILE:update_state_test>)
    set_tests_properties(update_state PROPERTIES TIMEOUT 60)
    add_executable(task_identity_test tests/task_identity_test.cpp
        adapters/kde/window-state/activationdecision.cpp
        adapters/kde/native/applications/applicationcatalog.cpp adapters/kde/native/applications/dockapplicationsmodel.cpp)
    target_include_directories(task_identity_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(task_identity_test PRIVATE Qt6::Test Qt6::Qml Qt6::Quick punchi_task_identity)
    add_executable(kwin_minimize_effect_test tests/kwin_minimize_effect_test.cpp
        adapters/kde/native/windows/kwinminimizeeffect.cpp)
    target_include_directories(kwin_minimize_effect_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(kwin_minimize_effect_test PRIVATE Qt6::Test Qt6::DBus KF6::ConfigCore)
    target_compile_definitions(kwin_minimize_effect_test PRIVATE
        PUNCHI_RESTORE_SCRIPT="${CMAKE_SOURCE_DIR}/scripts-user/restore-kde.sh")
    add_executable(kwin_radial_switcher_test tests/kwin_radial_switcher_test.cpp
        adapters/kde/native/windows/kwinradialswitcher.cpp)
    punchi_radial_manifest(kwin_radial_switcher_test)
    target_include_directories(kwin_radial_switcher_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(kwin_radial_switcher_test PRIVATE Qt6::Test Qt6::DBus KF6::ConfigCore)
    add_executable(kwin_tiling_editor_test tests/kwin_tiling_editor_test.cpp
        adapters/kde/native/windows/kwintilingeditor.cpp)
    target_include_directories(kwin_tiling_editor_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(kwin_tiling_editor_test PRIVATE Qt6::Test Qt6::DBus Qt6::Gui KF6::GlobalAccel)
    add_executable(virtual_desktop_control_test tests/virtual_desktop_control_test.cpp
        adapters/kde/native/windows/virtualdesktopcontrol.cpp
        adapters/kde/native/windows/desktoppeekcontrol.cpp)
    target_include_directories(virtual_desktop_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(virtual_desktop_control_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus Qt6::Qml)
    add_executable(keyboard_layout_control_test tests/keyboard_layout_control_test.cpp
        adapters/kde/native/desktop/keyboardlayoutcontrol.cpp)
    target_include_directories(keyboard_layout_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(keyboard_layout_control_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus Qt6::Qml)
    add_executable(kde_connect_control_test tests/kde_connect_control_test.cpp
        adapters/kde/native/desktop/kdeconnectcontrol.cpp)
    target_include_directories(kde_connect_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(kde_connect_control_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus Qt6::Qml)
    add_executable(plasma_vault_control_test tests/plasma_vault_control_test.cpp
        adapters/kde/native/desktop/plasmavaultcontrol.cpp)
    target_include_directories(plasma_vault_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(plasma_vault_control_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus Qt6::Qml)
    add_executable(camera_monitor_control_test tests/camera_monitor_control_test.cpp
        adapters/kde/native/desktop/cameramonitorcontrol.cpp)
    target_include_directories(camera_monitor_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(camera_monitor_control_test PRIVATE Qt6::Test Qt6::Core Qt6::Qml)
    if(PipeWire_FOUND)
        target_compile_definitions(camera_monitor_control_test PRIVATE PUNCHI_HAS_PIPEWIRE)
        target_link_libraries(camera_monitor_control_test PRIVATE PkgConfig::PipeWire)
    endif()
    add_executable(printer_control_test tests/printer_control_test.cpp
        adapters/kde/native/desktop/printercontrol.cpp)
    target_include_directories(printer_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(printer_control_test PRIVATE Qt6::Test Qt6::Core Qt6::Qml)
    add_executable(keyboard_locks_control_test tests/keyboard_locks_control_test.cpp
        adapters/kde/native/desktop/keyboardlockscontrol.cpp)
    target_include_directories(keyboard_locks_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(keyboard_locks_control_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus Qt6::Qml)
    add_executable(menu_shortcut_controller_test tests/menu_shortcut_controller_test.cpp
        adapters/kde/native/shortcuts/menushortcutcontroller.cpp)
    target_include_directories(menu_shortcut_controller_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(menu_shortcut_controller_test PRIVATE
        Qt6::Test Qt6::Gui Qt6::Qml KF6::GlobalAccel)
    add_test(NAME menu_shortcut_controller COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:menu_shortcut_controller_test>)
    set_tests_properties(menu_shortcut_controller PROPERTIES TIMEOUT 45)
    add_executable(global_shortcut_hints_test tests/global_shortcut_hints_test.cpp
        adapters/kde/native/shortcuts/globalshortcuthints.cpp)
    target_include_directories(global_shortcut_hints_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(global_shortcut_hints_test PRIVATE
        Qt6::Test Qt6::Gui Qt6::Qml Qt6::DBus KF6::GlobalAccel)
    add_test(NAME global_shortcut_hints COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:global_shortcut_hints_test>)
    set_tests_properties(global_shortcut_hints PROPERTIES TIMEOUT 45)
    add_test(NAME task_identity COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/task_identity_test.py $<TARGET_FILE:task_identity_test>)
    set_tests_properties(task_identity PROPERTIES TIMEOUT 45)
    add_executable(dock_applications_test tests/dock_applications_test.cpp adapters/kde/native/applications/dockapplicationsmodel.cpp)
    target_include_directories(dock_applications_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(dock_applications_test PRIVATE Qt6::Test Qt6::Gui Qt6::Qml KF6::Service)
    add_test(NAME dock_applications COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} -- $<TARGET_FILE:dock_applications_test>)
    add_executable(application_catalog_test tests/application_catalog_test.cpp
        adapters/kde/native/applications/applicationcatalog.cpp)
    target_include_directories(application_catalog_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(application_catalog_test PRIVATE Qt6::Test Qt6::Gui Qt6::Qml KF6::Service)
    add_test(NAME application_catalog COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/application_catalog_test.py
        $<TARGET_FILE:application_catalog_test>)
    set_tests_properties(application_catalog PROPERTIES TIMEOUT 45)
    add_executable(recent_applications_model_test tests/recent_applications_model_test.cpp
        adapters/kde/native/applications/recentapplicationsmodel.cpp)
    target_include_directories(recent_applications_model_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(recent_applications_model_test PRIVATE Qt6::Test Qt6::Gui Qt6::Qml)
    add_test(NAME recent_applications_model COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} -- $<TARGET_FILE:recent_applications_model_test>)
    add_executable(icon_theme_catalog_test tests/icon_theme_catalog_test.cpp
        adapters/kde/native/appearance/iconthemecatalog.cpp)
    target_include_directories(icon_theme_catalog_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(icon_theme_catalog_test PRIVATE Qt6::Test Qt6::Gui Qt6::Qml
        Qt6::Concurrent KF6::ConfigCore)
    add_test(NAME icon_theme_catalog COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} -- $<TARGET_FILE:icon_theme_catalog_test>)
    add_executable(recent_applications_tracking_test tests/recent_applications_tracking_test.cpp
        adapters/kde/native/applications/recentapplicationsadapter.cpp)
    target_include_directories(recent_applications_tracking_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(recent_applications_tracking_test PRIVATE Qt6::Test Qt6::Gui Qt6::Qml
        KF6::ConfigCore KF6::Service KF6::KIOGui Plasma::ActivitiesStats Plasma::Activities)
    add_test(NAME recent_applications_tracking COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} -- $<TARGET_FILE:recent_applications_tracking_test>)
    add_executable(window_activation_test tests/window_activation_test.cpp
        adapters/kde/window-state/activationdecision.cpp
        adapters/kde/window-state/thumbnailcapture.cpp
        adapters/kde/native/applications/runningapplications.cpp adapters/kde/native/windows/windowactivation.cpp
        adapters/kde/native/windows/windowvisibilitystate.cpp adapters/kde/window-state/windowtaskactions.cpp
        adapters/kde/native/windows/thumbnailimageprovider.cpp)
    target_include_directories(window_activation_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(window_activation_test PRIVATE Qt6::Test Qt6::Gui Qt6::Qml Qt6::Quick Qt6::DBus KF6::Service)
    target_link_libraries(window_activation_test PRIVATE punchi_task_identity)
    target_compile_definitions(window_activation_test PRIVATE PUNCHI_TEST_BACKEND="$<TARGET_FILE:punchi-window-state>")
    add_executable(window_models_test tests/window_models_test.cpp)
    target_include_directories(window_models_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(window_models_test PRIVATE Qt6::Test Qt6::Gui Qt6::Qml KF6::Service)
    target_link_libraries(window_models_test PRIVATE punchi_task_identity)
    qt_add_resources(window_models_test "window_models_test_resource" PREFIX "/"
        FILES adapters/kde/window-state/PunchiWindowModels.qml)
    pkg_check_modules(WaylandServer REQUIRED IMPORTED_TARGET wayland-server)
    add_executable(autohide_edge_test tests/autohide_edge_test.cpp adapters/kde/native/windows/autohideedge.cpp)
    target_include_directories(autohide_edge_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(autohide_edge_test PRIVATE Qt6::Test Qt6::Qml punchi_edge_protocols PkgConfig::WaylandServer)
    add_executable(profile_file_test tests/profile_file_test.cpp adapters/kde/native/profile/profilefile.cpp)
    target_include_directories(profile_file_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(profile_file_test PRIVATE Qt6::Test Qt6::Core Qt6::Qml)
    add_executable(translation_controller_test tests/translation_controller_test.cpp
        adapters/kde/native/profile/translationcontroller.cpp)
    target_include_directories(translation_controller_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(translation_controller_test PRIVATE Qt6::Test Qt6::Core Qt6::Qml)
    target_compile_definitions(translation_controller_test PRIVATE
        PUNCHI_TEST_TRANSLATIONS_DIR="${CMAKE_BINARY_DIR}/translations")
    if(TARGET punchi_translations)
        add_dependencies(translation_controller_test punchi_translations)
    endif()
    add_test(NAME translation_controller COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:translation_controller_test>)
    set_tests_properties(translation_controller PROPERTIES TIMEOUT 45)
    add_test(NAME localization_contract COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/localization_test.py)
    set_tests_properties(localization_contract PROPERTIES TIMEOUT 45)
    add_executable(distribution_info_test tests/distribution_info_test.cpp adapters/kde/native/profile/distributioninfo.cpp)
    target_include_directories(distribution_info_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(distribution_info_test PRIVATE Qt6::Test Qt6::Core Qt6::Qml KF6::CoreAddons)
    add_test(NAME distribution_info COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:distribution_info_test>)
    set_tests_properties(distribution_info PROPERTIES TIMEOUT 45)
    add_executable(storage_control_test tests/storage_control_test.cpp
        adapters/kde/native/storage/storageparser.cpp)
    target_include_directories(storage_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(storage_control_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus KF6::ConfigCore KF6::CoreAddons)
    add_test(NAME storage_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:storage_control_test>)
    set_tests_properties(storage_control PROPERTIES TIMEOUT 45)
    add_executable(telemetry_parser_test tests/telemetry_parser_test.cpp
        adapters/kde/native/telemetry/telemetryparser.cpp)
    target_include_directories(telemetry_parser_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(telemetry_parser_test PRIVATE Qt6::Test Qt6::Core)
    add_test(NAME telemetry_parser COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:telemetry_parser_test>)
    set_tests_properties(telemetry_parser PROPERTIES TIMEOUT 45)
    add_executable(energy_control_test tests/energy_control_test.cpp
        adapters/kde/native/power/energyparser.cpp)
    target_include_directories(energy_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(energy_control_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus)
    add_test(NAME energy_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:energy_control_test>)
    set_tests_properties(energy_control PROPERTIES TIMEOUT 45)
    add_executable(night_light_control_test tests/night_light_control_test.cpp
        adapters/kde/native/brightness/nightlightcontrol.cpp)
    target_include_directories(night_light_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(night_light_control_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus Qt6::Qml KF6::ConfigCore)
    add_test(NAME night_light_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:night_light_control_test>)
    set_tests_properties(night_light_control PROPERTIES TIMEOUT 45)
    add_executable(screen_brightness_control_test tests/screen_brightness_control_test.cpp
        adapters/kde/native/brightness/screenbrightnesscontrol.cpp
        adapters/kde/native/brightness/keyboardbrightnesscontrol.cpp)
    target_include_directories(screen_brightness_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(screen_brightness_control_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus Qt6::Qml)
    add_test(NAME screen_brightness_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:screen_brightness_control_test>)
    set_tests_properties(screen_brightness_control PROPERTIES TIMEOUT 45)
    add_executable(holiday_provider_test tests/holiday_provider_test.cpp
        adapters/kde/native/calendar/holidayprovider.cpp)
    target_include_directories(holiday_provider_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(holiday_provider_test PRIVATE Qt6::Test Qt6::Core Qt6::Qml KF6::Holidays)
    add_test(NAME holiday_provider COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:holiday_provider_test>)
    set_tests_properties(holiday_provider PROPERTIES TIMEOUT 45)
    add_executable(audio_device_observer_test tests/audio_device_observer_test.cpp
        adapters/kde/native/media/audiodeviceobserver.cpp)
    target_include_directories(audio_device_observer_test PRIVATE ${CMAKE_SOURCE_DIR} ${PUNCHI_NATIVE_INCLUDE_DIRS})
    target_link_libraries(audio_device_observer_test PRIVATE Qt6::Test Qt6::Core Qt6::Qml)
    if(PipeWire_FOUND)
        target_compile_definitions(audio_device_observer_test PRIVATE PUNCHI_HAS_PIPEWIRE)
        target_link_libraries(audio_device_observer_test PRIVATE PkgConfig::PipeWire)
    endif()
    add_test(NAME audio_device_observer COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:audio_device_observer_test>)
    set_tests_properties(audio_device_observer PROPERTIES TIMEOUT 30)
    add_executable(audio_equalizer_control_test tests/audio_equalizer_control_test.cpp
        adapters/kde/native/media/audioequalizercontrol.cpp
        adapters/kde/native/media/punchisoundtransition.h
        adapters/kde/native/media/punchisoundstream.h adapters/kde/native/media/punchisoundstream.cpp
        adapters/kde/native/media/punchisounddsp.cpp)
    target_include_directories(audio_equalizer_control_test PRIVATE ${CMAKE_SOURCE_DIR} ${PUNCHI_NATIVE_INCLUDE_DIRS})
    target_link_libraries(audio_equalizer_control_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus Qt6::Qml)
    if(PipeWire_FOUND)
        target_compile_definitions(audio_equalizer_control_test PRIVATE PUNCHI_HAS_PIPEWIRE)
        target_link_libraries(audio_equalizer_control_test PRIVATE PkgConfig::PipeWire)
    endif()
    add_test(NAME audio_equalizer_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:audio_equalizer_control_test>)
    set_tests_properties(audio_equalizer_control PROPERTIES TIMEOUT 30)
    add_executable(punchisound_dsp_test tests/punchisound_dsp_test.cpp
        adapters/kde/native/media/punchisoundtransition.h
        adapters/kde/native/media/punchisounddsp.cpp)
    target_include_directories(punchisound_dsp_test PRIVATE ${CMAKE_SOURCE_DIR} ${PUNCHI_NATIVE_INCLUDE_DIRS})
    target_link_libraries(punchisound_dsp_test PRIVATE Qt6::Test Qt6::Core)
    add_test(NAME punchisound_dsp COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:punchisound_dsp_test>)
    set_tests_properties(punchisound_dsp PROPERTIES TIMEOUT 30)
    add_executable(kde_tool_launcher_test tests/kde_tool_launcher_test.cpp
        adapters/kde/native/desktop/kdetoollauncher.cpp)
    target_include_directories(kde_tool_launcher_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(kde_tool_launcher_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus)
    add_test(NAME kde_tool_launcher COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:kde_tool_launcher_test>)
    set_tests_properties(kde_tool_launcher PROPERTIES TIMEOUT 45)
    add_executable(wifi_connector_test tests/wifi_connector_test.cpp
        adapters/kde/native/desktop/wificonnector.cpp
        adapters/kde/native/desktop/networkradiocontrol.cpp)
    target_include_directories(wifi_connector_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(wifi_connector_test PRIVATE Qt6::Test Qt6::Core Qt6::DBus Qt6::Qml)
    add_test(NAME wifi_connector COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:wifi_connector_test>)
    set_tests_properties(wifi_connector PROPERTIES TIMEOUT 45)
    add_executable(runtime_memory_control_test tests/runtime_memory_control_test.cpp
        adapters/kde/native/desktop/runtimememorycontrol.cpp)
    target_include_directories(runtime_memory_control_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(runtime_memory_control_test PRIVATE Qt6::Test Qt6::Core Qt6::Gui Qt6::Qml)
    add_test(NAME runtime_memory_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} -- $<TARGET_FILE:runtime_memory_control_test>)
    set_tests_properties(runtime_memory_control PROPERTIES TIMEOUT 45)
    add_executable(spectrum_analyzer_test tests/spectrum_analyzer_test.cpp
        adapters/kde/native/media/spectrumanalyzer.cpp)
    target_include_directories(spectrum_analyzer_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(spectrum_analyzer_test PRIVATE Qt6::Test Qt6::Core)
    add_test(NAME spectrum_analyzer COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:spectrum_analyzer_test>)
    set_tests_properties(spectrum_analyzer PROPERTIES TIMEOUT 45)
    add_executable(weather_parser_test tests/weather_parser_test.cpp
        adapters/kde/native/weather/weatherparser.cpp)
    target_include_directories(weather_parser_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(weather_parser_test PRIVATE Qt6::Test Qt6::Core)
    add_test(NAME weather_parser COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:weather_parser_test>)
    set_tests_properties(weather_parser PROPERTIES TIMEOUT 45)
    add_executable(system_tray_host_test tests/system_tray_host_test.cpp
        adapters/kde/native/tray/trayparser.cpp
        adapters/kde/native/tray/systemtrayitemmodel.cpp
        adapters/kde/native/tray/systemtrayhostcontrol.cpp
        adapters/kde/native/tray/systemtraymenu.cpp)
    target_include_directories(system_tray_host_test PRIVATE ${CMAKE_SOURCE_DIR}
        ${CMAKE_SOURCE_DIR}/adapters/kde/native)
    target_link_libraries(system_tray_host_test PRIVATE Qt6::Test Qt6::Gui Qt6::DBus Qt6::Qml)
    add_test(NAME system_tray_host COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:system_tray_host_test>)
    set_tests_properties(system_tray_host PROPERTIES TIMEOUT 45)
    add_executable(running_state_test tests/running_state_test.cpp adapters/kde/native/applications/runningapplications.cpp
        adapters/kde/native/windows/windowvisibilitystate.cpp adapters/kde/native/windows/windowactivation.cpp
        adapters/kde/native/windows/thumbnailimageprovider.cpp)
    target_include_directories(running_state_test PRIVATE ${CMAKE_SOURCE_DIR})
    target_link_libraries(running_state_test PRIVATE Qt6::Test Qt6::Gui Qt6::Qml Qt6::Quick KF6::Service)
    target_link_libraries(running_state_test PRIVATE punchi_task_identity)
    target_compile_definitions(running_state_test PRIVATE PUNCHI_TEST_BACKEND="$<TARGET_FILE:punchi-window-state>")
    add_executable(audio_mixer_test tests/audio_mixer_test.cpp
        adapters/kde/native/desktop/audiomixer.h adapters/kde/native/desktop/audiomixer.cpp)
    target_link_libraries(audio_mixer_test PRIVATE Qt6::Test Qt6::Quick Qt6::Qml)
    add_test(NAME audio_mixer COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} -- $<TARGET_FILE:audio_mixer_test>)
    set_tests_properties(audio_mixer PROPERTIES TIMEOUT 45)
    find_program(QMLLINT_EXECUTABLE NAMES qmllint qmllint6
        HINTS /usr/lib64/qt6/bin /usr/lib/qt6/bin REQUIRED)
    find_program(QMLTESTRUNNER_EXECUTABLE NAMES qmltestrunner qmltestrunner6
        HINTS /usr/lib64/qt6/bin /usr/lib/qt6/bin REQUIRED)

    add_test(NAME qml_lint COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/validate-qml.py ${QMLLINT_EXECUTABLE})
    set_tests_properties(qml_lint PROPERTIES ENVIRONMENT "PUNCHI_BUILD_DIR=${CMAKE_BINARY_DIR}")
    add_test(NAME dock_components COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --deadline 180 --
        ${QMLTESTRUNNER_EXECUTABLE} -input ${CMAKE_SOURCE_DIR}/tests/qml)
    add_test(NAME folder_container COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/folder_container_test.py ${QMLTESTRUNNER_EXECUTABLE})
    set_tests_properties(folder_container PROPERTIES TIMEOUT 45)
    add_test(NAME autohide_edge COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} -- $<TARGET_FILE:autohide_edge_test>)
    set_tests_properties(autohide_edge PROPERTIES TIMEOUT 45)
    add_test(NAME profile_file COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} -- $<TARGET_FILE:profile_file_test>)
    set_tests_properties(profile_file PROPERTIES TIMEOUT 45)
    find_program(QUICKSHELL_EXECUTABLE NAMES qs REQUIRED)
    find_program(DBUS_RUN_SESSION_EXECUTABLE NAMES dbus-run-session REQUIRED)
    add_test(NAME autostart_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/autostart_runtime_test.py ${QUICKSHELL_EXECUTABLE})
    add_test(NAME icon_theme_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/icon_theme_runtime_test.py)
    set_tests_properties(icon_theme_runtime PROPERTIES TIMEOUT 45)
    add_test(NAME vertical_dock_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/vertical_dock_runtime_test.py)
    set_tests_properties(vertical_dock_runtime PROPERTIES TIMEOUT 45)
    add_test(NAME tooltip_theme_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/tooltip_theme_runtime_test.py)
    set_tests_properties(tooltip_theme_runtime PROPERTIES TIMEOUT 45)
    add_test(NAME dock_context_legibility COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/dock_context_legibility_test.py)
    set_tests_properties(dock_context_legibility PROPERTIES TIMEOUT 45)
    add_test(NAME trash_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/trash_runtime_test.py)
    set_tests_properties(trash_runtime PROPERTIES TIMEOUT 45)
    add_test(NAME audio_preferences_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/audio_preferences_runtime_test.py)
    set_tests_properties(audio_preferences_runtime PROPERTIES TIMEOUT 45)
    add_test(NAME clipboard_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/clipboard_runtime_test.py)
    set_tests_properties(clipboard_runtime PROPERTIES TIMEOUT 45)
    add_test(NAME dnd_state COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/dnd_state_test.py)
    set_tests_properties(dnd_state PROPERTIES TIMEOUT 45)
    add_test(NAME notification_fallback COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/notification_fallback_test.py)
    set_tests_properties(notification_fallback PROPERTIES TIMEOUT 45)
    add_test(NAME energy_state COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/energy_state_test.py)
    set_tests_properties(energy_state PROPERTIES TIMEOUT 45)
    add_test(NAME topbar_media_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/topbar_media_runtime_test.py)
    set_tests_properties(topbar_media_runtime PROPERTIES TIMEOUT 45)
    add_test(NAME adapter_contract COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/adapter_contract_runtime_test.py)
    set_tests_properties(adapter_contract PROPERTIES TIMEOUT 45)
    add_test(NAME application_media COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/media_runtime_test.py)
    set_tests_properties(application_media PROPERTIES TIMEOUT 45)
    add_test(NAME window_activation COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:window_activation_test>)
    set_tests_properties(window_activation PROPERTIES TIMEOUT 45)
    add_test(NAME kwin_minimize_effect COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:kwin_minimize_effect_test>)
    set_tests_properties(kwin_minimize_effect PROPERTIES TIMEOUT 45)
    add_test(NAME kwin_radial_switcher COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:kwin_radial_switcher_test>)
    set_tests_properties(kwin_radial_switcher PROPERTIES TIMEOUT 45)
    add_test(NAME radial_package COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/radial_package_test.py)
    set_tests_properties(radial_package PROPERTIES TIMEOUT 45)
    add_test(NAME radial_install COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/radial_install_test.py ${CMAKE_BINARY_DIR})
    set_tests_properties(radial_install PROPERTIES TIMEOUT 45)
    add_test(NAME kwin_tiling_editor COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:kwin_tiling_editor_test>)
    set_tests_properties(kwin_tiling_editor PROPERTIES TIMEOUT 45)
    add_test(NAME virtual_desktop_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:virtual_desktop_control_test>)
    set_tests_properties(virtual_desktop_control PROPERTIES TIMEOUT 45)
    add_test(NAME keyboard_layout_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:keyboard_layout_control_test>)
    set_tests_properties(keyboard_layout_control PROPERTIES TIMEOUT 45)
    add_test(NAME kde_connect_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:kde_connect_control_test>)
    set_tests_properties(kde_connect_control PROPERTIES TIMEOUT 45)
    add_test(NAME plasma_vault_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:plasma_vault_control_test>)
    set_tests_properties(plasma_vault_control PROPERTIES TIMEOUT 45)
    add_test(NAME camera_monitor_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:camera_monitor_control_test>)
    set_tests_properties(camera_monitor_control PROPERTIES TIMEOUT 45)
    add_test(NAME printer_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:printer_control_test>)
    set_tests_properties(printer_control PROPERTIES TIMEOUT 45)
    add_test(NAME keyboard_locks_control COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        $<TARGET_FILE:keyboard_locks_control_test>)
    set_tests_properties(keyboard_locks_control PROPERTIES TIMEOUT 45)
    add_test(NAME window_activation_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/window_activation_runtime_test.py)
    set_tests_properties(window_activation_runtime PROPERTIES TIMEOUT 45)
    add_test(NAME window_models COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py $<TARGET_FILE:window_models_test>)
    set_tests_properties(window_models PROPERTIES TIMEOUT 45)
    add_test(NAME running_state COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${DBUS_RUN_SESSION_EXECUTABLE} -- $<TARGET_FILE:running_state_test>)
    add_test(NAME running_marker_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${DBUS_RUN_SESSION_EXECUTABLE} -- ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/running_marker_runtime_test.py)
    add_test(NAME window_dodge_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/scripts-dev/run-private-bus.py
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/window_dodge_runtime_test.py)
    set_tests_properties(window_dodge_runtime PROPERTIES TIMEOUT 45)
    add_test(NAME launch_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${DBUS_RUN_SESSION_EXECUTABLE} -- ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/launch_runtime_test.py)
    add_test(NAME popup_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/popup_runtime_test.py)
    add_test(NAME recent_documents COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${DBUS_RUN_SESSION_EXECUTABLE} -- ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/recent_runtime_test.py)
    add_test(NAME places_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${DBUS_RUN_SESSION_EXECUTABLE} -- ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/places_runtime_test.py)
    add_test(NAME application_items COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${DBUS_RUN_SESSION_EXECUTABLE} -- ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/application_items_test.py)
    add_test(NAME settings_theme_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${DBUS_RUN_SESSION_EXECUTABLE} -- ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/settings_theme_runtime_test.py)
    add_test(NAME profile_exchange COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/profile_exchange_runtime_test.py)
    set_tests_properties(profile_exchange PROPERTIES TIMEOUT 45)
    add_test(NAME settings_store_legacy COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/settings_store_legacy_test.py)
    set_tests_properties(settings_store_legacy PROPERTIES TIMEOUT 45)
    add_test(NAME settings_store_utf8 COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/settings_store_utf8_test.py)
    set_tests_properties(settings_store_utf8 PROPERTIES TIMEOUT 60)
    add_test(NAME configuration_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${DBUS_RUN_SESSION_EXECUTABLE} -- ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/configuration_runtime_test.py)
    add_test(NAME placement_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
        ${DBUS_RUN_SESSION_EXECUTABLE} -- ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/placement_runtime_test.py)
    add_test(NAME settings_reload COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --session --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/settings_reload_test.py)
    add_test(NAME dnd_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --session --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/dnd_runtime_test.py)
    set_tests_properties(dnd_runtime PROPERTIES TIMEOUT 60)
    add_test(NAME brightness_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --session --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/brightness_runtime_test.py)
    set_tests_properties(brightness_runtime PROPERTIES TIMEOUT 60)
    add_test(NAME energy_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --session --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/energy_runtime_test.py)
    set_tests_properties(energy_runtime PROPERTIES TIMEOUT 60)
    add_test(NAME topbar_runtime COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --session --
        ${Python3_EXECUTABLE} ${CMAKE_SOURCE_DIR}/tests/topbar_runtime_test.py)
    set_tests_properties(topbar_runtime PROPERTIES TIMEOUT 60)
    add_test(NAME window_capability COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/window_capability_test.py)
    add_test(NAME project_foundation COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/foundation_test.py)
    add_test(NAME motion_contract COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/motion_test.py)
    set_tests_properties(motion_contract PROPERTIES TIMEOUT 45)
    add_test(NAME architecture_contract COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/architecture_test.py)
    add_test(NAME settings_persistence_contract COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/settings_persistence_test.py)
    add_test(NAME component_naming COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/naming_test.py)
    add_test(NAME project_version COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/check-version.py)
    add_test(NAME changelog_contract COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/changelog_test.py)
    add_test(NAME emphasis_contract COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/check-emphasis.py)
    add_test(NAME test_timing_contract COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/test_timing_test.py)
    add_test(NAME flaky_quarantine COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/scripts-dev/check-flaky-quarantine.py)
    add_test(NAME user_setup_scripts COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/user_setup_scripts_test.py)
    add_test(NAME build_dir_ownership COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/build_dir_ownership_test.py)
    add_test(NAME build_selection COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/build_selection_test.py)
    set_tests_properties(build_selection PROPERTIES TIMEOUT 45)
    add_test(NAME shell_removal COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/shell_removal_test.py)
    add_test(NAME user_setup_install COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/user_setup_install_test.py)
    add_test(NAME cmake_install COMMAND ${Python3_EXECUTABLE}
        ${CMAKE_SOURCE_DIR}/tests/cmake_install_test.py ${CMAKE_BINARY_DIR})
    set_tests_properties(qml_lint dock_components launch_runtime popup_runtime recent_documents places_runtime application_items settings_theme_runtime configuration_runtime placement_runtime running_state running_marker_runtime settings_reload window_capability project_foundation architecture_contract settings_persistence_contract component_naming user_setup_scripts build_dir_ownership shell_removal autostart_runtime recent_applications_model recent_applications_tracking PROPERTIES TIMEOUT 45)
    # The aggregate QML tree (79 test files) legitimately takes over 100 s on
    # shared CI hosts; give the runner and CTest headroom without hiding a hang.
    set_tests_properties(dock_components PROPERTIES TIMEOUT 210)
    # setup.sh --install configures and builds build/build-<distro> from scratch
    # in CI (~130-200 s on shared runners), so keep CTest's timeout above the
    # 240 s install subprocess budget plus uninstall checks.
    set_tests_properties(user_setup_install PROPERTIES TIMEOUT 300)
    set_tests_properties(cmake_install PROPERTIES TIMEOUT 180)

    # `unit` and `qml` run without a compositor; `qml` also covers the Quickshell
    # probes that load the shell offscreen. `session` is reserved for the probes
    # that pass `run-isolated.py --session`, need a live Plasma/KWin Wayland
    # session and are never selected by CI.
    set(PUNCHI_QML_TESTS
        qml_lint
        dock_components
        radial_package
        folder_container
        dock_context_legibility
        autostart_runtime
        icon_theme_runtime
        vertical_dock_runtime
        tooltip_theme_runtime
        trash_runtime
        window_activation_runtime
        running_marker_runtime
        window_dodge_runtime
        launch_runtime
        popup_runtime
        places_runtime
        settings_theme_runtime
        configuration_runtime
        placement_runtime
    )
    # Union nests the combo list inside a ScrollView, unlike the Basic CI style.
    if(EXISTS "${QT6_INSTALL_PREFIX}/${QT6_INSTALL_QML}/org/kde/union/qmldir")
        add_test(NAME eq_preset_union COMMAND ${Python3_EXECUTABLE}
            ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --
            ${CMAKE_COMMAND} -E env QT_QUICK_CONTROLS_STYLE=org.kde.union
            ${QMLTESTRUNNER_EXECUTABLE} -input ${CMAKE_SOURCE_DIR}/tests/qml/tst_dashboard_eq.qml
            DashboardAudioEqualizer::test_presetDropdownScrollsAndKeepsBandsVisible)
        set_tests_properties(eq_preset_union PROPERTIES TIMEOUT 30)
        list(APPEND PUNCHI_QML_TESTS eq_preset_union)
    endif()
    set(PUNCHI_UNIT_TESTS
        motion_contract
        test_timing_contract
        flaky_quarantine
        folder_contents
        folder_prefetch
        desktop_launcher_drop
        trash_state
        update_state
        task_identity
        dock_applications
        application_catalog
        recent_applications_model
        icon_theme_catalog
        recent_applications_tracking
        autohide_edge
        profile_file
        translation_controller
        localization_contract
        distribution_info
        telemetry_parser
        weather_parser
        spectrum_analyzer
        audio_device_observer
        audio_equalizer_control
        punchisound_dsp
        system_tray_host
        storage_control
        energy_control
        night_light_control
        kde_tool_launcher
        wifi_connector
        runtime_memory_control
        dnd_state
        notification_fallback
        energy_state
        clipboard_runtime
        audio_preferences_runtime
        audio_mixer
        topbar_media_runtime
        adapter_contract
        application_media
        window_activation
        kwin_minimize_effect
        kwin_radial_switcher
        radial_install
        kwin_tiling_editor
        virtual_desktop_control
        screen_brightness_control
        holiday_provider
        keyboard_layout_control
        kde_connect_control
        plasma_vault_control
        camera_monitor_control
        printer_control
        keyboard_locks_control
        menu_shortcut_controller
        global_shortcut_hints
        window_models
        running_state
        recent_documents
        application_items
        window_capability
        project_foundation
        architecture_contract
        settings_persistence_contract
        component_naming
        project_version
        changelog_contract
        emphasis_contract
        profile_exchange
        settings_store_legacy
        settings_store_utf8
        user_setup_scripts
        build_dir_ownership
        build_selection
        shell_removal
        user_setup_install
        cmake_install
    )
    if(PipeWire_FOUND)
        add_test(NAME punchisound_routing COMMAND ${Python3_EXECUTABLE}
            ${CMAKE_SOURCE_DIR}/scripts-dev/run-isolated.py --build-dir ${CMAKE_BINARY_DIR} --deadline 25 --
            dbus-run-session -- bash ${CMAKE_SOURCE_DIR}/tests/punchisound_routing_test.sh ${QMLTESTRUNNER_EXECUTABLE})
        set_tests_properties(punchisound_routing PROPERTIES LABELS session TIMEOUT 35)
    endif()
    set(PUNCHI_SESSION_TESTS
        settings_reload
        topbar_runtime
        brightness_runtime
        energy_runtime
        dnd_runtime
    )
    set_tests_properties(${PUNCHI_QML_TESTS} PROPERTIES LABELS qml)
    set_tests_properties(${PUNCHI_UNIT_TESTS} PROPERTIES LABELS unit)
    set_tests_properties(${PUNCHI_SESSION_TESTS} PROPERTIES LABELS session)
endif()

set(CPACK_PACKAGE_NAME "punchi-dock-quickshell")
set(CPACK_PACKAGE_VENDOR "PunchiSoft")
set(CPACK_PACKAGE_VERSION "${PUNCHI_DISPLAY_VERSION}")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "Animated dock for KDE Plasma built with Quickshell")
set(CPACK_RESOURCE_FILE_LICENSE "${CMAKE_SOURCE_DIR}/LICENSE")
set(CPACK_PACKAGE_DIRECTORY "${CMAKE_BINARY_DIR}")
set(CPACK_GENERATOR "TGZ")
include(CPack)
