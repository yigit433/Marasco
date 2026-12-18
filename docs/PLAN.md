# Plan

The next steps, in order. Each step is one commit that builds and passes the tests, and updates the documents,
translations and `CHANGELOG.md` it touches. A step is checked off in the commit that finishes it.

## Fixes found while running the Epic Games Launcher
1. [x] **Program list refresh** (`app`): a bottle's list did not change when its `bottle.json` changed outside the app.
2. [x] **Drives left over from Wine** (`core`): while isolation is off, Wine adds the Mac's mounted disks as drives.
   Turning isolation on kept them as shared folders. Only folders shared by the user are kept.

## Features
3. [x] **Snapshots** (`core`, `cli`, `app`): save a bottle before an install or update and restore it in one step. Uses
   APFS clones, so a snapshot takes almost no time or space. `marasco bottle snapshot|snapshots|restore`.
4. [x] **Internet switch** (`core`, `cli`, `app`): an isolated bottle can be cut off from the internet with a sandbox
   rule. `marasco bottle network <bottle> on|off`.
5. [x] **Problem report** (`core`, `cli`, `app`): collects Marasco's, Wine's and the program's logs into one file and
   removes access tokens, e-mail addresses and the user name. `marasco bottle report`.
6. [x] **Components** (`core`, `cli`, `app`): installs Visual C++ runtimes, DirectX (June 2010) and .NET Framework from
   Microsoft's own addresses, checked with SHA-256. `marasco bottle install <bottle> <component>`.
7. [x] **Launcher presets** (`core`, `cli`, `app`): creates a bottle for Steam, Epic Games or GOG Galaxy with known
   working settings and the components it needs. For Epic, the launcher that works in Wine is kept.
   Done for Steam; Epic and GOG Galaxy did not work yet and moved to items 13 and 14.
8. [x] **Performance overlay** (`core`, `cli`, `app`): turns Metal's frame rate overlay on per bottle.
9. [x] **Keyboard** (`core`, `cli`, `app`): lets ⌘ work like Ctrl in a bottle (Wine's Mac driver options).
10. [x] **Library view** (`app`): shows a bottle's programs as a grid of their icons, next to the list. The bottle
    already showed a grid of cards, so the library gathers the programs of every bottle instead.

## To investigate
11. [x] **First start after switching engines**: the Epic Games Launcher showed no window the first time after a
    bottle moved to another engine; the second start worked. Find the cause and fix it.
    `wineboot --update` also runs the programs listed under the `Run` registry key, as Windows does at sign-in. Epic lists
    itself there with `-silent`, so it was already running hidden and the opened launcher handed over to it. The switch
    now runs `wineboot --update --restart`, which skips those programs, and stops what the update left running.
12. [x] **Console output**: the output of a short console program sometimes does not reach the terminal with
    `marasco run`, while the program ran and wrote its files. Find out where it is lost.
    Could not be reproduced: a console program and the network test printed every time, isolated and not, with the
    internet off, with another program open in the bottle, through a pipe and through a terminal.
13. [x] **Epic Games Launcher preset**: `EpicInstaller-20.3.3.msi` has a versioned address and can be pinned, but it took
    36 minutes to install, then the launcher updated itself to 20.3.13 and showed no sign-in page in 6 minutes.
    The long installs were the Mac sleeping during the test: every pause matched a sleep in `pmset -g log`. Awake, the
    install takes 22–40 seconds. The missing sign-in page was Wine's DirectX: the launcher crashes while starting with it.
    With DXMT it updated itself to 20.3.13 and showed the sign-in page 37 seconds after the first start.
14. [ ] **GOG Galaxy preset**: `setup_galaxy_2.1.13.83.exe` installs silently with `/VERYSILENT`, but `GalaxyClientService`
    does not start in Wine (error 1053) and Galaxy shows an error window.

## marasco-wine (separate repository)
- [ ] CI: the test run stopped during the Direct3D 11 test on GitHub's virtual GPU.
- [ ] Publish 11.23-4 and let Marasco download it (`Download.swift`). Publishing needs approval.
