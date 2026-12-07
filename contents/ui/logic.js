// Logic and parsing helpers for DNF, Flatpak & Snap Update Checker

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
        "error resolving",
        "cannot resolve",
        "no such host",
        "temporary failure in name resolution",
        "name or service not known",
        "network is unreachable",
        "host unreachable",
        "no route to host",
        "couldn't connect to server",
        "could not connect",
        "failed to connect",
        "cannot prepare internal mirrorlist",
        "cannot download repomd.xml",
        "failed to download metadata",
        "unable to load summary from remote",
        "while fetching",
        "dial tcp",
        "api.snapcraft.io",
        "context deadline exceeded",
        "i/o timeout",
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
            obsoletingPackages: [],
            error: null,
            errorTitle: "",
            errorDetails: "",
            isNetworkError: false,
            statusText: "System is up to date"
        };
    }

    // Exit code 100 in dnf indicates updates are available
    if (exitCode === 100) {
        var clean = (stdout || "")
            .replace(/\x1b\[[0-9;]*[a-zA-Z]/g, "")
            .replace(/\r/g, "\n");
        var lines = clean.split("\n");
        var packages = [];
        var obsoletingPackages = [];
        var seenPackages = {};
        var seenObsoleting = {};
        var inObsoleting = false;

        for (var i = 0; i < lines.length; i++) {
            var rawLine = lines[i];
            var line = rawLine.trim();
            if (!line) continue;

            var lower = line.toLowerCase();
            if (lower.indexOf("obsoleting") === 0) {
                inObsoleting = true;
                continue;
            }

            // Skip known headers, advisory lines, and progress text
            if (line.startsWith("Updating") ||
                line.startsWith("Repositories loaded") ||
                line.startsWith("Last metadata expiration") ||
                line.startsWith("Security:") ||
                line.startsWith("Upgrades") ||
                line.startsWith("Excluded") ||
                line.indexOf("B/s |") !== -1 ||
                line.indexOf("00m00s") !== -1) {
                if (line.startsWith("Security:") || line.startsWith("Excluded")) {
                    inObsoleting = false;
                }
                continue;
            }

            // Indented lines (e.g. already-installed packages under Obsoleting)
            // are not updates to install.
            if (/^\s/.test(rawLine)) {
                continue;
            }

            var parts = line.split(/\s+/);
            if (parts.length >= 3 && parts[0].indexOf(".") !== -1) {
                var pkg = {
                    name: parts[0],
                    version: parts[1],
                    repo: parts.slice(2).join(" "),
                    source: "dnf"
                };
                var dedupKey = pkg.name + "|" + pkg.version + "|" + pkg.repo;

                if (inObsoleting) {
                    if (!seenObsoleting[dedupKey]) {
                        seenObsoleting[dedupKey] = true;
                        obsoletingPackages.push(pkg);
                    }
                } else {
                    if (!seenPackages[dedupKey]) {
                        seenPackages[dedupKey] = true;
                        packages.push(pkg);
                    }
                }
            }
        }

        var count = packages.length;
        var summary = count === 0
            ? "System is up to date"
            : (count === 1 ? "1 update available" : count + " updates available");

        return {
            count: count,
            packages: packages,
            obsoletingPackages: obsoletingPackages,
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
            obsoletingPackages: [],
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
            obsoletingPackages: [],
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
        obsoletingPackages: [],
        error: "Failed to run DNF update check (exit code " + exitCode + ").",
        errorTitle: "Update Check Failed",
        errorDetails: rawDetails,
        isNetworkError: false,
        statusText: "Error checking updates (code " + exitCode + ")"
    };
}

function parseDnfUpgradeDryRun(stdout, stderr, exitCode) {
    var cleanStdout = (stdout || "")
        .replace(/\x1b\[[0-9;]*[a-zA-Z]/g, "")
        .replace(/\r/g, "\n");
    var cleanStderr = (stderr || "")
        .replace(/\x1b\[[0-9;]*[a-zA-Z]/g, "")
        .replace(/\r/g, "\n");

    if (exitCode === 0) {
        return { ok: true, confirmed: {} };
    }

    var combinedLower = (cleanStdout + "\n" + cleanStderr).toLowerCase();
    var looksLikeDryRunTransaction =
        combinedLower.indexOf("transaction summary") !== -1 ||
        combinedLower.indexOf("operation aborted") !== -1 ||
        combinedLower.indexOf("nothing to do") !== -1;

    if (!looksLikeDryRunTransaction) {
        return { ok: false, confirmed: {} };
    }

    var lines = cleanStdout.split("\n");
    var confirmed = {};
    var inInstallOrUpgradeSection = false;
    var pendingWrapName = "";

    for (var i = 0; i < lines.length; i++) {
        var rawLine = lines[i];
        var trimmed = rawLine.trim();
        if (!trimmed) {
            pendingWrapName = "";
            continue;
        }

        // Non-indented lines are section headers or table headers/separators
        if (!/^\s/.test(rawLine)) {
            pendingWrapName = "";
            var lowerHeader = trimmed.toLowerCase();
            if (lowerHeader === "installing:" ||
                lowerHeader === "upgrading:" ||
                lowerHeader.indexOf("installing ") === 0 ||
                lowerHeader.indexOf("upgrading ") === 0) {
                inInstallOrUpgradeSection = true;
            } else if (trimmed.charAt(0) === "=" ||
                       lowerHeader.indexOf("package") === 0 ||
                       lowerHeader.indexOf("updating and loading") === 0 ||
                       lowerHeader.indexOf("last metadata expiration") === 0 ||
                       lowerHeader.indexOf("repositories loaded") === 0) {
                // Table/preamble lines before sections; leave current section state unchanged
            } else {
                // Removing:, Downgrading:, Skipping..., Transaction Summary:, etc.
                inInstallOrUpgradeSection = false;
            }
            continue;
        }

        if (!inInstallOrUpgradeSection) continue;

        // Skip indented "replacing ..." / "obsoleting ..." sub-lines
        var lowerRow = trimmed.toLowerCase();
        if (lowerRow.indexOf("replacing ") === 0 || lowerRow.indexOf("obsoleting ") === 0) {
            pendingWrapName = "";
            continue;
        }

        var parts = trimmed.split(/\s+/);
        if (pendingWrapName && parts.length >= 4) {
            confirmed[pendingWrapName + "." + parts[0]] = true;
            pendingWrapName = "";
        } else if (parts.length >= 5) {
            confirmed[parts[0] + "." + parts[1]] = true;
            pendingWrapName = "";
        } else if (parts.length === 1 && trimmed.charAt(trimmed.length - 1) !== ":") {
            pendingWrapName = parts[0];
        } else {
            pendingWrapName = "";
        }
    }

    return { ok: true, confirmed: confirmed };
}

function applyConfirmedObsoletes(parsedDnf, dryStdout, dryStderr, dryExitCode) {
    if (!parsedDnf) return parsedDnf;
    var obsoleting = parsedDnf.obsoletingPackages || [];
    if (obsoleting.length === 0) return parsedDnf;

    var dryRun = parseDnfUpgradeDryRun(dryStdout, dryStderr, dryExitCode);
    var merged = (parsedDnf.packages || []).slice();
    var existingKeys = {};
    for (var i = 0; i < merged.length; i++) {
        existingKeys[merged[i].name + "|" + merged[i].version + "|" + merged[i].repo] = true;
    }

    if (dryRun.ok) {
        for (var j = 0; j < obsoleting.length; j++) {
            var candidate = obsoleting[j];
            if (dryRun.confirmed[candidate.name]) {
                var key = candidate.name + "|" + candidate.version + "|" + candidate.repo;
                if (!existingKeys[key]) {
                    existingKeys[key] = true;
                    merged.push(candidate);
                }
            }
        }
    }

    var count = merged.length;
    var summary = count === 0
        ? "System is up to date"
        : (count === 1 ? "1 update available" : count + " updates available");

    return {
        count: count,
        packages: merged,
        obsoletingPackages: [],
        error: parsedDnf.error,
        errorTitle: parsedDnf.errorTitle,
        errorDetails: parsedDnf.errorDetails,
        isNetworkError: parsedDnf.isNetworkError,
        statusText: summary
    };
}

function parseFlatpakUpdates(stdout, stderr, exitCode) {
    var cleanStdout = stripControlChars(stdout);
    var cleanStderr = stripControlChars(stderr);
    var lines = cleanStdout ? cleanStdout.split("\n") : [];
    var packages = [];
    var seen = {};

    for (var i = 0; i < lines.length; i++) {
        var rawLine = lines[i];
        if (!rawLine || !rawLine.trim()) continue;

        // Expected columns: name, application, version, branch, origin (tab-separated)
        var parts = rawLine.split("\t");
        var name = (parts[0] || "").trim();
        var appId = (parts[1] || "").trim();
        var ver = (parts[2] || "").trim();
        var branch = (parts[3] || "").trim();
        var origin = (parts[4] || "").trim();

        // Fallback if output wasn't tab-separated
        if (parts.length < 2) {
            var wsParts = rawLine.trim().split(/\s+/);
            if (wsParts.length >= 2) {
                name = wsParts[0];
                appId = wsParts[1];
                ver = wsParts[2] || "";
                branch = wsParts[3] || "";
                origin = wsParts[4] || "";
            }
        }

        // Skip header or invalid lines
        if (!name && !appId) continue;
        if (name === "Name" && appId === "Application ID") continue;

        var dedupKey = (appId || name) + "|" + branch + "|" + origin;
        if (seen[dedupKey]) continue;
        seen[dedupKey] = true;

        var versionText = "";
        if (ver && branch && ver.indexOf(branch) === -1) {
            versionText = ver + " (" + branch + ")";
        } else if (ver) {
            versionText = ver;
        } else if (branch) {
            versionText = "Branch " + branch;
        } else {
            versionText = appId;
        }

        packages.push({
            name: name || appId,
            appId: appId,
            version: versionText,
            repo: origin || "flatpak",
            source: "flatpak"
        });
    }

    if (exitCode === 0) {
        var count = packages.length;
        return {
            count: count,
            packages: packages,
            error: null,
            errorTitle: "",
            errorDetails: "",
            isNetworkError: false,
            statusText: count === 0 ? "Flatpak is up to date" : (count === 1 ? "1 Flatpak update available" : count + " Flatpak updates available")
        };
    }

    var rawDetails = cleanStderr || cleanStdout || ("Flatpak exited with code " + exitCode);
    var combined = (cleanStderr + "\n" + cleanStdout).trim();

    if (exitCode === 127) {
        return {
            count: 0,
            packages: [],
            error: "Flatpak is not installed on this system.",
            errorTitle: "Flatpak Unavailable",
            errorDetails: rawDetails,
            isNetworkError: false,
            statusText: "Flatpak not found"
        };
    }

    if (exitCode === 124) {
        return {
            count: packages.length,
            packages: packages,
            error: "The Flatpak update check timed out before completing. Please check your internet connection and try again.",
            errorTitle: "Update Check Timed Out",
            errorDetails: rawDetails,
            isNetworkError: true,
            statusText: "Flatpak check timed out — check your internet connection"
        };
    }

    if (isNetworkErrorText(combined)) {
        return {
            count: packages.length,
            packages: packages,
            error: "Unable to reach Flatpak remotes. Please check your internet connection and try again.",
            errorTitle: "No Internet Connection",
            errorDetails: rawDetails,
            isNetworkError: true,
            statusText: "Offline — unable to check Flatpak updates"
        };
    }

    return {
        count: packages.length,
        packages: packages,
        error: "Failed to check Flatpak updates (exit code " + exitCode + ").",
        errorTitle: "Flatpak Check Failed",
        errorDetails: rawDetails,
        isNetworkError: false,
        statusText: "Error checking Flatpak updates (code " + exitCode + ")"
    };
}

function parseSnapUpdates(stdout, stderr, exitCode) {
    var cleanStdout = stripControlChars(stdout);
    var cleanStderr = stripControlChars(stderr);
    var lines = cleanStdout ? cleanStdout.split("\n") : [];
    var packages = [];
    var seen = {};

    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim();
        if (!line) continue;

        // Skip up-to-date message and table header ("Name  Version  Rev  Size  Publisher  Notes")
        var lower = line.toLowerCase();
        if (lower.indexOf("all snaps up to date") !== -1) continue;
        if (line.startsWith("Name") && line.indexOf("Version") !== -1 && line.indexOf("Rev") !== -1) {
            continue;
        }

        var parts = line.split(/\s+/);
        if (parts.length < 2) continue;

        var name = parts[0];
        var ver = parts[1];
        var rev = parts[2] || "";
        var publisher = (parts[4] && parts[4] !== "-") ? parts[4] : "snap";

        if (seen[name]) continue;
        seen[name] = true;

        var versionText = rev ? (ver + " (rev " + rev + ")") : ver;

        packages.push({
            name: name,
            appId: name,
            version: versionText,
            repo: publisher,
            source: "snap"
        });
    }

    if (exitCode === 0) {
        var count = packages.length;
        return {
            count: count,
            packages: packages,
            error: null,
            errorTitle: "",
            errorDetails: "",
            isNetworkError: false,
            statusText: count === 0 ? "Snap is up to date" : (count === 1 ? "1 Snap update available" : count + " Snap updates available")
        };
    }

    var rawDetails = cleanStderr || cleanStdout || ("Snap exited with code " + exitCode);
    var combined = (cleanStderr + "\n" + cleanStdout).trim();

    if (exitCode === 127) {
        return {
            count: 0,
            packages: [],
            error: "Snap is not installed on this system.",
            errorTitle: "Snap Unavailable",
            errorDetails: rawDetails,
            isNetworkError: false,
            statusText: "Snap not found"
        };
    }

    if (exitCode === 124) {
        return {
            count: packages.length,
            packages: packages,
            error: "The Snap update check timed out before completing. Please check your internet connection and try again.",
            errorTitle: "Update Check Timed Out",
            errorDetails: rawDetails,
            isNetworkError: true,
            statusText: "Snap check timed out — check your internet connection"
        };
    }

    if (isNetworkErrorText(combined)) {
        return {
            count: packages.length,
            packages: packages,
            error: "Unable to reach Snap Store. Please check your internet connection and try again.",
            errorTitle: "No Internet Connection",
            errorDetails: rawDetails,
            isNetworkError: true,
            statusText: "Offline — unable to check Snap updates"
        };
    }

    return {
        count: packages.length,
        packages: packages,
        error: "Failed to check Snap updates (exit code " + exitCode + ").",
        errorTitle: "Snap Check Failed",
        errorDetails: rawDetails,
        isNetworkError: false,
        statusText: "Error checking Snap updates (code " + exitCode + ")"
    };
}

function combineUpdateResults(dnfResult, flatpakResult, snapResult, includeFlatpak, includeSnap) {
    var empty = { count: 0, packages: [], error: null, errorTitle: "", errorDetails: "", isNetworkError: false, statusText: "" };
    var dnf = dnfResult || empty;
    var flatpak = (includeFlatpak && flatpakResult) ? flatpakResult : empty;
    var snap = (includeSnap && snapResult) ? snapResult : empty;

    var dnfPackages = dnf.packages || [];
    var flatpakPackages = flatpak.packages || [];
    var snapPackages = snap.packages || [];

    var dnfCount = dnfPackages.length;
    var flatpakCount = flatpakPackages.length;
    var snapCount = snapPackages.length;
    var totalCount = dnfCount + flatpakCount + snapCount;
    var packages = dnfPackages.concat(flatpakPackages, snapPackages);

    var failed = [];
    if (dnf.error && dnf.error.length > 0) {
        failed.push({ label: "DNF", res: dnf });
    }
    if (includeFlatpak && flatpak.error && flatpak.error.length > 0) {
        failed.push({ label: "Flatpak", res: flatpak });
    }
    if (includeSnap && snap.error && snap.error.length > 0) {
        failed.push({ label: "Snap", res: snap });
    }

    var error = "";
    var errorTitle = "";
    var errorDetails = "";
    var isNetworkError = false;

    if (failed.length === 1) {
        var f = failed[0];
        errorTitle = f.res.errorTitle || (f.label + " Check Failed");
        error = totalCount > 0 ? (f.label + ": " + f.res.error) : f.res.error;
        errorDetails = f.res.errorDetails || f.res.error;
        isNetworkError = !!f.res.isNetworkError;
    } else if (failed.length > 1) {
        var allNetwork = true;
        var allTimeout = true;
        var labels = [];
        var detailBlocks = [];

        for (var i = 0; i < failed.length; i++) {
            var entry = failed[i];
            labels.push(entry.label);
            detailBlocks.push("[" + entry.label + "]\n" + (entry.res.errorDetails || entry.res.error));
            if (!entry.res.isNetworkError) allNetwork = false;
            if (entry.res.errorTitle !== "Update Check Timed Out") allTimeout = false;
        }

        isNetworkError = allNetwork;
        if (allNetwork) {
            errorTitle = allTimeout ? "Update Check Timed Out" : "No Internet Connection";
            error = allTimeout
                ? "Update checks (" + labels.join(", ") + ") timed out. Please check your internet connection and try again."
                : "Unable to reach repositories (" + labels.join(", ") + "). Please check your internet connection and try again.";
        } else {
            errorTitle = "Update Check Failed";
            error = "Update checks failed for: " + labels.join(", ") + ".";
        }
        errorDetails = detailBlocks.join("\n\n");
    }

    var statusText = "";
    if (totalCount > 0) {
        var breakdown = [];
        if (dnfCount > 0) breakdown.push(dnfCount + " DNF");
        if (flatpakCount > 0) breakdown.push(flatpakCount + " Flatpak");
        if (snapCount > 0) breakdown.push(snapCount + " Snap");

        if (breakdown.length > 1) {
            statusText = totalCount + " updates available (" + breakdown.join(", ") + ")";
        } else if (flatpakCount > 0) {
            statusText = flatpakCount === 1 ? "1 Flatpak update available" : flatpakCount + " Flatpak updates available";
        } else if (snapCount > 0) {
            statusText = snapCount === 1 ? "1 Snap update available" : snapCount + " Snap updates available";
        } else {
            statusText = dnfCount === 1 ? "1 DNF update available" : dnfCount + " DNF updates available";
        }
    } else if (failed.length > 0) {
        if (failed.length > 1 && isNetworkError) {
            statusText = errorTitle === "Update Check Timed Out"
                ? "Update checks timed out — check your internet connection"
                : "Offline — unable to check for updates";
        } else {
            statusText = failed[0].res.statusText || "Error checking updates";
        }
    } else {
        statusText = "System is up to date";
    }

    return {
        count: totalCount,
        dnfCount: dnfCount,
        flatpakCount: flatpakCount,
        snapCount: snapCount,
        packages: packages,
        error: error,
        errorTitle: errorTitle,
        errorDetails: errorDetails,
        isNetworkError: isNetworkError,
        statusText: statusText
    };
}

function buildDisplayModel(packages, collapseState) {
    var all = packages || [];
    var collapsed = collapseState || {};
    var dnfItems = [];
    var flatpakItems = [];
    var snapItems = [];

    for (var i = 0; i < all.length; i++) {
        var item = all[i];
        if (item.source === "flatpak") {
            flatpakItems.push(item);
        } else if (item.source === "snap") {
            snapItems.push(item);
        } else {
            dnfItems.push(item);
        }
    }

    function appendSection(target, source, title, items, isCollapsed) {
        if (items.length === 0) return;
        target.push({
            type: "banner",
            source: source,
            title: title,
            count: items.length,
            collapsed: !!isCollapsed
        });
        if (!isCollapsed) {
            for (var idx = 0; idx < items.length; idx++) {
                target.push({
                    type: "package",
                    source: source,
                    name: items[idx].name,
                    appId: items[idx].appId || "",
                    version: items[idx].version,
                    repo: items[idx].repo
                });
            }
        }
    }

    var result = [];
    appendSection(result, "dnf", "DNF Packages", dnfItems, collapsed.dnf);
    appendSection(result, "flatpak", "Flatpak Packages", flatpakItems, collapsed.flatpak);
    appendSection(result, "snap", "Snap Packages", snapItems, collapsed.snap);

    return result;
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
