import QtQuick
import QtQml
import QtQuick.Controls

import QtWebEngine
import org.mauikit.controls as Maui
import org.mauikit.filebrowsing as FB
import org.maui.fiery as Fiery


Maui.SplitViewItem
{
    id: control
    property alias url : _webView.url
    property alias webView : _webView
    property WebEngineProfile browserProfile: root.profile

    property var pipWindow: null
    property var originalParent: null
    readonly property bool inPip: pipWindow !== null

    function togglePip(target)
    {
        if (inPip) {
            pipWindow.close()
            return
        }
        const serial = _loadSerial
        const script = "(function(){" + fieryPip + "\nreturn showFieryVideo(" + JSON.stringify(target) + ");})()"
        _webView.runJavaScript(script, WebEngineScript.ApplicationWorld, function(ok) {
            if (!ok || serial !== control._loadSerial || control.inPip)
                return
            control.originalParent = _webView.parent
            control.pipWindow = _pipComponent.createObject(control._hostWindow)
            _webView.parent = control.pipWindow.player
            control.pipWindow.show()
        })
    }

    function returnVideo()
    {
        if (!inPip)
            return
        const owner = splitView.ownerView
        if (owner.privateMode !== browserProfile.offTheRecord)
            owner.privateMode = browserProfile.offTheRecord
        const index = owner.tabIndex(owner.activeView, splitView)
        pipWindow.close()
        if (index >= 0) {
            owner.activeView.setCurrentIndex(index)
            splitView.currentIndex = splitIndex
            _webView.forceActiveFocus()
            _hostWindow.raise()
            _hostWindow.requestActivate()
        }
    }

    Component
    {
        id: _pipComponent
        Maui.BaseWindow
        {
            visible: false
            title: control.title
            flags: Qt.Window | Qt.WindowStaysOnTopHint
            width: Math.max(minimumWidth, control._hostWindow.width / 3)
            height: Math.max(minimumHeight, width * 9 / 16)
            footer: ToolButton
            {
                text: i18n("Return to Tab")
                icon.name: "go-previous"
                onClicked: control.returnVideo()
            }
            readonly property alias player: _player
            Item { id: _player; anchors.fill: parent }
            onClosing: {
                _webView.parent = control.originalParent
                control.pipWindow = null
                control.originalParent = null
                _webView.runJavaScript("globalThis.restoreFieryVideo?.()", WebEngineScript.ApplicationWorld, function() {})
                destroy()
            }
        }
    }

    Maui.Holder
    {
        anchors.fill: parent
        visible: control.inPip
        title: i18n("Playing in Picture-in-Picture")
        Action
        {
            text: i18n("Return to Tab")
            onTriggered: control.returnVideo()
        }
    }

    readonly property var siteRule: browserProfile && !browserProfile.offTheRecord
        ? root.siteRules[_requestInterceptor.siteKey(_webView.url)] || {} : {}
    readonly property bool blockAds: appSettings.adBlockEnabled && !siteRule.allowAds
    property int captureCount: 0
    property bool _edited: false
    property int _wakeLocks: 0
    property bool _crashed: false
    readonly property bool _canFreeze: !tabSelected && !overviewMode && !inPip && !_webView.visible
        && !_webView.loading && !_webView.recentlyAudible && !_mediaPlaying && !_wakeLocks
        && !_crashed && !_webFullScreen && !_isSleeping && !captureCount
        && _webView.url.toString().length > 0 && _webView.url.toString() !== "about:blank"
        && _webView.recommendedState !== WebEngineView.LifecycleState.Active
    readonly property bool canDiscard: _canFreeze && !_edited
        && !(splitView && splitView.pinned && appSettings.keepPinnedLoaded)
        && _webView.recommendedState === WebEngineView.LifecycleState.Discarded

    function discard()
    {
        if (!canDiscard)
            return
        _isSleeping = true
        _webView.lifecycleState = WebEngineView.LifecycleState.Discarded
        _isSleeping = _webView.lifecycleState === WebEngineView.LifecycleState.Discarded
    }

    on_CanFreezeChanged: {
        if (!_isSleeping)
            _webView.lifecycleState = _canFreeze ? WebEngineView.LifecycleState.Frozen : WebEngineView.LifecycleState.Active
    }

    onTabSelectedChanged: {
        if (tabSelected && _webView) {
            _webView.lifecycleState = WebEngineView.LifecycleState.Active
            _isSleeping = false
        }
    }
    property bool tabSelected: true
    property bool faviconRenderingEnabled: true
    readonly property string title : _webView.title.length ? _webView.title : "Fiery"
    readonly property string iconName: _faviconSource
    readonly property url faviconSource: _faviconSource
    property url _faviconSource: ""
    property url _faviconCandidate: ""
    property url _faviconPageUrl: ""
    property var _faviconResult: null

    function _faviconFilePath(source, offTheRecord)
    {
        const root = offTheRecord ? fieryFaviconTempPath : fieryFaviconCachePath
        return root.length > 0
                ? root + "/fiery-" + (offTheRecord ? "private-" : "")
                  + "favicon-" + Qt.md5(String(source)) + ".png"
                : ""
    }
    function _faviconSourceUrl(path)
    {
        return path.length > 0 ? "file://" + path : ""
    }
    function _requestFavicon()
    {
        if (!faviconRenderingEnabled
                || _webView.lifecycleState === WebEngineView.LifecycleState.Discarded)
        {
            return
        }

        const pageUrl = _webView.url.toString()
        if (!pageUrl || pageUrl === "about:blank")
            return

        _faviconCandidate = ""
        _faviconSource = ""
        _faviconPageUrl = pageUrl

        _webView.runJavaScript(
            "(function(){"
            + "var links=document.querySelectorAll('link[rel~=' + JSON.stringify('icon') + '],link[rel=' + JSON.stringify('shortcut icon') + '],link[rel=' + JSON.stringify('apple-touch-icon') + ']');"
            + "for(var i=0;i<links.length;i++){if(links[i].href)return links[i].href;}"
            + "try{return new URL('/favicon.ico',document.baseURI).href;}catch(e){return '';}"
            + "})()",
            function(result)
            {
                if (!faviconRenderingEnabled
                        || _webView.lifecycleState === WebEngineView.LifecycleState.Discarded
                        || _webView.url.toString() !== pageUrl
                        || String(_faviconPageUrl) !== pageUrl)
                    return

                if (typeof result === "string" && result.length > 0)
                    _faviconCandidate = result
            })
    }
    property url previewSource: ""
    property var previewResult: null
    property bool overviewMode: false
    property bool _returningFromOverview: false
    property bool _mediaPlaying: false
    property bool videoPlaying: false
    property int _surfaceResyncNudge: 0
    property var splitView: null
    property int splitIndex: -1
    padding: 0
    onOverviewModeChanged: {
        if (overviewMode)
            _returningFromOverview = true
    }

    function capturePreview()
    {
        if (!control.visible || !_webView.visible || _webView.width <= 0 || _webView.height <= 0)
        {
            return
        }

        _webView.grabToImage(function(result)
        {
            if (result && result.url)
            {
                control.previewResult = result
                control.previewSource = result.url
            }
        })
    }

    height: ListView.view ? ListView.view.height : 0
    width:  ListView.view ? ListView.view.width : 0

    Maui.Controls.title: title
    Maui.Controls.toolTipText:  _webView.url

    property bool _webFullScreen: false
    property string _hoveredUrl: ""

    Connections
    {
        target: _webView
        function onActiveFocusChanged()
        {
            if (_webView.activeFocus && control.splitView && control.splitIndex >= 0)
                control.splitView.currentIndex = control.splitIndex
        }
    }
    property var _pendingFileRequest: null
    readonly property var _hostWindow: control.Window.window

    property bool _isSleeping: false
    property bool _drmNotified: false
    property int _loadSerial: 0
    property int _fillPromptedLoadSerial: -1
    property int _autofillPromptSuppressLoadSerial: -1
    property string _autofillPromptSuppressHost: ""
    property bool _autofillPromptPending: false
    property bool _savePromptPending: false
    property int _savePromptMiss: 0

    WidevinePrompt { id: _widevinePrompt }

    Timer
    {
        id: _savePromptTimer
        repeat: true
        interval: 350
        running: false
        onTriggered:
        {
            if (!control._savePromptPending || _webView.profile.offTheRecord)
            {
                _savePromptTimer.stop()
                return
            }

            _webView.runJavaScript(_webView._credentialHarvestScript, function(result)
            {
                if (!result)
                {
                    if (++control._savePromptMiss >= 3)
                    {
                        control._savePromptPending = false
                        _savePromptTimer.stop()
                    }
                    return
                }

                try
                {
                    var cred = JSON.parse(result)
                    if (!cred || !cred.p)
                    {
                        control._savePromptPending = false
                        control._savePromptMiss = 0
                        _savePromptTimer.stop()
                        return
                    }

                    _webView.runJavaScript(_webView._loginFormProbeScript, function(visible)
                    {
                        if (visible === true)
                        {
                            control._savePromptMiss = 0
                            return
                        }

                        if (++control._savePromptMiss < 2)
                            return

                        control._savePromptPending = false
                        control._savePromptMiss = 0
                        _savePromptTimer.stop()
                        Fiery.PasswordManager.requestSave(cred.h, cred.u || "", cred.p)
                    })
                }
                catch(e)
                {
                    control._savePromptPending = false
                    control._savePromptMiss = 0
                    _savePromptTimer.stop()
                }
            })
        }
    }

    function _requestAutofillPromptCheck()
    {
        if (_webView.profile.offTheRecord)
            return

        try
        {
            const host = new URL(_webView.url.toString()).hostname
            const loadSerial = control._loadSerial
            if (!host || !Fiery.PasswordManager.hasCredentials(host))
                return

            _webView.runJavaScript(_webView._loginFormProbeScript, function(result)
            {
                if (loadSerial !== control._loadSerial
                        || control._fillPromptedLoadSerial === loadSerial)
                {
                    return
                }

                if (host === control._autofillPromptSuppressHost
                        && loadSerial === control._autofillPromptSuppressLoadSerial)
                {
                    control._autofillPromptPending = false
                    return
                }

                if (result !== true || !control.visible)
                {
                    control._autofillPromptPending = true
                    return
                }

                control._fillPromptedLoadSerial = loadSerial
                control._autofillPromptPending = false
                _fillPasswordAction.host = host
                root.notify("dialog-password",
                            i18n("Saved Password"),
                            i18n("Fill credentials for %1?", host),
                            [_fillPasswordAction, _dismissFillAction])
            })
        }
        catch(e) {}
    }


    Timer
    {
        running: appSettings.tabSleepEnabled && control.canDiscard
        interval: Math.max(1, appSettings.tabSleepDelay) * 60000
        onTriggered: control.discard()
    }

    ToolButton
    {
        z: 10
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Maui.Style.space.medium
        visible: control._webFullScreen
        icon.name: "view-restore"
        ToolTip.text: i18n("Exit Full Screen")
        ToolTip.visible: hovered
        ToolTip.delay: 1000
        onClicked: _webView.triggerWebAction(WebEngineView.ExitFullScreen)
    }

    // Anti-phishing overlay shown for 4 s on fullscreen entry.
    Rectangle
    {
        id: _fullscreenOverlay
        z: 100
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Maui.Style.space.big

        visible: false
        radius: Maui.Style.radiusV
        color: Maui.Theme.backgroundColor
        border.color: Maui.Theme.textColor
        border.width: 1
        opacity: 0.95

        width:  _fullscreenLabel.implicitWidth  + Maui.Style.space.huge * 2
        height: _fullscreenLabel.implicitHeight + Maui.Style.space.medium * 2

        Label
        {
            id: _fullscreenLabel
            anchors.centerIn: parent
            color: Maui.Theme.textColor
            text:
            {
                var host = ""
                try { host = new URL(_webView.url.toString()).hostname } catch(e) {}
                return host.length > 0
                    ? i18n("%1 is now fullscreen • Press Esc to exit", host)
                    : i18n("Page is now fullscreen • Press Esc to exit")
            }
        }

        Timer
        {
            id: _fullscreenOverlayTimer
            interval: 4000
            onTriggered: _fullscreenOverlay.visible = false
        }
    }

    Shortcut
    {
        sequence: "Escape"
        enabled: control._webFullScreen
        onActivated: _webView.triggerWebAction(WebEngineView.ExitFullScreen)
    }

    DropArea
    {
        anchors.fill: parent
        keys: ["text/uri-list", "text/plain"]

        onDropped: (drop) =>
        {
            var url = ""
            if (drop.hasUrls)
                url = drop.urls[0].toString()
            else
                url = drop.text.trim()

            if (url.length > 0)
                control.openUrl(url)
        }
    }

    ActionsMenu
    {
        id: _menu
        webView: _webView
        webFullScreen: control._webFullScreen
        sourcePane: control
    }

    FB.FileDialog
    {
        id: _fileDialog

        function closeIfOpen()
        {
            if (typeof _fileDialog.close === "function" && _fileDialog.visible)
                _fileDialog.close()
        }

        function acceptPendingRequest(req, files)
        {
            if (!req)
                return

            if (typeof req.dialogAccept === "function")
                req.dialogAccept(files)
            else if (typeof req.acceptFiles === "function")
                req.acceptFiles(files)

            closeIfOpen()
            Qt.callLater(function() { _webView.forceActiveFocus() })
        }

        function rejectPendingRequest(req)
        {
            if (!req)
                return

            if (typeof req.dialogReject === "function")
                req.dialogReject()
            else if (typeof req.reject === "function")
                req.reject()

            closeIfOpen()
            Qt.callLater(function() { _webView.forceActiveFocus() })
        }

        onFinished: function(paths)
        {
            if (control._pendingFileRequest === null)
            {
                closeIfOpen()
                return
            }

            var req = control._pendingFileRequest
            control._pendingFileRequest = null

            if (paths.length > 0)
            {
                var filePaths = paths.map(function(p)
                {
                    var s = p.toString()
                    return decodeURIComponent(s.startsWith("file://") ? s.slice(7) : s)
                })
                acceptPendingRequest(req, filePaths)
            }
            else
            {
                rejectPendingRequest(req)
            }

            // Defensive close in case the picker leaves a lingering modal layer.
            Qt.callLater(function() { closeIfOpen() })
        }

        onVisibleChanged:
        {
            if (!visible && control._pendingFileRequest !== null)
            {
                rejectPendingRequest(control._pendingFileRequest)
                control._pendingFileRequest = null
            }
        }
    }

    Dialog
    {
        id: _jsDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        closePolicy: Popup.CloseOnEscape
        padding: Maui.Style.space.big

        property var dialogRequest: null
        property bool _handled: false

        readonly property bool _isPrompt: dialogRequest == null
            ? false
            : dialogRequest.type === JavaScriptDialogRequest.DialogTypePrompt

        width: Math.min(Math.max(control.width - Maui.Style.space.big * 2, 320), 460)
        title:
        {
            if (dialogRequest == null)
                return ""

            switch (dialogRequest.type)
            {
                case JavaScriptDialogRequest.DialogTypeAlert:
                    return i18n("Alert")
                case JavaScriptDialogRequest.DialogTypeConfirm:
                    return i18n("Confirmation")
                case JavaScriptDialogRequest.DialogTypePrompt:
                    return i18n("Prompt")
                case JavaScriptDialogRequest.DialogTypeBeforeUnload:
                    return i18n("Leave This Page?")
                default:
                    return i18n("Message")
            }
        }

        standardButtons: dialogRequest == null
            ? Dialog.Ok | Dialog.Cancel
            : (dialogRequest.type === JavaScriptDialogRequest.DialogTypeAlert ? Dialog.Ok : Dialog.Ok | Dialog.Cancel)

        function openRequest(request)
        {
            if (dialogRequest && _handled == false)
                dialogRequest.dialogReject()

            dialogRequest = request
            _handled = false
            _promptField.text = _isPrompt ? request.defaultText : ""
            open()
            Qt.callLater(function() {
                if (_isPrompt)
                    _promptField.forceActiveFocus()
                else {
                    const okButton = _jsDialog.standardButton(Dialog.Ok)
                    if (okButton)
                        okButton.forceActiveFocus()
                }
            })
        }

        onAccepted:
        {
            if (dialogRequest == null)
                return

            _handled = true
            if (_isPrompt)
                dialogRequest.dialogAccept(_promptField.text)
            else
                dialogRequest.dialogAccept()

            dialogRequest = null
        }

        onRejected:
        {
            if (dialogRequest == null)
                return

            _handled = true
            dialogRequest.dialogReject()
            dialogRequest = null
        }

        onClosed:
        {
            if (dialogRequest && _handled == false)
            {
                dialogRequest.dialogReject()
                dialogRequest = null
            }

            _handled = false
        }

        Column
        {
            width: parent.width
            spacing: Maui.Style.space.medium

            Label
            {
                width: parent.width
                wrapMode: Text.WordWrap
                text: _jsDialog.dialogRequest ? _jsDialog.dialogRequest.message : ""
            }

            TextField
            {
                id: _promptField
                width: parent.width
                visible: _jsDialog._isPrompt
                onAccepted: _jsDialog.accept()
            }
        }
    }

    // Opaque backdrop for error pages (window uses transparent compositing).
    Rectangle
    {
        anchors.fill: parent
        color: Qt.rgba(Maui.Theme.backgroundColor.r,
                       Maui.Theme.backgroundColor.g,
                       Maui.Theme.backgroundColor.b, 1.0)
        visible: control._loadFailed && appSettings.errorPageEnabled
    }

    Image
    {
        id: _faviconImage

        width: Maui.Style.iconSizes.medium
        height: Maui.Style.iconSizes.medium
        // The WebEngineView is declared after this loader and covers it while it captures.
        visible: control.faviconRenderingEnabled
        asynchronous: true
        cache: !(control.browserProfile && control.browserProfile.offTheRecord)
        source: control.faviconRenderingEnabled ? control._faviconCandidate : ""

        onStatusChanged:
        {
            if (status !== Image.Ready
                    || !control.faviconRenderingEnabled
                    || !control._faviconCandidate)
                return

            const candidate = String(control._faviconCandidate)
            const pageUrl = String(control._faviconPageUrl)
            grabToImage(function(result)
            {
                if (!result
                        || !control.faviconRenderingEnabled
                        || String(control._faviconCandidate) !== candidate
                        || String(control._faviconPageUrl) !== pageUrl
                        || String(control.url) !== pageUrl)
                    return

                control._faviconResult = result
                const offTheRecord = control.browserProfile && control.browserProfile.offTheRecord
                const cachePath = control._faviconFilePath(candidate, offTheRecord)
                const saved = cachePath.length > 0 && result.saveToFile(cachePath)
                if (saved)
                {
                    const faviconSource = control._faviconSourceUrl(cachePath)
                    control._faviconSource = faviconSource
                    if (!offTheRecord)
                    {
                        Fiery.History.updateIcon(control.url, faviconSource)
                    }
                }
            })
        }
    }

    WebEngineView
    {
        id: _webView

        anchors.fill: parent
        anchors.rightMargin: _surfaceResyncNudge
        anchors.bottomMargin: _surfaceResyncNudge
        visible: {
            const u = _webView.url.toString()
            return !control._crashed && (control.inPip || tabSelected || _webView.recentlyAudible || _mediaPlaying) && u.length > 0 && u !== "about:blank"
        }

        profile: control.browserProfile
        zoomFactor: appSettings.zoomFactor
        // Chromium infers prefers-color-scheme from backgroundColor.
        // Blank tabs and force-dark mode use the theme color; otherwise white.
        backgroundColor:
        {
            const u = _webView.url.toString()
            const isBlank = u === "" || u === "about:blank"
            if (isBlank || (control.siteRule.dark === undefined ? appSettings.forceDarkMode : control.siteRule.dark))
                return Qt.rgba(Maui.Theme.backgroundColor.r,
                               Maui.Theme.backgroundColor.g,
                               Maui.Theme.backgroundColor.b, 1.0)
            return "white"
        }

        onContextMenuRequested: (request) =>
        {
            request.accepted = true
            _menu.request = request

            if (!_menu.hasActions)
                return

            // Tag the element under the pointer now so JS actions target the
            // correct element at trigger time, not a page-injected replacement.
            const elemId = 'fiery-ctx-' + Date.now()
            _menu.contextElemId = elemId
            _webView.runJavaScript(
                '(function(x,y,id){' +
                '  var e=document.elementFromPoint(x,y);' +
                '  if(e) e.setAttribute("data-fiery-ctx",id);' +
                '})(' + Math.max(0, Math.floor(request.x) || 0) + ',' + Math.max(0, Math.floor(request.y) || 0) + ',' + JSON.stringify(elemId) + ')'
            )

            _menu.show()
        }

        // Captures credentials from password fields on user input and stores them
        // under a Symbol key (window._fieryCK) for later harvesting.
        readonly property string _credentialWatcherScript:
            "(function(){" +
            "var _k=window._fieryCK||(window._fieryCK=Symbol('fieryCredKey'));" +
            "if(window[_k])return;" +
            "window[_k]=true;" +
            "var sel='input:not([type=\"password\"]):not([type=\"hidden\"]):not([type=\"submit\"]):not([type=\"button\"]):not([type=\"checkbox\"]):not([type=\"radio\"])';" +
            "function bestUsername(scope){" +
            "var ins=Array.from(scope.querySelectorAll(sel)).filter(function(i){return i.value&&i.value.trim();});" +
            "var em=ins.filter(function(i){return i.type==='email'||(i.name&&i.name.toLowerCase().indexOf('email')!==-1)||(i.id&&i.id.toLowerCase().indexOf('email')!==-1);});" +
            "return em.length?em[em.length-1].value:ins.length?ins[ins.length-1].value:'';}" +
            "var _ck=Symbol('fieryCred');" +
            "var _saveArmed=false,_saveMiss=0,_saveTimer=null;" +
            "function visible(el){" +
            "try{" +
            "if(el==null||el.disabled||el.readOnly)return false;" +
            "var s=getComputedStyle(el);" +
            "if(s.display===\"none\"||s.visibility===\"hidden\"||Number(s.opacity)===0)return false;" +
            "var r=el.getBoundingClientRect();" +
            "return r.width>0&&r.height>0;" +
            "}catch(e){return false;}}" +
            "function anyVisiblePassword(){" +
            "return Array.from(document.querySelectorAll('input[type=\"password\"]')).some(visible);}" +
            "function armSaveCheck(){" +
            "_saveArmed=true;" +
            "_saveMiss=0;" +
            "if(_saveTimer)return;" +
            "_saveTimer=setTimeout(checkSave,400);}" +
            "function disarmSaveCheck(){" +
            "_saveArmed=false;" +
            "_saveMiss=0;" +
            "if(_saveTimer){clearTimeout(_saveTimer);_saveTimer=null;}}" +
            "function checkSave(){" +
            "_saveTimer=null;" +
            "if(!window[_k]||typeof window[_k]!=='string'){disarmSaveCheck();return;}" +
            "if(anyVisiblePassword()){_saveMiss=0;return;}" +
            "if(++_saveMiss<2){_saveTimer=setTimeout(checkSave,400);return;}" +
            "disarmSaveCheck();" +
            "function attach(pw){" +
            "if(pw[_ck])return;" +
            "pw[_ck]=true;" +
            "pw.addEventListener('input',function(e){" +
            "if(!e.isTrusted)return;" +
            "if(!pw.value)return;" +
            "var f=pw.form||pw.closest('form');" +
            "var un=bestUsername(f||document);" +
            "if(!un&&f)un=bestUsername(document);" +
            "window[_k]=JSON.stringify({h:location.hostname,u:un,p:pw.value});" +
            "});}" +
            "function scan(){" +
            "document.querySelectorAll('input[type=\"password\"]').forEach(attach);}" +
            "scan();" +
            // Debounced observer: schedule a single scan 500 ms after DOM activity
            // settles.  The flag prevents stacking timers during rapid mutations
            // (e.g. JS-framework re-renders, benchmark DOM churning) so the full-
            // document querySelectorAll runs at most once per burst of changes.
            "var _t=null;" +
            "new MutationObserver(function(muts){" +
            "if(_t)return;" +
            "if(_saveArmed){" +
            "_saveTimer=setTimeout(checkSave,250);}" +
            "for(var i=0;i<muts.length;i++){" +
            "var ns=muts[i].addedNodes;" +
            "for(var j=0;j<ns.length;j++){" +
            "if(ns[j].nodeType===1){" +
            "_t=setTimeout(function(){_t=null;scan();},500);" +
            "return;}}}" +
            "}).observe(document.documentElement,{childList:true,subtree:true,attributes:true,attributeFilter:['style','class','hidden']});" +
            "document.addEventListener('submit',function(e){" +
            "if(!e||!e.isTrusted)return;" +
            "var f=e.target;" +
            "if(!f||!f.querySelector('input[type=\"password\"]'))return;" +
            "armSaveCheck();" +
            "},{capture:true});" +
            "document.addEventListener('click',function(e){" +
            "if(!e||!e.isTrusted)return;" +
            "var t=e.target;" +
            "if(!t)return;" +
            "var f=t.form||((t.closest&&t.closest('form'))||null);" +
            "if(!f||!f.querySelector('input[type=\"password\"]'))return;" +
            "armSaveCheck();" +
            "},{capture:true});" +
            "document.addEventListener('keydown',function(e){" +
            "if(!e||!e.isTrusted||e.key!=='Enter')return;" +
            "var t=e.target;" +
            "if(!t)return;" +
            "var f=t.form||((t.closest&&t.closest('form'))||null);" +
            "if(!f||!f.querySelector('input[type=\"password\"]'))return;" +
            "armSaveCheck();" +
            "},{capture:true});" +
            "})()"

        // Reads and clears the credential stored by the watcher.
        readonly property string _credentialHarvestScript:
            "(function(){" +
            "var _k=window._fieryCK;" +
            "if(!_k)return null;" +
            "var c=typeof window[_k]==='string'?window[_k]:null;" +
            "window[_k]=true;" +
            "return c;" +
            "})()"


        readonly property string _loginFormProbeScript:
            "(function(){" +
            "function visible(el){" +
            "try{" +
            "if(el == null || el.disabled || el.readOnly)return false;" +
            "var s=getComputedStyle(el);" +
            "if(s.display===\"none\"||s.visibility===\"hidden\"||Number(s.opacity)===0)return false;" +
            "var r=el.getBoundingClientRect();" +
            "return r.width>0&&r.height>0;" +
            "}catch(e){return false;}}" +
            "return Array.from(document.querySelectorAll(\"input[type=\\\"password\\\"]\")).some(visible);" +
            "})()"

        readonly property string _autofillPromptScript:
            "(function(){" +
            "if(window.__fieryFillHooked)return;" +
            "window.__fieryFillHooked=true;" +
            "var _t=null;" +
            "function visible(el){" +
            "try{" +
            "if(el==null||el.disabled||el.readOnly)return false;" +
            "var s=getComputedStyle(el);" +
            "if(s.display===\"none\"||s.visibility===\"hidden\"||Number(s.opacity)===0)return false;" +
            "var r=el.getBoundingClientRect();" +
            "return r.width>0&&r.height>0;" +
            "}catch(e){return false;}}" +
            "function probe(){" +
            "if(_t)return;" +
            "_t=setTimeout(function(){" +
            "_t=null;" +
            "if(Array.from(document.querySelectorAll('input[type=\"password\"]')).some(visible)){" +
            "try{console.warn('__FIERY_FILL_READY__');}catch(e){}" +
            "}" +
            "},150);" +
            "}" +
            "function attach(el){" +
            "if(!el||el.__fieryFillWatch)return;" +
            "el.__fieryFillWatch=true;" +
            "el.addEventListener('focus',probe,true);" +
            "el.addEventListener('click',probe,true);" +
            "el.addEventListener('input',probe,true);" +
            "}" +
            "function scan(){" +
            "Array.from(document.querySelectorAll('input')).forEach(function(el){" +
            "attach(el);" +
            "});" +
            "if(Array.from(document.querySelectorAll('input[type=\"password\"]')).some(visible))" +
            "probe();" +
            "}" +
            "scan();" +
            "new MutationObserver(function(){" +
            "scan();" +
            "}).observe(document.documentElement,{childList:true,subtree:true,attributes:true,attributeFilter:['type','style','class','hidden']});" +
            "document.addEventListener('focusin',probe,true);" +
            "document.addEventListener('click',probe,true);" +
            "})()"

        function buildFillerScript(creds) {
            var safe = creds.map(function(c) {
                return {
                    username: typeof c.username === 'string' ? c.username : '',
                    password: typeof c.password === 'string' ? c.password : ''
                }
            })
            var json = JSON.stringify(safe)
            return "(function(){" +
                "var creds=" + json + ";" +
                "if(!creds||!creds.length)return;" +
                "var username=creds[0].username||'';" +
                "var password=creds[0].password||'';" +
                "var setter=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set;" +
                "var unSel='input[type=\"email\"],input[type=\"text\"],input[type=\"tel\"]';" +
                "var pwSel='input[type=\"password\"]';" +
                "function setVal(el,val){" +
                "setter.call(el,val);" +
                "el.dispatchEvent(new Event('input',{bubbles:true}));" +
                "el.dispatchEvent(new Event('change',{bubbles:true}));}" +
                "function sameOrigin(el){try{return el.ownerDocument===document;}catch(e){return false;}}" +
                "function tryFillUsername(){" +
                "var un=document.querySelector(unSel);" +
                "if(un&&sameOrigin(un)&&!un._fieryFilled&&username){" +
                "un._fieryFilled=true;" +
                "setVal(un,username);}}" +
                "function tryFillPassword(){" +
                "var pw=document.querySelector(pwSel);" +
                "if(pw&&sameOrigin(pw)&&!pw._fieryFilled&&password){" +
                "pw._fieryFilled=true;" +
                "setVal(pw,password);" +
                "return true;}" +
                "return false;}" +
                "tryFillUsername();" +
                "if(!tryFillPassword()){" +
                "var obs=new MutationObserver(function(){" +
                "tryFillUsername();" +
                "if(tryFillPassword())obs.disconnect();});" +
                "obs.observe(document.documentElement,{childList:true,subtree:true,attributes:true,attributeFilter:['type','style','hidden']});}" +
                "})()"
        }

        // Removes cookie consent banners. Selector list + heuristic fallback +
        // MutationObserver (disconnects after 20 callbacks or 30 s).
        readonly property string _cookieBannerScript: "(function(){'use strict';var s=['#cookiebanner','#cookie-banner','#cookie-notice','#cookie-bar','#cookie-consent','#cookie-popup','#gdpr-banner','#gdpr-consent','#gdpr-popup','#consent-banner','#consent-notice','#CybotCookiebotDialog','#onetrust-banner-sdk','#onetrust-consent-sdk','#qc-cmp2-container','#sp_message_container','#didomi-popup','#didomi-host','#usercentrics-root','.cookie-banner','.cookie-notice','.cookie-consent','.cookie-popup','.cookie-bar','.cookie-wall','.gdpr','.gdpr-banner','.gdpr-notice','.gdpr-popup','.consent-banner','.consent-notice','.cc-window','.cc-banner','.cc-overlay','.cookieconsent','[id^=\"cookie\"]','[class*=\"CookieBanner\"]','[aria-label*=\"cookie\" i]','[aria-label*=\"consent\" i]','[aria-label*=\"privacy\" i]','#real-cookie-banner','[id*=\"real-cookie\"]','#BorlabsCookie','[id*=\"borlabs-cookie\"]','[class*=\"borlabs-cookie\"]','#cmplz-cookiebanner','[id*=\"cmplz\"]','[class*=\"cmplz-\"]','#cky-consent','#cky-overlay','[class*=\"cky-consent\"]','#termly-code-snippet-support','[id*=\"termly\"]','[class*=\"termly\"]','#iubenda-cs-banner','[class*=\"iubenda-cs\"]','#moove_gdpr_cookie_modal','#moove_gdpr_cookie_info_bar','[id*=\"moove_gdpr\"]','#cookiescript_injected','[id*=\"cookiescript\"]','#cookie-law-info-bar','[id*=\"cookie-law-info\"]','[class*=\"cookie-law\"]','.klaro','#klaro','#cookieConsentContainer','#cookieConsent','[id*=\"cookieConsent\"]','[class*=\"cookieConsent\"]','[id*=\"cookie_consent\"]','[class*=\"cookie_consent\"]','[id*=\"cookie-agree\"]','[class*=\"cookie-agree\"]','[id*=\"truste-consent\"]','[class*=\"truste\"]','[id*=\"consent-manager\"]','[class*=\"consent-manager\"]'];" +
            // Content-based heuristic: find consent modals by text + CSS position so
            // unknown plugins (hundreds of WordPress CMPs etc.) are caught without
            // needing a specific selector entry for each one.
            // Selector-only pass — no getComputedStyle, no innerText, safe to run
            // from the MutationObserver on every DOM mutation burst.
            "function unlock(){" +
            "if(document.body){document.body.style.removeProperty('overflow');document.body.style.removeProperty('position');document.body.style.removeProperty('height');}" +
            "if(document.documentElement)document.documentElement.style.removeProperty('overflow');}" +
            "function quick(){var f=false;" +
            "s.forEach(function(q){try{document.querySelectorAll(q).forEach(function(e){e.remove();f=true;});}catch(e){}});" +
            "unlock();return f;}" +
            "var pat=/cookie|consent|gdpr|privacy pref|personal data|data protection/i;" +
            "function heuristic(){" +
            "document.querySelectorAll('[role=\"dialog\"],[role=\"alertdialog\"],div[class*=\"modal\"],div[class*=\"popup\"],div[id*=\"modal\"],div[id*=\"popup\"],body>div,body>section,body>aside').forEach(function(el){" +
            "try{if(!el.isConnected)return;" +
            "var cs=window.getComputedStyle(el);var pos=cs.position;" +
            "if(pos!=='fixed'&&pos!=='absolute'&&pos!=='sticky')return;" +
            "var txt=el.innerText||'';" +
            "if(txt.length<20||txt.length>3000)return;" +
            "if(pat.test(txt))el.remove();}catch(e){}});}" +
            "function backdrops(){" +
            "document.querySelectorAll('body>*').forEach(function(el){" +
            "try{if(!el.isConnected)return;" +
            "var cs=window.getComputedStyle(el);" +
            "if(cs.position!=='fixed')return;" +
            "if((el.innerText||'').trim().length>30)return;" +
            "var bg=cs.backgroundColor;" +
            "if(bg&&bg!=='transparent'&&bg!=='rgba(0, 0, 0, 0)'){el.remove();return;}" +
            "if(parseFloat(cs.opacity)<0.1)el.remove();}catch(e){}});}" +
            "function full(){quick();heuristic();backdrops();}" +
            "full();setTimeout(full,1500);setTimeout(full,4000);" +
            "var o;var n=0;var t;" +
            "o=new MutationObserver(function(){" +
            "if(++n>20){o.disconnect();return;}" +
            "if(t)clearTimeout(t);" +
            "t=setTimeout(function(){if(quick())o.disconnect();},500);});" +
            "o.observe(document.documentElement,{childList:true,subtree:true});" +
            "setTimeout(function(){o.disconnect();},30000);" +
            "})();"

        // Removes subscribe/paywall/newsletter overlays and undoes CSS clipping tricks.
        readonly property string _subscribeBlockerScript: "(function(){'use strict';var s=[" +
            "'#adblock-overlay','#adblock-modal','#adblock-notice','#adblock-wall'," +
            "'#adblocker','#ad-blocker-overlay','.adblock-overlay','.adblock-modal'," +
            "'.adblock-notice','.adblock-wall','[id*=\"adblock\"]','[class*=\"adblock\"]'," +
            "'[id*=\"ad-block\"]','[class*=\"ad-block\"]','[id*=\"adblocker\"]','[class*=\"adblocker\"]'," +
            "'#newsletter-modal','#newsletter-popup','#newsletter-overlay'," +
            "'.newsletter-modal','.newsletter-popup','.newsletter-overlay'," +
            "'[id*=\"newsletter\"]','[class*=\"newsletter\"]'," +
            "'[id*=\"subscribe\"]','[class*=\"subscribe\"]'," +
            "'[id*=\"subscription\"]','[class*=\"subscription\"]'," +
            "'[id*=\"paywall\"]','[class*=\"paywall\"]'," +
            "'[id*=\"piano-\"]','[class*=\"piano-id\"]','[class*=\"tp-modal\"]','[class*=\"tp-backdrop\"]'," +
            "'[id*=\"regwall\"]','[class*=\"regwall\"]'," +
            "'[id*=\"paygate\"]','[class*=\"paygate\"]'," +
            "'[id*=\"gate-\"]','[class*=\"gate-\"]'," +
            "'[id*=\"-gate\"]','[class*=\"-gate\"]'," +
            "'[id*=\"metered-\"]','[class*=\"metered-\"]'," +
            "'[class*=\"duet--cta\"]','[class*=\"duet--auth\"]','[class*=\"duet--paywall\"]'," +
            "'[class*=\"c-cta\"]','[class*=\"p-welcome\"]'," +
            "'#zephr-overlay'," +
            "'[class*=\"paywall-overlay\"]','[class*=\"overlay--paywall\"]'," +
            "'[id*=\"fusion-app\"] [class*=\"paywall\"]'," +
            "'[aria-label*=\"subscribe\" i]','[aria-label*=\"newsletter\" i]'," +
            "'[aria-label*=\"adblock\" i]'" +
            "];" +
            "function reveal(){" +
            "document.querySelectorAll('*').forEach(function(e){" +
            "var cs=window.getComputedStyle(e);" +
            "var st=e.style;" +
            "if(cs.webkitMaskImage&&cs.webkitMaskImage!=='none'){" +
            "st.setProperty('-webkit-mask-image','none','important');" +
            "st.setProperty('mask-image','none','important');}" +
            "if(cs.filter&&cs.filter.indexOf('blur')!==-1){" +
            "st.setProperty('filter','none','important');}" +
            "if(cs.overflow==='hidden'&&st.maxHeight&&st.maxHeight!=='none'){" +
            "var mh=st.maxHeight;" +
            "if(mh.indexOf('calc')===-1&&mh.indexOf('vh')===-1&&mh.indexOf('vw')===-1&&mh.indexOf('%')===-1){" +
            "st.removeProperty('max-height');" +
            "st.removeProperty('overflow');}}});}" +
            "function heuristic(){" +
            "var roots=Array.from(document.querySelectorAll('main,article,body'));" +
            "var pat=/continue reading|subscribe (to|for|now|and)|unlimited access|(\\$|€|£)[0-9]+(\\.[0-9]+)?\\s*\\/(month|year|mo|yr)|sign in to (read|continue)|create (a free )?account to/i;" +
            "roots.forEach(function(root){" +
            "Array.from(root.children).forEach(function(el){" +
            "var txt=el.textContent||'';" +
            "var words=txt.trim().split(/\\s+/).length;" +
            "if(words>300)return;" +
            "if(!pat.test(txt))return;" +
            "if(!el.querySelector('button,a[href*=\"subscri\"],a[href*=\"account\"],a[href*=\"signin\"],a[href*=\"sign-in\"],a[href*=\"register\"]'))return;" +
            "el.remove();});});}" +
            "var o;" +
            "function cheap(){" +
            "s.forEach(function(q){try{document.querySelectorAll(q).forEach(function(e){e.remove();});}catch(e){}});}" +
            "function r(){" +
            "cheap();" +
            "heuristic();" +
            "reveal();" +
            "if(!document.getElementById('fiery-reader')){" +
            "if(document.body){" +
            "document.body.style.removeProperty('overflow');" +
            "document.body.style.removeProperty('position');" +
            "document.body.style.removeProperty('height');}" +
            "if(document.documentElement){" +
            "document.documentElement.style.removeProperty('overflow');}}" +
            "}" +
            "r();" +
            "setTimeout(cheap,1500);" +
            "setTimeout(function(){r();o.disconnect();},8000);" +
            "var t;o=new MutationObserver(function(){" +
            "if(t)clearTimeout(t);" +
            "t=setTimeout(cheap,500);});" +
            "o.observe(document.documentElement,{childList:true,subtree:true});" +
            "})();"

        // Defeats ad-blocker detection walls via DOM spoofing and overlay removal.
        readonly property string _adblockDetectionScript: "(function(){'use strict';" +
            "try{" +
            "Object.defineProperty(window,'canRunAds',{value:true,writable:false,configurable:false});" +
            "if(!document.getElementById('fiery-adsbait')){" +
            "var b=document.createElement('div');" +
            "b.id='fiery-adsbait';" +
            "b.className='ad-banner adsbygoogle adsbox pub_300x250 pub_728x90 text-ad textAd textad';" +
            "b.style.cssText='height:1px!important;width:1px!important;position:absolute!important;left:-9999px!important;top:-9999px!important;display:block!important;visibility:visible!important';" +
            "document.documentElement.appendChild(b);}}" +
            "catch(e){}" +
            "var s=[" +
            "'#adblock-overlay','#adblock-modal','#adblock-notice','#adblock-wall','#adblock-banner'," +
            "'#adblocker','#ad-blocker','#ad-blocker-overlay','#ad-blocker-modal','#ad-blocker-notice'," +
            "'#adDetect','#adBlockDetect','#adBlockOverlay','#adBlockMessage','#adBlockModal'," +
            "'#anti-adblock','#antiAdblock','#antiadblock','#ab-notice','#ab-overlay'," +
            "'.adblock-overlay','.adblock-modal','.adblock-notice','.adblock-wall','.adblock-banner'," +
            "'.adblocker','.ad-blocker','.ad-blocker-overlay','.ad-blocker-modal'," +
            "'.anti-adblock','.antiAdblock','.ab-notice','.ab-overlay'," +
            "'[id*=\"adblock\"]','[class*=\"adblock\"]'," +
            "'[id*=\"ad-block\"]','[class*=\"ad-block\"]'," +
            "'[id*=\"adblocker\"]','[class*=\"adblocker\"]'," +
            "'[id*=\"ad_block\"]','[class*=\"ad_block\"]'," +
            "'[id*=\"adDetect\"]','[class*=\"adDetect\"]'," +
            "'[id*=\"anti-adblock\"]','[class*=\"anti-adblock\"]'," +
            "'[id*=\"antiAdblock\"]','[class*=\"antiAdblock\"]'," +
            "'[id*=\"antiadblock\"]','[class*=\"antiadblock\"]'," +
            "'[id*=\"ab-detection\"]','[class*=\"ab-detection\"]'," +
            "'[aria-label*=\"adblock\" i]','[aria-label*=\"ad blocker\" i]','[aria-label*=\"adblocker\" i]'" +
            "];" +
            "var adPat=/ad[\\s\\-_]?block(er)?|adblocker|disable\\s+(your\\s+)?(ad|blocker)|turn\\s+off\\s+(your\\s+)?(ad|blocker)|we(\\s*('ve|(\\s+have)))\\s+noticed|you(\\s*('re|(\\s+are)))\\s+using\\s+(an?\\s+)?ad|using\\s+(an?\\s+)?ad[\\s\\-_]?block|please\\s+(support|whitelist|allowlist|disable|turn\\s+off)|support\\s+us\\s+(by|and)/i;" +
            "function heuristic(){" +
            "var cands=document.querySelectorAll(" +
            "'body>div,body>section,body>aside,body>article," +
            "body>div>div,body>div>section," +
            "[role=\"dialog\"],[role=\"alertdialog\"]," +
            "div[class*=\"modal\"],div[class*=\"overlay\"],div[class*=\"popup\"],div[class*=\"banner\"]," +
            "div[id*=\"modal\"],div[id*=\"overlay\"],div[id*=\"popup\"]');" +
            "cands.forEach(function(el){" +
            "try{" +
            "var txt=el.textContent||'';" +
            "if(txt.length>2000||txt.length<10)return;" +
            "if(!adPat.test(txt))return;" +
            "var pos=el.style.position;" +
            "if(pos==='fixed'||pos==='absolute'||pos==='sticky'||el.getAttribute('role')){" +
            "el.remove();}" +
            "}catch(e){}});}" +
            "function cheap(){" +
            "s.forEach(function(q){try{document.querySelectorAll(q).forEach(function(e){e.remove();});}catch(e){}});}" +
            "function r(){" +
            "cheap();" +
            "if(document.querySelector('[role=\"dialog\"],[role=\"alertdialog\"],div[class*=\"modal\"],div[class*=\"overlay\"],div[class*=\"popup\"],div[id*=\"adblock\"]')){" +
            "heuristic();}" +
            "if(document.body){document.body.style.removeProperty('overflow');document.body.style.removeProperty('position');}" +
            "if(document.documentElement)document.documentElement.style.removeProperty('overflow');}" +
            "cheap();" +
            "setTimeout(cheap,1500);" +
            "var o;var t;" +
            "o=new MutationObserver(function(){" +
            "if(t)clearTimeout(t);" +
            "t=setTimeout(cheap,500);});" +
            "o.observe(document.documentElement,{childList:true,subtree:true});" +
            "setTimeout(function(){r();o.disconnect();},8000);" +
            "})();"

        // Intercepts Widevine EME requests and emits a sentinel for the Qt side.
        readonly property string _drmDetectionScript:
            "(function(){" +
            "if(window.__fieryDrmHooked)return;" +
            "window.__fieryDrmHooked=true;" +
            "var _orig=navigator.requestMediaKeySystemAccess.bind(navigator);" +
            "navigator.requestMediaKeySystemAccess=function(ks,cfg){" +
            "if(ks==='com.widevine.alpha')" +
            "console.warn('__FIERY_DRM_REQUIRED__');" +
            "return _orig(ks,cfg);" +
            "};" +
            "})()"

        // YouTube ad blocker: skips/fast-forwards ads via MutationObserver + interval.
        readonly property string _youtubeAdBlockScript:
            "(function(){'use strict';" +
            "if(!location.hostname.includes('youtube.com'))return;" +
            "if(window._fieryYtAdBlock)return;" +
            "window._fieryYtAdBlock=true;" +
            "var _iv=null,_obs=null,_bgIv=null;" +
            "function vid(){return document.querySelector('#movie_player video,.html5-video-player video');}" +
            "function player(){return document.querySelector('#movie_player,.html5-video-player');}" +
            "function adOn(){" +
            "var p=player();if(!p)return false;" +
            "if(p.classList.contains('ad-showing')||p.classList.contains('ad-interrupting'))return true;" +
            "return!!(document.querySelector('.ytp-ad-player-overlay,.ytp-ad-simple-ad-badge,.ytp-ad-preview-container'));}" +
            "function skip(){" +
            "var b=document.querySelector(" +
            "'.ytp-skip-ad-button,.ytp-ad-skip-button,.ytp-ad-skip-button-modern,.ytp-ad-skip-button-slot button');" +
            "if(b&&b.offsetParent!==null){b.click();return true;}return false;}" +
            "function overlays(){" +
            "['.ytp-ad-player-overlay','.ytp-ad-text-overlay','.ytp-ad-image-overlay'," +
            "'.ytp-featured-product','.ytp-suggested-action','.ytp-ad-action-interstitial']" +
            ".forEach(function(q){try{document.querySelectorAll(q).forEach(function(e){e.remove();});}catch(e){}});}" +
            "function handle(){" +
            "if(!adOn()){" +
            "var v=vid();if(v&&v._fiery){if(!v._fiery.m)v.muted=false;if(v.playbackRate>1)v.playbackRate=v._fiery.r||1;delete v._fiery;}" +
            "stop();return;}" +
            "if(skip()){overlays();return;}" +
            "var v=vid();" +
            "if(v){if(!v._fiery)v._fiery={m:v.muted,r:v.playbackRate};" +
            "v.muted=true;v.playbackRate=16;" +
            "if(v.duration&&isFinite(v.duration)&&v.duration-v.currentTime>0.1){try{v.currentTime=v.duration-0.1;}catch(e){}}}" +
            "overlays();}" +
            "function start(){if(!_iv)_iv=setInterval(handle,150);}" +
            "function stop(){if(_iv){clearInterval(_iv);_iv=null;}}" +
            "function attach(){" +
            "var p=player();if(!p)return false;" +
            "if(_obs)_obs.disconnect();" +
            "_obs=new MutationObserver(function(){if(adOn()){handle();start();}else{stop();handle();}});" +
            "_obs.observe(p,{attributes:true,attributeFilter:['class']});" +
            "if(adOn()){handle();start();}return true;}" +
            "function init(){" +
            "if(!attach()){" +
            "var bo=new MutationObserver(function(){if(attach())bo.disconnect();});" +
            "bo.observe(document.documentElement,{childList:true,subtree:true});" +
            "setTimeout(function(){bo.disconnect();},30000);}}" +
            "_bgIv=setInterval(function(){if(adOn()&&!_iv){handle();start();}},1000);" +
            "document.addEventListener('yt-navigate-finish',function(){" +
            "stop();if(_obs){_obs.disconnect();_obs=null;}init();});" +
            "init();" +
            "})()"

        onJavaScriptConsoleMessage: function(level, message, lineNumber, sourceId)
        {
            if (message === "__FIERY_PIP_ENDED__" && control.inPip)
                control.pipWindow.close()
            else if (message === "__FIERY_CAPTURE_STARTED__")
                control.captureCount++
            else if (message === "__FIERY_CAPTURE_STOPPED__")
                control.captureCount = Math.max(0, control.captureCount - 1)
            else if (message === "__FIERY_READER_OPENED__" || message === "__FIERY_READER_CLOSED__")
                control.readerActive = message === "__FIERY_READER_OPENED__"
            else if (message === "__FIERY_EDITED__")
                control._edited = true
            else if (message === "__FIERY_WAKE_LOCK__")
                control._wakeLocks++
            else if (message === "__FIERY_WAKE_RELEASE__")
                control._wakeLocks = Math.max(0, control._wakeLocks - 1)
            else if (message === "__FIERY_CRED_ARMED__" && !_webView.profile.offTheRecord) {
                control._savePromptPending = true
                control._savePromptMiss = 0
                _savePromptTimer.restart()
            }
            else if (message === "__FIERY_CRED_READY__" && !_webView.profile.offTheRecord) {
                control._savePromptPending = false
                control._savePromptMiss = 0
                _savePromptTimer.stop()
                _webView.runJavaScript(_webView._credentialHarvestScript, function(result) {
                    if (!result) return
                    try {
                        var cred = JSON.parse(result)
                        if (cred && cred.p)
                            Fiery.PasswordManager.requestSave(cred.h, cred.u || "", cred.p)
                    } catch(e) {}
                })
            }
            else if (message === "__FIERY_FILL_READY__" && !_webView.profile.offTheRecord)
            {
                control._requestAutofillPromptCheck()
            }
            if (message === "__FIERY_DRM_REQUIRED__"
                    && !_webView.profile.offTheRecord
                    && !Fiery.WidevineInstaller.isInstalled
                    && !control._drmNotified)
            {
                control._drmNotified = true
                root.notify("dialog-information",
                            i18n("DRM Content"),
                            i18n("This page requires Widevine DRM. Enable it in Settings → Features."),
                            [])
            }
        }

        onRenderProcessTerminated: function(status, exitCode) {
            if (status === WebEngineView.NormalTerminationStatus || control._isSleeping
                    || lifecycleState === WebEngineView.LifecycleState.Discarded)
                return
            if (control.inPip)
                control.pipWindow.close()
            control._crashed = true
            control.videoPlaying = false
            control.captureCount = 0
            control.readerActive = false
            control._mediaPlaying = false
            portalInhibit.setInhibited(control, false)
        }

        onLoadingChanged: function(loadingInfo)
        {
            if(loadingInfo.status === WebEngineView.LoadSucceededStatus)
            {
                control._loadFailed = false
                if (/^(https?|file):/i.test(_webView.url.toString())) {
                    const serial = control._loadSerial
                    _webView.runJavaScript("(function(){" + fieryReaderCheck + "\nreturn isProbablyReaderable(document);})()",
                                           WebEngineScript.ApplicationWorld, function(result) {
                        if (control._loadSerial === serial)
                            control.readerAvailable = result === true
                    })
                    if (control.blockAds && appSettings.cosmeticFiltering && _requestInterceptor.filterListsSupported
                            && /^https?:/i.test(_webView.url.toString()))
                        control.applyCosmeticFilters()
                }
                const offTheRecord = _webView.profile && _webView.profile.offTheRecord
                if (!offTheRecord)
                    Fiery.History.appendUrl(control.url, control.title)
                if (appSettings.showScrollBars)
                    _webView.runJavaScript(_webView._scrollbarScript)
                if (appSettings.cookieBannerBlocker)
                    _webView.runJavaScript(_webView._cookieBannerScript)
                if (appSettings.subscribeBlockerEnabled)
                    _webView.runJavaScript(_webView._subscribeBlockerScript)
                if (appSettings.adblockDetectionBlockerEnabled && !control.siteRule.allowAds)
                    _webView.runJavaScript(_webView._adblockDetectionScript)
                if (control.blockAds && _webView.url.toString().indexOf("youtube.com") !== -1)
                    _webView.runJavaScript(_webView._youtubeAdBlockScript)
                if (!_webView.profile.offTheRecord)
                    _webView.runJavaScript(_webView._drmDetectionScript)

                if (!_webView.profile.offTheRecord) {
                    // Prompt to save credentials captured from the previous page.
                    if (control._pendingCredPass) {
                        Fiery.PasswordManager.requestSave(control._pendingCredHost,
                                                          control._pendingCredUser,
                                                          control._pendingCredPass)
                        control._pendingCredHost = ""
                        control._pendingCredUser = ""
                        control._pendingCredPass = ""
                        control._savePromptPending = false
                        control._savePromptMiss = 0
                        _savePromptTimer.stop()
                    }

                    // Install the credential watcher and autofill prompt hooks for this page.
                    _webView.runJavaScript(_webView._credentialWatcherScript)
                    _webView.runJavaScript(_webView._autofillPromptScript)

                    // Check once on load, then let focus/mutation events re-trigger
                    // the prompt if the login form appears later.
                    control._autofillPromptPending = false
                    control._requestAutofillPromptCheck()
                }

                control._requestFavicon()
                Qt.callLater(control.capturePreview)
            }
            else if(loadingInfo.status === WebEngineView.LoadFailedStatus)
            {
                // HTTP errors (4xx/5xx) still deliver the server's HTML to the
                // renderer, so the page content is visible. Only raise _loadFailed
                // for genuine network/system failures where nothing is rendered.
                control._loadFailed = loadingInfo.errorDomain !== WebEngineView.HttpErrorDomain
            }
            else if(loadingInfo.status === WebEngineView.LoadStartedStatus)
            {
                control._faviconCandidate = ""
                control._faviconSource = ""
                control._faviconPageUrl = ""
                control._loadFailed = false
                control._drmNotified = false
                if (control.inPip)
                    control.pipWindow.close()
                control._loadSerial += 1
                control._crashed = false
                control._edited = false
                control._wakeLocks = 0
                control.captureCount = 0
                control.readerAvailable = false
                control.readerActive = false
                control._autofillPromptPending = false

                // Harvest any credential the watcher recorded before the page unloads.
                if (!_webView.profile.offTheRecord) {
                    _webView.runJavaScript(_webView._credentialHarvestScript, function(result) {
                        if (!result) return
                        try {
                            var cred = JSON.parse(result)
                            if (cred && cred.p) {
                                control._pendingCredHost = cred.h
                                control._pendingCredUser = cred.u || ""
                                control._pendingCredPass = cred.p
                            }
                        } catch(e) {}
                    })
                }
            }
        }

        onIconChanged: control._requestFavicon()

        onLinkHovered: (url) =>
        {
            control._hoveredUrl = url
        }

        onFileDialogRequested: (request) =>
        {
            request.accepted = true
            control._pendingFileRequest = request

            switch (request.mode)
            {
                case FileDialogRequest.FileModeOpen:
                case FileDialogRequest.FileModeOpenMultiple:
                    _fileDialog.mode = FB.FileDialog.Open
                    break
                case FileDialogRequest.FileModeSave:
                    _fileDialog.mode = FB.FileDialog.Save
                    break
                case FileDialogRequest.FileModeUploadFolder:
                    _fileDialog.mode = FB.FileDialog.Dirs
                    break
                default:
                    _fileDialog.mode = FB.FileDialog.Open
            }

            _fileDialog.open()
        }

        onJavaScriptDialogRequested: (request) =>
        {
            request.accepted = true
            _jsDialog.openRequest(request)
        }

        onNewWindowRequested: (request) =>
        {
            if(!request.userInitiated)
                return;

            control.splitView.ownerView.openTab(request.requestedUrl.toString(), null, false, control.splitView)
        }

        onFullScreenRequested: function(request)
        {
            request.accept()
            control._webFullScreen = request.toggleOn
            if (request.toggleOn)
            {
                if (control.splitView && control.splitView.count > 1)
                    control.splitView.enterWebFullScreen(control)
                Window.window.showFullScreen()
                _fullscreenOverlay.visible = true
                _fullscreenOverlayTimer.restart()
            }
            else
            {
                if (control.splitView && typeof control.splitView.exitWebFullScreen === "function")
                    control.splitView.exitWebFullScreen(control)
                Window.window.showNormal()
                _fullscreenOverlayTimer.stop()
                _fullscreenOverlay.visible = false
            }
        }

        onPermissionRequested: (permission) =>
        {
            if (!permission.isValid)
                return

            if (permission.state !== WebEnginePermission.Ask)
            {
                if (permission.state === WebEnginePermission.Granted)
                    permission.grant()
                else if (permission.state === WebEnginePermission.Denied)
                    permission.deny()
                return
            }

            var granted = false
            switch (permission.permissionType)
            {
                case WebEnginePermission.Notifications:
                    granted = appSettings.allowNotifications
                    break
                case WebEnginePermission.Geolocation:
                    granted = appSettings.allowGeolocation
                    break
                case WebEnginePermission.MediaAudioCapture:
                    granted = appSettings.allowMicrophone
                    break
                case WebEnginePermission.MediaVideoCapture:
                    granted = appSettings.allowCamera
                    break
                case WebEnginePermission.MediaAudioVideoCapture:
                    granted = appSettings.allowMicrophone && appSettings.allowCamera
                    break
                case WebEnginePermission.DesktopVideoCapture:
                case WebEnginePermission.DesktopAudioVideoCapture:
                    granted = appSettings.allowDesktopCapture
                    break
                case WebEnginePermission.MouseLock:
                    granted = appSettings.allowMouseLock
                    break
                default:
                    break
            }

            if (granted)
                permission.grant()
            else
                permission.deny()
        }

        onNavigationRequested:
        {
            // openUrl() already blocks javascript:/data: entered in the address bar.
            // Let in-page links proceed; many web UIs (dropdowns, menu toggles)
            // rely on javascript:void(0) anchors for click behavior.
        }

        settings.accelerated2dCanvasEnabled : true
        settings.allowGeolocationOnInsecureOrigins : false
        settings.allowWindowActivationFromJavaScript : false
        settings.autoLoadImages : appSettings.autoLoadImages
        settings.dnsPrefetchEnabled : appSettings.dnsPrefetchEnabled
        settings.hyperlinkAuditingEnabled : false
        settings.javascriptCanAccessClipboard : appSettings.javascriptCanAccessClipboard
        settings.javascriptCanOpenWindows : appSettings.javascriptCanOpenWindows
        settings.javascriptCanPaste : false
        settings.forceDarkMode: control.siteRule.dark === true
        settings.javascriptEnabled: control.siteRule.javascript === undefined
                                    ? appSettings.javascriptEnabled : control.siteRule.javascript
        settings.linksIncludedInFocusChain : true
        settings.localContentCanAccessFileUrls : false
        settings.localContentCanAccessRemoteUrls : false
        settings.localStorageEnabled : appSettings.localStorageEnabled
        settings.pdfViewerEnabled : appSettings.pdfViewerEnabled
        settings.playbackRequiresUserGesture : appSettings.playbackRequiresUserGesture
        settings.pluginsEnabled : false
        settings.webGLEnabled : appSettings.webGLEnabled
        settings.webRTCPublicInterfacesOnly : appSettings.webRTCPublicInterfacesOnly
        settings.autoLoadIconsForPage : appSettings.autoLoadIconsForPage
        settings.errorPageEnabled : appSettings.errorPageEnabled
        settings.focusOnNavigationEnabled : false
        settings.fullScreenSupportEnabled : appSettings.fullScreenSupportEnabled
        settings.printElementBackgrounds : true
        settings.screenCaptureEnabled : appSettings.screenCaptureEnabled
        settings.showScrollBars : appSettings.showScrollBars
        settings.spatialNavigationEnabled : false

        // Thin themed scrollbar via injected CSS; colors sampled from MauiKit theme.
        readonly property string _scrollbarScript: {
            function clamp(v) { return Math.max(0, Math.min(255, Math.round(v * 255))) }
            var c  = Maui.Theme.textColor
            var tr = clamp(c.r), tg = clamp(c.g), tb = clamp(c.b)
            var h  = Maui.Theme.highlightColor
            var hr = clamp(h.r), hg = clamp(h.g), hb = clamp(h.b)
            var thumb       = "rgba(" + tr + "," + tg + "," + tb + ",1.0)"
            var thumbHover  = "rgba(" + tr + "," + tg + "," + tb + ",1.0)"
            var thumbActive = "rgba(" + hr + "," + hg + "," + hb + ",1.0)"
            return "(function(){" +
                "var s=document.getElementById('fiery-sb');" +
                "if(!s){s=document.createElement('style');s.id='fiery-sb';document.head&&document.head.appendChild(s);}" +
                "s.textContent=" +
                "'::-webkit-scrollbar{display:block!important;width:6px!important;height:6px!important;}'" +
                "+'::-webkit-scrollbar-track{background:transparent!important;}'" +
                "+'::-webkit-scrollbar-thumb{background:" + thumb + "!important;border-radius:3px!important;}'" +
                "+'::-webkit-scrollbar-thumb:hover{background:" + thumbHover + "!important;}'" +
                "+'::-webkit-scrollbar-thumb:active{background:" + thumbActive + "!important;}'" +
                "+'::-webkit-scrollbar-corner{background:transparent!important;}';" +
                "})();"
        }
    }

    property bool readerAvailable: false
    property bool readerActive: false

    function toggleReader()
    {
        const labels = {time: i18n("min read"), font: i18n("Typeface"), exit: i18n("Exit Reader View")}
        const code = "(function(){" + fieryReader + "\nreturn toggleReader(" + JSON.stringify(labels) + ");})()"
        _webView.runJavaScript(code, WebEngineScript.ApplicationWorld, function(ok) {
            if (!ok)
                root.notify("dialog-information", i18n("Reader View"), i18n("No article found on this page."), [])
        })
    }

    function applyCosmeticFilters()
    {
        const serial = _loadSerial
        _webView.runJavaScript(`(() => {
            const classes = new Set(), ids = new Set();
            for (const node of document.querySelectorAll("[class],[id]")) {
                if (node.id) ids.add(node.id);
                for (const name of node.classList) classes.add(name);
                if (ids.size + classes.size > 10000) break;
            }
            return [[...classes].join(" "), [...ids].join(" ")];
        })()`, WebEngineScript.ApplicationWorld, function(tokens) {
            if (!tokens || serial !== control._loadSerial || !control.blockAds || !appSettings.cosmeticFiltering)
                return
            const selectors = _requestInterceptor.selectors(_webView.url, tokens[0], tokens[1])
            if (!selectors || selectors === "[]")
                return
            _webView.runJavaScript(`(() => {
                const style = document.createElement("style");
                document.documentElement.append(style);
                for (const selector of ${selectors}) {
                    if (!/[{}]/.test(selector) && CSS.supports("selector(" + selector + ")"))
                        style.sheet.insertRule(selector + "{display:none!important}");
                }
            })()`, WebEngineScript.ApplicationWorld, function() {})
        })
    }

    property bool _loadFailed: false

    // Credentials captured at LoadStartedStatus from the previous page.
    // Held in QML (not web storage) so they survive cross-origin redirects.
    property string _pendingCredHost: ""
    property string _pendingCredUser: ""
    property string _pendingCredPass: ""

    // Actions shown in the "fill credentials?" notification prompt.
    // find() is called only here — at the moment the user taps Fill — so the
    // keyring unlock prompt (if any) appears in direct response to user intent.
    Action
    {
        id: _fillPasswordAction
        property string host: ""
        text: i18n("Fill")
        onTriggered:
        {
            control._autofillPromptPending = false
            control._autofillPromptSuppressHost = _fillPasswordAction.host
            control._autofillPromptSuppressLoadSerial = control._loadSerial + 1
            var creds = Fiery.PasswordManager.find(_fillPasswordAction.host)
            if (creds.length > 0)
                _webView.runJavaScript(_webView.buildFillerScript(creds))
        }
    }

    Action
    {
        id: _dismissFillAction
        text: i18n("Not Now")
    }

    // Ask Qt WebEngine to resynchronize its delegated surface after a workspace change.
    function _applySurfaceResynchronization()
    {
        if (!control.visible || !tabSelected || !_webView.visible)
            return

        _webView.lifecycleState = 0
        _surfaceResyncNudge = 1
        _surfaceResyncRestoreTimer.restart()
    }

    function resynchronizeWebEngineSurface()
    {
        if (!control.visible || !tabSelected || !_webView.visible)
            return

        _surfaceResyncTimer.restart()
        _surfaceResyncRetryTimer.restart()
    }

    Timer
    {
        id: _surfaceResyncTimer
        interval: 120
        repeat: false
        onTriggered: control._applySurfaceResynchronization()
    }

    Timer
    {
        id: _surfaceResyncRestoreTimer
        interval: 120
        repeat: false
        onTriggered:
        {
            _surfaceResyncNudge = 0
            _webView.update()
        }
    }

    Timer
    {
        id: _surfaceResyncRetryTimer
        interval: 520
        repeat: false
        onTriggered: control._applySurfaceResynchronization()
    }

    Timer
    {
        id: _mediaStateTimer
        interval: 500
        repeat: true
        running: _webView.visible || control._mediaPlaying || _webView.recentlyAudible
        onTriggered:
        {
            _webView.runJavaScript(
                "(() => {const playing = m => !m.paused && !m.ended && m.readyState >= 2;" +
                "return Array.from(document.querySelectorAll('video')).some(playing) ? 'video' :" +
                "Array.from(document.querySelectorAll('audio')).some(playing) ? 'audio' : '';})()",
                function(result)
                {
                    control.videoPlaying = result === "video"
                    const playing = control.videoPlaying || result === "audio"
                    if (control._mediaPlaying !== playing)
                    {
                        control._mediaPlaying = playing
                        portalInhibit.setInhibited(control, playing)
                    }
                })
        }
    }

    Component.onCompleted: portalInhibit.setInhibited(control, control._mediaPlaying)
    Component.onDestruction: {
        if (inPip)
            pipWindow.close()
        portalInhibit.setInhibited(control, false)
    }

    onVisibleChanged:
    {
        if (visible)
        {
            const returningFromOverview = _returningFromOverview
            _returningFromOverview = false
            if (!returningFromOverview)
                Qt.callLater(control.capturePreview)
            if (control._autofillPromptPending)
                Qt.callLater(control._requestAutofillPromptCheck)
        }
    }

    Maui.Holder
    {
        anchors.fill: parent
        visible: control._crashed
        emoji: "dialog-warning"
        title: i18n("This tab crashed")
        body: i18n("Reload the page to try again.")
        Action
        {
            text: i18n("Reload")
            icon.name: "view-refresh"
            onTriggered: _webView.reload()
        }
    }

    // Status bar: shows the URL of any link currently under the cursor.
    // Positioned at the bottom-left, overlaying the page content, matching
    // the convention used by all major browsers to help users detect phishing.
    Rectangle
    {
        z: 5
        anchors.left: control.inPip ? parent.left : _webView.left
        anchors.bottom: control.inPip ? parent.bottom : _webView.bottom
        visible: control._hoveredUrl.length > 0

        width: Math.min(_statusLabel.implicitWidth + Maui.Style.space.medium * 2,
                        _webView.width * 0.75)
        height: _statusLabel.implicitHeight + Maui.Style.space.small * 2

        color: Maui.Theme.backgroundColor
        border.color: Qt.rgba(Maui.Theme.textColor.r, Maui.Theme.textColor.g, Maui.Theme.textColor.b, 0.18)
        border.width: 1
        radius: Maui.Style.radiusV

        Label
        {
            id: _statusLabel
            anchors.fill: parent
            anchors.margins: Maui.Style.space.medium
            // Collapse any whitespace runs (including \r, \n, tabs) to a single
            // space so a padded URL cannot hide a malicious suffix past the elision.
            // safeDisplayUrl converts non-ASCII hostnames to Punycode (IDN protection).
            text: _surf.safeDisplayUrl(control._hoveredUrl).replace(/\s+/g, ' ').trim()
            elide: Text.ElideRight
            font.pointSize: Maui.Style.fontSizes.small
            color: Maui.Theme.textColor
            verticalAlignment: Text.AlignVCenter
        }
    }

    Maui.Holder
    {
        anchors.fill: parent
        visible: !control._crashed && control.url.toString().length <= 0
        emoji: "internet-web-browser"

        title: i18n("Start Browsing")
        body: i18n("Enter a new URL or open a recent site.")
    }

}
