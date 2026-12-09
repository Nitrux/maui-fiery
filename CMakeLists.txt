cmake_minimum_required(VERSION 3.16)

# ── Widevine / DRM build requirement ─────────────────────────────────────────
# Widevine CDM decrypts the stream, but Qt WebEngine must also be able to
# *decode* the resulting video.  Streaming services (Netflix, Spotify, etc.)
# always deliver DRM content in H.264/AAC, which are proprietary codecs.
# If the Qt WebEngine library in use was NOT built with proprietary-codec
# support (-webengine-proprietary-codecs), Widevine will load but video will
# not play.  Most Debian/Ubuntu-derived distro packages ship with proprietary
# codecs enabled; verify with:
#   strings $(qmake6 -query QT_INSTALL_LIBS)/libQt6WebEngineCore.so.6 | grep -i h264
# If building Qt from source, configure the qtwebengine module with:
#   -webengine-proprietary-codecs
# ─────────────────────────────────────────────────────────────────────────────

set(FIERY_VERSION 4.0.5)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

include(CheckCXXCompilerFlag)
if(NOT CMAKE_CROSSCOMPILING)
    string(TOLOWER "${CMAKE_HOST_SYSTEM_PROCESSOR}" _host_processor)
    if(_host_processor MATCHES "^(x86_64|amd64)$")
        check_cxx_compiler_flag("-march=x86-64-v3" FIERY_HAS_X86_64_V3)
        if(FIERY_HAS_X86_64_V3)
            add_compile_options($<$<CONFIG:Release>:-march=x86-64-v3>
                                $<$<CONFIG:Release>:-O3>)
        endif()
    endif()
endif()

set(CMAKE_INCLUDE_CURRENT_DIR ON)

set(CMAKE_AUTOUIC ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

project(fiery VERSION ${FIERY_VERSION})

if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    set(CMAKE_INSTALL_PREFIX "/usr" CACHE PATH "Install path prefix" FORCE)
endif()

include_directories("${CMAKE_CURRENT_BINARY_DIR}")

if(UNIX)
    execute_process(
        COMMAND locale charmap
        OUTPUT_VARIABLE _fiery_locale_charmap
        OUTPUT_STRIP_TRAILING_WHITESPACE
        ERROR_QUIET)
    if(NOT _fiery_locale_charmap MATCHES "UTF-8")
        set(ENV{LC_ALL} "C.UTF-8")
        set_property(GLOBAL PROPERTY RULE_LAUNCH_CUSTOM
            "${CMAKE_COMMAND} -E env LC_ALL=C.UTF-8")
    endif()
endif()

if(NOT CMAKE_SYSTEM_NAME STREQUAL "Linux")
    message(FATAL_ERROR "This project supports Linux only.")
endif()


set(QT_MAJOR_VERSION 6)

set(REQUIRED_QT_VERSION 6.9)
set(REQUIRED_KF_VERSION 6.13.0)
set(REQUIRED_MAUIKIT_VERSION 4.0.5)

find_package(ECM ${REQUIRED_KF_VERSION} REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake" ${ECM_MODULE_PATH})

if(UNIX AND NOT APPLE AND NOT ANDROID)
    include(KDEInstallDirs)
    include(KDECMakeSettings)
endif()

include(KDECompilerSettings NO_POLICY_SCOPE)
include(KDEClangFormat)
include(ECMSetupVersion)
include(ECMSourceVersionControl)
include(FeatureSummary)

find_package(Qt6 ${REQUIRED_QT_VERSION} REQUIRED NO_MODULE COMPONENTS Widgets Qml Sql Network DBus)
find_package(KF6 ${REQUIRED_KF_VERSION} REQUIRED COMPONENTS I18n CoreAddons Notifications)

find_package(Qt6WebEngineCore REQUIRED)
find_package(Qt6WebEngineQuick REQUIRED)

set(QT_NO_PRIVATE_MODULE_WARNING ON CACHE BOOL
    "MauiKit uses Qt's private WaylandClient API" FORCE)
find_package(MauiKit4 ${REQUIRED_MAUIKIT_VERSION} REQUIRED COMPONENTS FileBrowsing)
find_package(MauiKitAccounts4 ${REQUIRED_MAUIKIT_VERSION} REQUIRED)

if(${ECM_SOURCE_UNDER_VERSION_CONTROL})
    execute_process(
        COMMAND git rev-parse --abbrev-ref HEAD
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        OUTPUT_VARIABLE GIT_BRANCH
        OUTPUT_STRIP_TRAILING_WHITESPACE)

    # Get the latest abbreviated commit hash of the working branch
    execute_process(
        COMMAND git log -1 --format=%h
        WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
        OUTPUT_VARIABLE GIT_COMMIT_HASH
        OUTPUT_STRIP_TRAILING_WHITESPACE)

    add_definitions(-DGIT_COMMIT_HASH="${GIT_COMMIT_HASH}")
    add_definitions(-DGIT_BRANCH="${GIT_BRANCH}")

else()
    add_definitions(-DGIT_COMMIT_HASH="${FIERY_VERSION}")
    add_definitions(-DGIT_BRANCH="Stable")
endif()

ecm_setup_version(${FIERY_VERSION}
    VARIABLE_PREFIX FIERY
    VERSION_HEADER "${CMAKE_CURRENT_BINARY_DIR}/fiery_version.h")

if (QT_KNOWN_POLICY_QTP0001)
    qt_policy(SET QTP0001 NEW)
endif()

if (QT_KNOWN_POLICY_QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

add_subdirectory(src)

ki18n_install(po)

install(TARGETS ${PROJECT_NAME} ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES org.maui.fiery.desktop DESTINATION ${KDE_INSTALL_APPDIR})
install(FILES org.maui.fiery.metainfo.xml DESTINATION ${KDE_INSTALL_METAINFODIR})
install(FILES src/fiery.notifyrc DESTINATION ${KDE_INSTALL_KNOTIFYRCDIR})

feature_summary(WHAT ALL   FATAL_ON_MISSING_REQUIRED_PACKAGES)
file(GLOB_RECURSE ALL_CLANG_FORMAT_SOURCE_FILES *.cpp *.h)
kde_clang_format(${ALL_CLANG_FORMAT_SOURCE_FILES})

if(NOT TARGET uninstall)
    configure_file(
        "${CMAKE_CURRENT_SOURCE_DIR}/cmake_uninstall.cmake.in"
        "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake"
        IMMEDIATE
        @ONLY)

    add_custom_target(uninstall
        COMMAND ${CMAKE_COMMAND} -P "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake")
endif()

# Generated translation catalogs.
include("${CMAKE_CURRENT_SOURCE_DIR}/translations/Translations.cmake" OPTIONAL)
