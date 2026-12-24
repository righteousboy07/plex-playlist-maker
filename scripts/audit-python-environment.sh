#!/usr/bin/env bash
# Audit the actual installed target environment, not a re-resolved dependency graph.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TARGET_PYTHON="${1:?Usage: audit-python-environment.sh target-python [report-directory]}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
REPORT_DIR="${2:-$WORK/report}"
mkdir -p "$REPORT_DIR"
"$TARGET_PYTHON" -m pip check
"$TARGET_PYTHON" -m pip freeze --all > "$REPORT_DIR/resolved.txt"
"$TARGET_PYTHON" -m venv "$WORK/auditor"
"$WORK/auditor/bin/python" -m pip install -r "$ROOT/backend/requirements-audit.txt"
status=0
"$WORK/auditor/bin/python" -m pip_audit --strict --no-deps --disable-pip \
  -r "$REPORT_DIR/resolved.txt" --vulnerability-service osv --progress-spinner off \
  --format json --output "$REPORT_DIR/pip-audit.json" || status=$?
if [[ -s "$REPORT_DIR/pip-audit.json" ]]; then
  cat "$REPORT_DIR/pip-audit.json"
  printf '\n'
else
  echo "Dependency scan did not produce a report" >&2
  exit 1
fi
exit "$status"
