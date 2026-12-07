# DNF Updates

A native KDE Plasma 6 panel and system tray widget ("plasmoid") that monitors **DNF**, **Flatpak**, and **Snap** package updates in parallel, displays the combined pending count as a badge over an icon, and lets you inspect and upgrade packages directly in Konsole.

[![Plasma](https://img.shields.io/badge/KDE%20Plasma-6.0%2B-1d99f3?logo=kde&logoColor=white)](https://kde.org/plasma-desktop/)
[![Version](https://img.shields.io/badge/version-2.0.1-brightgreen)](https://github.com/isg64/dnf-update-plasmoid/releases)
[![License](https://img.shields.io/badge/license-GPL--2.0%2B-blue)](https://www.gnu.org/licenses/old-licenses/gpl-2.0.en.html)

---

## Features

- **Multi-Source Update Checking**: Checks **DNF** (`dnf check-update`), **Flatpak** (`flatpak remote-ls --updates`, both system and user installations), and **Snap** (`snap refresh --list`) in parallel and combines the total into a single icon badge (capped at `999+`). Flatpak and Snap can each be toggled independently in settings.
- **Collapsible Category Banners**: Groups available updates in the popup under distinct, color-accented **DNF Updates**, **Flatpak Updates**, and **Snap Updates** banners. Click any banner to collapse or expand its package list.
- **Automatic Package Database Watcher**: Monitors local RPM/DNF5, Flatpak, and Snap databases so updates installed from any terminal or GUI tool automatically refresh the widget once the transaction finishes.
- **Wake-from-Sleep Refresh**: Optionally checks for updates after resuming from suspend, using a 15-second grace delay so Wi-Fi and DNS finish reconnecting.
- **One-Click Terminal Upgrade**: Clicking **Upgrade in Terminal** opens Konsole and runs only the applicable upgrade commands (`sudo dnf upgrade`, `flatpak update`, and/or `sudo snap refresh`), then re-checks automatically when the terminal closes.
- **Offline & Timeout Diagnostics**: Shows an offline or warning emblem on the icon and a dedicated error view in the popup with **Try Again** and expandable **Show Details** command output.
- **Customizable Icon & Appearance**: Pick any system icon via KDE's icon selector, auto-scale to match your panel/taskbar or set a manual scale (50%–200%), and optionally dim the icon when the system is up to date.
- **Built-In Timeout Calibration**: Benchmarks live metadata checks across DNF (plus Flatpak and Snap when enabled) in parallel and sets the check timeout to the slowest source plus a 5-second buffer.

---

## Changelog

### 2.0.1

- Fixed phantom DNF updates caused by `Obsoleting packages` entries (such as mutual obsoletes or wrong-architecture packages) that `dnf upgrade` skips with `Nothing to do.`.
- Stopped double-counting indented obsoleted-package lines and added a local `dnf upgrade --assumeno --cacheonly` cross-check when obsoleting candidates appear, preserving legitimate package renames.
- Forced `LC_ALL=C` for DNF update checks to ensure consistent parsing across all system locales.

### 2.0

- Added **Flatpak** (`flatpak remote-ls --updates`) and **Snap** (`snap refresh --list`) update tracking alongside DNF, with independent toggles in **Package Sources** and combined counts on the panel badge.
- Added distinct, **collapsible section banners** for DNF, Flatpak, and Snap updates in the popup list.
- Extended **Calibrate Timeout** to benchmark enabled Flatpak and Snap sources in parallel with DNF and report per-source timings.
- Extended the background package database watcher and **Upgrade in Terminal** command to support Flatpak and Snap.

---

## Requirements

- **KDE Plasma 6.0+** (tested on Fedora Linux with Plasma 6)
- `dnf` (DNF4 or DNF5)
- `konsole` (for the **Upgrade in Terminal** action)
- **Optional**: `flatpak` (for Flatpak updates) and `snap` / `snapd` (for Snap updates)

---

## Installation

### Option 1: Install a `.plasmoid` Package

Download the `.plasmoid` archive from [Releases](https://github.com/isg64/dnf-update-plasmoid/releases) or KDE Store, then install it via the terminal:

```bash
kpackagetool6 --type Plasma/Applet --install org.kde.plasma.dnfupdates-2.0.1.plasmoid
```

To upgrade an existing installation:

```bash
kpackagetool6 --type Plasma/Applet --upgrade org.kde.plasma.dnfupdates-2.0.1.plasmoid
```

Alternatively, right-click your desktop or panel → **Add or Manage Widgets…** → **Get New…** → **Install Widget From Local File…** and select the `.plasmoid` file.

### Option 2: Install from Source

```bash
git clone https://github.com/isg64/dnf-update-plasmoid.git
cd dnf-update-plasmoid
./install.sh
```

`install.sh` symlinks the repository into `~/.local/share/plasma/plasmoids/org.kde.plasma.dnfupdates`.

After installing or updating, reload Plasma Shell:

```bash
systemctl --user restart plasma-plasmashell.service
```

### Adding the Widget

1. Right-click your panel or desktop and choose **Add or Manage Widgets…**.
2. Search for **DNF Updates**.
3. Drag it onto your panel or desktop (it also integrates with the System Tray).

---

## Configuration

Right-click the **DNF Updates** icon and select **Configure DNF Updates…**:

| Section | Setting | Default | Description |
| --- | --- | --- | --- |
| **Update Interval** | Update check interval | `1 hour (60m)` | Choose a preset (15m, 30m, 1h, 2h, 4h, 12h, 24h) or select **Custom** (1–10,080 minutes). |
| **Update Interval** | Check for updates when waking from sleep | Enabled | Automatically runs a check 15 seconds after resuming from suspend. |
| **Package Sources** | Include Flatpak updates | Enabled | Check Flatpak system and user remotes via `flatpak remote-ls --updates`. |
| **Package Sources** | Include Snap updates | Enabled | Check Snap Store updates via `snap refresh --list`. |
| **Icon & Appearance** | Icon | `system-software-update` | Choose a custom icon using KDE's icon dialog or reset to default. |
| **Icon & Appearance** | Auto-scale icon to taskbar | Enabled | Matches panel/taskbar icon sizing automatically; disable to use manual scale (50%–200%). |
| **Icon & Appearance** | Dim icon when there are no updates | Enabled | Reduces icon opacity when up to date for a subtle taskbar presence. |
| **Timeout** | Calibrate Timeout | `30000 ms` | Runs live metadata checks across DNF and enabled sources in parallel and sets `timeoutMs = max(sources) + 5000 ms`. |

---

## Development & Packaging

### Standalone Testing

Preview the widget in a standalone window without restarting Plasma:

```bash
plasmawindowed org.kde.plasma.dnfupdates
```

### Building a `.plasmoid` Archive

Package only the plasmoid runtime files (`metadata.json` and `contents/`):

```bash
zip -r org.kde.plasma.dnfupdates-2.0.1.plasmoid metadata.json contents/
```

### Project Structure

```text
.
├── metadata.json                          # Plasma 6 plugin metadata (v2.0.1)
├── install.sh                             # Symlink installer for local development
├── README.md
└── contents/
    ├── config/
    │   ├── config.qml                     # Settings dialog pages
    │   └── main.xml                       # KConfigXT settings schema & defaults
    └── ui/
        ├── main.qml                       # Core controller, timers, DB watcher & upgrade launcher
        ├── CompactRepresentation.qml      # Panel/tray icon, badge & status emblems
        ├── FullRepresentation.qml         # Popup list with collapsible DNF/Flatpak/Snap banners
        ├── configGeneral.qml              # Settings UI & parallel timeout calibrator
        ├── Executor.qml                   # Queued Plasma5Support command runner with timeout
        └── logic.js                       # Output parsers, error detection & display model helpers
```

---

## Support & License

- **Author**: Isaak Beitzel
- **Bug Reports & Feature Requests**: [GitHub Issues](https://github.com/isg64/dnf-update-plasmoid/issues)
- **License**: Released under the **GPL-2.0+** license.
