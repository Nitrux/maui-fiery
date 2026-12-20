import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui
import org.mauikit.filebrowsing as FB
import org.maui.fiery as Fiery

import "../browser"

Maui.SettingsDialog
{
    id: control

    Maui.InfoDialog
    {
        id: confirmationDialog
        implicitWidth: Maui.Style.units.gridUnit * 22
        template.iconSizeHint: 32
        template.iconVisible: true
        Binding
        {
            target: confirmationDialog.footer.contentItem
            property: "layoutDirection"
            value: Qt.RightToLeft
        }
        padding: 0
        spacing: Maui.Style.space.small
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
        Binding
        {
            target: confirmationDialog.contentItem
            property: "rightPadding"
            value: Maui.Style.contentMargins + confirmationDialog.contentItem.effectiveScrollBarWidth
        }
        Binding
        {
            target: confirmationDialog.footer
            property: "padding"
            value: Maui.Style.contentMargins
        }
        property string url: ""
        property string displayUrl: ""

        title: i18n("Reset Downloads Folder")
        message: i18n("Reset the downloads folder back to the default location?\n%1", displayUrl.length > 0 ? displayUrl : url)
        template.iconSource: "emblem-warning"

        standardButtons: Dialog.Discard | Dialog.Cancel
        Component.onCompleted: standardButton(Dialog.Discard).text = i18n("Reset")

        onDiscarded:
        {
            appSettings.downloadsPath = root.normalizeDownloadsPath("")
            confirmationDialog.close()
        }

        onRejected: confirmationDialog.close()
    }

    Maui.SectionGroup
    {
        title: i18n("General")

        Maui.FlexSectionItem
        {
            label1.text: i18n("Restore Session")
            label2.text: i18n("Open previous tabs on launch.")

            Switch
            {
                Layout.fillHeight: true
                checkable: true
                checked: appSettings.restoreSession
                onToggled: appSettings.restoreSession = !appSettings.restoreSession
            }
        }

        Maui.FlexSectionItem
        {
            label1.text: i18n("Lazy Tab Loading")
            label2.text: i18n("Load restored tabs only when you select them.")

            Switch
            {
                Layout.fillHeight: true
                checked: appSettings.lazyTabLoading
                onToggled: appSettings.lazyTabLoading = checked
            }
        }

        Maui.FlexSectionItem
        {
            label1.text: i18n("Switch to New Tab")
            label2.text: i18n("Automatically focus a tab when it is opened.")

            Switch
            {
                Layout.fillHeight: true
                checkable: true
                checked: appSettings.switchToTab
                onToggled: appSettings.switchToTab = !appSettings.switchToTab
            }
        }

        Maui.SectionItem
        {
            label1.text: i18n("Home Page")
            label2.text: i18n("Page loaded on startup and for new tabs.")

            TextField
            {
                Layout.fillWidth: true
                text: appSettings.homePage
                onEditingFinished: appSettings.homePage = text
            }
        }

        Maui.SectionItem
        {
            label1.text: i18n("Search Engine")
            label2.text: i18n("Engine used when entering a plain query.")

            TextField
            {
                Layout.fillWidth: true
                text: appSettings.searchEnginePage
                onEditingFinished: appSettings.searchEnginePage = text
            }
        }

        Maui.SectionItem
        {
            label1.text: i18n("User Agent")
            label2.text: i18n("Override the browser identity string sent to websites.")

            TextField
            {
                Layout.fillWidth: true
                placeholderText: i18n("Default")
                text: appSettings.customUserAgent
                onEditingFinished: appSettings.customUserAgent = text
            }
        }
    }

    Maui.SectionGroup
    {
        title: i18n("Downloads")

        Maui.FlexSectionItem
        {
            label1.text: i18n("Auto Save")
            label2.text: i18n("Download files without asking each time.")

            Switch
            {
                Layout.fillHeight: true
                checkable: true
                checked: appSettings.autoSave
                onToggled: appSettings.autoSave = !appSettings.autoSave
            }
        }

        ColumnLayout
        {
            Layout.fillWidth: true
            spacing: Maui.Style.space.medium

            Maui.ListDelegate
            {
                Layout.fillWidth: true

                template.iconSource: "folder-download"
                template.iconSizeHint: Maui.Style.iconSizes.small
                template.label1.text: i18n("Downloads")
                template.label2.text: root.normalizeDownloadsPath(appSettings.downloadsPath)

                template.content: ToolButton
                {
                    icon.name: "edit-clear"
                    flat: true
                    onClicked:
                    {
                        confirmationDialog.url = appSettings.downloadsPath
                        confirmationDialog.displayUrl = root.normalizeDownloadsPath(appSettings.downloadsPath)
                        confirmationDialog.open()
                    }
                }
            }

            Button
            {
                Layout.fillWidth: true
                text: i18n("Change")
                onClicked: _folderDialog.open()
            }

            FB.FileDialog
            {
                id: _folderDialog
                mode: FB.FileDialog.Modes.Open
                browser.settings.onlyDirs: true
                onFinished: function(paths)
                {
                    if(paths.length > 0)
                    {
                        const path = root.normalizeDownloadsPath(paths[0])
                        appSettings.downloadsPath = path
                    }
                }
            }
        }
    }

    Maui.FlexSectionItem
    {
        label1.text: i18n("Features")
        label2.text: i18n("Configure browser features and media behaviour.")

        ToolButton
        {
            icon.name: "go-next"
            checkable: true
            onToggled: control.addPage(_featuresComponent)
        }
    }

    Maui.FlexSectionItem
    {
        label1.text: i18n("Permissions")
        label2.text: i18n("Control which features websites are allowed to use.")

        ToolButton
        {
            icon.name: "go-next"
            checkable: true
            onToggled: control.addPage(_permissionsComponent)
        }
    }

    Maui.FlexSectionItem
    {
        label1.text: i18n("Privacy and Security")
        label2.text: i18n("Ad blocker, tracking, and data options.")

        ToolButton
        {
            icon.name: "go-next"
            checkable: true
            onToggled: control.addPage(_privacyComponent)
        }
    }

    Maui.FlexSectionItem
    {
        label1.text: i18n("Passwords")
        label2.text: i18n("Manage saved login credentials.")

        ToolButton
        {
            icon.name: "go-next"
            checkable: true
            onToggled: control.addPage(_passwordsComponent)
        }
    }

    // ── Features ─────────────────────────────────────────────────────────────

    Component
    {
        id: _featuresComponent

        Maui.SettingsPage
        {
            title: i18n("Features")

            Maui.SectionGroup
            {
                title: i18n("Site Behavior")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("WebGL")
                    label2.text: i18n("Enable hardware-accelerated 3D graphics.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.webGLEnabled
                        onToggled: appSettings.webGLEnabled = !appSettings.webGLEnabled
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Fullscreen")
                    label2.text: i18n("Allow web pages to request fullscreen mode.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.fullScreenSupportEnabled
                        onToggled: appSettings.fullScreenSupportEnabled = !appSettings.fullScreenSupportEnabled
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Error Pages")
                    label2.text: i18n("Show an error page for network failures.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.errorPageEnabled
                        onToggled: appSettings.errorPageEnabled = !appSettings.errorPageEnabled
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Dark Mode")
                    label2.text: i18n("Ask sites to use their dark theme.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.forceDarkMode
                        onToggled: appSettings.forceDarkMode = !appSettings.forceDarkMode
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Scroll Bars")
                    label2.text: i18n("Show scroll bars on web pages.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.showScrollBars
                        onToggled: appSettings.showScrollBars = !appSettings.showScrollBars
                    }
                }
            }

            Maui.SectionGroup
            {
                title: i18n("Appearance")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Tint Header Bar")
                    label2.text: i18n("Use the current page favicon to tint the browser header bar.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.headBarTintEnabled
                        onToggled: appSettings.headBarTintEnabled = !appSettings.headBarTintEnabled
                    }
                }
            }

            Maui.SectionGroup
            {
                title: i18n("Media Behavior")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("PDF Viewer")
                    label2.text: i18n("Open PDF documents in the browser instead of downloading.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.pdfViewerEnabled
                        onToggled: appSettings.pdfViewerEnabled = !appSettings.pdfViewerEnabled
                    }
                }


                Maui.FlexSectionItem
                {
                    label1.text: i18n("Block Autoplay")
                    label2.text: i18n("Require a user gesture before media starts playing.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.playbackRequiresUserGesture
                        onToggled: appSettings.playbackRequiresUserGesture = !appSettings.playbackRequiresUserGesture
                    }
                }
            }

            Maui.SectionGroup
            {
                title: i18n("Tab Behavior")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Tab Discard")
                    label2.text: i18n("Unload idle tabs to save memory. Select one to reload it.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.tabSleepEnabled
                        onToggled: appSettings.tabSleepEnabled = !appSettings.tabSleepEnabled
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Keep Pinned Tabs Loaded")
                    label2.text: i18n("Prevent pinned tabs from being discarded to free memory.")
                    Switch
                    {
                        checked: appSettings.keepPinnedLoaded
                        onToggled: appSettings.keepPinnedLoaded = checked
                    }
                }

                Maui.SectionItem
                {
                    visible: appSettings.tabSleepEnabled
                    label1.text: i18n("Tab Sleep (minutes)")
                    label2.text: i18n("How long a tab must be inactive before it is put to sleep.")

                    SpinBox
                    {
                        from: 1
                        to: 480
                        value: appSettings.tabSleepDelay
                        onValueModified: appSettings.tabSleepDelay = value
                    }
                }
            }

            Maui.SectionGroup
            {
                title: i18n("JavaScript")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Enable JavaScript")
                    label2.text: i18n("Most sites need JavaScript to work.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.javascriptEnabled
                        onToggled: appSettings.javascriptEnabled = !appSettings.javascriptEnabled
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Clipboard Access")
                    label2.text: i18n("Allow JavaScript to read from and write to the clipboard.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.javascriptCanAccessClipboard
                        onToggled: appSettings.javascriptCanAccessClipboard = !appSettings.javascriptCanAccessClipboard
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Open New Windows")
                    label2.text: i18n("Allow JavaScript to open new browser windows.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.javascriptCanOpenWindows
                        onToggled: appSettings.javascriptCanOpenWindows = !appSettings.javascriptCanOpenWindows
                    }
                }
            }

            Maui.SectionGroup
            {
                title: i18n("DRM Management")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Widevine DRM")
                    label2.text: (Fiery.WidevineInstaller.isInstalled && appSettings.widevineEnabled)
                                    ? i18n("Widevine %1 is active.", Fiery.WidevineInstaller.installedVersion || i18n("unknown"))
                                    : Fiery.WidevineInstaller.isInstalled
                                    ? i18n("Enable Widevine %1 to play protected content.", Fiery.WidevineInstaller.installedVersion || i18n("unknown"))
                                    : i18n("Download Widevine from Google on first use.")

                    Switch
                    {
                        id: _widevineSwitch
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.widevineEnabled
                        onToggled:
                        {
                            appSettings.widevineEnabled = !appSettings.widevineEnabled
                            if (appSettings.widevineEnabled && !Fiery.WidevineInstaller.isInstalled)
                                _widevinePrompt.open()
                        }
                    }
                }

                WidevinePrompt { id: _widevinePrompt }
            }
        }
    }

    // ── Permissions ──────────────────────────────────────────────────────────

    Component
    {
        id: _permissionsComponent

        Maui.SettingsPage
        {
            title: i18n("Permissions")

            Maui.SectionGroup
            {
                title: i18n("Global Site Permissions")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Notifications")
                    label2.text: i18n("Allow websites to send desktop notifications.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.allowNotifications
                        onToggled: appSettings.allowNotifications = !appSettings.allowNotifications
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Location")
                    label2.text: i18n("Allow websites to request your geographic location.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.allowGeolocation
                        onToggled: appSettings.allowGeolocation = !appSettings.allowGeolocation
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Microphone")
                    label2.text: i18n("Allow websites to access your microphone.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.allowMicrophone
                        onToggled: appSettings.allowMicrophone = !appSettings.allowMicrophone
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Camera")
                    label2.text: i18n("Allow websites to access your camera.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.allowCamera
                        onToggled: appSettings.allowCamera = !appSettings.allowCamera
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Screen Capture")
                    label2.text: i18n("Allow websites to record your screen or desktop audio.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.allowDesktopCapture
                        onToggled: appSettings.allowDesktopCapture = !appSettings.allowDesktopCapture
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Pointer Lock")
                    label2.text: i18n("Let sites lock and hide the pointer.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.allowMouseLock
                        onToggled: appSettings.allowMouseLock = !appSettings.allowMouseLock
                    }
                }
            }
        }
    }

    // ── Privacy and Security ───────────────────────────────────────────────────

    Component
    {
        id: _privacyComponent

        Maui.SettingsPage
        {
            title: i18n("Privacy and Security")

            Maui.SectionGroup
            {
                title: i18n("Tracking and Ads")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Do Not Track")
                    label2.text: i18n("Ask sites not to track you. They may ignore this.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.doNotTrack
                        onToggled: appSettings.doNotTrack = !appSettings.doNotTrack
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Ad Blocker")
                    label2.text: i18n("Block ads and trackers. Reload pages to apply.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.adBlockEnabled
                        onToggled: appSettings.adBlockEnabled = !appSettings.adBlockEnabled
                    }
                }

                Maui.FlexSectionItem
                {
                    visible: _requestInterceptor.filterListsSupported
                    enabled: appSettings.adBlockEnabled
                    label1.text: i18n("Cosmetic Filtering")
                    label2.text: i18n("Hide ad containers and empty spaces after reloading the page.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checked: appSettings.cosmeticFiltering
                        onToggled: appSettings.cosmeticFiltering = checked
                    }
                }

                Maui.FlexSectionItem
                {
                    visible: _requestInterceptor.filterListsSupported
                    enabled: appSettings.adBlockEnabled
                    label1.text: i18n("Automatic Filter Updates")
                    label2.text: i18n("Check for updates to EasyList and EasyPrivacy daily.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checked: appSettings.automaticFilterUpdates
                        onToggled: appSettings.automaticFilterUpdates = checked
                    }
                }

                Maui.FlexSectionItem
                {
                    visible: _requestInterceptor.filterListsSupported
                    enabled: appSettings.adBlockEnabled
                    label1.text: i18n("Filter Lists")
                    label2.text: i18n("Download the latest EasyList and EasyPrivacy filters.")

                    Button
                    {
                        text: i18n("Update")
                        enabled: !_requestInterceptor.updatingFilters
                        onClicked: _requestInterceptor.updateFiltersNow()
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Strip Tracking Parameters")
                    label2.text: i18n("Remove tracking codes from links before opening them.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.stripTrackingParams
                        onToggled: appSettings.stripTrackingParams = !appSettings.stripTrackingParams
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Global Privacy Control")
                    label2.text: i18n("Ask sites not to sell or share your data.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.globalPrivacyControl
                        onToggled: appSettings.globalPrivacyControl = !appSettings.globalPrivacyControl
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Block AMP Links")
                    label2.text: i18n("Open original pages instead of AMP versions.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.blockAmpLinks
                        onToggled: appSettings.blockAmpLinks = !appSettings.blockAmpLinks
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Subscribe and Ad-Block Popup Blocker")
                    label2.text: i18n("Hide subscription and ad blocker pop-ups.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.subscribeBlockerEnabled
                        onToggled: appSettings.subscribeBlockerEnabled = !appSettings.subscribeBlockerEnabled
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Ad-Blocker Detection Bypass")
                    label2.text: i18n("Bypass prompts to disable your ad blocker.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.adblockDetectionBlockerEnabled
                        onToggled: appSettings.adblockDetectionBlockerEnabled = !appSettings.adblockDetectionBlockerEnabled
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Cookie Banner Blocker")
                    label2.text: i18n("Automatically remove cookie consent popups and GDPR banners.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.cookieBannerBlocker
                        onToggled: appSettings.cookieBannerBlocker = !appSettings.cookieBannerBlocker
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Block Third-Party Cookies")
                    label2.text: i18n("Block third-party cookies. Some sign-ins may fail.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.blockThirdPartyCookies
                        onToggled: appSettings.blockThirdPartyCookies = !appSettings.blockThirdPartyCookies
                    }
                }

                Maui.FlexSectionItem
                {
                    visible: appSettings.blockThirdPartyCookies
                    label1.text: i18n("Cookie Exceptions")
                    label2.text: i18n("Sites listed here may set third-party cookies even when blocking is enabled. Enter the domain only (e.g. accounts.google.com).")

                    Button
                    {
                        text: i18n("Add Site")
                        onClicked: _whitelistDialog.open()
                    }
                }

                // One row per whitelisted domain, visible only while blocking is on.
                Repeater
                {
                    model: appSettings.blockThirdPartyCookies
                           ? (function() { try { return JSON.parse(appSettings.thirdPartyCookiesWhitelistJson) } catch(e) { return [] } })()
                           : []

                    Maui.FlexSectionItem
                    {
                        required property string modelData
                        required property int    index

                        label1.text: modelData
                        label2.text: ""

                        ToolButton
                        {
                            icon.name: "list-remove"
                            onClicked:
                            {
                                var list = (function() { try { return JSON.parse(appSettings.thirdPartyCookiesWhitelistJson) } catch(e) { return [] } })()
                                list.splice(index, 1)
                                appSettings.thirdPartyCookiesWhitelistJson = JSON.stringify(list)
                            }
                        }
                    }
                }

                // Add-domain dialog, shared with the "Add Site" button above.
                Dialog
                {
                    id: _whitelistDialog
                    title: i18n("Add Cookie Exception")
                    standardButtons: Dialog.Ok | Dialog.Cancel
                    anchors.centerIn: parent

                    TextField
                    {
                        id: _whitelistField
                        width: parent.width
                        placeholderText: "accounts.example.com"
                        Keys.onReturnPressed: _whitelistDialog.accept()
                    }

                    onOpened: { _whitelistField.text = ""; _whitelistField.forceActiveFocus() }

                    onAccepted:
                    {
                        var domain = _whitelistField.text.trim().toLowerCase()
                        if (!domain) return
                        var list = (function() { try { return JSON.parse(appSettings.thirdPartyCookiesWhitelistJson) } catch(e) { return [] } })()
                        if (list.indexOf(domain) < 0)
                        {
                            list.push(domain)
                            appSettings.thirdPartyCookiesWhitelistJson = JSON.stringify(list)
                        }
                    }
                }
            }

            Maui.SectionGroup
            {
                title: i18n("Security")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("HTTPS-Only Mode")
                    label2.text: i18n("Sites without HTTPS won’t load.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.httpsOnly
                        onToggled: appSettings.httpsOnly = !appSettings.httpsOnly
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("DNS over HTTPS")
                    label2.text: i18n("Encrypt DNS lookups after restart.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.dohEnabled
                        onToggled: appSettings.dohEnabled = !appSettings.dohEnabled
                    }
                }

                Maui.FlexSectionItem
                {
                    visible: appSettings.dohEnabled
                    label1.text: i18n("DoH Resolver URL")
                    label2.text: i18n("HTTPS endpoint for the DNS resolver.")

                    Button
                    {
                        text: i18n("Edit")
                        onClicked: _dohUrlDialog.open()
                    }
                }

                Maui.InfoDialog
                {
                    id: _dohUrlDialog
                    parent: Overlay.overlay
                    anchors.centerIn: parent
                    padding: 0
                    spacing: Maui.Style.space.small
                    width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
                    height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight

                    Binding
                    {
                        target: _dohUrlDialog.contentItem
                        property: "rightPadding"
                        value: Maui.Style.contentMargins + _dohUrlDialog.contentItem.effectiveScrollBarWidth
                    }

                    Binding
                    {
                        target: _dohUrlDialog.footer
                        property: "padding"
                        value: Maui.Style.contentMargins
                    }

                    modal: true
                    title: i18n("DNS over HTTPS")
                    standardButtons: Dialog.Save | Dialog.Cancel

                    Component.onCompleted: standardButton(Dialog.Save).text = i18n("Save")

                    onOpened:
                    {
                        _dohUrlField.text = appSettings.dohUrl
                        _dohUrlField.forceActiveFocus()
                    }

                    onAccepted: appSettings.dohUrl = _dohUrlField.text.trim() || _dohUrlField.placeholderText

                    Maui.FlexSectionItem
                    {
                        id: _dohUrlSection
                        Layout.fillWidth: true
                        wide: false
                        flat: true
                        leftPadding: 0
                        rightPadding: 0
                        label1.text: i18n("DoH Resolver URL")
                        label2.text: i18n("Leave blank for Cloudflare (default).")
                        label2.wrapMode: Text.WordWrap

                        Maui.TextField
                        {
                            id: _dohUrlField
                            Layout.fillWidth: true
                            Accessible.name: _dohUrlSection.label1.text
                            placeholderText: "https://cloudflare-dns.com/dns-query"
                            inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
                            onAccepted: _dohUrlDialog.accept()
                        }
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("WebRTC IP Protection")
                    label2.text: i18n("Use only public IP addresses for WebRTC.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.webRTCPublicInterfacesOnly
                        onToggled: appSettings.webRTCPublicInterfacesOnly = !appSettings.webRTCPublicInterfacesOnly
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("DNS Prefetch")
                    label2.text: i18n("Pre-resolve DNS for links on the page to speed up navigation.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.dnsPrefetchEnabled
                        onToggled: appSettings.dnsPrefetchEnabled = !appSettings.dnsPrefetchEnabled
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Local Storage")
                    label2.text: i18n("Allow websites to store data locally in the browser.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.localStorageEnabled
                        onToggled: appSettings.localStorageEnabled = !appSettings.localStorageEnabled
                    }
                }
            }

            Maui.SectionGroup
            {
                title: i18n("Clear Browsing Data")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Browsing History")
                    label2.text: i18n("Clear all visited URLs and page titles.")

                    Button
                    {
                        text: i18n("Clear")
                        enabled: !appSettings.clearSessionOnExit
                        onClicked: Fiery.History.clearAll()
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Site Cache")
                    label2.text: i18n("Clear cached images and files.")

                    Button
                    {
                        text: i18n("Clear")
                        enabled: !appSettings.clearSessionOnExit
                        onClicked: root.profile.clearHttpCache()
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Cookies and Site Data")
                    label2.text: i18n("Clear cookies stored by websites.")

                    Button
                    {
                        text: i18n("Clear")
                        enabled: !appSettings.clearSessionOnExit
                        onClicked: root.profile.cookieStore.deleteAllCookies()
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Clear Session on Exit")
                    label2.text: i18n("Forget the current session when the app closes.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.clearSessionOnExit
                        onToggled: appSettings.clearSessionOnExit = !appSettings.clearSessionOnExit
                    }
                }
            }
        }
    }

    // ── Passwords ────────────────────────────────────────────────────────────

    Component
    {
        id: _passwordsComponent

        Maui.SettingsPage
        {
            id: _passwordsPage
            title: i18n("Passwords and Autofill")
            property string credentialsSearchQuery: ""

            Maui.SectionGroup
            {
                title: i18n("Clear Passwords")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Remove Saved Credentials")
                    label2.text: i18n("Permanently delete all stored credentials.")

                    Button
                    {
                        text: i18n("Clear")
                        enabled: Fiery.PasswordManager.entries.length > 0
                        onClicked: _clearPasswordsDialog.open()
                    }

                    Dialog
                    {
                        id: _clearPasswordsDialog
                        title: i18n("Clear All Passwords?")
                        standardButtons: Dialog.Discard | Dialog.Cancel
                        Component.onCompleted: standardButton(Dialog.Discard).text = i18n("Clear")
                        anchors.centerIn: parent

                        Label
                        {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: i18n("This will permanently delete all saved credentials. This cannot be undone.")
                        }

                        onDiscarded:
                        {
                            var all = Fiery.PasswordManager.entries
                            for (var i = 0; i < all.length; i++)
                                Fiery.PasswordManager.remove(all[i].host, all[i].username)
                        }
                    }
                }
            }

            Maui.SectionGroup
            {
                title: i18n("Password Management")

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Show Password Details")
                    label2.text: i18n("Show usernames, password fields and actions.")

                    Switch
                    {
                        Layout.fillHeight: true
                        checkable: true
                        checked: appSettings.showPasswordDetails
                        onToggled: appSettings.showPasswordDetails = !appSettings.showPasswordDetails
                    }
                }

                Maui.FlexSectionItem
                {
                    label1.text: i18n("Add Credentials")
                    label2.text: i18n("Add a credential manually when a site does not save it automatically.")

                    Button
                    {
                        text: i18n("Add")
                        onClicked: _addCredentialsDialog.open()
                    }

                    Maui.InfoDialog
                    {
                        id: _addCredentialsDialog
                        Binding
                        {
                            target: _addCredentialsDialog.footer.contentItem
                            property: "layoutDirection"
                            value: Qt.RightToLeft
                        }
                        padding: 0
                        spacing: Maui.Style.space.small
                        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
                        height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
                        Binding
                        {
                            target: _addCredentialsDialog.contentItem
                            property: "rightPadding"
                            value: Maui.Style.contentMargins + _addCredentialsDialog.contentItem.effectiveScrollBarWidth
                        }
                        Binding
                        {
                            target: _addCredentialsDialog.footer
                            property: "padding"
                            value: Maui.Style.contentMargins
                        }
                        title: i18n("Add Credentials")
                        standardButtons: Dialog.Ok | Dialog.Cancel
                        Component.onCompleted:
                        {
                            const saveButton = standardButton(Dialog.Ok)
                            saveButton.text = i18n("Save")
                            saveButton.enabled = Qt.binding(() => pendingHost.trim().length > 0
                                && pendingUsername.trim().length > 0)
                        }

                        property string pendingHost: ""
                        property string pendingUsername: ""
                        property string pendingPassword: ""

                        onOpened:
                        {
                            pendingHost = ""
                            pendingUsername = ""
                            pendingPassword = ""
                            _addHostField.text = ""
                            _addUsernameField.text = ""
                            _addPasswordField.text = ""
                            _addHostField.forceActiveFocus()
                        }

                        onAccepted:
                        {
                            const host = pendingHost.trim()
                            const username = pendingUsername.trim()
                            const password = pendingPassword

                            if (host.length === 0 || username.length === 0)
                                return

                            Fiery.PasswordManager.save(host, username, password)
                        }

                        Maui.SectionItem
                        {
                            flat: true
                            leftPadding: 0
                            rightPadding: 0
                            label2.wrapMode: Text.WordWrap
                            label1.text: i18n("Domain")
                            label2.text: i18n("The site where the credential is used.")

                            Maui.TextField
                            {
                                id: _addHostField
                                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
                                Maui.Controls.status: text.trim().length > 0 ? Maui.Controls.Normal : Maui.Controls.Negative
                                Maui.Controls.subtitle: text.trim().length > 0 ? "" : i18n("Enter the site domain.")
                                Layout.fillWidth: true
                                placeholderText: "accounts.example.com"
                                onTextChanged: _addCredentialsDialog.pendingHost = text
                            }
                        }

                        Maui.SectionItem
                        {
                            flat: true
                            leftPadding: 0
                            rightPadding: 0
                            label2.wrapMode: Text.WordWrap
                            label1.text: i18n("Username")
                            label2.text: i18n("The login name or email address.")

                            Maui.TextField
                            {
                                id: _addUsernameField
                                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhSensitiveData
                                Maui.Controls.status: text.trim().length > 0 ? Maui.Controls.Normal : Maui.Controls.Negative
                                Maui.Controls.subtitle: text.trim().length > 0 ? "" : i18n("Enter the login name or email address.")
                                Layout.fillWidth: true
                                placeholderText: "name@example.com"
                                onTextChanged: _addCredentialsDialog.pendingUsername = text
                            }
                        }

                        Maui.SectionItem
                        {
                            flat: true
                            leftPadding: 0
                            rightPadding: 0
                            label2.wrapMode: Text.WordWrap
                            label1.text: i18n("Password")
                            label2.text: i18n("The password to store for this site.")

                            Maui.TextField
                            {
                                id: _addPasswordField
                                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhHiddenText | Qt.ImhSensitiveData
                                Layout.fillWidth: true
                                placeholderText: i18n("Enter the password to save")
                                echoMode: TextInput.Password
                                onTextChanged: _addCredentialsDialog.pendingPassword = text
                            }
                        }
                    }
                }
                Maui.SectionItem
                {
                    label1.text: i18n("Search")
                    label2.text: i18n("Filter saved credentials by domain.")

                    Maui.SearchField
                    {
                        Layout.fillWidth: true
                        placeholderText: "Search by domain"
                        text: _passwordsPage.credentialsSearchQuery
                        onTextChanged: _passwordsPage.credentialsSearchQuery = text
                    }
                }

                Maui.SectionItem
                {
                    visible: Fiery.PasswordManager.entries.length === 0
                    label1.text: i18n("No saved passwords")
                    label2.text: i18n("Passwords are offered for saving when you sign in to a site.")
                }

                Repeater
                {
                    model: Fiery.PasswordManager.entries

                    delegate: Maui.SectionItem
                    {
                        required property var modelData

                        visible: (_passwordsPage.credentialsSearchQuery || "").length === 0
                                 || String(modelData.host || "").toLowerCase().indexOf((_passwordsPage.credentialsSearchQuery || "").toLowerCase()) !== -1

                        property string passwordCache: ""

                        Component.onCompleted: loadPassword()

                        label1.text: modelData.host
                        label2.text: modelData.username
                        label2.visible: appSettings.showPasswordDetails

                        function currentPassword()
                        {
                            if (passwordField.editMode)
                                return passwordField.text

                            if (_revealBtn.checked)
                                return passwordCache

                            return passwordCache
                        }

                        function loadPassword()
                        {
                            if ((passwordCache || "").length > 0)
                                return passwordCache

                            var creds = Fiery.PasswordManager.find(modelData.host) || []
                            for (var i = 0; i < creds.length; i++)
                            {
                                if (creds[i].username === modelData.username)
                                {
                                    passwordCache = creds[i].password || ""
                                    return passwordCache
                                }
                            }

                            return ""
                        }

                        template.content: RowLayout
                        {
                            visible: appSettings.showPasswordDetails
                            Layout.alignment: Qt.AlignTop | Qt.AlignRight
                            spacing: Maui.Style.space.small

                            Button
                            {
                                id: _editBtn
                                checkable: true
                                text: checked ? i18n("Save") : i18n("Edit")
                                onToggled:
                                {
                                    if (checked)
                                    {
                                        passwordField.editMode = true
                                        passwordField.text = loadPassword()
                                        passwordField.forceActiveFocus()
                                        passwordField.selectAll()
                                    }
                                    else
                                    {
                                        Fiery.PasswordManager.save(modelData.host, modelData.username, passwordField.text)
                                        passwordCache = passwordField.text
                                        passwordField.editMode = false
                                        _revealBtn.checked = false
                                    }
                                }
                            }

                            Button
                            {
                                id: _revealBtn
                                checkable: true
                                text: checked ? i18n("Hide") : i18n("Show")
                                enabled: !passwordField.editMode
                                onToggled:
                                {
                                    if (checked)
                                        loadPassword()
                                }
                            }

                            Button
                            {
                                text: i18n("Remove")
                                onClicked: Fiery.PasswordManager.remove(modelData.host, modelData.username)
                            }
                        }

                        Maui.TextField
                        {
                            id: passwordField
                            visible: appSettings.showPasswordDetails
                            Layout.fillWidth: true
                            readOnly: !editMode
                            text: currentPassword()
                            property bool editMode: false
                            selectByMouse: true
                            echoMode: editMode || _revealBtn.checked ? TextInput.Normal : TextInput.Password
                            font.family: Maui.Style.monospacedFont.family
                            onEditingFinished:
                            {
                                if (editMode)
                                {
                                    Fiery.PasswordManager.save(modelData.host, modelData.username, text)
                                    passwordCache = text
                                    editMode = false
                                    _editBtn.checked = false
                                }
                            }
                        }

                    }
                }
            }
        }
    }

}
