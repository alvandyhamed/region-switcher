<p align="center"><img src="docs/icon.png" width="128" alt="Region Switcher icon"></p>

<h1 align="center">Region Switcher</h1>

<p align="center"><a href="../../releases/latest"><b>Download the latest release</b></a></p>

A small native macOS menu-bar app to see and change your Mac's **Region**
(the setting in System Settings › General › Language & Region › Region).

- The current region's **flag** sits in the menu bar.
- Click it to open a widget: current region, search all countries, recent regions, one-click switch, undo.
- "Open Full Window" shows every region with a side-by-side preview of how dates, numbers,
  currency, units and first weekday will change.

Only the region changes — your system language stays the same (e.g. `en_TR` → `en_DE`).
Already-running apps may need a restart to pick up the new region.

## Install

1. Download `RegionSwitcher.dmg` from the [latest release](../../releases/latest).
2. Open it and drag **Region Switcher** to **Applications**.
3. The app is not notarized, so the first time either right-click it › **Open**, or run:
   ```sh
   xattr -dr com.apple.quarantine "/Applications/RegionSwitcher.app"
   ```

To start it at login: System Settings › General › Login Items › add Region Switcher.

Requires macOS 15 or later (Apple Silicon and Intel).

## Build from source

```sh
./build.sh          # -> build/RegionSwitcher.app and build/RegionSwitcher.dmg
```

Needs Xcode 16+ (Swift 6 toolchain).

## How it works

It reads and writes the `AppleLocale` key in the global preferences domain
(the same as `defaults write -g AppleLocale <id>`), keeping your language, script and
other keywords such as `@calendar=persian`.
