# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]
### Added
- **Windows version** in the bottle's page sets the version that programs see: Windows 11, 10, 8.1, 7 or XP. Open programs in
  the bottle are closed

### Changed
- Installing .NET Framework 4.8 keeps the bottle's Windows version instead of setting it to Windows 10

### Fixed
- A game opened by a launcher that then closes still counts as open, so **Close All** stays available

## [0.5.0] - 2026-12-21
### Added
- New bottles are isolated with the macOS sandbox: programs can open only the bottle and its shared folders. Programs outside the
  bottle need their folder shared first. For existing bottles, turn it on in the bottle or with `marasco bottle isolate`, then
  package their apps again
- Bottles can be renamed in the app or with `marasco bottle rename`. Apps packaged from the bottle keep working
- A bottle can be switched to another Wine engine in the app or with `marasco bottle engine`. Programs, files, shared folders
  and the DirectX choice are kept, and the bottle is restored if the switch fails
- DXMT, which translates DirectX 10 and 11 directly to Metal, can be chosen for bottles that use the new Wine build
- Programs that need no installation can be added with **Add Programs…** > **Add from Folder…** or `marasco bottle import`,
  which copies their folder into the bottle

- Snapshots: a bottle can be saved before an installation or update and restored in one step, in the bottle's
  **Snapshots** panel or with `marasco bottle snapshot`, `snapshots`, `restore` and `delete-snapshot`. They are APFS clones
  and take almost no space until the bottle changes

- An isolated bottle can be cut off from the internet and the local network with **Allow internet access** or
  `marasco bottle network`

- **Library** in the sidebar shows the listed programs of every bottle in one grid; double-click one to open it

- **Use ⌘ as Ctrl** makes ⌘C, ⌘V and other shortcuts work in a bottle's Windows programs, also with
  `marasco bottle command-key`

- **Performance overlay** shows Metal's frame rate in games drawn with DXMT or DXVK, or turn it on with `marasco bottle hud`

- A new bottle can come with Steam or the Epic Games Launcher installed, from **New Bottle** > **Includes** or with
  `marasco bottle create <name> <engine> steam|epic`

- Runtimes: Visual C++ 2015–2022, DirectX (June 2010) and .NET Framework 4.8 can be installed from the bottle's
  **Runtimes** panel or with `marasco bottle install`. The files come from Microsoft and are checked with SHA-256; the bottle
  is restored if an installation fails

- Problem reports: **Run with Log** records Wine's errors, and **Create Problem Report…** or `marasco bottle report`
  writes the bottle's settings and recent logs to a text file without the user name, e-mail addresses or access tokens

### Changed
- Marasco now downloads its own Wine build, [marasco-wine](https://github.com/yigit433/marasco-wine) 11.23-5, with DXMT
  and Marasco's fixes; 32-bit `.NET` programs no longer hang with it. Gcenx's build can still be chosen, from the welcome
  screen, **Components** or `marasco engine install gcenx`. Bottles that exist keep their engine until you switch them

### Fixed
- A bottle's program list and shared folders now update when the bottle is changed outside the app, for example with
  `marasco`
- Turning isolation on kept the Mac disks that Wine had added while it was off as shared folders. Only the folders that
  you shared are kept now
- After a bottle moved to another engine, the Epic Games Launcher showed no window the first time it was opened. The
  update started the programs that run at Windows sign-in, so Epic was already running hidden. The update no longer
  starts them
- A bottle that could not be read, for example one saved by a newer version of Marasco, emptied the whole bottle list
  with "The data couldn't be read because it isn't in the correct format". The other bottles are listed now
- With a disk image or USB disk mounted on the Mac, isolated bottles kept `winedevice.exe` at full CPU and installers
  such as Steam's never finished. Wine kept trying to give the disk a drive letter that the sandbox does not allow;
  marasco-wine 11.23-5 gives up instead. Bottles on another engine still need to be switched to it

## [0.4.0] - 2026-12-13
### Added
- Wine can be downloaded and installed from the welcome screen, **Components** or `marasco engine install`. The file is
  checked against a SHA-256 in the source code, and the download can be canceled in the app

### Fixed
- Adding an engine now cleans up the hidden folder left behind when an earlier attempt was interrupted

## [0.3.0] - 2026-12-13
### Added
- Automatic update checks: the app looks for a new version on GitHub at most once a day, asks, then downloads, verifies and
  installs it. It can be turned off in Settings, and **Check for Updates…** in the Marasco menu checks right away

## [0.2.0] - 2026-12-13
### Added
- The command-line tool speaks the same eight languages as the app. It follows the language chosen in the app's settings,
  then the Mac's language; `MARASCO_LANG` overrides both

### Fixed
- Error windows of apps packaged from the command line were always in Turkish

## [0.1.0] - 2026-12-12
### Changed
- The app is now called Marasco instead of Mahzen: the command is `marasco` and the environment variables are
  `MARASCO_HOME` and `MARASCO_APPS`. An existing `Application Support/Mahzen` folder stays in use
- The interface and the icon now use a dark cherry color
- Programs installed in a bottle are no longer listed automatically; the user chooses which ones appear with
  **Add Programs…**
- Bottles can also be moved to the Trash from the sidebar, with a right-click or the Delete key

### Added
- Interface in Turkish, English, German, Albanian, Azerbaijani, Spanish, Italian and Russian, with a language setting
- An About window with the developer, version and license
- Editing a program's name, icon and launch options; packaged apps use them too
- Wine engine and bottle management
- Mac folders closed by default in new bottles, and folder sharing
- Packager that turns `.exe` files into `.app` bundles with their own icons
- Opening `.msi` and `.msp` installers
- DXVK support per bottle
- SwiftUI interface and the `marasco` command-line tool

### Fixed
- Secondary buttons were hard to read, with dark cherry text on a dark background
