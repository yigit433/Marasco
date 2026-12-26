<div align="center">

<img src="docs/images/banner.jpg" alt="Marasco: run Windows programs on your Mac. The app shows a bottle and the programs in it." width="100%">

<h1>Marasco</h1>

**An open-source tool for running Windows programs on Apple silicon Macs.**

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-74303F)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138)
![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-2B1116)
![Status: early development](https://img.shields.io/badge/status-early%20development-D98332)

**English** · [Türkçe](README-tr.md)

</div>

Marasco (from *marasca*, the sour cherry) runs each Windows program in its own **bottle**, a separate Windows
environment, and can turn it into a double-clickable Mac app. It uses [Wine](https://www.winehq.org). The Wine engine and
graphics components are replaceable parts; all of Marasco's own code is in this repository.

The app is available in Turkish, English, German, Albanian, Azerbaijani, Spanish, Italian and Russian. It follows your
Mac's language; you can choose another one in **Settings** (⌘,). The command-line tool uses the same language.

## Contents
- [Features](#features)
- [Status](#status)
- [Requirements](#requirements)
- [Installation](#installation)
- [Command line](#command-line)
- [Security](#security)
- [Architecture](#architecture)
- [Development](#development)
- [Roadmap](#roadmap)
- [FAQ](#faq)
- [License and credits](#license-and-credits)

## Features
- **Bottles:** Keep programs in separate environments. A deleted bottle goes to the Trash.
- **Your own list:** A bottle shows only the programs you choose. You can change their names, icons and launch options.
- **Mac folders are closed by default:** New bottles are not linked to your Desktop, Documents or the rest of the disk.
  You share the folders you want.
- **Packager:** Turns an `.exe` file into a double-clickable `.app` with its own icon.
- **Installers:** Opens `.msi` and `.msp` files as well as `.exe`, without sharing their folder.
- **DirectX 10 and 11:** DXMT translates them directly to Metal and comes with the Wine that Marasco downloads. DXVK, which
  goes through Vulkan, can be added. You choose per bottle.
- **Snapshots:** Save a bottle before an installation or update and return to it in one step. They are APFS clones, so
  they take almost no time or space until the bottle changes.
- **Library:** **Library** in the sidebar gathers the listed programs of every bottle in one searchable grid.
- **Keyboard:** **Use ⌘ as Ctrl** in the bottle's keyboard panel makes ⌘C, ⌘V and other shortcuts work in Windows programs.
- **Windows version:** Choose per bottle whether programs see Windows 11, 10, 8.1, 7 or XP.
- **Performance overlay:** **Performance overlay** in the bottle's graphics panel shows Metal's frame rate and frame times
  in games drawn with DXMT or DXVK.
- **Steam and Epic ready to use:** a new bottle can come with Steam or the Epic Games Launcher installed and the settings
  it needs.
- **Runtimes:** Visual C++ 2015–2022, DirectX (June 2010) and .NET Framework 4.8 install in one click from the bottle's
  **Runtimes** panel. The files come from Microsoft and are checked against digests in the code.
- **Problem reports:** **Run with Log** records Wine's errors, and **Create Problem Report…** puts the bottle's settings
  and recent logs into one text file. Your user name, e-mail addresses and access tokens are removed.
- **App and command line:** Both use the same core.

## Status
The project is in early development, and not every Windows program works. These results are from an M4 Pro with macOS 26.6 and the Wine build that Marasco downloads (11.23-2, Intel):

| Area | Status |
|---|---|
| 64-bit programs | Working |
| 32-bit programs | A simple console program ran |
| 32-bit `.NET` programs | Working with the Wine that Marasco downloads; may hang with other builds |
| Video (MP4, WMV, AVI, MPEG) | Verified with short test videos, not tested with games |
| Game controllers | Included in Wine, not tested with a real controller |
| DirectX 11, 32-bit and 64-bit (DXMT) | Verified with a small test program, not tested with games |
| DirectX 11, 64-bit (DXVK) | Verified with a small test program, not tested with games |
| DirectX 10, and 32-bit DXVK | Not tested |
| DirectX 9 and earlier | Uses Wine's own support, not tested |
| DirectX 12 | Not supported |
| `.msi` installers | Verified with small 64-bit test packages (silent install). The SPSS Statistics 27 wizard hung; it installed after the package was edited by hand |
| `.msp` patches | Not tested |

## Requirements
- macOS 14 or later
- Swift 6 (only to build from source; the Xcode Command Line Tools are enough)
- Rosetta 2 for Intel Wine engines:
  ```bash
  softwareupdate --install-rosetta
  ```
- Wine: Marasco can download it for you, or you can add another build. When downloading you choose the distributor:
  Marasco's own build (recommended) or [Gcenx's](https://github.com/Gcenx/macOS_Wine_builds/releases), which has no DXMT
  and none of Marasco's fixes
- Optional: [DXVK-macOS](https://github.com/Gcenx/DXVK-macOS/releases), the archive **without** `builtin` in its name

Marasco does not include Wine or DXVK. When you choose to install Wine, the build of the distributor you picked, by default
[marasco-wine](https://github.com/yigit433/marasco-wine), an Intel Wine built from source for Marasco, is downloaded from
GitHub and checked against a SHA-256 in the source code.

## Installation
### Download
Download the `.zip` from [Releases](https://github.com/yigit433/Marasco/releases), open it and move Marasco to your
Applications folder. It runs only on Apple silicon.

The app is not notarized by Apple, so macOS blocks it the first time. If you trust it, open **System Settings → Privacy &
Security** and choose **Open Anyway**. Apps you package with a downloaded Marasco may need the same step.

### Updates
Marasco looks for a new version on GitHub at most once a day and asks before installing it. You can turn this off in
**Settings**, or check yourself with **Marasco → Check for Updates…**. Versions before 0.3.0 have to be updated by hand
once.

### Build from source
In the repository folder:

```bash
./scripts/build-app.sh
open build/Marasco.app
```

### First steps
1. Choose **Download and Install Wine** on the welcome screen. To use your own build, add it from **Components** at the top
   right.
2. Create a bottle with **+**.
3. If you need DirectX 10/11, choose DXMT under **Graphics** on the bottle's page.
4. Use **Run from File…** to choose an installer (`.exe`, `.msi`, `.msp`) or a program.
5. Use **Add Programs…** to choose which installed programs appear in the list. In a card's **⋯** menu,
   **Edit…** changes its name, icon and launch options, and **Make Mac App…** turns it
   into a double-clickable app.

A program that needs no installation can be added too: choose **Add Programs…** > **Add from Folder…** and select its folder.
Marasco copies it into the bottle.

To delete a bottle, right-click it in the sidebar or press Delete.

## Command line
The tool is inside the app bundle:

```bash
alias marasco="$PWD/build/Marasco.app/Contents/Helpers/marasco"
```

A complete example:

```bash
marasco doctor
marasco engine install
marasco graphics add dxvk ~/Downloads/dxvk-macOS-async.tar.gz
marasco bottle create games wine-11.23-5
marasco bottle graphics games dxvk
marasco bottle share games ~/Downloads/Setup
marasco run games ~/Downloads/Setup/setup.exe
marasco run games ~/Downloads/Setup/setup.msi
marasco bottle share games ~/Games
marasco app create "My Game" games ~/Games/game.exe
```

| Command | What it does |
|---|---|
| `doctor` | Checks the system |
| `engine install [marasco\|gcenx]` | Downloads and installs a tested Wine build; Marasco's is the default |
| `engine add <name> <folder\|archive>` | Adds a Wine engine |
| `engine list` | Lists engines |
| `graphics add dxvk <folder\|archive>` | Adds DXVK |
| `bottle create <name> <engine>` | Creates a bottle |
| `bottle create <name> <engine> steam\|epic` | Creates a bottle with Steam or the Epic Games Launcher installed |
| `bottle list` | Lists bottles |
| `bottle graphics <name> dxmt\|dxvk\|wine` | Chooses the DirectX component |
| `bottle command-key <bottle> ctrl\|mac` | Makes ⌘ work as Ctrl in Windows programs, or keeps it as on the Mac |
| `bottle hud <bottle> on\|off` | Turns Metal's frame rate overlay on or off |
| `bottle isolate <bottle> on\|off` | Closes or opens the programs' access to Mac files |
| `bottle network <bottle> on\|off` | Turns the internet on or off for an isolated bottle |
| `bottle share <name> <folder>` | Shares a Mac folder with the bottle |
| `bottle drives <name>` | Lists the folders the bottle can see |
| `bottle unshare <name> <letter>` | Stops sharing a folder |
| `bottle rename <bottle> <name>` | Renames the bottle; packaged apps keep working |
| `bottle engine <bottle> <engine>` | Switches the bottle to another Wine engine |
| `bottle import <bottle> <folder>` | Copies the folder of a program that needs no installation into the bottle |
| `bottle snapshot <bottle> [name]` | Saves the bottle as it is now; open programs are closed |
| `bottle snapshots <bottle>` | Lists the bottle's snapshots |
| `bottle restore <bottle> <snapshot>` | Returns the bottle to a snapshot; the snapshot is kept |
| `bottle delete-snapshot <bottle> <snapshot>` | Deletes a snapshot |
| `bottle install <bottle> vcredist\|directx\|dotnet48` | Downloads a Microsoft runtime and installs it in the bottle |
| `bottle report <bottle> [file]` | Writes a problem report; personal data is removed |
| `bottle trash <name>` | Moves the bottle to the Trash |
| `run <bottle> <program> [args…]` | Runs a program or installer; for `.msi` and `.msp`, extra options go to `msiexec` (e.g. `/qn`) |
| `app create <name> <bottle> <exe> [args…]` | Creates an `.app` |

| Environment variable | Default |
|---|---|
| `MARASCO_HOME` | `~/Library/Application Support/Marasco` |
| `MARASCO_APPS` (command line only) | `~/Applications` |
| `MARASCO_LANG` (command line only): `tr`, `en`, `de`, `sq`, `az`, `es`, `it` or `ru` | The app's language |

Wine's and DXVK's own variables (`WINEDEBUG`, `WINEDLLOVERRIDES`, `DXVK_LOG_LEVEL`…) also work.

On Macs that used the app under its old name (Mahzen), `~/Library/Application Support/Mahzen` stays in use where it is.

## Security
New bottles are isolated: their programs run in the macOS sandbox and can open only the bottle and the folders you share with
it. Your home folder, other disks and other bottles are closed, and programs cannot start Mac apps. A program outside the bottle
opens only after you share its folder.

Bottles created before this feature are not isolated until you turn on **Isolation** in the bottle or run
`marasco bottle isolate <bottle> on`. Apps packaged earlier contain the old launcher and ignore the setting; package them again.

An isolated bottle can also be cut off from the internet and the local network: turn off **Allow internet access** in the
bottle or run `marasco bottle network <bottle> off`. Programs that need an account or online updates then stop working.

**Isolation does not make malware safe.** Programs can still use the internet unless you turn it off, read the clipboard, change the folders you share
and, from the command line, read your terminal's environment variables. Do not run programs you do not trust.

## Architecture
```mermaid
flowchart TD
    App["marasco-app<br/>SwiftUI interface"] --> Core
    CLI["marasco-cli<br/>command line"] --> Core
    Launcher["marasco-launcher<br/>launcher inside packaged apps"] --> Core
    Core["MarascoCore<br/>engines, bottles, packaging"] --> Backend{{"Backend protocol"}}
    Backend --> Wine["WineBackend<br/>Wine + Rosetta 2"]
    Backend -.-> Future["Later: ARM64 Wine"]
```

Design decisions and graphics notes: [docs/DESIGN.md](docs/DESIGN.md)

```text
Sources/MarascoCore       Core library
Sources/marasco-app       SwiftUI interface
Sources/marasco-cli       Command-line tool
Sources/marasco-launcher  Launcher for packaged apps
Tests                     Unit tests and manual DirectX and installer trials
scripts                   Test, packaging and icon scripts
```

## Development
```bash
swift build
./scripts/test.sh
```

The tests do not need a real Wine. Details and commit rules: [CONTRIBUTING.md](CONTRIBUTING.md)

## Roadmap
- [x] Wine engine and bottle management
- [x] `.app` packager
- [x] DXVK support
- [x] SwiftUI interface
- [x] `.msi` support
- [x] Wine built from source with Marasco's own patches ([marasco-wine](https://github.com/yigit433/marasco-wine))
- [x] DXMT, included in Marasco's Wine
- [x] Real isolation with the macOS sandbox
- [x] Snapshots, internet switch and problem reports
- [x] Visual C++, DirectX and .NET Framework from Microsoft
- [x] Bottles with Steam or the Epic Games Launcher installed
- [x] Performance overlay, ⌘ as Ctrl and a library of every bottle's programs
- [ ] Bottles with GOG Galaxy installed (its service does not start in Wine yet)
- [ ] Packages that include Wine and can be shared with other Macs
- [ ] After Rosetta: ARM64 Wine

## FAQ
**macOS says "Wine Devel" will not work in the future. What should I do?**
Nothing for now. The Wine engine is built for Intel and uses Rosetta 2.
[According to Apple](https://support.apple.com/en-us/102527), Rosetta is available through macOS 27; from macOS 28 it
remains only for some older games. If you rely on this engine, check the project's status before moving to macOS 28.

**Can I send an app I packaged to someone else?**
Not yet. The app uses the bottle, the engine and the `.exe` file on this Mac.

**Can I package an installer?**
Run it to install the program first, then package the installed program.

**Why is there no D3DMetal?**
Apple's component is closed source and its license is restrictive. Marasco does not distribute it.

## License and credits
Marasco is licensed under [GPL-3.0](LICENSE). Components you download separately have their own licenses:
[Wine](https://www.winehq.org) (LGPL-2.1+), [DXMT](https://github.com/3Shain/dxmt) (LGPL-2.1+), [DXVK](https://github.com/doitsujin/dxvk) (zlib),
[MoltenVK](https://github.com/KhronosGroup/MoltenVK) (Apache-2.0).

Thanks to [Gcenx](https://github.com/Gcenx) for the macOS builds that Marasco used first. Marasco is inspired by the path opened by
[Sikarugir](https://github.com/Sikarugir-App/Sikarugir) and Wineskin; it is not affiliated with them and contains none of
their code.
