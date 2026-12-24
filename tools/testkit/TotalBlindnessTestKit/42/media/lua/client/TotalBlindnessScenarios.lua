---Total Blindness test kit: scenarios of losing sight and getting it back (design D19, docs/testing.md T6), for a
---character who can see. Right-click the world › "Total Blindness scenarios".
---Each scene stages the real event and leaves the outcome to the mod: a zombie or another player comes and hurts the
---character, a run ends in a fall on stones. Only two things are arranged, so that a scene shows something every time:
---the wound lands on the head, and the world's chance for that cause is 100 % while the scene plays (SandboxVars only,
---put back after it) whatever the character wears. A scene that does not hurt an eye is therefore a fault of the mod, not bad luck.
---Another player is an IsoPlayer nobody plays (setNpc): in single player that is as close to a second player as the
---game comes. The operations are likelier to work here than in the game: 1 in 2, then 3 in 4, and the third one always
---(OPERATION_CHANCES); the mod itself knows nothing of that. After a scene the wounds are healed and the attacker is removed; the eyes stay as the mod left them.
local TestKit = require("TotalBlindnessTestKit")
local Logic = require("TotalBlindnessDirectorLogic")

local Scenarios = {}

local TAG = "[TotalBlindnessScenarios] "
local REACH = 1.4         -- tiles: close enough to strike
local COME_MS = 12000     -- the attacker is put next to the character after this long
local RUN_MS = 700        -- running this long before the trip
local RUN_WAIT_MS = 60000 -- waiting for the player to run
local AFTER_MS = 4000     -- the wound stays on screen this long before it is healed
local OPERATE_MS = 6000   -- a doctor's operation in a scene
local HANDS_ON_MS = 300000 -- how long a scene waits for the player to do their part
local OPERATION_CHANCES = { 0.5, 0.75, 1 } -- of the first, second and third try, and of every one after it
local CLOTHES = { "Base.Tshirt_WhiteTINT", "Base.Trousers_Denim", "Base.Shoes_Black" }
local SURGEON_TOOLS = { "Base.Scalpel", "Base.Tweezers", "Base.SutureNeedle", "Base.AlcoholWipes" }

local tries = 0   -- operations since the last one that worked
local scene = nil -- the scene playing: { player, spec, runner, saved = SandboxVars values, god, invisible, made = {} }

local function say(player, text)
    print(TAG .. text)
    if HaloTextHelper ~= nil then
        HaloTextHelper.addText(player, text)
    end
end

local function try(label, fn)
    local ok, result = pcall(fn)
    if not ok then
        print(TAG .. label .. " failed: " .. tostring(result))
        return nil
    end
    return result
end

local function eyes()
    return TestKit.modModule("Eyes")
end

local function eyesNow(player)
    local Eyes = eyes()
    if Eyes == nil then
        return "?"
    end
    local function one(side)
        return side .. " " .. (Eyes.infected(player, side) and "infected" or Eyes.state(player, side))
    end
    return one("left") .. ", " .. one("right")
end

local function distance(a, b)
    local dx, dy = a:getX() - b:getX(), a:getY() - b:getY()
    return math.sqrt(dx * dx + dy * dy)
end

-- A free square `tiles` ahead of the character, else beside them, else their own.
local function squareAhead(player, tiles)
    local forward, cell = player:getForwardDirection(), getCell()
    local x, y, z = player:getX(), player:getY(), math.floor(player:getZ())
    local spots = { { forward:getX(), forward:getY() }, { -forward:getY(), forward:getX() },
        { forward:getY(), -forward:getX() }, { -forward:getX(), -forward:getY() } }
    for _, spot in ipairs(spots) do
        local square = cell:getGridSquare(math.floor(x + spot[1] * tiles), math.floor(y + spot[2] * tiles), z)
        if square ~= nil and square:isFree(false) then
            return square
        end
    end
    return player:getCurrentSquare()
end

local people = {} -- the persons made for scenes that are still in the world

local function remove(object)
    for i = #people, 1, -1 do
        if people[i] == object then
            table.remove(people, i)
        end
    end
    try("removing " .. tostring(object), function()
        object:removeFromWorld()
        object:removeFromSquare()
    end)
end

---RenderOpaqueObjectsInWorld: in single player the game draws nobody of the class IsoPlayer but the player themself
---[bytecode: FBORenderCell.renderMovingObject], so the people of the scenes are drawn here, in the pass where models are.
local function drawPeople()
    for _, person in ipairs(people) do
        local square = person:getCurrentSquare()
        local light = square ~= nil and square:getLightInfo(0) or nil
        if light ~= nil then
            person:setAlphaAndTarget(0, 1)
            person:render(person:getX(), person:getY(), person:getZ(), light, true, false, nil)
        end
    end
end

---A person counts as player 0, and what they do not see is hidden from player 0: the player's own figure too, when the
---person faces away or sleeps [bytecode: IsoPlayer.updateLOS]. Every tick, after that.
local function keepPlayerSeen()
    if #people > 0 and getPlayer() ~= nil then
        getPlayer():setAlphaAndTarget(0, 1)
    end
end

---Someone who looks and acts like another player. Shared with the surgery scene.
function Scenarios.makePerson(square, forename, surname)
    local desc = SurvivorFactory.CreateSurvivor()
    desc:setForename(forename)
    desc:setSurname(surname)
    local person = IsoPlayer.new(getCell(), desc, square:getX(), square:getY(), square:getZ())
    person:setNpc(true)
    try("naming the person", function()
        person:setUsername(forename .. " " .. surname)
        person:setDisplayName(forename .. " " .. surname)
    end)
    try("dressing the person", function()
        person:setSceneCulled(false)
        for _, name in ipairs(CLOTHES) do -- dressInRandomOutfit does nothing for a player [game run, 42.23]
            local item = person:getInventory():AddItem(name)
            person:setWornItem(item:getBodyLocation(), item)
        end
        person:resetModelNextFrame()
    end)
    table.insert(people, person)
    print(TAG .. "made " .. forename .. " " .. surname .. " at " .. square:getX() .. "," .. square:getY())
    return person
end

local function headOf(player)
    return player:getBodyDamage():getBodyPart(BodyPartType.Head)
end

-- Changes a world setting until the scene ends.
local function override(s, name, value)
    if s.saved[name] == nil then
        s.saved[name] = { was = SandboxVars.TotalBlindness[name] }
    end
    SandboxVars.TotalBlindness[name] = value
end

-- Makes someone a surgeon until the scene ends (the player) or for good (a person made for the scene).
local function makeSurgeon(s, who)
    if who == s.player then
        s.level = s.level or who:getPerkLevel(Perks.Doctor)
    end
    who:setPerkLevelDebug(Perks.Doctor, 10)
end

local function sideThatIs(player, state)
    local Eyes = eyes()
    for _, side in ipairs(Eyes.SIDES) do
        if Eyes.state(player, side) == state then
            return side
        end
    end
    return nil
end

-- A zombie's body on the squares around a point, or nil.
local function bodyAround(x, y, z)
    for dx = -2, 2 do
        for dy = -2, 2 do
            local square = getCell():getGridSquare(math.floor(x) + dx, math.floor(y) + dy, math.floor(z))
            local bodies = square and square:getDeadBodys()
            for i = 0, bodies and bodies:size() - 1 or -1 do
                if bodies:get(i):isZombie() then
                    return bodies:get(i)
                end
            end
        end
    end
    return nil
end

local function eyesCarried(player)
    local Transplant, inventory = TestKit.modModule("Transplant"), player:getInventory()
    return inventory:getCountTypeRecurse(Transplant.EYE) + inventory:getCountTypeRecurse(Transplant.EYE_IN_CONTAINER)
end

---One operation by the scene's doctor, through the mod's own functions: surgery on a blind eye, else a new eye in place
---of a lost one. The doctor uses the eye the player cut out, if there is one.
function Scenarios.operateOn(s)
    local Eyes, Surgery, Transplant = eyes(), TestKit.modModule("Surgery"), TestKit.modModule("Transplant")
    local doctor, player = s.attacker, s.player
    tries = tries + 1
    local chance = OPERATION_CHANCES[math.min(tries, #OPERATION_CHANCES)]
    override(s, "SurgerySuccessChance", chance)
    override(s, "TransplantSuccessChance", chance)
    override(s, "EyeTransplants", true)
    local inventory = doctor:getInventory()
    for _, tool in ipairs(SURGEON_TOOLS) do
        inventory:AddItem(tool)
    end
    local worked
    if sideThatIs(player, Eyes.BLIND) ~= nil then
        worked = Surgery.operate(doctor, player)
    else
        local eye = Transplant.findEye(player:getInventory())
        if eye ~= nil then
            eye:getContainer():Remove(eye)
        end
        inventory:AddItem(eye or Transplant.EYE_IN_CONTAINER)
        worked = Transplant.operate(doctor, player, sideThatIs(player, Eyes.LOST))
    end
    print(TAG .. "operation " .. tries .. ", chance " .. chance .. ": " .. tostring(worked))
    s.operated = worked ~= nil
    if worked then
        tries = 0
    end
end

-- Steps -----------------------------------------------------------------------------------------------------------

local Steps = {}

Steps.zombie = {
    start = function(_, s)
        local list = TestKit.addZombie(squareAhead(s.player, 5), false, false)
        s.attacker = list ~= nil and list:size() > 0 and list:get(0) or nil
        if s.attacker == nil then
            error("the zombie was not made")
        end
        table.insert(s.made, s.attacker)
    end,
}

Steps.enemy = {
    start = function(_, s)
        s.attacker = Scenarios.makePerson(squareAhead(s.player, 5), "Player", "Two")
        table.insert(s.made, s.attacker)
        s.weapon = s.attacker:getInventory():AddItem("Base.HuntingKnife")
        s.attacker:setPrimaryHandItem(s.weapon)
    end,
}

-- The attacker walks up. One who can't get there in time is put next to the character.
Steps.come = {
    start = function(_, s)
        try("sending the attacker", function()
            if instanceof(s.attacker, "IsoZombie") then
                s.attacker:pathToCharacter(s.player)
            else
                ISTimedActionQueue.add(ISPathFindAction:pathToLocationF(s.attacker, s.player:getX(), s.player:getY(),
                    s.player:getZ()))
            end
        end)
    end,
    update = function(_, s, ms)
        if distance(s.attacker, s.player) <= REACH then
            return true
        end
        if ms >= COME_MS then
            print(TAG .. "the attacker did not arrive, put next to the character")
            local square = squareAhead(s.player, 1)
            s.attacker:setX(square:getX() + 0.5)
            s.attacker:setY(square:getY() + 0.5)
            s.attacker:setZ(square:getZ())
            return true
        end
        return false
    end,
}

-- The zombie's blow lands on the head, as Bite.process does it: who attacked, then the wound.
Steps.claw = {
    start = function(step, s)
        s.player:setAttackedBy(s.attacker)
        local head = headOf(s.player)
        if step.wound == "cut" then
            head:setCut(true)
        else
            head:setScratched(true, true)
        end
    end,
}

-- The knife goes through the game's own hit (IsoGameCharacter.Hit fires OnWeaponHitCharacter); it picks one of 17
-- body parts, so the head gets its wound here.
Steps.stab = {
    start = function(_, s)
        try("the swing", function()
            ISTimedActionQueue.clear(s.attacker)
            s.attacker:faceThisObject(s.player)
            s.attacker:DoAttack(0)
        end)
        try("the hit", function() s.player:Hit(s.weapon, s.attacker, 0.1, false, 1, false) end)
        headOf(s.player):generateDeepWound()
    end,
}

Steps.untilRunning = {
    start = function(_, s)
        say(s.player, "Hold Shift and run anywhere: you will trip")
        s.runningMs, s.lastMs = 0, 0
    end,
    update = function(_, s, ms)
        local dt = ms - s.lastMs
        s.lastMs = ms
        s.runningMs = (s.player:isRunning() or s.player:isSprinting()) and s.runningMs + dt or 0
        if ms >= RUN_WAIT_MS then
            error("nobody ran")
        end
        return s.runningMs >= RUN_MS
    end,
}

-- The ground ahead gets what the scene falls on, then the character trips as over a zombie on the run
-- (IsoMovingObject.separate [bytecode]).
Steps.trip = {
    start = function(step, s)
        local player, cell = s.player, getCell()
        local forward = player:getForwardDirection()
        for tiles = 0, 4 do
            local square = cell:getGridSquare(math.floor(player:getX() + forward:getX() * tiles),
                math.floor(player:getY() + forward:getY() * tiles), math.floor(player:getZ()))
            if square ~= nil and step.on == "glass" then
                square:addBrokenGlass()
            elseif square ~= nil and step.on == "stones" then
                square:AddWorldInventoryItem("Base.Stone2", 0.3, 0.4, 0)
                square:AddWorldInventoryItem("Base.LargeStone", 0.7, 0.6, 0)
            end
        end
        player:setVariable("BumpDone", false)
        player:setBumpFall(true)
        player:setVariable("TripObstacleType", "zombie")
        player:setBumpType("left")
    end,
    update = function(_, s, ms)
        return ms > 1500 and (not s.player:isBumpFall() or ms > 6000)
    end,
}

-- The game tells the mod of a car's hit with this event (IsoPlayer.onHitByVehicleApplyDamage [bytecode]).
Steps.car = {
    start = function(_, s)
        triggerEvent("OnPlayerGetDamage", s.player, "CARHITDAMAGE", 20)
    end,
}

Steps.drink = {
    start = function(step, s)
        local item = s.player:getInventory():AddItem(step.item)
        table.insert(s.items, item)
        ISTimedActionQueue.add(ISDrinkFluidAction:new(s.player, item, 0.25))
    end,
    update = function(_, s, ms)
        return eyesNow(s.player) ~= s.before or ms > 15000
    end,
}

-- An infected wound on the head; what follows is the mod's (EyeInfection), with the game's hours run through at once.
Steps.infect = {
    start = function(_, s)
        local head = s.player:getBodyDamage():getBodyPart(BodyPartType.Head)
        head:setScratched(true, true)
        head:setInfectedWound(true)
        head:setWoundInfectionLevel(1)
        TestKit.modModule("EyeInfection").everyTenMinutes(s.player)
    end,
}
Steps.hours = {
    start = function(step, s)
        for _ = 1, step.hours * 6 do
            TestKit.modModule("EyeInfection").everyTenMinutes(s.player)
        end
    end,
}
-- The player's own hands: an antibiotic eaten and drops put in, both given by the scene.
Steps.medicate = {
    start = function(_, s)
        local inventory = s.player:getInventory()
        ISTimedActionQueue.add(ISEatFoodAction:new(s.player, inventory:AddItem("Base.Antibiotics"), 1))
        s.drops = inventory:AddItem("TotalBlindness.EyeDrops")
        ISTimedActionQueue.add(TBEyeDropsAction:new(s.player, s.drops))
    end,
    update = function(_, s, ms)
        return ms > 60000 or TestKit.modModule("EyeInfection").dropsHours(s.player) > 0
    end,
}

Steps.inject = {
    start = function(_, s)
        local item = s.player:getInventory():AddItem("TotalBlindness.OpticNerveSerum")
        ISTimedActionQueue.add(TBInjectSerumAction:new(s.player, item))
    end,
    update = function(_, s, ms)
        return eyesNow(s.player) ~= s.before or ms > 30000
    end,
}

-- A fresh zombie body and the tools: the player cuts the eye out through the mod's own menu. All of it stays.
Steps.body = {
    start = function(_, s)
        Steps.zombie.start(nil, s)
        makeSurgeon(s, s.player)
        local Transplant, inventory = TestKit.modModule("Transplant"), s.player:getInventory()
        inventory:AddItem(Transplant.SPOON)
        inventory:AddItem(Transplant.CONTAINER)
        inventory:AddItem(Transplant.CONTAINER)
        s.carried = eyesCarried(s.player)
    end,
    update = function(_, s, ms)
        local zombie = s.attacker
        if ms > 1000 and not s.killed then
            s.killed = true
            s.x, s.y, s.z = zombie:getX(), zombie:getY(), zombie:getZ()
            zombie:Kill(s.player)
        elseif s.killed and not s.bodyFound then
            if bodyAround(s.x, s.y, s.z) ~= nil then
                s.bodyFound = true
                s.made = {} -- the zombie is a body now, and the body stays
                say(s.player, "Right-click the zombie's body: Cut out an eye")
            elseif ms > 8000 and not s.forced then
                s.forced = true
                try("turning the zombie into a body", function() zombie:becomeCorpse() end)
            elseif ms > 15000 then
                error("the zombie left no body")
            end
        end
        if ms >= HANDS_ON_MS then
            error("no eye was cut out")
        end
        return eyesCarried(s.player) > s.carried
    end,
}

Steps.doctor = {
    start = function(_, s)
        s.attacker = Scenarios.makePerson(squareAhead(s.player, 4), "Doctor", "Test")
        table.insert(s.made, s.attacker)
        makeSurgeon(s, s.attacker)
        say(s.player, "A doctor is coming to you: stand still")
    end,
}

-- The operation without its long timed action, room and posture: those are for the scene where the player operates.
Steps.operate = {
    start = function(_, s)
        say(s.player, "The doctor is operating")
        try("the doctor's hands", function()
            ISTimedActionQueue.clear(s.attacker)
            s.attacker:faceThisObject(s.player)
        end)
    end,
    update = function(_, s, ms)
        if ms < OPERATE_MS then
            return false
        end
        Scenarios.operateOn(s)
        return true
    end,
}

-- Someone with a lost eye lies down by the player, who operates through the mod's own menu and timed action. The room
-- is the one requirement waived. If the new eye stays blind, the second operation (the surgery) always works.
Steps.patient = {
    start = function(_, s)
        local Eyes, Surgery = eyes(), TestKit.modModule("Surgery")
        local Transplant, inventory = TestKit.modModule("Transplant"), s.player:getInventory()
        s.attacker = Scenarios.makePerson(squareAhead(s.player, 1), "Patient", "Test")
        table.insert(s.made, s.attacker)
        Eyes.set(s.attacker, Eyes.LEFT, Eyes.LOST)
        s.attacker:setAsleep(true)
        makeSurgeon(s, s.player)
        for _, item in ipairs(SURGEON_TOOLS) do
            table.insert(s.items, inventory:AddItem(item))
        end
        table.insert(s.items, inventory:AddItem("Base.SutureNeedle"))
        if Transplant.findEye(inventory) == nil then
            table.insert(s.items, inventory:AddItem(Transplant.EYE_IN_CONTAINER))
        end
        s.roomOk = Surgery.roomOk
        Surgery.roomOk = function() return true end
        say(s.player, "Right-click the patient: New left eye")
    end,
    update = function(_, s, ms)
        if ms >= HANDS_ON_MS then
            error("nobody operated")
        end
        return eyes().state(s.attacker, "left") == "healthy"
    end,
}
Scenarios.Steps = Steps

-- Scenes ----------------------------------------------------------------------------------------------------------

local ONE, BOTH = { EyeChanceBoth = 0 }, { EyeChanceBoth = 1 }

local function options(base, extra)
    local all = {}
    for name, value in pairs(base) do all[name] = value end
    for name, value in pairs(extra or {}) do all[name] = value end
    return all
end

-- Two clean eyes, and nothing left of an earlier infection.
local function cleanEyes(player)
    TestKit.setEyes(player, { left = "healthy", right = "healthy" })
    TestKit.modModule("EyeInfection").forget(player)
    return true
end

Scenarios.SCENES = {
    { label = "Zombie scratches an eye: one eye blind", set = options(ONE, { EyeChanceZombie = 1 }),
      steps = { { kind = "zombie" }, { kind = "come" }, { kind = "wait", ms = 700 }, { kind = "claw" } } },
    { label = "Zombie tears an eye out: one eye gone", set = options(ONE, { EyeChanceZombie = 1 }),
      steps = { { kind = "zombie" }, { kind = "come" }, { kind = "wait", ms = 700 }, { kind = "claw", wound = "cut" } } },
    { label = "Zombie scratches both eyes: total blindness", set = options(BOTH, { EyeChanceZombie = 1 }),
      steps = { { kind = "zombie" }, { kind = "come" }, { kind = "wait", ms = 700 }, { kind = "claw" } } },
    { label = "Run and fall on stones: one eye blind", set = options(ONE, { EyeChanceFall = 1 }),
      steps = { { kind = "untilRunning" }, { kind = "trip", on = "stones" } } },
    { label = "Run and fall on broken glass: one eye gone", set = options(ONE, { EyeChanceFall = 1 }),
      steps = { { kind = "untilRunning" }, { kind = "trip", on = "glass" } } },
    { label = "Another player with a knife: one eye gone", set = options(ONE, { EyeChanceBlade = 1 }),
      steps = { { kind = "enemy" }, { kind = "come" }, { kind = "wait", ms = 500 }, { kind = "stab" } } },
    { label = "Another player with a knife: both eyes gone", set = options(BOTH, { EyeChanceBlade = 1 }),
      steps = { { kind = "enemy" }, { kind = "come" }, { kind = "wait", ms = 500 }, { kind = "stab" } } },
    { label = "A car hits you: one eye blind (no car, its hit only)", set = options(ONE, { EyeChanceCar = 1 }),
      steps = { { kind = "car" } } },
    { label = "Drink bleach: both eyes blind", set = { EyeChancePoison = 1 },
      steps = { { kind = "drink", item = "Base.Bleach" } } },
    { label = "Infected head wound, left alone: an eye goes blind", set = options(ONE, { EyeInfectionChance = 1 }),
      prepare = cleanEyes,
      steps = { { kind = "infect" }, { kind = "wait", ms = 3000 }, { kind = "hours", hours = 73 } } },
    { label = "Infected eye: antibiotics and drops cure it", set = options(ONE, { EyeInfectionChance = 1 }),
      prepare = cleanEyes,
      worked = function(s) return s.drops ~= nil and not eyes().anyInfected(s.player) end,
      steps = { { kind = "infect" }, { kind = "wait", ms = 2000 }, { kind = "medicate" }, { kind = "wait", ms = 1500 },
          { kind = "hours", hours = 2 } } },
    { label = "Serum, sure to work: blind eyes see again", set = { SerumSuccessChance = 1 },
      prepare = function(player)
          return eyes().anyBlind(player) or say(player, "no blind eye to treat: play a scene that blinds one first")
      end,
      steps = { { kind = "inject" } } },
    { label = "Cut an eye out of a zombie yourself", set = { EyeTransplants = true },
      prepare = function() return true end,
      worked = function(s) return eyesCarried(s.player) > s.carried end,
      steps = { { kind = "body" } } },
    { label = "A doctor operates on you (the third try always works)",
      prepare = function(player)
          if sideThatIs(player, "blind") == nil and sideThatIs(player, "lost") == nil then
              TestKit.setEyes(player, { left = "lost", right = "lost" })
          end
          return true
      end,
      worked = function(s) return s.operated end,
      steps = { { kind = "doctor" }, { kind = "come" }, { kind = "operate" } } },
    { label = "Be the doctor: give a patient a new eye", set = { EyeTransplants = true, TransplantSuccessChance = 0.5,
          SurgerySuccessChance = 1 },
      worked = function(s) return eyes().state(s.attacker, "left") == "healthy" end,
      steps = { { kind = "patient" } } },
}

local function heal(player)
    try("healing", function() player:getBodyDamage():RestoreToFullHealth() end)
    try("curing the infection", function() player:getBodyDamage():setInfected(false) end)
end

function Scenarios.finish(reason)
    local s = scene
    if s == nil then
        return
    end
    scene = nil
    for name, value in pairs(s.saved) do
        SandboxVars.TotalBlindness[name] = value.was
    end
    for _, object in ipairs(s.made) do
        remove(object)
    end
    for _, item in ipairs(s.items) do
        try("removing an item", function() s.player:getInventory():Remove(item) end)
    end
    heal(s.player)
    if s.level ~= nil then
        try("First Aid", function() s.player:setPerkLevelDebug(Perks.Doctor, s.level) end)
    end
    if s.roomOk ~= nil then
        TestKit.modModule("Surgery").roomOk = s.roomOk
    end
    try("god mode", function() s.player:setGodMod(s.god) end)
    if s.invisible then
        try("invisible", function() s.player:setInvisible(true) end)
    end
    say(s.player, reason .. ". Eyes: " .. eyesNow(s.player) .. ". Wounds healed")
end

function Scenarios.play(player, spec)
    if scene ~= nil then
        say(player, "a scenario is running")
        return
    end
    local Eyes = eyes()
    if Eyes == nil or player:getVehicle() ~= nil then
        say(player, Eyes == nil and "the mod's eyes module is missing" or "get out of the car first")
        return
    end
    -- a scene that treats eyes checks them itself; for the others, with nothing left to lose, both see again first
    if spec.prepare ~= nil then
        if not spec.prepare(player) then
            return
        end
    elseif Eyes.state(player, "left") ~= Eyes.HEALTHY and Eyes.state(player, "right") ~= Eyes.HEALTHY then
        TestKit.setEyes(player, { left = "healthy", right = "healthy" })
    end
    SandboxVars.TotalBlindness = SandboxVars.TotalBlindness or {}
    local s = { player = player, spec = spec, saved = {}, made = {}, items = {}, god = player:isGodMod(),
        invisible = player:isInvisible() }
    -- a helmet or glasses on the character must not spoil the scene
    for name, value in pairs(options({ EyeInjuries = true, EyeInjuryPvP = true, EyeProtectionClosed = 0,
        EyeProtectionGlasses = 0 }, spec.set)) do
        override(s, name, value)
    end
    -- both would keep the attacker away and the character unhurt
    player:setGodMod(false)
    player:setInvisible(false)
    s.before = eyesNow(player)
    local steps = {}
    for _, step in ipairs(spec.steps) do
        table.insert(steps, step)
    end
    table.insert(steps, { kind = "wait", ms = AFTER_MS })
    s.runner = Logic.runner(steps, Steps, s)
    s.lastTick = getTimestampMs()
    scene = s
    print(TAG .. "started: " .. spec.label .. " (eyes: " .. s.before .. ")")
end

function Scenarios.reset(player)
    TestKit.setEyes(player, { left = "healthy", right = "healthy" })
    heal(player)
end

local function onTick()
    local s = scene
    if s == nil then
        return
    end
    local now = getTimestampMs()
    local dt = isGamePaused() and 0 or math.min(now - s.lastTick, 250)
    s.lastTick = now
    if s.player:isDead() then
        Scenarios.finish("the character died")
        return
    end
    local ok, over = pcall(s.runner.tick, s.runner, dt)
    if not ok then
        Scenarios.finish("stopped: " .. tostring(over))
    elseif over then
        local worked = eyesNow(s.player) ~= s.before
        if s.spec.worked ~= nil then
            worked = s.spec.worked(s)
        end
        Scenarios.finish(worked and "Done" or "IT DID NOT WORK, tell Claude")
    end
end

local function onFillWorldObjectContextMenu(playerNum, context, _, test)
    local player = getSpecificPlayer(playerNum)
    if test or player == nil or player:isDead() then
        return
    end
    local option = context:addOption("Total Blindness scenarios", nil, nil)
    local menu = ISContextMenu:getNew(context)
    context:addSubMenu(option, menu)
    if scene ~= nil then
        menu:addOption("Stop the running scenario", "stopped", Scenarios.finish)
        return
    end
    for _, spec in ipairs(Scenarios.SCENES) do
        menu:addOption(spec.label, player, Scenarios.play, spec)
    end
    menu:addOption("Both eyes healthy, wounds healed", player, Scenarios.reset)
end

Events.OnTick.Add(onTick)
Events.OnTick.Add(keepPlayerSeen)
Events.RenderOpaqueObjectsInWorld.Add(drawPeople)
Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)
print(TAG .. "loaded")

return Scenarios
