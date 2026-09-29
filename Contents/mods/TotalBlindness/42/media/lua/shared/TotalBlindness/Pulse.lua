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

---When a pulse's picture is complete: the front has stopped and the hold is over. An automatic pulse
---waits for this, so it never cuts the previous picture short.
---@return number ms after the pulse started
function Pulse.settleMs(radius, waveSpeed, holdMs)
    return Pulse.growMs(radius, waveSpeed) + holdMs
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

return Pulse
