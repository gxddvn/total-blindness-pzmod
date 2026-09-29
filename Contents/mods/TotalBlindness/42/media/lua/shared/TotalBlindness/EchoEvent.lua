---The standard record of one thing a blind player perceived through sound. Detection creates it
---(Hearing), EchoStore keeps it until it has faded, and SoundRenderer draws it. Detection
---and rendering meet only here (docs/architecture.md, rule 2). Pure Lua: no game calls.
local EchoEvent = {}

EchoEvent.CLICK = "click" -- the player's own echolocation click: reveals geometry (shapes)
EchoEvent.SOUND = "sound" -- a sound heard in the world: a faint marker near its source

---@param kind string EchoEvent.CLICK or EchoEvent.SOUND
---@param x number world position of the source
---@param y number
---@param z number
---@param time number ms timestamp (getTimestampMs) when it was perceived
---@param fields table|nil intensity, radius, duration, confidence, category, recognition, rings, reveal, shapes,
---  lifetime
---@return table
function EchoEvent.new(kind, x, y, z, time, fields)
    fields = fields or {}
    local event = {
        kind = kind,
        x = x,
        y = y,
        z = z,
        time = time,
        intensity = fields.intensity or 1,           -- 0..1, perceived loudness
        radius = fields.radius or 1,                 -- click: reach in tiles; sound: marker size in tiles
        duration = fields.duration or 2000,          -- ms something stays visible once revealed
        confidence = fields.confidence or 1,         -- 0..1; lower means a less precise position
        -- Sounds (SoundClassifier): the source's category (nil when unknown), how well it was recognized,
        -- the indicator's ring count, and what a recognized sound shows, captured when it was heard:
        -- { object, x, y, z, dir } (figure), { corners, z } (outline) or { sprite, x, y, z } (sprite).
        category = fields.category,
        recognition = fields.recognition or "unknown",
        rings = fields.rings or 1,
        reveal = fields.reveal,
        shapes = fields.shapes,                      -- click only: revealed geometry (GeometryScanner)
    }
    -- A click lives until its farthest shape has faded; a sound until its own marker has.
    event.expires = time + (fields.lifetime or event.duration)
    return event
end

---Opacity of something revealed at revealTime that stays visible for duration ms: full at the reveal,
---then fading. power > 1 fades fast at first and leaves a long faint tail.
---@return number 0..1; 0 before the reveal and after it has faded
function EchoEvent.fade(revealTime, duration, now, power)
    local age = now - revealTime
    if age < 0 or age >= duration then
        return 0
    end
    return (1 - age / duration) ^ (power or 1)
end

return EchoEvent
