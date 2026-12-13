# Contributing

**English** · [Türkçe](CONTRIBUTING-tr.md)

## Getting started
```bash
swift build
./scripts/test.sh
./scripts/build-app.sh
```
You do not need the full Xcode. If only the Command Line Tools are installed, `test.sh` supplies the path to the Testing
library itself.

To try things without touching your real data, use a separate store:
```bash
export MARASCO_HOME=/tmp/marasco-test
```

## Principles
- **Clean development:** Closed-source programs (including Sikarugir Creator and Launcher) are not reverse engineered,
  and their code is not copied.
- **Layers:** Application logic lives in `MarascoCore`. The interface and the command line only call it.
- **Wine-specific code** stays behind the `Backend` protocol.
- **Files are untrusted:** All code that reads an `.exe` checks bounds.
- New behavior comes with a test. The documents do not say an untested feature "works".

## Translations
The Turkish text in the code is the key; translations are in `Resources/<language>.lproj/Localizable.strings`. When you
add or change interface text, update every language and check them with:
```bash
./scripts/check-strings.sh
```

## Commit rules
We use [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/): `type(scope): description`. Messages are
written in English.

| Type | Use |
|---|---|
| `feat` | New feature |
| `fix` | Bug fix |
| `refactor` | Change that does not affect behavior |
| `test` | Tests |
| `docs` | Documentation |
| `build`, `ci` | Build and automation |
| `chore` | Other maintenance |

Scopes: `core`, `cli`, `launcher`, `app`. Every commit must build and pass the tests.

## Manual DirectX test
`Tests/Manual/dx11.cs` draws a triangle and prints the color of two pixels. Compile it with `mcs.exe` from Wine's Mono.
Expected output (`kose` is the corner, `orta` the center): `kose=ff800000 orta=ff0080ff`.

## Manual installer test
`Tests/Manual/msi.cs` is compiled with the same `mcs.exe` and writes two packages to its own folder: `gomulu.msi`, with
its file embedded, and `yanda.msi`, whose file is in the `Yanda/` folder. Install both with `/qn` from a folder that is
not shared with the bottle, after turning the bottle's isolation off. `Gomulu/program.exe` and `Yanda/program.exe` should appear in `Program Files`.

## Icon test
To test the icon reader with a real file and corrupted copies of it:
```bash
MARASCO_TEST_EXE=/path/to/notepad.exe ./scripts/test.sh
```

## Releases
The app updates itself from GitHub Releases. The tag must be `v<version>`, the file `Marasco-<version>-arm64.zip`, and the
release must be marked **Latest**; otherwise installed apps will not see it.
