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

---Pure: what the picture shows while a new pulse sweeps through the previous one (spec v2 §16, §66: a
---sequence of scans, like a beacon; a new ping never blanks the picture). Inside the new front the new
---snapshot shows; beyond it, the previous snapshot stays as long as it is still visible.
---@param current table|nil the latest snapshot { time, radius }
---@param previous table|nil the one before it
---@param out table|nil filled and returned instead of a new table (the renderer reuses one per player)
---@return table view: front, visibility and ring for the picture as a whole, plus the parts:
---  currentFront, currentVisibility, previousFront, previousVisibility
function Pulse.sweep(current, previous, now, waveSpeed, holdMs, fadeMs, ringFadeFrom, out)
    local view = out or {}
    view.front, view.visibility, view.ring = 0, 0, 0
    view.currentFront, view.currentVisibility, view.previousFront, view.previousVisibility = 0, 0, 0, 0
    local currentRing, previousRing = 0, 0
    if current ~= nil then
        view.currentFront, view.currentVisibility, currentRing = Pulse.timeline(current, now, waveSpeed, holdMs,
            fadeMs, ringFadeFrom)
    end
    if previous ~= nil then
        view.previousFront, view.previousVisibility, previousRing = Pulse.timeline(previous, now, waveSpeed,
            holdMs, fadeMs, ringFadeFrom)
    end
    if view.previousVisibility <= 0 then
        view.previousFront = 0
    end
    view.visibility = math.max(view.currentVisibility, view.previousVisibility)
    if view.currentFront >= view.previousFront then
        view.front, view.ring = view.currentFront, currentRing
    else
        -- The picture's edge is still the previous pulse's: its ring, if any is left, is the one drawn there.
        view.front, view.ring = view.previousFront, previousRing
    end
    return view
end

return Pulse
