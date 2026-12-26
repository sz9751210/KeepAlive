<div align="center">
  <h1>KeepAlive</h1>
  <p><b>Keep your Mac awake while long commands run, and let the display sleep.</b></p>
  <p>English · <a href="README_TW.md">繁體</a></p>
</div>

## Features

- **One-click toggle**: Turns sleep prevention on or off from the menu bar
- **Timed sessions**: Runs for 30 minutes to 8 hours with a countdown, then turns itself off
- **Follow a command**: Pick a command already running in your terminal, and normal sleep returns when it finishes
- **One-click updates**: Shows new releases in the menu, and installs them only when you click
- **Display control**: Lets the display sleep by default, or keeps it on when you need it

## Quick Start

KeepAlive requires macOS 13 or newer and supports both Intel and Apple Silicon Macs. The menu is in Traditional Chinese.

```bash
curl -fsSL https://raw.githubusercontent.com/sz9751210/KeepAlive/main/install.sh | bash
```

The script downloads the latest release, checks it, installs it to `/Applications`, and opens it. Run it again at any time to update.

Look for the cup in the menu bar. An empty cup means normal sleep, and a filled cup means your Mac is being kept awake.

To start it at login, add KeepAlive in **System Settings > General > Login Items**.

## Good to Know

- KeepAlive checks GitHub for updates at launch and once a day, and sends no other data
- Updating restarts KeepAlive, so an active session ends; it asks first
- The app is not notarized by Apple, so use the script above; macOS blocks copies downloaded in a browser
- Closing the lid still puts a MacBook to sleep
- Only foreground commands are listed, including those inside `tmux`, not ones started with `&`
- Quitting KeepAlive restores normal sleep right away

## Development

Building needs the Xcode Command Line Tools (`xcode-select --install`).

```bash
make build                   # Build build/KeepAlive.app
make run                     # Build and open
make install                 # Build and copy to /Applications
make test                    # Check every mode against pmset, about 15 seconds
make test-install            # Check install.sh against a local release archive
make clean                   # Remove build output
```

To release, update the version in `Resources/Info.plist`, commit, then push a matching tag such as `v1.0.1`. GitHub Actions tests, builds, and publishes it.

```text
Sources/      App code
Resources/    Info.plist
Tests/        App and installer tests, no Xcode needed
install.sh    Installer, also bundled in the app for updates
```

## License

KeepAlive is open source under the MIT License; see [LICENSE](LICENSE).
