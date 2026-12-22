# Development

## Who does what, where

| Machine | Role |
|---|---|
| Mac (this repo) | Main setup. Claude writes code, docs and tools and runs the checks. The owner plays and tests here too. Project Zomboid 42.21.0 runs natively (arm64). |
| Windows PC | Optional second test machine. It also hosts the co-op server. |

## Testing on the Mac (main setup)

The game's Workshop folder holds a **symlink to this repo**, so every change is live after a game restart.
There is nothing to copy and nothing to pull:

```bash
ln -s /path/to/total-blindness-pzmod ~/Zomboid/Workshop/TotalBlindness
```

- Launch option `-debug` is set in Steam (Properties → Launch Options).
- The log is `~/Zomboid/console.txt`. Claude reads it directly, so there is no need to send it.
- Vanilla game files for API lookups are at
  `~/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media`.

## One-time setup on the Windows PC (optional)

1. Clone the repo **into the Workshop folder**. The folder name `TotalBlindness` matters only for tidiness:

   ```powershell
   cd $env:USERPROFILE\Zomboid\Workshop
   git clone -b dev https://github.com/gxddvn/total-blindness-pzmod.git TotalBlindness
   ```

   The mod folder is then `...\Zomboid\Workshop\TotalBlindness\Contents\mods\TotalBlindness`.
2. Make sure there is **no other copy** of the mod: nothing in `Zomboid\mods\TotalBlindness`, and no Workshop
   subscription to it. Copies with the same mod id clash silently.
3. Steam → Project Zomboid → Properties → Launch Options: `-debug`. This enables the debug menu and extra
   error output that the tests rely on.
4. Main menu → **Mods** → enable **Total Blindness**.

## Every test round

```powershell
cd $env:USERPROFILE\Zomboid\Workshop\TotalBlindness
git pull
```

Restart the game completely after pulling; don't rely on "Reset Lua". Then follow the phase's section in
[testing.md](testing.md).

## Checks on the Mac

```bash
docker build -t total-blindness-lua tools/lua   # once: Lua 5.1 toolchain image (≈14 MB, nothing on the host)
python3 tools/validate.py                        # structure, metadata, real Lua parse, ids, references
python3 -m unittest discover -s tests            # Python tests + Lua unit tests (in Docker)
python3 tools/gen_images.py                      # regenerate poster, preview and trait icon
python3 tools/gen_sounds.py                      # regenerate the click sound
python3 tools/check_shaders.py                   # compile mod shaders (GLSL 330 + macOS 1.20) and check vanilla drift
python3 tools/disasm_class.py zombie/iso/SearchMode setEnabled   # engine bytecode of a class's methods
```

- **`validate.py`** always runs a structural check: blocks, brackets, strings, non-5.1 syntax and banned
  Build 41 APIs. When `luac` is on PATH or the Docker image exists, it also parses every Lua file with
  real Lua 5.1 `luac -p`. Kahlua, the game's VM, follows Lua 5.1 syntax but lacks part of its library (no
  `next`, `xpcall`, `math.random`...; list in `docs/game-api.md`): a call to what is missing fails the check.
- **Lua unit tests** live in `tests/lua/`. They load mod modules with the game's require paths and stub
  game globals. To run them directly:
  `docker run --rm -v "$PWD":/repo -w /repo total-blindness-lua:latest lua5.1 tests/lua/run.lua`.
  Only pure logic is unit-tested. Anything touching the game is verified against the installed game files
  and in-game.
- **`check_shaders.py`** compiles every mod shader with glslang twice: as written, and as the game converts
  it for macOS OpenGL 2.1. It also checks that a modded vanilla shader still matches the installed game's
  file outside the mod's marked block, so a game update that changes `screen.frag` is noticed. Run it after
  every game update.
- **`disasm_class.py`** prints the bytecode of methods in the installed `projectzomboid.jar`, with field,
  method and class names resolved, and string concatenations shown as templates (`"media/textures/{}"`). The game ships no Java sources and its runtime has no `javap`. Use it
  when vanilla Lua does not show what the engine does with a value, e.g. which uniform a SearchMode value
  becomes, or in which order events fire. Answers go into `game-api.md` tagged `[bytecode]`. Nested classes:
  `python3 tools/disasm_class.py zombie/iso/SearchMode '$PlayerSearchMode' update`. Switches are decoded
  (`value->target`), so a method's listing goes on past them; a string switch is a lookupswitch on `hashCode`
  followed by `equals` checks.
- Passing all of this proves nothing about in-game behaviour.

### Concept screens before visual changes

Visual changes are shown to the owner as concept images first (design D8). `docs/concept/echo-concept.html` draws a
room and a yard in the game's projection, on a 1920×1200 screen, with only what the mod can draw; its `now` style
ports the committed painter, `g` is the current look. Open it in a browser for the animated version (K clicks, 1–8
switch styles), or render stills with headless Chrome:

```bash
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --hide-scrollbars \
  --force-device-scale-factor=1 --window-size=1920,1200 --screenshot=out.png \
  "file://$PWD/docs/concept/echo-concept.html?shot=1&style=g&scene=room&moment=full"
```

Query: `style` (now, a, b, c, d, e, f, g), `scene` (room, yard), `moment` (pulse, full, memory), `radius`, `zoom`,
`speed`; `layout=pair&styles=f,g&rect=x,y,w,h` (side by side, 1:1 crops; window height + 62), `layout=sequence`
(pulse, full, memory; 2340×660), `layout=crop&rect=…&k=1.5` (a zoomed detail). Design D9's and D10's screens:
`layout=floor`, `flooryard`, `soundecho`, `heard`, `self`, `d10figures`, `d10sit`, `d10dash`, `d11sneak`, `d11look`,
`d12sharp`, `d14combat`; design D16's `d16street` (2614×643: the `street` scene with poles, bushes, trash, stones and
bins, now and proposed); design D15's `d15zombie` (2100×1986) and `d15car` (1920×1324), with `figs5=/absolute/folder`
(the zombie's reel, fall and lying frames, the player's swing and sitting in a car) and, for the yard's zombies,
`figs=`; design D17's `d17combat` (1750×2648: the weapon in hand now and as proposed, the stomp and a bat's strike at a zombie lying at the feet) with `figs6=/absolute/folder` (`w_now_*`, `w_new_*`, `st_*`, `fb_*`, `z_lie7`: `gen_looks.preview` with the item's own mesh in `WEAPONS` and the clips `Bob_AttackFloorStamp`, `Bob_AttackFloorBat` added to `POSES`). `renderPulses(ctx, o, pulses, after)` draws several pulses at once as the game does (each from its own origin,
age and radius, its picture only where no newer front has come, each with the figures as it caught them).

**The game's own characters in a concept** (design D10): `figs=/absolute/folder` loads figure sprites rendered from
the installed game's models (`tools/render_figure.py OUT.png --anim Zombie/Zombie_Walk --phase 0.3 --facing=1,0 …`,
see its `--help`); `real=1&selfSprite=self_walk` draws them instead of the echo's line figures, in their place among the
solids. `dash=/absolute/folder` loads the car dashboard's images cut out of the game's `UI2.pack`. `figs2=/absolute/folder`
loads the crouching and own-look sprites of design D11 (`sneak_*`, `look_*`; `render_figure.render` takes
`body_name="FemaleBody"`, any skinned `meshes`, `statics` carried by a bone, and flat `tones` by body region).

### Figure frames from the game's models

`tools/gen_figures.py` renders the figures the mod draws for people and zombies (design D10) from the installed game:
the body (`media/models_X/Skinned/MaleBody.x`), vanilla animations (`media/anims_X`), clothes as the game lays them
(textures over the skin, trousers and hair as meshes), in black and white with an outline, in eight directions, twice as
fine as zoom 1 and drawn three times finer still, then averaged (design D12: `RES`, `SS`). It writes
`media/ui/TotalBlindness_Figures_person.png`, `_zombie.png` and `client/TotalBlindness/FigureFrames.lua` (under a
minute on all cores, pure Python).
Run it again after a game update that changes characters. `tools/xmodel.py` reads the game's text `.x` files and
`tools/render_figure.py` poses and draws one figure; both are pure Python, no image libraries. Clips that carry the
body over the ground (a stagger, a fall: `gen_figures.TRAVELLING`) render with `pin_root=True`: the root bone's travel
is taken out and its height kept, as the game moves the character by that travel and draws the model where it stands
(design D15).

### The player's own look

`tools/gen_looks.py` renders the layers the player's own figure is put together from (design D11), twice as fine as
zoom 1 and smoothed (design D12: `RES`, `SS`; the face's features from the skin's texture), about 90 minutes on 10
cores: the body in fifteen parts (head, torso, hips, the limbs left and right), about twenty clothing classes,
six hats and four bags per sex, fifteen hair shapes, nine beards and 31 weapon classes in the right hand (design D17:
`WEAPONS`, each of the game's weapon models sorted into one by `WEAPON_RULES` on its names, else by its folder), in
twenty-four poses (standing, walking, running, two ways of sitting, four of crouching, and fourteen swings of three
frames: seven by the kind of weapon, the shove, the stomp and five strikes at the floor, these on a frame reaching
further below the feet, `REACHING_CANVAS`), plus each layer's halo at half size. Strides render five facings (the
other three are their mirror images half a stride on); poses held still and swings all eight (mirrored, the other
knee would be down, the weapon in the other hand), as do one-sided bags and the weapons, which have only their
items' own swings and strikes at the floor, the shove and the stomp. It writes the textures to `media/ui/TotalBlindness/Look/`: a layer's own, the smallest power of
two its frames fit in, or when they need more than 4096 x 2048, as many of those as they fill and a smaller one for
the rest (`m_trousers_a`, `_b`); the body's parts share theirs (`m_body_a`, `_b`, ...). Each frame names its texture
in `LookFrames.lua`; `LookData.lua` says which item draws as which class, which body parts it hides, its colours,
the hair styles and their hat versions. Which mesh an item draws as is decided by words in its model's name
(`GARMENT_WORDS`, `HAT_WORDS`), hair by its style's name (`HAIR_WORDS`). `--cache FRAMES.bin` keeps the rendered
frames (about 3 GB in memory, 285 MB on disk), and a later run with it packs them again without rendering (frames
of other layers or poses are rendered again; drop the file after changing the rendering itself).
`--preview OUT.png --look man|woman|fighter --pose atk_2handed --frame 2 --direction 3` renders a look straight from
the game's files; `--check OUT.png` with the same options puts it together from the generated textures the way the
mod draws it (the two should match).

## CI on GitHub

`.github/workflows/checks.yml` runs on every push and pull request (master spec §33; nothing local depends on it):
it builds the Lua toolchain image, then runs `validate.py`, the Python and Lua tests and `package.py --zip`, and
on `main` keeps `TotalBlindness.zip` as the run's artifact for 3 days (Actions → the run → Artifacts), handy for a
tester without the repository. What needs the installed game skips there: the shader compile (`check_shaders.py`; its
`#include`s are the game's own files) and the tests that read the game's files (`skipUnless … "game not installed"`;
a new test that reads them needs the same mark, or it fails on GitHub only). Run those on the Mac after every game
update. To see what GitHub sees, run the tests with an empty home: `HOME=$(mktemp -d) python3 -m unittest discover -s
tests` (the Lua tests then skip too, unless `DOCKER_CONFIG` points at the real `~/.docker`).

## Translations

The mod ships English (`Translate/EN/`) and Ukrainian (`Translate/UA/`). English is the reference: every other
language has the same files and keys, and the game shows English for any key a language lacks.
- **A new or changed text** goes into `EN/` and `UA/` in the same commit. `validate.py` warns about keys a language
  does not translate, and fails on keys English does not have, on placeholders (`%1`) that differ from English,
  and on a `%` written the wrong way for its file: `%%` in texts the game formats (UI, IG_UI, Sandbox, Tooltip), a
  single `%` in item names and `Mod.json` (shown as written), none at all in `Recorded_Media.json`
  ([game-api.md §2](game-api.md)).
- **Generated files** (`ItemName.json`, `Recorded_Media.json`) come from `tools/gen_learning_items.py` for every
  language in its `LANGUAGES`, with book and skill names taken from the game's own translations. Edit the
  generator, never the output.
- **`Mod.json`** holds the mod list's description in that language; English comes from `mod.info`.
- **The mod's language option** (owner, 2026-12-21): a player picks English or Ukrainian in the mod's options;
  by default the game's language, English for any language the mod has no files for. The game loads its own
  language only, so `tools/gen_strings.py` copies the texts of both into `TotalBlindness/Strings.lua` (generated:
  regenerate after editing a translation; `gen_learning_items.py` runs it too). The mod's code asks
  `Lang.text(key, ...)` instead of `getText` for its own keys; vanilla keys (`ContextMenu_Read`) stay on `getText`.
  `LanguageHooks.lua` puts item, audiobook, trait and skill names and the mod list's description in that language
  ([game-api.md §2](game-api.md)); audiobook titles and lines and the sandbox options stay in the game's language.
- **Adding a language**: add its code to `LANGUAGES` in the generator (with the braille suffix, the serum name and
  the audiobook texts), run it, and translate the hand-written files. The codes are the folder names in the game's
  `media/lua/shared/Translate/`.

## Packaging

`tools/package.py` builds the mod as a clean Workshop item (master spec §33–34): only what the game needs,
checked the way the game's own uploader checks it ([game-api.md §1](game-api.md#1-packaging-and-loading)).

```bash
python3 tools/package.py         # validate, then build build/TotalBlindness: Contents/, preview.png, workshop.txt
python3 tools/package.py --zip   # also build/TotalBlindness.zip, for another player to unzip into Zomboid/Workshop
```

- The build leaves out OS and editor junk (`.DS_Store`, `__pycache__`, swap files). It keeps
  `common/.placeholder`, because the Workshop does not upload empty folders.
- The checks: `Contents/` holds only the folders the game allows (`buildings/`, `creative/`, `mods/`; ours is
  `mods/`); no `.exe .dll .bat .app .dylib .sh .so .zip` anywhere; each mod has a `mod.info` with an id in
  `common/` or `42/`; `preview.png` is a square PNG of 256 or 512 px and at most 1 024 000 bytes; `workshop.txt` has
  a version and a title, a known visibility and only tags from the game's `WorkshopTags.txt`. A symlinked folder
  inside `Contents/` stops the build (it would be left out).
- **Hosted games need a copy, not the symlink.** On the linked folder a hosted game fails its file checksum
  ([troubleshooting.md](troubleshooting.md)). Swap the link for a copy before a multiplayer test and back after:

  ```bash
  python3 tools/package.py --install ~/Zomboid/Workshop/TotalBlindness --replace-link
  python3 tools/package.py --relink ~/Zomboid/Workshop/TotalBlindness
  ```

  The script replaces or deletes only what it made itself and only while it is unchanged: every folder it makes
  holds a `.totalblindness-package` marker listing its files and their hashes (Finder's `.DS_Store` and similar
  OS files do not count), and `--zip` rewrites only its own zip. A build that stopped half-way is replaced by the
  next one. `--replace-link` removes the symlink itself, never the repository behind it. `--out` must be `build/`
  or a folder outside the repository. While the copy is installed, code changes reach the game only after another
  `--install`.
- **Uploading to the Workshop** happens in the game (main menu → Workshop), from the item in
  `Zomboid/Workshop/TotalBlindness`. Install the build there first, as above, so the upload takes the clean copy.
  The page comes from `workshop.txt`: the text in English and Ukrainian (Steam BBCode, one `description=` per
  line), the tags (from the game's `WorkshopTags.txt`) and `visibility=public`. Every upload sets the visibility
  from this file again, so `unlisted` here would hide the mod with the next update; the preview is `preview.png` (`tools/gen_images.py`).
  The item is [3860949185](https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185), first uploaded on
  2026-12-22. Its `id=` line in `workshop.txt` makes every later upload update that item: never remove it. The
  uploader rewrites the copy's `workshop.txt` (title, description, tags, visibility), so the script sees a changed
  copy and keeps it: delete the copy yourself before the next `--install`.

## Reference sources for the game API

In order of trust (details in [game-api.md](game-api.md)):

1. **The installed game** (42.21.0) on the Mac: all vanilla `media/lua`, `media/scripts` and translations.
   Path above. Search it with `grep -rn`; never copy it into the repo.
2. **Vanilla B42 Lua mirror** ([GitHub](https://github.com/Project-Zomboid-Community-Modding/ProjectZomboid-Vanilla-Lua),
   42.20.2). It is useful for diffing against the previous version.
3. **PZwiki**: it blocks plain HTTP fetches (403), so read it in a browser.
4. [Unofficial JavaDocs 42.20](https://demiurgequantified.github.io/ProjectZomboidJavaDocs/) and
   [PZEventDoc](https://github.com/demiurgeQuantified/PZEventDoc). These show what exists in Java, not what Lua uses.

## Conventions

- **Branches:** `dev` for ongoing work, `main` (the default, what players see) for tested milestones.
- **Commits:** `<type>(<area>): <past-tense description>`, one line.
  Types are `feat`, `fix`, `ref`, `chore`, `docs` and `test`. One commit per phase at least.
- **Language:** English for code, identifiers, comments and docs.
- **Identifiers:** see [architecture.md](architecture.md#identifiers-never-change-once-shipped). Never
  rename them after they ship.
- **New module:** put it in `shared/TotalBlindness/` if the server could ever need it, otherwise in
  `client/TotalBlindness/`. Make it `return` a table, add it to the module table in architecture.md, and
  wire events only in `Main`.
- **New API use:** add it to game-api.md with its evidence tag before relying on it.
