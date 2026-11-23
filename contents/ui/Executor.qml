import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

Item {
    id: root

    property int timeoutMs: 30000 // 30 seconds timeout for DNF operations
    property var queue: []
    property var current: null
    property int serial: 0

    function run(command, callback) {
        var execCmd = (command || "dnf check-update").trim();

        queue.push({
            cmd: execCmd,
            callback: callback,
            tag: "#dnfupdates_" + (++serial)
        });
        pump();
    }

    function pump() {
        if (current || queue.length === 0) return;
        current = queue.shift();
        current.source = current.cmd + " " + current.tag;
        if (timeoutMs > 0) {
            killTimer.interval = timeoutMs;
            killTimer.restart();
        } else {
            killTimer.stop();
        }
        engine.connectSource(current.source);
    }

    function finish(stdout, stderr, rc) {
        killTimer.stop();
        var job = current;
        current = null;
        if (job && job.callback) {
            job.callback(stdout || "", stderr || "", rc !== undefined ? rc : 0);
        }
        pump();
    }

    Plasma5Support.DataSource {
        id: engine
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            if (!root.current || source !== root.current.source) {
                disconnectSource(source);
                return;
            }
            disconnectSource(source);
            root.finish(data.stdout, data.stderr, data["exit code"]);
        }
    }

    Timer {
        id: killTimer
        repeat: false
        onTriggered: {
            if (!root.current) return;
            engine.disconnectSource(root.current.source);
            root.finish("", "Command timed out after " + (interval / 1000) + " seconds", 124);
        }
    }
}
