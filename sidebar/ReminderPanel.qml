import QtQuick
import QtQuick.Layouts
import "../services"

// Calendar side tab: agenda for the selected day plus a reminder editor.
Item {
    id: root

    // Bound from CalendarState
    readonly property string dateStr: CalendarState.selectedDate
    readonly property var selDate: ReminderService.parseKey(dateStr)
    readonly property var dayRems: ReminderService.forDate(dateStr)
    readonly property string weekdayLabel: Qt.locale("es_ES").dayName(selDate.getDay(), Locale.ShortFormat).toUpperCase()
    readonly property string dateLabel: selDate.getDate() + " de " + Qt.locale("es_ES").monthName(selDate.getMonth(), Locale.LongFormat)
    readonly property var colorKeys: ReminderService.colorKeys

    // View state and editor draft
    property string view: "list"        // "list" | "edit"
    property string editingId: ""
    property string titleV: ""
    property string noteV: ""
    property int hourV: 9
    property int minuteV: 0
    property bool alldayV: false
    property bool alarmV: true
    property string repeatV: "none"
    property int repeatIntervalV: 1
    property string colorV: "accent"

    readonly property string timeStr: root.pad(hourV) + ":" + root.pad(minuteV)
    function pad(n) { return (n < 10 ? "0" : "") + n }
    function stepMinute(delta) {
        const total = (hourV * 60 + minuteV + delta + 1440) % 1440
        hourV = Math.floor(total / 60)
        minuteV = total % 60
    }

    function repeatLabel(r, interval) {
        const n = Math.max(1, Number(interval) || 1)
        switch (r) {
        case "daily":   return n === 1 ? "Cada día" : "Cada " + n + " días"
        case "weekly":  return n === 1 ? "Cada semana" : "Cada " + n + " semanas"
        case "monthly": return n === 1 ? "Cada mes" : "Cada " + n + " meses"
        case "yearly":  return n === 1 ? "Cada año" : "Cada " + n + " años"
        default:        return ""
        }
    }

    onDateStrChanged: { root.view = "list"; root.editingId = "" }

    function openEditor(ev) {
        root.editingId = ev ? ev.id : ""
        root.titleV = ev ? ev.title : ""
        root.noteV  = ev ? ev.note : ""
        root.alldayV = ev ? !!ev.allday : false
        root.alarmV  = ev ? !!ev.alarm : true
        root.repeatV = ev ? (ev.repeat || "none") : "none"
        root.repeatIntervalV = ev ? Math.max(1, Math.floor(Number(ev.repeatInterval) || 1)) : 1
        repeatIntervalInput.text = String(root.repeatIntervalV)
        root.colorV  = ev ? (ev.color || "accent") : "accent"
        let h = 9, m = 0
        if (ev && !ev.allday && ev.time) {
            const t = ev.time.split(":")
            h = parseInt(t[0], 10) || 0
            m = parseInt(t[1], 10) || 0
        }
        root.hourV = h
        root.minuteV = m
        titleIn.text = root.titleV
        noteIn.text = root.noteV
        root.view = "edit"
    }

    function saveReminder() {
        if (root.titleV.trim() === "") return
        const data = {
            title: root.titleV.trim(),
            note: root.noteV.trim(),
            time: root.alldayV ? "" : root.timeStr,
            allday: root.alldayV,
            alarm: root.alarmV,
            repeat: root.repeatV,
            repeatInterval: root.repeatIntervalV,
            color: root.colorV
        }
        if (root.editingId !== "") {
            ReminderService.updateReminder(root.editingId, data)   // keeps the recurrence anchored to its start date
        } else {
            data.date = root.dateStr
            ReminderService.addReminder(data)
        }
        root.view = "list"
        root.editingId = ""
    }

    // Stepper button
    component StepperBtn: Rectangle {
        id: stb
        property string glyph
        signal activated()
        width: 24
        height: 24
        radius: 6
        color: stbMa.containsMouse ? Theme.tintHover : Theme.tintSoft
        Behavior on color { ColorAnimation { duration: 120 } }

        Text {
            anchors.centerIn: parent
            text: stb.glyph
            color: Theme.fgDim
            font.family: Theme.font
            font.pixelSize: 14
            font.bold: true
        }
        MouseArea {
            id: stbMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: stb.activated()
        }
    }

    // Android-style switch
    component SwToggle: Rectangle {
        id: tgl
        property string label
        property bool checked: false
        signal activated()
        height: 38
        radius: 10
        color: Theme.bgInput
        border.width: 1
        border.color: tgl.checked
            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5)
            : Theme.borderCard
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 6
            Text {
                text: tgl.label
                color: tgl.checked ? Theme.fg : Theme.fgDim
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: tgl.checked
                elide: Text.ElideRight
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                width: 26
                height: 14
                radius: 7
                color: tgl.checked ? Theme.accent : Theme.fgSubtle
                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    x: tgl.checked ? parent.width - width - 2 : 2
                    y: 2
                    width: 10
                    height: 10
                    radius: 5
                    color: Theme.onAccent
                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: tgl.activated()
        }
    }

    ColumnLayout {
        id: contentCol
        anchors.fill: parent
        spacing: 10

        // Header: selected date
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ColumnLayout {
                spacing: 1
                Text {
                    text: root.weekdayLabel + "  ·  " + root.dayRems.length + (root.dayRems.length === 1 ? " recordatorio" : " recordatorios")
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                }
                Text {
                    text: root.dateLabel
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontLg
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.maximumWidth: 210
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                width: 28
                height: 28
                radius: 8
                color: closeMa.containsMouse ? Theme.tintHover : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "󰅂"
                    color: Theme.fgDim
                    font.family: Theme.font
                    font.pixelSize: 16
                }
                MouseArea {
                    id: closeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: CalendarState.clearSelection()
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderSep }

        // Agenda view
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.view === "list"

            // New reminder button
            Rectangle {
                id: newBtn
                z: 2
                anchors.left: parent.left
                anchors.right: parent.right
                height: 32
                radius: 8
                color: newMa.containsMouse
                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)
                    : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                border.color: Theme.accent
                border.width: 1
                Behavior on color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: "󰐕  Nuevo recordatorio"
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSm
                    font.bold: true
                }
                MouseArea {
                    id: newMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openEditor(null)
                }
            }

            // Day list
            Flickable {
                id: listFlick
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: newBtn.bottom
                anchors.topMargin: 10
                anchors.bottom: parent.bottom
                clip: true
                visible: root.dayRems.length > 0
                contentWidth: width
                contentHeight: listCol.implicitHeight + 8

                ColumnLayout {
                    id: listCol
                    width: listFlick.width
                    spacing: 8

                    Repeater {
                        model: root.dayRems

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.max(46, remCol.implicitHeight + 18)
                            radius: 10
                            color: remMa.containsMouse ? Theme.bgCardHover : Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderCard
                            Behavior on color { ColorAnimation { duration: 150 } }

                            MouseArea {
                                id: remMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openEditor(modelData)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 10

                                // Color chip
                                Rectangle {
                                    Layout.preferredWidth: 4
                                    Layout.fillHeight: true
                                    radius: 2
                                    color: ReminderService.reminderColor(modelData.color)
                                }

                                ColumnLayout {
                                    id: remCol
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text {
                                            text: modelData.title !== "" ? modelData.title : "(sin título)"
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: Theme.fontMd
                                            font.bold: true
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Text {
                                            visible: !!modelData.alarm
                                            text: "󰂚"
                                            color: Theme.gold
                                            font.family: Theme.font
                                            font.pixelSize: 14
                                        }
                                    }

                                    Text {
                                        text: (modelData.allday ? "Todo el día" : "󰥔 " + (modelData.time || ""))
                                              + (root.repeatLabel(modelData.repeat, modelData.repeatInterval) !== "" ? "  ·  " + root.repeatLabel(modelData.repeat, modelData.repeatInterval) : "")
                                              + (modelData.note !== "" ? "  ·  󰯦" : "")
                                        color: modelData.allday ? Theme.fgMute : Theme.fgDim
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontXs
                                    }

                                    Text {
                                        visible: modelData.note !== ""
                                        text: modelData.note
                                        color: Theme.fgMute
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontXs
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        maximumLineCount: 1
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Empty state
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8
                visible: root.dayRems.length === 0

                Text {
                    text: "󰃭"
                    color: Theme.fgSubtle
                    font.family: Theme.font
                    font.pixelSize: 34
                    Layout.alignment: Qt.AlignHCenter
                }
                Text {
                    text: "Sin recordatorios"
                    color: Theme.fgMute
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSm
                    font.bold: true
                    Layout.alignment: Qt.AlignHCenter
                }
                Text {
                    text: "Selecciona otra fecha o crea uno nuevo"
                    color: Theme.fgSubtle
                    font.family: Theme.font
                    font.pixelSize: Theme.fontXs
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }

        // Editor view
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.view === "edit"

            Flickable {
                id: editFlick
                anchors.fill: parent
                clip: true
                contentWidth: width
                contentHeight: editCol.implicitHeight + 8

                ColumnLayout {
                    id: editCol
                    width: editFlick.width
                    spacing: 12

                    // Editor header
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: root.editingId !== "" ? "Editar recordatorio" : "Nuevo recordatorio"
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: Theme.fontMd
                            font.bold: true
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            visible: root.editingId !== ""
                            width: 28
                            height: 28
                            radius: 8
                            color: delMa.containsMouse
                                ? Qt.rgba(Theme.rose.r, Theme.rose.g, Theme.rose.b, 0.16)
                                : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: "󰆴"
                                color: Theme.rose
                                font.family: Theme.font
                                font.pixelSize: 15
                            }
                            MouseArea {
                                id: delMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ReminderService.removeReminder(root.editingId)
                                    root.view = "list"
                                    root.editingId = ""
                                }
                            }
                        }
                    }

                    // Title
                    Text { text: "TÍTULO"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: Theme.fontXs; font.bold: true }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 34
                        radius: 8
                        color: Theme.bgInput
                        border.width: 1
                        border.color: titleIn.activeFocus ? Theme.borderFocus : Theme.borderCard
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        TextInput {
                            id: titleIn
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: Theme.fontMd
                            clip: true
                            selectByMouse: true
                            onTextEdited: root.titleV = text
                        }
                        // Placeholder
                        Text {
                            visible: root.titleV === ""
                            text: "p. ej. Reunión con el equipo"
                            color: Theme.fgSubtle
                            font.family: Theme.font
                            font.pixelSize: Theme.fontMd
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    // Note
                    Text { text: "NOTA (OPCIONAL)"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: Theme.fontXs; font.bold: true }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 56
                        radius: 8
                        color: Theme.bgInput
                        border.width: 1
                        border.color: noteIn.activeFocus ? Theme.borderFocus : Theme.borderCard
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        TextEdit {
                            id: noteIn
                            anchors.fill: parent
                            anchors.margins: 8
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSm
                            wrapMode: TextEdit.Wrap
                            clip: true
                            selectByMouse: true
                            onTextChanged: root.noteV = text
                        }
                        // Placeholder
                        Text {
                            visible: root.noteV === ""
                            text: "Detalles del recordatorio…"
                            color: Theme.fgSubtle
                            font.family: Theme.font
                            font.pixelSize: Theme.fontSm
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.top: parent.top
                            anchors.topMargin: 8
                        }
                    }

                    // All-day / alarm switches
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        SwToggle {
                            label: "Todo el día"
                            Layout.fillWidth: true
                            checked: root.alldayV
                            onActivated: root.alldayV = !root.alldayV
                        }
                        SwToggle {
                            label: "Alarma"
                            Layout.fillWidth: true
                            checked: root.alarmV
                            onActivated: root.alarmV = !root.alarmV
                        }
                    }

                    // Time
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: !root.alldayV

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text { text: "HORAS"; color: Theme.fgSubtle; font.family: Theme.font; font.pixelSize: 9; font.bold: true }
                                RowLayout {
                                    spacing: 6
                                    StepperBtn {
                                        glyph: "−"
                                        onActivated: root.hourV = (root.hourV + 23) % 24
                                    }
                                    TextInput {
                                        id: hourInput
                                        Layout.preferredWidth: 30
                                        horizontalAlignment: TextInput.AlignHCenter
                                        text: root.pad(root.hourV)
                                        color: Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontLg
                                        font.bold: true
                                        selectByMouse: true
                                        maximumLength: 2
                                        inputMethodHints: Qt.ImhDigitsOnly
                                        validator: IntValidator { bottom: 0; top: 23 }
                                        onTextEdited: {
                                            if (text === "") return
                                            root.hourV = parseInt(text, 10)
                                            if (text.length === 2 && acceptableInput) minuteInput.forceActiveFocus()
                                        }
                                        onActiveFocusChanged: {
                                            if (!activeFocus) text = root.pad(root.hourV)
                                            else Qt.callLater(function() { if (hourInput.activeFocus) hourInput.selectAll() })
                                        }
                                        Keys.onUpPressed: { root.hourV = (root.hourV + 1) % 24; text = root.pad(root.hourV); selectAll() }
                                        Keys.onDownPressed: { root.hourV = (root.hourV + 23) % 24; text = root.pad(root.hourV); selectAll() }
                                        Connections { target: root; function onHourVChanged() { if (!hourInput.activeFocus) hourInput.text = root.pad(root.hourV) } }
                                    }
                                    StepperBtn {
                                        glyph: "+"
                                        onActivated: root.hourV = (root.hourV + 1) % 24
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text { text: "MINUTOS"; color: Theme.fgSubtle; font.family: Theme.font; font.pixelSize: 9; font.bold: true }
                                RowLayout {
                                    spacing: 6
                                    StepperBtn {
                                        glyph: "−"
                                        onActivated: root.stepMinute(-1)
                                    }
                                    TextInput {
                                        id: minuteInput
                                        Layout.preferredWidth: 30
                                        horizontalAlignment: TextInput.AlignHCenter
                                        text: root.pad(root.minuteV)
                                        color: Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: Theme.fontLg
                                        font.bold: true
                                        selectByMouse: true
                                        maximumLength: 2
                                        inputMethodHints: Qt.ImhDigitsOnly
                                        validator: IntValidator { bottom: 0; top: 59 }
                                        onTextEdited: if (text !== "") root.minuteV = parseInt(text, 10)
                                        onActiveFocusChanged: {
                                            if (!activeFocus) text = root.pad(root.minuteV)
                                            else Qt.callLater(function() { if (minuteInput.activeFocus) minuteInput.selectAll() })
                                        }
                                        Keys.onUpPressed: { root.stepMinute(1); text = root.pad(root.minuteV); selectAll() }
                                        Keys.onDownPressed: { root.stepMinute(-1); text = root.pad(root.minuteV); selectAll() }
                                        Connections { target: root; function onMinuteVChanged() { if (!minuteInput.activeFocus) minuteInput.text = root.pad(root.minuteV) } }
                                    }
                                    StepperBtn {
                                        glyph: "+"
                                        onActivated: root.stepMinute(1)
                                    }
                                }
                            }
                        }
                    }

                    // Repeat
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        SwToggle {
                            Layout.fillWidth: true
                            label: "Repetir"
                            checked: root.repeatV !== "none"
                            onActivated: root.repeatV = checked ? "none" : "daily"
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            visible: root.repeatV !== "none"
                            spacing: 8
                            Text { text: "Cada"; color: Theme.fgDim; font.family: Theme.font; font.pixelSize: Theme.fontSm }
                            Rectangle {
                                Layout.preferredWidth: 52
                                implicitHeight: 30
                                radius: 7
                                color: Theme.bgInput
                                border.width: 1
                                border.color: repeatIntervalInput.activeFocus ? Theme.borderFocus : Theme.borderCard
                                TextInput {
                                    id: repeatIntervalInput
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    text: "1"
                                    horizontalAlignment: TextInput.AlignHCenter
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: Theme.fontSm
                                    selectByMouse: true
                                    maximumLength: 3
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    validator: IntValidator { bottom: 1; top: 999 }
                                    onTextEdited: if (acceptableInput) root.repeatIntervalV = parseInt(text, 10)
                                    onActiveFocusChanged: {
                                        if (!activeFocus) text = String(root.repeatIntervalV)
                                        else Qt.callLater(function() { if (repeatIntervalInput.activeFocus) repeatIntervalInput.selectAll() })
                                    }
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.repeatV === "daily" ? (root.repeatIntervalV === 1 ? "día" : "días")
                                    : root.repeatV === "weekly" ? (root.repeatIntervalV === 1 ? "semana" : "semanas")
                                    : root.repeatV === "monthly" ? (root.repeatIntervalV === 1 ? "mes" : "meses")
                                    : (root.repeatIntervalV === 1 ? "año" : "años")
                                color: Theme.fgDim; font.family: Theme.font; font.pixelSize: Theme.fontSm
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: root.repeatV !== "none"

                            Repeater {
                                model: [["daily", "Día"], ["weekly", "Semana"], ["monthly", "Mes"], ["yearly", "Año"]]

                                Rectangle {
                                    width: repTxt.implicitWidth + 18
                                    height: 24
                                    radius: 12
                                    color: root.repeatV === modelData[0]
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                        : "transparent"
                                    border.width: 1
                                    border.color: Theme.borderCard
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    Text {
                                        id: repTxt
                                        anchors.centerIn: parent
                                        text: modelData[1]
                                        color: root.repeatV === modelData[0] ? Theme.accent : Theme.fgMute
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                        font.bold: root.repeatV === modelData[0]
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.repeatV = modelData[0]
                                    }
                                }
                            }
                        }
                    }

                    // Color
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text { text: "COLOR"; color: Theme.fgMute; font.family: Theme.font; font.pixelSize: Theme.fontXs; font.bold: true }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Repeater {
                                model: root.colorKeys

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 10
                                    color: ReminderService.reminderColor(modelData)
                                    border.width: 2
                                    border.color: root.colorV === modelData ? Theme.fg : Theme.shadow
                                    Behavior on border.color { ColorAnimation { duration: 120 } }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.colorV = modelData
                                    }
                                }
                            }
                            Item { Layout.fillWidth: true }
                        }
                    }

                    // Actions
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            height: 32
                            radius: 8
                            color: cancelMa.containsMouse ? Theme.bgCardHover : Theme.bgCard
                            border.width: 1
                            border.color: Theme.borderCard
                            Text {
                                anchors.centerIn: parent
                                text: "Cancelar"
                                color: Theme.fgDim
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSm
                                font.bold: true
                            }
                            MouseArea {
                                id: cancelMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { root.view = "list"; root.editingId = "" }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 32
                            radius: 8
                            enabled: root.titleV.trim() !== ""
                            opacity: root.titleV.trim() === "" ? 0.35 : 1
                            color: saveMa.containsMouse ? Qt.darker(Theme.accent, 1.12) : Theme.accent
                            Text {
                                anchors.centerIn: parent
                                text: root.editingId !== "" ? "Guardar" : "Añadir"
                                color: Theme.onAccent
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSm
                                font.bold: true
                            }
                            MouseArea {
                                id: saveMa
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: parent.enabled
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.saveReminder()
                            }
                        }
                    }
                }
            }
        }
    }
}
