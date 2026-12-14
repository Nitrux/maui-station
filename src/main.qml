import QtQuick
import QtCore

import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui
import org.mauikit.terminal as Term
import org.mauikit.filebrowsing as FB
import org.maui.station as Station

import "widgets"

Maui.ApplicationWindow
{
    id: root
    color: "transparent"
    background: null

    title: currentTerminal? currentTerminal.session.title : ""

    readonly property alias currentTab : _layout.currentItem

    readonly property Term.Terminal currentTerminal : currentTab && currentTab.currentItem ? currentTab.currentItem.terminal : null
    readonly property url terminalShader:
    {
        const shaders = Station.Station.shaders
        for (let i = 0; i < shaders.length; ++i)
            if (shaders[i].fileName === settings.shaderFile)
                return shaders[i].url
        return ""
    }
    readonly property font defaultFont : Maui.Style.monospacedFont
    readonly property alias currentTabIndex : _layout.currentIndex
    readonly property bool compactToolbarLayout: !root.isWide

    Maui.WindowBlur
    {
        view: root
        geometry: Qt.rect(0, 0, root.width, root.height)
        windowRadius: Maui.Style.radiusV
        enabled: true
    }

    Rectangle
    {
        anchors.fill: parent
        color: Maui.Theme.backgroundColor
        opacity: 0.76
        radius: Maui.Style.radiusV
        border.color: Qt.rgba(1, 1, 1, 0)
        border.width: 1
    }

    property bool discard : false
    onClosing: (close) =>
               {
                   close.accepted = !settings.restoreSession
                   root.saveSession()

                   if(anyTabHasActiveProcess() && settings.preventClosing && !root.discard)
                   {
                       openCloseDialog(-1, ()=> {root.discard = true; root.close();})
                       close.accepted = false
                       return
                   }

                   close.accepted = true
               }


    Settings
    {
        id: settings
        property string colorScheme: "Maui-Dark"
        property string shaderFile: ""

        property int lineSpacing : 0
        property int historySize : 1000

        property font font : defaultFont
        property int keysModelCurrentIndex : 4

        property double windowOpacity: 0.8
        property bool windowTranslucency: false

        property bool preventClosing: true
        property bool alertProcess: true

        property bool showSignalBar: false
        property bool watchForSilence: false

        property bool restoreSession : false
        property var lastSession: []
        property int lastTabIndex : 0
        property int tabTitleStyle: Terminal.TabTitle.Auto
    }

    Component
    {
        id: _shortcutsDialogComponent
        TutorialDialog
        {
            onClosed: destroy()
        }
    }

    Component
    {
        id: _settingsDialogComponent
        SettingsDialog
        {
            onClosed: destroy()
        }
    }

    Maui.Notify
    {
        id: _processNotify
        componentName: "org.kde.station"
        eventId: "processAlert"
    }

    Component
    {
        id: _tabsCounterButtonComponent
        ToolButton
        {
            text: _layout.count
            display: ToolButton.TextOnly
            font.bold: true
            font.pointSize: Maui.Style.fontSizes.small

            background: Rectangle
            {
                color: Maui.Theme.alternateBackgroundColor
                radius: Maui.Style.radiusV
            }
        }
    }

    Component
    {
        id: _tabOverviewButtonComponent

        ToolButton
        {
            display: ToolButton.IconOnly
            onClicked: _layout.openOverview()
            Layout.alignment: Qt.AlignVCenter
            height: Maui.Style.rowHeight
            leftPadding: Maui.Style.space.small
            rightPadding: Maui.Style.space.small
            topPadding: 0
            bottomPadding: 0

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
                    text: _layout.count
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

            Maui.Controls.toolTipText: i18n("Show tabs")
        }
    }

    Component
    {
        id: _overflowMenuButtonComponent

        Maui.ToolButtonMenu
        {
            icon.name: "overflow-menu"

            MenuItem
            {
                text: i18n("Shortcuts")
                icon.name: "configure-shortcuts"
                onTriggered: root.openShortcutsDialog()
            }

            MenuItem
            {
                icon.name: "settings-configure"
                text: i18n("Settings")
                onTriggered: root.openSettingsDialog()
            }

            MenuItem
            {
                text: i18n("About")
                icon.name: "documentinfo"
                onTriggered: Maui.App.aboutDialog()
            }
        }
    }

    Maui.ContextualMenu
    {
        id: paneMenu

        MenuItem
        {
            text: i18n("Split Right")
            icon.name: "view-split-left-right"
            enabled: !!root.currentTab && root.currentTab.canSplitRight
            onTriggered: root.currentTab.split(Qt.Horizontal)
        }

        MenuItem
        {
            text: i18n("Split Down")
            icon.name: "view-split-top-bottom"
            enabled: !!root.currentTab && root.currentTab.canSplitDown
            onTriggered: root.currentTab.split(Qt.Vertical)
        }

        MenuSeparator {}

        MenuItem
        {
            text: i18n("Close Pane")
            icon.name: "window-close"
            enabled: !!root.currentTab && root.currentTab.count > 1
            onTriggered: root.currentTab.requestClosePane()
        }
    }

    Shortcut
    {
        sequence: "Ctrl+Shift+T"
        context: Qt.ApplicationShortcut
        onActivated: root.openTab("$PWD")
    }

    Shortcut
    {
        sequence: "Ctrl+Shift+E"
        context: Qt.ApplicationShortcut
        enabled: !!root.currentTab && (root.currentTab.canSplitRight || root.currentTab.canSplitDown)
        onActivated: root.currentTab.split()
    }

    Shortcut
    {
        sequence: "Ctrl+Shift+F"
        context: Qt.ApplicationShortcut
        enabled: !!root.currentTerminal
        onActivated: root.currentTerminal.toggleSearchBar()
    }

    Shortcut
    {
        sequence: "F6"
        context: Qt.ApplicationShortcut
        enabled: !!root.currentTab && root.currentTab.count > 1
        onActivated: root.focusNextSplit()
    }

    Shortcut
    {
        sequence: "Ctrl+Shift+W"
        context: Qt.ApplicationShortcut
        enabled: _layout.count > 0
        onActivated: root.closeTab(root.currentTabIndex)
    }

    Shortcut
    {
        sequence: "Ctrl+,"
        context: Qt.ApplicationShortcut
        onActivated: root.openSettingsDialog()
    }

    Component
    {
        id: _toolbarSearchComponent

        Maui.SearchField
        {
            id: _toolbarSearchField
            readonly property var searchField: root.currentTerminal ? root.currentTerminal.findBar : null
            placeholderText: searchField ? searchField.placeholderText : ""
            text: searchField ? searchField.text : ""
            actions: searchField ? [searchField.actions[0], _searchOptionsAction] : []

            Action
            {
                id: _searchOptionsAction
                icon.name: "overflow-menu"
                onTriggered: root.currentTerminal.footBar.rightContent[0].menu.popup(_toolbarSearchField, 0, _toolbarSearchField.height)
            }
            onTextEdited: if (searchField) searchField.text = text
            onAccepted: if (searchField) searchField.accepted()
            onCleared: if (searchField) searchField.clear()
            Keys.onPressed: (event) =>
            {
                if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier))
                {
                    root.currentTerminal.toggleSearchBar()
                    event.accepted = true
                }
            }
        }
    }

    Maui.SideBarView
    {
        id: _sideBarView
        anchors.fill: parent

        sideBar.autoShow: false
        sideBar.autoHide: true
        sideBar.collapsed: !root.isWide

        background: null

        sideBarContent: Loader
        {
            id: _sideBarLoader
            anchors.fill: parent
            anchors.margins: Maui.Style.defaultPadding

            active: false
            asynchronous: true
            sourceComponent: Maui.Page
            {
                property alias shortcutsPage : _shortcutsPage
                background: null

                Rectangle
                {
                    anchors.fill: parent
                    color: Maui.Theme.alternateBackgroundColor
                    radius: Maui.Style.radiusV
                    opacity: _layout.count === 0 ? 1 : (settings.windowTranslucency ? settings.windowOpacity : 1)
                    border.color:  Maui.Theme.backgroundColor
                }

                headerMargins: Maui.Style.defaultPadding
                headBar.preferredHeight: Maui.Style.rowHeightAlt
                headBar.topPadding: Maui.Style.defaultPadding
                headBar.bottomPadding: Maui.Style.defaultPadding
                headBar.middleContent: Maui.ToolActions
                {
                    autoExclusive: true
                    Layout.alignment: Qt.AlignHCenter
                    display: ToolButton.IconOnly

                    Action
                    {
                        text: i18n("Commands")
                        icon.name: "utilities-terminal"
                        checked: _swipeView.currentIndex === 0
                        onTriggered: _swipeView.setCurrentIndex(0)
                    }

                    Action
                    {
                        text: i18n("Bookmarks")
                        icon.name:"folder"
                        checked: _swipeView.currentIndex === 1
                        onTriggered: _swipeView.setCurrentIndex(1)

                    }
                }

                SwipeView
                {
                    id: _swipeView
                    anchors.fill: parent
                    background: null

                        CommandShortcuts
                        {
                            id: _shortcutsPage
                            background: null
                            onCommandTriggered: (command, autorun) =>
                                                {
                                                    if(!root.currentTerminal || !root.currentTerminal.session)
                                                    {
                                                        return
                                                    }

                                                    root.currentTerminal.session.sendText("\x05\x15")

                                                    root.currentTerminal.session.sendText(command)

                                                    if(autorun)
                                                    {
                                                        root.currentTerminal.session.sendText("\r")
                                                    }

                                                    if(_sideBarView.sideBar.peeking)
                                                    {
                                                        _sideBarView.sideBar.close()
                                                    }

                                                    root.currentTerminal.forceActiveFocus()
                                                }
                        }


                    Maui.Page
                    {
                        id: _bookmarksPage
                        headBar.visible: false
                        background: null

                        FB.PlacesListBrowser
                        {
                            currentPath: root.currentTerminal && root.currentTerminal.session ? "file://" + root.currentTerminal.session.currentDir : "file://"

                            anchors.fill: parent
                            onPlaceClicked:  (path) =>
                                             {
                                                 if(root.currentTerminal && root.currentTerminal.session)
                                                 {
                                                     root.currentTerminal.session.changeDir(path.replace("file://", ""))
                                                 }

                                                 // root.currentTerminal.forceActiveFocus()
                                             }
                        }
                    }
                }
            }
        }

        Maui.Page
        {
            anchors.fill: parent
            headBar.visible: false
            background: null

            Maui.TabView
            {
                id: _layout
                clip: true
                background: null
                altTabBar: false
                Maui.Controls.showCSD: true
                showDefaultMenuEntries: false

                anchors.fill: parent
                anchors.bottomMargin: _bottomToolBar.visible ? _bottomToolBar.height + _bottomToolBar.anchors.bottomMargin + _bottomToolBar.topPadding : 0

                onNewTabClicked: { root.openTab("$PWD") }
                onCloseTabClicked:(index) => root.closeTab(index)
                tabViewButton: Maui.TabViewButton
                {
                    id: _tabButton
                    tabView: _layout
                    // Keep a stable fallback index from the Repeater context.
                    property int delegateIndex: (typeof index != "undefined" && index >= 0) ? index : -1
                    readonly property int mindex:
                        ((typeof _tabButton.TabBar.index !== "undefined" && _tabButton.TabBar.index >= 0)
                            ? _tabButton.TabBar.index
                            : (_tabButton.delegateIndex >= 0
                                ? _tabButton.delegateIndex
                                : ((typeof index !== "undefined" && index >= 0) ? index : -1)))
                    // Force reevaluation of model-derived bindings after tab moves.
                    readonly property int _modelPulse: _tabButton.tabView ? (_tabButton.tabView.currentIndex + _tabButton.tabView.count) : 0
                    readonly property var tabInfo:
                    {
                        const _pulse = _tabButton._modelPulse
                        const model = _tabButton.tabView ? _tabButton.tabView.contentModel : null
                        const item = model && _tabButton.mindex >= 0 && _tabButton.mindex < model.count
                            ? model.get(_tabButton.mindex) : null
                        return item && item.Maui && item.Maui.Controls ? item.Maui.Controls : ({})
                    }
                    text: tabInfo.title ? tabInfo.title : ""
                    icon.name: tabInfo.iconName ? tabInfo.iconName : ""
                    readonly property var paneTab: mindex >= 0 && mindex < _layout.count ? _layout.tabAt(mindex) : null
                    readonly property int paneCount: paneTab ? paneTab.count : 0
                    readonly property string paneDescription: paneCount > 1 ? i18np("%1 terminal pane", "%1 terminal panes", paneCount) : ""
                    Accessible.name: [text, paneDescription].filter(Boolean).join(", ")

                    rightContent: Label
                    {
                        visible: _tabButton.paneCount > 1
                        text: _tabButton.width < titleMetrics.advanceWidth + countMetrics.advanceWidth + _tabButton.leftPadding + _tabButton.rightPadding
                              + Maui.Style.iconSizes.medium * 2 ? String(_tabButton.paneCount) : countMetrics.text
                        color: Maui.Theme.disabledTextColor
                        font: _tabButton.font

                        TextMetrics { id: titleMetrics; font: _tabButton.font; text: _tabButton.text }
                        TextMetrics { id: countMetrics; font: _tabButton.font; text: i18np("%1 pane", "%1 panes", _tabButton.paneCount) }
                    }
                    Maui.Controls.status: typeof tabInfo.status !== "undefined" ? tabInfo.status : Maui.Controls.Normal
                    ToolTip.text: [tabInfo.toolTipText, paneDescription].filter(Boolean).join("\n")
                    Drag.active: false
                    Drag.dragType: Drag.None
                    closeButtonVisible: !_layout.mobile
                    readonly property var _tabMenuActions:
                    {
                        const actions = []
                        if (_tabButton.mindex > 0)
                            actions.push(_moveTabLeftAction)
                        if (_tabButton.mindex >= 0 && _tabButton.mindex < (_tabButton.tabView.count - 1))
                            actions.push(_moveTabRightAction)
                        return actions
                    }
                    // Hide the built-in color strip so we can locally tune its thickness.
                    color: "transparent"

                    readonly property bool _isSuperUserTab : !!tabInfo.color
                                                            && tabInfo.color.toString() === Maui.Theme.negativeBackgroundColor.toString()

                    Rectangle
                    {
                        parent: _tabButton.background
                        color: _tabButton.tabInfo.color ? _tabButton.tabInfo.color : "transparent"
                        height: _tabButton._isSuperUserTab ? 1 : 2
                        width: parent.width * 0.9
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    onClicked:
                    {
                        _layout.setCurrentIndex(_tabButton.mindex)

                        if(_layout.currentItem)
                        {
                            _layout.currentItem.forceActiveFocus()
                        }
                    }

                    onRightClicked:
                    {
                        if (_tabButton._tabMenuActions.length > 0)
                        {
                            _tabMenu.show()
                        }
                    }
                    onCloseClicked: _layout.closeTabClicked(_tabButton.mindex)

                    Action
                    {
                        id: _moveTabLeftAction
                        text: i18n("Move Left")
                        icon.name: "go-previous"
                        onTriggered:
                        {
                            const from = _tabButton.mindex
                            if (from > 0)
                                _layout.moveTab(from, from - 1)
                        }
                    }

                    Action
                    {
                        id: _moveTabRightAction
                        text: i18n("Move Right")
                        icon.name: "go-next"
                        onTriggered:
                        {
                            const from = _tabButton.mindex
                            if (from >= 0 && from < (_layout.count - 1))
                                _layout.moveTab(from, from + 1)
                        }
                    }

                    Maui.ContextualMenu
                    {
                        id: _tabMenu

                        Repeater
                        {
                            model: _tabButton._tabMenuActions
                            delegate: MenuItem
                            {
                                action: modelData
                            }
                        }
                    }
                }

                tabBarMargins: Maui.Style.defaultPadding
                tabBar.showNewTabButton: false
                tabBar.visible: !compactToolbarLayout
                tabBar.background: Rectangle
                {
                    color: Maui.Theme.backgroundColor
                    opacity: settings.windowTranslucency ? settings.windowOpacity : 1
                    radius: Maui.Style.radiusV
                }

                tabBar.leftContent: [
                    ToolButton
                    {
                        icon.name: "tab-new"
                        display: ToolButton.IconOnly
                        Maui.Controls.toolTipText: i18n("New Tab")
                        onClicked: root.openTab("$PWD")
                    },

                    ToolButton
                    {
                        enabled: !!root.currentTab
                        icon.name: root.currentTab && root.currentTab.preferredDirection === Qt.Horizontal ? "view-split-left-right" : "view-split-top-bottom"
                        display: ToolButton.IconOnly
                        text: i18n("Pane Actions")
                        Maui.Controls.toolTipText: text
                        onClicked: paneMenu.show()
                    },

                    ToolSeparator
                    {
                        visible: _layout.count > 0
                        topPadding: 10
                        bottomPadding: 10
                    },

                    Loader
                    {
                        active: _layout.count > 1
                        visible: active
                        asynchronous: true
                        sourceComponent: _tabsCounterButtonComponent
                    },

                    ToolSeparator
                    {
                        visible: _layout.count > 1
                        topPadding: 10
                        bottomPadding: 10
                    }
                ]

                tabBar.rightContent: [
                    Loader
                    {
                        active: !root.compactToolbarLayout && root.currentTerminal && root.currentTerminal.searchActive
                        visible: active
                        Layout.fillWidth: true
                        sourceComponent: _toolbarSearchComponent
                        onLoaded: item.forceActiveFocus()
                    },

                    ToolSeparator
                    {
                        visible: _layout.count > 0
                        topPadding: 10
                        bottomPadding: 10
                    },

                    ToolButton
                    {
                        icon.name: "edit-find"
                        display: ToolButton.IconOnly
                        Maui.Controls.toolTipText: i18n("Search")
                        checked: root.currentTerminal ? root.currentTerminal.searchActive : false
                        onClicked:
                        {
                            if(root.currentTerminal)
                            {
                                root.currentTerminal.toggleSearchBar()
                            }
                        }
                    },

                    ToolSeparator
                    {
                        visible: _layout.count > 0
                        topPadding: 10
                        bottomPadding: 10
                    },

                    Maui.ToolButtonMenu
                    {
                        icon.name: "overflow-menu"

                        MenuItem
                        {
                            text: i18n("Shortcuts")
                            icon.name: "configure-shortcuts"
                            onTriggered: root.openShortcutsDialog()
                        }

                        MenuItem
                        {
                            icon.name: "settings-configure"
                            text: i18n("Settings")
                            onTriggered: root.openSettingsDialog()
                        }

                        MenuItem
                        {
                            text: i18n("About")
                            icon.name: "documentinfo"
                            onTriggered: Maui.App.aboutDialog()
                        }
                    }
                ]

            }

            Maui.ToolBar
            {
                id: _bottomToolBar
                z: 2
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: Maui.Style.contentMargins
                anchors.rightMargin: Maui.Style.contentMargins
                anchors.bottomMargin: Maui.Style.contentMargins
                visible: compactToolbarLayout
                position: ToolBar.Footer
                preferredHeight: Maui.Style.rowHeight
                topPadding: Maui.Style.space.small
                bottomPadding: Maui.Style.space.small
                forceCenterMiddleContent: root.currentTerminal && root.currentTerminal.searchActive
                middleContent: Loader
                {
                    active: root.compactToolbarLayout && root.currentTerminal && root.currentTerminal.searchActive
                    visible: active
                    Layout.fillWidth: true
                    sourceComponent: _toolbarSearchComponent
                    onLoaded: item.forceActiveFocus()
                }
                background: Rectangle
                {
                    color: Maui.Theme.backgroundColor
                    radius: Maui.Style.radiusV
                    border.color: Maui.Theme.alternateBackgroundColor
                }

                leftContent: [
                    ToolButton
                    {
                        icon.name: "tab-new"
                        display: ToolButton.IconOnly
                        Maui.Controls.toolTipText: i18n("New Tab")
                        onClicked: root.openTab("$PWD")
                    },

                    ToolButton
                    {
                        enabled: !!root.currentTab
                        icon.name: root.currentTab && root.currentTab.preferredDirection === Qt.Horizontal ? "view-split-left-right" : "view-split-top-bottom"
                        display: ToolButton.IconOnly
                        text: i18n("Pane Actions")
                        Maui.Controls.toolTipText: text
                        onClicked: paneMenu.show()
                    }
                ]

                rightContent: [
                    ToolButton
                    {
                        icon.name: "edit-find"
                        display: ToolButton.IconOnly
                        Maui.Controls.toolTipText: i18n("Search")
                        checked: root.currentTerminal ? root.currentTerminal.searchActive : false
                        onClicked:
                        {
                            if(root.currentTerminal)
                                root.currentTerminal.toggleSearchBar()
                        }
                    },

                    Loader
                    {
                        asynchronous: true
                        active: _layout.count > 1
                        visible: active
                        Layout.minimumHeight: Maui.Style.rowHeight
                        Layout.maximumHeight: Maui.Style.rowHeight
                        Layout.preferredHeight: Maui.Style.rowHeight
                        Layout.alignment: Qt.AlignVCenter
                        sourceComponent: _tabOverviewButtonComponent
                    },

                    ToolSeparator
                    {
                        height: Maui.Style.space.medium
                        visible: _layout.count > 1
                        topPadding: 0
                        bottomPadding: 0
                    },

                    Loader
                    {
                        asynchronous: true
                        Layout.alignment: Qt.AlignVCenter
                        sourceComponent: _overflowMenuButtonComponent
                    }
                ]
            }

            Maui.Holder
            {
                anchors.fill: parent
                visible: _layout.count === 0
                emoji: "utilities-terminal"
                title: i18n("Run a Command")
                body: i18n("Open a new tab or split view to start exectuing commands.")
            }

            footBar.visible: Maui.Handy.isMobile || Maui.Handy.isTouch
            footBar.preferredHeight: Maui.Style.rowHeightAlt
            footBar.topPadding: Maui.Style.defaultPadding
            footBar.bottomPadding: Maui.Style.defaultPadding
            footerContainer.margins: Maui.Style.contentMargins
            footerContainer.topMargin: 0

            footBar.farRightContent: Loader
            {
                asynchronous: true
                sourceComponent: Maui.ToolButtonMenu
                {
                    icon.name: "overflow-menu"

                    MenuItem
                    {
                        text: i18n("Function Keys")
                        autoExclusive: true
                        checked: settings.keysModelCurrentIndex === 0
                        checkable: true
                        onTriggered: settings.keysModelCurrentIndex = 0
                    }

                    MenuItem
                    {
                        text: i18n("Nano")
                        autoExclusive: true
                        checked: settings.keysModelCurrentIndex === 1
                        checkable: true
                        onTriggered: settings.keysModelCurrentIndex = 1
                    }

                    MenuItem
                    {
                        text: i18n("Ctrl Modifiers")
                        autoExclusive: true
                        checked: settings.keysModelCurrentIndex === 2
                        checkable: true
                        onTriggered: settings.keysModelCurrentIndex = 2
                    }

                    MenuItem
                    {
                        text: i18n("Navigation")
                        autoExclusive: true
                        checked: settings.keysModelCurrentIndex === 3
                        checkable: true
                        onTriggered: settings.keysModelCurrentIndex = 3
                    }

                    MenuItem
                    {
                        text: i18n("Favorite")
                        autoExclusive: true
                        checked: settings.keysModelCurrentIndex === 4
                        checkable: true
                        onTriggered: settings.keysModelCurrentIndex = 4
                    }

                    MenuItem
                    {
                        text: i18n("Signals")
                        autoExclusive: true
                        checked: settings.keysModelCurrentIndex === 5
                        checkable: true
                        onTriggered: settings.keysModelCurrentIndex = 5
                    }

                    MenuSeparator {}

                    MenuItem
                    {
                        text: i18n("More Signals")
                        checked: settings.showSignalBar
                        checkable: true
                        onTriggered: settings.showSignalBar = !settings.showSignalBar
                    }
                }
            }

            footerColumn: Maui.ToolBar
            {
                visible: settings.showSignalBar
                width: parent ? parent.width : 0
                position: ToolBar.Footer

                Repeater
                {
                    model: _keysModel.signalsGroup

                    delegate:  Button
                    {
                        font.bold: true
                        text: modelData.label + "/ " + modelData.signal

                        onClicked:
                        {
                            if(currentTerminal && currentTerminal.session)
                            {
                                currentTerminal.session.sendSignal(9)
                            }
                        }

                        activeFocusOnTab: false
                        focusPolicy: Qt.NoFocus
                        autoRepeat: true
                    }
                }
            }

            footBar.leftContent: [
                Repeater
                {
                    model: Station.KeysModel
                    {
                        id: _keysModel
                        group: settings.keysModelCurrentIndex
                    }

                    Button
                    {
                        font.bold: true
                        text: model.label
                        icon.name: model.iconName

                        onClicked:
                        {
                            if(currentTerminal)
                            {
                                _keysModel.sendKey(index, currentTerminal.kterminal)
                            }
                        }

                        activeFocusOnTab: false
                        focusPolicy: Qt.NoFocus
                        autoRepeat: true
                    }
                }
            ]
        }
    }

    Component
    {
        id: _terminalComponent
        TerminalLayout {}
    }

    Component
    {
        id:  _confirmCloseDialogComponent
        Maui.InfoDialog
        {
            id : _confirmCloseDialog
            padding: 0
            spacing: Maui.Style.space.small
            width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
            height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
            Binding
            {
                target: _confirmCloseDialog.contentItem
                property: "rightPadding"
                value: Maui.Style.contentMargins + _confirmCloseDialog.contentItem.effectiveScrollBarWidth
            }
            Binding
            {
                target: _confirmCloseDialog.footer
                property: "padding"
                value: Maui.Style.contentMargins
            }

            property var cb : ({})
            property int index: -1

            title: i18n("Close")
            message: i18n("A process is still running. Are you sure you want to interrupt it and close it?")

            template.iconSource: "dialog-warning"
            template.iconVisible: true

            standardButtons: Dialog.Discard | Dialog.Cancel
            Component.onCompleted: standardButton(Dialog.Discard).text = i18n("Close")

            onDiscarded:
            {
                _confirmCloseDialog.close()

                if(cb instanceof Function)
                {
                    cb(index)
                }

            }

            onRejected:
            {
                close()
            }
        }
    }

    Component
    {
        id: _restoreDialogComponent
        Maui.InfoDialog
        {
            id: _restoreDialog
            padding: 0
            spacing: Maui.Style.space.small
            width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
            height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
            Binding
            {
                target: _restoreDialog.contentItem
                property: "rightPadding"
                value: Maui.Style.contentMargins + _restoreDialog.contentItem.effectiveScrollBarWidth
            }
            Binding
            {
                target: _restoreDialog.footer
                property: "padding"
                value: Maui.Style.contentMargins
            }
            title: i18n("Restore Session")
            Component.onCompleted: standardButton(Dialog.Ok).text = i18n("Restore")
            message: i18n("Do you want to restore the previous session?")
            standardButtons: Dialog.Ok | Dialog.Cancel
            template.iconSource: "dialog-question"
            onClosed: destroy()
            onAccepted:
            {
                const tabs = settings.lastSession
                if(tabs.length)
                {
                    restoreSession(tabs)
                    return
                }
            }
        }
    }

    Component.onCompleted:
    {
        if(settings.restoreSession)
        {
            var dialog = _restoreDialogComponent.createObject(root)
            dialog.open()
            return
        }
    }

    function openTab(path : string) : Item
    {
        const tab = _layout.addTab(_terminalComponent, {'path': path});
        _layout.currentIndex = _layout.count -1
        return tab
    }

    function shellQuote(value)
    {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    function openCommandTab(path, program, arguments)
    {
        const tab = openTab(path)

        const command = [program].concat(arguments || []).map(shellQuote).join(" ")
        function sendCommand()
        {
            if(tab && tab.currentItem && tab.currentItem.session)
            {
                tab.currentItem.session.sendText(command + "\r")
                return
            }

            Qt.callLater(sendCommand)
        }

        Qt.callLater(sendCommand)
    }

    function focusNextSplit()
    {
        if(!root.currentTab || root.currentTab.count <= 1)
        {
            return
        }

        root.currentTab.incrementCurrentIndex()
        Qt.callLater(function()
        {
            if(root.currentTerminal)
            {
                root.currentTerminal.forceActiveFocus()
            }
        })
    }

    function openShortcutsDialog()
    {
        var dialog = _shortcutsDialogComponent.createObject(root)
        dialog.open()
    }

    function openSettingsDialog()
    {
        var dialog = _settingsDialogComponent.createObject(root)
        dialog.open()
    }

    function notifyProcessAlert(icon, title, body, actions, systemNotification)
    {
        root.notify(icon, title, body, actions)

        if(systemNotification)
        {
            _processNotify.iconName = icon
            _processNotify.title = title
            _processNotify.message = body
            _processNotify.send()
        }
    }

    function closeTab(index)
    {
        var tab = _layout.tabAt(index)

        if(tab && tab.hasActiveProcess && settings.preventClosing)
        {
            openCloseDialog(index, _layout.closeTab)
            return
        }

        _layout.closeTab(index)
    }

    function anyTabHasActiveProcess()
    {
        for(var i = 0; i < _layout.count; i++)
        {
            let tab = _layout.tabAt(i)
            if(tab && tab.hasActiveProcess)
            {
                return true
            }
        }

        return false
    }

    function saveSession()
    {
        var tabs = [];

        for(var i = 0; i < _layout.count; i ++)
        {
            var tab = _layout.contentModel.get(i)
            tabs.push(tab.saveNode())
        }

        settings.lastSession = tabs

        // settings.lastTabIndex = currentTabIndex
    }

    function restoreSession(tabs)
    {
        for(var i = 0; i < tabs.length; i++ )
        {
            let node = tabs[i]
            if (Array.isArray(node))
            {
                if (!node.length)
                    continue
                node = node.length === 1 ? node[0] : {direction: root.isWide ? Qt.Horizontal : Qt.Vertical,
                                                     first: node[0], second: node[1]}
            }
            let first = node
            while (first.first)
                first = first.first
            const tab = root.openTab(first.path)
            tab.restoreNode(node)
            tab.forceActiveFocus()
        }

        // currentTabIndex = settings.lastTabIndex
    }

    function openCloseDialog(index, cb)
    {
        var props = ({
                         'index' : index,
                         'cb' : cb
                     })
        var dialog = _confirmCloseDialogComponent.createObject(root, props)
        dialog.open()
    }
}
