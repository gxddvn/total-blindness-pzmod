---Shows the blind player's own body over the darkness (design D4: your own body is the only thing you see; D9-D11). It
---is the player's own look, as everyone sees them in the game (their body, skin, hair, beard and clothes), from the
---game's own models in black and white with a white outline (PlayerLook, LookSprites), standing where the character
---stands and facing as they face; walking, running and sneaking (crouched, low by a wall, running crouched) go through
---the game's own animations frame by frame with the distance the character covers, so the feet never slide; it stands
---when they stop (or push against a wall), sits on a chair or in a car, and on the ground; it swings what it holds
---when the player strikes, or shoves with empty hands (design D14), and at a zombie lying at the feet it stomps or
---strikes down at the floor (design D17). Until the look's textures
---have loaded, or when it cannot be read, it is the default person (FigureSprites), and without frames the echo's
---white silhouette with swinging limbs. Nothing of the live world shows: the world, the character in it, is black
---(ScanShader).
---Drawn after everything perceived (WorldLayer), then what stands in front of the character near them (a table, a
---low wall) is drawn again over it, inside its rectangle: remembered structure first, then the pulses
---(MemoryRenderer, EcholocationRenderer.redrawInFront). Sitting, the character is taken half a tile nearer the camera,
---so the chair under them stays under them. In a car, the car goes with them (design D15): it is drawn where it is now
---under their figure, as a fresh echo of it, with whoever sits with them, and pulses leave them out.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Darkness = require("TotalBlindness/Darkness")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoSolids = require("TotalBlindness/EchoSolids")
local EchoPainter = require("TotalBlindness/EchoPainter")
local VehicleShape = require("TotalBlindness/VehicleShape")
local FigureSprites = require("TotalBlindness/FigureSprites")
local LookSprites = require("TotalBlindness/LookSprites")
local PlayerLook = require("TotalBlindness/PlayerLook")
local LookData = require("TotalBlindness/LookData")
local MemoryRenderer = require("TotalBlindness/MemoryRenderer")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")

local PlayerAvatar = {}

local DRAWS = 500     -- lines and quads per figure: the player's own look takes up to about 150, six per layer
local CAR_DRAWS = 600 -- and for the car they sit in: six slices of body and cabin
local TELEPORT = 2    -- tiles in one frame: a jump (a new position, not a step), so the stride does not race
local STILL = 0.05    -- below this much swing the silhouette stands
local MOVING_MS = 200 -- walking while the character moved this recently: frames between the game's updates move it
                      -- nothing, and pushing against a wall (still "moving" to the game) is standing
local TWO_PI = 2 * math.pi
local SEATED_NEARER = 0.5 -- tiles: a seated character is drawn in front of the seat under them
local FIGURE_TOP = 0.85   -- levels above the feet: the top of a silhouette drawn by line

---playerIndex -> { player, x, y, time, movedAt, phase, motion, shape, skeleton, projection, car }
local walkers = {}
local failed = false
local postureFailed = {} -- "ground", "furniture" -> true once reading it failed: that way of sitting is not shown

local function onGround(player)
    return player:isSitOnGround()
end

local function onFurniture(player)
    return player:isSittingOnFurniture()
end

local function sneaking(player)
    return player:isSneaking()
end

-- Crouched low by a wall or cover: no vanilla Lua calls it (IsoGameCharacter.isNearWallCrouching [bytecode]).
local function nearWall(player)
    return player:isNearWallCrouching()
end

local function reads(name, read, player)
    if postureFailed[name] then
        return false
    end
    local ok, result = pcall(read, player)
    if ok then
        return result
    end
    postureFailed[name] = true
    Log.warn("reading the player's posture (" .. name .. ") failed; their figure no longer shows it: "
        .. tostring(result))
    return false
end

-- How the character sits: "sitground" on the ground, "sit" in a vehicle or on furniture, nil when not.
local function seat(player)
    if player:getVehicle() ~= nil then
        return "sit"
    elseif reads("ground", onGround, player) then
        return "sitground"
    elseif reads("furniture", onFurniture, player) then
        return "sit"
    end
    return nil
end

---Pure: which frame of a stride (1..frames) the walk cycle's phase (radians) is at.
function PlayerAvatar.strideFrame(phase, frames)
    return FigureSprites.wrap(math.floor(phase / TWO_PI * frames), frames) + 1
end

local function walkerFor(playerIndex, player, now)
    local walker = walkers[playerIndex]
    if walker == nil or walker.player ~= player then
        walker = { player = player, x = player:getX(), y = player:getY(), time = now, movedAt = -MOVING_MS,
            phase = 0, motion = 0,
            shape = { kind = EchoShapes.FIGURE, character = EchoShapes.PERSON, pose = EchoShapes.STAND, fx = 0, fy = 1,
                self = true, x = 0, y = 0 },
            skeleton = EchoPainter.newSkeleton(), projection = {} }
        walkers[playerIndex] = walker
    end
    return walker
end

---Pure: the walk cycle after moving `moved` tiles in `dt` ms: the phase goes on with the distance (a full turn every
---stride), and the swing eases towards full while moving and towards none while not.
---@return number phase, number motion
function PlayerAvatar.step(phase, motion, moved, dt, moving, stride, easeMs)
    phase = (phase + moved / stride * TWO_PI) % TWO_PI
    local share = math.min(1, dt / math.max(easeMs, 1))
    motion = motion + ((moving and 1 or 0) - motion) * share
    return phase, motion
end

-- A swing (design D14, D17): how long its three frames (raised, striking, gone through) show, by its pose, in ms; about
-- as long as the game's clip takes to the third frame.
local SWING_MS = { atk_1handed = 450, atk_knife = 400, atk_2handed = 450, atk_spear = 500, atk_heavy = 900,
    atk_handgun = 300, atk_firearm = 250, atk_shove = 450, atk_stomp = 600, atk_floor1handed = 700,
    atk_floorknife = 900, atk_floor2handed = 700, atk_floorspear = 750, atk_floorheavy = 1300 }
local SWING_FRAMES = 3
-- The game says what kind of swing it is (a stomp, a strike at the floor) only after OnWeaponSwing [bytecode:
-- SwipeStatePlayer.enter sets AimFloorAnim and isStompAnim after the event]: the pose is read again this long.
local SETTLE_MS = 200

---Pure: the swing's pose for what the game swings with (its animation variable Weapon, "" for nothing), whether it
---shoves, and at a zombie lying at the feet whether the shove is a stomp (isStompAnim) or the swing a strike at the
---floor (AimFloorAnim): a shove with nothing in hand; `attacks` and `floors` as LookData's.
function PlayerAvatar.swingPose(weapon, shoving, attacks, stomping, floor, floors)
    attacks = attacks or {}
    if shoving or weapon == nil or weapon == "" then
        return stomping and attacks.stomp or "atk_shove"
    end
    if floor and floors ~= nil and floors[weapon] ~= nil then
        return floors[weapon]
    end
    return attacks[weapon] or "atk_shove"
end

---Pure: the swing's frame (1..SWING_FRAMES) `elapsed` ms into it, or nil once it is over.
function PlayerAvatar.swingFrame(pose, elapsed)
    local length = SWING_MS[pose] or 450
    if elapsed < 0 or elapsed >= length then
        return nil
    end
    return math.min(SWING_FRAMES, math.floor(elapsed / length * SWING_FRAMES) + 1)
end

local readFailed = {} -- the name of an animation variable -> true once reading it failed (it is then left out)

local function readString(character, name)
    return character:getVariableString(name)
end

local function readBoolean(character, name)
    return character:getVariableBoolean(name)
end

local function variable(character, name, reader, without)
    if readFailed[name] then
        return nil
    end
    local ok, value = pcall(reader, character, name)
    if ok then
        return value
    end
    readFailed[name] = true
    Log.warn("reading the player's " .. name .. " failed; " .. without .. ": " .. tostring(value))
    return nil
end

-- The pose of the swing the character is in now, by the game's own animation variables; nil when what they swing
-- with cannot be read.
local function swingOf(character)
    local weapon = variable(character, "Weapon", readString, "their figure no longer swings")
    if weapon == nil then
        return nil
    end
    local shoving = variable(character, "bDoShove", readBoolean, "they swing what they hold") == true
    local stomping = shoving and variable(character, "isStompAnim", readBoolean, "a stomp shows as a shove") == true
    local floor = not shoving and variable(character, "AimFloorAnim", readBoolean,
        "a strike at the floor shows as a swing") == true
    return PlayerAvatar.swingPose(weapon, shoving, LookData.attacks, stomping, floor, LookData.floors)
end

---Events.OnWeaponSwing(character, weapon): a local blind player's swing, shove or stomp starts (SwipeStatePlayer; no
---vanilla Lua listens to it, the game's own anim variables say what it swings with).
function PlayerAvatar.onWeaponSwing(character, _weapon)
    if character == nil then
        return
    end
    for playerIndex = 0, 3 do
        local walker = walkers[playerIndex]
        if walker ~= nil and walker.player == character then
            walker.swing = swingOf(character)
            walker.swingAt = getTimestampMs()
        end
    end
end

-- The default figure's pose for each of the look's (its frames have no crouching).
local DEFAULT_POSE = { sneak = "stand", sneaklow = "stand", sneakwalk = "walk", sneaklowwalk = "walk",
    sneakrun = "run" }

---Pure: the look's pose and the stride (tiles a cycle) for how the character moves: standing still (`moving` false)
---or not, running, sneaking, low by a wall.
---@return string pose, number stride
function PlayerAvatar.gait(moving, running, sneaking, low, settings)
    if sneaking then
        if low then
            return moving and "sneaklowwalk" or "sneaklow", settings.sneakLowStride
        elseif running then
            return moving and "sneakrun" or "sneak", settings.sneakRunStride
        end
        return moving and "sneakwalk" or "sneak", settings.sneakStride
    end
    if running then
        return moving and "run" or "stand", settings.runStride
    end
    return moving and "walk" or "stand", settings.walkStride
end

---Sets the silhouette's facing and pose for this frame and moves its walk cycle on.
local function pose(walker, player, now)
    local settings = Config.silhouette
    local x, y = player:getX(), player:getY()
    local dx, dy = x - walker.x, y - walker.y
    local moved = math.sqrt(dx * dx + dy * dy)
    if moved > TELEPORT then
        moved = 0
    end
    if moved > 0.001 then
        walker.movedAt = now
    end
    local running = player:isRunning() or player:isSprinting()
    local crouched = reads("sneaking", sneaking, player)
    local low = crouched and reads("near a wall", nearWall, player)
    local gaitPose, stride = PlayerAvatar.gait(true, running, crouched, low, settings)
    walker.phase, walker.motion = PlayerAvatar.step(walker.phase, walker.motion, moved, now - walker.time,
        now - walker.movedAt < MOVING_MS, stride, settings.easeMs)
    walker.x, walker.y, walker.time = x, y, now
    local shape = walker.shape
    local dir = player:getDir()
    shape.fx, shape.fy = dir and dir:dx() or 0, dir and dir:dy() or 1
    shape.x, shape.y = x, y
    local sitting = seat(player)
    walker.seated = sitting ~= nil
    if sitting ~= nil then
        walker.lookPose, walker.lookFrame = sitting, 1
        shape.pose, shape.skeleton, shape.spritePose, shape.spriteFrame = EchoShapes.SIT, nil, sitting, 1
    elseif walker.motion < STILL then
        walker.lookPose, walker.lookFrame = PlayerAvatar.gait(false, running, crouched, low, settings), 1
        shape.pose, shape.skeleton, shape.spritePose, shape.spriteFrame = EchoShapes.STAND, nil, "stand", 1
    else
        walker.lookPose = gaitPose
        walker.lookFrame = PlayerAvatar.strideFrame(walker.phase, math.max(1, LookSprites.phases(gaitPose)))
        local stride = DEFAULT_POSE[gaitPose] or gaitPose
        shape.spritePose = stride
        shape.spriteFrame = PlayerAvatar.strideFrame(walker.phase, math.max(1, FigureSprites.frameCount(
            FigureSprites.PERSON, stride)))
        -- The echo's silhouette, when the game's frames cannot be drawn.
        local amplitude = walker.motion * (running and settings.runSwing or 1)
        shape.pose = EchoShapes.WALK
        shape.skeleton = EchoPainter.walkSkeleton(walker.skeleton, walker.phase, amplitude,
            running and settings.runLean * walker.motion or 0)
    end
    -- A swing shows over whatever the legs do (the default figure has none: it goes on standing or walking); not
    -- seated, nor when the look's frames have no such swing.
    if walker.swing ~= nil and now - walker.swingAt < SETTLE_MS then
        walker.swing = swingOf(player) or walker.swing
    end
    if walker.swing ~= nil then
        local frame = PlayerAvatar.swingFrame(walker.swing, now - walker.swingAt)
        if frame ~= nil and sitting == nil and LookSprites.phases(walker.swing) > 0 then
            walker.lookPose, walker.lookFrame = walker.swing, frame
        else
            walker.swing = nil
        end
    end
end

-- What stands in front of the character near them is drawn again over them, inside the rectangle they were drawn in
-- (left ... bottom, or nil when drawn by line), kept inside their own view.
local function coverFromFront(playerIndex, player, walker, p, x, y, z, left, top, right, bottom)
    if player:getVehicle() ~= nil then
        return -- in a car the car is all around them: they stay drawn over it
    end
    if left == nil then -- drawn by line: the silhouette's own reach
        local footX, footY = Projection.toScreen(p, x, y, z)
        local level = Projection.levelHeight(p)
        left, top, right, bottom = footX - 0.3 * level, footY - FIGURE_TOP * level, footX + 0.3 * level,
            footY + 0.1 * level
    end
    local viewLeft, viewTop = getPlayerScreenLeft(playerIndex), getPlayerScreenTop(playerIndex)
    left, top = math.max(left, viewLeft), math.max(top, viewTop)
    right = math.min(right, viewLeft + getPlayerScreenWidth(playerIndex))
    bottom = math.min(bottom, viewTop + getPlayerScreenHeight(playerIndex))
    if right <= left or bottom <= top then
        return
    end
    local depth = math.floor(z) * 1000 + x + y + (walker.seated and SEATED_NEARER or 0)
    MemoryRenderer.redrawInFront(playerIndex, player, depth, left, top, right, bottom)
    EcholocationRenderer.redrawInFront(playerIndex, player, depth, left, top, right, bottom)
end

local carFailed = false
local rider = { kind = EchoShapes.FIGURE, character = EchoShapes.PERSON, pose = EchoShapes.SIT, fx = 0, fy = 1 }

-- The car's solids, built again only when it moved or turned (a car standing is drawn as it was), per player.
local function carSolids(walker, vehicle, x, y)
    local car = walker.car
    if car == nil then
        local footprint = { corners = { {}, {}, {}, {} } }
        car = { footprint = footprint, shape = { kind = EchoShapes.VEHICLE, dist = 0, corners = footprint.corners },
            last = { 0, 0, 0, 0, 0, 0, 0, 0, 0 } }
        car.shapes = { car.shape }
        walker.car = car
    end
    local footprint, last = VehicleShape.footprint(vehicle, car.footprint), car.last
    local moved = vehicle ~= car.vehicle or car.solids == nil or math.abs(footprint.z - last[9]) > 0.001
    for i = 1, 4 do
        local c, k = footprint.corners[i], i * 2
        if math.abs(c[1] - last[k - 1]) > 0.001 or math.abs(c[2] - last[k]) > 0.001 then
            moved = true
        end
        last[k - 1], last[k] = c[1], c[2]
    end
    last[9], car.vehicle = footprint.z, vehicle
    if moved then
        car.shape.z, car.shape.cx, car.shape.cy = footprint.z, vehicle:getX(), vehicle:getY()
        car.solids = EchoSolids.build(car.shapes, x, y)
    end
    return car.solids
end

local function drawCarNow(walker, vehicle, playerIndex, player, p, x, y)
    local solids = carSolids(walker, vehicle, x, y)
    LinePainter.begin(CAR_DRAWS)
    LinePainter.clipTo(playerIndex)
    EchoPainter.leaveRoomForText(player, p)
    EchoPainter.begin(p, x, y, EchoPainter.LIVE)
    for i = 1, #solids do
        EchoPainter.solid(solids[i], 1, 0, 5)
    end
    -- Whoever sits with them, sitting where they sit: pulses leave them out (GeometryScanner), as they leave the car.
    for seat = 0, vehicle:getMaxPassengers() - 1 do
        local other = vehicle:getCharacter(seat)
        if other ~= nil and other ~= player and not other:isDead() then
            local dir = other:getDir()
            rider.fx, rider.fy = dir and dir:dx() or 0, dir and dir:dy() or 1
            EchoPainter.figureAt(rider, 1, 0, 5, other:getX(), other:getY(), other:getZ())
        end
    end
end

-- The car the player sits in, where it is now, under their figure, with whoever sits with them (design D15). A failing
-- game call switches LinePainter to its next way of drawing, as PlayerAvatar.render does; anything else switches only
-- the car off, logged once.
local function drawCar(walker, playerIndex, player, p, x, y)
    local vehicle = player:getVehicle()
    if vehicle == nil or carFailed then
        return
    end
    local ok, err = pcall(drawCarNow, walker, vehicle, playerIndex, player, p, x, y)
    if not ok then
        local mode = LinePainter.modeName()
        if LinePainter.drawFailed() and LinePainter.fallBack() then
            Log.warn("drawing the car the player sits in with " .. mode .. " failed (" .. tostring(err)
                .. "); switching to " .. LinePainter.modeName())
            return
        end
        carFailed = true
        Log.error("drawing the car the player sits in failed and is switched off: " .. tostring(err))
    end
end

local function renderAll()
    local now = getTimestampMs()
    for playerIndex = 0, 3 do
        local player = Darkness.isActive(playerIndex) and getSpecificPlayer(playerIndex) or nil
        if player ~= nil and not player:isDead() then
            local walker = walkerFor(playerIndex, player, now)
            pose(walker, player, now)
            local x, y, z = player:getX(), player:getY(), player:getZ()
            local p = Projection.update(walker.projection, playerIndex, x, y, z)
            walker.top = nil
            drawCar(walker, playerIndex, player, p, x, y)
            LinePainter.begin(DRAWS)
            LinePainter.clipTo(playerIndex)
            local direction = FigureSprites.direction(walker.shape.fx, walker.shape.fy)
            local look = LinePainter.quadsEnabled() and PlayerLook.forPlayer(playerIndex, player, direction, now)
                or nil
            local left, top, right, bottom
            if look ~= nil and LookSprites.ready(look) then
                left, top, right, bottom = LookSprites.draw(p, look, walker.lookPose, direction, walker.lookFrame,
                    x, y, z)
            else
                EchoPainter.begin(p, x, y, EchoPainter.LIVE)
                EchoPainter.figureAt(walker.shape, 1, 0, 5, x, y, z)
                left, top, right, bottom = EchoPainter.lastFrameRect()
            end
            coverFromFront(playerIndex, player, walker, p, x, y, z, left, top, right, bottom)
            local _, footY = Projection.toScreen(p, x, y, z)
            walker.footY, walker.top = footY, top or footY - FIGURE_TOP * Projection.levelHeight(p)
        else
            walkers[playerIndex] = nil
        end
    end
end

---In WorldLayer, after the echo and the sounds. A failing game call switches LinePainter to its next way of drawing
---(the other renderers do the same); anything else switches the silhouette off, logged once.
function PlayerAvatar.render()
    if failed then
        return
    end
    local ok, err = pcall(renderAll)
    if ok then
        return
    end
    local mode = LinePainter.modeName()
    if LinePainter.drawFailed() and LinePainter.fallBack() then
        Log.warn("drawing the player's silhouette with " .. mode .. " failed (" .. tostring(err) .. "); switching to "
            .. LinePainter.modeName())
        return
    end
    failed = true
    Log.error("drawing the player's silhouette failed and is switched off: " .. tostring(err))
end

---Where the player's figure was drawn this frame, for what goes above it (WorldLayer lifts the progress bar there).
---@return number|nil footY screen y of the feet, nil when the figure was not drawn
---@return number|nil top screen y of the top of the head
function PlayerAvatar.overhead(playerIndex)
    local walker = walkers[playerIndex]
    if walker == nil or walker.top == nil then
        return nil
    end
    return walker.footY, walker.top
end

---A new player object took this index (new character, loaded save, respawn): its walk starts over.
---@param playerIndex integer
function PlayerAvatar.onPlayerCreated(playerIndex)
    walkers[playerIndex] = nil
    PlayerLook.reset(playerIndex)
end

---@param player IsoPlayer
function PlayerAvatar.onPlayerDeath(player)
    walkers[player:getPlayerNum()] = nil
    PlayerLook.reset(player:getPlayerNum())
end

return PlayerAvatar
