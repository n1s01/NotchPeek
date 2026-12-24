# For developers

## Building

You need the Xcode Command Line Tools.

```bash
./scripts/build.sh --install
```

This builds `dist/NotchPeek.app`, copies it to `~/Applications` and starts it. Without the
owner's certificate the build is signed ad hoc, and macOS forgets the permissions given to
the app after every rebuild.

## Versions and releases

The rules are in [CLAUDE.md](CLAUDE.md) (in Russian). In short: when you change the app,
raise `VERSION` and describe the change in `CHANGELOG.md` and `CHANGELOG.ru.md`. GitHub
Actions does the rest.

## How it works

| File | Role |
| --- | --- |
| `SkyLight.swift` | Private WindowServer functions and the layer above all desktops |
| `SpaceReader.swift` | Order of the desktops and the apps on them |
| `SwipeSampler.swift` | Position of a swipe, from the shift of the wallpaper, on its own thread |
| `Settings.swift` | Settings |
| `ScreenLayout.swift` | Size of the notch and the menu bar, taken from the screen itself |
| `DisplayOverlay.swift` | Animation for one display |
| `OverlayWindow.swift` | A window with a fixed picture: the window moves, not its contents, which macOS doesn't refresh during a swipe |
| `IconProbe.swift` | An invisible status icon that shows where the others begin |
| `MenuBarReader.swift` | How much room the menu bar takes beside the notch |
| `ClusterLayer.swift` | Icons of one desktop |
| `DropPanel.swift` | Clicks on the notch and the window of the drop |
| `HoverIntent.swift` | Tells resting on the notch from passing by |
| `DropScene.swift` | Animation of the drop and the row of desktops in it |
| `DropShape.swift` | Outline of the drop: two shapes joined by “surface tension” |
| `SpaceSwitcher.swift` | Goes to a desktop by activating an invisible window of our own there |

SIP stays on. The app uses private macOS APIs, so it can't be in the App Store.

## Diagnostics

```bash
dist/NotchPeek.app/Contents/MacOS/NotchPeek --dump
dist/NotchPeek.app/Contents/MacOS/NotchPeek --preview preview.png
dist/NotchPeek.app/Contents/MacOS/NotchPeek --preview-drop drop.png
```

Launch at login from the command line: `--login on` and `--login off`.

## GIFs

The GIFs in the README are rendered: the drop and the icons beside the notch are the app's
own code, the desktops and windows are made up. To render them again (needs ffmpeg):

```bash
./scripts/showcase.sh
```

For a single one, `./scripts/showcase.sh install`, or `install.ru` in Russian. The scripts
are in `scripts/showcase/Films.swift`.
