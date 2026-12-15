# ToolBox

<p align="center">
  <img src="docs/toolbox-logo.png" width="128" height="128" alt="ToolBox app icon">
</p>

ToolBox manages local servers from the macOS menu bar. Start and stop servers,
open them in your browser, read their logs, and choose which ones start when
you log in. The built-in status server at `http://127.0.0.1:5050/` is included
by default.

<p align="center">
  <img src="docs/toolbox-menu.png" width="320" alt="ToolBox menu with three example servers, start and stop controls, and an Anti Sleep switch">
</p>

## Install

Download the DMG from [GitHub Releases](https://github.com/galilei13/ToolBox/releases/latest),
open it, and drag **ToolBox** into **Applications**. The release notes list
the DMG’s Apple notarization status. macOS may block a non-notarized download
under its default Gatekeeper settings. Building from source is also available.

### Build from source

Build on macOS with Xcode or Xcode Command Line Tools installed. ToolBox runs on
macOS 13 or later.

```sh
git clone https://github.com/galilei13/ToolBox.git
cd ToolBox
make install
```

This builds the app, copies it to `~/Applications/ToolBox.app`, and opens it.
Quit ToolBox from its menu before reinstalling an updated build.

ToolBox registers itself to open at login on its first launch. If macOS asks for
approval, use **Approve ToolBox in Login Items Settings…** in ToolBox Settings.
You can change the app-level setting with **Open ToolBox at login**.

## Use

Click the crossed wrench and screwdriver in the menu bar. Use the play and stop
buttons to control each server and **OPEN** to open its URL in your default
browser. A command may take a moment to begin listening after its process starts.
Use **Quit** to stop the servers ToolBox started and close the app.

Turn on **Anti Sleep** to keep the Mac awake while idle, even if the display
goes to sleep. Turn it off to resume the usual sleep behavior. It starts off
when ToolBox opens and is released when ToolBox quits. Closing the lid or
choosing Sleep can still put the Mac to sleep.

## Add a server

Open **Settings** → **Add Server…** and fill in these fields.

| Field | What to enter |
| --- | --- |
| **Name** | The name you want in the menu, for example `Portfolio`. |
| **Run Command** | The Terminal command that starts the server, for example `python3 -m http.server 8000 --bind 127.0.0.1`. Leave the command running in the foreground so ToolBox can stop it. |
| **Project Folder** | The folder you normally `cd` into before running the command, for example `~/Projects/portfolio`. An empty field uses your home folder. |
| **Browser URL** | The server's full URL, for example `http://127.0.0.1:8000`. Use the same port your command starts. |
| **Start at Login** | Turn this on to start this server automatically when ToolBox opens. Turn it off to start the server manually using its play button. |

Each server needs its own free port if it will run alongside the others.
ToolBox uses a zsh login shell to run commands. Editing a running server's
command or folder takes effect next time you start it. Click **View Log** on
a failed server or the log button in Settings to read its output in ToolBox.
Use **Refresh** to reload output and **Copy** to copy the displayed text.

## Updates

ToolBox checks GitHub Releases about once every 24 hours while it is running.
Open **Settings → Check for Updates…** to check immediately. When a signed
update is available, Sparkle asks before installing it and relaunches the
app with your saved settings. ToolBox shuts down the servers it manages before
quitting. Keep the app in a writable Applications folder to allow updates.

If the [latest GitHub release](https://github.com/galilei13/ToolBox/releases/latest)
contains source code only, update a source checkout with `git pull --ff-only`,
quit ToolBox, and run `make install` again.

## Development

Run `make build` to build `build/ToolBox.app`. The build fetches a pinned
[Sparkle](https://sparkle-project.org/) distribution and checks its SHA-256
digest before embedding it. See [RELEASING.md](RELEASING.md) to prepare a
notarized release and [SECURITY.md](SECURITY.md) for reporting and local data
handling. ToolBox is available under the [MIT License](LICENSE).
