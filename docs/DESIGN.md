# Design

## Principles
- **Every part is open.** The source and build recipe of everything Marasco distributes are published.
- **Clean development.** Sikarugir's closed parts (Creator, Launcher) are not taken apart, examined or copied. If code
  is taken from LGPL sources, its license and attribution are kept.
- **D3DMetal is not distributed.** Apple's license is restrictive; users who want it add it themselves.
- **The execution layer is replaceable.** Apple plans to remove most of Rosetta 2 starting with macOS 28. This is why
  Wine-specific code sits behind the `Backend` protocol.

## Parts
- `MarascoCore`: engines, bottles and running programs. The interface and the command line use it.
- `marasco-launcher`: the launcher copied into every packaged `.app`.
- `marasco-app`: the SwiftUI interface. `scripts/build-app.sh` creates the `build/Marasco.app` bundle; the command-line
  tool and the launcher are in its `Contents/Helpers` folder.
- `marasco-cli`: the command-line tool (`marasco`).

## Bottles and Mac files
By default, Wine exposes the whole disk as `z:`, and folders such as Desktop and Documents through links in the user
folder. Marasco closes these after it creates a bottle:
- Links in the user folder that point outside are replaced with real folders inside the bottle.
- `z:` shows only Wine's own folder. If it is removed completely, Wine cannot find Mono: `.NET` programs do not open, and
  `wineboot -u` hangs on an invisible installation window.
- Wine can still reach the disk through `\\?\unix\` paths. Only the sandbox below closes these.

## Isolation
Programs in an isolated bottle run under `sandbox-exec` with the rules in `Sandbox.swift`. Apple has marked the tool as
deprecated, but there is no other way to apply custom rules to a program that is not an app of its own.
- `wineserver` opens files for all programs in a bottle, and the first program starts it. The rules therefore depend only on the
  bottle, never on the program. This is why a program outside the bottle needs a shared folder, and why a newly shared folder
  appears only after the open programs are closed.
- `dosdevices` is read-only for programs. The shared folders are read from it at the next start, so a program that could change
  it could open any folder to itself.
- Sockets of other `wineserver`s are closed, because a bottle without isolation could open files on a program's behalf.
- Only the engine's own files can be executed, and `open`, Apple events and launchd jobs are blocked. They would start
  programs outside the sandbox.
- Creating a bottle runs `wineboot` outside the sandbox, since only Wine's own code runs then. Its `wineserver` is stopped afterwards.
- While isolation is off, Wine adds the Mac's mounted disks as drives, each with a device link such as `d::`. Turning
  isolation on removes them and keeps only the folders that the user shared, which have no device link.
- With the internet off, connections to IP addresses, listening on them and the `mDNSResponder` socket (name lookups) are
  denied. The `wineserver` socket stays open. The setting is ignored while isolation is off, since there is no sandbox then.
- Output redirected to a file (`marasco run … > file`) is written only if the file is in a shared folder. Pipes work.

## Keyboard
**Use ⌘ as Ctrl** sets `LeftCommandIsCtrl` and `RightCommandIsCtrl` under `HKCU\Software\Wine\Mac Driver` with
`regedit`, from a file written into the bottle so an isolated bottle can read it. The Mac driver reads these values when
it starts, so open programs are closed first. When it is off, ⌘ shortcuts stay with macOS and do not reach the program.

## Windows version
The version is set with Wine's own `winecfg /v`, which writes both the 64-bit and the 32-bit `CurrentVersion` keys and removes an
older override under `HKCU\Software\Wine`. Programs read it when they start, so open ones are closed first. It is not
copied to `bottle.json`: Marasco reads `CurrentBuild` from `system.reg`, so a change made with `winecfg` or by a restored
snapshot is shown too. `wineserver` is stopped afterwards because it writes the registry to disk when it exits.

## Performance overlay
The overlay is Metal's own HUD, turned on with `MTL_HUD_ENABLED=1` when a program starts. It draws only over Metal layers,
so it appears with DXMT and DXVK (through MoltenVK) and not with Wine's DirectX, which draws with OpenGL. A variable in
the bottle's own environment wins over the setting.

## Presets
A preset creates a bottle with a launcher installed. Only launchers tried with Marasco's engine are offered. Steam's
installer is downloaded before the bottle is created and checked against its digest; Valve serves the newest file at a fixed
address, so a new installer stops the preset until the digest is updated. The bottle uses Wine's DirectX: Steam's interface
did not draw with DXMT. The Epic Games Launcher is pinned to the installer at a versioned address and updates itself on
its first start; it crashed while starting with Wine's DirectX, so its bottle switches to DXMT after the install, and an
engine without DXMT is refused before anything is downloaded. If any step fails, the new bottle is removed.

## Components
Installers come from Microsoft's versioned addresses, never from `aka.ms` links, which point to a new file with each
release; the SHA-256 digests are in `Components.swift` and match winetricks. Downloads are kept in `Cache/Components`. Each
install takes a snapshot first and restores it if a step fails, so a half-finished installer leaves nothing behind. The
installers are copied into the bottle's `C:\windows\temp`, because an isolated bottle cannot open them in the cache.

- **Visual C++:** the installer leaves Wine's `msvcp140.dll` and `msvcp140_2.dll` in place because their version numbers
  are higher ([Wine bug 57518](https://bugs.winehq.org/show_bug.cgi?id=57518)). Microsoft's copies are taken from the
  cabinet the installer leaves in `Package Cache`; macOS's `tar` reads cabinets. Then the DLLs are set to `native,builtin`.
- **DirectX:** the June 2010 package installs D3DX, D3DCompiler, XAudio and XInput, but only D3DX and D3DCompiler are set
  to `native,builtin`. Wine's XAudio and XInput stay in use, as they work with Mac sound and controllers.
- **.NET 4.8:** follows winetricks: remove Wine Mono, which makes the .NET installers believe a newer version exists;
  install 4.0 as Windows XP, set `mscoree` to native, install 4.8 as Windows 7, then return to Windows 10. Exit codes alone
  are not trusted: the `Release` value must be at least 528049.

## Problem reports
Programs normally run with `WINEDEBUG=-all`. **Run with Log** uses `err+all,warn+seh,+loaddll` and sends the output
through a pipe to `Logs/<program>.log` next to `prefix`, because an isolated program cannot write to a file outside the
bottle. A log stops growing at 50 MB. The report adds the newest of these logs and the `.log` and `.txt` files that changed
in the last day in `AppData`, `ProgramData` and the folders of listed programs inside `C:`. `Redactor` replaces the home
folder, the user's names, e-mail addresses, tokens and values such as `password=` before the text is written. The report is
in English for the people who read it.

## Snapshots
A snapshot is a copy of the bottle's `prefix`, `bottle.json` and `Icons` in `Snapshots/<id>`, made with `clonefile`. On
APFS the copy shares the disk blocks until one side changes; other disks get a normal copy. `snapshot.json` is written last,
so a snapshot that was interrupted is not listed. Open programs are closed first, because Wine writes the registry to disk
only when it stops. Snapshots are outside `prefix`, so isolated programs cannot change them. Restoring moves the current
files aside and puts them back if a step fails; the bottle keeps its current name.

Renaming a bottle only changes the name that is shown. Its folder keeps the first name, because packaged apps and programs
inside the bottle store full paths.

Switching a bottle to another engine stops its programs first, because two versions of `wineserver` cannot share a bottle.
Marasco then copies the bottle (an APFS clone, so it is quick and takes little space), points `z:` to the new engine and
runs `wineboot --update`. Shared folders are kept, the links that Wine may have opened again are closed, and the DXVK files
are put back. If a step fails, the copy replaces the bottle.

## Installers
`.msi` (`/i`) and `.msp` (`/p`) files are opened with `msiexec`. Wine converts the Mac path only of the program it starts
and passes arguments through unchanged; in Wine 11.23, `msiexec` crashes when given a `/Users/...` path. The path is
therefore converted to the form `\\?\unix\Users\...`. Since this needs no drive letter, the installer's folder is not
shared with a bottle that is not isolated, and files next to the package are still found. An installer cannot be packaged as an `.app`; the
program it installs is packaged instead.

## Downloading Wine
The app and `marasco engine install` download a pinned build from one of two distributors; the URLs and SHA-256 digests
are in `WineDistributor`. A newer Wine is offered only after it has been tried with Marasco and the values have been
changed. The recommended archive comes from the releases of [marasco-wine](https://github.com/yigit433/marasco-wine),
where GitHub Actions builds it from source with DXMT and Marasco's patches, such as the fix for 32-bit `.NET` programs that
hang under Rosetta. The other is Gcenx's unpatched build, for comparing a problem against plain Wine. A new build gets a new engine name, so engines that are already installed
and the bottles that use them stay as they are. Downloads made by the app do not get macOS's quarantine flag, so
the pinned SHA-256 is what ties the file to the build that was chosen.

## Updates
The app reads GitHub's `releases/latest` and installs the asset named `Marasco-<version>-arm64.zip`. Before replacing
itself it checks the SHA-256 that GitHub reports for the file, the code signature's integrity, the bundle identifier and
the version. If a check fails, the old app stays in place.

The app is signed ad hoc, so the signature does not prove who built it: trust rests on HTTPS and the GitHub account, the
same as for a download by hand. Downloads made by the app do not get macOS's quarantine flag, so an update does not ask
for approval in System Settings again.

## After Rosetta
Wine 11.23 added ARM64 support on macOS. According to reports, it requires macOS 27 and a special Apple entitlement; it
has not been tested here. Intel Windows programs also need a translator (such as FEX).

## Graphics notes
DXMT 0.81 (LGPL-2.1+) translates DirectX 10 and 11 directly to Metal. To draw in a window it needs Wine's `winemac.so` to
export `macdrv_functions`, which Wine 11.23 does not do. marasco-wine adds it with a patch from 11.23-3 on and contains
DXMT in `share/dxmt`, so nothing has to be downloaded separately. With any other engine DXMT is not offered, and a bottle
that moves to such an engine goes back to Wine's own DirectX.

DXVK-macOS 1.10.3 (zlib) works with unmodified Wine. Its DLLs are copied to the bottle's `system32` and `syswow64`
folders and given priority with `WINEDLLOVERRIDES`. Turning it off restores the engine's original DLLs. The `builtin`
version of the archive is not used: it relies on `WINEDLLPATH_PREPEND`, which Wine 11.23 does not have.

Tested archive: `dxvk-macOS-async-v1.10.3-20230507-repack.tar.gz`
SHA-256: `acd1520ad105d8ef124a09c8e11a259a5dc8bdc565ad18e0e52693f9807b2477` (calculated from the downloaded file; the
publisher does not provide a checksum for it).
