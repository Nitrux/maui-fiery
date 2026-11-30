import QtQuick
import QtQuick.Controls

import org.mauikit.controls as Maui

Maui.InfoDialog
{
    id: control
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

    title: i18n("Shortcuts")

    Maui.SectionGroup
    {
        template.leftPadding: 0
        leftPadding: 0
        rightPadding: 0
        title: i18n("Tabs")

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Open Navigation")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "L" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("New Tab")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "T" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Close Tab")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "W" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Reopen Closed Tab")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "Shift" }
                Action { text: "T" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Next Tab")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "Tab" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Previous Tab")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "Shift" }
                Action { text: "Tab" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Jump to Tab")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "1-9" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("New Window")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "N" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Toggle Private Browsing")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "Shift" }
                Action { text: "N" }
            }
        }
    }

    Maui.SectionGroup
    {
        template.leftPadding: 0
        leftPadding: 0
        rightPadding: 0
        title: i18n("Navigation")

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Reload Page")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "R" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Hard Reload")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "Shift" }
                Action { text: "R" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Stop Loading")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Esc" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Back")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Alt" }
                Action { text: "Left" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Forward")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Alt" }
                Action { text: "Right" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Find In Page")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "F" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("View Page Source")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "U" }
            }
        }
    }

    Maui.SectionGroup
    {
        template.leftPadding: 0
        leftPadding: 0
        rightPadding: 0
        title: i18n("Page")

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Bookmark Page")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "D" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Downloads")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "J" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("History")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "H" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Save Page")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "S" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Zoom In")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "=" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Zoom Out")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "-" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Reset Zoom")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "Ctrl" }
                Action { text: "0" }
            }
        }

        Maui.FlexSectionItem
        {
            flat: true
            leftPadding: 0
            rightPadding: 0
            label1.text: i18n("Toggle Full Screen")

            Maui.ToolActions
            {
                checkable: false
                autoExclusive: false

                Action { text: "F11" }
            }
        }
    }
}
