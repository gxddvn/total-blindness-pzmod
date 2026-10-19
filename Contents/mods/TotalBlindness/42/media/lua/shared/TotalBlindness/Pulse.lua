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

---Pure: what shows of each pulse a player still sees (spec v2 §16, §66: a sequence of scans, like a beacon; a new ping
---never blanks the picture; design D9: a sound the player makes sends a pulse of its own, often a small one beside a
---larger picture). Pulses are newest first. Each shows inside its own front; where a newer pulse's front has come, the
---newer one shows instead, measured from where each was sent. An older picture is held as bright as it was when the
---pulse after it began (it neither flashes back to full nor fades out from under a sweep) and is never brighter than
---that newer picture, so they fade out together. It is gone once a newer front has covered all of it (to within
---`slack` tiles), even if the player moved.
---@param pulses table snapshots { time, radius, x, y, supersededAt }, newest first. supersededAt is when the pulse after
---  it began: kept on the snapshot, so its held brightness stays when a pulse between them goes.
---@param views table|nil filled and returned instead of a new table (the renderer reuses one per player)
---@return table views: views[i] = { front, visibility, ring, gone } for pulses[i]
function Pulse.layers(pulses, now, waveSpeed, holdMs, fadeMs, ringFadeFrom, slack, views)
    views = views or {}
    for i = 1, #pulses do
        local pulse = pulses[i]
        local view = views[i]
        if view == nil then
            view = {}
            views[i] = view
        end
        local front, visibility, ring = Pulse.timeline(pulse, now, waveSpeed, holdMs, fadeMs, ringFadeFrom)
        view.front, view.ring, view.gone = front, ring, false
        if i > 1 then
            local _, held = Pulse.timeline(pulse, pulse.supersededAt or pulses[i - 1].time, waveSpeed, holdMs, fadeMs,
                ringFadeFrom)
            visibility = math.min(held, views[i - 1].visibility)
            for j = 1, i - 1 do
                local newer = pulses[j]
                local dx, dy = (pulse.x or newer.x) - newer.x, (pulse.y or newer.y) - newer.y
                if views[j].front + (slack or 0) >= front + math.sqrt(dx * dx + dy * dy) then
                    view.gone = true -- a newer front has covered all of it
                    break
                end
            end
        end
        view.visibility = visibility
        if visibility <= 0 then
            view.gone = true
        end
    end
    return views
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
