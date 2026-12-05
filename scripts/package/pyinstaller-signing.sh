#!/bin/bash
# Sourced by build-installer.sh. Keep unsigned builds compatible with Bash 3.2.
run_pyinstaller() {
  if [[ -n "${APP_SIGN_IDENTITY:-}" ]]; then
    "$PYINSTALLER" --codesign-identity "$APP_SIGN_IDENTITY" "$@"
  else
    "$PYINSTALLER" "$@"
  fi
}
