# DNF Updates - KDE Plasma 6 Plasmoid

A KDE Plasma 6 widget ("plasmoid") that periodically checks for package updates using `dnf check-update`, counts available updates, and displays the count as a badge over the update icon in your panel or system tray.

## Features

- **Update Count Badge**: Displays the exact number of available package updates as a badge overlay on the update icon.
- **Adjustable Icon Size**: Customize the icon scale (from 50% to 200%) via the configuration slider and percentage box to match other panel icons.
- **Variable Interval**: The update check frequency is fully customizable (e.g., 15m, 30m, 1h, 2h, 4h, 12h, 24h, or custom minutes) and can be changed anytime via the graphical configuration menu.
- **Detailed Popup View**: Clicking the widget opens a full list of available updates with package names, versions, and repositories, plus a quick search filter.
- **One-Click Actions**:
  - Right-click menu action: **Check for Updates** (triggers immediate re-check).
  - Popup action: **Upgrade in Terminal** (launches `konsole` with `sudo dnf upgrade`).

## Installation

The widget is installed in:
`~/.local/share/plasma/plasmoids/org.kde.plasma.dnfupdates`

To link or reinstall from this source directory:
```bash
./install.sh
```

To add it to your Plasma desktop or panel:
1. Right-click on your panel or desktop.
2. Select **Add Widgets...**
3. Search for **DNF Updates**.
4. Drag and drop it onto your panel or desktop.

## Configuration Menu

Right-click the **DNF Updates** icon on your panel and select **Configure DNF Updates...**:

- **Update Interval**: Choose a preset (e.g., 30m, 1h) or enter custom minutes, and toggle automatic checks when waking from sleep (enabled by default).
- **Icon & Appearance**: Choose a custom widget icon (defaults to `system-software-update`), auto-scale the icon to the taskbar (enabled by default) or adjust the **Icon scale** slider/percentage box (50%–200%), and toggle dimming when up to date.
- **Timeout**: Click **Calibrate Timeout** to measure a full repo metadata redownload and set `timeoutMs` to that duration + 5000 ms.

## Testing

To launch the plasmoid in standalone windowed mode:
```bash
plasmawindowed org.kde.plasma.dnfupdates
```
