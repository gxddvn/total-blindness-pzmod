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

    ---The echolocation click (client/TotalBlindness/ClickAbility.lua). Its key is in the game's mod options.
    click = {
        sound = "TotalBlindness_Click", -- media/scripts/TotalBlindness_Sounds.txt
        cooldownMs = 1200,
        noiseRadius = 8,                -- tiles: zombies within it can hear the click (addSound)
        noiseVolume = 8,                -- addSound volume: its weight when zombies pick a sound to follow
    },

    ---What a click reveals and how it fades (GeometryScanner, EchoRenderer). The radius is never drawn.
    echo = {
        radius = 12,           -- tiles the wave reaches; scaled by hearing traits
        waveSpeed = 18,        -- tiles per second: outlines appear as the wave front passes them
        fadeMs = 2600,         -- how long an outline stays after the front passed
        fadePower = 1.6,       -- > 1: bright at first, then a long faint tail
        distanceDimming = 0.6, -- outlines at the edge of the radius are this much fainter
        maxClicks = 3,         -- click echoes kept per player
        objects = true,        -- outline furniture, trees and vehicles on reached squares
        zombies = true,        -- brief silhouettes of zombies the wave reaches
    },

    ---Passive hearing: world sounds and nearby zombies become faint markers (client/TotalBlindness/Hearing.lua).
    hearing = {
        minIntensity = 0.08,     -- quieter sounds are not shown
        loudVolume = 40,         -- world-sound volume that counts as fully loud
        markerMs = 1800,         -- how long a sound marker stays
        maxMarkers = 24,         -- sound markers kept per player
        maxJitter = 1.5,         -- tiles of position error for the faintest sounds
        showSourceHints = true,  -- subtle shape differences by source type (zombie, object, ...)
        pollMs = 400,            -- how often nearby zombies are checked
        zombieRange = 14,        -- tiles; zombies farther away are never heard
        footstepRange = 5,       -- tiles; a moving zombie's steps are only heard this close
        chanceIdle = 0.02,       -- per poll: an idle zombie's occasional moan
        chanceMoving = 0.10,     -- steps of a zombie walking around
        chanceApproaching = 0.35, -- growls of a zombie coming towards you
        chanceAttacking = 0.8,
        zombieCooldownMs = 1300, -- one zombie is heard at most this often
        keenMultiplier = 1.25,   -- base:keenhearing: hear further
        hardMultiplier = 0.7,    -- base:hardofhearing: hear less far
    },

    ---Line drawing (client/TotalBlindness/EchoRenderer.lua). Screen pixels unless noted.
    render = {
        dash = 7,
        gap = 5,
        thickness = 2,
        wallHeight = 1.0,         -- floor levels
        maxDashesPerFrame = 3000, -- safety cap; the farthest outlines are dropped first
    },

    ---On-screen numbers for testing (client/TotalBlindness/DebugOverlay.lua). nil follows the -debug flag.
    ---@type boolean|nil
    debugOverlay = nil,
}

return Config
