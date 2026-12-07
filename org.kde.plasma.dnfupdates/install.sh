#!/usr/bin/env bash
set -e

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="${HOME}/.local/share/plasma/plasmoids/org.kde.plasma.dnfupdates"

mkdir -p "${HOME}/.local/share/plasma/plasmoids"
ln -sfn "${DIR}" "${TARGET_DIR}"

echo "DNF Updates plasmoid linked to: ${TARGET_DIR}"

if command -v kpackagetool6 >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --show "${DIR}" || true
fi

echo ""
echo "Installation complete!"
echo "To reload Plasma shell, run: kquitapp6 plasmashell && kstart plasmashell"
echo "Or test standalone with: plasmawindowed org.kde.plasma.dnfupdates"
