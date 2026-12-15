#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
repo=galilei13/ToolBox
account=galilei13.ToolBox
version=$(plutil -extract CFBundleShortVersionString raw -o - Info.plist)
printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'
tag="v$version"
release="build/release-$tag"
dmg="$release/ToolBox-$version-macOS.dmg"
feed="$release/appcast.xml"
signer=build/dependencies/Sparkle-2.11.0/bin/sign_update

test -z "$(git status --porcelain)"
commit=$(git rev-parse HEAD)
test "$commit" = "$(gh api "repos/$repo/commits/main" --jq .sha)"
test "$(xmllint --xpath "string(//*[local-name()='enclosure']/@url)" "$feed")" = \
    "https://github.com/$repo/releases/download/$tag/$(basename "$dmg")"
test "$(xmllint --xpath "string(/rss/channel/item/*[local-name()='version'])" "$feed")" = \
    "$(plutil -extract CFBundleVersion raw -o - Info.plist)"

"$signer" --account "$account" --verify "$feed"
signature=$(xmllint --xpath "string(//*[local-name()='enclosure']/@*[local-name()='edSignature'])" "$feed")
test -n "$signature"
"$signer" --account "$account" --verify "$dmg" "$signature"

if xcrun stapler validate "$dmg" >/dev/null 2>&1; then
    status="Apple-notarized disk image."
else
    status="This DMG is not Apple-notarized. macOS Gatekeeper may block the downloaded app. Building from source is also available."
fi

if ! gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
    gh release create "$tag" --repo "$repo" --target "$commit" --draft \
        --title "ToolBox $version" --notes-file - <<NOTES
Download **$(basename "$dmg")** for Intel and Apple Silicon Macs running macOS 13 or later. Open the disk image and drag ToolBox into Applications.

$status

ToolBox checks for updates about once a day while it is running. You can also use **Settings → Check for Updates…**. Sparkle validates the signed feed and disk image before installation.
NOTES
fi
test "$(gh release view "$tag" --repo "$repo" --json isDraft --jq .isDraft)" = true
test "$(gh release view "$tag" --repo "$repo" --json targetCommitish --jq .targetCommitish)" = "$commit"
for asset in "$dmg" "$feed"; do
    name=$(basename "$asset")
    digest=$(shasum -a 256 "$asset" | cut -d ' ' -f 1)
    remote=$(gh release view "$tag" --repo "$repo" --json assets --jq ".assets[] | select(.name == \"$name\") | .digest")
    if [ -z "$remote" ]; then
        gh release upload "$tag" "$asset" --repo "$repo"
        remote=$(gh release view "$tag" --repo "$repo" --json assets --jq ".assets[] | select(.name == \"$name\") | .digest")
    fi
    test "$remote" = "sha256:$digest"
done
gh release edit "$tag" --repo "$repo" --draft=false --latest
