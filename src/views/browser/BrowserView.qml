import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtWebEngine

import org.mauikit.controls as Maui

import org.maui.fiery as Fiery

import "../widgets"

Maui.Page
{
    id: control
    property bool privateMode: false

    background: null
    headerMargins: Maui.Style.contentMargins
    readonly property var activeView: privateMode ? _privateTabView : _browserListView

    property var currentTab: activeView.currentItem
    readonly property WebEngineView currentBrowser: currentTab && currentTab.currentItem ? currentTab.currentItem.webView : null
    readonly property bool webFullScreen: currentTab && currentTab.currentItem ? currentTab.currentItem._webFullScreen : false
    readonly property string currentPageUrl: currentBrowser ? currentBrowser.url.toString() : ""
    readonly property bool currentSiteAvailable: {
        const url = currentPageUrl.toLowerCase()
        return url.startsWith("http://") || url.startsWith("https://")
    }
    readonly property bool currentSiteHttps: currentPageUrl.toLowerCase().startsWith("https://")
    readonly property bool currentSiteSecure: currentSiteHttps && _surf.certificateValid
    readonly property string currentSiteName: {
        const separator = currentPageUrl.indexOf("://")
        const withoutScheme = separator >= 0 ? currentPageUrl.slice(separator + 3) : currentPageUrl
        const authority = withoutScheme.split("/")[0].split("?")[0].split("#")[0]
        return authority.split("@").pop().split(":")[0]
    }
    readonly property string currentSiteDomain: {
        const siteName = currentSiteName
        return siteName.toLowerCase().startsWith("www.") ? siteName.slice(4) : siteName
    }
    readonly property var listView: activeView
    property int count: activeView.count
    readonly property var model: activeView.contentModel
    property alias searchFieldVisible: control.footBar.visible
    property int _popupGeometryNudge: 0
    readonly property real _headerFootprint: root.visibility !== Window.FullScreen
                                           ? headBar.preferredHeight + headBar.topPadding + headBar.bottomPadding + headerMargins * 2
                                           : 0
    property bool _faviconRenderingEnabled: true

    // Closed-tabs stack is now persisted in RECENTLY_CLOSED via Fiery.DBActions.
    onSearchFieldVisibleChanged:
    {
        if(!searchFieldVisible && control.currentBrowser)
            control.currentBrowser.findText("")
    }
    onWidthChanged: _schedulePopupGeometryRefresh()
    onHeightChanged: _schedulePopupGeometryRefresh()
    onCurrentTabChanged:
    {
        _schedulePopupGeometryRefresh()
    }
    onCurrentBrowserChanged:
    {
        _syncAddressField()
        _schedulePopupGeometryRefresh()
        if (currentBrowser && currentSiteAvailable)
            _surf.inspectCertificate(currentBrowser.url)
    }
    onPrivateModeChanged:
    {
        _faviconRenderingEnabled = false
        _schedulePopupGeometryRefresh()

        Qt.callLater(function()
        {
            _faviconRenderingEnabled = true
        })
    }


    function _schedulePopupGeometryRefresh()
    {
        if (!control.visible || control.currentBrowser === null)
            return

        // Workaround for detached/mispositioned HTML <select> popups in Wayland sessions.
        if (!_surf.isWaylandSession())
            return

        _popupGeometryNudge = 0
        _popupNudgeOnTimer.restart()
    }

    Timer
    {
        id: _popupNudgeOnTimer
        interval: 0
        repeat: false
        onTriggered:
        {
            control._popupGeometryNudge = 1
            _popupNudgeOffTimer.restart()
        }
    }

    Timer
    {
        id: _popupNudgeOffTimer
        interval: 16
        repeat: false
        onTriggered: control._popupGeometryNudge = 0
    }

    function _syncAddressField()
    {
        if (!_addressBar || !_addressEntry || _addressEntry.activeFocus)
        {
            return
        }

        const displayUrl = currentBrowser ? _surf.safeDisplayUrl(currentBrowser.url.toString()) : ""
        _addressBar.displayText = displayUrl
        _addressEntry.text = displayUrl
    }

    function _beginAddressEditing()
    {
        if (!_addressBar)
            return

        _addressBar.editing = true
        Qt.callLater(function()
        {
            if (!_addressBar.editing)
                return

            _addressEntry.forceActiveFocus()
            _addressEntry.selectAll()
        })
    }

    function _finishAddressEditing()
    {
        if (!_addressBar)
            return

        _addressBar.editing = false
        _syncAddressField()
    }

    Connections
    {
        target: control.currentBrowser

        function onUrlChanged()
        {
            control._syncAddressField()
            if (control.currentBrowser && control.currentSiteAvailable)
                _surf.inspectCertificate(control.currentBrowser.url)
        }
    }

    // Hyprland emits workspace and workspacev2 as one workspace switch.
    // Recover only the active browser instead of making every tab observe the
    // compositor-wide signal.
    Connections
    {
        target: Fiery.HyprlandWorkspace

        function onWorkspaceChanged()
        {
            const browser = control.currentTab && control.currentTab.currentItem
            if (browser && typeof browser.resynchronizeWebEngineSurface === "function")
                browser.resynchronizeWebEngineSurface()
        }
    }

    Image
    {
        id: _faviconImage
        source: _faviconRenderingEnabled && currentTab ? currentTab.faviconSource : ""
        sourceSize: Qt.size(Maui.Style.iconSizes.medium, Maui.Style.iconSizes.medium)
        visible: false
        asynchronous: true

        onStatusChanged:
        {
            if (status === Image.Ready && control.Window.window && control.Window.window.visible)
                _faviconColors.update()
        }
    }

    Maui.ImageColors
    {
        id: _faviconColors
        source: appSettings.headBarTintEnabled && control.Window.window && control.Window.window.visible ? _faviconImage : null
    }

    floatingHeader: true
    headBar.visible: root.visibility !== Window.FullScreen && !control.webFullScreen
    headBar.background: Rectangle
    {
        radius: control.headerMargins > 0 ? Maui.Style.radiusV : 0
        antialiasing: true
        property color tintedBackground: appSettings.headBarTintEnabled && currentSiteAvailable && _faviconColors.dominant.valid
                                         ? Maui.ColorUtils.tintWithAlpha(Maui.Theme.backgroundColor, _faviconColors.dominant, 0.12)
                                         : Maui.Theme.backgroundColor

        color: tintedBackground
        border.color: control.headerMargins > 0
                      ? (appSettings.headBarTintEnabled && currentSiteAvailable && _faviconColors.dominant.valid
                         ? Maui.ColorUtils.linearInterpolation(tintedBackground, Maui.Theme.textColor, 0.12)
                         : Maui.Theme.alternateBackgroundColor)
                      : "transparent"

        Behavior on color
        {
            ColorAnimation
            {
                duration: Maui.Style.units.shortDuration
            }
        }

        Behavior on border.color
        {
            ColorAnimation
            {
                duration: Maui.Style.units.shortDuration
            }
        }
    }

    Behavior on headBar.opacity
    {
        NumberAnimation
        {
            duration: Maui.Style.units.shortDuration
        }
    }

    function _syncOverviewHeadBar()
    {
        const inOverview = activeView.overviewMode
        headBar.enabled = !inOverview
        headBar.opacity = inOverview ? 0 : 1
    }
    headBar.preferredHeight: root.isWide ? Maui.Style.rowHeightAlt : Maui.Style.rowHeight
    headBar.topPadding: root.isWide ? Maui.Style.defaultPadding : Maui.Style.space.small
    headBar.bottomPadding: root.isWide ? Maui.Style.defaultPadding : Maui.Style.space.small
    footBar.preferredHeight: root.isWide ? Maui.Style.rowHeightAlt : Maui.Style.rowHeight
    footBar.topPadding: root.isWide ? Maui.Style.defaultPadding : Maui.Style.space.small
    footBar.bottomPadding: root.isWide ? Maui.Style.defaultPadding : Maui.Style.space.small
    altHeader: !root.isWide
    headBar.forceCenterMiddleContent: false

    Connections
    {
        target: control.activeView

        function onOverviewModeChanged()
        {
            control._syncOverviewHeadBar()
        }
    }

    headBar.middleContent: Item
    {
        id: _addressBar
        visible: true
        Layout.fillWidth: true

        property bool editing: false
        property string displayText: ""

        Component.onCompleted: control._syncAddressField()

        implicitWidth: Math.max(_addressDisplay.implicitWidth, _addressEntry.implicitWidth)
        implicitHeight: Math.max(_addressDisplay.implicitHeight, _addressEntry.implicitHeight)

        onVisibleChanged: if (!visible) control._finishAddressEditing()

        Item
        {
            id: _addressDisplay
            anchors.fill: parent
            visible: !_addressBar.editing
            implicitWidth: _addressEntry.implicitWidth
            implicitHeight: _addressEntry.implicitHeight

            Rectangle
            {
                anchors.fill: parent
                color: _addressDisplayMouse.containsMouse ? Maui.Theme.hoverColor : Maui.Theme.alternateBackgroundColor
                radius: Maui.Style.radiusV
                border.color: Qt.rgba(Maui.Theme.textColor.r, Maui.Theme.textColor.g, Maui.Theme.textColor.b, 0.15)
                border.width: 1
            }

            Label
            {
                anchors.fill: parent
                anchors.leftMargin: Maui.Style.space.medium
                anchors.rightMargin: _siteControlsButton.implicitWidth + Maui.Style.space.small
                text: _addressBar.displayText.length > 0 ? _addressBar.displayText : i18n("Search or enter URL")
                color: Maui.Theme.textColor
                font: Maui.Style.defaultFont
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            TapHandler
            {
                id: _addressDisplayTapHandler
                onTapped:
                {
                    control._beginAddressEditing()
                }
            }

            HoverHandler
            {
                id: _addressDisplayMouse
            }
        }

        Maui.SearchField
        {
            id: _addressEntry
            anchors.fill: parent
            anchors.rightMargin: _siteControlsButton.implicitWidth + Maui.Style.space.small
            visible: _addressBar.editing
            placeholderText: i18n("Search or enter URL")
            activeFocusOnPress: true
            inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase

            onActiveFocusChanged:
            {
                if (!activeFocus)
                    control._finishAddressEditing()
            }

            onAccepted:
            {
                if (text.length > 0)
                    control.openUrl(text)

                control._finishAddressEditing()
            }

            Keys.onEscapePressed: (event) =>
            {
                control._finishAddressEditing()
                event.accepted = true
            }
        }

        Maui.ToolButtonMenu
        {
            id: _siteControlsButton
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            icon.name: "dialog-information"
            enabled: control.currentSiteAvailable
            ToolTip.visible: hovered
            ToolTip.text: i18n("Site controls")

            MenuItem
            {
                text: control.currentSiteName
                contentItem: RowLayout
                {
                    spacing: Maui.Style.space.small

                    Maui.Icon
                    {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: Maui.Style.iconSize
                        Layout.preferredHeight: Maui.Style.iconSize
                        source: control.currentSiteSecure ? "lock" : "unlock"
                        color: control.currentSiteHttps && _surf.certificateError.length > 0
                            ? Maui.Theme.negativeBackgroundColor
                            : Maui.Theme.positiveBackgroundColor
                    }

                    Label
                    {
                        Layout.fillWidth: true
                        text: control.currentSiteName
                        elide: Text.ElideRight
                    }
                }
            }

            MenuSeparator {}

            MenuItem
            {
                enabled: false
                opacity: 1
                hoverEnabled: false
                flat: true
                background: null
                contentItem: ColumnLayout
                {
                    spacing: Maui.Style.space.small

                    Label
                    {
                        Layout.fillWidth: true
                        visible: _surf.certificateLoading || _surf.certificateError.length > 0 || !_surf.certificateAvailable
                        text: _surf.certificateLoading
                              ? i18n("Retrieving certificate information…")
                              : _surf.certificateError.length > 0
                                ? i18n("Certificate warning: %1", _surf.certificateError)
                                : i18n("No certificate information is available.")
                        color: Maui.Theme.textColor
                        wrapMode: Text.WordWrap
                    }

                    Rectangle
                    {
                        Layout.fillWidth: true
                        visible: _surf.certificateAvailable
                        color: Maui.Theme.alternateBackgroundColor
                        radius: Maui.Style.radiusV
                        border.width: 1
                        border.color: Qt.alpha(Maui.Theme.textColor, 0.10)
                        implicitHeight: _certificateDetails.implicitHeight + Maui.Style.space.small * 2

                        ColumnLayout
                        {
                            id: _certificateDetails
                            anchors.fill: parent
                            anchors.topMargin: Maui.Style.space.small
                            anchors.leftMargin: Maui.Style.space.small
                            anchors.rightMargin: Maui.Style.space.small
                            anchors.bottomMargin: Maui.Style.space.small
                            spacing: Maui.Style.space.small

                            Label
                            {
                                Layout.fillWidth: true
                                text: i18n("Subject: %1", _surf.certificateSubject)
                                wrapMode: Text.WrapAnywhere
                            }

                            Label
                            {
                                Layout.fillWidth: true
                                text: i18n("Issuer: %1", _surf.certificateIssuer)
                                wrapMode: Text.WrapAnywhere
                            }

                            Label
                            {
                                Layout.fillWidth: true
                                text: i18n("Valid from: %1", _surf.certificateEffectiveDate)
                                wrapMode: Text.WrapAnywhere
                            }

                            Label
                            {
                                Layout.fillWidth: true
                                text: i18n("Valid until: %1", _surf.certificateExpiryDate)
                                wrapMode: Text.WrapAnywhere
                            }

                            Label
                            {
                                Layout.fillWidth: true
                                text: i18n("Serial number: %1", _surf.certificateSerialNumber)
                                wrapMode: Text.WrapAnywhere
                            }

                            Label
                            {
                                Layout.fillWidth: true
                                text: i18n("SHA-256 fingerprint: %1", _surf.certificateFingerprint)
                                wrapMode: Text.WrapAnywhere
                            }
                        }
                    }
                }
            }

            MenuItem
            {
                text: i18n("Clear cookies and site data")
                icon.name: "edit-clear"
                onTriggered:
                {
                    _clearSiteDataDialog.targetBrowser = control.currentBrowser
                    _clearSiteDataDialog.open()
                }
            }

            MenuSeparator {}

            MenuItem
            {
                text: i18n("Site settings")
                icon.name: "configure"
                onTriggered: _siteSettingsDialog.openForCurrentSite()
            }
        }
    }

    Connections
    {
        target: _siteControlsButton.menu

        function onOpened()
        {
            if (control.currentBrowser && control.currentSiteAvailable
                    && !_surf.certificateLoading
                    && !_surf.certificateAvailable
                    && _surf.certificateError.length === 0)
                _surf.inspectCertificate(control.currentBrowser.url)
        }
    }

    Maui.InfoDialog
    {
        id: _siteSettingsDialog
        padding: 0
        spacing: Maui.Style.space.small
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        Binding
        {
            target: _siteSettingsDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + _siteSettingsDialog.contentItem.effectiveScrollBarWidth
        }
        Binding
        {
            target: _siteSettingsDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        title: i18n("Site Settings")
        message: i18n("Permissions for this site.\n%1", siteName)

        property url siteOrigin: ""
        property string siteName: ""
        property var siteProfile: null
        property int permissionRevision: 0
        property string siteKey: ""
        property string storageSummary: ""
        readonly property var rule: root.siteRules[siteKey] || {}
        readonly property bool canCustomize: !!siteProfile && !siteProfile.offTheRecord && !!siteKey

        readonly property var permissionDefinitions: [
            { type: WebEnginePermission.PermissionType.Notifications, label: i18n("Notifications"), description: i18n("Allow this site to send notifications.") },
            { type: WebEnginePermission.PermissionType.Geolocation, label: i18n("Location"), description: i18n("Allow this site to access your location.") },
            { type: WebEnginePermission.PermissionType.ClipboardReadWrite, label: i18n("Clipboard"), description: i18n("Allow this site to read and write the clipboard.") },
            { type: WebEnginePermission.PermissionType.LocalFontsAccess, label: i18n("Local fonts"), description: i18n("Allow this site to use fonts installed on this device.") }
        ]

        function openForCurrentSite()
        {
            if (!control.currentBrowser || !control.currentSiteAvailable)
                return

            siteOrigin = control.currentBrowser.url
            siteKey = _requestInterceptor.siteKey(siteOrigin)
            siteName = siteKey.slice(1)
            siteProfile = control.currentBrowser.profile
            _siteAgent.text = rule.agent || ""
            storageSummary = ""
            const revision = permissionRevision + 1
            control.currentBrowser.runJavaScript(`(() => {
                try {
                    return [document.cookie ? document.cookie.split(";").length : 0,
                            localStorage.length, sessionStorage.length];
                } catch { return null; }
            })()`, WebEngineScript.ApplicationWorld, function(counts) {
                if (counts && revision === _siteSettingsDialog.permissionRevision)
                    _siteSettingsDialog.storageSummary = i18n("Page-visible cookies: %1 · Local storage entries: %2 · Session entries: %3",
                                                              counts[0], counts[1], counts[2])
            })
            permissionRevision++
            open()
        }

        function permission(definition)
        {
            if (!siteProfile || siteOrigin.toString().length === 0)
                return null

            const permissionType = definition.type
            const sitePermission = siteProfile.queryPermission(siteOrigin, permissionType)
            if (!sitePermission || !sitePermission.isValid)
                console.warn("[Fiery Site Settings] Invalid permission for", definition.label, "with permission type", permissionType)

            return sitePermission
        }

        onClosed:
        {
            siteProfile = null
            siteKey = ""
            siteOrigin = ""
            siteName = ""
        }

        Repeater
        {
            model: _siteSettingsDialog.permissionDefinitions

            delegate: Maui.FlexSectionItem
            {
                flat: true
                leftPadding: 0
                rightPadding: 0
                label2.wrapMode: Text.WordWrap
                required property var modelData

                label1.text: modelData.label
                label2.text: modelData.description

                Switch
                {
                    Layout.fillHeight: true
                    checkable: true
                    enabled: _siteSettingsDialog.siteProfile !== null
                    checked:
                    {
                        _siteSettingsDialog.permissionRevision
                        const sitePermission = _siteSettingsDialog.permission(modelData)
                        return sitePermission && sitePermission.isValid
                               && sitePermission.state === WebEnginePermission.State.Granted
                    }
                    onToggled:
                    {
                        const sitePermission = _siteSettingsDialog.permission(modelData)
                        if (!sitePermission || !sitePermission.isValid)
                            return

                        if (checked)
                            sitePermission.grant()
                        else
                            sitePermission.deny()

                        _siteSettingsDialog.permissionRevision++
                    }
                }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            horizontalPadding: _siteSettingsDialog.padding
            visible: _siteSettingsDialog.canCustomize
            label1.text: i18n("Content Blocking")
            label2.text: i18n("Apply the ad blocker to this site after reloading.")
            label2.wrapMode: Text.WordWrap
            Switch
            {
                enabled: appSettings.adBlockEnabled
                checked: enabled && !_siteSettingsDialog.rule.allowAds
                onToggled: root.setSiteRule(_siteSettingsDialog.siteKey, "allowAds", checked ? undefined : true)
            }
        }

        Repeater
        {
            model: _siteSettingsDialog.canCustomize ? [
                {key: "cookies", label: i18n("Third-Party Cookies"), description: i18n("Override the browser’s cookie policy for this site.")},
                {key: "javascript", label: i18n("JavaScript"), description: i18n("Allow this site to run scripts after reloading.")},
                {key: "dark", label: i18n("Force Dark Mode"), description: i18n("Display this site in dark mode after reloading.")}
            ] : []
            delegate: Maui.FlexSectionItem
            {
                required property var modelData
                flat: true
                horizontalPadding: _siteSettingsDialog.padding
                label1.text: modelData.label
                label2.text: modelData.description
                label2.wrapMode: Text.WordWrap
                ComboBox
                {
                    model: [i18n("Default"), i18n("On"), i18n("Off")]
                    readonly property var overrideValue: _siteSettingsDialog.rule[modelData.key]
                    currentIndex: overrideValue === undefined ? 0 : overrideValue ? 1 : 2
                    onActivated: index => root.setSiteRule(_siteSettingsDialog.siteKey, modelData.key,
                                                           index === 0 ? undefined : index === 1)
                }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            horizontalPadding: _siteSettingsDialog.padding
            visible: _siteSettingsDialog.canCustomize
            label1.text: i18n("User Agent")
            label2.text: i18n("Override the HTTP User-Agent header. Leave empty to use the default.")
            label2.wrapMode: Text.WordWrap
            Maui.TextField
            {
                id: _siteAgent
                Layout.fillWidth: true
                placeholderText: i18n("Default")
                onEditingFinished: root.setSiteRule(_siteSettingsDialog.siteKey, "agent", text.trim() || undefined)
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            horizontalPadding: _siteSettingsDialog.padding
            label1.text: i18n("Site Data")
            label2.text: _siteSettingsDialog.storageSummary
            label2.wrapMode: Text.WordWrap
            Button
            {
                text: i18n("Clear")
                enabled: !!control.currentBrowser && control.currentBrowser.url === _siteSettingsDialog.siteOrigin
                onClicked: {
                    _clearSiteDataDialog.targetBrowser = control.currentBrowser
                    _siteSettingsDialog.close()
                    _clearSiteDataDialog.open()
                }
            }
        }
    }

    Maui.InfoDialog
    {
        id: _clearSiteDataDialog
        implicitWidth: Maui.Style.units.gridUnit * 22
        template.iconSource: "edit-delete"
        template.iconSizeHint: 32
        template.iconVisible: true
        template.visible: true
        Binding
        {
            target: _clearSiteDataDialog.footer.contentItem
            property: "layoutDirection"
            value: Qt.RightToLeft
        }
        padding: 0
        spacing: Maui.Style.space.small
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        Binding
        {
            target: _clearSiteDataDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + _clearSiteDataDialog.contentItem.effectiveScrollBarWidth
        }
        Binding
        {
            target: _clearSiteDataDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        property var targetBrowser: null
        title: i18n("Clear Site Data")
        message: targetBrowser ? i18n("Clear cookies and site data for %1?", targetBrowser.url.toString()) : ""
        standardButtons: Dialog.Discard | Dialog.Cancel
        Component.onCompleted: standardButton(Dialog.Discard).text = i18n("Clear")

        onDiscarded:
        {
            if (!targetBrowser)
                return

            _surf.clearSiteCookies(targetBrowser.profile, targetBrowser.url)
            targetBrowser.runJavaScript("(function(){try{localStorage.clear();sessionStorage.clear()}catch(e){}})()")
            targetBrowser.reload()
            targetBrowser = null
        }

        onRejected: targetBrowser = null
    }

    headBar.rightContent: [
        ToolSeparator
        {
            height: Maui.Style.space.medium
            topPadding: 0
            bottomPadding: 0
        },

        Loader
        {
            asynchronous: true
            active: true
            visible: active
            Layout.minimumHeight: Maui.Style.rowHeight
            Layout.maximumHeight: Maui.Style.rowHeight
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredHeight: Maui.Style.rowHeight
            sourceComponent: _browserActionButtonsComponent
        },

        ToolSeparator
        {
            height: Maui.Style.space.medium
            topPadding: 0
            bottomPadding: 0
        },

        Loader
        {
            asynchronous: true
            active: true
            visible: active
            sourceComponent: _overflowMenuComponent
            Layout.alignment: root.isWide ? Qt.AlignTop : Qt.AlignVCenter
        },

        Maui.WindowControls {}
    ]

    headBar.leftContent: [
        Loader
        {
            asynchronous: true
            active: root.isWide
            visible: active
            sourceComponent: _navigationControlsComponent
        },

        ToolSeparator
        {
            visible: root.isWide
            height: Maui.Style.space.medium
            topPadding: 0
            bottomPadding: 0
        },

        ToolButton
        {
            id: _homeButton
            visible: !root.isWide
            icon.name: "go-home"
            Layout.alignment: Qt.AlignVCenter
            Layout.minimumHeight: Maui.Style.rowHeight
            Layout.maximumHeight: Maui.Style.rowHeight
            Layout.preferredHeight: Maui.Style.rowHeight
            onClicked: control.openUrl(appSettings.homePage)
            ToolTip.delay: 1000
            ToolTip.timeout: 5000
            ToolTip.visible: hovered
            ToolTip.text: i18n("Home")
        },

        ToolSeparator
        {
            visible: !root.isWide
            height: Maui.Style.space.medium
            topPadding: 0
            bottomPadding: 0
        }
    ]

    footBar.visible: false
    footBar.middleContent: Maui.SearchField
    {
        id: _searchField

        Layout.maximumWidth: 500
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignHCenter
        onAccepted: control.currentBrowser.findText(text)
        onCleared: control.currentBrowser.findText("")
        actions: [

            Action
            {
                icon.name: "go-up"
                onTriggered: control.currentBrowser.findText(_searchField.text, WebEngineView.FindBackward)
            },

            Action
            {
                icon.name: "go-down"
                onTriggered: control.currentBrowser.findText(_searchField.text)
            }
        ]
    }

    Shortcut
    {
        sequence: "Ctrl+T"
        onActivated: openTab("")
    }

    Shortcut
    {
        sequence: "Ctrl+W"
        enabled: activeView.count > 0
        onActivated: activeView.closeTabClicked(activeView.currentIndex)
    }

    Shortcut
    {
        sequence: "Ctrl+R"
        enabled: currentBrowser !== null
        onActivated: currentBrowser.reload()
    }

    Shortcut
    {
        sequence: "Ctrl+D"
        enabled: currentBrowser !== null
        onActivated: Fiery.Bookmarks.insertBookmark(currentBrowser.url, currentBrowser.title)
    }

    Shortcut
    {
        sequence: "Ctrl+J"
        onActivated: openDownloads()
    }

    // ── Core navigation ───────────────────────────────────────────────────────

    Shortcut
    {
        sequence: "Ctrl+Shift+T"
        onActivated:
        {
            const urls = Fiery.DBActions.popClosedTab()
            if (!urls.length)
                return
            const tab = activeView.addTab(privateMode ? _privateBrowserComponent : _browserComponent, {}, false)
            if (urls.length > 1)
                tab.split("")
            for (let i = 0; i < tab.count; ++i) {
                const pane = tab.model.get(i)
                if (privateMode || !Fiery.DBActions.restoreClosedPane(i, pane.webView.history))
                    pane.url = urls[i]
            }
        }
    }

    Shortcut
    {
        sequence: "Ctrl+Tab"
        enabled: activeView.count > 1
        onActivated: activeView.currentIndex = (activeView.currentIndex + 1) % activeView.count
    }

    Shortcut
    {
        sequence: "Ctrl+Shift+Tab"
        enabled: activeView.count > 1
        onActivated: activeView.currentIndex = (activeView.currentIndex - 1 + activeView.count) % activeView.count
    }

    Shortcut { sequence: "Ctrl+1"; enabled: activeView.count >= 1; onActivated: activeView.currentIndex = 0 }
    Shortcut { sequence: "Ctrl+2"; enabled: activeView.count >= 2; onActivated: activeView.currentIndex = 1 }
    Shortcut { sequence: "Ctrl+3"; enabled: activeView.count >= 3; onActivated: activeView.currentIndex = 2 }
    Shortcut { sequence: "Ctrl+4"; enabled: activeView.count >= 4; onActivated: activeView.currentIndex = 3 }
    Shortcut { sequence: "Ctrl+5"; enabled: activeView.count >= 5; onActivated: activeView.currentIndex = 4 }
    Shortcut { sequence: "Ctrl+6"; enabled: activeView.count >= 6; onActivated: activeView.currentIndex = 5 }
    Shortcut { sequence: "Ctrl+7"; enabled: activeView.count >= 7; onActivated: activeView.currentIndex = 6 }
    Shortcut { sequence: "Ctrl+8"; enabled: activeView.count >= 8; onActivated: activeView.currentIndex = 7 }
    Shortcut { sequence: "Ctrl+9"; enabled: activeView.count > 0;  onActivated: activeView.currentIndex = activeView.count - 1 }

    // ── Window control ────────────────────────────────────────────────────────

    Shortcut
    {
        sequence: "Ctrl+N"
        onActivated: newWindow([appSettings.homePage])
    }

    Shortcut
    {
        sequence: "Ctrl+Shift+N"
        onActivated:
        {
            privateMode = !privateMode
            if (privateMode && _privateTabView.count === 0)
                Qt.callLater(openEditMode)
        }
    }

    // ── Navigation & page control ─────────────────────────────────────────────

    Shortcut
    {
        sequence: "Alt+Left"
        enabled: currentBrowser !== null && currentBrowser.canGoBack
        onActivated: currentBrowser.goBack()
    }

    Shortcut
    {
        sequence: "Alt+Right"
        enabled: currentBrowser !== null && currentBrowser.canGoForward
        onActivated: currentBrowser.goForward()
    }

    Shortcut
    {
        sequence: "Ctrl+Shift+R"
        enabled: currentBrowser !== null
        onActivated: currentBrowser.triggerWebAction(WebEngineView.ReloadAndBypassCache)
    }

    Shortcut
    {
        sequence: "Escape"
        enabled: _sideBarView.sideBar.visible
        onActivated:
        {
            _sideBarView.sideBar.close()
        }
    }

    Shortcut
    {
        sequence: "Ctrl+."
        enabled: currentBrowser !== null
        onActivated: currentBrowser.stop()
    }

    // ── Address bar ───────────────────────────────────────────────────────────

    Shortcut
    {
        sequence: "Ctrl+L"
        onActivated:
        {
            if (root.isWide)
            {
                _beginAddressEditing()
            }
            else
            {
                _navigationPopup.open()
            }
        }
    }

    // ── Page interaction ──────────────────────────────────────────────────────

    Shortcut
    {
        sequence: "Ctrl+F"
        onActivated: control.searchFieldVisible = !control.searchFieldVisible
    }

    Shortcut
    {
        sequence: "Ctrl+="
        enabled: currentBrowser !== null
        onActivated: appSettings.zoomFactor = Math.min(appSettings.zoomFactor + 0.25, 5.0)
    }

    Shortcut
    {
        sequence: "Ctrl+-"
        enabled: currentBrowser !== null
        onActivated: appSettings.zoomFactor = Math.max(appSettings.zoomFactor - 0.25, 0.25)
    }

    Shortcut
    {
        sequence: "Ctrl+0"
        enabled: currentBrowser !== null
        onActivated: appSettings.zoomFactor = 1.0
    }

    Shortcut
    {
        sequence: "Ctrl+S"
        enabled: currentBrowser !== null
        onActivated: currentBrowser.triggerWebAction(WebEngineView.SavePage)
    }

    Shortcut
    {
        sequence: "F11"
        onActivated:
        {
            if (root.visibility === Window.FullScreen)
                root.showNormal()
            else
                root.showFullScreen()
        }
    }

    // ── History / downloads / dev tools ───────────────────────────────────────

    Shortcut
    {
        sequence: "Ctrl+H"
        onActivated: openHistory()
    }


    Shortcut
    {
        sequence: "Ctrl+U"
        enabled: currentBrowser !== null
        onActivated: openTab("view-source:" + currentBrowser.url)
    }

    Maui.PopupPage
    {
        id: _navigationPopup

        maxWidth: Maui.Style.units.gridUnit * 30
        hint: 1
        persistent: true
        headBar.visible: true
        page.altHeader: _browserListView.altTabBar

        onOpened:
        {
            // Display the URL with any IDN hostname converted to Punycode so
            // homograph spoofing is visible while the popup is open.
            _entryField.text = currentBrowser ? _surf.safeDisplayUrl(currentBrowser.url.toString()) : ""
            _entryField.forceActiveFocus()
            _entryField.selectAll()
        }

        headBar.forceCenterMiddleContent: false
        headBar.middleContent: Maui.SearchField
        {
            id: _entryField
            Layout.fillWidth: true
            Layout.minimumHeight: implicitHeight
            placeholderText: i18n("Search or enter URL")

            activeFocusOnPress : true
            inputMethodHints: Qt.ImhUrlCharactersOnly  | Qt.ImhNoAutoUppercase

            onAccepted:
            {
                // Fallback for environments where Keys.onPressed does not
                // intercept Return before TextField emits accepted().
                if(text.length > 0)
                    control.openUrl(text)
                else if(_historyListView.currentItem)
                {
                    control.openUrl(_historyListView.currentItem.url)
                }

                _navigationPopup.close()
            }

            // Handle all Enter variants and Up/Down history navigation here
            // so that the key events are never forwarded to _historyListView.
            // Qt Quick's default Keys.BeforeItem priority means Keys.onPressed
            // runs before the TextField's own handling; accepting the event
            // here prevents it from reaching the list view (which would consume
            // it silently when no history item is selected).
            Keys.onPressed: (event) =>
            {
                // Up/Down: navigate history suggestion list.
                if (event.key === Qt.Key_Down) {
                    if (_historyListView.currentIndex < _historyListView.count - 1)
                        _historyListView.currentIndex++
                    event.accepted = true
                    return
                }
                if (event.key === Qt.Key_Up) {
                    if (_historyListView.currentIndex > -1)
                        _historyListView.currentIndex--
                    event.accepted = true
                    return
                }

                const isReturn = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                if (!isReturn)
                    return

                if (event.modifiers & Qt.ControlModifier)
                {
                    var t = _entryField.text.trim()
                    if (t.length > 0)
                    {
                        control.openUrl(t.endsWith(".com") ? t : t + ".com")
                        _navigationPopup.close()
                    }
                    event.accepted = true
                }
                else if (event.modifiers & Qt.AltModifier)
                {
                    if (_entryField.text.length > 0)
                    {
                        openTab(_entryField.text)
                        _navigationPopup.close()
                    }
                    event.accepted = true
                }
                else
                {
                    // Plain Enter — navigate and close before the event can
                    // be forwarded to _historyListView and silently consumed.
                    if (_entryField.text.length > 0)
                        control.openUrl(_entryField.text)
                    else if (_historyListView.currentItem)
                        control.openUrl(_historyListView.currentItem.url)
                    _navigationPopup.close()
                    event.accepted = true
                }
            }
        }


        stack: Maui.ListBrowser
        {
            id: _historyListView
            clip: true

            Layout.fillWidth: true
            Layout.fillHeight: true
            autoSelectFirstItem: false
            currentIndex: -1

            orientation: ListView.Vertical
            spacing: Maui.Style.space.medium

            flickable.header: ColumnLayout
            {
                height: implicitHeight
                width: parent.width
                spacing: _historyListView.spacing

                Maui.ListBrowserDelegate
                {
                    Layout.fillWidth: true
                    label1.text: _entryField.text
                    label1.Layout.minimumHeight: label1.implicitHeight
                    label2.text: i18n("Search on default search engine")
                    label2.Layout.minimumHeight: label2.implicitHeight

                    iconSource: "edit-find"
                    iconSizeHint: Maui.Style.iconSizes.medium

                    onClicked:
                    {
                        control.openUrl(_entryField.text)
                        _navigationPopup.close()
                    }
                }

            }

            Keys.onEnterPressed:
            {
                if(_historyListView.currentItem)
                    control.openUrl(_historyListView.currentItem.url)
            }

            model: Maui.BaseModel
            {
                list: Fiery.History
                filter: _entryField.text
                sort: "adddate"
                sortOrder: Qt.AscendingOrder
                recursiveFilteringEnabled: true
                sortCaseSensitivity: Qt.CaseInsensitive
                filterCaseSensitivity: Qt.CaseInsensitive
            }

            delegate: Maui.ListBrowserDelegate
            {
                width: ListView.view.width
                property string url : model.url
                label1.text: model.title
                label1.Layout.fillHeight: false
                label2.text: model.url
                label2.Layout.fillHeight: false
                imageSource: {
                    const source = model.icon ? model.icon.replace("image://favicon/", "") : ""
                    return source.startsWith("http://") || source.startsWith("https://") ? "" : source
                }
                template.imageSizeHint: Maui.Style.iconSizes.medium
                onClicked:
                {
                    control.openUrl(model.url)
                    _navigationPopup.close()
                }
            }
        }
    }

    Maui.TabView
    {
        id: _browserListView
        anchors.fill: parent
        visible: !privateMode
        property bool faviconRenderingEnabled: control._faviconRenderingEnabled
        background: null
        tabBarMargins: Maui.Style.contentMargins
        readonly property real tabBarContentHeight:
            Math.max(tabBar.count > 0 && tabBar.itemAt(0) ? tabBar.itemAt(0).implicitHeight : 0,
                     Maui.Style.rowHeightAlt,
                     Maui.Style.rowHeight,
                     Maui.Style.iconSize + Maui.Style.defaultPadding * 2)
        tabBar.implicitHeight: tabBarContentHeight + tabBar.topPadding + tabBar.bottomPadding

        tabBar.topMargin: Maui.Handy.isMobile ? 0 : control._headerFootprint
        tabBar.bottomMargin: (Maui.Handy.isMobile ? control._headerFootprint : 0) + 6
        holder.visible: count === 0
        holder.emoji: "internet-web-browser"
        holder.title: i18n("Start Browsing")
        holder.body: i18n("Enter a new URL or open a recent site.")
        holder.emojiSize: Maui.Style.iconSizes.big

        onNewTabClicked: openTab("")
        onCountChanged: control._scheduleSessionPersistence()
        onCurrentIndexChanged:
        {
            control._scheduleSessionPersistence()
            _schedulePopupGeometryRefresh()
        }
        onCloseTabClicked: index => control.closeBrowserTab(_browserListView, index)

        menuActions: [
            Action
            {
                text: i18n("Detach")
                onTriggered:
                {
                    let index = _browserListView.menu.index
                    var urls = _browserListView.tabAt(index).urls
                    newWindow(urls)
                    _browserListView.closeTab(index)
                }
            },
            Action
            {
                text: i18n("Pin")
                onTriggered:
                {
                    let index = _browserListView.menu.index
                    var tab = _browserListView.tabAt(index)
                    tab.pinned = !tab.pinned
                }
            }
        ]

        tabViewButton : NavigationBar
        {
            tabView: _browserListView
        }

        tabBar.showNewTabButton: false
        tabBar.topPadding: 4
        tabBar.bottomPadding: 4
        tabBar.visible: root.visibility !== Window.FullScreen && root.isWide
        altTabBar: Maui.Handy.isMobile
        overviewSearchActionsVisible: !root.isWide
        tabBar.background: Rectangle
        {
            radius: _browserListView.tabBarMargins > 0 ? Maui.Style.radiusV : 0
            color: Maui.Theme.backgroundColor
            border.color: _browserListView.tabBarMargins > 0 ? Maui.Theme.alternateBackgroundColor : "transparent"
        }
        tabBar.leftContent: [
            ToolButton
            {
                id: _publicOverviewButton
                visible: root.isWide && _browserListView.count > 1
                Layout.minimumWidth: visible ? implicitWidth : 0
                Layout.preferredWidth: visible ? implicitWidth : 0
                Layout.maximumWidth: visible ? implicitWidth : 0
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: Maui.Style.rowHeight
                Layout.maximumHeight: Maui.Style.rowHeight
                Layout.topMargin: 0
                Layout.bottomMargin: 0
                display: ToolButton.IconOnly
                onClicked: activeView.openOverview()
                leftPadding: 6
                rightPadding: 6
                topPadding: 0
                bottomPadding: 0

                contentItem: RowLayout
                {
                    id: _publicOverviewContent

                    spacing: Maui.Style.space.small

                    Item
                    {
                        Layout.alignment: Qt.AlignVCenter
                        width: Maui.Style.iconSizes.small
                        height: Maui.Style.iconSizes.small

                        Maui.Icon
                        {
                            anchors.centerIn: parent
                            width: Maui.Style.iconSizes.small
                            height: Maui.Style.iconSizes.small
                            source: "view-grid"
                            color: Maui.Theme.textColor
                        }
                    }

                    Item
                    {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: _publicBadgeRow.implicitWidth
                        id: _publicBadgeContainer
                        Layout.minimumWidth: implicitWidth
                        Layout.preferredWidth: implicitWidth
                        height: Maui.Style.rowHeight

                        RowLayout
                        {
                            id: _publicBadgeRow
                            anchors.centerIn: parent
                            spacing: 0

                            ToolButton
                            {
                                Layout.alignment: Qt.AlignVCenter
                                text: _browserListView.count
                                display: ToolButton.TextOnly
                                font.bold: true
                                font.pointSize: Maui.Style.fontSizes.small
                                ToolTip.visible: false
                                onClicked: {}

                                background: Rectangle
                                {
                                    color: Maui.Theme.alternateBackgroundColor
                                    radius: Maui.Style.radiusV
                                }
                            }
                        }
                    }
                }

                ToolTip.delay: 1000
                ToolTip.timeout: 5000
                ToolTip.visible: hovered
                ToolTip.text: i18n("Show tabs")
            },

            ToolSeparator
            {
                visible: _browserListView.count > 1
                Layout.minimumWidth: visible ? implicitWidth : 0
                Layout.preferredWidth: visible ? implicitWidth : 0
                Layout.maximumWidth: visible ? implicitWidth : 0
                height: Maui.Style.space.medium
                topPadding: 0
                bottomPadding: 0
            }
        ]

        Binding
        {
            target: _publicOverviewButton.parent ? _publicOverviewButton.parent.parent : null
            property: "visible"
            value: root.isWide && _browserListView.count > 1
        }

        tabBar.rightContent: [
            ToolSeparator
            {
                visible: _browserListView.count > 1
                Layout.minimumWidth: visible ? implicitWidth : 0
                Layout.preferredWidth: visible ? implicitWidth : 0
                Layout.maximumWidth: visible ? implicitWidth : 0
                height: Maui.Style.space.medium
                topPadding: 0
                bottomPadding: 0
            },

            ToolButton
            {
                icon.name: "list-add"
                display: ToolButton.IconOnly
                onClicked: openTab("")

                ToolTip.delay: 1000
                ToolTip.timeout: 5000
                ToolTip.visible: hovered
                ToolTip.text: i18n("New tab")
            }
        ]

    }

    Item
    {
        id: _privateModeView
        anchors.fill: parent
        visible: privateMode


        Maui.TabView
        {
            id: _privateTabView
            anchors.fill: parent
            visible: privateMode
            property bool faviconRenderingEnabled: control._faviconRenderingEnabled
            background: null
            tabBarMargins: Maui.Style.contentMargins
            readonly property real tabBarContentHeight:
                Math.max(tabBar.count > 0 && tabBar.itemAt(0) ? tabBar.itemAt(0).implicitHeight : 0,
                         Maui.Style.rowHeightAlt,
                         Maui.Style.rowHeight,
                         Maui.Style.iconSize + Maui.Style.defaultPadding * 2)
            tabBar.implicitHeight: tabBarContentHeight + tabBar.topPadding + tabBar.bottomPadding

            tabBar.topMargin: Maui.Handy.isMobile ? 0 : control._headerFootprint
            tabBar.bottomMargin: (Maui.Handy.isMobile ? control._headerFootprint : 0) + 6
            holder.visible: count === 0
            holder.emoji: "internet-web-browser"
            holder.title: i18n("Start Browsing")
            holder.body: i18n("Enter a new URL or open a recent site.")
            holder.emojiSize: Maui.Style.iconSizes.big

            onNewTabClicked: openTab("")
            onCurrentIndexChanged:
            {
                _schedulePopupGeometryRefresh()
            }
            onCloseTabClicked: index => control.closeBrowserTab(_privateTabView, index)

            menuActions: [
                Action
                {
                    text: i18n("Detach")
                    onTriggered:
                    {
                        let index = _privateTabView.menu.index
                        var urls = _privateTabView.tabAt(index).urls
                        newWindow(urls, true /* incognito */)
                        _privateTabView.closeTab(index)
                    }
                },
                Action
                {
                    text: i18n("Pin")
                    onTriggered:
                    {
                        let index = _privateTabView.menu.index
                        var tab = _privateTabView.tabAt(index)
                        tab.pinned = !tab.pinned
                    }
                }
            ]

            tabViewButton: NavigationBar
            {
                tabView: _privateTabView
            }

            tabBar.showNewTabButton: false
            tabBar.topPadding: 4
            tabBar.bottomPadding: 4
            tabBar.visible: root.visibility !== Window.FullScreen && root.isWide
            altTabBar: Maui.Handy.isMobile
            overviewSearchActionsVisible: !root.isWide
            tabBar.background: Rectangle
            {
                radius: _privateTabView.tabBarMargins > 0 ? Maui.Style.radiusV : 0
                color: Maui.Theme.backgroundColor
                border.color: _privateTabView.tabBarMargins > 0 ? Maui.Theme.alternateBackgroundColor : "transparent"
            }
            tabBar.leftContent: [
                ToolButton
                {
                    id: _privateOverviewButton
                    visible: root.isWide && _privateTabView.count > 1
                    Layout.minimumWidth: visible ? implicitWidth : 0
                    Layout.preferredWidth: visible ? implicitWidth : 0
                    Layout.maximumWidth: visible ? implicitWidth : 0
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: Maui.Style.rowHeight
                    Layout.maximumHeight: Maui.Style.rowHeight
                    Layout.topMargin: 0
                    Layout.bottomMargin: 0
                    display: ToolButton.IconOnly
                    onClicked: activeView.openOverview()
                    leftPadding: 6
                    rightPadding: 6
                    topPadding: 0
                    bottomPadding: 0

                    contentItem: RowLayout
                    {
                        id: _privateOverviewContent

                        spacing: Maui.Style.space.small

                        Item
                        {
                            Layout.alignment: Qt.AlignVCenter
                            width: Maui.Style.iconSizes.small
                            height: Maui.Style.iconSizes.small

                            Maui.Icon
                            {
                                anchors.centerIn: parent
                                width: Maui.Style.iconSizes.small
                                height: Maui.Style.iconSizes.small
                                source: "view-grid"
                                color: Maui.Theme.textColor
                            }
                        }

                        Item
                        {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: _privateBadgeRow.implicitWidth
                            id: _privateBadgeContainer
                            Layout.minimumWidth: implicitWidth
                            Layout.preferredWidth: implicitWidth
                            height: Maui.Style.rowHeight

                            RowLayout
                            {
                                id: _privateBadgeRow
                                anchors.centerIn: parent
                                spacing: 0

                                ToolButton
                                {
                                    Layout.alignment: Qt.AlignVCenter
                                    text: _privateTabView.count
                                    display: ToolButton.TextOnly
                                    font.bold: true
                                    font.pointSize: Maui.Style.fontSizes.small
                                    ToolTip.visible: false
                                    onClicked: {}

                                    background: Rectangle
                                    {
                                        color: Maui.Theme.alternateBackgroundColor
                                        radius: Maui.Style.radiusV
                                    }
                                }
                            }
                        }
                    }

                    ToolTip.delay: 1000
                    ToolTip.timeout: 5000
                    ToolTip.visible: hovered
                    ToolTip.text: i18n("Show tabs")
                },

                ToolSeparator
                {
                    visible: _privateTabView.count > 1
                    Layout.minimumWidth: visible ? implicitWidth : 0
                    Layout.preferredWidth: visible ? implicitWidth : 0
                    Layout.maximumWidth: visible ? implicitWidth : 0
                    height: Maui.Style.space.medium
                    topPadding: 0
                    bottomPadding: 0
                }
            ]

            Binding
            {
                target: _privateOverviewButton.parent ? _privateOverviewButton.parent.parent : null
                property: "visible"
                value: root.isWide && _privateTabView.count > 1
            }

            tabBar.rightContent: [
                ToolSeparator
                {
                    visible: _privateTabView.count > 1
                    Layout.minimumWidth: visible ? implicitWidth : 0
                    Layout.preferredWidth: visible ? implicitWidth : 0
                    Layout.maximumWidth: visible ? implicitWidth : 0
                    height: Maui.Style.space.medium
                    topPadding: 0
                    bottomPadding: 0
                },

                ToolButton
                {
                    icon.name: "list-add"
                    display: ToolButton.IconOnly
                    onClicked: openTab("")

                    ToolTip.delay: 1000
                    ToolTip.timeout: 5000
                    ToolTip.visible: hovered
                    ToolTip.text: i18n("New tab")
                }
            ]
        }
    }

    // Full-width loading indicator at the edge of the tab bar, like Chrome on mobile.
    // Spans the window width; sits below the tab bar when it is at the top,
    // or above it when it is at the bottom (altTabBar / mobile layout).
    Rectangle
    {
        id: _loadingBar

        z: 99
        anchors.left:  parent.left
        anchors.right: parent.right
        height: 3

        // activeView fills control, so its tabBar.y is in the same coordinate space.
        y: activeView.altTabBar
           ? activeView.tabBar.y                             // bar just above bottom tab bar
           : activeView.tabBar.y + activeView.tabBar.height  // bar just below top tab bar

        visible: currentBrowser !== null && currentBrowser.loading && activeView.tabBar.visible

        // No background track — thin accent line only, Chrome mobile style.
        color: "transparent"

        Rectangle
        {
            id: _loadFill

            readonly property bool _indeterminate: currentBrowser
                && currentBrowser.loading
                && (currentBrowser.loadProgress <= 0 || currentBrowser.loadProgress >= 100)

            readonly property real _ratio: currentBrowser
                ? currentBrowser.loadProgress / 100.0
                : 0

            anchors.top:    parent.top
            anchors.bottom: parent.bottom
            color:  Maui.Theme.highlightColor
            width:  _indeterminate ? parent.width * 0.30 : parent.width * _ratio

            SequentialAnimation on x
            {
                loops: Animation.Infinite
                running: _loadFill._indeterminate

                NumberAnimation { from: 0;                                             to: _loadingBar.width - _loadFill.width; duration: 800; easing.type: Easing.InOutQuad }
                NumberAnimation { from: _loadingBar.width - _loadFill.width; to: 0;   duration: 800; easing.type: Easing.InOutQuad }
            }
        }
    }

    WebEngineProfilePrototype
    {
        id: _incognitoProfilePrototype
        httpCacheType: WebEngineProfile.MemoryHttpCache
        persistentCookiesPolicy: WebEngineProfile.NoPersistentCookies
    }

    property WebEngineProfile _incognitoProfile: null

    Component.onCompleted:
    {
        _incognitoProfile = _incognitoProfilePrototype.instance()
        if (_incognitoProfile) {
            root.installTabGuard(_incognitoProfile)
            _requestInterceptor.attachToProfile(_incognitoProfile)
        }
        _syncOverviewHeadBar()

        const launchUrls = control === root.browserView ? fieryLaunchUrls : []
        const primaryWindow = control === root.browserView && !privateMode
        if (primaryWindow && !appSettings.clearSessionOnExit) {
            const entries = root.decodeSessionUrlsJson(appSettings.sessionUrlsJson)
            let selected = 0
            for (const entry of entries.slice(0, 50)) {
                if (!entry)
                    continue
                const pinned = entry.pinned === true
                if (!appSettings.restoreSession && !pinned)
                    continue
                // Accept legacy bare URLs and single-pane records.
                const paths = Array.isArray(entry.urls) ? entry.urls : [entry.url || entry]
                const urls = paths.slice(0, 2).filter(u => typeof u === "string"
                    && u.length <= 2048 && /^(?:https?:|file:|view-source:https?:)\/\//i.test(u))
                if (!urls.length)
                    continue
                if (entry.selected === true)
                    selected = _browserListView.count
                const tab = _browserListView.addTab(_browserComponent, {
                    pendingUrls: urls, pinned: pinned,
                    pendingPane: urls.length === 2 && entry.pane === 1 ? 1 : 0
                }, true)
                if (!appSettings.lazyTabLoading)
                    tab.loadPending(true)
            }
            if (_browserListView.count && !launchUrls.length)
                _browserListView.setCurrentIndex(selected)
        }

        if (launchUrls.length) {
            for (const url of launchUrls)
                openTab(url, null, true)
        } else if (!_browserListView.count) {
            openTab(appSettings.homePage)
        }
        if (primaryWindow && currentTab)
            currentTab.loadPending()
    }

    Component
    {
        id: _browserComponent

        BrowserLayout
        {
            id: browserLayout
            ownerView: control
            onUrlsChanged: control._scheduleSessionPersistence()
            onSessionPaneChanged: control._scheduleSessionPersistence()
            onPinnedChanged: control._scheduleSessionPersistence()
            tabSelected: control.activeView.currentItem === browserLayout
            faviconRenderingEnabled: control._faviconRenderingEnabled
            popupGeometryNudge: control._popupGeometryNudge
            overviewMode: control.activeView.overviewMode
        }
    }

    Component
    {
        id: _privateBrowserComponent

        BrowserLayout
        {
            id: privateBrowserLayout
            ownerView: control
            tabSelected: control.activeView.currentItem === privateBrowserLayout
            browserProfile: _incognitoProfile
            faviconRenderingEnabled: control._faviconRenderingEnabled
            popupGeometryNudge: control._popupGeometryNudge
            overviewMode: control.activeView.overviewMode
        }
    }

    Component
    {
        id: _navigationControlsComponent

        Row
        {
            id: _navigationControlsRow
            spacing: control.headBar.spacing


            ToolButton
            {
                id: _sidebarToggleButton
                property bool sidebarOpen: _sideBarView.sideBar.visible

                icon.name: sidebarOpen ? "sidebar-collapse" : "sidebar-expand"
                onClicked:
                {
                    _sideBarView.sideBar.toggle()
                }
                checked: sidebarOpen

                Connections
                {
                    target: _sideBarView.sideBar
                    function onOpened() { _sidebarToggleButton.sidebarOpen = true }
                    function onClosed() { _sidebarToggleButton.sidebarOpen = false }
                }

                ToolTip.delay: 1000
                ToolTip.timeout: 5000
                ToolTip.visible: hovered
                ToolTip.text: i18n("Toggle sidebar")
            }

            ToolSeparator
            {
                orientation: Qt.Vertical
                height: Maui.Style.space.medium
                anchors.verticalCenter: parent.verticalCenter
                topPadding: 0
                bottomPadding: 0
            }

            Maui.ToolActions
            {
                id: _navigationActions
                autoExclusive: false
                checkable: false
                display: ToolButton.IconOnly

                Action
                {
                    text: i18n("Previous")
                    icon.name: "go-previous"
                    enabled: currentBrowser !== null && currentBrowser.canGoBack
                    onTriggered:
                    {
                        currentBrowser.goBack()
                    }
                }

                Action
                {
                    text: i18n("Next")
                    icon.name: "go-next"
                    enabled: currentBrowser !== null && currentBrowser.canGoForward
                    onTriggered:
                    {
                        currentBrowser.goForward()
                    }
                }
            }
        }
    }

    Component
    {
        id: _browserActionButtonsComponent

        Row
        {
            Layout.alignment: Qt.AlignVCenter
            id: _browserActionsRow
            spacing: control.headBar.spacing

            ToolButton
            {
                id: _responsiveOverviewButton
                visible: !root.isWide && activeView.count > 0
                display: ToolButton.IconOnly
                Layout.alignment: Qt.AlignVCenter
                height: Maui.Style.rowHeight
                leftPadding: Maui.Style.space.small
                rightPadding: Maui.Style.space.small
                topPadding: 0
                bottomPadding: 0
                onClicked: activeView.openOverview()

                contentItem: RowLayout
                {
                    spacing: Maui.Style.space.small

                    Maui.Icon
                    {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: Maui.Style.iconSizes.small
                        Layout.preferredHeight: Maui.Style.iconSizes.small
                        source: "view-grid"
                        color: Maui.Theme.textColor
                    }

                    ToolButton
                    {
                        Layout.alignment: Qt.AlignVCenter
                        text: activeView.count
                        display: ToolButton.TextOnly
                        font.bold: true
                        font.pointSize: Maui.Style.fontSizes.small
                        ToolTip.visible: false
                        onClicked: {}

                        background: Rectangle
                        {
                            color: Maui.Theme.alternateBackgroundColor
                            radius: Maui.Style.radiusV
                        }
                    }
                }

                ToolTip.delay: 1000
                ToolTip.timeout: 5000
                ToolTip.visible: hovered
                ToolTip.text: i18n("Show tabs")
            }

            ToolButton
            {
                id: _reloadButton
                visible: root.isWide
                icon.name: "view-refresh"
                onClicked:
                {
                    currentBrowser.reload()
                }
                ToolTip.delay: 1000
                ToolTip.timeout: 5000
                ToolTip.visible: hovered
                ToolTip.text: i18n("Reload Page")
            }

            ToolButton
            {
                id: _splitButton
                visible: root.isWide
                icon.name: currentTab && currentTab.count === 2
                            ? (currentTab.activeSplitIndex === 0 ? "view-right-close" : "view-left-close")
                            : "view-split-left-right"
                onClicked:
                {
                    currentTab && currentTab.count === 2 ? currentTab.pop() : control.openSplit("")
                }
                ToolTip.delay: 1000
                ToolTip.timeout: 5000
                ToolTip.visible: hovered
                ToolTip.text: currentTab && currentTab.count === 2
                              ? (currentTab.activeSplitIndex === 0 ? i18n("Close Right Split") : i18n("Close Left Split"))
                              : i18n("Split View")
            }
        }
    }

    Component
    {
        id: _overflowMenuComponent

        Maui.ToolButtonMenu
        {
                icon.name: "overflow-menu"

                MenuItem
                {
                    text: privateMode ? i18n("Exit Private Browsing") : i18n("Private Browsing")
                    checked: privateMode
                    onTriggered:
                    {
                        privateMode = !privateMode
                        if (privateMode && _privateTabView.count === 0)
                            openTab("")
                    }
                }

                MenuSeparator {}


                MenuItem
                {
                    text: i18n("Bookmarks")
                    onTriggered: openBookmarks()
                }

                MenuItem
                {
                    text: i18n("History")
                    onTriggered: openHistory()
                }

                MenuItem
                {
                    text: i18n("Downloads")
                    onTriggered: openDownloads()
                }

                MenuSeparator {}

                MenuItem
                {
                    readonly property var pane: control.currentTab ? control.currentTab.currentItem : null
                    visible: !!pane && (pane.inPip || pane.videoPlaying) && !control.webFullScreen
                    height: visible || !menu ? implicitHeight : -menu.spacing
                    text: pane && pane.inPip ? i18n("Return to Tab") : i18n("Picture-in-Picture")
                    onTriggered: pane.inPip ? pane.returnVideo() : pane.togglePip("")
                }

                MenuItem
                {
                    text: currentBrowser && control.currentTab.currentItem.readerActive
                          ? i18n("Exit Reader View")
                          : currentBrowser && control.currentTab.currentItem.readerAvailable
                            ? i18n("Reader View") : i18n("Try Reader View")
                    icon.name: "view-readermode"
                    enabled: currentBrowser && !currentBrowser.loading && control.currentPageUrl !== ""
                             && control.currentPageUrl !== "about:blank"
                    onTriggered: control.currentTab.currentItem.toggleReader()
                }

                MenuItem
                {
                    text: i18n("Find In Page")
                    checked: control.searchFieldVisible
                    onTriggered: control.searchFieldVisible = !control.searchFieldVisible
                }

                MenuSeparator {}

                MenuItem
                {
                    text: i18n("Shortcuts")
                    icon.name: "configure-shortcuts"
                    onTriggered:
                    {
                        var dialog = _shortcutsDialogComponent.createObject(control)
                        dialog.open()
                    }
                }

                MenuItem
                {
                    text: i18n("Settings")
                    onTriggered: _settingsDialog.open()
                }

                MenuItem
                {
                    text: i18n("About")
                    onTriggered: Maui.App.aboutDialog()
                }
        }
    }

    Component
    {
        id: _shortcutsDialogComponent

        ShortcutsDialog
        {
            onClosed: destroy()
        }
    }

    function openEditMode()
    {
        _navigationPopup.open()
    }

    function findTab(path)
    {
        var index = browserIndex(path)

        if(index[0] >= 0 && index[1] >= 0)
        {
            activeView.currentIndex = index[0]

            var tab = control.model.get(index[0])
            tab.loadPending()
            tab.currentIndex = index[1]
            return true;
        }

        return false;
    }

    function browserIndex(path) //find the [tab, split] index for a path
    {
        if(path.length === 0)
        {
            return [-1, -1]
        }

        for(var i = 0; i < control.count; i++)
        {
            const tab =  control.model.get(i)
            for(var j = 0; j < tab.urls.length; j++)
            {
                if(tab.urls[j].toString() === path)
                {
                    return [i, j]
                }
            }
        }
        return [-1,-1]
    }

    function tabIndex(view, tab)
    {
        for (let i = 0; i < view.count; ++i)
            if (view.contentModel.get(i) === tab)
                return i
        return -1
    }

    function closeBrowserTab(view, index)
    {
        const tab = view.contentModel.get(index)
        if (!tab)
            return
        const opener = tab === view.currentItem ? tab.openerTab : null
        if (view === _browserListView && !tab.browserProfile.offTheRecord) {
            const urls = [], histories = []
            for (let i = 0; i < tab.urls.length; ++i) {
                const url = tab.urls[i].toString()
                if (!url || url === "about:blank")
                    continue
                urls.push(url)
                histories.push(tab.deferred ? null : tab.model.get(i).webView.history)
            }
            Fiery.DBActions.pushClosedTabWithHistory(urls, histories)
        }
        view.closeTab(index)
        const parentIndex = opener ? tabIndex(view, opener) : -1
        if (parentIndex >= 0)
            view.setCurrentIndex(parentIndex)
    }

    function closeDuplicates(view, keep)
    {
        const urls = keep.urls.map(String)
        if (!urls[0] || urls[0] === "about:blank")
            return
        for (let i = view.count - 1; i >= 0; --i) {
            const tab = view.contentModel.get(i)
            if (tab === keep || tab.pinned || tab.capturing || tab.urls.length !== urls.length)
                continue
            if (!tab.urls.every((url, j) => url.toString() === urls[j]))
                continue
            let busy = false
            for (let j = 0; j < tab.count; ++j) {
                const pane = tab.model.get(j)
                if (pane._edited || pane.inPip || pane._mediaPlaying || pane.webView.recentlyAudible)
                    busy = true
            }
            if (!busy)
                closeBrowserTab(view, i)
        }
    }

    function openTab(path, profile, foreground = false, opener = null)
    {
        if(findTab(path))
            return;

        if(privateMode)
        {
            if (!_incognitoProfile)
            {
                console.warn("[Fiery] Unable to create the private WebEngine profile")
                return
            }

            profile = _incognitoProfile
        }

        var props = {"url": _surf.formatUrl(path)}
        if(profile)
            props["browserProfile"] = profile

        const quiet = !foreground && !appSettings.switchToTab && path.length > 0
        const view = activeView
        const previous = view.currentItem
        const parentIndex = opener ? tabIndex(view, opener) : -1
        if (parentIndex >= 0)
            props.openerTab = opener
        view.addTab(privateMode ? _privateBrowserComponent : _browserComponent, props, quiet)
        if (parentIndex >= 0 && parentIndex + 1 < view.count - 1) {
            view.moveTab(view.count - 1, parentIndex + 1)
            if (quiet)
                view.setCurrentIndex(tabIndex(view, previous))
        }

        if(path.length === 0)
            Qt.callLater(openEditMode)
    }

    function openSplit(path)
    {
        const s = path.toString().trim().toLowerCase()
        if (s.startsWith("javascript:") || s.startsWith("data:"))
            return

        if(currentTab.count === 1)
        {
            currentTab.split(path)
            return
        }

        // Split already open — switch to the inactive pane and navigate there
        // so the URL loads in the other half rather than the one already active.
        var inactiveIndex = currentTab.activeSplitIndex === 0 ? 1 : 0
        currentTab.currentIndex = inactiveIndex
        openUrl(path)
    }

    Timer
    {
        id: _sessionPersistenceTimer
        interval: 250
        repeat: false
        onTriggered: control._persistSessionUrls()
    }

    function _scheduleSessionPersistence()
    {
        if (control === root.browserView && !appSettings.clearSessionOnExit)
            _sessionPersistenceTimer.restart()
    }

    function _persistSessionUrls()
    {
        if (control !== root.browserView || appSettings.clearSessionOnExit)
            return

        appSettings.sessionUrlsJson = root.encodeSessionUrlsJson(control.collectSessionUrls(!appSettings.restoreSession))
        appSettings.sync()
    }

    function collectSessionUrls(onlyPinned)
    {
        var tabs = []
        for (var i = 0; i < _browserListView.count; i++)
        {
            const tab = _browserListView.contentModel.get(i)
            if (!tab) continue

            if (tab.browserProfile.offTheRecord || (onlyPinned && !tab.pinned))
                continue
            const urls = tab.urls.map(u => u.toString()).filter(u => /^(?:https?:|file:|view-source:https?:)\/\//i.test(u))
            if (urls.length)
                tabs.push({urls: urls, pinned: tab.pinned, selected: i === _browserListView.currentIndex,
                           pane: urls.length === 2 ? tab.sessionPane : 0})
        }
        return tabs
    }

    function openUrl(path)
    {
        const pathStr = path.toString().trim()
        // Block dangerous pseudo-protocols and data URIs typed into the address bar.
        const lower = pathStr.toLowerCase()
        if (lower.startsWith("javascript:") || lower.startsWith("data:"))
        {
            return
        }

        if (!control.currentBrowser)
        {
            const engine = appSettings.searchEnginePage.toString()
            if (!_surf.isValidUrl(pathStr) && !engine.toLowerCase().startsWith("https://"))
            {
                return
            }

            const target = _surf.isValidUrl(pathStr)
                    ? (_surf.hasProtocol(pathStr) ? pathStr : "https://" + pathStr)
                    : engine + encodeURIComponent(pathStr)
            openTab(target)
            return
        }

        if(_surf.isValidUrl(path))
        {
            if(_surf.hasProtocol(path))
                control.currentBrowser.url = path
            else
                control.currentBrowser.url = 'https://' + path
        } else
        {
            // Validate the configured search engine URL starts with https:// so a
            // misconfigured or tampered setting cannot become a javascript: navigation.
            const engine = appSettings.searchEnginePage.toString()
            if (!engine.toLowerCase().startsWith("https://"))
            {
                return
            }
            control.currentBrowser.url = engine + encodeURIComponent(pathStr)
        }

        control.currentTab.forceActiveFocus()
    }

}
