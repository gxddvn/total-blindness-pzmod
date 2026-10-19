---Characters a blind player keeps hearing (design D9): a zombie, an animal or a person heard clearly enough to be
---recognized stays as its silhouette where it was last heard, as long as it keeps being heard. Each new sound of it
---moves the silhouette there and turns it as it then stood, with a short flash; only silence fades it out. Nothing of
---where it goes between two sounds is shown. Hearing adds what is heard, SoundRenderer draws it. Pure Lua: no game calls.
local HeardFigures = {}

local FLASH, FLASH_MS = 0.6, 300 -- a new sound's flash: its strength and how quickly it settles

local byPlayer = {} -- playerIndex -> source -> { source, figure, heardAt }
local sorted = {}   -- forEach's records back to front, reused
local faded = {}    -- forEach's sources to forget, reused

---Records a character heard now. Beyond `capacity` characters, the one heard longest ago is forgotten.
---@param source any the character (the key: the same character's next sound moves its silhouette)
---@param figure table its figure as heard now (EchoShapes.figure: x, y, z, facing, pose)
function HeardFigures.hear(playerIndex, source, figure, now, capacity)
    local records = byPlayer[playerIndex]
    if records == nil then
        records = {}
        byPlayer[playerIndex] = records
    end
    local record = records[source]
    if record == nil then
        local count, oldest = 0, nil
        for _, other in pairs(records) do
            count = count + 1
            if oldest == nil or other.heardAt < oldest.heardAt then
                oldest = other
            end
        end
        if count >= capacity and oldest ~= nil then
            records[oldest.source] = nil
        end
        record = { source = source }
        records[source] = record
    end
    record.figure, record.heardAt = figure, now
end

---Pure: how strongly a character last heard at `heardAt` still shows: fully for holdMs of silence, then fading out
---over fadeMs.
function HeardFigures.alpha(heardAt, now, holdMs, fadeMs)
    local silence = now - heardAt
    if silence <= holdMs then
        return 1
    end
    return math.max(0, 1 - (silence - holdMs) / fadeMs)
end

---Pure: the flash of a sound just heard, 0 once it has settled.
function HeardFigures.flash(heardAt, now)
    return FLASH * math.max(0, 1 - (now - heardAt) / FLASH_MS)
end

local function backToFront(a, b)
    local fa, fb = a.figure, b.figure
    return fa.x + fa.y < fb.x + fb.y
end

---Calls fn(record, alpha, flash) for each character the player still hears, back to front; forgets those faded out.
function HeardFigures.forEach(playerIndex, now, holdMs, fadeMs, fn)
    local records = byPlayer[playerIndex]
    if records == nil then
        return
    end
    local n, gone = 0, 0
    for source, record in pairs(records) do
        if HeardFigures.alpha(record.heardAt, now, holdMs, fadeMs) <= 0 then
            gone = gone + 1
            faded[gone] = source
        else
            n = n + 1
            sorted[n] = record
        end
    end
    for i = 1, gone do
        records[faded[i]] = nil -- forgotten after the loop: tables are not changed while traversed
        faded[i] = nil
    end
    for i = #sorted, n + 1, -1 do
        sorted[i] = nil
    end
    table.sort(sorted, backToFront)
    for i = 1, n do
        local record = sorted[i]
        fn(record, HeardFigures.alpha(record.heardAt, now, holdMs, fadeMs), HeardFigures.flash(record.heardAt, now))
    end
end

---@return boolean whether the character was heard after `time` (its silhouette is newer than a pulse taken then)
function HeardFigures.heardSince(playerIndex, source, time)
    local records = byPlayer[playerIndex]
    local record = records and records[source]
    return record ~= nil and record.heardAt > time
end

---@return integer characters the player still hears
function HeardFigures.count(playerIndex)
    local n = 0
    for _ in pairs(byPlayer[playerIndex] or {}) do
        n = n + 1
    end
    return n
end

function HeardFigures.clear(playerIndex)
    byPlayer[playerIndex] = nil
end

return HeardFigures
