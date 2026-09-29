---Timing of one echolocation pulse (spec v2 §7–8). Pure Lua: no game calls.
local Pulse = {}

---GLSL smoothstep; with edge0 == edge1 it is a step at edge1.
local function smoothstep(edge0, edge1, x)
    if x >= edge1 then
        return 1
    end
    if x <= edge0 then
        return 0
    end
    local t = (x - edge0) / (edge1 - edge0)
    return t * t * (3 - 2 * t)
end

---How long the front grows to `radius` at waveSpeed tiles per second.
---@return number ms
function Pulse.growMs(radius, waveSpeed)
    return radius / waveSpeed * 1000
end

---Where a pulse is at time `now`: the front grows at waveSpeed tiles per second up to the snapshot's
---radius, the picture stays for holdMs after that, then fades out over fadeMs. The rings travel with the
---front and dissipate over the last part of its way (from ringFadeFrom, 0..1, of the radius), so they are
---gone when the front stops: no ring ever rests on the range.
---@param snapshot table { time, radius }
---@return number front (tiles), number visibility (0..1), number ring strength (0..1)
function Pulse.timeline(snapshot, now, waveSpeed, holdMs, fadeMs, ringFadeFrom)
    local t = now - snapshot.time
    if t < 0 then
        return 0, 0, 0
    end
    local growMs = Pulse.growMs(snapshot.radius, waveSpeed)
    local progress = growMs > 0 and math.min(1, t / growMs) or 1
    local front = snapshot.radius * progress
    local visibility = 1
    if t > growMs + holdMs then
        visibility = math.max(0, 1 - (t - growMs - holdMs) / fadeMs)
    end
    local ring = 1 - smoothstep(math.min(ringFadeFrom or 1, 1), 1, progress)
    return front, visibility, ring
end

---Pure: what shows while a new pulse sweeps through the previous one (spec v2 §16, §66: a sequence of scans, like
---a beacon; a new ping never blanks the picture). Inside the new front the new snapshot shows; beyond it, measured
---from the new pulse's origin, the previous one, held as bright as it was when the new pulse began (it neither flashes
---back to full nor fades out from under the sweep), and never brighter than the new picture, so both fade out
---together. The previous picture is gone once the new front has covered all of it, even if the player moved.
---@param current table|nil the latest snapshot { time, radius, x, y }
---@param previous table|nil the one before it
---@param out table|nil filled and returned instead of a new table (the renderer reuses one per player)
---@return table view: currentFront, currentVisibility and currentRing of the latest pulse; previousFront and
---  previousVisibility of what still shows of the previous one (visibility 0 when nothing does); the latest pulse's
---  origin originX, originY
function Pulse.sweep(current, previous, now, waveSpeed, holdMs, fadeMs, ringFadeFrom, out)
    local view = out or {}
    view.currentFront, view.currentVisibility, view.currentRing = 0, 0, 0
    view.previousFront, view.previousVisibility = 0, 0
    if current == nil then
        current, previous = previous, nil
    end
    if current == nil then
        return view
    end
    view.originX, view.originY = current.x, current.y
    view.currentFront, view.currentVisibility, view.currentRing = Pulse.timeline(current, now, waveSpeed, holdMs,
        fadeMs, ringFadeFrom)
    if previous == nil then
        return view
    end
    local _, heldVisibility = Pulse.timeline(previous, current.time, waveSpeed, holdMs, fadeMs, ringFadeFrom)
    local previousFront = Pulse.timeline(previous, now, waveSpeed, holdMs, fadeMs, ringFadeFrom)
    local dx, dy = (previous.x or current.x) - current.x, (previous.y or current.y) - current.y
    if heldVisibility <= 0 or view.currentFront >= previousFront + math.sqrt(dx * dx + dy * dy) then
        return view -- the previous picture was gone already, or the new front has covered it
    end
    view.previousFront = previousFront
    view.previousVisibility = math.min(heldVisibility, view.currentVisibility)
    return view
end

---Pure: how often automatic pulses come. The player chooses (mod option); a server may set a longer minimum
---(sandbox EchoAutoMinInterval) to keep automatic mode from becoming near-live tracking (spec v2 §16, §76).
---@return number seconds, boolean whether the server's minimum overrode the player's choice
function Pulse.autoInterval(playerSeconds, serverMinimum)
    if serverMinimum > playerSeconds then
        return serverMinimum, true
    end
    return playerSeconds, false
end

return Pulse
