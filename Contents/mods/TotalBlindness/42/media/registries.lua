-- Registry ids for Total Blindness. The game runs this file (exact name, directly under media/) before all
-- Lua files and scripts, so media/scripts can reference these ids. Lua code looks them up by id through
-- require("TotalBlindness/Registries"). Never change an id once shipped (docs/architecture.md).
CharacterTrait.register("totalblindness:totalblindness")
