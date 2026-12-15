#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
: "${DEVELOPER_ID:?Set DEVELOPER_ID to the Developer ID Application identity in your Keychain}"
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to the notarytool profile in your Keychain}"
case "$DEVELOPER_ID" in
    'Developer ID Application: '*) ;;
    *) printf '%s\n' 'A Developer ID Application identity is required.' >&2; exit 1 ;;
esac

make build ARCHS="arm64 x86_64"
app=build/ToolBox.app
sparkle="$app/Contents/Frameworks/Sparkle.framework"
tools=build/dependencies/Sparkle-2.11.0/bin
account=galilei13.ToolBox
version=$(plutil -extract CFBundleShortVersionString raw -o - Info.plist)
release="build/release-v$version"
archive="ToolBox-$version-macOS.zip"
mkdir "$release"

test "$("$tools/generate_keys" --account "$account" -p)" = "$(plutil -extract SUPublicEDKey raw -o - Info.plist)"
for setting in SUVerifyUpdateBeforeExtraction SURequireSignedFeed SURequireFeedBundleIdentifier; do
    test "$(plutil -extract "$setting" raw -o - Info.plist)" = true
done

sign() {
    codesign --force --timestamp --options runtime --preserve-metadata=entitlements --sign "$DEVELOPER_ID" "$1"
}

for helper in "$sparkle"/Versions/B/XPCServices/*.xpc; do
    sign "$helper"
done
sign "$sparkle/Versions/B/Updater.app"
sign "$sparkle/Versions/B/Autoupdate"
sign "$sparkle"
sign "$app"
codesign --verify --deep --strict "$app"

notary_zip="$release/notary-submission.zip"
ditto -c -k --keepParent "$app" "$notary_zip"
xcrun notarytool submit "$notary_zip" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$app"
xcrun stapler validate "$app"
spctl --assess --type execute --verbose "$app"
rm "$notary_zip"
ditto -c -k --keepParent "$app" "$release/$archive"

"$tools/generate_appcast" --account "$account" --maximum-deltas 0 \
    --download-url-prefix "https://github.com/galilei13/ToolBox/releases/download/v$version/" "$release"
"$tools/sign_update" --account "$account" --verify "$release/appcast.xml"
signature=$(xmllint --xpath "string(//*[local-name()='enclosure']/@*[local-name()='edSignature'])" "$release/appcast.xml")
"$tools/sign_update" --account "$account" --verify "$release/$archive" "$signature"
printf '\nRelease assets ready in %s\n' "$release"
