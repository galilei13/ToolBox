# Releasing ToolBox

The app's update feed is the `appcast.xml` asset on the latest stable
[GitHub Release](https://github.com/galilei13/ToolBox/releases/latest).
Publish that feed and its referenced archive together to prevent a release
from pointing to a missing asset.

## Build a public app archive

1. Increase `CFBundleShortVersionString` and the integer `CFBundleVersion` in
   `Info.plist`. Commit and push those changes before tagging the release.
2. On the release Mac, install the **Developer ID Application** signing identity.
   Store notarization credentials with `xcrun notarytool store-credentials`.
   The Sparkle **private** key uses the Keychain account `galilei13.ToolBox`.
   Keep a secure backup of that key outside the repository. Treat loss of
   the key as requiring manual redistribution of a newly trusted app.
3. Package the universal app and sign both release assets. Replace the sample
   identity and profile with those configured on the release Mac.

   ```sh
   DEVELOPER_ID='Developer ID Application: Example (TEAMID)' \
     NOTARY_PROFILE='ToolBox' sh Scripts/package-release.sh
   ```

   The script checks the app signature and notarization ticket, then verifies
   both the Sparkle appcast and archive signatures. A local `make build`
   produces a development build. Publish the archive produced by the release
   script after the notarization and signature checks pass.

4. On GitHub, create a draft for the matching `v<version>` tag against the
   intended commit. Upload the ZIP and `appcast.xml` from
   `build/release-v<version>/`. Confirm that the feed references that tag's ZIP
   before publishing the release as latest. Open **Check for Updates…** from
   a previous build to test download, installation, and relaunch.

Source-only releases can ship a signed appcast with a channel and zero items
when no public app archive is available. If a binary release already exists,
preserve the live appcast and archive links for existing users.
