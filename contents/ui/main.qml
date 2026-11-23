import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.sessions as Sessions
import "logic.js" as Logic

PlasmoidItem {
    id: root

    property int updateCount: 0
    property bool checking: false
    property bool upgrading: false
    property bool recheckPending: false
    property var packages: []
    property var lastChecked: null
    property string lastError: ""
    property string errorTitle: ""
    property string errorDetails: ""
    property bool isNetworkError: false
    property string statusText: i18n("Initializing...")

    // Package database watcher state (detects dnf/rpm updates made anywhere)
    property string lastDbStamp: ""
    property bool watchPolling: false
    property bool dbChangePending: false

    // Expose plasmoid configuration handle to child components
    readonly property var plasmoidConfig: plasmoid.configuration

    // Periodic check timer based on user-configured interval in minutes
    // Do NOT set triggeredOnStart: true here — refreshTimer.restart() is called
    // inside checkForUpdates(), and triggeredOnStart causes restart() to re-fire
    // onTriggered immediately and loop infinitely via recheckPending.
    Timer {
        id: refreshTimer
        interval: Math.max(1, plasmoid.configuration.checkInterval) * 60 * 1000
        repeat: true
        running: true
        onTriggered: {
            root.checkForUpdates();
        }
    }

    // Grace delay after waking from sleep so network/Wi-Fi and DNS finish reconnecting
    Timer {
        id: wakeCheckTimer
        interval: 15000
        repeat: false
        onTriggered: {
            if (plasmoid.configuration.checkOnWake) {
                root.checkForUpdates();
            }
        }
    }

    Sessions.SessionManagement {
        id: sessionManagement
        onResumingFromSuspend: {
            if (plasmoid.configuration.checkOnWake) {
                wakeCheckTimer.restart();
            }
        }
    }

    // Watch RPM/DNF databases so updates applied in any terminal or GUI refresh the widget
    Timer {
        id: watchTimer
        interval: (root.dbChangePending || root.upgrading) ? 2000 : ((root.updateCount > 0 || root.expanded) ? 5000 : 30000)
        repeat: true
        running: true
        onTriggered: {
            root.pollWatch();
        }
    }

    // Debounce timer (> watchTimer 2000ms) so we only re-check once dnf/rpm exits and files settle
    Timer {
        id: watchDebounceTimer
        interval: 3000
        repeat: false
        onTriggered: {
            if (!root.dbChangePending) return;
            root.dbChangePending = false;
            root.checkForUpdates();
        }
    }

    Executor {
        id: executor
        timeoutMs: Math.max(5000, plasmoid.configuration.timeoutMs)
    }

    Executor {
        id: watchExecutor
        timeoutMs: 5000
    }

    Executor {
        id: upgradeExecutor
        timeoutMs: 0 // Interactive terminal runs until the user closes it
    }

    // Contextual action for right-click menu and tray popup
    PlasmaCore.Action {
        id: checkAction
        text: i18n("Check for Updates")
        icon.name: "view-refresh"
        enabled: !root.checking
        onTriggered: root.checkForUpdates()
    }

    Component.onCompleted: {
        try {
            Plasmoid.contextualActions = [checkAction];
        } catch (e) {
            console.warn("Could not register contextual action:", e);
        }
        // Set active status so widget appears in system tray
        Plasmoid.status = PlasmaCore.Types.ActiveStatus;
        root.pollWatch();
        root.checkForUpdates();
    }

    onExpandedChanged: {
        if (root.expanded) {
            root.pollWatch();
        }
    }

    function pollWatch() {
        if (root.watchPolling) return;
        root.watchPolling = true;

        var watchCmd = "stat -L -c '%n:%Y:%s' /usr/lib/sysimage/rpm/rpmdb.sqlite /usr/lib/sysimage/rpm/rpmdb.sqlite-wal /usr/lib/sysimage/libdnf5/packages.toml /usr/lib/sysimage/libdnf5/transaction_history.sqlite /var/lib/rpm/rpmdb.sqlite /var/lib/rpm/Packages 2>/dev/null; echo \"BUSY:$(pgrep -x 'dnf|dnf5|rpm' >/dev/null 2>&1 && echo 1 || echo 0)\"";

        watchExecutor.run(watchCmd, function(stdout, stderr, exitCode) {
            root.watchPolling = false;
            var info = Logic.parseWatchOutput(stdout);
            if (!info.stamp) return;

            if (root.lastDbStamp === "") {
                root.lastDbStamp = info.stamp;
                return;
            }

            var changed = (info.stamp !== root.lastDbStamp);
            if (changed) {
                root.lastDbStamp = info.stamp;
                root.dbChangePending = true;
            }

            if (root.dbChangePending) {
                if (info.busy) {
                    // Transaction still running; wait until dnf/rpm finishes
                    watchDebounceTimer.stop();
                } else if (changed || !watchDebounceTimer.running) {
                    // Wait 3s after the last file change before re-checking
                    watchDebounceTimer.restart();
                }
            }
        });
    }

    function checkForUpdates() {
        if (root.checking) {
            root.recheckPending = true;
            return;
        }
        root.checking = true;
        root.recheckPending = false;
        refreshTimer.restart();
        root.lastError = "";
        root.errorTitle = "";
        root.errorDetails = "";
        root.isNetworkError = false;
        root.statusText = i18n("Checking for updates...");

        executor.run("exec dnf check-update", function(stdout, stderr, exitCode) {
            root.checking = false;
            root.lastChecked = new Date();

            var result = Logic.parseDnfCheckUpdate(stdout, stderr, exitCode);
            root.updateCount = result.count;
            root.packages = result.packages;
            root.lastError = result.error || "";
            root.errorTitle = result.errorTitle || "";
            root.errorDetails = result.errorDetails || "";
            root.isNetworkError = !!result.isNetworkError;
            root.statusText = result.statusText;

            // Update tray attention state
            if (root.updateCount > 0) {
                Plasmoid.status = PlasmaCore.Types.NeedsAttentionStatus;
            } else {
                Plasmoid.status = PlasmaCore.Types.ActiveStatus;
            }

            if (root.recheckPending) {
                root.recheckPending = false;
                root.checkForUpdates();
            }
        });
    }

    function launchUpgrade() {
        if (root.upgrading) return;
        root.upgrading = true;
        // Run interactive upgrade in Konsole without forking so we detect when it closes
        var upgradeCmd = "konsole --nofork -e sh -c 'sudo dnf upgrade; echo; read -p \"Press Enter to close...\"'";
        upgradeExecutor.run(upgradeCmd, function() {
            root.upgrading = false;
            root.dbChangePending = false;
            watchDebounceTimer.stop();
            root.pollWatch();
            root.checkForUpdates();
        });
    }

    toolTipMainText: i18n("DNF Updates")
    toolTipSubText: {
        var text = root.statusText;
        if (root.lastChecked) {
            text += "\n" + i18n("Last check: %1", Logic.formatTime(root.lastChecked));
        }
        text += "\n" + i18n("Interval: %1 min", plasmoid.configuration.checkInterval);
        return text;
    }

    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
    }

    fullRepresentation: FullRepresentation {
        plasmoidItem: root
    }
}
