---Tunable values for Total Blindness. Modules read constants from here instead of hard-coding them.
---Exception: the trait's point cost is `Cost` in media/scripts/TotalBlindness_Traits.txt, because the game
---reads it from the script.
local Config = {
    MOD_ID = "TotalBlindness",
    VERSION = "0.1.0",

    ---Debug log output. nil follows the game's -debug flag; true or false forces it.
    ---@type boolean|nil
    debugLogging = nil,

    ---The player's own character drawn over the darkness (client/TotalBlindness/PlayerAvatar.lua).
    ---Sizes are relative to the on-screen height of one floor level, so they follow the game zoom.
    ---In -debug mode they can be tuned live (Shift + [ ] ; ' , .) and read back from console.txt.
    avatar = {
        panelLevels = 1.0,  -- panel height, in floor-level heights
        panelAspect = 0.75, -- panel width / height
        feetAt = 0.92,      -- where the feet are inside the panel, from the top (0..1)
        modelZoom = 0,      -- ISUI3DModel:setZoom; vanilla avatars use 0
    },
}

return Config
