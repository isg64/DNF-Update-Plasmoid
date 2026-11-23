import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

Item {
    id: compactRoot

    // Allow passing plasmoidItem from main.qml or falling back to root
    property var plasmoidItem: (typeof root !== "undefined") ? root : null

    readonly property int updateCount: compactRoot.plasmoidItem ? compactRoot.plasmoidItem.updateCount : 0
    readonly property bool checking: compactRoot.plasmoidItem ? compactRoot.plasmoidItem.checking : false
    readonly property string lastError: compactRoot.plasmoidItem ? (compactRoot.plasmoidItem.lastError || "") : ""
    readonly property bool isNetworkError: compactRoot.plasmoidItem ? !!compactRoot.plasmoidItem.isNetworkError : false

    // Read user configuration
    readonly property var config: (compactRoot.plasmoidItem && compactRoot.plasmoidItem.plasmoid)
        ? compactRoot.plasmoidItem.plasmoid.configuration
        : (typeof Plasmoid !== "undefined" ? Plasmoid.configuration : null)

    readonly property string iconName: (config && config.icon && config.icon.length > 0) ? config.icon : "system-software-update"
    readonly property bool autoScaleIcon: (config && config.autoScaleIcon !== undefined) ? config.autoScaleIcon : true
    readonly property int iconScalePercent: (config && config.iconScale !== undefined) ? config.iconScale : 100
    readonly property bool dimWhenUpToDate: (config && config.dimWhenUpToDate !== undefined) ? config.dimWhenUpToDate : true

    readonly property real availableDimension: {
        var pWidth = compactRoot.width > 0 ? compactRoot.width : (parent ? parent.width : 0);
        var pHeight = compactRoot.height > 0 ? compactRoot.height : (parent ? parent.height : 0);

        if (Plasmoid.formFactor === PlasmaCore.Types.Vertical) {
            return pWidth > 0 ? pWidth : Kirigami.Units.gridUnit * 2;
        } else if (Plasmoid.formFactor === PlasmaCore.Types.Horizontal) {
            return pHeight > 0 ? pHeight : Kirigami.Units.gridUnit * 2;
        }
        var minSide = Math.min(pWidth > 0 ? pWidth : 32, pHeight > 0 ? pHeight : 32);
        return minSide > 0 ? minSide : Kirigami.Units.gridUnit * 2;
    }

    readonly property int iconSize: {
        // Base size fills the cell comfortably, matching standard Plasma taskbar/tray icons
        var base = Math.max(16, compactRoot.availableDimension - Kirigami.Units.smallSpacing * 0.5);
        if (compactRoot.autoScaleIcon) {
            return Math.round(base);
        }
        var scaled = Math.round(base * (compactRoot.iconScalePercent / 100.0));
        return Math.max(12, scaled);
    }

    Layout.minimumWidth: {
        switch (Plasmoid.formFactor) {
        case PlasmaCore.Types.Vertical:   return 0;
        case PlasmaCore.Types.Horizontal: return Math.max(height, iconSize);
        default:                          return Kirigami.Units.gridUnit * 2;
        }
    }
    Layout.minimumHeight: {
        switch (Plasmoid.formFactor) {
        case PlasmaCore.Types.Vertical:   return Math.max(width, iconSize);
        case PlasmaCore.Types.Horizontal: return 0;
        default:                          return Kirigami.Units.gridUnit * 2;
        }
    }

    Kirigami.Icon {
        id: mainIcon
        anchors.centerIn: parent
        width: compactRoot.iconSize
        height: compactRoot.iconSize
        source: compactRoot.iconName
        active: mouseArea.containsMouse

        // Dim when no updates are available, matching muted audio or disabled Bluetooth
        opacity: {
            if (!compactRoot.dimWhenUpToDate || compactRoot.updateCount > 0 || compactRoot.lastError.length > 0) {
                return 1.0;
            }
            if (mouseArea.containsMouse) {
                return 0.75;
            }
            return 0.45;
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
            }
        }
    }

    // Warning / offline emblem for errors
    Kirigami.Icon {
        id: warningEmblem
        visible: compactRoot.lastError.length > 0 && !compactRoot.checking
        source: compactRoot.isNetworkError ? "network-offline" : "emblem-warning"
        width: Math.max(10, Math.round(compactRoot.iconSize * 0.45))
        height: width
        anchors.left: mainIcon.left
        anchors.bottom: mainIcon.bottom
    }

    // Spinner while checking
    PlasmaComponents.BusyIndicator {
        id: busySpinner
        visible: compactRoot.checking
        running: visible
        anchors.centerIn: mainIcon
        width: Math.round(compactRoot.iconSize * 0.95)
        height: width
    }

    // Number badge over update icon
    Rectangle {
        id: badge
        visible: compactRoot.updateCount > 0 && !compactRoot.checking
        anchors.right: mainIcon.right
        anchors.bottom: mainIcon.bottom
        anchors.rightMargin: -Kirigami.Units.smallSpacing * 0.5
        anchors.bottomMargin: -Kirigami.Units.smallSpacing * 0.5

        height: Math.max(14, Math.round(compactRoot.iconSize * 0.55))
        width: Math.max(height, badgeLabel.implicitWidth + Kirigami.Units.smallSpacing * 1.5)
        radius: height / 2

        color: Kirigami.Theme.highlightColor
        border.color: Kirigami.Theme.backgroundColor
        border.width: 1

        PlasmaComponents.Label {
            id: badgeLabel
            anchors.centerIn: parent
            text: compactRoot.updateCount > 999 ? "999+" : String(compactRoot.updateCount)
            color: Kirigami.Theme.highlightedTextColor
            font.bold: true
            font.pixelSize: Math.max(9, Math.round(badge.height * (text.length > 2 ? 0.55 : 0.7)))
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (compactRoot.plasmoidItem) {
                compactRoot.plasmoidItem.expanded = !compactRoot.plasmoidItem.expanded;
            } else if (typeof root !== "undefined") {
                root.expanded = !root.expanded;
            }
        }
    }
}
