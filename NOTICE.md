# Notices

The code and the original art of Total Blindness are under the MIT licence ([LICENSE](LICENSE)), © 2026 gxddvn.
That covers the Lua, the tools, the documentation, the icon (`tools/gen_icon.py`), the UI images drawn by
`tools/gen_images.py` and the sounds synthesised by `tools/gen_sounds.py`.

## Files derived from Project Zomboid

These files are generated from the installed game. They are not covered by the MIT licence: what they are made
of belongs to The Indie Stone, and they are here only so that the mod works in Project Zomboid.

| Files (under `Contents/mods/TotalBlindness/42/media/`) | Made from | By |
|---|---|---|
| `ui/TotalBlindness/Look/*.png` | the game's character models, animations and textures, rendered in black and white | `tools/gen_looks.py` |
| `ui/TotalBlindness_Figures_person.png`, `ui/TotalBlindness_Figures_zombie.png` | the game's character models and animations, rendered in black and white | `tools/gen_figures.py` |
| `scripts/TotalBlindness_BrailleBooks.txt` | copies of the vanilla skill book item scripts | `tools/gen_learning_items.py` |
| `lua/shared/TotalBlindness/LearningData.lua` | lists of vanilla skill books and recorded media | `tools/gen_learning_items.py` |
| `lua/shared/Translate/*/ItemName.json`, `lua/shared/Translate/*/Recorded_Media.json` | book, skill and media names from the game's own translations | `tools/gen_learning_items.py` |

## A request

Not a condition of the licence, just a request: please don't reupload Total Blindness to the Steam Workshop. For a
server or a modpack, add the original Workshop item, or a Workshop collection that includes it, so that everyone
gets the fixes.
