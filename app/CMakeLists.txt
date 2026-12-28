cmake_minimum_required(VERSION 3.22)

file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/../Cargo.toml" version_line REGEX "^version = ")
string(REGEX REPLACE "^version = \"([^\"]+).*" "\\1" ATHENA_VERSION "${version_line}")
# CMake's own version has no place for "-rc1".
string(REGEX MATCH "^[0-9.]+" version_number "${ATHENA_VERSION}")
project(Athena VERSION ${version_number} LANGUAGES CXX)

if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE RelWithDebInfo)
endif()
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
include(GNUInstallDirs)

# Debian 13's Qt and KDE Frameworks are the oldest supported.
set(QT_MIN 6.8)
set(KF_MIN 6.13)
find_package(Qt6 ${QT_MIN} REQUIRED COMPONENTS Core DBus Gui Qml Quick QuickControls2 Test Widgets)
foreach(framework ColorScheme Config CoreAddons DBusAddons I18n IconThemes KIO Notifications Service StatusNotifierItem WindowSystem)
    find_package(KF6${framework} ${KF_MIN} REQUIRED)
endforeach()
# Only used from QML.
find_package(KF6Kirigami ${KF_MIN} REQUIRED)
# Icons for desktops without the Breeze icon theme.
find_package(KF6BreezeIcons ${KF_MIN})
qt_standard_project_setup(REQUIRES ${QT_MIN})
qt_policy(SET QTP0001 NEW)
qt_policy(SET QTP0004 NEW)

# The Rust service layer. Cargo decides what's out of date.
find_program(CARGO cargo REQUIRED)
set(CARGO_DIR "${CMAKE_BINARY_DIR}/cargo")
if(CMAKE_BUILD_TYPE STREQUAL "Debug")
    set(CARGO_PROFILE debug)
else()
    set(CARGO_PROFILE release)
    set(CARGO_FLAGS --release)
endif()
set(BRIDGE_LIBRARY "${CARGO_DIR}/${CARGO_PROFILE}/libathena_bridge.a")
add_custom_target(athena_bridge_build
    COMMAND ${CMAKE_COMMAND} -E env "CARGO_TARGET_DIR=${CARGO_DIR}" ${CARGO} build --locked -p athena-bridge ${CARGO_FLAGS}
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/.."
    BYPRODUCTS "${BRIDGE_LIBRARY}"
    USES_TERMINAL)
add_library(athena_bridge STATIC IMPORTED)
set_target_properties(athena_bridge PROPERTIES IMPORTED_LOCATION "${BRIDGE_LIBRARY}")
add_dependencies(athena_bridge athena_bridge_build)

# Everything but main(), shared with the tests.
file(GLOB QML_FILES RELATIVE "${CMAKE_CURRENT_SOURCE_DIR}" CONFIGURE_DEPENDS qml/*.qml qml/*/*.qml)
set_source_files_properties(qml/Style.qml qml/Nav.qml qml/Collections.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
foreach(file ${QML_FILES})
    string(REGEX REPLACE "^qml/" "" alias "${file}")
    set_source_files_properties(${file} PROPERTIES QT_RESOURCE_ALIAS "${alias}")
endforeach()
qt_add_library(athena_app STATIC)
qt_add_qml_module(athena_app
    URI io.github.niruxx.athena
    VERSION 1.0
    # Not IMPORTS: that would put Kirigami's own Settings next to Athena's.
    DEPENDENCIES org.kde.kirigami
    QML_FILES ${QML_FILES}
    SOURCES
        src/application.cpp src/application.h
        src/background.cpp src/background.h
        src/bridge.cpp src/bridge.h
        src/desktopindex.cpp src/desktopindex.h
        src/imageprovider.cpp src/imageprovider.h
        src/recordmodel.cpp src/recordmodel.h
        src/request.cpp src/request.h
        src/settings.cpp src/settings.h
        src/store.cpp src/store.h
        src/transactions.cpp src/transactions.h
        src/windowframe.cpp src/windowframe.h)
target_include_directories(athena_app PUBLIC src)
target_compile_definitions(athena_app PUBLIC QT_NO_CAST_FROM_ASCII TRANSLATION_DOMAIN="athena" ATHENA_VERSION="${ATHENA_VERSION}")
target_compile_options(athena_app PRIVATE -Wall -Wextra)
target_link_libraries(athena_app PUBLIC athena_bridge
    Qt6::Core Qt6::DBus Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Widgets
    KF6::ColorScheme KF6::ConfigCore KF6::ConfigGui KF6::CoreAddons KF6::DBusAddons KF6::I18n KF6::I18nQml KF6::IconThemes
    KF6::KIOGui KF6::Notifications KF6::Service KF6::StatusNotifierItem KF6::WindowSystem ${CMAKE_DL_LIBS})
if(TARGET KF6::BreezeIcons)
    target_link_libraries(athena_app PUBLIC KF6::BreezeIcons)
    target_compile_definitions(athena_app PUBLIC HAVE_BREEZE_ICONS)
endif()

qt_add_executable(athena src/main.cpp)
qt_add_resources(athena data PREFIX /athena BASE data FILES data/Athena.colors)
qt_add_resources(athena icons PREFIX /athena BASE ../data/icons FILES ../data/icons/io.github.niruxx.Athena.svg)
target_link_libraries(athena PRIVATE athena_app athena_appplugin)

enable_testing()
add_subdirectory(tests)

# Installing: one script lays out files the same way for every package.
set(APP_ID io.github.niruxx.Athena)
set(DATA "${CMAKE_CURRENT_SOURCE_DIR}/../data")
install(TARGETS athena RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES "${DATA}/${APP_ID}.desktop" DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES "${DATA}/${APP_ID}.metainfo.xml" DESTINATION ${CMAKE_INSTALL_DATADIR}/metainfo)
install(FILES "${DATA}/icons/${APP_ID}.svg" DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
foreach(size 64 128 256)
    install(FILES "${DATA}/icons/icon-${size}.png" DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/${size}x${size}/apps RENAME ${APP_ID}.png)
endforeach()
install(FILES data/athena.notifyrc DESTINATION ${CMAKE_INSTALL_DATADIR}/knotifications6)
# The GTK version's settings schema, so its settings can still be read once
# and imported on systems without the dconf tool.
install(FILES "${DATA}/${APP_ID}.gschema.xml" DESTINATION ${CMAKE_INSTALL_DATADIR}/glib-2.0/schemas)
find_program(MSGFMT msgfmt REQUIRED)
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/po/LINGUAS" languages)
foreach(language ${languages})
    set(catalog "${CMAKE_BINARY_DIR}/locale/${language}/LC_MESSAGES/athena.mo")
    file(MAKE_DIRECTORY "${CMAKE_BINARY_DIR}/locale/${language}/LC_MESSAGES")
    add_custom_command(OUTPUT "${catalog}"
        COMMAND ${MSGFMT} --check "${CMAKE_CURRENT_SOURCE_DIR}/po/${language}.po" -o "${catalog}"
        DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/po/${language}.po")
    list(APPEND catalogs "${catalog}")
    install(FILES "${catalog}" DESTINATION ${CMAKE_INSTALL_LOCALEDIR}/${language}/LC_MESSAGES)
endforeach()
add_custom_target(translations ALL DEPENDS ${catalogs})
