# Signed Plex Curator releases

The release workflow builds the Intel and Apple Silicon installer packages separately. For production signing, an administrator must add Apple credentials to the repository's **Settings → Secrets and variables → Actions**. Do not commit credentials or send them in chat.

| Type | Name | Value |
| --- | --- | --- |
| Secret | `MACOS_SIGNING_P12_BASE64` | Base64 of a PKCS#12 export containing both Developer ID certificates and their private keys |
| Secret | `MACOS_SIGNING_P12_PASSWORD` | Password for that export |
| Secret | `MACOS_NOTARY_KEY_BASE64` | Base64 of a team App Store Connect API key (`.p8`) that can submit notarization jobs |
| Secret | `MACOS_NOTARY_KEY_ID` | Key ID for the App Store Connect API key |
| Secret | `MACOS_NOTARY_ISSUER_ID` | Issuer ID for that team key |
| Variable | `MACOS_APP_SIGN_IDENTITY` | The full certificate name beginning `Developer ID Application: ` |
| Variable | `MACOS_PKG_SIGN_IDENTITY` | The full certificate name beginning `Developer ID Installer: ` |
| Variable | `MACOS_RELEASE_SIGNING` | Set to `true` only after configuring all of the above |

For a tagged build with signing enabled, GitHub Actions imports the identities into a temporary keychain, signs the app and packaged backend, notarizes and staples each installer package, and verifies its package signature, stapled ticket and Gatekeeper assessment before upload. Missing credentials or failed checks block publication rather than falling back to unsigned packages. The universal DMG contains the two checked packages; the DMG itself is not signed or notarized by this workflow.

Unsigned development builds continue to work when the variable is unset or when the workflow runs on a branch. Branch runs never publish a release. For the first signed release, use a new version tag, check both installer jobs, and test each installer on a supported Mac. The macOS 15 build runners do not verify installation on macOS 12 Monterey.
