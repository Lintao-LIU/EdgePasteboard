#!/bin/zsh
set -euo pipefail

ROOT="${0:A:h}"
APP_NAME="EdgePasteboard"
APP_DIR="${OUTPUT_APP_PATH:-$ROOT/dist/$APP_NAME.app}"
ICON_MASTER="$ROOT/Resources/AppIcon-master.png"
ICON_SET="$ROOT/Resources/AppIcon.iconset"
ICON_FILE="$ROOT/Resources/AppIcon.icns"
ENTITLEMENTS="$ROOT/Config/DirectDistribution.entitlements"
TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/EdgePasteboard-app.XXXXXX")"

cleanup() {
    rm -rf "$TEMP_DIR"
}
trap cleanup EXIT INT TERM

select_signing_identity() {
    local requested="${CODE_SIGN_IDENTITY:-${DEVELOPER_ID_APPLICATION:-}}"
    local identities
    identities="$(security find-identity -v -p codesigning 2>/dev/null || true)"

    if [[ -n "$requested" ]]; then
        local matched
        matched="$(print -r -- "$identities" | grep -F -- "$requested" | head -n 1)"
        if [[ -z "$matched" ]]; then
            print -u2 "error: CODE_SIGN_IDENTITY does not match an available signing identity"
            return 1
        fi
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
    local runtime_mode="$4"
    local -a sign_args
    sign_args=(--force --sign "$identity")
    [[ "$runtime_mode" == "runtime" ]] && sign_args+=(--options runtime)
    [[ "$timestamp_mode" == "timestamp" ]] && sign_args+=(--timestamp)

    while IFS= read -r -d '' item; do
        if [[ "$item" == */Downloader.xpc ]]; then
            codesign "${sign_args[@]}" --preserve-metadata=entitlements "$item"
        else
            codesign "${sign_args[@]}" "$item"
        fi
    done < <(
        find "$app/Contents/Frameworks" -depth \
            \( -type d \( -name '*.framework' -o -name '*.xpc' -o -name '*.appex' -o -name '*.app' \) \
            -o -type f \( -name '*.dylib' -o -name Autoupdate \) \) -print0
    )
}

cd "$ROOT"
swift build -c release

if [[ ! -f "$ICON_FILE" ]]; then
    swift "$ROOT/Tools/generate_app_icon.swift" "$ICON_MASTER"
    rm -rf "$ICON_SET"
    mkdir -p "$ICON_SET"
    sips -z 16 16 "$ICON_MASTER" --out "$ICON_SET/icon_16x16.png" >/dev/null
    sips -z 32 32 "$ICON_MASTER" --out "$ICON_SET/icon_16x16@2x.png" >/dev/null
    sips -z 32 32 "$ICON_MASTER" --out "$ICON_SET/icon_32x32.png" >/dev/null
    sips -z 64 64 "$ICON_MASTER" --out "$ICON_SET/icon_32x32@2x.png" >/dev/null
    sips -z 128 128 "$ICON_MASTER" --out "$ICON_SET/icon_128x128.png" >/dev/null
    sips -z 256 256 "$ICON_MASTER" --out "$ICON_SET/icon_128x128@2x.png" >/dev/null
    sips -z 256 256 "$ICON_MASTER" --out "$ICON_SET/icon_256x256.png" >/dev/null
    sips -z 512 512 "$ICON_MASTER" --out "$ICON_SET/icon_256x256@2x.png" >/dev/null
    sips -z 512 512 "$ICON_MASTER" --out "$ICON_SET/icon_512x512.png" >/dev/null
    cp "$ICON_MASTER" "$ICON_SET/icon_512x512@2x.png"
    iconutil -c icns "$ICON_SET" -o "$ICON_FILE"
fi

TEMP_APP="$TEMP_DIR/$APP_NAME.app"
mkdir -p \
    "$TEMP_APP/Contents/MacOS" \
    "$TEMP_APP/Contents/Resources" \
    "$TEMP_APP/Contents/Frameworks"
cp "$ROOT/.build/release/$APP_NAME" "$TEMP_APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$TEMP_APP/Contents/Info.plist"
cp "$ICON_FILE" "$TEMP_APP/Contents/Resources/AppIcon.icns"

LOCALIZATION_ROOT="$ROOT/Sources/EdgePasteboard/Localization"
if [[ -d "$LOCALIZATION_ROOT" ]]; then
    for localization in "$LOCALIZATION_ROOT"/*.lproj(N); do
        ditto "$localization" "$TEMP_APP/Contents/Resources/${localization:t}"
    done
fi

SPARKLE_FRAMEWORK="$(
    find "$ROOT/.build" -path '*/release/Sparkle.framework' -type d -print -quit
)"
if [[ -z "$SPARKLE_FRAMEWORK" ]]; then
    print -u2 "error: SwiftPM did not produce Sparkle.framework"
    exit 1
fi
ditto "$SPARKLE_FRAMEWORK" "$TEMP_APP/Contents/Frameworks/Sparkle.framework"

if ! otool -l "$TEMP_APP/Contents/MacOS/$APP_NAME" \
    | grep -Fq '@executable_path/../Frameworks'; then
    install_name_tool -add_rpath '@executable_path/../Frameworks' \
        "$TEMP_APP/Contents/MacOS/$APP_NAME"
fi

BUNDLE_IDENTIFIER_VALUE="${EDGEPASTEBOARD_BUNDLE_IDENTIFIER:-io.gitee.beyondego.edgepasteboard}"
MARKETING_VERSION_VALUE="${MARKETING_VERSION:-0.1.0}"
BUILD_NUMBER_VALUE="${CURRENT_PROJECT_VERSION:-1}"
/usr/libexec/PlistBuddy -c \
    "Set :CFBundleIdentifier $BUNDLE_IDENTIFIER_VALUE" \
    "$TEMP_APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c \
    "Set :CFBundleShortVersionString $MARKETING_VERSION_VALUE" \
    "$TEMP_APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c \
    "Set :CFBundleVersion $BUILD_NUMBER_VALUE" \
    "$TEMP_APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c \
    "Set :LSMinimumSystemVersion 14.0" \
    "$TEMP_APP/Contents/Info.plist"
plutil -lint "$TEMP_APP/Contents/Info.plist" >/dev/null

IDENTITY="$(select_signing_identity)"
if [[ -n "$IDENTITY" ]]; then
    sign_nested_code "$TEMP_APP" "$IDENTITY" timestamp runtime
    codesign --force --sign "$IDENTITY" --options runtime --timestamp \
        --entitlements "$ENTITLEMENTS" "$TEMP_APP"
    if [[ "$IDENTITY" == "Developer ID Application:"* ]]; then
        SIGNING_STATUS="developer-id"
    else
        SIGNING_STATUS="development-certificate"
    fi
else
    sign_nested_code "$TEMP_APP" - no-timestamp no-runtime
    codesign --force --sign - \
        --entitlements "$ENTITLEMENTS" "$TEMP_APP"
    SIGNING_STATUS="ad-hoc"
fi

codesign --verify --deep --strict --verbose=2 "$TEMP_APP"
rm -rf "$APP_DIR"
mkdir -p "${APP_DIR:h}"
ditto "$TEMP_APP" "$APP_DIR"

print "app=$APP_DIR"
print "signing=$SIGNING_STATUS"
if [[ "$SIGNING_STATUS" == "ad-hoc" ]]; then
    print "gatekeeper=not-for-distribution"
    print "privacy_permissions=unstable-across-rebuilds"
fi
