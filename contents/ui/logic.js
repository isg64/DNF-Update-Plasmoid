// Logic and parsing helpers for DNF Update Checker

function stripControlChars(text) {
    return (text || "")
        .replace(/\x1b\[[0-9;]*[a-zA-Z]/g, "")
        .replace(/\r/g, "\n")
        .trim();
}

function isNetworkErrorText(text) {
    if (!text) return false;
    var lower = text.toLowerCase();
    var patterns = [
        "could not resolve host",
        "could not resolve hostname",
        "temporary failure in name resolution",
        "name or service not known",
        "network is unreachable",
        "no route to host",
        "couldn't connect to server",
        "failed to connect",
        "cannot prepare internal mirrorlist",
        "cannot download repomd.xml",
        "failed to download metadata",
        "curl error",
        "librepo error",
        "connection timed out",
        "operation timed out",
        "connection refused",
        "ssl connect error",
        "offline"
    ];

    for (var i = 0; i < patterns.length; i++) {
        if (lower.indexOf(patterns[i]) !== -1) {
            return true;
        }
    }
    return false;
}

function parseDnfCheckUpdate(stdout, stderr, exitCode) {
    if (exitCode === 0) {
        return {
            count: 0,
            packages: [],
            error: null,
            errorTitle: "",
            errorDetails: "",
            isNetworkError: false,
            statusText: "System is up to date"
        };
    }

    // Exit code 100 in dnf indicates updates are available
    if (exitCode === 100) {
        var clean = stripControlChars(stdout);
        var lines = clean.split("\n");
        var packages = [];

        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim();
            if (!line) continue;

            // Skip known headers and progress text
            if (line.startsWith("Updating") ||
                line.startsWith("Repositories loaded") ||
                line.startsWith("Last metadata expiration") ||
                line.startsWith("Security:") ||
                line.startsWith("Upgrades") ||
                line.startsWith("Obsoleting") ||
                line.startsWith("Excluded") ||
                line.indexOf("B/s |") !== -1 ||
                line.indexOf("00m00s") !== -1) {
                continue;
            }

            var parts = line.split(/\s+/);
            if (parts.length >= 3 && parts[0].indexOf(".") !== -1) {
                packages.push({
                    name: parts[0],
                    version: parts[1],
                    repo: parts.slice(2).join(" ")
                });
            }
        }

        var count = packages.length;
        var summary = count === 1 ? "1 update available" : count + " updates available";

        return {
            count: count,
            packages: packages,
            error: null,
            errorTitle: "",
            errorDetails: "",
            isNetworkError: false,
            statusText: summary
        };
    }

    // Any other exit code indicates a failure
    var cleanStderr = stripControlChars(stderr);
    var cleanStdout = stripControlChars(stdout);
    var rawDetails = cleanStderr || cleanStdout || ("Command exited with code " + exitCode);
    var combined = (cleanStderr + "\n" + cleanStdout).trim();

    if (exitCode === 124) {
        return {
            count: 0,
            packages: [],
            error: "The update check timed out before completing. Please check your internet connection and try again.",
            errorTitle: "Update Check Timed Out",
            errorDetails: rawDetails,
            isNetworkError: true,
            statusText: "Update check timed out — check your internet connection"
        };
    }

    if (isNetworkErrorText(combined)) {
        return {
            count: 0,
            packages: [],
            error: "Unable to reach package repositories. Please check your internet connection and try again.",
            errorTitle: "No Internet Connection",
            errorDetails: rawDetails,
            isNetworkError: true,
            statusText: "Offline — unable to check for updates"
        };
    }

    return {
        count: 0,
        packages: [],
        error: "Failed to run the update check command (exit code " + exitCode + ").",
        errorTitle: "Update Check Failed",
        errorDetails: rawDetails,
        isNetworkError: false,
        statusText: "Error checking updates (code " + exitCode + ")"
    };
}

function parseWatchOutput(stdout) {
    var lines = (stdout || "").trim().split("\n");
    var stampLines = [];
    var busy = false;

    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim();
        if (!line) continue;
        if (line.indexOf("BUSY:") === 0) {
            busy = (line.substring(5).trim() === "1");
        } else {
            stampLines.push(line);
        }
    }

    return {
        stamp: stampLines.join("\n"),
        busy: busy
    };
}

function formatTime(date) {
    if (!date) return "Never";
    var h = date.getHours();
    var m = date.getMinutes();
    var ampm = h >= 12 ? "PM" : "AM";
    var hour12 = h % 12;
    if (hour12 === 0) hour12 = 12;
    var mStr = m < 10 ? "0" + m : m;
    return hour12 + ":" + mStr + " " + ampm;
}
