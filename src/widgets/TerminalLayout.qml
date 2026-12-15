import QtQuick
import QtQuick.Controls

import org.mauikit.controls as Maui
import org.maui.station as Station

Item
{
    id: control

    property string path: "$PWD"
    property var panes: []
    property Item currentItem
    readonly property int count: panes.length
    readonly property bool hasActiveProcess: panes.some(pane => pane.hasActiveProcess)
    readonly property bool hasRootProcess: panes.some(pane => pane.hasRootProcess)
    readonly property bool isCurrentTab: SwipeView.isCurrentItem
    readonly property string title: currentItem ? currentItem.title : ""

    // Reserve a divider and pane margins as well as usable terminal cells.
    readonly property int minimumColumns: 40
    readonly property int minimumRows: 8
    readonly property bool canSplitRight: !!currentItem && currentItem.kterminal.columns >= minimumColumns * 2 + 4
                                          && currentItem.kterminal.lines >= minimumRows
    readonly property bool canSplitDown: !!currentItem && currentItem.kterminal.lines >= minimumRows * 2 + 2
                                         && currentItem.kterminal.columns >= minimumColumns
    readonly property int preferredDirection: canSplitRight && (!canSplitDown || (root.isWide && currentItem.width >= currentItem.height))
                                              ? Qt.Horizontal : Qt.Vertical
    readonly property color tabColor : hasRootProcess ? Maui.Theme.negativeBackgroundColor : "transparent"
    property url previewSource: ""
    property var previewResult: null

    Maui.Controls.title: title
    Maui.Controls.toolTipText: currentItem ? currentItem.session.currentDir : ""
    Maui.Controls.color: tabColor
    Maui.Controls.iconName: control.hasActiveProcess ? "run-build" : ""

    function capturePreview()
    {
        if (!control.visible || control.width <= 0 || control.height <= 0)
            return

        control.grabToImage(function(result)
        {
            if (result && result.url)
            {
                control.previewResult = result
                control.previewSource = result.url
            }
        })
    }

    onVisibleChanged:
    {
        if (visible)
            Qt.callLater(control.capturePreview)
    }

    Action
    {
        id: _reviewAction
        text: i18n("View")
        onTriggered:
        {
            _layout.setCurrentIndex(control.SwipeView.index)
        }
    }

    function forceActiveFocus()
    {
        if (currentItem)
            currentItem.forceActiveFocus()
    }

    Component
    {
        id: _terminalComponent

        Terminal
        {
            paneLayout: control
            anchors.fill: parent
            watchForSilence: settings.watchForSilence
            onTaskFinished: (commandName) =>
            {
                if(settings.alertProcess)
                {
                    root.notifyProcessAlert("dialog-warning",
                                            i18n("Process Finished"),
                                            i18n("Command '%1' has finished in tab: %2", commandName, control.title),
                                            [_reviewAction],
                                            !control.isCurrentTab || !root.active)
                }
            }
            onSilenceWarning:
            {
                root.notifyProcessAlert("dialog-warning",
                                        i18n("Pending Process"),
                                        i18n("Running process '%1' has been inactive for more than 30 seconds.", title),
                                        [_reviewAction],
                                        !control.isCurrentTab || !root.active)
            }
        }
    }

    Item
    {
        id: tree
        readonly property Item host: tree
        readonly property Item slot: tree
        anchors.fill: parent
        property Item node
    }

    Component
    {
        id: branchComponent
        Maui.SplitView
        {
            id: branch
            anchors.fill: parent
            property alias first: firstSlot
            property alias second: secondSlot

            background: null

            function closeSplit(index)
            {
                const slot = itemAt(index)
                if (slot && control.panes.includes(slot.node))
                    control.removePane(slot.node)
            }

            Maui.SplitViewItem
            {
                id: firstSlot
                property Item node
                readonly property Item branchOwner: branch
                readonly property alias host: firstHost
                padding: 0
                background: null
                autoClose: control.panes.includes(node)
                Maui.Controls.title: autoClose ? node.title : ""
                SplitView.fillWidth: false
                SplitView.fillHeight: false

                Item
                {
                    id: firstHost
                    readonly property Item slot: firstSlot
                    anchors.fill: parent
                }
            }

            Maui.SplitViewItem
            {
                id: secondSlot
                property Item node
                readonly property Item branchOwner: branch
                readonly property alias host: secondHost
                padding: 0
                background: null
                autoClose: control.panes.includes(node)
                Maui.Controls.title: autoClose ? node.title : ""
                SplitView.fillWidth: true
                SplitView.fillHeight: true

                Item
                {
                    id: secondHost
                    readonly property Item slot: secondSlot
                    anchors.fill: parent
                }
            }
        }
    }

    Component.onCompleted:
    {
        currentItem = addPane(tree, path)
        forceActiveFocus()
    }

    function attach(slot, node)
    {
        node.parent = slot.host
        slot.node = node
    }

    function addPane(slot, directory)
    {
        const pane = _terminalComponent.createObject(control, {parent: slot.host, path: directory})
        attach(slot, pane)
        panes = panes.concat([pane])
        return pane
    }

    function divide(pane, direction, directory)
    {
        const slot = pane.parent.slot
        const branch = branchComponent.createObject(control, {parent: slot.host, orientation: direction})
        attach(slot, branch)
        attach(branch.first, pane)
        // SplitView defers layout until polish. Size the host before the
        // terminal starts its shell in Component.onCompleted.
        branch.ensurePolished()
        return addPane(branch.second, Station.Station.splitWorkingDirectory(directory))
    }

    function split(direction = preferredDirection)
    {
        if (!(direction === Qt.Horizontal ? canSplitRight : canSplitDown))
            return

        currentItem = divide(currentItem, direction, currentItem.session.currentDir)
        forceActiveFocus()
    }

    function incrementCurrentIndex()
    {
        currentItem = panes[(panes.indexOf(currentItem) + 1) % count]
        forceActiveFocus()
    }

    function requestClosePane(pane = currentItem)
    {
        if (!pane || count < 2)
            return
        if (pane.hasActiveProcess && settings.preventClosing)
            openCloseDialog(-1, () => removePane(pane))
        else
            removePane(pane)
    }

    function removePane(pane)
    {
        if (!pane || !panes.includes(pane))
            return
        if (count === 1)
        {
            for (let i = 0; i < _layout.count; ++i)
                if (_layout.tabAt(i) === control)
                {
                    _layout.closeTab(i)
                    return
                }
            return
        }

        const slot = pane.parent.slot
        const branch = slot.branchOwner
        let sibling = (slot === branch.first ? branch.second : branch.first).node
        attach(branch.parent.slot, sibling)
        panes = panes.filter(item => item !== pane)
        if (currentItem === pane)
        {
            while (sibling.first)
                sibling = sibling.first.node
            currentItem = sibling
        }
        pane.destroy()
        branch.destroy()
        if (isCurrentTab)
            forceActiveFocus()
    }

    function saveNode(node = tree.node)
    {
        if (!node.first)
            return {path: String(node.session.currentDir)}
        return {direction: node.orientation, first: saveNode(node.first.node), second: saveNode(node.second.node)}
    }

    function restoreNode(node, pane = currentItem)
    {
        if (!node.first)
            return
        let leaf = node.second
        while (leaf.first)
            leaf = leaf.first
        const second = divide(pane, node.direction, leaf.path)
        restoreNode(node.first, pane)
        restoreNode(node.second, second)
    }
}
