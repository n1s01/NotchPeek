#!/bin/bash
# Installs or updates NotchPeek from the latest release:
#   curl -fsSL https://raw.githubusercontent.com/n1s01/NotchPeek/main/scripts/install.sh | bash
set -euo pipefail

main() {
    local url="https://github.com/n1s01/NotchPeek/releases/latest/download/NotchPeek.zip"
    local signer='identifier "local.notchpeek" and certificate leaf = H"e3661c80a2bcf11474e69d35ac95a43887c5b12b"'
    local dest="$HOME/Applications/NotchPeek.app"

    [[ "$(uname -m)" == arm64 ]] || { echo "NotchPeek needs a Mac with Apple Silicon." >&2; exit 1; }
    WORK="$(mktemp -d)"
    trap 'rm -rf "$WORK"' EXIT

    echo "Downloading NotchPeek..."
    curl -fsSL "$url" -o "$WORK/NotchPeek.zip"
    ditto -x -k "$WORK/NotchPeek.zip" "$WORK"
    # Only a build signed by the author replaces the installed one.
    codesign --verify --strict -R="$signer" "$WORK/NotchPeek.app" 2>/dev/null \
        || { echo "The download is damaged or was not signed by the author, so nothing was installed." >&2; exit 1; }

    pkill -x NotchPeek 2>/dev/null && sleep 0.5 || true
    mkdir -p "$HOME/Applications"
    rm -rf "$dest"
    mv "$WORK/NotchPeek.app" "$dest"
    open "$dest"
    echo "Installed $dest"
}

# Runs only once the whole script has arrived.
main
