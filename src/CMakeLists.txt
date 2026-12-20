# Copyright 2018-2020 Camilo Higuita <milo.h@aol.com>
# Copyright 2018-2020 Nitrux Latinoamericana S.C.
#
# SPDX-License-Identifier: GPL-3.0-or-later
remove_definitions(-DQT_NO_CAST_FROM_ASCII -DQT_STRICT_ITERATORS -DQT_NO_CAST_FROM_BYTEARRAY -DQT_NO_URL_CAST_FROM_STRING)


set(fiery_SRCS
    main.cpp
    portalinhibit.cpp
    portalinhibit.h
    models/historymodel.cpp
    controllers/downloadsmanager.cpp
    controllers/dbactions.cpp
    db/db.cpp
    models/downloadsmodel.cpp
    models/bookmarksmodel.cpp
    controllers/surf.cpp
    controllers/fierywebprofile.cpp
    controllers/requestinterceptor.cpp
    controllers/passwordmanager.cpp
    controllers/widevineinstaller.cpp
    controllers/hyprlandworkspace.cpp)

# Download the Steven Black aggregated hosts blocklist at configure time.
# The file is placed in the build tree to avoid polluting the source tree.
# If the network is unavailable the built-in fallback list is copied instead.
set(_blocklist "${CMAKE_CURRENT_BINARY_DIR}/blocklist.txt")
if(NOT EXISTS "${_blocklist}")
    message(STATUS "Downloading Steven Black aggregated hosts blocklist...")
    file(DOWNLOAD
        "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts"
        "${_blocklist}"
        SHOW_PROGRESS
        TIMEOUT 30
        STATUS _dl_status)
    list(GET _dl_status 0 _dl_code)
    if(NOT _dl_code EQUAL 0)
        message(WARNING "Blocklist download failed (${_dl_status}); using built-in fallback.")
        configure_file("${CMAKE_CURRENT_SOURCE_DIR}/blocklist.txt" "${_blocklist}" COPYONLY)
    endif()
endif()

qt_add_resources(fiery_ASSETS
    assets.qrc)

qt_add_executable(${PROJECT_NAME}
    ${fiery_SRCS}
    ${fiery_ASSETS})

target_compile_definitions(${PROJECT_NAME} PRIVATE
    FIERY_UI_DIAGNOSTICS=$<BOOL:${FIERY_UI_DIAGNOSTICS}>)

set_target_properties(${PROJECT_NAME} PROPERTIES UNITY_BUILD ON)

# Bundle the downloaded blocklist. The target form of qt_add_resources is used
# here because the file lives in the build tree, not the source tree.
qt_add_resources(${PROJECT_NAME} "blocklist"
    PREFIX "/"
    BASE "${CMAKE_CURRENT_BINARY_DIR}"
    FILES "${_blocklist}")

qt_add_qml_module(${PROJECT_NAME} URI app.maui.fiery
    NO_PLUGIN
    RESOURCE_PREFIX /
    NO_IMPORT_SCAN
    QML_FILES
    main.qml
    views/widgets/SettingsDialog.qml
    views/widgets/ShortcutsDialog.qml
    views/browser/BrowserView.qml
    views/history/HistoryView.qml
    views/browser/BrowserLayout.qml
    views/browser/Browser.qml
    views/browser/WidevinePrompt.qml
    views/widgets/NavigationBar.qml
    views/widgets/BrowserTabViewButton.qml
    views/browser/ActionsMenu.qml
    views/home/HomeView.qml
    views/AppView.qml)

target_precompile_headers(${PROJECT_NAME} PRIVATE
    <QObject>
    <QString>
    <QUrl>
    <QVariantMap>
    <QSqlQuery>
    <QtWebEngineQuick/QQuickWebEngineProfile>)

target_link_libraries(${PROJECT_NAME}
    PRIVATE
    MauiKit4
    MauiKit4::Accounts
    MauiKit4::FileBrowsing
    Qt6::Widgets
    Qt6::Sql
    Qt6::Qml
    Qt6::Network
    Qt6::DBus
    KF6::I18n
    KF6::I18nQml
    KF6::CoreAddons
    KF6::Notifications

    Qt::WebEngineCore
    Qt::WebEngineQuick)

find_program(CARGO_EXECUTABLE cargo)
if(CARGO_EXECUTABLE AND NOT CMAKE_CROSSCOMPILING)
    find_package(Qt6 REQUIRED COMPONENTS Concurrent)
    set(filter_dir "${CMAKE_CURRENT_SOURCE_DIR}/adblock")
    set(filter_lib "${CMAKE_CURRENT_BINARY_DIR}/cargo/release/${CMAKE_STATIC_LIBRARY_PREFIX}fiery_adblock${CMAKE_STATIC_LIBRARY_SUFFIX}")
    add_custom_command(OUTPUT "${filter_lib}"
        COMMAND "${CARGO_EXECUTABLE}" build --release --locked
            --manifest-path "${filter_dir}/Cargo.toml"
            --target-dir "${CMAKE_CURRENT_BINARY_DIR}/cargo"
        DEPENDS adblock/Cargo.toml adblock/Cargo.lock adblock/lib.rs
        VERBATIM)
    add_custom_target(fiery_filters DEPENDS "${filter_lib}")
    add_dependencies(${PROJECT_NAME} fiery_filters)
    target_compile_definitions(${PROJECT_NAME} PRIVATE FIERY_ADBLOCK)
    target_link_libraries(${PROJECT_NAME} PRIVATE Qt6::Concurrent "${filter_lib}" ${CMAKE_DL_LIBS})
else()
    message(WARNING "Native Cargo build unavailable. Fiery will use hosts-only filtering.")
endif()
