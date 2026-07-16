# Signing and distribution

Edge Pasteboard has two independent release paths. The website build is a
Developer ID signed and notarized DMG. TestFlight uses an App Store Connect
archive with App Sandbox enabled; it does not use the DMG.

## Prerequisites

- Active Apple Developer Program membership and the team's Team ID.
- A permanent reverse-DNS Bundle ID owned by that team.
- `Developer ID Application` certificate for website distribution.
- Apple Distribution/development signing assets and an App Store Connect macOS
  app record for TestFlight.
- Xcode 26 and its command-line tools selected with `xcode-select`.

Credentials, Team IDs, Apple IDs, passwords, and API private keys must not be
stored in this repository.

## Local test DMG

Run:

```sh
Scripts/build_dmg.sh
```

The script performs an Xcode Release build, validates Info.plist version fields,
signs the app, creates the Applications symlink, creates and mounts the DMG,
copies the app to a temporary directory, runs its built-in clipboard self-check,
and verifies its signature. It never writes to `/Applications`.

When no Developer ID Application identity is available, the script deliberately
uses an ad-hoc signature. The resulting DMG is useful for local testing only;
Gatekeeper rejection and `not-submitted` notarization are expected.

The default output is:

```text
dist/EdgePasteboard-{version}-macOS.dmg
```

Use `PROJECT_PATH`, `WORKSPACE_PATH`, `SCHEME`, `CONFIGURATION`, or `DIST_DIR`
to override build discovery. After the project includes `Config/Base.xcconfig`,
the script forwards these optional build-setting overrides:

```sh
EDGEPASTEBOARD_BUNDLE_IDENTIFIER=com.yourcompany.EdgePasteboard \
MARKETING_VERSION=1.0.0 \
CURRENT_PROJECT_VERSION=42 \
Scripts/build_dmg.sh
```

## Developer ID and notarization

Confirm the certificate is available:

```sh
security find-identity -v -p codesigning
```

The script automatically selects the first valid `Developer ID Application`
identity. To require a particular one, pass its exact name or hash:

```sh
DEVELOPER_ID_APPLICATION="Developer ID Application: Company Name (TEAMID)" \
Scripts/build_dmg.sh
```

Store notarization credentials once in the login keychain. Either an App Store
Connect API key or an Apple ID app-specific password can be used; follow
`xcrun notarytool store-credentials --help`. For example:

```sh
xcrun notarytool store-credentials EdgePasteboard-Notary \
  --apple-id "developer@example.com" \
  --team-id "TEAMID" \
  --password "APP-SPECIFIC-PASSWORD"
```

Do not put that command or its secrets in a project script. Build, submit, wait,
and staple with:

```sh
NOTARYTOOL_PROFILE=EdgePasteboard-Notary Scripts/build_dmg.sh
```

The formal flow must finish with all of these passing:

```sh
codesign --verify --deep --strict --verbose=4 dist/EdgePasteboard.app
spctl --assess --type execute --verbose=4 dist/EdgePasteboard.app
xcrun stapler validate dist/EdgePasteboard-*-macOS.dmg
spctl --assess --type open --context context:primary-signature \
  --verbose=4 dist/EdgePasteboard-*-macOS.dmg
```

The website build uses `Config/DirectDistribution.entitlements`, Hardened
Runtime, secure timestamping, Developer ID signing, notarization, and stapling.

## TestFlight / Mac App Store

The App Store configuration uses `Config/AppStore.entitlements`: App Sandbox is
enabled and only app-scoped security-scoped bookmarks are requested. It does not
request network, camera, microphone, contacts, or broad file-system access.

Before archiving:

1. Replace the placeholder Bundle ID and choose the correct Development Team.
2. Create the matching macOS app in App Store Connect.
3. Attach `Config/AppStore.xcconfig` and `Config/AppStore.entitlements` to the
   Store/Archive configuration in Xcode.
4. Confirm all persisted file URLs use security-scoped bookmarks and balance
   `startAccessingSecurityScopedResource()` with `stopAccessing...`.
5. Archive for `generic/platform=macOS`, then use Organizer to Validate App.
6. Upload only after the account holder explicitly chooses to do so.

Inspect the exported archive before upload:

```sh
codesign -d --entitlements :- \
  path/to/EdgePasteboard.xcarchive/Products/Applications/EdgePasteboard.app
```

The output must include `com.apple.security.app-sandbox = true`. A Developer ID
DMG signature is not valid for TestFlight, and an App Store signature is not the
website DMG signing path.
