#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
case "$#:$*" in
    '0:') notarize=yes ;;
    '1:--unnotarized') notarize=no ;;
    *) printf '%s\n' 'Usage: sh Scripts/package-release.sh [--unnotarized]' >&2; exit 1 ;;
esac

if [ "$notarize" = yes ]; then
    : "${DEVELOPER_ID:?Set DEVELOPER_ID to the Developer ID Application identity in your Keychain}"
    : "${NOTARY_PROFILE:?Set NOTARY_PROFILE to the notarytool profile in your Keychain}"
    case "$DEVELOPER_ID" in
        'Developer ID Application: '*) ;;
        *) printf '%s\n' 'A Developer ID Application identity is required.' >&2; exit 1 ;;
    esac
fi

make build ARCHS="arm64 x86_64"
app=build/ToolBox.app
sparkle="$app/Contents/Frameworks/Sparkle.framework"
tools=build/dependencies/Sparkle-2.11.0/bin
account=galilei13.ToolBox
version=$(plutil -extract CFBundleShortVersionString raw -o - Info.plist)
test "$("$tools/generate_keys" --account "$account" -p)" = "$(plutil -extract SUPublicEDKey raw -o - Info.plist)"
for setting in SUVerifyUpdateBeforeExtraction SURequireSignedFeed SURequireFeedBundleIdentifier; do
    test "$(plutil -extract "$setting" raw -o - Info.plist)" = true
done

release="build/release-v$version"
archive="ToolBox-$version-macOS.dmg"
mkdir "$release"
stage=$(mktemp -d build/dmg-staging.XXXXXX)
trap 'rm -rf "$stage"' EXIT

sign() {
    codesign --force --timestamp --options runtime --preserve-metadata=entitlements --sign "$DEVELOPER_ID" "$1"
}

if [ "$notarize" = yes ]; then
    for helper in "$sparkle"/Versions/B/XPCServices/*.xpc; do
        sign "$helper"
    done
    sign "$sparkle/Versions/B/Updater.app"
    sign "$sparkle/Versions/B/Autoupdate"
    sign "$sparkle"
    sign "$app"

    ditto -c -k --keepParent "$app" "$stage/notary-submission.zip"
    xcrun notarytool submit "$stage/notary-submission.zip" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
    spctl --assess --type execute --verbose "$app"
fi
codesign --verify --deep --strict "$app"

mkdir "$stage/image"
ditto "$app" "$stage/image/ToolBox.app"
ln -s /Applications "$stage/image/Applications"
hdiutil create -quiet -volname ToolBox -srcfolder "$stage/image" -fs APFS -format ULFO "$release/$archive"
if [ "$notarize" = yes ]; then
    codesign --sign "$DEVELOPER_ID" --timestamp "$release/$archive"
    xcrun notarytool submit "$release/$archive" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$release/$archive"
    xcrun stapler validate "$release/$archive"
fi
hdiutil verify "$release/$archive"

"$tools/generate_appcast" --account "$account" --maximum-deltas 0 \
    --download-url-prefix "https://github.com/galilei13/ToolBox/releases/download/v$version/" "$release"
"$tools/sign_update" --account "$account" --verify "$release/appcast.xml"
signature=$(xmllint --xpath "string(//*[local-name()='enclosure']/@*[local-name()='edSignature'])" "$release/appcast.xml")
test -n "$signature"
"$tools/sign_update" --account "$account" --verify "$release/$archive" "$signature"
printf '\nRelease assets ready in %s\n' "$release"
