# Security

Report vulnerabilities privately through [GitHub security advisories](https://github.com/galilei13/ToolBox/security/advisories/new).
Remove credentials, personal paths, and sensitive server output from reports.

- ToolBox's built-in status server listens on IPv4 loopback and accepts local host names. It has no endpoint for starting commands or changing settings.
- A server command runs with your macOS account's permissions. Enter commands you trust. Your project determines which network interfaces its server listens on.
- Server settings are stored in the user's macOS preferences. Command output is written to `~/Library/Logs/ToolBox`. Server logs can contain sensitive data from your commands.
- **Check for Updates** connects to GitHub Releases. Sparkle verifies the signed feed, checks that it is for ToolBox, and verifies the archive before extraction. It sends no system profile and does not check for or install updates automatically.
- The repository contains the update verification **public key**. Release signing credentials and the **private key** belong in Keychain.
