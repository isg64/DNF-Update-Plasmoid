import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.ksvg as KSvg
import org.kde.iconthemes as KIconThemes

Kirigami.FormLayout {
    id: page

    readonly property string defaultIconName: "system-software-update"

    property string cfg_icon: defaultIconName
    property alias cfg_checkInterval: intervalSpinBox.value
    property alias cfg_checkOnWake: checkOnWakeCheckBox.checked
    property alias cfg_includeFlatpak: includeFlatpakCheckBox.checked
    property alias cfg_includeSnap: includeSnapCheckBox.checked
    property int cfg_timeoutMs: 30000
    property alias cfg_autoScaleIcon: autoScaleCheckBox.checked
    property alias cfg_iconScale: iconScaleSpinBox.value
    property alias cfg_dimWhenUpToDate: dimWhenUpToDateCheckBox.checked

    property bool calibrating: false
    property int lastMeasuredMs: -1
    property int lastDnfMeasuredMs: -1
    property int lastFlatpakMeasuredMs: -1
    property int lastSnapMeasuredMs: -1
    property bool lastIncludedFlatpak: false
    property bool lastIncludedSnap: false
    property string calibrationError: ""
    property int calibrationPending: 0
    property int calibrationGen: 0
    property var calibrationErrors: []

    // Interval presets
    readonly property var presetValues: [15, 30, 60, 120, 240, 720, 1440]
    readonly property var presetLabels: [
        i18n("15 minutes"),
        i18n("30 minutes"),
        i18n("1 hour (60 minutes)"),
        i18n("2 hours (120 minutes)"),
        i18n("4 hours (240 minutes)"),
        i18n("12 hours (720 minutes)"),
        i18n("24 hours (1440 minutes)"),
        i18n("Custom")
    ]

    property bool userChoseCustom: false

    function syncPresetCombo() {
        if (!page.presetValues || !page.presetLabels) return;
        var val = intervalSpinBox.value;
        var idx = page.presetValues.indexOf(val);
        if (idx !== -1) {
            presetCombo.currentIndex = idx;
        } else {
            presetCombo.currentIndex = page.presetLabels.length - 1; // "Custom"
        }
    }

    Component.onCompleted: {
        syncPresetCombo();
    }

    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Update Interval")
    }

    QQC2.ComboBox {
        id: presetCombo
        Kirigami.FormData.label: i18n("Update check interval:")
        model: page.presetLabels
        Layout.fillWidth: true

        onActivated: function(index) {
            if (index >= 0 && index < page.presetValues.length) {
                page.userChoseCustom = false;
                intervalSpinBox.value = page.presetValues[index];
            } else {
                page.userChoseCustom = true;
                intervalSpinBox.forceActiveFocus();
            }
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Custom interval:")
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: presetCombo.currentIndex === (page.presetLabels.length - 1)

        QQC2.SpinBox {
            id: intervalSpinBox
            from: 1
            to: 10080 // up to 7 days
            stepSize: 1
            editable: true

            onValueChanged: {
                if (!page.userChoseCustom) {
                    page.syncPresetCombo();
                }
            }
        }

        QQC2.Label {
            text: i18n("minutes")
            opacity: 0.7
        }
    }

    QQC2.CheckBox {
        id: checkOnWakeCheckBox
        Kirigami.FormData.label: i18n("On wake:")
        text: i18n("Check for updates when waking from sleep")
        checked: true
    }

    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Package Sources")
    }

    QQC2.CheckBox {
        id: includeFlatpakCheckBox
        Kirigami.FormData.label: i18n("Flatpak:")
        text: i18n("Include Flatpak updates")
        checked: true
    }

    QQC2.CheckBox {
        id: includeSnapCheckBox
        Kirigami.FormData.label: i18n("Snap:")
        text: i18n("Include Snap updates")
        checked: true
    }

    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Icon & Appearance")
    }

    QQC2.Button {
        id: iconButton

        Kirigami.FormData.label: i18n("Icon:")

        implicitWidth: previewFrame.width + Kirigami.Units.smallSpacing * 2
        implicitHeight: previewFrame.height + Kirigami.Units.smallSpacing * 2
        hoverEnabled: true

        Accessible.name: i18n("Change DNF Updates icon")
        Accessible.description: i18n("Current icon is %1. Click to open menu to change the current icon or reset to the default icon.", page.cfg_icon)
        Accessible.role: Accessible.ButtonMenu

        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
        QQC2.ToolTip.text: i18n("Icon name is \"%1\"", page.cfg_icon)
        QQC2.ToolTip.visible: iconButton.hovered && page.cfg_icon.length > 0

        KIconThemes.IconDialog {
            id: iconDialog
            onIconNameChanged: {
                if (iconName) {
                    page.cfg_icon = iconName;
                }
            }
        }

        onPressed: iconMenu.opened ? iconMenu.close() : iconMenu.open()

        KSvg.FrameSvgItem {
            id: previewFrame
            anchors.centerIn: parent
            imagePath: (typeof Plasmoid !== "undefined" && (Plasmoid.formFactor === PlasmaCore.Types.Vertical || Plasmoid.formFactor === PlasmaCore.Types.Horizontal))
                ? "widgets/panel-background"
                : "widgets/background"
            width: Kirigami.Units.iconSizes.large + fixedMargins.left + fixedMargins.right
            height: Kirigami.Units.iconSizes.large + fixedMargins.top + fixedMargins.bottom

            Kirigami.Icon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.large
                height: width
                source: page.cfg_icon || page.defaultIconName
            }
        }

        QQC2.Menu {
            id: iconMenu

            y: +parent.height

            QQC2.MenuItem {
                text: i18n("Choose…")
                icon.name: "document-open-folder"
                onClicked: iconDialog.open()
            }
            QQC2.MenuItem {
                text: i18n("Reset to default icon")
                icon.name: "edit-clear"
                enabled: page.cfg_icon !== page.defaultIconName
                onClicked: page.cfg_icon = page.defaultIconName
            }
        }
    }

    QQC2.CheckBox {
        id: autoScaleCheckBox
        Kirigami.FormData.label: i18n("Icon sizing:")
        text: i18n("Auto-scale icon to taskbar")
        checked: true
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Icon scale:")
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        enabled: !autoScaleCheckBox.checked

        QQC2.Slider {
            id: iconScaleSlider
            Layout.fillWidth: true
            from: 50
            to: 200
            stepSize: 1
            onMoved: {
                iconScaleSpinBox.value = Math.round(value);
            }
        }

        QQC2.SpinBox {
            id: iconScaleSpinBox
            from: 50
            to: 200
            stepSize: 1
            editable: true
            onValueChanged: {
                if (!iconScaleSlider.pressed && Math.round(iconScaleSlider.value) !== value) {
                    iconScaleSlider.value = value;
                }
            }
        }

        QQC2.Label {
            text: "%"
            opacity: 0.7
        }
    }

    QQC2.CheckBox {
        id: dimWhenUpToDateCheckBox
        Kirigami.FormData.label: i18n("Up-to-date state:")
        text: i18n("Dim icon when there are no updates")
        checked: true
    }

    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Timeout")
    }

    Executor {
        id: calibrateExecutor
        visible: false
        timeoutMs: 180000 // Allow up to 3 minutes for full metadata redownload calibration
    }

    Executor {
        id: calibrateFlatpakExecutor
        visible: false
        timeoutMs: 180000 // Allow up to 3 minutes for Flatpak remote metadata calibration
    }

    Executor {
        id: calibrateSnapExecutor
        visible: false
        timeoutMs: 180000 // Allow up to 3 minutes for Snap Store refresh list calibration
    }

    function finishCalibrationStep(gen) {
        if (gen !== page.calibrationGen) return;
        page.calibrationPending = Math.max(0, page.calibrationPending - 1);
        if (page.calibrationPending > 0) return;

        page.calibrating = false;
        if (page.calibrationErrors.length > 0) {
            page.calibrationError = page.calibrationErrors.join("\n");
            return;
        }

        var measuredMs = page.lastDnfMeasuredMs;
        if (page.lastIncludedFlatpak && page.lastFlatpakMeasuredMs > measuredMs) {
            measuredMs = page.lastFlatpakMeasuredMs;
        }
        if (page.lastIncludedSnap && page.lastSnapMeasuredMs > measuredMs) {
            measuredMs = page.lastSnapMeasuredMs;
        }
        page.lastMeasuredMs = measuredMs;
        page.cfg_timeoutMs = measuredMs + 5000;
    }

    ColumnLayout {
        Kirigami.FormData.label: i18n("Check timeout:")
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            spacing: Kirigami.Units.smallSpacing

            QQC2.Button {
                id: calibrateButton
                text: page.calibrating ? i18n("Measuring metadata download...") : i18n("Calibrate Timeout")
                icon.name: "view-refresh"
                enabled: !page.calibrating
                onClicked: {
                    var withFlatpak = includeFlatpakCheckBox.checked;
                    var withSnap = includeSnapCheckBox.checked;
                    page.calibrating = true;
                    page.calibrationError = "";
                    page.calibrationErrors = [];
                    page.lastDnfMeasuredMs = -1;
                    page.lastFlatpakMeasuredMs = -1;
                    page.lastSnapMeasuredMs = -1;
                    page.lastIncludedFlatpak = withFlatpak;
                    page.lastIncludedSnap = withSnap;
                    page.calibrationGen++;
                    var gen = page.calibrationGen;
                    page.calibrationPending = 1 + (withFlatpak ? 1 : 0) + (withSnap ? 1 : 0);

                    var dnfStartMs = Date.now();
                    var dnfCmd = "rm -rf /tmp/dnfupdates-cal-* 2>/dev/null; tmp=$(mktemp -d /tmp/dnfupdates-cal-XXXXXX) && dnf --refresh --setopt=\"cachedir=$tmp\" --setopt=\"system_cachedir=$tmp\" check-update; rc=$?; has_meta=$(find \"$tmp\" -name \"repomd.xml\" -print -quit 2>/dev/null); rm -rf \"$tmp\"; if [ -z \"$has_meta\" ]; then exit 1; fi; exit $rc";
                    calibrateExecutor.run(dnfCmd, function(stdout, stderr, exitCode) {
                        if (gen !== page.calibrationGen) return;
                        if (exitCode === 0 || exitCode === 100) {
                            page.lastDnfMeasuredMs = Math.max(0, Math.round(Date.now() - dnfStartMs));
                        } else {
                            page.calibrationErrors.push(i18n("DNF calibration failed (exit code %1). Check your internet connection.", exitCode));
                        }
                        page.finishCalibrationStep(gen);
                    });

                    if (withFlatpak) {
                        var flatpakStartMs = Date.now();
                        var flatpakCmd = "flatpak remote-ls --updates --columns=name,application,version,branch,origin; rc=$?; flatpak remote-ls --user --updates --columns=name,application,version,branch,origin 2>/dev/null || true; exit $rc";
                        calibrateFlatpakExecutor.run(flatpakCmd, function(stdout, stderr, exitCode) {
                            if (gen !== page.calibrationGen) return;
                            if (exitCode === 0) {
                                page.lastFlatpakMeasuredMs = Math.max(0, Math.round(Date.now() - flatpakStartMs));
                            } else {
                                page.calibrationErrors.push(i18n("Flatpak calibration failed (exit code %1). Check your internet connection.", exitCode));
                            }
                            page.finishCalibrationStep(gen);
                        });
                    }

                    if (withSnap) {
                        var snapStartMs = Date.now();
                        calibrateSnapExecutor.run("exec snap refresh --list", function(stdout, stderr, exitCode) {
                            if (gen !== page.calibrationGen) return;
                            if (exitCode === 0) {
                                page.lastSnapMeasuredMs = Math.max(0, Math.round(Date.now() - snapStartMs));
                            } else {
                                page.calibrationErrors.push(i18n("Snap calibration failed (exit code %1). Check your internet connection.", exitCode));
                            }
                            page.finishCalibrationStep(gen);
                        });
                    }
                }
            }

            QQC2.BusyIndicator {
                visible: page.calibrating
                running: visible
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            wrapMode: Text.WordWrap
            opacity: page.calibrationError.length > 0 ? 1.0 : 0.75
            color: page.calibrationError.length > 0 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            text: {
                if (page.calibrating) {
                    var srcs = ["DNF"];
                    if (page.lastIncludedFlatpak) srcs.push("Flatpak");
                    if (page.lastIncludedSnap) srcs.push("Snap");
                    return i18n("Checking %1 repository metadata to measure timeout...", srcs.join(" / "));
                }
                if (page.calibrationError.length > 0) {
                    return page.calibrationError + "\n" + i18n("Current timeout: %1 ms", page.cfg_timeoutMs);
                }
                if (page.lastMeasuredMs >= 0) {
                    var parts = [i18n("DNF: %1 ms", page.lastDnfMeasuredMs)];
                    if (page.lastIncludedFlatpak && page.lastFlatpakMeasuredMs >= 0) {
                        parts.push(i18n("Flatpak: %1 ms", page.lastFlatpakMeasuredMs));
                    }
                    if (page.lastIncludedSnap && page.lastSnapMeasuredMs >= 0) {
                        parts.push(i18n("Snap: %1 ms", page.lastSnapMeasuredMs));
                    }
                    return i18n("New timeout: %1 ms (%2 + 5000 ms)", page.cfg_timeoutMs, parts.join(", "));
                }
                return i18n("Current timeout: %1 ms", page.cfg_timeoutMs);
            }
        }
    }
}
