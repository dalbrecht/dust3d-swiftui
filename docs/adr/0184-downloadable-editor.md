# ADR 0184: Downloadable editor

Issue: #147.

## Decision

`script/package_release.sh VERSION` makes `dist/release/Mote3D-VERSION.dmg` and a SHA-256 file. It builds the
editor and its two file preview extensions in release mode for arm64 and x86_64 with the existing staging script, then
joins each pair of executables with `lipo`. The app and its extensions get the same version and build number.

The script signs the extensions first, with their sandbox entitlements, and then the app. All use the hardened runtime.
The editor itself stays outside the sandbox, as before.

| Setting | Effect |
| --- | --- |
| `DUST3D_SIGNING_IDENTITY` | Signs with this Developer ID Application certificate. Without it, the signature is ad-hoc. |
| `DUST3D_NOTARY_PROFILE` | Notarizes with this `notarytool` keychain profile and staples the ticket to the DMG. |
| `DUST3D_BUILD_NUMBER` | Sets the build number. The default is 1. |

Before the DMG reaches the output folder, the script opens it and exports a model with the app inside it, once for each
processor type the Mac can run. A failed step leaves an earlier DMG in place.

The "Package macOS app" workflow runs the script on pull requests that change packaging, and by hand. It uses no
credentials and publishes nothing. Its DMG is a workflow artifact that expires after 14 days.

## Consequences

macOS blocks an ad-hoc signed download until the person allows it under Privacy & Security. A public download needs a
paid Apple Developer account.

`release.yml` built the original Qt app until [ADR 0186](0186-remove-qt-application.md) removed it. No workflow publishes a
release yet.

## Not included

Signing with real credentials has not been tried. The launch check uses the command-line export, so it does not open a
window.
