# Releasing ToolBox

The app's update feed is the `appcast.xml` asset on the latest stable
[GitHub Release](https://github.com/galilei13/ToolBox/releases/latest).
Publish that feed and its referenced archive together to prevent a release
from pointing to a missing asset.

## Build a DMG

1. Increase `CFBundleShortVersionString` and the integer `CFBundleVersion` in
   `Info.plist`. Commit and push those changes before tagging the release.
2. The Sparkle **private** key uses the Keychain account `galilei13.ToolBox`.
   Keep a secure backup of that key outside the repository. Treat loss of
   the key as requiring manual redistribution of a newly trusted app. For a
   notarized build, install a **Developer ID Application** signing identity
   and store notarization credentials with `xcrun notarytool store-credentials`.
3. Package the universal app and sign both release assets. Replace the sample
   identity and profile with those configured on the release Mac.

   ```sh
   DEVELOPER_ID='Developer ID Application: Example (TEAMID)' \
     NOTARY_PROFILE='ToolBox' sh Scripts/package-release.sh
   ```

   The script checks the notarization tickets and verifies both the Sparkle
   appcast and DMG signatures. For a build without Apple notarization, use
   `sh Scripts/package-release.sh --unnotarized` and state that status in the
   release notes. This mode still verifies the app's ad hoc code signature
   and signs the appcast and DMG with ToolBox's Sparkle key. Gatekeeper may
   block users from opening a non-notarized download.

4. With the release commit already pushed to `main`, run
   `sh Scripts/publish-release.sh`. The script creates the GitHub release
   as a draft, uploads the DMG and signed feed, verifies the uploaded
   digests, and publishes it as latest. Open **Check for Updates…** from a
   previous build to test download, installation, and relaunch.

Source-only releases can ship a signed appcast with a channel and zero items
when no public app archive is available. If a binary release already exists,
preserve the live appcast and archive links for existing users.
