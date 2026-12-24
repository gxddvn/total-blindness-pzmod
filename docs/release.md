# Release plan

The checklist for the first public release and for every update after it. Status is kept here, so the
next session can pick up where the last one stopped.

## Decisions

| Decision | Choice | Date |
|---|---|---|
| Mod name | **Total Blindness** (no Workshop mod with this name as of 2026-11-03; the closest is the B41-only "Blind Trait Mod", last updated in 2022) | 2026-11-03 |
| Author | **gxddvn**, the same name everywhere; a team name can come later (GitHub organisation transfer, Steam profile name) | 2026-11-03 |
| Workshop title | `Total Blindness — Blind Trait & Echolocation [B42]` (longer than the `mod.info` name, for search; in `workshop.txt`) | 2026-11-04 |
| First version | `0.9.0`, public beta (already in `mod.info`); `1.0.0` after the first round of fixes | 2026-11-04 |
| Icon | **Chosen: G6** with the plain sans title (the mod as a whole is not gothic, so no gothic font). Built by `tools/gen_icon.py` into `docs/art/`. The way there, on the comparison sheets `docs/concept/icon-sheet*.png`: A eye, B sonar, C room (sheet 1); the owner liked A as a brand and C as information, so D–F mixed them (2); then A's eye dripping over C's room, G and H (3); smoother drips and a darker background (4); drips without sharp turns or bulges (5); a creepier gothic eye: thorn lashes, corner wings, a milky dead iris, red veins, a blade cut (6); bigger drips ending in drops (7); drips that leave the lid in a soft funnel, thin to a thread and swell into the drop (8) | 2026-11-04 |
| Licence | MIT stays, plus a polite request not to reupload (README, NOTICE, Workshop page; not legally binding). Files derived from the game are listed in `NOTICE.md` as not covered by MIT; `LICENSE` stays plain MIT so GitHub still detects it | 2026-11-04 |

**Never changes after the first public upload:** `id=TotalBlindness` in `mod.info` and the Workshop item id
written into `workshop.txt` by the uploader. Saves and server configs refer to both. Name, description and
author can change any time.

## Stages

| # | Stage | Owner | Status |
|---|---|---|---|
| 0 | Decisions above | owner | done |
| 1 | Code freeze: push, final run of the full test in `docs/testing.md`, `mod.info` for the beta | owner tests, Claude fixes | done: the full test TF passed (owner, 2026-11-04); the owner pushes |
| 2 | Icon: master image, exports (`preview.png` 512, `poster.png`, small `icon=` without text, GitHub social preview 1280×640, banner) | Claude, owner picks | done: `docs/art/`, `preview.png` 512, `poster.png` 512, `icon.png` 32; the GitHub social preview is uploaded by hand (repo Settings → Social preview) |
| 3 | Media: 8–10 screenshots 1920×1080, a 30–60 s trailer on YouTube, 2–3 GIFs for the README | owner records in game, Claude gives the shot list | shot list ready: [release-media.md](release-media.md); the test kit takes the stills (photo mode, 2026-11-06) and plays the trailer clips (director, 2026-12-21); all seven clips recorded and the trailer's first cut made with the Mac's own tools (2026-12-21, `tools/media/`); the three GIFs are in `docs/media/` and the README; S1–S8 taken from the recordings, S8 in Ukrainian and S10 in both languages from the owner's menu recordings (`docs/media/screenshots/`); S9 in both languages after the fix for Ukrainian letters (2026-12-21, checked in the game); all of S1–S10 are done and in the README (2026-12-22); the owner likes the trailer, the game's own music added (2026-12-22). Trailer on YouTube, Unlisted: <https://youtu.be/V3sfhQjuX-4> (2026-12-22). **Done** |
| 4 | Texts: README for players, player guide in `docs/guide/`, `workshop.txt`, `CHANGELOG.md`, issue template | Claude | done, with the screenshots and GIFs in the README (2026-12-22); the Steam Guide and pinned discussion come in stage 5, once the item exists |
| 5 | Publish: GitHub Release, Workshop hidden → check → public, Nexus (optional), announcements | owner uploads, Claude prepares | GitHub Release `v0.9.0` is out and the repository is open; the mod is on the [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3860949185), unlisted at first; the owner checked it from the subscription, the download is the same as the repository (2026-12-22) |
| 6 | First week after release: comments, issues, hotfixes | both | **0.9.1** (the click on Z instead of K, 2026-12-23): checked in the game by the owner, commit `9089286`, on the Workshop and as GitHub Release `v0.9.1` the same day; the zip and the subscription's download are the same as the commit. S9 with "(Z)" was taken again on 2026-12-24. **0.10.0** (losing sight during play, 2026-12-24): played by Claude in the game, alone and by two players on a local server (T5–T9 in [testing.md](testing.md)); next the owner's upload to the Workshop and the GitHub Release `v0.10.0` |
| 7 | After the release: a full code review and optimisation (the owner, 2026-12-22) | Claude reviews and measures, the owner tests | after stage 5, see the note below |

## Stage notes

**1. `mod.info`.** The game's parser (`zombie/gameStates/ChooseGameInfo`, `[install]` 42.21) reads `author`,
`icon`, `url`, `modversion`, `category`, `require`, `incompatible`, `loadModAfter`, `loadModBefore`, `pack`,
`tiledef`, `versionMin`, `versionMax`. It does not read `tags`; that line is harmless. `icon=` is added once
the icon is picked.

**2. Icon sizes.** `tools/package.py` accepts a square `preview.png` of 256 or 512 px up to 1 024 000 bytes.
Text is unreadable below 64 px, so the small `icon=` drops the title and the room: the eye alone. Installed B42
mods mostly use a 32 px `icon=` (24 of 52) and a 256 or 512 px poster. `tools/gen_icon.py` rebuilds every size
from code (it needs Pillow, see its docstring): `docs/art/icon-master-2048.png`, `icon-512.png`,
`icon-small-{128,64,32}.png`, `social-preview-1280x640.png` (GitHub social preview and README header), and
writes `preview.png`, `poster.png` and `icon.png` in place.

**3. Media.** Motion explains this mod, not stills: the wave spreading and fading. Concept renders in
`docs/concept/` are mock-ups and are never shown as screenshots. The shot list, the trailer plan and the GIFs are in [release-media.md](release-media.md).

**4. Texts.** One source, several shop windows. The player guide lives in `docs/guide/`, one page per topic:
what it is and is not; install (single player, server `Mods=` and `WorkshopItems=`); first steps and
controls; echolocation; hearing; memory; living blind (maps, braille, audiobooks, reading aloud); getting
sight back (serum, surgery); multiplayer; all 42 sandbox options with defaults; compatibility and limits;
FAQ; troubleshooting (`docs/troubleshooting.md`, where `console.txt` is); changelog. Developer documents
stay in `docs/` (decided 2026-11-04: too many links in the docs, the memory notes and the vault point there). On Steam the same texts go into a Steam Guide in the Project Zomboid hub and a pinned
"FAQ / Bug reports" discussion, converted to BBCode.

**5. GitHub first.** The README, the Workshop page and the video link to `main`, the default branch, so before anything
goes public `dev` is merged into `main` and the repository is opened; then the GitHub Release:

1. On the merged `main`: `python3 tools/package.py --zip` makes `build/TotalBlindness.zip` (about 200 MB; GitHub
   takes files up to 2 GB in a release).
2. GitHub › Releases › Draft a new release: tag `v0.9.0` on `main`, title `Total Blindness 0.9.0, public beta`, the
   0.9.0 part of `CHANGELOG.md` as the text, the zip dragged into the files box, Publish.
3. Check: download the zip from the release page, unzip it into `Zomboid/Workshop/`, start the game.

**5. Workshop upload.** Upload from the clean build (`python3 tools/package.py --install ~/Zomboid/Workshop/TotalBlindness`),
never from the repo symlink. First upload hidden; subscribe to the item, remove the local Workshop folder
for the check, start the game from the subscription; then public (Steam asks to accept the Workshop
agreement). Screenshots and the YouTube trailer (<https://youtu.be/V3sfhQjuX-4>) are added on the Steam
page. The video stays Unlisted (the owner's decision, 2026-12-22), and its description gets the Workshop link. Put the
symlink back with `--relink` afterwards. Every update gets Change Notes on Steam and an entry in `CHANGELOG.md`.

**6. An update.** The same item, never a new one: the uploader goes by the `id=` in `workshop.txt`.

1. The owner checks a local copy. While it is in `~/Zomboid/Workshop/`, the Workshop subscription is off (Unsubscribe
   on the item's page), or the game sees the mod twice. The copy: `python3 tools/package.py --install
   ~/Zomboid/Workshop/TotalBlindness`.
2. The date goes into the version's heading in `CHANGELOG.md`; commit; `main` is brought to `dev`; push.
3. In the game: main menu › Workshop › Create and update items › Total Blindness. The page must show the item's id, not
   offer a new one. Next, the change notes, upload. The game sends `workshop.txt`'s title, description, tags and
   visibility too, so a text changed only on the Steam page is overwritten.
   Copy the change notes from a code block or a plain text file: a rendered preview eats the `*` of `[*]`, and the
   list comes out broken (0.9.1). On the Change Notes page a `[list]` also falls out of the dark box, so plain lines
   with "- " look tidier. A note can be changed later: Edit, next to the update.
4. GitHub › Releases › Draft a new release, as for 0.9.0, with the new tag on `main` and the new zip (`--zip`).
5. Move the local copy out of `~/Zomboid/Workshop/`, subscribe again, start the game, look at the version in
   `console.txt`.

**7. Code review and optimisation.** Deferred until after the release by the owner (2026-12-22). What is known: the
game's FPS counter in the trailer takes on the owner's old Windows laptop showed about 10 in the street and with
zombies (T3, T4), 18–20 in the house and the fight (T2, T6), 31–35 in T1 and T7, 60 in T5. On the Mac the owner saw no
slowdown. The same scenes were not measured without the mod, so its share is unknown: measure that first.

## Open questions

- The game updated to **42.23.0** on 2026-12-14, after the full test passed on 42.21. The shader check still
  passes (`screen.frag` matches vanilla outside the mod's block). The game renamed some skills in Ukrainian
  ("Різьблення" → "Різьбярство"), so the braille book and audiobook names were generated again on 2026-12-21
  (`tools/gen_learning_items.py`; the English names did not change). Is the recording session also enough of a
  check on 42.23, or does the release need another full test?
- **The mod's language option** is new for the release (owner, 2026-12-21: the trailer in English only, the mod in
  English and Ukrainian on a player's choice, the game's language by default). It replaces item, trait and skill
  names and the mod list's description through the game's own methods (`LanguageHooks.lua`), checked against the
  game's code. **Checked in the game by the owner (2026-12-22)**: switching works. So does the world's own layer
  (`WorldLayer.lua`): the world draws right.
