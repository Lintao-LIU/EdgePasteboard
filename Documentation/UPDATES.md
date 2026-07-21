# Gitee application updates

Edge Pasteboard uses Sparkle 2 in manual mode. The application never schedules
background checks. It contacts the signed feed only after the user chooses
“检查更新…”, then asks for confirmation before installing and restarting.

## Hosting

- Feed: `https://gitee.com/beyondego/EdgePasteboard/raw/main/appcast.xml`
- Release page: `https://gitee.com/beyondego/EdgePasteboard/releases`
- Update archive: the `EdgePasteboard-<version>-macOS.zip` asset of each Release

The DMG remains the normal first-install download. The ZIP is consumed by
Sparkle and should not be renamed or manually unpacked by users.

## Signing key

The current public key is committed in `Resources/Info.plist`. Its private key
is stored in the login keychain under the Sparkle account
`io.gitee.beyondego.edgepasteboard`; it must never be committed or uploaded.

After resolving Swift packages, locate the official Sparkle key tool and print
the existing public key with:

```bash
GENERATE_KEYS="$(find .build/artifacts -type f -name generate_keys -perm -111 -print -quit)"
"$GENERATE_KEYS" --account io.gitee.beyondego.edgepasteboard -p
```

Back up the private key once to encrypted offline storage. The export path must
be outside this repository:

```bash
"$GENERATE_KEYS" \
  --account io.gitee.beyondego.edgepasteboard \
  -x /secure/offline/location/EdgePasteboard-Sparkle-private-key
```

Losing this key prevents existing installations from accepting future updates.

## Release order

1. Increase both `MARKETING_VERSION` and the numeric
   `CURRENT_PROJECT_VERSION`; build numbers must never go backwards.
2. Add the Simplified Chinese default
   `Documentation/RELEASE_NOTES_v<version>.md` plus `.en.md`, `.zh-HK.md`, and
   `.zh-TW.md` variants, then commit and tag the release source. These files can
   be used directly for the matching Gitee Release descriptions. Do not add the
   newly generated appcast to this commit.
3. Build all public assets and the signed feed:

```bash
MARKETING_VERSION=1.0.1 \
CURRENT_PROJECT_VERSION=10 \
UPDATE_APPCAST=1 \
Scripts/build_dmg.sh
```

4. Create the matching `v<version>` Gitee Release and upload the DMG, ZIP and
   both `.sha256` files from `dist/`.
5. Confirm the ZIP's Gitee download URL returns successfully.
6. Commit the newly generated `appcast.xml` and push `main`. Publish the feed
   only after the referenced Release asset exists and its URL returns HTTP 200.

The generated item contains four embedded Markdown `description` elements with
explicit `xml:lang` values: `en`, `zh-Hans`, `zh-HK`, and `zh-TW`. The release
script parses and updates the XML before the final EdDSA signature, then verifies
both the signature and the four localized nodes. All four notes files are
required when `UPDATE_APPCAST=1`.

`appcast.xml` is cryptographically signed. Never edit it by hand; rebuild it
with the same EdDSA key. `RELEASE_NOTES_EN_FILE`,
`RELEASE_NOTES_ZH_HANS_FILE`, `RELEASE_NOTES_ZH_HK_FILE`,
`RELEASE_NOTES_ZH_TW_FILE`, `APPCAST_OUTPUT_PATH`, `SPARKLE_KEY_ACCOUNT`, and
`SPARKLE_PRIVATE_KEY_FILE` are available for CI or non-default layouts. The
legacy `RELEASE_NOTES_FILE` override remains an alias for the Simplified Chinese
source.

## Trust boundaries

Sparkle verifies the signed feed and the ZIP signature before extraction, so
modified update files are rejected before installation. The application bundle
still needs a stable Developer ID signature and Apple notarization for reliable
Gatekeeper behavior and preservation of Accessibility permission across
releases. Ad-hoc packages are suitable only for testing.
