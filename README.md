# Duck Wallpaper

A live macOS wallpaper full of rubber ducks that run away from your cursor. Catch them and put them in the bath.

![Ducks loose in the bathroom](docs/room.png)

## What happens

- **Ducks** run, get tired, leap over your cursor and hide in a box marked NOT A DUCK. Click one to send it to the tub. Ten in the tub floods the room and they all escape.
- **The wanted poster** shows one duck. Catching that one earns extra points.
- **The thief** turns up at random, sets off an alarm and shoves your desktop icons up and down. Grab him (twice, he's soapy) and drop him in the bin.
- **The goose** breaks ducks out of the tub. Three clicks see it off.
- **The disco** starts every 25 points, or when you leave the ducks alone for a minute. There is a headline act.
- Leave the cursor still and they come over to look at it. The window shows the time of day, and the moon is a duck.

![The disco](docs/disco.png)

## Install

You need macOS 13 or later and Apple's Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/mego74/duck-wallpaper.git
cd duck-wallpaper
./build.sh
open "Duck Wallpaper.app"
```

Everything is controlled from the 🦆 in the menu bar: score, sound, start at login, the goose, the thief, the disco, and quitting.

To hang your own photo on the wall, save it as `assets/messi.jpg` and build again.

## Good to know

- **Your icons:** the thief changes only where icons sit, never the files. macOS asks before letting him control Finder. The layout is saved before the first move and restored when you bin him, when you quit, or at the next launch after a crash. Icons can only be moved if the desktop isn't sorted or using Stacks.
- **Your wallpaper:** the app sets a still of the room as the desktop picture. Your previous wallpaper settings are copied to `~/Library/Application Support/DuckWallpaper/` first.
- **Battery:** on battery, the ducks nap and drawing stops 20 seconds after you switch to another app.
- **Missed clicks:** clicking bare desktop may sweep your windows aside. Change that in System Settings → Desktop & Dock → Click wallpaper to reveal desktop.
- It runs on the main display only.

## Code

Swift, AppKit and SpriteKit, with no dependencies. The art is drawn in code and the sounds are synthesised.

| File | What it does |
|---|---|
| `src/main.swift` | Windows, menu bar, power saving |
| `src/Game.swift` | Ducks, tub, goose, flood, disco |
| `src/Caper.swift` | The thief |
| `src/Icons.swift` | Moving and restoring desktop icons |
| `src/Art.swift`, `src/Sound.swift` | Drawing and sound |
| `src/SelfTest.swift` | Plays the game offscreen and checks the rules |

Run the self-test, which also saves screenshots:

```bash
mkdir -p shots && "./Duck Wallpaper.app/Contents/MacOS/DuckWallpaper" --selftest shots
```
