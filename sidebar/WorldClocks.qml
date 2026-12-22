import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Io
import "../services"

ColumnLayout {
    id: root
    spacing: 7
    property bool choosing: false
    property var availableZones: []
    property var times: ({})
    property var requestedZones: []
    readonly property var selectedZones: {
        try {
            const value = JSON.parse(Clock.worldZones)
            return Array.isArray(value) ? value.filter(zone => typeof zone === "string") : []
        } catch (e) { return [] }
    }
    readonly property var matches: {
        const query = search.text.trim().toLocaleLowerCase()
        return availableZones.filter(zone => selectedZones.indexOf(zone) === -1
            && (!query || zone.toLocaleLowerCase().replace(/_/g, " ").includes(query)))
    }

    function label(zone) { return zone.replace(/_/g, " ").replace(/\//g, " / ") }
    function add(zone) {
        Clock.worldZones = JSON.stringify(selectedZones.concat([zone]))
        search.text = ""
        choosing = false
    }
    function remove(zone) {
        Clock.worldZones = JSON.stringify(selectedZones.filter(item => item !== zone))
    }
    function refresh() {
        if (!clockProcess.running && selectedZones.length) {
            requestedZones = selectedZones.slice()
            clockProcess.command = ["sh", "-c", 'for zone do printf "%s|" "$zone"; TZ="$zone" LC_ALL=C date "+%H:%M|%I:%M %p"; done', "sh"].concat(selectedZones)
            clockProcess.running = true
        }
    }
    onSelectedZonesChanged: refresh()

    Process {
        id: clockProcess
        stdout: StdioCollector {
            onStreamFinished: {
                const result = {}
                for (const line of text.trim().split("\n")) {
                    const parts = line.split("|")
                    if (parts.length === 3) result[parts[0]] = [parts[1], parts[2]]
                }
                root.times = result
            }
        }
        onExited: function(code) {
            // Una selección puede cambiar mientras el proceso anterior termina.
            if (code === 0 && root.selectedZones.some(zone => root.requestedZones.indexOf(zone) === -1)) root.refresh()
        }
    }
    Process {
        command: ["sh", "-c", "if [ -r /usr/share/zoneinfo/zone.tab ]; then awk '!/^#/ && NF >= 3 {print $3}' /usr/share/zoneinfo/zone.tab; else timedatectl list-timezones 2>/dev/null; fi"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.availableZones = text.trim().split("\n").filter(zone => zone.indexOf("/") !== -1).sort()
        }
    }
    Timer {
        interval: 30000; repeat: true; triggeredOnStart: true
        running: UIState.calendarOpen
        onTriggered: root.refresh()
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.borderSep }
    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: "HORAS DEL MUNDO"
            color: Theme.fgMute; font.family: Theme.font; font.pixelSize: 10; font.bold: true
        }
        Controls.Button {
            id: addButton
            text: root.choosing ? "Cerrar" : "+ Añadir ciudad"
            onClicked: {
                root.choosing = !root.choosing
                if (root.choosing) search.forceActiveFocus()
                else search.text = ""
            }
            contentItem: Text {
                text: addButton.text; color: Theme.accent; font.family: Theme.font; font.pixelSize: 11
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle { radius: 6; color: addButton.hovered ? Theme.tintHover : "transparent" }
            implicitHeight: 26
            leftPadding: 6; rightPadding: 6
        }
    }
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 120)
        visible: root.selectedZones.length > 0
        clip: true
        model: root.selectedZones
        delegate: RowLayout {
            id: cityRow
            required property string modelData
            width: ListView.view.width; height: 30; spacing: 6
            Text {
                Layout.fillWidth: true
                text: root.label(cityRow.modelData); elide: Text.ElideRight
                color: Theme.fgDim; font.family: Theme.font; font.pixelSize: 11
            }
            Text {
                readonly property var formats: root.times[cityRow.modelData] || ["—", "—"]
                text: Clock.use24Hour ? formats[0] : formats[1].replace(/^0/, "")
                color: Theme.fg; font.family: Theme.font; font.pixelSize: 12; font.bold: true
            }
            Controls.Button {
                id: removeButton
                text: "×"
                Accessible.name: "Quitar " + cityRow.modelData
                onClicked: root.remove(cityRow.modelData)
                implicitWidth: 25; implicitHeight: 25; padding: 0
                contentItem: Text { text: removeButton.text; color: Theme.fgDim; font.pixelSize: 19; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                background: Rectangle { radius: 6; color: removeButton.hovered ? Theme.tintHover : "transparent" }
            }
        }
    }
    SettingsTextField {
        id: search
        Layout.fillWidth: true
        visible: root.choosing
        implicitHeight: 34
        topPadding: 6
        bottomPadding: 6
        verticalAlignment: TextInput.AlignVCenter
        placeholderText: "Buscar ciudad o región"
        font.pixelSize: 12
        onAccepted: if (root.matches.length) root.add(root.matches[0])
    }
    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 120)
        visible: root.choosing
        clip: true
        model: root.matches
        delegate: Controls.Button {
            id: zoneButton
            required property string modelData
            width: ListView.view.width; height: 29
            text: root.label(modelData)
            onClicked: root.add(modelData)
            contentItem: Text { text: zoneButton.text; color: Theme.fg; font.family: Theme.font; font.pixelSize: 11; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
            background: Rectangle { radius: 6; color: zoneButton.hovered ? Theme.tintHover : "transparent" }
        }
    }
    Text {
        visible: root.choosing && root.matches.length === 0
        Layout.fillWidth: true
        text: root.availableZones.length ? "No se encontraron ciudades." : "No se pudo cargar la lista de zonas horarias."
        wrapMode: Text.Wrap
        color: Theme.fgDim; font.family: Theme.font; font.pixelSize: 11
    }
}
