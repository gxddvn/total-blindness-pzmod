---Tunable values for Total Blindness. Modules read constants from here instead of hard-coding them.
---Exception: the trait's point cost is `Cost` in media/scripts/TotalBlindness_Traits.txt, because the game
---reads it from the script.
local Config = {
    MOD_ID = "TotalBlindness",
    VERSION = "0.1.0",

    ---Debug log output. nil follows the game's -debug flag; true or false forces it.
    ---@type boolean|nil
    debugLogging = nil,

    ---World darkness through the SearchMode vignette (client/TotalBlindness/Darkness.lua).
    ---Each value is clamped to the engine's range for that parameter.
    darkness = {
        radius = 1.5,        -- clear area around the player, in the engine's radius units
        gradientWidth = 1.0, -- soft edge between the clear area and the darkness
        darkness = 1.0,      -- 1 = black
        blur = 1.0,
        desaturation = 1.0,
    },
}

return Config
