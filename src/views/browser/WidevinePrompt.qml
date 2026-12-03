import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.mauikit.controls as Maui
import org.maui.fiery as Fiery

Maui.InfoDialog
{
    id: control
    template.iconSizeHint: 32
    template.iconVisible: true
    Binding
    {
        target: control.footer.contentItem
        property: "layoutDirection"
        value: Qt.RightToLeft
    }
    padding: 0
    spacing: Maui.Style.space.small
    width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
    height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
    Binding
    {
        target: control.contentItem
        property: "rightPadding"
        value: Maui.Style.contentMargins + control.contentItem.effectiveScrollBarWidth
    }
    Binding
    {
        target: control.footer
        property: "padding"
        value: Maui.Style.contentMargins
    }

    title: i18n("Enable DRM Playback")

    message: i18n("Downloads the Widevine CDM (~8 MB).\n\n"
                  + "Proprietary software subject to Google's Terms of Service.\n\n"
                  + "Takes effect after restart.")

    template.iconSource: "media-playback-start"

    standardButtons: Dialog.Ok | Dialog.Cancel

    readonly property bool _isActive:
        Fiery.WidevineInstaller.state === Fiery.WidevineInstaller.Downloading ||
        Fiery.WidevineInstaller.state === Fiery.WidevineInstaller.Extracting

    Component.onCompleted:
    {
        var btn = standardButton(Dialog.Ok)
        if (btn) {
            btn.text = i18n("Install")
            btn.Maui.Controls.status = Maui.Controls.Positive
            btn.enabled = Qt.binding(() => !control._isActive)
        }
    }

    Connections
    {
        target: Fiery.WidevineInstaller
        function onStateChanged()
        {
            if (Fiery.WidevineInstaller.state === Fiery.WidevineInstaller.Ready) {
                control.alert(i18n("Installed. Restart Fiery to enable DRM."), 0)
                Qt.callLater(function() { control.close() })
            } else if (Fiery.WidevineInstaller.state === Fiery.WidevineInstaller.Failed) {
                control.alert(Fiery.WidevineInstaller.statusMessage, 2)
            }
        }
        function onProgressChanged()
        {
            _progressBar.value = Fiery.WidevineInstaller.progress / 100.0
        }
    }

    ProgressBar
    {
        id: _progressBar
        Layout.fillWidth: true
        visible: control._isActive
        indeterminate: Fiery.WidevineInstaller.state === Fiery.WidevineInstaller.Extracting
        value: 0
    }

    onAccepted:
    {
        if (Fiery.WidevineInstaller.state === Fiery.WidevineInstaller.Ready)
            close()
        else
            Fiery.WidevineInstaller.install()
    }

    onRejected:
    {
        if (control._isActive)
            Fiery.WidevineInstaller.cancel()
        close()
    }
}
