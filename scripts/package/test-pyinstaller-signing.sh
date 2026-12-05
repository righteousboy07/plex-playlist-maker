#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
source "$ROOT/pyinstaller-signing.sh"

# Capture the real helper's argument vector without calling PyInstaller or signing.
PYINSTALLER=capture_arguments
capture_arguments() { printf '<%s>\n' "$@"; }

unset APP_SIGN_IDENTITY
expected=$'<--onefile>\n<path with spaces>'
[[ "$(run_pyinstaller --onefile "path with spaces")" == "$expected" ]]
APP_SIGN_IDENTITY=""
[[ "$(run_pyinstaller --onefile "path with spaces")" == "$expected" ]]

APP_SIGN_IDENTITY="Developer ID Application: Example (TEAMID)"
expected=$'<--codesign-identity>\n<Developer ID Application: Example (TEAMID)>\n<--onefile>\n<path with spaces>'
[[ "$(run_pyinstaller --onefile "path with spaces")" == "$expected" ]]

echo "PyInstaller signing arguments verified (unset, empty, and configured identity)."
