import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import "logic.js" as Logic

PlasmaExtras.Representation {
    id: popup

    property var plasmoidItem: (typeof root !== "undefined") ? root : null

    readonly property var config: (popup.plasmoidItem && popup.plasmoidItem.plasmoid)
        ? popup.plasmoidItem.plasmoid.configuration
        : (typeof Plasmoid !== "undefined" ? Plasmoid.configuration : null)
    readonly property string iconName: (config && config.icon && config.icon.length > 0) ? config.icon : "system-software-update"

    readonly property int updateCount: popup.plasmoidItem ? popup.plasmoidItem.updateCount : 0
    readonly property bool checking: popup.plasmoidItem ? popup.plasmoidItem.checking : false
    readonly property bool upgrading: popup.plasmoidItem ? !!popup.plasmoidItem.upgrading : false
    readonly property string lastError: popup.plasmoidItem ? (popup.plasmoidItem.lastError || "") : ""
    readonly property string errorTitle: popup.plasmoidItem ? (popup.plasmoidItem.errorTitle || "") : ""
    readonly property string errorDetails: popup.plasmoidItem ? (popup.plasmoidItem.errorDetails || "") : ""
    readonly property bool isNetworkError: popup.plasmoidItem ? !!popup.plasmoidItem.isNetworkError : false
    readonly property var packages: popup.plasmoidItem ? (popup.plasmoidItem.packages || []) : []
    readonly property var lastChecked: popup.plasmoidItem ? popup.plasmoidItem.lastChecked : null

    onUpdateCountChanged: {
        if (popup.updateCount === 0 && typeof searchField !== "undefined" && searchField && searchField.text.length > 0) {
            searchField.text = "";
        }
    }

    Layout.minimumWidth: Kirigami.Units.gridUnit * 20
    Layout.minimumHeight: Kirigami.Units.gridUnit * 22
    Layout.preferredWidth: Kirigami.Units.gridUnit * 24
    Layout.preferredHeight: Kirigami.Units.gridUnit * 26

    collapseMarginsHint: true

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                source: popup.iconName
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            }

            PlasmaComponents.Label {
                text: i18n("DNF Updates")
                font.bold: true
                Layout.fillWidth: true
            }

            PlasmaComponents.ToolButton {
                icon.name: "view-refresh"
                text: i18n("Check Now")
                display: PlasmaComponents.ToolButton.IconOnly
                enabled: !popup.checking
                PlasmaComponents.ToolTip.text: i18n("Check for updates now")
                PlasmaComponents.ToolTip.visible: hovered
                onClicked: {
                    if (popup.plasmoidItem) popup.plasmoidItem.checkForUpdates();
                }
            }
        }
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        // Error banner if updates list is still shown alongside an error
        Kirigami.InlineMessage {
            id: errorMessage
            Layout.fillWidth: true
            type: popup.isNetworkError ? Kirigami.MessageType.Warning : Kirigami.MessageType.Error
            visible: popup.lastError.length > 0 && !popup.checking && popup.updateCount > 0
            text: popup.lastError
            showCloseButton: true
        }

        // Checking indicator banner
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            visible: popup.checking
            spacing: Kirigami.Units.mediumSpacing

            PlasmaComponents.BusyIndicator {
                running: popup.checking
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            }

            PlasmaComponents.Label {
                text: i18n("Running update check...")
                Layout.fillWidth: true
            }
        }

        // Search field for packages (shown when updates exist)
        PlasmaExtras.SearchField {
            id: searchField
            Layout.fillWidth: true
            visible: popup.updateCount > 0
            placeholderText: i18n("Filter updates...")
        }

        // Error / Offline placeholder
        Item {
            id: errorPlaceholder
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: popup.updateCount === 0 && !popup.checking && popup.lastError.length > 0

            property bool showDetails: false

            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(parent.width - Kirigami.Units.largeSpacing * 2, Kirigami.Units.gridUnit * 20)
                spacing: Kirigami.Units.mediumSpacing

                Kirigami.Icon {
                    source: popup.isNetworkError ? "network-offline" : "dialog-error"
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Kirigami.Units.iconSizes.huge
                    Layout.preferredHeight: Kirigami.Units.iconSizes.huge
                }

                PlasmaComponents.Label {
                    text: popup.errorTitle || i18n("Update Check Failed")
                    font.bold: true
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.15
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                PlasmaComponents.Label {
                    text: popup.lastError
                    opacity: 0.8
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Kirigami.Units.smallSpacing

                    PlasmaComponents.Button {
                        text: i18n("Try Again")
                        icon.name: "view-refresh"
                        onClicked: {
                            if (popup.plasmoidItem) popup.plasmoidItem.checkForUpdates();
                        }
                    }

                    PlasmaComponents.Button {
                        visible: popup.errorDetails.length > 0
                        text: errorPlaceholder.showDetails ? i18n("Hide Details") : i18n("Show Details")
                        flat: true
                        onClicked: errorPlaceholder.showDetails = !errorPlaceholder.showDetails
                    }
                }

                PlasmaComponents.ScrollView {
                    visible: errorPlaceholder.showDetails && popup.errorDetails.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Kirigami.Units.gridUnit * 6

                    PlasmaComponents.TextArea {
                        readOnly: true
                        wrapMode: Text.Wrap
                        text: popup.errorDetails
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        font.family: "monospace"
                    }
                }
            }
        }

        // Up-to-date placeholder
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: popup.updateCount === 0 && !popup.checking && popup.lastError.length === 0

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Kirigami.Units.largeSpacing

                Kirigami.Icon {
                    source: "security-high"
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Kirigami.Units.iconSizes.huge
                    Layout.preferredHeight: Kirigami.Units.iconSizes.huge
                }

                PlasmaComponents.Label {
                    text: i18n("Your system is up to date!")
                    font.bold: true
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.15
                    Layout.alignment: Qt.AlignHCenter
                }

                PlasmaComponents.Label {
                    text: i18n("Last checked: %1", Logic.formatTime(popup.lastChecked))
                    opacity: 0.7
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }

        // Package list
        PlasmaComponents.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: popup.updateCount > 0

            ListView {
                id: packageListView
                clip: true
                model: {
                    var all = popup.packages;
                    var filter = searchField.text.trim().toLowerCase();
                    if (!filter) return all;
                    return all.filter(function(item) {
                        return item.name.toLowerCase().indexOf(filter) !== -1 ||
                               item.version.toLowerCase().indexOf(filter) !== -1 ||
                               item.repo.toLowerCase().indexOf(filter) !== -1;
                    });
                }

                delegate: PlasmaComponents.ItemDelegate {
                    width: packageListView.width
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Icon {
                            source: "package-x-generic"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            PlasmaComponents.Label {
                                text: modelData.name
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            PlasmaComponents.Label {
                                text: modelData.version
                                opacity: 0.75
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle {
                            height: repoLabel.implicitHeight + 4
                            width: repoLabel.implicitWidth + Kirigami.Units.smallSpacing * 1.5
                            radius: 3
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
                            border.width: 1

                            PlasmaComponents.Label {
                                id: repoLabel
                                anchors.centerIn: parent
                                text: modelData.repo
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize * 0.9
                                opacity: 0.85
                            }
                        }
                    }
                }
            }
        }
    }

    footer: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: {
                    var t = Logic.formatTime(popup.lastChecked);
                    var interval = (popup.plasmoidItem && popup.plasmoidItem.plasmoid && popup.plasmoidItem.plasmoid.configuration)
                        ? popup.plasmoidItem.plasmoid.configuration.checkInterval
                        : 60;
                    return i18n("Checked: %1 | Interval: %2m", t, interval);
                }
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                opacity: 0.7
                elide: Text.ElideRight
            }

            PlasmaComponents.Button {
                text: popup.upgrading ? i18n("Upgrading...") : i18n("Upgrade in Terminal")
                icon.name: "utilities-terminal"
                visible: popup.updateCount > 0
                enabled: !popup.upgrading
                onClicked: {
                    if (popup.plasmoidItem) popup.plasmoidItem.launchUpgrade();
                }
            }
        }
    }
}
