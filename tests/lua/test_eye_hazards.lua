-- What can take a character's sight (EyeHazards, EyeHazardEvents, design D19).
local EyeHazards = require("TotalBlindness/EyeHazards")
local Eyes = require("TotalBlindness/Eyes")

package.loaded["TimedActions/ISDrinkFluidAction"] = true
local EyeHazardEvents = require("TotalBlindness/EyeHazardEvents")

local tests = {}

local GLOBALS = { "sendSyncPlayerFields", "HaloTextHelper", "ZombRandFloat", "SandboxVars", "ItemBodyLocation",
    "instanceof", "BodyPartType", "getTimestampMs", "getCell", "IsoFlagType", "WeaponCategory", "isClient",
    "ISDrinkFluidAction" }

-- The game around one test: every global it changes is put back, also when it fails.
local function inGame(fn)
    local saved, world = {}, { now = 0, rolls = {}, said = {} }
    for _, name in ipairs(GLOBALS) do saved[name] = _G[name] end
    sendSyncPlayerFields = function() end
    HaloTextHelper = { addBadText = function(_, text) world.said[#world.said + 1] = text end }
    ZombRandFloat = function() return #world.rolls > 0 and table.remove(world.rolls, 1) or 0.99 end
    SandboxVars = nil
    ItemBodyLocation = { SCBA = "scba", SCBANOTANK = "scbanotank", FULL_SUIT_HEAD = "suit", MASK_FULL = "maskfull",
        FULL_SUIT_HEAD_SCBA = "suitscba", MASK_EYES = "maskeyes", FULL_HAT = "fullhat", EYES = "eyes" }
    instanceof = function(object, class) return object.class == class end
    BodyPartType = { Head = "head" }
    getTimestampMs = function() return world.now end
    getCell = function() return { getGridSquare = function() return world.ahead end } end
    IsoFlagType = { solid = "solid", solidtrans = "solidtrans" }
    WeaponCategory = { SMALL_BLADE = "knife", LONG_BLADE = "sword", AXE = "axe", SPEAR = "spear" }
    isClient = function() return false end
    local ok, err = pcall(fn, world)
    for _, name in ipairs(GLOBALS) do _G[name] = saved[name] end
    if not ok then error(err, 0) end
end

local function list(items)
    return { size = function() return #items end, get = function(_, i) return items[i + 1] end }
end

local function square(spec)
    local objects = {}
    if spec.floor then
        objects[1] = { getSprite = function()
            return { getName = function() return "floor" end, getProperties = function()
                return { get = function(_, key) return key == "FootstepMaterial" and spec.floor or nil end,
                    has = function() return false end }
            end }
        end }
    end
    local items = {}
    for i, fullType in ipairs(spec.items or {}) do
        items[i] = { getItem = function() return { getFullType = function() return fullType end } end }
    end
    return { getBrokenGlass = function() return spec.glass end, getWorldObjects = function() return list(items) end,
        getObjects = function() return list(objects) end, getZ = function() return 0 end }
end

local function character(...)
    local traits, wounds = {}, { scratch = 0, cut = 0, deep = 0, bite = 0 }
    for i = 1, select("#", ...) do traits[select(i, ...)] = true end
    local p = { class = "IsoPlayer", traits = traits, wounds = wounds, worn = {}, x = 10, y = 10 }
    local head = { getScratchTime = function() return wounds.scratch end, getCutTime = function() return wounds.cut end,
        getDeepWoundTime = function() return wounds.deep end, getBiteTime = function() return wounds.bite end }
    function p:getUsername() return "dom" end
    function p:hasTrait(trait) return traits[trait] == true end
    function p:getCharacterTraits()
        return { add = function(_, t) traits[t] = true end, remove = function(_, t) traits[t] = nil end }
    end
    function p:isDead() return false end
    function p:isGodMod() return self.god == true end
    function p:isLocalPlayer() return self.npc ~= true end
    function p:getWornItem(location) return self.worn[location] end
    function p:getBodyDamage() return { getBodyPart = function() return head end } end
    function p:getAttackedBy() return self.attacker end
    function p:isBumpFall() return self.falling == true end
    function p:getBumpFallType() return self.fallType or "" end
    function p:isRunning() return self.running == true end
    function p:isSprinting() return false end
    function p:getCurrentSquare() return self.square end
    function p:getForwardDirection() return { getX = function() return 1 end, getY = function() return 0 end } end
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getZ() return 0 end
    return p
end

local function worn(defense, fullType)
    return { class = "Clothing", getScratchDefense = function() return defense end,
        getFullType = function() return fullType or "Base.Something" end }
end

local function zombieAt(x)
    return { class = "IsoZombie", getX = function() return x end, getY = function() return 10 end, getZ = function() return 0 end }
end

local function knife(category)
    return { getScriptItem = function()
        return { containsWeaponCategory = function(_, c) return c == category end }
    end }
end

function tests.only_a_new_wound_counts()
    local none = { scratch = 0, cut = 0, deep = 0, bite = 0 }
    T.eq(EyeHazards.newWound(nil, { scratch = 9, cut = 0, deep = 0, bite = 0 }), nil, "the first look: an old wound")
    T.eq(EyeHazards.newWound({ scratch = 9, cut = 0, deep = 0, bite = 0 }, { scratch = 8.9, cut = 0, deep = 0, bite = 0 }),
        nil, "healing")
    T.eq(EyeHazards.newWound(none, { scratch = 9, cut = 0, deep = 0, bite = 0 }), "scratch")
    T.eq(EyeHazards.newWound(none, { scratch = 9, cut = 9, deep = 0, bite = 0 }), "cut", "the worst")
end

function tests.what_covers_the_eyes_lowers_the_chance()
    T.near(EyeHazards.covered(0.1, nil, 0.8, 0.25), 0.1)
    T.near(EyeHazards.covered(0.1, EyeHazards.CLOSED, 0.8, 0.25), 0.02)
    T.near(EyeHazards.covered(0.1, EyeHazards.GLASSES, 0.8, 0.25), 0.075)
    T.near(EyeHazards.covered(0.1, EyeHazards.GOGGLES, 0.8, 0.25), 0.0475, 1e-6, "between the two")
end

function tests.a_scratch_or_stones_blind_and_blades_glass_and_glasses_destroy()
    T.eq(EyeHazards.injuryOf("zombie", "scratch", nil), Eyes.BLIND)
    T.eq(EyeHazards.injuryOf("zombie", "bite", nil), Eyes.LOST)
    T.eq(EyeHazards.injuryOf("blade", "scratch", nil), Eyes.LOST)
    T.eq(EyeHazards.injuryOf("fall", "stones", nil), Eyes.BLIND)
    T.eq(EyeHazards.injuryOf("fall", "glass", nil), Eyes.LOST)
    T.eq(EyeHazards.injuryOf("car", nil, nil), Eyes.BLIND)
    T.eq(EyeHazards.injuryOf("car", nil, EyeHazards.GLASSES), Eyes.LOST, "through ordinary glasses")
    T.eq(EyeHazards.injuryOf("poison", nil, EyeHazards.GLASSES), Eyes.BLIND, "glasses change nothing for poison")
end

function tests.a_deaf_character_keeps_one_eye()
    local both = { "left", "right" }
    T.eq(#EyeHazards.sidesHit(both, true, 0, false), 2)
    T.eq(EyeHazards.sidesHit(both, false, 0, false)[1], "left")
    T.eq(EyeHazards.sidesHit(both, false, 1, false)[1], "right", "a roll of exactly 1")
    T.eq(#EyeHazards.sidesHit(both, true, 0, true), 1, "deaf: never both")
    T.eq(#EyeHazards.sidesHit({ "right" }, true, 0, true), 0, "deaf with one eye: safe")
    T.eq(#EyeHazards.sidesHit({}, true, 0, false), 0, "nothing left to lose")
end

function tests.masks_goggles_and_glasses_are_told_apart()
    inGame(function()
        local p = character()
        T.eq(EyeHazards.cover(p), nil)
        p.worn = { eyes = worn(0) }
        T.eq(EyeHazards.cover(p), EyeHazards.GLASSES)
        p.worn = { eyes = worn(5) }
        T.eq(EyeHazards.cover(p), EyeHazards.GOGGLES)
        p.worn = { eyes = worn(0), fullhat = worn(100) }
        T.eq(EyeHazards.cover(p), EyeHazards.CLOSED, "the best cover counts")
        p.worn = { fullhat = worn(10), maskeyes = worn(5) }
        T.eq(EyeHazards.cover(p), nil, "a shemagh or a party mask is no protection")
        p.worn = { suit = worn(15) }
        T.eq(EyeHazards.cover(p), EyeHazards.CLOSED, "a hazmat suit has a visor")
        p.worn = { fullhat = worn(50, "Base.Hat_BoxingRed") }
        T.eq(EyeHazards.cover(p), nil, "boxing headgear leaves the eyes open")
        p.worn = { maskeyes = worn(30, "Base.Hat_GasMask_nofilter") }
        T.eq(EyeHazards.cover(p), EyeHazards.CLOSED, "a gas mask without its filter still has lenses")
    end)
end

function tests.a_zombies_scratch_on_the_head_can_blind_one_eye()
    inGame(function(world)
        local p = character()
        p.attacker = zombieAt(11)
        EyeHazards.watchWounds(p)
        p.wounds.scratch = 9
        world.rolls = { 0.2 }
        EyeHazards.watchWounds(p)
        T.eq(Eyes.state(p, Eyes.LEFT), Eyes.HEALTHY, "0.2 is over the 10 %")
        EyeHazards.watchWounds(p)
        T.eq(#world.rolls, 0, "one roll per wound")
        p.wounds.cut = 9
        world.rolls = { 0.05, 0.5, 0.9 } -- hit, not both, the right eye
        EyeHazards.watchWounds(p)
        T.eq(Eyes.state(p, Eyes.RIGHT), Eyes.LOST, "a laceration destroys")
        T.eq(Eyes.state(p, Eyes.LEFT), Eyes.HEALTHY)
        T.eq(#world.said, 1, "the player is told")
        p.attacker = zombieAt(20)
        p.wounds.bite = 9
        world.rolls = { 0 }
        EyeHazards.watchWounds(p)
        T.eq(#world.rolls, 1, "a zombie far away made no wound: no roll")
        EyeHazards.forget(p)
    end)
end

function tests.a_blade_destroys_and_a_club_does_not_and_pvp_can_be_off()
    inGame(function(world)
        local p, enemy = character(), character()
        EyeHazards.watchWounds(p)
        EyeHazards.onWeaponHit(enemy, p, knife("club"))
        p.wounds.scratch, world.rolls = 5, { 0 }
        EyeHazards.watchWounds(p)
        T.eq(#world.rolls, 1, "a club: no roll")
        SandboxVars = { TotalBlindness = { EyeInjuryPvP = false } }
        EyeHazards.onWeaponHit(enemy, p, knife("knife"))
        p.wounds.scratch = 10
        EyeHazards.watchWounds(p)
        T.eq(#world.rolls, 1, "injuries by players are off")
        SandboxVars = nil
        EyeHazards.onWeaponHit(enemy, p, knife("knife"))
        p.wounds.deep, world.rolls = 10, { 0.2, 0.05, 0 } -- under 25 %, both eyes
        EyeHazards.watchWounds(p)
        T.truthy(Eyes.state(p, "left") == Eyes.LOST and Eyes.state(p, "right") == Eyes.LOST, "both, 1 in 10")
        EyeHazards.forget(p)
    end)
end

function tests.falling_face_down_on_the_run_on_glass_or_stones()
    inGame(function(world)
        local function fall(p, rolls)
            p.falling, world.rolls = false, {}
            EyeHazardEvents.onPlayerUpdate(p)
            p.falling = true
            EyeHazardEvents.onPlayerUpdate(p)
            world.now, world.rolls = world.now + 1200, rolls
            EyeHazardEvents.onPlayerUpdate(p)
            p.falling = false
            EyeHazardEvents.onPlayerUpdate(p)
            return #world.rolls
        end
        local p = character()
        p.square, world.ahead = square({}), square({ items = { "Base.Stone2" } })
        T.eq(fall(p, { 0, 0.5, 0 }), 3, "walking: no roll")
        p.running = true
        p.fallType = "pushedFront"
        T.eq(fall(p, { 0, 0.5, 0 }), 3, "on the back: no roll")
        p.fallType = nil
        T.eq(fall(p, { 0, 0.5, 0 }), 0, "stones ahead")
        T.eq(Eyes.state(p, "left"), Eyes.BLIND)
        p.square = square({ glass = true })
        T.eq(fall(p, { 0, 0.5, 0 }), 0)
        T.eq(Eyes.state(p, "right"), Eyes.LOST, "glass destroys; the blind eye is not touched")
        T.eq(Eyes.state(p, "left"), Eyes.BLIND)
        local q = character()
        q.running, q.square, world.ahead = true, square({}), square({})
        T.eq(fall(q, { 0 }), 1, "clean ground")
        T.eq(EyeHazards.groundOf(square({ floor = "Gravel" })), "stones")
        T.eq(EyeHazards.groundOf(square({ floor = "Grass" })), nil)
        T.eq(EyeHazards.groundOf(nil), nil, "the edge of the loaded world")
        EyeHazards.forget(p)
        EyeHazards.forget(q)
    end)
end

function tests.the_world_setting_and_god_mode_switch_it_off()
    inGame(function(world)
        local p = character()
        world.rolls = { 0, 0, 0 }
        SandboxVars = { TotalBlindness = { EyeInjuries = false } }
        T.eq(EyeHazards.strike(p, EyeHazards.CAR), false)
        SandboxVars = nil
        p.god = true
        T.eq(EyeHazards.strike(p, EyeHazards.CAR), false)
        T.eq(#world.rolls, 3, "not even rolled")
        p.god = nil
        T.eq(EyeHazards.strike(p, EyeHazards.CAR), true)
    end)
end

function tests.a_deadly_drink_rolls_once_and_takes_both_eyes()
    inGame(function(world)
        ISDrinkFluidAction = nil
        local action = { updateEat = function(self) self.consumedRatio = self.consumedRatio + 0.1 end }
        EyeHazardEvents.wrapDrinking(action)
        local function drink(effect)
            local p = character()
            local d = setmetatable({ character = p, consumedRatio = 0,
                fluidContainer = { getPoisonEffect = function() return effect end } }, { __index = action })
            d:updateEat(0.5)
            d:updateEat(1)
            return p
        end
        world.rolls = { 0.1, 0 }
        local p = drink("Deadly")
        T.truthy(Eyes.state(p, "left") == Eyes.BLIND and Eyes.state(p, "right") == Eyes.BLIND, "both blind")
        T.eq(#world.rolls, 0, "the chance and the eye: one roll for the whole drink")
        world.rolls = { 0 }
        drink("Mild")
        T.eq(#world.rolls, 1, "a weaker poison never")
        T.eq(EyeHazards.isDeadly(nil), false)
        local npc = character()
        npc.npc = true
        EyeHazardEvents.onPlayerUpdate(npc) -- a character nobody plays is not watched
        isClient = function() return true end
        EyeHazardEvents.onPlayerGetDamage(character(), "CARHITDAMAGE", 5)
        T.eq(#world.rolls, 1, "a multiplayer client never decides")
        isClient = function() return false end
        EyeHazardEvents.onPlayerGetDamage(character(), "CARHITDAMAGE", 0.1)
        T.eq(#world.rolls, 1, "a nudge, or the wheels over a body: every tick a little")
        EyeHazardEvents.onPlayerGetDamage(character(), "CARHITDAMAGE", 5)
        T.eq(#world.rolls, 0, "single player and the server do")
    end)
end

return tests
