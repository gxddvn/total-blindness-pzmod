---Tunable values for Total Blindness. Modules read constants from here instead of hard-coding them.
---Exception: the trait's point cost is `Cost` in media/scripts/TotalBlindness_Traits.txt, because the game
---reads it from the script.
local Config = {
    MOD_ID = "TotalBlindness",
    VERSION = "0.1.0",

    ---Debug log output. nil follows the game's -debug flag; true or false forces it.
    ---@type boolean|nil
    debugLogging = nil,
}

return Config
