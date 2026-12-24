# pzbridge

Runs Project Zomboid on its own for tests of this mod, and drives it from the terminal or as an MCP server: start the
game, make a world, run Lua in it, press its keys, take a picture of its window or film it, read its log. For development only:
`tools/package.py` never packs it, and players never get it. macOS, Python's standard library, a JDK for `javac`, Xcode's tools for `swiftc`.

**It keeps away from the player's own game and computer.**

- The game's folder is `~/Zomboid-bridge` (or `PZBRIDGE_HOME`): its own saves, log and mods. From `~/Zomboid` it only
  reads `options.ini`, for the language, the keys and the accepted terms.
- The window is hidden and has no Dock icon; it may show for a moment at the start. Keys and clicks go to that window
  inside the game's process, so the computer's keyboard, mouse and screen are never used or read. Pictures are the
  game's own screenshots.
- No Steam. Nothing is heard from the speakers: the game runs without sound, or with `--film` sends it to a file. No file of the game is changed: `PzBridge.java` is a main class in front of the game's own.
- `down` stops only the game that `up` started. Commands come over a socket that only this user can open.

## Commands

```
python3 tools/pzbridge/pz.py up                 # about 20 s to the main menu; --show leaves the window on the screen
python3 tools/pzbridge/pz.py world              # a new world, about 20 s; --at X Y Z, --set Zombies=4
python3 tools/pzbridge/pz.py load <save> --copy # a copy of one of the player's own Sandbox saves; the save stays as it is
python3 tools/pzbridge/pz.py menu               # save and leave to the main menu
python3 tools/pzbridge/pz.py lua 'return getPlayer():getX()'      # or @file.lua
python3 tools/pzbridge/pz.py shot eyes          # ~/Zomboid-bridge/Screenshots/eyes.png
python3 tools/pzbridge/pz.py record walk; ...; python3 tools/pzbridge/pz.py cut   # ~/Zomboid-bridge/Films/walk.mp4
python3 tools/pzbridge/pz.py key d 1500         # hold for 1.5 s; also down and up
python3 tools/pzbridge/pz.py mouse 700 400
python3 tools/pzbridge/pz.py button right
python3 tools/pzbridge/pz.py log 40 --only 'TotalBlindness|Exception'
python3 tools/pzbridge/pz.py down
```

A changed Lua file needs a new `down`, `up` and `world`. Every start copies the mod and the test kit from this checkout,
so there is nothing to install. (They used to be links, but a link breaks the game's file check when joining a server.)

A scene of the test kit, without its menu:

```
python3 tools/pzbridge/pz.py lua 'local S = require("TotalBlindnessScenarios") S.play(getPlayer(), S.SCENES[1])'
```

## Multiplayer

The game's own dedicated server and any number of players, all on this computer, without Steam. The server listens on
127.0.0.1 only, is not public and opens no port on the router. Its admin password is random and stays in
`~/Zomboid-bridge/server.secret`.

Each of them needs its own folder:

```
export PZBRIDGE_HOME=~/Zomboid-bridge-server; python3 tools/pzbridge/pz.py serve --new --set Zombies=6   # about 20 s
export PZBRIDGE_HOME=~/Zomboid-bridge;        python3 tools/pzbridge/pz.py up --language EN; python3 tools/pzbridge/pz.py join anna
export PZBRIDGE_HOME=~/Zomboid-bridge-2;      python3 tools/pzbridge/pz.py up --language UA; python3 tools/pzbridge/pz.py join boris
```

- `serve` takes `--set OPTION=VALUE` for the world, `--ini NAME=VALUE` for the server and `--new` for a new world.
- `lua`, `log` and `down` work on the server too. `lua` runs there with the server's own state: the players are in
  `getOnlinePlayers()`, and `getPlayer()` is nil. The bridge's hook is on `OnTickEvenPaused`.
- Changed files need a restart of all three: about 80 s when the two players start together.
- The three take 5 to 6 GB of memory, and about 10 GB for a moment while they start.
- God mode set from Lua does not stay on on the server, and zombies kill both players in a few minutes: make the world without them unless
  the test needs them.
- A blow reaches another player from about 0.65 of a tile, not from a whole one.
- Text in `lua` code is safe in English only: find a menu option by its place or its parameters, not by a Ukrainian name.

## Films

`up --film --language EN` starts the game at 1920×1080, larger than the screen if need be, with its sound kept for the
films only. `record <name>` and `cut` give an H.264 film with the game's own sound in stereo, up to 60 frames a second
(what the game draws; `cut` tells how many were missed). `PzBridge.java` reads the window's picture and has FMOD write its
sound to a file; `encode.swift` packs both with the Mac's AVFoundation. Scenes played and filmed by a script:
`tools/media/film_losing_sight.py`.

## MCP

`python3 tools/pzbridge/pz.py mcp` serves the same commands as tools (`pz_up`, `pz_world`, `pz_lua`, `pz_shot`, ...) on
the standard streams; `pz_shot` answers with the picture itself. To add it to Claude Code, from the checkout:

```
claude mcp add pzbridge -- python3 "$PWD/tools/pzbridge/pz.py" mcp
```

## Good to know

- The world has no zombies of its own. `Zombies = 6` (none) would also stop `addZombiesInOutfit`; population 0 does not.
- Escape opens the game's pause menu even over a context menu; press it again to go on.
- A window has to be asked for its size after the start: the menu made before that stays small. `menu` from a world, or
  `getCore():ResetLua("default", "bridge")`, makes it anew.
- A zoom step counts from the zoom the game has reached, so make the steps in separate commands.
- How a thing feels, sounds and how hard it is still needs a person; so does play over a real network.
