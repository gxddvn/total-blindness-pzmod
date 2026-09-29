---Timing of one echolocation pulse (spec v2 §7–8). Pure Lua: no game calls.
local Pulse = {}

---Where a pulse is at time `now`: the front grows at waveSpeed tiles per second up to the snapshot's
---radius, the picture stays for holdMs after that, then fades out over fadeMs.
---@param snapshot table { time, radius }
---@return number front (tiles), number visibility (0..1)
function Pulse.timeline(snapshot, now, waveSpeed, holdMs, fadeMs)
    local t = now - snapshot.time
    if t < 0 then
        return 0, 0
    end
    local growMs = snapshot.radius / waveSpeed * 1000
    local front = snapshot.radius * math.min(1, t / growMs)
    local visibility = 1
    if t > growMs + holdMs then
        visibility = math.max(0, 1 - (t - growMs - holdMs) / fadeMs)
    end
    return front, visibility
end

return Pulse
