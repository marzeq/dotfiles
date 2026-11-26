# Managed macOS desktop

Install the [Xcode Command Line Tools](https://developer.apple.com/xcode/resources/) (`xcode-select --install`) and
[Homebrew](https://brew.sh). Put Homebrew and `~/.local/bin` on your `PATH`. The desktop targets macOS versions supported
by KiwiDesk and the Wi-Fi helper.

From an existing checkout, run:

```sh
./macos/install.sh
marzeq-dotfiles install all
```

The bootstrap registers that checkout at `~/.local/share/marzeq/dotfiles` and links the CLI in `~/.local/bin`. On a fresh
Mac, use the standalone bootstrap from outside a checkout to clone directly into the managed location:

```sh
curl -fsSLo /tmp/marzeq-macos-install.sh https://raw.githubusercontent.com/marzeq/dotfiles/dev/macos/install.sh
bash /tmp/marzeq-macos-install.sh
marzeq-dotfiles install all
```

You can install `nvim`, `shells`, `terminal`, or `desktop` separately. `desktop` also installs `terminal`. Homebrew
provides Stow, component dependencies, and the Ghostty, KiwiDesk and Helium apps. Desktop installation builds a pinned
revision of wifi-unredactor with the Swift compiler on fresh setups. The network plugin calls the executable under
`~/Applications/wifi-unredactor.app/Contents/MacOS`. Existing working bundles are reused.

Matching KiwiDesk and SketchyBar directories are moved into a timestamped backup directory under
`~/.local/share/marzeq/backups` before Stowing. If Stow reports a conflict, reconcile that file with your existing
configuration and rerun the install. Existing matching Stow links are reused. Add `--dry-run` before a CLI command to
preview its actions.

## Permissions and system preferences

- Grant KiwiDesk **Accessibility** access and complete its first-run setup. Allow Finder and Ghostty automation when
  macOS prompts for it. Enable KiwiDesk's launch-at-login setting if you want it to start after signing in.
- Open `~/Applications/wifi-unredactor.app` and allow Location Services. Check that it is enabled under **System
  Settings → Privacy & Security → Location Services**. The bar displays `WIFI` when the SSID is unavailable.
- In **System Settings → Keyboard → Keyboard Shortcuts → Modifier Keys**, map Caps Lock to Escape for each keyboard.
- The preference script sets the Dock and menu-bar preferences. Sign out and back in if the desktop has cached them.

## Updates and services

- `git pull` in the managed checkout updates the contents of existing Stow links. Use `marzeq-dotfiles update` to pull,
  reconcile added or removed package files, and install missing dependencies. Use `update --skip-packages` to skip
  Homebrew, the helper build, and font installation.
- Run `kiwidesk reload_config` to reload the Lua config and `sketchybar --reload` after editing the bar setup. Plugin
  script edits take effect the next time the script runs. SketchyBar is a user Homebrew service. Manage it with
  `brew services start|stop|restart sketchybar` using the desired verb.
- Reload Ghostty with Command-Shift-R, or restart it for settings that take effect at launch. Start a new shell or
  Neovim process to load its config changes.
- `marzeq-dotfiles list` shows managed components. `remove desktop` unstows and forgets the desktop package. Quit
  KiwiDesk and stop SketchyBar separately if you want to stop using them. Apps, permissions, and preferences are kept.

## Configuration locations

| Component | Location |
| --- | --- |
| KiwiDesk | `~/.config/KiwiDesk/init.lua` |
| SketchyBar | `~/.config/sketchybar/sketchybarrc` and `plugins/` |
| Ghostty shared | `~/.config/ghostty/config` |
| Ghostty macOS | `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty` |
| Fonts | `~/Library/Fonts`, installed from the shared `font/` directory |

Ghostty loads the macOS font size and shortcuts after the shared config. For Mac-only personal overrides, put a
`custom` file alongside the macOS config. KiwiDesk's session snapshot, app permissions, and hardware-specific settings
stay on the Mac.
