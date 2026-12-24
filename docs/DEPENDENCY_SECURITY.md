# Dependency security

## Review — December 24, 2026

The dependency review updates the runtime and test pins and specifically
addresses the known affected FastAPI, python-dotenv, and urllib3 versions.
See the package releases and advisories:

| Dependency | Updated pin |
| --- | --- |
| PlexAPI | 4.18.3 |
| python-dotenv | 1.2.4 |
| FastAPI | 0.168.4 |
| Starlette | 1.11.2 |
| Pydantic | 2.14.4 |
| OpenTelemetry API | 1.46.2 |
| Uvicorn | 0.58.0 |
| Requests | 2.34.2 |
| urllib3 | 2.8.1 |
| pytest | 9.2.0 |
| httpx2 (Starlette TestClient) | 2.18.2 |
| PyInstaller (already pinned) | 6.22.3 |
| pip-audit | 2.10.1 |
| Node.js (CI) | 26.15.1 |

- [FastAPI high-severity advisory](https://github.com/advisories/GHSA-f56c-v883-vx8r)
- [python-dotenv CVE-2026-28684](https://nvd.nist.gov/vuln/detail/CVE-2026-28684)
- [urllib3 CVE-2026-141414](https://nvd.nist.gov/vuln/detail/CVE-2026-141414)
- [Node.js security releases](https://nodejs.org/en/blog/vulnerability)
- [PyInstaller advisory](https://github.com/advisories/GHSA-9fxf-4qw3-ghmr)
- [pip-audit documentation](https://github.com/pypa/pip-audit)

Every GitHub-maintained workflow action is pinned to its reviewed release
commit; Dependabot checks Python requirements and Actions weekly.

## Verification

The Dependency vulnerability audit workflow installs the runtime, development,
packaging, and audit-tool profiles separately on Python 3.12 and 3.13. It checks
dependency consistency and scans every installed Python distribution against
OSV. The actual installed versions and JSON scan report are retained as job
artifacts. CI packaging scripts audit their own resolved build environments
before packaging on the supported Macs. Tag releases require the reusable audit
workflow to succeed before publication; local packagers can opt in using
`PLEX_CURATOR_AUDIT_DEPENDENCIES=1`.

To scan a local virtual environment:
```sh
bash scripts/audit-python-environment.sh .venv/bin/python ./audit-report
```

Findings, scanner errors, and missing reports fail the audit. Do not merge or
release until the upgraded dependencies install successfully, all tests pass,
and the audit reports are reviewed. Configure the audit jobs as required
checks in repository branch protection if not already required.

This review does not imply a zero-vulnerability result. The complete resolved
dependency scan and macOS build have to run in CI. The audit covers Python
package advisories, not all bundled native binaries, macOS frameworks,
FFmpeg installations, Plex Media Server, or Apple TV/Plex app versions.
Keep those updated separately and review their vendor security notices.
