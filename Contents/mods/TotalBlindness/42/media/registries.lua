-- Registry ids for Total Blindness. The game runs this file (exact name, directly under media/) before all
-- Lua files and scripts, so media/scripts can reference these ids. Lua code looks them up by id through
-- require("TotalBlindness/Registries"). Never change an id once shipped (docs/architecture.md).
CharacterTrait.register("totalblindness:totalblindness")
-- An eye hurt during the game (TotalBlindness/Eyes): never offered at character creation.
CharacterTrait.register("totalblindness:lefteyeblind")
CharacterTrait.register("totalblindness:lefteyelost")
CharacterTrait.register("totalblindness:righteyeblind")
CharacterTrait.register("totalblindness:righteyelost")
CharacterTrait.register("totalblindness:lefteyeinfected")
CharacterTrait.register("totalblindness:righteyeinfected")
