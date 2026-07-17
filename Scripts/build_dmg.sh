#!/bin/zsh
set -euo pipefail

ROOT="${0:A:h:h}"
APP_NAME="${APP_NAME:-EdgePasteboard}"
SCHEME="${SCHEME:-EdgePasteboard}"
CONFIGURATION="${CONFIGURATION:-Release}"
DIST_DIR="${DIST_DIR:-$ROOT/dist}"
ENTITLEMENTS="${DIRECT_ENTITLEMENTS:-$ROOT/Config/DirectDistribution.entitlements}"
TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/EdgePasteboard-dmg.XXXXXX")"
DERIVED_DATA="$TEMP_DIR/DerivedData"
STAGING_DIR="$TEMP_DIR/staging"
MOUNT_POINT="$TEMP_DIR/mount"
COPY_TEST_DIR="$TEMP_DIR/copy-test"
MOUNTED=0

cleanup() {
    set +e
    if (( MOUNTED )); then
        hdiutil detach "$MOUNT_POINT" -quiet >/dev/null 2>&1
    fi
    rm -rf "$TEMP_DIR"
}
trap cleanup EXIT INT TERM

cd "$ROOT"

fail() {
    print -u2 "error: $*"
    exit 1
}

plist_value() {
    /usr/libexec/PlistBuddy -c "Print :$2" "$1" 2>/dev/null || true
}

select_signing_identity() {
    local requested="${CODE_SIGN_IDENTITY:-${DEVELOPER_ID_APPLICATION:-}}"
    local identities
    identities="$(security find-identity -v -p codesigning 2>/dev/null || true)"

    if [[ -n "$requested" ]]; then
        local matched
        matched="$(print -r -- "$identities" | grep -F -- "$requested" | head -n 1)"
        [[ -n "$matched" ]] \
            || fail "CODE_SIGN_IDENTITY does not match an available signing identity"
        print -r -- "$matched" | awk -F '"' '{print $2}'
        return 0
    fi

    print -r -- "$identities" | awk -F '"' '
        /Developer ID Application:/{print $2; found=1; exit}
        /Apple Development:/{development=$2}
        END {if (!found && development != "") print development}
    '
}

sign_nested_code() {
    local app="$1"
    local identity="$2"
    local timestamp_mode="$3"
    local -a sign_args
    sign_args=(--force --sign "$identity" --options runtime)
    [[ "$timestamp_mode" == "timestamp" ]] && sign_args+=(--timestamp)

    if [[ -d "$app/Contents/Frameworks" ]]; then
        while IFS= read -r -d '' item; do
            codesign "${sign_args[@]}" "$item"
        done < <(
            find "$app/Contents/Frameworks" -depth \
                \( -type d \( -name '*.framework' -o -name '*.xpc' -o -name '*.appex' -o -name '*.app' \) \
                -o -type f -name '*.dylib' \) -print0
        )
    fi
}

[[ -f "$ENTITLEMENTS" ]] || fail "missing direct-distribution entitlements: $ENTITLEMENTS"
plutil -lint "$ENTITLEMENTS" >/dev/null || fail "invalid entitlements: $ENTITLEMENTS"
command -v xcodebuild >/dev/null || fail "xcodebuild is required"
command -v hdiutil >/dev/null || fail "hdiutil is required"

typeset -a container_args
typeset -a build_overrides
build_overrides=()
[[ -n "${EDGEPASTEBOARD_BUNDLE_IDENTIFIER:-}" ]] \
    && build_overrides+=("EDGEPASTEBOARD_BUNDLE_IDENTIFIER=$EDGEPASTEBOARD_BUNDLE_IDENTIFIER")
[[ -n "${MARKETING_VERSION:-}" ]] \
    && build_overrides+=("MARKETING_VERSION=$MARKETING_VERSION")
[[ -n "${CURRENT_PROJECT_VERSION:-}" ]] \
    && build_overrides+=("CURRENT_PROJECT_VERSION=$CURRENT_PROJECT_VERSION")

if [[ -n "${WORKSPACE_PATH:-}" ]]; then
    [[ -d "$WORKSPACE_PATH" ]] || fail "workspace not found: $WORKSPACE_PATH"
    container_args=(-workspace "$WORKSPACE_PATH")
elif [[ -n "${PROJECT_PATH:-}" ]]; then
    [[ -d "$PROJECT_PATH" ]] || fail "project not found: $PROJECT_PATH"
    container_args=(-project "$PROJECT_PATH")
else
    projects=("$ROOT"/*.xcodeproj(N))
    (( ${#projects[@]} == 1 )) || fail "set PROJECT_PATH or WORKSPACE_PATH (expected one root .xcodeproj)"
    container_args=(-project "$projects[1]")
fi

print "==> Xcode $CONFIGURATION build"
xcodebuild "${container_args[@]}" \
    -scheme "$SCHEME" \
    -configuration "$CONFIGURATION" \
    -destination 'generic/platform=macOS' \
    -derivedDataPath "$DERIVED_DATA" \
    -quiet \
    "${build_overrides[@]}" \
    CODE_SIGNING_ALLOWED=NO \
    build

BUILT_APP="$(find "$DERIVED_DATA/Build/Products/$CONFIGURATION" -maxdepth 2 -type d -name "$APP_NAME.app" -print -quit)"
[[ -n "$BUILT_APP" && -d "$BUILT_APP" ]] || fail "Xcode did not produce $APP_NAME.app"

INFO_PLIST="$BUILT_APP/Contents/Info.plist"
[[ -f "$INFO_PLIST" ]] || fail "built app has no Info.plist"
plutil -lint "$INFO_PLIST" >/dev/null || fail "built app has an invalid Info.plist"

VERSION="$(plist_value "$INFO_PLIST" CFBundleShortVersionString)"
BUILD_NUMBER="$(plist_value "$INFO_PLIST" CFBundleVersion)"
BUNDLE_ID="$(plist_value "$INFO_PLIST" CFBundleIdentifier)"
EXECUTABLE="$(plist_value "$INFO_PLIST" CFBundleExecutable)"
MINIMUM_SYSTEM="$(plist_value "$INFO_PLIST" LSMinimumSystemVersion)"

print -r -- "$VERSION" | grep -Eq '^[0-9]+([.][0-9]+){1,3}$' \
    || fail "invalid CFBundleShortVersionString: $VERSION"
print -r -- "$BUILD_NUMBER" | grep -Eq '^[0-9]+$' \
    || fail "invalid CFBundleVersion: $BUILD_NUMBER"
[[ -n "$BUNDLE_ID" ]] || fail "CFBundleIdentifier is empty"
[[ -n "$EXECUTABLE" && -x "$BUILT_APP/Contents/MacOS/$EXECUTABLE" ]] \
    || fail "CFBundleExecutable is missing or not executable"
[[ -n "$MINIMUM_SYSTEM" ]] || fail "LSMinimumSystemVersion is missing"

if [[ "$BUNDLE_ID" == com.codex.* ]]; then
    print -u2 "warning: using placeholder bundle identifier $BUNDLE_ID; override it for release"
fi

SIGNED_APP="$TEMP_DIR/$APP_NAME.app"
ditto "$BUILT_APP" "$SIGNED_APP"

IDENTITY="$(select_signing_identity)"
if [[ -n "$IDENTITY" ]]; then
    sign_nested_code "$SIGNED_APP" "$IDENTITY" timestamp
    codesign --force --sign "$IDENTITY" --options runtime --timestamp \
        --entitlements "$ENTITLEMENTS" "$SIGNED_APP"
    if [[ "$IDENTITY" == "Developer ID Application:"* ]]; then
        SIGNING_STATUS="developer-id"
    else
        SIGNING_STATUS="development-certificate"
    fi
else
    sign_nested_code "$SIGNED_APP" - no-timestamp
    codesign --force --sign - --options runtime \
        --entitlements "$ENTITLEMENTS" "$SIGNED_APP"
    SIGNING_STATUS="ad-hoc"
fi

codesign --verify --deep --strict --verbose=4 "$SIGNED_APP"

mkdir -p "$DIST_DIR" "$STAGING_DIR"
rm -rf "$DIST_DIR/$APP_NAME.app"
ditto "$SIGNED_APP" "$DIST_DIR/$APP_NAME.app"
ditto "$SIGNED_APP" "$STAGING_DIR/$APP_NAME.app"
ln -s /Applications "$STAGING_DIR/Applications"

SAFE_VERSION="${VERSION//[^A-Za-z0-9._-]/-}"
FINAL_DMG="$DIST_DIR/$APP_NAME-$SAFE_VERSION-macOS.dmg"
CHECKSUM_FILE="$FINAL_DMG.sha256"
TEMP_DMG="$TEMP_DIR/$APP_NAME.dmg"
VOLUME_NAME="Edge Pasteboard $VERSION"

print "==> Create DMG"
hdiutil create \
    -volname "$VOLUME_NAME" \
    -fs HFS+ \
    -format UDZO \
    -imagekey zlib-level=9 \
    -srcfolder "$STAGING_DIR" \
    "$TEMP_DMG" >/dev/null

rm -f "$FINAL_DMG"
mv "$TEMP_DMG" "$FINAL_DMG"

if [[ "$SIGNING_STATUS" == "developer-id" ]]; then
    codesign --force --sign "$IDENTITY" --timestamp "$FINAL_DMG"
    codesign --verify --verbose=2 "$FINAL_DMG"
fi

NOTARIZATION_STATUS="not-submitted"
if [[ -n "${NOTARYTOOL_PROFILE:-}" ]]; then
    [[ "$SIGNING_STATUS" == "developer-id" ]] \
        || fail "NOTARYTOOL_PROFILE requires a Developer ID Application signature"
    print "==> Submit DMG for notarization"
    xcrun notarytool submit "$FINAL_DMG" \
        --keychain-profile "$NOTARYTOOL_PROFILE" \
        --wait
    xcrun stapler staple "$FINAL_DMG"
    xcrun stapler validate "$FINAL_DMG"
    NOTARIZATION_STATUS="accepted-and-stapled"
fi

CHECKSUM="$(shasum -a 256 "$FINAL_DMG" | awk '{print $1}')"
print -r -- "$CHECKSUM  ${FINAL_DMG:t}" > "$CHECKSUM_FILE"

print "==> Verify and mount DMG"
hdiutil verify "$FINAL_DMG" >/dev/null
mkdir -p "$MOUNT_POINT"
hdiutil attach -readonly -nobrowse -mountpoint "$MOUNT_POINT" "$FINAL_DMG" >/dev/null
MOUNTED=1

[[ -d "$MOUNT_POINT/$APP_NAME.app" ]] || fail "DMG does not contain $APP_NAME.app"
[[ -L "$MOUNT_POINT/Applications" ]] || fail "DMG does not contain the Applications symlink"
[[ "$(readlink "$MOUNT_POINT/Applications")" == "/Applications" ]] \
    || fail "Applications symlink has the wrong target"

mkdir -p "$COPY_TEST_DIR"
ditto "$MOUNT_POINT/$APP_NAME.app" "$COPY_TEST_DIR/$APP_NAME.app"
codesign --verify --deep --strict --verbose=2 "$COPY_TEST_DIR/$APP_NAME.app"
EDGE_PASTEBOARD_SELF_TEST=1 \
    "$COPY_TEST_DIR/$APP_NAME.app/Contents/MacOS/$EXECUTABLE"

hdiutil detach "$MOUNT_POINT" -quiet
MOUNTED=0

GATEKEEPER_STATUS="rejected-or-unavailable"
if spctl --assess --type execute --verbose=2 "$DIST_DIR/$APP_NAME.app" >/dev/null 2>&1; then
    GATEKEEPER_STATUS="accepted"
fi

if [[ "$NOTARIZATION_STATUS" == "accepted-and-stapled" ]]; then
    spctl --assess --type open --context context:primary-signature \
        --verbose=2 "$FINAL_DMG"
fi

APP_SIZE="$(du -sh "$DIST_DIR/$APP_NAME.app" | awk '{print $1}')"
DMG_SIZE="$(du -h "$FINAL_DMG" | awk '{print $1}')"

print ""
print "app=$DIST_DIR/$APP_NAME.app"
print "dmg=$FINAL_DMG"
print "checksum_file=$CHECKSUM_FILE"
print "sha256=$CHECKSUM"
print "version=$VERSION"
print "build=$BUILD_NUMBER"
print "bundle_id=$BUNDLE_ID"
print "minimum_macos=$MINIMUM_SYSTEM"
print "app_size=$APP_SIZE"
print "dmg_size=$DMG_SIZE"
print "signing=$SIGNING_STATUS"
print "notarization=$NOTARIZATION_STATUS"
print "gatekeeper=$GATEKEEPER_STATUS"

if [[ "$SIGNING_STATUS" == "ad-hoc" ]]; then
    print "warning=This test DMG is not suitable for public distribution; rebuilt versions have a new code identity, so macOS privacy permissions cannot carry over."
elif [[ "$NOTARIZATION_STATUS" != "accepted-and-stapled" ]]; then
    print "warning=The app has a certificate signature, but this DMG was not notarized for public distribution."
fi
