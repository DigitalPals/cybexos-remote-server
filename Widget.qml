pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons as Commons
import qs.Ui as Ui
import "RemoteServerHelpers.js" as Helpers

// The chosen reading beside a server mark. The mark carries a badge only when
// something needs attention — amber while readings are old, red once the
// connection is lost — and the reading turns amber or red past its warning
// threshold, so a healthy server is just a number. A click opens the
// dashboard under it.
Ui.Panel {
    id: root

    moduleName: "digitalpals.remote-server"
    ipcTarget: ""
    manageIpc: false

    readonly property string connection: RemoteServer.connection
    readonly property bool troubled: connection === "stale" || connection === "offline"
    readonly property string level: Helpers.metricLevel(RemoteServer.sample, RemoteServer.options)
    readonly property bool compact: bar ? bar.vertical : false
    readonly property color barInk: bar ? bar.barForeground : Commons.Color.foreground

    function save(changes) {
        return !!(bar && bar.shell && typeof bar.shell.updateEntryInline === "function"
            && bar.shell.updateEntryInline(moduleName, changes));
    }

    onSettingsChanged: RemoteServer.settings = settings || ({})
    Component.onCompleted: RemoteServer.register(root, settings, changes => root.save(changes))
    Component.onDestruction: RemoteServer.unregister(root)

    Binding {
        target: Theme
        property: "reducedMotion"
        value: root.bar ? !root.bar.foregroundAnimationEnabled : false
    }

    Ui.WidgetButton {
        id: chip
        anchors.fill: parent
        bar: root.bar
        labelVisible: false
        hasVisualContent: true
        tooltipText: [RemoteServer.label + " · " + RemoteServer.status,
            RemoteServer.sample ? "CPU " + Helpers.percent(RemoteServer.sample.cpu)
                + " · Memory " + Helpers.percent(Helpers.memoryPercent(RemoteServer.sample))
                + " · Up " + Helpers.uptime(RemoteServer.sample.uptime) : "",
            root.troubled && RemoteServer.sample ? "Last reading " + RemoteServer.age : "",
            RemoteServer.error].filter(line => line !== "").join("\n")
        onPressed: button => {
            if (button === Qt.RightButton)
                RemoteServer.refresh();
            else
                root.toggle();
        }

        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6

            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.barIconSize
                height: Theme.barIconSize

                Sym {
                    anchors.fill: parent
                    name: "dns"
                    size: Theme.barIconSize
                    color: root.barInk
                }

                // Ringed in the bar surface so it reads as sitting on the mark.
                Rectangle {
                    visible: root.troubled
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: -3
                    anchors.topMargin: -3
                    width: 8
                    height: 8
                    radius: 4
                    color: Theme.barSurface

                    Rectangle {
                        anchors.centerIn: parent
                        width: 5
                        height: 5
                        radius: 3
                        color: root.connection === "offline" ? Theme.barRedText : Theme.barAmber
                    }
                }
            }
            Text {
                id: serverName
                anchors.verticalCenter: parent.verticalCenter
                visible: RemoteServer.options.showLabel && RemoteServer.host !== "" && !root.compact
                text: RemoteServer.label
                width: Math.min(implicitWidth, Math.max(0, root.width - valueText.implicitWidth
                    - Theme.barIconSize - chipRow.spacing * 2 - 12))
                elide: Text.ElideRight
                textFormat: Text.PlainText
                font.family: root.bar ? root.bar.fontFamily : Theme.fontMenu
                font.pixelSize: Theme.typography.bar
                font.weight: Theme.weightMedium
                color: Qt.rgba(root.barInk.r, root.barInk.g, root.barInk.b, 0.74)
            }
            Text {
                id: valueText
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.compact
                text: RemoteServer.host ? RemoteServer.barValue : "Set up"
                font.family: root.bar ? root.bar.fontFamily : Theme.fontNumeric
                font.pixelSize: Theme.typography.bar
                font.weight: Theme.weightSemibold
                font.features: Theme.tabularNumberFeatures
                color: !RemoteServer.host ? Qt.rgba(root.barInk.r, root.barInk.g, root.barInk.b, 0.74)
                    : root.troubled || !RemoteServer.sample ? Qt.rgba(root.barInk.r, root.barInk.g, root.barInk.b, 0.55)
                    : root.level === "critical" ? Theme.barRedText
                    : root.level === "warn" ? Theme.barAmber : root.barInk

                Behavior on color {
                    ColorAnimation { duration: Theme.chipFadeDuration }
                }
            }
        }
    }

    Ui.KeyboardPanel {
        id: panel
        anchorItem: chip
        owner: root
        bar: root.bar
        open: root.opened
        focusTarget: keyCatcher
        contentWidth: panel.fittedContentWidth(dashboard.preferredWidth)
        contentHeight: panel.fittedContentHeight(dashboard.implicitHeight)

        Ui.PanelKeyCatcher {
            id: keyCatcher
            anchors.fill: parent
            onCloseRequested: {
                if (!dashboard.handleEscape())
                    root.close();
            }
            onTabRequested: direction => {
                Theme.keyboardModality = true;
                const next = keyCatcher.nextItemInFocusChain(direction > 0);
                if (next)
                    next.forceActiveFocus(direction > 0 ? Qt.TabFocusReason : Qt.BacktabFocusReason);
            }
            onTextKey: text => {
                if (text === "r" || text === "R")
                    RemoteServer.refresh();
            }

            Dashboard {
                id: dashboard
                anchors.fill: parent
                availableWidth: panel.availableCardWidth
                availableHeight: panel.availableCardHeight
                active: root.opened
            }
        }
    }

    onOpenedChanged: if (opened) Theme.keyboardModality = false

    Connections {
        target: RemoteServer
        function onSetupRequested() {
            dashboard.setupOpen = true;
            root.open();
        }
    }
}
