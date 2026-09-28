# Troubleshooting

## Logs

| File | Contents |
|---|---|
| `%USERPROFILE%\Zomboid\console.txt` | Current or last session: our `[TotalBlindness]` lines and Lua errors |
| `%USERPROFILE%\Zomboid\logs\` | Earlier sessions |

Useful searches: `TotalBlindness`, `ERROR`, `STACK TRACE`, `Exception`.
With `-debug`, Lua errors also show an on-screen error counter.

## The mod is not in the Mods list

- **Wrong folder.** This file must exist:
  `%USERPROFILE%\Zomboid\Workshop\TotalBlindness\Contents\mods\TotalBlindness\42\mod.info`.
  The Workshop folder in the game install (`steamapps\common\ProjectZomboid\Workshop`) is the wrong one.
- **Duplicate copies.** Remove `Zomboid\mods\TotalBlindness`, unsubscribe from any Workshop copy, and make sure
  only one folder has `id=TotalBlindness`.
- **Folder name case.** It must be `common`, `media`, `lua`, all lowercase. `tools/validate.py` catches this.

## Our log lines

| Line | Meaning | Action |
|---|---|---|
| `ERROR: require() did not return module tables` | The game's `require` does not return module values, so the module pattern is wrong | Send the log. The module layout needs to change (architecture.md → Module loading). |
| `WARN: module files ran more than once` | The game executes module files both on auto-load and on `require` | Send the log. Harmless now; it matters once modules keep state. |
