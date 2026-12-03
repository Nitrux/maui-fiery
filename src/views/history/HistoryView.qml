import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui

import org.maui.fiery as Fiery


Maui.Page
{
    id: control

    footBar.visible: false
    headBar.forceCenterMiddleContent: false
    headBar.middleContent: Maui.SearchField
    {
        id: _entryField
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignCenter
        placeholderText: i18n("Search history")
        onAccepted:
        {
            _listView.model.filter = text
        }
        onCleared:
        {
            _listView.model.clearFilters()
        }
    }

    headBar.rightContent: Maui.ToolButtonMenu
    {
        text: _listView.model.sortOrder === Qt.DescendingOrder ? i18n("Newest first") : i18n("Oldest first")
        icon.name: _listView.model.sortOrder === Qt.DescendingOrder ? "view-sort-descending" : "view-sort-ascending"
        display: ToolButton.IconOnly
        ToolTip.text: text
        ToolTip.visible: hovered
        Accessible.name: i18n("Sort history: %1", text)

        MenuItem
        {
            text: i18n("Newest first")
            checkable: true
            autoExclusive: true
            checked: _listView.model.sortOrder === Qt.DescendingOrder
            onTriggered: _listView.model.sortOrder = Qt.DescendingOrder
        }

        MenuItem
        {
            text: i18n("Oldest first")
            checkable: true
            autoExclusive: true
            checked: _listView.model.sortOrder === Qt.AscendingOrder
            onTriggered: _listView.model.sortOrder = Qt.AscendingOrder
        }
    }

    Maui.ListBrowser
    {
        id: _listView
        anchors.fill: parent
//        spacing: Maui.Style.space.medium

        section.property: "date"
        section.criteria: ViewSection.FullString
        section.delegate: Maui.LabelDelegate
        {
            required property string section
            width: ListView.view.width
            isSection: true
            text: section.length > 0
                ? new Date(section + "T00:00:00").toLocaleDateString(Qt.locale(), Locale.LongFormat)
                : i18n("Unknown date")
        }

        model: Maui.BaseModel
        {

            list: Fiery.History
            filter: _entryField.text
            sort: "adddate"
            sortOrder: Qt.DescendingOrder
            recursiveFilteringEnabled: true
            sortCaseSensitivity: Qt.CaseInsensitive
            filterCaseSensitivity: Qt.CaseInsensitive
        }

        delegate: Maui.ListBrowserDelegate
        {
            width: ListView.view.width

            label1.text: model.title
            label2.text: model.adddate
                ? new Date(model.adddate).toLocaleString(Qt.locale(), Locale.ShortFormat)
                : i18n("Unknown date")
            tooltipText: model.url
            imageSource: {
                const source = model.icon ? model.icon.replace("image://favicon/", "") : ""
                return source.startsWith("http://") || source.startsWith("https://") ? "" : source
            }
            iconSizeHint: Maui.Style.iconSizes.medium

            onClicked:
            {
                _listView.currentIndex = index
                _browserView.openTab(model.url)
            }
        }
    }
}
