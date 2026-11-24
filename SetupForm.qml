pragma ComponentBehavior: Bound
import QtQuick
import qs.Ui as Ui
import "RemoteServerHelpers.js" as Helpers

// The SSH host and display name, inside the dashboard. The built-in widget
// asked for these in Settings; a plugin's settings dialog lists them too, but
// the first setup happens where the widget asked for it.
Column {
    id: root

    property bool active: false
    property bool cancellable: false
    property string problem: ""
    signal done()

    spacing: Theme.scaled(8)

    function load() {
        hostField.text = RemoteServer.host;
        labelField.text = RemoteServer.options.label;
        problem = "";
    }
    function submit() {
        const host = hostField.text.trim();
        if (!Helpers.validHost(host)) {
            problem = host === "" ? "Enter an SSH alias or user@hostname."
                : "Enter an SSH alias or user@hostname; set ports and options in ~/.ssh/config.";
            hostField.forceActiveFocus();
            return;
        }
        const label = labelField.text.trim().slice(0, 40);
        if (!RemoteServer.saveOptions({ host: host, label: label })) {
            problem = "Could not save. Make sure the widget is enabled, then try again.";
            return;
        }
        problem = "";
        done();
    }

    onActiveChanged: {
        if (active) {
            load();
            Qt.callLater(() => hostField.forceActiveFocus());
        }
    }

    Text {
        width: parent.width
        text: "SSH host"
        textFormat: Text.PlainText
        font.family: Theme.fontMenu
        font.pixelSize: Theme.typography.metadata
        font.weight: Theme.weightSemibold
        color: Theme.textMid
    }
    Ui.TextField {
        id: hostField
        width: parent.width
        placeholderText: "user@hostname or SSH alias"
        inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
        maximumLength: 254
        Accessible.name: "SSH host"
        onAccepted: root.submit()
    }
    Text {
        width: parent.width
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: "Uses your SSH config and keys. Connect once in a terminal to trust the host key."
        font.family: Theme.fontMenu
        font.pixelSize: Theme.typography.metadata
        color: Theme.textDim
    }
    Text {
        width: parent.width
        topPadding: Theme.scaled(4)
        text: "Display name (optional)"
        textFormat: Text.PlainText
        font.family: Theme.fontMenu
        font.pixelSize: Theme.typography.metadata
        font.weight: Theme.weightSemibold
        color: Theme.textMid
    }
    Ui.TextField {
        id: labelField
        width: parent.width
        placeholderText: "My server"
        maximumLength: 40
        Accessible.name: "Display name"
        onAccepted: root.submit()
    }
    Text {
        visible: root.problem !== ""
        width: parent.width
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: root.problem
        font.family: Theme.fontMenu
        font.pixelSize: Theme.typography.metadata
        color: Theme.redText
    }
    Row {
        anchors.right: parent.right
        spacing: Theme.scaled(8)

        ActionButton {
            visible: root.cancellable
            label: "Cancel"
            onTriggered: root.done()
        }
        ActionButton {
            label: "Connect"
            tint: Theme.accentText
            onTriggered: root.submit()
        }
    }
}
