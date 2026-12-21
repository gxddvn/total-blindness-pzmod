---Total Blindness test kit: the director (docs/release-media.md, "Director: trailer scenes"). Each scene plays one
---trailer clip by itself, so the owner only records the screen: it takes the character to the place saved for the
---scene, dresses them, raises Echolocation to 10, hides the interface and plays its steps (clicks, zombies, a walk
---along a recorded route, a fight, reading), then puts everything back and removes the zombies it made.
---Right-click the world › "Total Blindness trailer". A movement key (WASD) stops a running scene.
---The pure part (route points, the fight's choices, the step runner) is TotalBlindnessDirectorLogic.lua, tested in
---tests/lua/test_director.lua. The game calls below follow vanilla code (B42.23.0, installed 2026-12-14):
--- * teleportTo(x, y, z) as the debug teleports (DebugContextMenu, ISFastTeleportMove);
--- * walking: ISPathFindAction:pathToLocationF in the timed-action queue, as "Walk to" does. Running and sprinting
---   are set from the keyboard every frame [bytecode: IsoPlayer.updateInternal2], so a scene walks or sneaks;
---   sneaking changes only on the crouch key [bytecode: IsoPlayer.updateSneakKey], so setSneaking holds;
--- * a swing: DoAttack(0), as vanilla's Hook.Attack handler does for melee (ISReloadWeaponAction.attackHook)
---   [bytecode: DoAttack -> pressedAttack -> CombatManager.pressedAttack, which needs isWeaponReady, not aiming];
--- * a stomp: setDoShove(true), then DoAttack(0), as the shove key does [bytecode: updateInternal2 sets doShove,
---   CombatManager.pressedAttack reads it];
--- * clothes: setWornItem(item:getBodyLocation(), item), as vanilla's trailer scenarios (Trailer3Scenario_Building);
--- * zombies removed as vanilla's "Remove all zombies" (DebugContextMenu.OnRemoveAllZombies);
--- * a zombie sent to the character: IsoZombie.pathToCharacter, as the engine's own chase;
--- * reading: ISReadABook queued as vanilla's "Read" does (ISInventoryPaneContextMenu.readItem).
---The debug cheat "Invisible" hides the character from the zombies (they stand where they appear and make no noise
---the mod could hear), so a scene switches it off and puts it back (the first Windows shoot, 2026-12-21).
local TestKit = require("TotalBlindnessTestKit")
local Logic = require("TotalBlindnessDirectorLogic")

local Director = {}

local TAG = "[TotalBlindnessDirector] "
local KEY = "TotalBlindnessDirector" -- player modData: { scenes = { [id] = place or route }, tempo = "walk" | "sneak" }

local SCENE_LEVEL = 10      -- Echolocation in every scene: the widest wave (16 tiles by default)
local LOAD_MIN = 300        -- ms before the first step: the context menu is closed by then
local LOAD_MAX = 8000       -- ms to wait for the world around a far place to load
local WALK_MAX = 120000     -- ms: a route that takes longer stops there
local FIGHT_RANGE = 20      -- tiles: the scene's own zombies farther than this are left alone
local CLEAN_RANGE = 20      -- tiles: "Remove the zombies and bodies near me"

Director.OUTFIT = { "Base.Trousers_Denim", "Base.Jacket_Black", "Base.Shoes_Black" } -- the look of concept D11
Director.WEAPON = "Base.BaseballBat"
Director.BOOK = "TotalBlindness.BrailleBookCarpentry1"
Director.MAP = "Base.MuldraughMap"

-- The trailer's clips (docs/release-media.md, "Trailer"). needs: "place" (saved, or where the character stands) or
-- "route" (recorded by walking it). target: zombies go to the square clicked when the place was saved (or when the
-- scene was started without one), else Logic.AHEAD tiles in front. Every scene first waits for the world to load
-- and hides the interface (keepUI keeps it).
Director.SCENES = {
    { id = "t1-first-click", label = "T1 First click: black, one click, the fade", needs = "place",
      steps = { { kind = "wait", ms = 2000 }, { kind = "click" }, { kind = "wait", ms = 5000 } } },
    { id = "t2-house", label = "T2 House: walks your route, a click every 2.5 s", needs = "route",
      steps = { { kind = "wait", ms = 1500 }, { kind = "click" }, { kind = "walk", clickEvery = 2500 },
          { kind = "click" }, { kind = "wait", ms = 3000 } } },
    { id = "t3-street", label = "T3 Street: walks your route out of the door, a click every 2 s", needs = "route",
      steps = { { kind = "wait", ms = 1500 }, { kind = "click" }, { kind = "walk", clickEvery = 2000 },
          { kind = "click" }, { kind = "wait", ms = 3000 } } },
    { id = "t4-zombies", label = "T4 Zombies: 4 at the target, three clicks 3 s apart", needs = "place", target = true,
      steps = { { kind = "wait", ms = 1500 }, { kind = "zombies", count = 4 }, { kind = "wait", ms = 1500 },
          { kind = "click" }, { kind = "wait", ms = 3000 }, { kind = "click" }, { kind = "wait", ms = 3000 },
          { kind = "click" }, { kind = "wait", ms = 2500 } } },
    -- the zombies walk up: one standing still is heard 2 % of polls (Config.hearing.chanceIdle), one coming 35 %
    { id = "t5-hearing", label = "T5 Hearing: 3 zombies at the target (behind a wall) walk up, no click, 10 s",
      needs = "place", target = true,
      steps = { { kind = "wait", ms = 1500 }, { kind = "zombies", count = 3, come = true },
          { kind = "wait", ms = 10000 } } },
    { id = "t6-fight", label = "T6 Fight: 2 zombies at the target, walks up with a bat and beats them",
      needs = "place", target = true, weapon = true,
      steps = { { kind = "wait", ms = 1500 }, { kind = "zombies", count = 2 }, { kind = "wait", ms = 1000 },
          { kind = "click" }, { kind = "fight", timeout = 30000, clickEvery = 2000 }, { kind = "wait", ms = 2500 } } },
    { id = "t7-living", label = "T7 Living blind: reads braille, then tries a paper map (interface on)",
      needs = "place", keepUI = true,
      steps = { { kind = "wait", ms = 1000 }, { kind = "read" }, { kind = "wait", ms = 5000 },
          { kind = "stopActions" }, { kind = "map" }, { kind = "wait", ms = 3500 } } },
}

local scene = nil      -- the scene playing: { spec, player, runner, restore, spawned, at, target, route, ... }
local recording = nil  -- the route being recorded: { player, spec, route, fx, fy }

local function say(player, text)
    print(TAG .. text)
    if player ~= nil and HaloTextHelper ~= nil then
        HaloTextHelper.addText(player, text)
    end
end

-- Runs one restoring call; a failure is logged and the others still run.
local function try(label, fn)
    local ok, err = pcall(fn)
    if not ok then
        print(TAG .. label .. " failed: " .. tostring(err))
    end
end

local function data(player)
    local modData = player:getModData()
    modData[KEY] = modData[KEY] or {}
    local d = modData[KEY]
    d.scenes = d.scenes or {}
    return d
end

local function savedFor(player, id)
    return data(player).scenes[id]
end

local function floorOf(character)
    return math.floor(character:getZ())
end

local function facing(player)
    local v = player:getForwardDirection()
    return v:getX(), v:getY()
end

local function faceAlong(player, fx, fy)
    if fx ~= nil and fy ~= nil then
        player:faceLocationF(player:getX() + fx * 2, player:getY() + fy * 2)
    end
end

-- The item of this full type in the main inventory (not in bags), or nil.
local function findItem(inventory, fullType)
    local items = inventory:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if item:getFullType() == fullType then
            return item
        end
    end
    return nil
end

local function wearing(player, fullType)
    local worn = player:getWornItems()
    for i = 0, worn:size() - 1 do
        local item = worn:get(i):getItem()
        if item ~= nil and item:getFullType() == fullType then
            return true
        end
    end
    return false
end

---Puts on the trailer's clothes (Director.OUTFIT); what is worn already stays. Returns how many were put on.
local function dress(player)
    local inventory = player:getInventory()
    local count = 0
    for _, fullType in ipairs(Director.OUTFIT) do
        if not wearing(player, fullType) then
            local item = findItem(inventory, fullType) or inventory:AddItem(fullType)
            if item ~= nil and item:getBodyLocation() ~= nil then
                player:setWornItem(item:getBodyLocation(), item)
                count = count + 1
            else
                print(TAG .. "could not put on " .. fullType)
            end
        end
    end
    if count > 0 then
        try("OnClothingUpdated", function() triggerEvent("OnClothingUpdated", player) end)
    end
    return count
end

local function hold(player, fullType)
    local inventory = player:getInventory()
    local item = findItem(inventory, fullType) or inventory:AddItem(fullType)
    if item == nil then
        print(TAG .. "no " .. fullType)
        return
    end
    player:setPrimaryHandItem(item)
    if item:isTwoHandWeapon() then
        player:setSecondaryHandItem(item)
    end
end

local function controller()
    return TestKit.modModule("EcholocationController")
end

local function click(player)
    local Controller = controller()
    if Controller ~= nil then
        Controller.pulse(player, false)
    else
        print(TAG .. "the mod's EcholocationController is missing, no click")
    end
end

local function stopWalking(player)
    ISTimedActionQueue.clear(player)
end

-- The weapon's reach in tiles, centre to centre; 1.2 without a weapon or when the game cannot tell.
local function reach(player)
    local weapon = player:getPrimaryHandItem()
    if weapon ~= nil and instanceof(weapon, "HandWeapon") then
        local ok, range = pcall(function() return weapon:getMaxRange(player) end)
        if ok and type(range) == "number" and range > 0 then
            return range + 0.2
        end
    end
    return 1.2
end

local function isDown(zombie)
    return zombie:isOnFloor() or zombie:isKnockedDown() or zombie:isCrawling()
end

-- A free square for a zombie: the spot itself, else the target.
local function zombieSquare(x, y, z, target)
    local cell = getCell()
    local square = cell:getGridSquare(x, y, z)
    if square ~= nil and square:isFree(false) then
        return square
    end
    return cell:getGridSquare(target.x, target.y, target.z)
end

local function removeZombie(zombie)
    zombie:removeFromWorld()
    zombie:removeFromSquare()
end

-- Clears the dead bodies on a square (vanilla ISBuryCorpse: square:removeCorpse(body, false)). Returns how many.
local function removeBodiesAt(x, y, z)
    local square = getCell():getGridSquare(math.floor(x), math.floor(y), z)
    if square == nil then
        return 0
    end
    local list = square:getDeadBodys()
    local count = list:size()
    for i = count - 1, 0, -1 do
        square:removeCorpse(list:get(i), false)
    end
    return count
end

-- Steps ----------------------------------------------------------------------------------------------------------
-- handlers[kind] = { start(step, s), update(step, s, ms) -> done }. Step tables are shared by every play of a scene,
-- so what a step remembers goes into the scene s.

local HANDLERS = {}

-- Added before every scene: waits until the world around the place has loaded, then turns the character.
HANDLERS.load = {
    update = function(_, s, ms)
        local cell = getCell()
        local ready = s.player:getCurrentSquare() ~= nil
            and (s.target == nil or cell:getGridSquare(s.target.x, s.target.y, s.target.z) ~= nil)
        if not (ready and ms >= LOAD_MIN or ms >= LOAD_MAX) then
            return false
        end
        if s.target ~= nil then
            s.player:faceLocationF(s.target.x + 0.5, s.target.y + 0.5)
        else
            faceAlong(s.player, s.fx, s.fy)
        end
        return true
    end,
}

HANDLERS.hide = {
    start = function(_, s)
        if not s.spec.keepUI then
            ISUIHandler.setVisibleAllUI(false)
            s.restore.hidden = true
        end
    end,
}

HANDLERS.click = {
    start = function(_, s) click(s.player) end,
}

HANDLERS.zombies = {
    start = function(step, s)
        local made = 0
        for _, spot in ipairs(Logic.spread(s.target.x, s.target.y, step.count)) do
            local square = zombieSquare(spot.x, spot.y, s.target.z, s.target)
            local list = square ~= nil and TestKit.addZombie(square, false, false) or nil
            if list ~= nil then
                for i = 0, list:size() - 1 do
                    table.insert(s.spawned, list:get(i))
                    made = made + 1
                end
            end
        end
        print(TAG .. made .. " zombie(s) at " .. s.target.x .. "," .. s.target.y .. "," .. s.target.z)
        -- step.come: sent to the character at once, so a zombie that cannot see them (behind a wall) still comes and
        -- is heard on the way
        if step.come then
            for _, zombie in ipairs(s.spawned) do
                try("zombie walks up", function() zombie:pathToCharacter(s.player) end)
            end
        end
    end,
}

HANDLERS.walk = {
    start = function(_, s)
        s.walk = { lastClick = 0 }
        if data(s.player).tempo == "sneak" then
            s.player:setSneaking(true)
        end
        stopWalking(s.player)
        for i = 2, #s.route do
            local point = s.route[i]
            local action = ISPathFindAction:pathToLocationF(s.player, point.x, point.y, point.z)
            ISTimedActionQueue.add(action)
            s.walk.last = action
        end
    end,
    update = function(step, s, ms)
        if ms - s.walk.lastClick >= (step.clickEvery or 2500) then
            s.walk.lastClick = ms
            click(s.player)
        end
        -- a path that fails stops the whole queue, so the last action leaving it means the walk is over either way
        local walking = ISTimedActionQueue.hasAction(s.walk.last)
        if not walking and ms >= 500 or ms >= WALK_MAX then
            if walking then
                stopWalking(s.player)
            end
            local p = s.player
            print(TAG .. "walk over at " .. math.floor(p:getX()) .. "," .. math.floor(p:getY()) .. " after "
                .. math.floor(ms) .. " ms")
            return true
        end
        return false
    end,
}

HANDLERS.fight = {
    start = function(_, s)
        s.fight = { sinceSwing = 1000000, sincePath = 1000000, sinceClick = 0, swings = 0, stomps = 0, ignored = 0 }
        stopWalking(s.player)
    end,
    update = function(step, s, ms)
        local f, player = s.fight, s.player
        f.sinceSwing = f.sinceSwing + s.dt
        f.sincePath = f.sincePath + s.dt
        f.sinceClick = f.sinceClick + s.dt
        local targets = {}
        for i, zombie in ipairs(s.spawned) do
            targets[i] = { x = zombie:getX(), y = zombie:getY(), z = floorOf(zombie), dead = zombie:isDead() }
        end
        local index, dist = Logic.nearest(targets, player:getX(), player:getY(), floorOf(player), FIGHT_RANGE)
        if index == nil or ms >= (step.timeout or 30000) then
            stopWalking(player)
            print(TAG .. "fight over after " .. math.floor(ms) .. " ms: " .. f.swings .. " swings, " .. f.stomps
                .. " stomps, " .. f.ignored .. " ignored" .. (index ~= nil and ", time ran out" or ""))
            return true
        end
        local zombie, target = s.spawned[index], targets[index]
        local busy = player:isAttackStarted() or player:isPerformingAttackAnimation()
        local move = Logic.fightMove({ dist = dist, reach = reach(player), down = isDown(zombie), busy = busy,
            sinceSwing = f.sinceSwing })
        if move == "approach" then
            -- a click now and then while walking up, so the zombies show in the dark (step.clickEvery)
            if step.clickEvery ~= nil and f.sinceClick >= step.clickEvery then
                f.sinceClick = 0
                click(player)
            end
            -- a new path when the zombie moved off its goal or the last one ended; no more than twice a second, so a
            -- zombie out of reach does not get a path every tick
            local pathEnded = not ISTimedActionQueue.hasAction(f.action)
            if f.sincePath >= 500 and (pathEnded or Logic.needsPath(f.goal, target.x, target.y)) then
                stopWalking(player)
                f.action = ISPathFindAction:pathToLocationF(player, target.x, target.y, target.z)
                ISTimedActionQueue.add(f.action)
                f.goal = { x = target.x, y = target.y }
                f.sincePath = 0
            end
            return false
        end
        if f.action ~= nil and ISTimedActionQueue.hasAction(f.action) then
            stopWalking(player)
        end
        f.action, f.goal = nil, nil
        player:faceThisObject(zombie)
        if move == "swing" or move == "stomp" then
            player:setDoShove(move == "stomp")
            player:DoAttack(0)
            f.sinceSwing = 0
            -- CombatManager.pressedAttack marks a swing it starts at once (setAttackStarted), so this tells a real one
            -- from a call the game ignored
            if not player:isAttackStarted() then
                f.ignored = f.ignored + 1
                if f.ignored == 3 and f.swings + f.stomps == 0 then
                    print(TAG .. "WARNING: 3 swings asked for, none started (DoAttack ignored: weapon not ready?)")
                end
            elseif move == "stomp" then
                f.stomps = f.stomps + 1
            else
                f.swings = f.swings + 1
            end
        end
        return false
    end,
}

-- The book did not open in the first Windows shoot (2026-12-21) and nothing said why, so the step queues the action
-- itself, logs what decides it (ISReadABook:isValid, the light, the pages) and after a second says whether the
-- character is reading. It takes that second of the scene's reading time.
local READ_CHECK = 1000 -- ms

HANDLERS.read = {
    start = function(_, s)
        local player = s.player
        local inventory = player:getInventory()
        local book = findItem(inventory, Director.BOOK) or inventory:AddItem(Director.BOOK)
        if book == nil then
            say(player, "no " .. Director.BOOK)
            return
        end
        local action = ISReadABook:new(player, book)
        s.reading = action
        local ok, valid = pcall(function() return action:isValid() end)
        print(TAG .. "read " .. Director.BOOK .. ": valid " .. tostring(ok and valid or ("error " .. tostring(valid)))
            .. ", too dark " .. tostring(player:tooDarkToRead()) .. ", pages " .. book:getAlreadyReadPages() .. "/"
            .. book:getNumberOfPages() .. ", " .. math.floor(action.maxTime or 0) .. " ticks")
        ISTimedActionQueue.add(action)
    end,
    update = function(_, s, ms)
        if ms < READ_CHECK then
            return false
        end
        if s.reading ~= nil then
            local queued = ISTimedActionQueue.hasAction(s.reading)
            local reading = s.player:isReading()
            print(TAG .. "read after " .. READ_CHECK .. " ms: queued " .. tostring(queued) .. ", reading "
                .. tostring(reading))
            if not reading then
                say(s.player, "the book did not open (see console.txt)")
            end
        end
        return true
    end,
}

HANDLERS.stopActions = {
    start = function(_, s) stopWalking(s.player) end,
}

HANDLERS.map = {
    start = function(_, s)
        local inventory = s.player:getInventory()
        local map = findItem(inventory, Director.MAP) or inventory:AddItem(Director.MAP)
        if map ~= nil then
            ISInventoryPaneContextMenu.onCheckMap(map, s.player:getPlayerNum())
        end
    end,
}

-- A scene ----------------------------------------------------------------------------------------------------------

local function finish(reason)
    local s = scene
    if s == nil then
        return
    end
    scene = nil
    local player, r = s.player, s.restore
    -- the interface first: whatever else fails, the owner gets the game back
    if r.hidden then
        try("interface", function() ISUIHandler.setVisibleAllUI(true) end)
    end
    try("actions", function() stopWalking(player) end)
    try("level", function()
        if r.level ~= nil and r.level ~= SCENE_LEVEL then
            TestKit.setPerkLevel(player, r.level)
        end
    end)
    try("overlay", function()
        if r.config ~= nil then
            r.config.debugOverlay = r.overlay
        end
    end)
    try("automatic", function()
        local Controller = controller()
        if Controller ~= nil and r.auto ~= nil then
            Controller.setAutomatic(player:getPlayerNum(), r.auto)
        end
    end)
    -- only what begin saved: a scene that failed to start part way has nil for the rest
    if r.god ~= nil then
        try("god mode", function() player:setGodMod(r.god) end)
    end
    if r.dontAttack ~= nil then
        try("zombies attack", function() player:setZombiesDontAttack(r.dontAttack) end)
    end
    if r.invisible then
        try("invisible", function() player:setInvisible(true) end)
    end
    if r.sneaking ~= nil then
        try("sneaking", function() player:setSneaking(r.sneaking) end)
    end
    try("shove", function() player:setDoShove(false) end)
    if s.spec.weapon and r.hands then
        try("hands", function()
            player:setPrimaryHandItem(r.primary)
            player:setSecondaryHandItem(r.secondary)
        end)
    end
    local removed, bodies = 0, 0
    for _, zombie in ipairs(s.spawned) do
        try("zombie", function()
            if zombie:isDead() then
                -- its body lies where it fell (an IsoDeadBody of its own, not the zombie)
                bodies = bodies + removeBodiesAt(zombie:getX(), zombie:getY(), floorOf(zombie))
            else
                removeZombie(zombie)
                removed = removed + 1
            end
        end)
    end
    local seconds = s.runner ~= nil and math.floor(s.runner.totalMs / 100) / 10 or 0
    say(player, s.spec.id .. ": " .. reason .. " after " .. seconds .. " s"
        .. (removed > 0 and (", " .. removed .. " zombie(s) removed") or "")
        .. (bodies > 0 and (", " .. bodies .. " bod" .. (bodies == 1 and "y" or "ies") .. " cleared") or ""))
end

local function begin(s)
    local player, r = s.player, s.restore
    local index = player:getPlayerNum()
    r.level = TestKit.setPerkLevel(player, SCENE_LEVEL)
    local Controller, Config = controller(), TestKit.modModule("Config")
    if Controller ~= nil then
        r.auto = Controller.isAutomatic(index)
        Controller.setAutomatic(index, false)
    end
    if Config ~= nil then
        r.config, r.overlay = Config, Config.debugOverlay
        Config.debugOverlay = false
    end
    r.invisible = player:isInvisible()
    if r.invisible then
        player:setInvisible(false) -- the zombies must see the character to come (see the header)
        print(TAG .. "Invisible switched off for the scene")
    end
    r.sneaking = player:isSneaking()
    r.primary, r.secondary = player:getPrimaryHandItem(), player:getSecondaryHandItem()
    r.hands = true
    -- an interface scene (t7) has no zombies, and god mode would show its badge on screen
    if not s.spec.keepUI then
        r.god = player:isGodMod()
        r.dontAttack = player:isZombiesDontAttack()
        player:setGodMod(true)
        player:setZombiesDontAttack(true) -- they come and stand close; a hit reaction would stop the swing
    end
    stopWalking(player)
    dress(player)
    if s.spec.weapon then
        hold(player, Director.WEAPON)
    end
    if s.at ~= nil and (math.abs(player:getX() - s.at.x) > 1 or math.abs(player:getY() - s.at.y) > 1
        or floorOf(player) ~= s.at.z) then
        player:teleportTo(s.at.x, s.at.y, s.at.z)
    end
    local steps = { { kind = "load" }, { kind = "hide" } }
    for _, step in ipairs(s.spec.steps) do
        steps[#steps + 1] = step
    end
    s.last = getTimestampMs()
    s.dt = 0
    s.runner = Logic.runner(steps, HANDLERS, s)
    print(TAG .. "scene " .. s.spec.id .. (s.at and (" at " .. s.at.x .. "," .. s.at.y .. "," .. s.at.z) or " here")
        .. (s.target and (", target " .. s.target.x .. "," .. s.target.y .. "," .. s.target.z) or ""))
end

---Plays a scene: at its saved place or route, or where the character stands (the clicked square as its target).
function Director.play(player, square, spec)
    if scene ~= nil then
        say(player, "a scene is already playing: " .. scene.spec.id)
        return
    end
    if recording ~= nil then
        say(player, "stop the route recording first")
        return
    end
    if TestKit.photosRunning() then
        say(player, "photos still running")
        return
    end
    local saved = savedFor(player, spec.id)
    local s = { spec = spec, player = player, spawned = {}, restore = {} }
    if spec.needs == "route" then
        if saved == nil or saved.route == nil or #saved.route < 2 then
            say(player, spec.id .. ": record its route first")
            return
        end
        local first, second = saved.route[1], saved.route[2]
        s.route = saved.route
        s.at = { x = first.x, y = first.y, z = first.z }
        s.fx, s.fy = Logic.direction(first.x, first.y, second.x, second.y)
        if s.fx == nil then
            s.fx, s.fy = saved.fx, saved.fy
        end
    elseif saved ~= nil and saved.x ~= nil then
        s.at = { x = saved.x, y = saved.y, z = saved.z }
        s.fx, s.fy = saved.fx, saved.fy
        if saved.tx ~= nil then
            s.target = { x = saved.tx, y = saved.ty, z = saved.tz }
        end
    else
        s.fx, s.fy = facing(player)
        if spec.target and square ~= nil and (square:getX() ~= math.floor(player:getX())
            or square:getY() ~= math.floor(player:getY())) then
            s.target = { x = square:getX(), y = square:getY(), z = square:getZ() }
        end
    end
    if spec.target and s.target == nil then
        local from = s.at or { x = player:getX(), y = player:getY(), z = floorOf(player) }
        local tx, ty = Logic.ahead(from.x, from.y, s.fx or 0, s.fy or 1, Logic.AHEAD)
        s.target = { x = tx, y = ty, z = from.z }
    end
    -- the scene counts as playing before begin changes anything, so a failure part way still gets finish's restore
    -- (finish restores only what begin saved; onTick waits for the runner, the last thing begin makes)
    scene = s
    local ok, err = pcall(begin, s)
    if not ok then
        print(TAG .. "scene " .. spec.id .. " failed to start: " .. tostring(err))
        finish("failed to start (see console.txt)")
    end
end

---Saves where the character stands and faces as the scene's place; a scene with a target keeps the clicked square.
function Director.savePlace(player, square, spec)
    local fx, fy = facing(player)
    local place = { x = player:getX(), y = player:getY(), z = floorOf(player), fx = fx, fy = fy }
    local text = spec.id .. ": place saved"
    if spec.target then
        if square ~= nil and (square:getX() ~= math.floor(player:getX())
            or square:getY() ~= math.floor(player:getY())) then
            place.tx, place.ty, place.tz = square:getX(), square:getY(), square:getZ()
            text = text .. ", zombies where you clicked"
        else
            text = text .. ", zombies " .. Logic.AHEAD .. " tiles ahead (right-click a square to choose)"
        end
    end
    data(player).scenes[spec.id] = place
    say(player, text)
end

function Director.forget(player, spec)
    data(player).scenes[spec.id] = nil
    say(player, spec.id .. ": forgotten")
end

---Teleports to the scene's place (the route's start) without playing it.
function Director.goTo(player, spec)
    local saved = savedFor(player, spec.id)
    local at = saved and (saved.route and saved.route[1] or saved.x and saved) or nil
    if at == nil then
        say(player, spec.id .. ": nothing saved")
        return
    end
    player:teleportTo(at.x, at.y, at.z)
    say(player, spec.id .. ": here")
end

function Director.startRoute(player, spec)
    if scene ~= nil or recording ~= nil then
        say(player, "a scene or a route recording is running")
        return
    end
    local fx, fy = facing(player)
    recording = { player = player, spec = spec, route = {}, fx = fx, fy = fy }
    Logic.routeAdd(recording.route, player:getX(), player:getY(), floorOf(player))
    say(player, spec.id .. ": recording; walk the route, then Stop the route")
end

function Director.stopRoute(player)
    local r = recording
    if r == nil then
        return
    end
    recording = nil
    Logic.routeAdd(r.route, r.player:getX(), r.player:getY(), floorOf(r.player), true)
    if #r.route < 2 then
        say(player, r.spec.id .. ": the route is too short, not saved")
        return
    end
    data(r.player).scenes[r.spec.id] = { route = r.route, fx = r.fx, fy = r.fy }
    say(player, r.spec.id .. ": route saved, " .. #r.route .. " points")
end

function Director.setTempo(player, tempo)
    data(player).tempo = tempo
    say(player, "routes: " .. tempo)
end

function Director.dressNow(player)
    local count = dress(player)
    say(player, count > 0 and ("put on " .. count .. " item(s)") or "already dressed for the trailer")
end

---Removes the living zombies within CLEAN_RANGE tiles and the dead bodies on the character's floor there, for a
---retake.
function Director.removeZombiesNear(player)
    local objects = getCell():getObjectListForLua()
    local removed = 0
    for i = objects:size(), 1, -1 do
        local object = objects:get(i - 1)
        if instanceof(object, "IsoZombie") and not object:isDead()
            and Logic.distance(player:getX(), player:getY(), object:getX(), object:getY()) <= CLEAN_RANGE then
            removeZombie(object)
            removed = removed + 1
        end
    end
    local px, py, z = math.floor(player:getX()), math.floor(player:getY()), floorOf(player)
    local bodies = 0
    for x = px - CLEAN_RANGE, px + CLEAN_RANGE do
        for y = py - CLEAN_RANGE, py + CLEAN_RANGE do
            bodies = bodies + removeBodiesAt(x, y, z)
        end
    end
    say(player, removed .. " zombie(s) removed, " .. bodies .. " bod" .. (bodies == 1 and "y" or "ies") .. " cleared")
end

function Director.stop()
    finish("stopped")
end

TestKit.sceneRunning = function() return scene ~= nil end

-- Events -----------------------------------------------------------------------------------------------------------

local function onTick()
    if recording ~= nil then
        local p = recording.player
        if p:isDead() then
            recording = nil
        else
            Logic.routeAdd(recording.route, p:getX(), p:getY(), floorOf(p))
        end
    end
    local s = scene
    if s == nil or s.runner == nil then
        return
    end
    local now = getTimestampMs()
    local dt = now - s.last
    s.last = now
    if isGamePaused() then
        dt = 0
    end
    s.dt = dt
    if s.player:isDead() then
        finish("stopped: the character died")
        return
    end
    if dt > 0 and s.player:pressedMovement(false) then
        finish("stopped: you moved")
        return
    end
    local ok, over = pcall(function() return s.runner:tick(dt) end)
    if not ok then
        print(TAG .. "scene step failed: " .. tostring(over))
        finish("failed (see console.txt)")
    elseif over then
        finish("done")
    end
end

local function subMenu(context, title)
    local option = context:addOption(title, nil, nil)
    local menu = ISContextMenu:getNew(context)
    context:addSubMenu(option, menu)
    return menu
end

local function clickedSquare(player, worldobjects)
    local object = worldobjects and worldobjects[1]
    return object ~= nil and object:getSquare() or player:getCurrentSquare()
end

local function status(spec, saved)
    if saved == nil then
        return spec.needs == "route" and "  (no route yet)" or "  (plays here)"
    end
    if saved.route ~= nil then
        return "  (route: " .. #saved.route .. " points)"
    end
    return "  (place saved)"
end

local function onFillWorldObjectContextMenu(playerNum, context, worldobjects, test)
    if test then
        return
    end
    local player = getSpecificPlayer(playerNum)
    if player == nil or player:isDead() then
        return
    end
    local square = clickedSquare(player, worldobjects)
    local menu = subMenu(context, "Total Blindness trailer")
    if scene ~= nil then
        menu:addOption("Stop the scene (" .. scene.spec.id .. ")", nil, Director.stop)
    end
    if recording ~= nil then
        menu:addOption("Stop the route for " .. recording.spec.id .. " (" .. #recording.route .. " points so far)",
            player, Director.stopRoute)
    end
    for _, spec in ipairs(Director.SCENES) do
        local saved = savedFor(player, spec.id)
        local sub = subMenu(menu, spec.label .. status(spec, saved))
        sub:addOption("Play", player, Director.play, square, spec)
        if spec.needs == "route" then
            sub:addOption("Record the route from here: walk it, then Stop the route", player, Director.startRoute, spec)
        elseif spec.target then
            sub:addOption("Save the place: you here, the zombies where you right-clicked", player, Director.savePlace,
                square, spec)
        else
            sub:addOption("Save the place: here, facing as now", player, Director.savePlace, square, spec)
        end
        if saved ~= nil then
            sub:addOption("Teleport to its place", player, Director.goTo, spec)
            sub:addOption("Forget its place", player, Director.forget, spec)
        end
    end
    local tempo = data(player).tempo or "walk"
    local other = tempo == "walk" and "sneak" or "walk"
    menu:addOption("Routes: " .. tempo .. " (switch to " .. other .. ")", player, Director.setTempo, other)
    menu:addOption("Dress for the trailer (jeans, black jacket, shoes)", player, Director.dressNow)
    menu:addOption("Remove the zombies and bodies near me (" .. CLEAN_RANGE .. " tiles)", player,
        Director.removeZombiesNear)
end

Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)
Events.OnTick.Add(onTick)
print(TAG .. "loaded")

return Director
