import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import "components"

ApplicationWindow {
    id: root

    visible: true
    width: 1440
    height: 940
    minimumWidth: 680
    minimumHeight: 620
    title: "Roblox Script Exporter"
    color: "#0c1420"

    property bool organizedFolders: true
    property bool autoUpload: false
    property bool compressUpload: true
    property string exportFolderName: ""
    readonly property bool wideLayout: width >= 1120

    function exportMode(mode) {
        if (controller.sourcePath.length === 0)
            return
        controller.requestExport(
            mode,
            controller.sourcePath,
            controller.outputPath,
            controller.driveFolderPath,
            root.exportFolderName,
            organizedFolders,
            autoUpload,
            compressUpload
        )
    }

    function exportButtonText(mode, label) {
        if (controller.activeExportMode !== mode)
            return label
        if (controller.operationState === "running")
            return "Exporting…"
        if (controller.operationState === "cancelling")
            return "Cancelling…"
        if (controller.operationState === "completed")
            return "Completed"
        if (controller.operationState === "failed")
            return "Failed"
        return label
    }

    function exportButtonKind(mode, defaultKind) {
        if (controller.activeExportMode !== mode)
            return defaultKind
        if (controller.operationState === "completed")
            return "success"
        if (controller.operationState === "failed")
            return "failed"
        return defaultKind
    }

    header: ToolBar {
        height: 72
        background: Rectangle {
            color: "#111c2a"
            border.color: "#1d2c3c"
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 24
            anchors.rightMargin: 20
            spacing: 14

            Image {
                source: Qt.resolvedUrl("logo.png")
                sourceSize.width: 48
                sourceSize.height: 48
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            ColumnLayout {
                spacing: 1
                Layout.fillWidth: true
                Label {
                    text: "ROBLOX SCRIPT EXPORTER"
                    color: "#edf5fb"
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                Label {
                    text: "Place file extraction dashboard"
                    color: "#8397a9"
                    font.pixelSize: 12
                }
            }

            Rectangle {
                radius: 11
                color: controller.operationState === "failed" ? "#39232a"
                       : controller.operationState === "completed" ? "#17392f"
                       : controller.busy ? "#163747" : "#1c2b39"
                border.color: controller.operationState === "failed" ? "#a95357"
                              : controller.operationState === "completed" ? "#39886e"
                              : controller.busy ? "#2d91ad" : "#33485a"
                implicitWidth: statusLabel.implicitWidth + 22
                implicitHeight: 30

                Label {
                    id: statusLabel
                    anchors.centerIn: parent
                    text: controller.operationState === "running" ? "RUNNING"
                          : controller.operationState === "cancelling" ? "CANCELLING"
                          : controller.operationState === "completed" ? "COMPLETED"
                          : controller.operationState === "failed" ? "FAILED" : "READY"
                    color: controller.operationState === "failed" ? "#ff9a9a"
                           : controller.operationState === "completed" ? "#83e1bd"
                           : controller.busy ? "#80d9ee" : "#a8bac9"
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }
            }

            ActionButton {
                text: "History"
                kind: "secondary"
                onClicked: historyDialog.open()
            }
            ActionButton {
                text: "Settings"
                kind: "secondary"
                onClicked: {
                    settingsOrganized.checked = root.organizedFolders
                    settingsUpload.checked = root.autoUpload
                    settingsCompress.checked = root.compressUpload
                    settingsDialog.open()
                }
            }
            ActionButton {
                text: "Save & Exit"
                kind: "secondary"
                enabled: !controller.busy && controller.driveConnectionState !== "connecting"
                onClicked: controller.saveAndExit(root.organizedFolders, root.autoUpload, root.compressUpload)
            }
        }
    }

    ScrollView {
        id: pageScroll
        anchors.fill: parent
        clip: true
        contentWidth: availableWidth
        ScrollBar.vertical.policy: ScrollBar.AsNeeded

        ColumnLayout {
            x: 20
            width: Math.max(0, pageScroll.availableWidth - 40)
            spacing: 18

            GridLayout {
                Layout.fillWidth: true
                Layout.topMargin: 20
                columns: root.wideLayout ? 2 : 1
                columnSpacing: 18
                rowSpacing: 18

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: root.wideLayout ? 490 : 0
                    Layout.alignment: Qt.AlignTop
                    spacing: 14

                    SectionCard {
                        Layout.fillWidth: true
                        title: "01   Source place"
                        subtitle: "Choose the Roblox place file to extract."

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 9
                            TextField {
                                Layout.fillWidth: true
                                text: controller.sourcePath
                                readOnly: true
                                placeholderText: "Select an .rbxl or .rbxlx file"
                                selectByMouse: true
                                background: Rectangle {
                                    color: "#0d1723"
                                    radius: 8
                                    border.color: parent.activeFocus ? "#30b9d1" : "#293b4e"
                                }
                            }
                            ActionButton {
                                text: "Browse"
                                kind: "secondary"
                                onClicked: controller.chooseSourceFile()
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: "Your original place file is not modified."
                            color: "#8195a8"
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                        }
                    }

                    SectionCard {
                        Layout.fillWidth: true
                        title: "02   Output directory"
                        subtitle: "Choose where extracted files will be written."

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 9
                            TextField {
                                Layout.fillWidth: true
                                text: controller.outputPath
                                readOnly: true
                                placeholderText: "Select an output folder"
                                selectByMouse: true
                                background: Rectangle {
                                    color: "#0d1723"
                                    radius: 8
                                    border.color: parent.activeFocus ? "#30b9d1" : "#293b4e"
                                }
                            }
                            ActionButton {
                                text: "Browse"
                                kind: "secondary"
                                onClicked: controller.chooseOutputFolder()
                            }
                        }
                        TextField {
                            Layout.fillWidth: true
                            text: root.exportFolderName
                            placeholderText: "Export folder name (optional; blank uses the place name)"
                            selectByMouse: true
                            onTextEdited: root.exportFolderName = text
                            background: Rectangle {
                                color: "#0d1723"
                                radius: 8
                                border.color: parent.activeFocus ? "#30b9d1" : "#293b4e"
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: controller.outputPath.length > 0
                                  ? controller.outputPath
                                  : "No override selected; the backend may use its default output folder."
                            color: "#8195a8"
                            font.pixelSize: 11
                            elide: Text.ElideMiddle
                        }
                    }

                    SectionCard {
                        Layout.fillWidth: true
                        title: "03   Export options"
                        subtitle: "Select the data to extract from this place."

                        CheckBox {
                            id: organizedCheck
                            text: "Organize results into folders"
                            checked: root.organizedFolders
                            onToggled: root.organizedFolders = checked
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 9
                            rowSpacing: 9

                            ActionButton {
                                Layout.fillWidth: true
                                text: root.exportButtonText("scripts", "Export Scripts")
                                kind: root.exportButtonKind("scripts", "secondary")
                                enabled: controller.sourcePath.length > 0 && !controller.busy
                                onClicked: root.exportMode("scripts")
                            }
                            ActionButton {
                                Layout.fillWidth: true
                                text: root.exportButtonText("objects", "Export Objects")
                                kind: root.exportButtonKind("objects", "secondary")
                                enabled: controller.sourcePath.length > 0 && !controller.busy
                                onClicked: root.exportMode("objects")
                            }
                            ActionButton {
                                Layout.fillWidth: true
                                text: root.exportButtonText("models", "Export Models")
                                kind: root.exportButtonKind("models", "secondary")
                                enabled: controller.sourcePath.length > 0 && !controller.busy
                                onClicked: root.exportMode("models")
                            }
                            ActionButton {
                                Layout.fillWidth: true
                                text: root.exportButtonText("all", "Export All")
                                kind: root.exportButtonKind("all", "primary")
                                enabled: controller.sourcePath.length > 0 && !controller.busy
                                onClicked: root.exportMode("all")
                            }
                        }

                        ActionButton {
                            Layout.fillWidth: true
                            visible: controller.busy
                            text: "Cancel operation"
                            kind: "danger"
                            enabled: controller.canCancel
                            onClicked: controller.cancelOperation()
                        }
                    }

                    SectionCard {
                        Layout.fillWidth: true
                        title: "04   Google Drive backup"
                        subtitle: "Sign in with Google to browse folders and upload exports."

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 42
                                radius: 8
                                color: controller.driveConnectionState === "connected" ? "#142f31"
                                       : controller.driveConnectionState === "failed" ? "#38232a" : "#111e2a"
                                border.color: controller.driveConnectionState === "connected" ? "#28675d"
                                              : controller.driveConnectionState === "failed" ? "#78434b" : "#2b3d4f"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8
                                    Rectangle {
                                        width: 7
                                        height: 7
                                        radius: 4
                                        color: controller.driveConnectionState === "connected" ? "#55d5a5"
                                               : controller.driveConnectionState === "failed" ? "#ed777b" : "#718396"
                                    }
                                    Label {
                                        Layout.fillWidth: true
                                        text: controller.driveConnectionState === "connected" ? "Connected"
                                              : controller.driveConnectionState === "connecting" ? "Connecting…"
                                              : controller.driveConnectionState === "failed" ? "Connection failed"
                                              : controller.driveConnectionState === "disconnected" ? "Disconnected"
                                              : "Status unavailable"
                                        color: "#c5d3df"
                                        font.pixelSize: 12
                                    }
                                }
                            }
                            ActionButton {
                                text: controller.driveConnectionState === "connected" ? "Reconnect"
                                      : controller.driveConnectionState === "connecting" ? "Connecting…"
                                      : "Connect"
                                kind: "secondary"
                                enabled: controller.driveConnectionState !== "connecting"
                                onClicked: controller.connectDrive()
                            }
                            ActionButton {
                                text: "Refresh"
                                kind: "secondary"
                                enabled: controller.driveConnectionState !== "connecting"
                                onClicked: controller.refreshDrive()
                            }
                            ActionButton {
                                text: "Disconnect"
                                kind: "secondary"
                                enabled: controller.driveConnected
                                onClicked: controller.disconnectDrive()
                            }
                        }

                        TextField {
                            Layout.fillWidth: true
                            text: controller.driveEmail
                            placeholderText: "Gmail address (optional account hint)"
                            inputMethodHints: Qt.ImhEmailCharactersOnly
                            onEditingFinished: controller.setDriveEmail(text)
                            background: Rectangle {
                                color: "#0d1723"
                                radius: 8
                                border.color: "#293b4e"
                            }
                        }
                        TextField {
                            Layout.fillWidth: true
                            text: controller.driveClientId
                            placeholderText: "Google OAuth Desktop client ID"
                            onEditingFinished: controller.setDriveClientId(text)
                            background: Rectangle {
                                color: "#0d1723"
                                radius: 8
                                border.color: "#293b4e"
                            }
                        }
                        TextField {
                            Layout.fillWidth: true
                            text: controller.driveClientSecret
                            placeholderText: "Google OAuth Desktop client secret"
                            echoMode: TextInput.Password
                            onEditingFinished: controller.setDriveClientSecret(text)
                            background: Rectangle {
                                color: "#0d1723"
                                radius: 8
                                border.color: "#293b4e"
                            }
                        }

                        Switch {
                            id: uploadSwitch
                            Layout.fillWidth: true
                            text: "Automatically upload completed exports"
                            checked: root.autoUpload
                            onToggled: root.autoUpload = checked
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            TextField {
                                Layout.fillWidth: true
                                text: controller.driveFolderName
                                readOnly: true
                                placeholderText: "No Drive folder selected"
                                background: Rectangle {
                                    color: "#0d1723"
                                    radius: 8
                                    border.color: "#293b4e"
                                }
                            }
                            ActionButton {
                                text: "Choose folder"
                                kind: "secondary"
                                enabled: controller.driveConnected
                                onClicked: controller.chooseDriveFolder()
                            }
                        }
                        TextField {
                            id: driveUploadName
                            Layout.fillWidth: true
                            placeholderText: "Drive item name (optional; blank keeps the original name)"
                            selectByMouse: true
                            background: Rectangle {
                                color: "#0d1723"
                                radius: 8
                                border.color: parent.activeFocus ? "#30b9d1" : "#293b4e"
                            }
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 3
                            columnSpacing: 8
                            ActionButton {
                                Layout.fillWidth: true
                                text: "Upload folder"
                                kind: "secondary"
                                enabled: controller.driveConnected && controller.driveFolderName.length > 0 && !controller.busy
                                onClicked: controller.uploadDriveFolder(driveUploadName.text)
                            }
                            ActionButton {
                                Layout.fillWidth: true
                                text: "Upload file"
                                kind: "secondary"
                                enabled: controller.driveConnected && controller.driveFolderName.length > 0 && !controller.busy
                                onClicked: controller.uploadDriveFile(driveUploadName.text)
                            }
                            ActionButton {
                                Layout.fillWidth: true
                                text: "Zip folder & upload"
                                kind: "secondary"
                                enabled: controller.driveConnected && controller.driveFolderName.length > 0 && !controller.busy
                                onClicked: controller.zipDriveFolder(driveUploadName.text)
                            }
                        }
                        CheckBox {
                            id: compressCheck
                            text: "Compress backup before upload"
                            checked: root.compressUpload
                            onToggled: root.compressUpload = checked
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: root.wideLayout ? 700 : 0
                    Layout.alignment: Qt.AlignTop
                    spacing: 14

                    SectionCard {
                        Layout.fillWidth: true
                        title: "Export summary"
                        subtitle: "Counts and transfer status reported by the backend."

                        GridLayout {
                            Layout.fillWidth: true
                            columns: root.wideLayout ? 3 : 2
                            columnSpacing: 10
                            rowSpacing: 10

                            MetricCard {
                                Layout.fillWidth: true
                                title: "Scripts"
                                value: controller.scriptsCount >= 0 ? controller.scriptsCount.toLocaleString() : "—"
                                tint: "#39c5dc"
                            }
                            MetricCard {
                                Layout.fillWidth: true
                                title: "Objects"
                                value: controller.objectsCount >= 0 ? controller.objectsCount.toLocaleString() : "—"
                                tint: "#f0a267"
                            }
                            MetricCard {
                                Layout.fillWidth: true
                                title: "Models"
                                value: controller.modelsCount >= 0 ? controller.modelsCount.toLocaleString() : "—"
                                tint: "#8da9ff"
                            }
                            MetricCard {
                                Layout.fillWidth: true
                                title: "Processed data"
                                value: controller.processedData.length > 0 ? controller.processedData : "—"
                                tint: "#82d8b7"
                            }
                            MetricCard {
                                Layout.fillWidth: true
                                title: "Drive upload"
                                value: controller.uploadProgress >= 0 ? controller.uploadProgress + "%" : "—"
                                tint: "#f0a267"
                            }
                        }

                        ProgressBar {
                            Layout.fillWidth: true
                            visible: controller.uploadProgress >= 0
                            from: 0
                            to: 100
                            value: Math.max(0, controller.uploadProgress)
                        }
                        Label {
                            Layout.fillWidth: true
                            visible: controller.uploadProgress < 0
                            text: "Upload progress will appear when reported by the backend."
                            color: "#8195a8"
                            font.pixelSize: 11
                        }
                    }

                    SectionCard {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.wideLayout ? 600 : 500
                        title: "Process log"
                        subtitle: "Live messages from the export and backup services."

                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                Layout.fillWidth: true
                                text: controller.logEntries.length + " messages"
                                color: "#8297aa"
                                font.pixelSize: 11
                            }
                            ActionButton {
                                text: "Clear log"
                                kind: "secondary"
                                enabled: controller.logEntries.length > 0
                                onClicked: controller.clearLog()
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 280
                            radius: 9
                            color: "#09111b"
                            border.color: "#223345"
                            clip: true

                            ListView {
                                id: logList
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 5
                                clip: true
                                model: controller.logEntries
                                ScrollBar.vertical: ScrollBar { }
                                onCountChanged: Qt.callLater(function() {
                                    if (logList.count > 0)
                                        logList.positionViewAtEnd()
                                })

                                delegate: Rectangle {
                                    required property var modelData
                                    width: logList.width
                                    height: Math.max(34, logMessage.implicitHeight + 14)
                                    radius: 5
                                    color: "#0e1925"
                                    border.color: "#172635"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 9
                                        anchors.rightMargin: 9
                                        spacing: 9

                                        TextEdit {
                                            Layout.preferredWidth: 58
                                            text: modelData.time
                                            readOnly: true
                                            selectByMouse: true
                                            color: "#6d8294"
                                            font.family: "Consolas"
                                            font.pixelSize: 10
                                            wrapMode: TextEdit.NoWrap
                                        }
                                        TextEdit {
                                            Layout.preferredWidth: 68
                                            text: modelData.level
                                            readOnly: true
                                            selectByMouse: true
                                            color: modelData.level === "ERROR" ? "#ff858a"
                                                   : modelData.level === "WARNING" ? "#ffc273"
                                                   : modelData.level === "SUCCESS" ? "#68d6a8" : "#58c9df"
                                            font.family: "Consolas"
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            wrapMode: TextEdit.NoWrap
                                        }
                                        TextEdit {
                                            id: logMessage
                                            Layout.fillWidth: true
                                            text: modelData.message
                                            readOnly: true
                                            selectByMouse: true
                                            color: "#bdcad5"
                                            font.family: "Consolas"
                                            font.pixelSize: 11
                                            wrapMode: TextEdit.Wrap
                                        }
                                    }
                                }

                                Label {
                                    anchors.centerIn: parent
                                    width: parent.width - 36
                                    visible: logList.count === 0
                                    text: "No process messages yet.\nBackend log events will appear here."
                                    horizontalAlignment: Text.AlignHCenter
                                    color: "#6f8294"
                                    font.pixelSize: 12
                                    lineHeight: 1.4
                                    wrapMode: Text.Wrap
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            ActionButton {
                                Layout.fillWidth: true
                                text: "Open output folder"
                                kind: "secondary"
                                enabled: controller.outputPath.length > 0
                                onClicked: controller.openOutputFolder()
                            }
                            ActionButton {
                                Layout.fillWidth: true
                                text: "Open Drive folder"
                                kind: "secondary"
                                enabled: controller.driveOpenFolderAvailable
                                onClicked: controller.openDriveFolder()
                            }
                        }
                    }
                }
            }

            Item {
                Layout.preferredHeight: 2
                Layout.bottomMargin: 18
            }
        }
    }

    footer: ToolBar {
        height: 32
        background: Rectangle {
            color: "#101a27"
            border.color: "#1d2a39"
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            Label {
                Layout.fillWidth: true
                text: controller.statusText
                color: "#8da1b3"
                font.pixelSize: 10
                elide: Text.ElideRight
            }
            Label {
                text: controller.driveConnectionState === "connected" ? "Drive connected"
                      : "Drive status: " + controller.driveConnectionState
                color: controller.driveConnected ? "#65cca4" : "#788b9d"
                font.pixelSize: 10
            }
        }
    }

    Dialog {
        id: settingsDialog
        title: "Export settings"
        modal: true
        anchors.centerIn: parent
        width: Math.min(440, root.width - 36)
        standardButtons: Dialog.Save | Dialog.Cancel

        background: Rectangle {
            color: "#142131"
            radius: 12
            border.color: "#304355"
        }
        contentItem: ColumnLayout {
            spacing: 12
            Label {
                Layout.fillWidth: true
                text: "These preferences are sent with each export request."
                color: "#9bafc0"
                wrapMode: Text.Wrap
            }
            CheckBox {
                id: settingsOrganized
                text: "Organize exported files into folders"
            }
            CheckBox {
                id: settingsUpload
                text: "Automatically upload to Google Drive"
            }
            CheckBox {
                id: settingsCompress
                text: "Compress Drive backups"
            }
        }
        onAccepted: {
            root.organizedFolders = settingsOrganized.checked
            root.autoUpload = settingsUpload.checked
            root.compressUpload = settingsCompress.checked
            organizedCheck.checked = root.organizedFolders
            uploadSwitch.checked = root.autoUpload
            compressCheck.checked = root.compressUpload
            controller.saveSettings(root.organizedFolders, root.autoUpload, root.compressUpload)
        }
    }

    Dialog {
        id: historyDialog
        title: "Export history"
        modal: true
        anchors.centerIn: parent
        width: Math.min(700, root.width - 36)
        height: Math.min(520, root.height - 60)
        standardButtons: Dialog.Close

        background: Rectangle {
            color: "#142131"
            radius: 12
            border.color: "#304355"
        }
        contentItem: ColumnLayout {
            spacing: 10
            Label {
                Layout.fillWidth: true
                text: "History entries are supplied by the backend."
                color: "#9bafc0"
                wrapMode: Text.Wrap
            }
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: controller.historyEntries

                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 60
                    radius: 7
                    color: "#0e1925"
                    border.color: "#27394a"
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        Label {
                            Layout.fillWidth: true
                            text: modelData.mode + "  ·  " + modelData.source
                            color: "#d9e3eb"
                            font.pixelSize: 12
                            elide: Text.ElideMiddle
                        }
                        Label {
                            text: modelData.status
                            color: modelData.status === "completed" ? "#68d6a8"
                                   : modelData.status === "failed" ? "#ff858a" : "#a9b8c5"
                            font.pixelSize: 11
                        }
                        Label {
                            text: modelData.timestamp
                            color: "#8195a8"
                            font.pixelSize: 10
                        }
                    }
                }
                Label {
                    anchors.centerIn: parent
                    visible: parent.count === 0
                    text: "No export history has been reported."
                    color: "#718597"
                    font.pixelSize: 12
                }
            }
        }
    }

}
