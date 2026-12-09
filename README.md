<p align="center"><img src="docs/icon.png" width="128" alt="Region Switcher icon"></p>

<h1 align="center">Region Switcher</h1>

<p align="center"><a href="../../releases/latest"><b>Download the latest release</b></a></p>

A small native macOS menu-bar app to see and change your Mac's **Region**
(System Settings › General › Language & Region › Region) and **Time Zone**.

- The current region's **flag** sits in the menu bar.
- Click it to open a widget with two tabs:
  - **Region**: current region, search all countries, recent regions, one-click switch, undo.
  - **Time Zone**: current zone and local time, zones suggested for your region, search by city / zone / `GMT+3`, recent zones.
- "Open Full Window" shows every region with a side-by-side preview of how dates, numbers,
  currency, units and first weekday will change.

Only the region changes — your system language stays the same (e.g. `en_TR` → `en_DE`).
Already-running apps may need a restart to pick up the new region.

Changing the time zone asks for an administrator password, and turns off
"Set time zone automatically" (otherwise macOS would switch it back based on location).
You can turn automatic time zone back on from the app.

**Date & Time switches** (in the Time Zone tab and the widget):
- *Set time zone automatically*: macOS picks the zone from your location.
- *Keep my time zone after restart*: if macOS changes the zone (restart, wake, location),
  the app puts your zone back. Turn on *Open at login* too so it works after a restart.
- *Set date and time automatically*: sync the clock with Apple's time server.
- *Open at login*.

## Install

1. Download `RegionSwitcher.dmg` from the [latest release](../../releases/latest).
2. Open it and drag **Region Switcher** to **Applications**.
3. The app is not notarized, so the first time either right-click it › **Open**, or run:
   ```sh
   xattr -dr com.apple.quarantine "/Applications/RegionSwitcher.app"
   ```

Opening the app shows its window; the flag stays in the menu bar. If you can't see the flag
(on MacBooks the notch can hide menu bar icons when the bar is full), open the app again from
Applications/Spotlight to bring up the window, or check System Settings › Menu Bar.

To start it at login: System Settings › General › Login Items › add Region Switcher.

Requires macOS 15 or later (Apple Silicon and Intel).

## Build from source

```sh
./build.sh          # -> build/RegionSwitcher.app and build/RegionSwitcher.dmg
```

Needs Xcode 16+ (Swift 6 toolchain).

## How it works

- **Region**: reads and writes the `AppleLocale` key in the global preferences domain
  (the same as `defaults write -g AppleLocale <id>`), keeping your language, script and
  other keywords such as `@calendar=persian`.
- **Time zone**: runs `systemsetup -settimezone <zone>` with administrator privileges
  (falling back to relinking `/etc/localtime`), and reads the current zone from `/etc/localtime`.

## Author

Made by Hamed Alvandi — [hamsec.ir](https://hamsec.ir)

## License

[MIT](LICENSE)
