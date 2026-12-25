import QtQuick
import QtQuick.Controls
import QtQuick.Effects

import org.mauikit.controls as Maui
import org.mauikit.terminal as Term

Pane
{
    id: control
    Maui.Controls.title: title
    required property Item paneLayout
    padding: 0
    Connections
    {
        target: control.kterminal
        function onActiveFocusChanged()
        {
            if (control.kterminal.activeFocus)
                control.paneLayout.currentItem = control
        }
    }

    readonly property string shellProcessName : normalizedProcessName(session.shellProgram)
    readonly property string foregroundProcessName : normalizedProcessName(session.foregroundProcessName)
    readonly property bool rawHasActiveProcess : session.hasActiveProcess
    readonly property bool hasActiveProcess : rawHasActiveProcess
                                             && (foregroundProcessName.length === 0
                                                 || (isCommandProcessName(foregroundProcessName)
                                                     && !isBootstrapProcessName(foregroundProcessName)))
    readonly property bool hasRootProcess : hasActiveProcess && foregroundProcessName === "sudo"

    property string path : "$HOME"
    property bool watchForSilence : false
    property string previousForegroundProcessName : ""
    property bool suppressTaskFinishedNotification : false
    property bool startupNotificationsSuppressed : true
    readonly property real _collapsedMenuRowHeight : -Maui.Style.defaultSpacing

    function forceActiveFocus()
    {
        if(control.kterminal)
        {
            control.kterminal.forceActiveFocus()
        }
    }

    function normalizedProcessName(processName)
    {
        let name = processName || ""

        if(name.indexOf("/") >= 0)
        {
            name = name.split("/").pop()
        }

        while(name.startsWith("-"))
        {
            name = name.slice(1)
        }

        return name.trim()
    }

    function isShellProcessName(processName)
    {
        const name = normalizedProcessName(processName)
        return name.length > 0 && name === shellProcessName
    }

    function isCommandProcessName(processName)
    {
        const name = normalizedProcessName(processName)
        return name.length > 0 && !isShellProcessName(name)
    }

    function isBootstrapProcessName(processName)
    {
        const name = normalizedProcessName(processName)
        return name === "stty"
                || name === "dircolors"
                || name === "tty"
                || name === "mesg"
    }

    enum TabTitle
    {
        ProcessName,
        WorkingDirectory,
        Auto
    }

    readonly property alias terminal : _terminal
    readonly property alias session : _terminal.session
    readonly property string title : switch(settings.tabTitleStyle)
                                     {
                                     case Terminal.TabTitle.ProcessName : return _terminal.session.foregroundProcessName
                                     case Terminal.TabTitle.WorkingDirectory : return _terminal.session.currentDir
                                     case Terminal.TabTitle.Auto : return terminal.title
                                     }
    readonly property alias kterminal : _terminal.kterminal

    property color tabColor : hasRootProcess ? Maui.Theme.negativeBackgroundColor : "transparent"

    signal silenceWarning()
    signal taskFinished(string commandName)

    background: Item
    {
        Maui.Separator
        {
            anchors.bottom: parent.bottom
            width: parent.width
            visible: control.paneLayout.count > 1 && control.paneLayout.currentItem === control
            color: Maui.Theme.highlightColor
        }
    }

    Component.onCompleted: previousForegroundProcessName = foregroundProcessName
    Component.onDestruction: suppressTaskFinishedNotification = true

    Timer
    {
        id: _startupNotificationTimer
        interval: 1500
        repeat: false
        running: true
        onTriggered: control.startupNotificationsSuppressed = false
    }

    Term.Terminal
    {
        id: _terminal
        customShader: root.terminalShader
        property bool searchActive: false

        function toggleSearchBar()
        {
            searchActive = !searchActive
            if (!searchActive)
                control.forceActiveFocus()
        }

        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
                       && control.paneLayout.count > 1
                       && control.paneLayout.currentItem !== control
        layer.effect: MultiEffect
        {
            saturation: -1
        }

        background: null

        anchors.fill: parent

        session.initialWorkingDirectory : control.path
        session.historySize: settings.historySize
        session.monitorSilence: control.watchForSilence

        onUrlsDropped: (urls) =>
                       {
                           for(var i in urls)
                           control.session.sendText((urls[i]).toString().replace("file://", "")+ " ")
                       }

        kterminal.visible: root.currentTab === control.paneLayout
        kterminal.font: settings.font
        kterminal.colorScheme: settings.colorScheme
        kterminal.lineSpacing: settings.lineSpacing
        kterminal.backgroundOpacity: settings.windowTranslucency ? 0 : 1
        showFindContextMenuAction: false
        showSelectionPreviewInContextMenu: false

        menu: [
            MenuItem
            {
                text: i18n("Open Current Location")
                icon.name: "folder"
                onTriggered: Qt.openUrlExternally("file://"+session.currentDir)
            },

            MenuSeparator
            {
                visible: kterminal.isTextSelected
                height: visible ? implicitHeight : _collapsedMenuRowHeight
            },

            MenuItem
            {
                enabled: kterminal.isTextSelected && Maui.Handy.isEmail(kterminal.selectedText())
                visible: enabled
                height: visible ? implicitHeight : _collapsedMenuRowHeight
                text: i18n("Email")
                icon.name: "mail"
                onTriggered: Qt.openUrlExternally("mailto="+kterminal.selectedText())
            },

            MenuItem
            {
                enabled: kterminal.isTextSelected
                visible: enabled
                height: visible ? implicitHeight : _collapsedMenuRowHeight
                text: i18n("Search Web")
                icon.name: "internet-web-browser"
                onTriggered: Qt.openUrlExternally("https://www.google.com/search?q="+kterminal.selectedText())
            }
        ]

        Connections
        {
            target: _terminal.session

            function onProcessHasSilent(value)
            {
                if(control.watchForSilence && value && control.hasActiveProcess)
                    control.silenceWarning()
            }

            function onForegroundProcessNameChanged()
            {
                const process = control.foregroundProcessName
                const previousProcess = control.previousForegroundProcessName
                const shouldNotify = !control.suppressTaskFinishedNotification
                        && !control.startupNotificationsSuppressed
                        && control.isCommandProcessName(previousProcess)
                        && !control.isBootstrapProcessName(previousProcess)
                        && control.isShellProcessName(process)

                if(shouldNotify)
                {
                    control.taskFinished(previousProcess)
                }

                switch (process)
                {
                case "nano" : settings.keysModelCurrentIndex = 1; break;
                case "htop" : settings.keysModelCurrentIndex = 0; break;
                }

                control.previousForegroundProcessName = process
            }

            function onFinished()
            {
                control.suppressTaskFinishedNotification = true
                control.paneLayout.removePane(control)
            }
        }
    }
}
