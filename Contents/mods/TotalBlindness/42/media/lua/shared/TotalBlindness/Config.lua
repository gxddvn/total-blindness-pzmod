---Tunable values for Total Blindness. Modules read constants from here instead of hard-coding them.
---Exception: the trait's point cost is `Cost` in media/scripts/TotalBlindness_Traits.txt, because the game
---reads it from the script.
local Config = {
    MOD_ID = "TotalBlindness",
    VERSION = "0.10.0",

    ---Debug log output. nil follows the game's -debug flag; true or false forces it.
    ---@type boolean|nil
    debugLogging = nil,

    ---The player's own body over the darkness: their own look that walks with them (client/TotalBlindness/
    ---PlayerAvatar.lua, designs D9-D11).
    silhouette = {
        walkStride = 1.2, -- tiles one full walk cycle (two steps) covers, the game's own stride (Bob_Walk): the feet
                          -- keep pace with the ground
        runStride = 1.7,  -- running or sprinting (Bob_Run)
        sneakStride = 0.96,    -- sneaking, crouched (Bob_WalkSneak: 0.8 of a walk's, measured from the feet)
        sneakLowStride = 0.81, -- crouched low by a wall (Bob_WalkLowSneak: 0.67 of a walk's)
        sneakRunStride = 1.37, -- running crouched (Bob_RunSneak: 0.8 of a run's)
        runSwing = 1.3,   -- how much further the limbs swing running
        runLean = 0.05,   -- how far the upper body leans forward running (in the figure's units)
        easeMs = 120,     -- how quickly the limbs start swinging or come to rest
    },

    ---The echolocation click (client/TotalBlindness/EcholocationController.lua). Key and automatic mode are mod options;
    ---the pause between clicks and their noise are sandbox options (EchoClickCooldown, EchoNoiseRadius).
    click = {
        sound = "TotalBlindness_Click", -- media/scripts/TotalBlindness_Sounds.txt
    },

    ---The pulse picture (EcholocationRenderer, EchoPainter), look G (design D8): black solids carrying level rows, with
    ---thin outlines. Its range comes from the Echolocation skill, its timing from the sandbox options EchoWaveSpeed,
    ---EchoHoldSeconds and EchoFadeSeconds (Settings).
    echo = {
        ringFadeFrom = 0.6,                   -- share of the way after which the front's rings dissipate; gone at its end
        edgeColor = { 0.93, 0.96, 1.0 },      -- outlines
        rowsColor = { 0.86, 0.93, 1.0 },      -- the level rows on every surface
        glowColor = { 0.6, 0.8, 1.0 },        -- the soft glow under near outlines and the front
        ringColor = { 0.86, 0.95, 1.0 },      -- the pulse front
        zombieEdgeColor = { 1.0, 0.5, 0.44 }, -- zombies stand out in red
        zombieRowsColor = { 1.0, 0.55, 0.48 },
        zombieGlowColor = { 1.0, 0.25, 0.2 },
        rowsTexture = "media/ui/TotalBlindness_Rows5.png",        -- a row every 5 screen pixels (tools/gen_images.py)
        memoryRowsTexture = "media/ui/TotalBlindness_Rows10.png", -- memory: every 10
        flashMs = 260,                        -- how quickly a surface the wave just reached settles from its flash
        floorAlpha = 0.38,                    -- the floor's rows next to where a pulse was sent (design D9)
        floorFlash = 1.2,                     -- how much brighter the floor is as the wave arrives
        floorFadeFrom = 0.5,                  -- share of the range from which the floor fades out...
        floorFadeTo = 0.98,                   -- ...and where it is gone: the range's edge is never drawn
        maxFloorQuads = 1200,                 -- a pulse's floor at most (the nearest): about a 30-tile open range
        keptPulses = 4,                       -- pulses one player sees at once: a door's beside a click's picture
        coverSlack = 0.5,                     -- tiles: an older picture this close to covered by a newer one goes
        maxDrawsPerFrame = 4000,              -- lines and quads per player: a pulse draws its nearest solids that fit,
                                              -- the front's ring and the floor counted; the hard limit is half again
    },

    ---Echoes of the player's own sounds (client/TotalBlindness/OwnSounds.lua, design D9): doors and windows they open,
    ---close or smash, shots, blows, loud work. Steps and the voice send none.
    ownSounds = {
        pollMs = 150,          -- how often the doors and windows around the player are checked
        doorRadius = 3,        -- tiles: a door or a window opened or closed
        radiusShare = 0.3,     -- other sounds: this share of how far zombies hear them (a smashed window: 6)...
        minRadius = 3,         -- ...but at least this far
        maxRadius = 8,         -- and at most this far
        nearTiles = 2,         -- an object's sound this close to the player, which they swung at or work on, is theirs
        actionMs = 1500,       -- that long after a swing
        clickMs = 1000,        -- the player's sounds this soon after a click are its noise (in multiplayer it comes back
                               -- from the server)
        voiceMs = 1000,        -- a sound of the player's waits a frame (speech then means it was the voice); older is dropped
        cooldownMs = 500,      -- between two pulses from one player's sounds
        sourceCooldownMs = 1000, -- one door, window or object sends at most one pulse this often
    },

    ---Echoes of zombies reeling back, going down and landing (client/TotalBlindness/ZombieReactions.lua, design D15):
    ---those the player hears (Hearing's zombie range) on their floor. A flinch sends none.
    zombieReactions = {
        pollMs = 100,     -- how often the zombies around the player are checked; one pulse per check at most
        waitMs = 1000,    -- a zombie's pulse waits its turn this long at most (many at once: the nearest first)
        reelRadius = 2,   -- tiles: reeling back from a blow or a shove, or going down
        landRadius = 3,   -- tiles: hitting the floor
    },

    ---Echoes of the running engine of the car the player sits in (client/TotalBlindness/EngineEcho.lua, design D15).
    ---How far they reach past the car's body is the sandbox option EchoEngineRadius; every pulse in that car, the
    ---click's too, reaches no further.
    engine = {
        restMs = 500,  -- between pulses while the car stands...
        fastMs = 250,  -- ...and at fastKmh or faster
        fastKmh = 40,
    },

    ---Passive hearing: world sounds and nearby zombies (client/TotalBlindness/Hearing.lua, SoundClassifier).
    hearing = {
        minIntensity = 0.08,     -- quieter sounds are not shown
        loudVolume = 40,         -- world-sound volume that counts as fully loud
        markerMs = 1800,         -- how long a medium sound stays; louder ones stay longer
        maxMarkers = 24,         -- sounds kept per player
        maxJitter = 1.5,         -- tiles of position error for the faintest sounds
        recognizeFrom = 0.45,    -- how clearly (0..1, closeness) a known source must be heard to be recognized
        maxRings = 4,            -- rings of the pulsing indicator for the loudest sounds
        sourceCooldownMs = 1500, -- one source (an engine, a thumped door) makes at most one marker this often
        showSourceHints = true,  -- partially recognized sounds show a small sign of their kind
        pollMs = 400,            -- how often nearby zombies are checked
        zombieRange = 14,        -- tiles; zombies farther away are never heard
        footstepRange = 5,       -- tiles; a moving zombie's steps are only heard this close
        chanceIdle = 0.02,       -- per poll: an idle zombie's occasional moan
        chanceMoving = 0.10,     -- steps of a zombie walking around
        chanceApproaching = 0.35, -- growls of a zombie coming towards you
        chanceAttacking = 0.8,
        zombieCooldownMs = 1300, -- one zombie is heard at most this often
        figureHoldMs = 3000,     -- a recognized character stays this long after it was last heard (design D9)...
        figureFadeMs = 1500,     -- ...then fades out over this
        maxFigures = 16,         -- characters kept per player; the one heard longest ago goes first
        keenMultiplier = 1.25,   -- base:keenhearing: hear further
        hardMultiplier = 0.7,    -- base:hardofhearing: hear less far
    },

    ---Spatial memory (client/TotalBlindness/SpatialMemory.lua, MemoryMap, MemoryRenderer). Familiarity is 0..1;
    ---each observation adds a share of what is still unknown.
    memory = {
        scanGain = 0.12,       -- one manual pulse, for what it reached right next to the player
        automaticFactor = 0.5, -- automatic pulses teach this share of that
        distanceWeight = 0.5,  -- what the pulse reached at its edge is learned this much less
        walkGain = 0.05,       -- each step onto a square: its route, and its road if it is one
        roadScanRadius = 8,    -- tiles: roads a pulse teaches (a floor lookup per square)
        learnRadius = 24,      -- tiles: a pulse teaches memory only this far (the draw radius); keeps big pulses cheap
        contradiction = 0.6,   -- remembered structure a pulse passed through keeps this share
        maxEntries = 40000,    -- beyond this the least familiar entries are forgotten
        showFrom = 0.18,       -- nothing fainter is drawn: one pulse or a few steps are not enough
        drawRadius = 24,       -- tiles around the player
        maxDrawsPerFrame = 2500,    -- lines and quads: the nearest chunks whose structure fits, drawn back to front
        buildChunksPerFrame = 4,    -- chunks whose solids may be built in one frame (the rest show a frame later)
        keptChunks = 150,           -- chunks that keep their solids; beyond, the oldest let theirs go
        maxPathLinesPerFrame = 500, -- routes and roads, drawn after structure
        alpha = 0.34,          -- outlines' opacity at full familiarity: always weaker than a live scan
        rowsAlpha = 0.16,      -- rows' opacity at full familiarity
        color = { 0.55, 0.66, 0.9 },      -- structure
        routeColor = { 0.55, 0.62, 0.75 }, -- walked paths
        roadColor = { 0.8, 0.72, 0.55 },  -- roads
        roadWidth = 2,
    },

    ---Line drawing for sound markers (client/TotalBlindness/SoundRenderer.lua). Screen pixels unless noted.
    render = {
        dash = 7,
        gap = 5,
        thickness = 2,
        maxDashesPerFrame = 3000, -- safety cap; the farthest outlines are dropped first
    },

    ---On-screen numbers for testing (client/TotalBlindness/DebugOverlay.lua). nil follows the -debug flag.
    ---@type boolean|nil
    debugOverlay = nil,
}

return Config
