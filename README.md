<div align="center">
  <h1>KeepAlive</h1>
  <p><b>Keep your Mac awake while long commands run, and let the display sleep.</b></p>
  <p>English · <a href="README_TW.md">繁體</a></p>
</div>

## Features

- **One-click toggle**: Turns sleep prevention on or off from the menu bar
- **Timed sessions**: Runs for 30 minutes to 8 hours with a countdown, then turns itself off
- **Follow a command**: Pick a command already running in your terminal, and normal sleep returns when it finishes
- **Display control**: Lets the display sleep by default, or keeps it on when you need it

## Quick Start

KeepAlive requires macOS 13 or newer and the Xcode Command Line Tools (`xcode-select --install`). The menu is in Traditional Chinese.

```bash
git clone https://github.com/sz9751210/KeepAlive.git
cd KeepAlive
make install                 # Build and copy to /Applications
open /Applications/KeepAlive.app
```

Look for the cup in the menu bar. An empty cup means normal sleep, and a filled cup means your Mac is being kept awake.

To start it at login, add KeepAlive in **System Settings > General > Login Items**.

## Good to Know

- Closing the lid still puts a MacBook to sleep
- Only foreground commands are listed, including those inside `tmux`, not ones started with `&`
- Quitting KeepAlive restores normal sleep right away

## Development

```bash
make build                   # Build build/KeepAlive.app
make run                     # Build and open
make test                    # Check every mode against pmset, about 15 seconds
make clean                   # Remove build output
```

```text
Sources/      App code
Resources/    Info.plist
Tests/        Test driver, no Xcode needed
```

## License

KeepAlive is open source under the MIT License; see [LICENSE](LICENSE).
