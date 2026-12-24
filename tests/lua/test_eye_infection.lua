-- An infected eye, the drops and the antibiotics (EyeInfection, design D19).
local EyeInfection = require("TotalBlindness/EyeInfection")
local Eyes = require("TotalBlindness/Eyes")
local HealthPanelEyes = require("TotalBlindness/HealthPanelEyes")
local Lang = require("TotalBlindness/Lang")

local savedAction = ISBaseTimedAction
package.loaded["TimedActions/ISBaseTimedAction"] = true
ISBaseTimedAction = { derive = function() return {} end }
local EyeDropsMenu = require("TotalBlindness/EyeDropsMenu")
ISBaseTimedAction = savedAction

local tests = {}

local GLOBALS = { "sendSyncPlayerFields", "HaloTextHelper", "ZombRandFloat", "SandboxVars", "BodyPartType", "isClient",
    "ModData", "getGameTime" }

-- The game around one test: every global it changes is put back, also when it fails.
local function inGame(fn)
    local saved, world = {}, { hours = 100, rolls = {}, said = {}, data = {} }
    for _, name in ipairs(GLOBALS) do saved[name] = _G[name] end
    local function say(_, text) world.said[#world.said + 1] = text end
    sendSyncPlayerFields = function() end
    HaloTextHelper = { addBadText = say, addGoodText = say }
    ZombRandFloat = function() return #world.rolls > 0 and table.remove(world.rolls, 1) or 0.99 end
    SandboxVars = { TotalBlindness = {} }
    BodyPartType = { Head = "head" }
    isClient = function() return world.client == true end
    ModData = { getOrCreate = function(name) world.data[name] = world.data[name] or {} return world.data[name] end }
    getGameTime = function() return { getWorldAgeHours = function() return world.hours end } end
    Lang.setChoice("EN")
    function world.pass(player, hours)
        for _ = 1, math.floor(hours * 6 + 0.5) do
            world.hours = world.hours + 1 / 6
            EyeInfection.everyTenMinutes(player)
        end
    end
    local ok, err = pcall(fn, world)
    Lang.reset()
    for _, name in ipairs(GLOBALS) do _G[name] = saved[name] end
    if not ok then error(err, 0) end
end

local function character(...)
    local traits = {}
    for i = 1, select("#", ...) do traits[select(i, ...)] = true end
    local p = { traits = traits, power = 0, wound = false }
    function p:getUsername() return "dom" end
    function p:getDescriptor()
        return { getForename = function() return "Dom" end, getSurname = function() return "Test" end }
    end
    function p:hasTrait(trait) return traits[trait] == true end
    function p:getCharacterTraits()
        return { add = function(_, t) traits[t] = true end, remove = function(_, t) traits[t] = nil end }
    end
    function p:isGodMod() return self.god == true end
    function p:isLocalPlayer() return true end
    function p:getOnlineID() return 3 end
    function p:getReduceInfectionPower() return self.power end
    function p:getBodyDamage()
        return { getBodyPart = function() return { isInfectedWound = function() return self.wound end } end }
    end
    return p
end

local function bottle()
    return { used = 0, UseAndSync = function(self) self.used = self.used + 1 end }
end

function tests.ten_minute_rolls_add_up_to_the_chance_per_day()
    for _, day in ipairs({ 0.1, 0.5, 0.9 }) do
        T.near(1 - (1 - EyeInfection.chancePerTick(day)) ^ 144, day, 0.0001)
    end
    T.eq(EyeInfection.chancePerTick(1), 1)
    T.eq(EyeInfection.chancePerTick(0), 0)
end

function tests.an_infected_head_wound_reaches_an_eye_that_still_sees()
    inGame(function(world)
        SandboxVars.TotalBlindness.EyeInfectionChance = 1
        local player = character()
        world.pass(player, 24)
        T.eq(Eyes.anyInfected(player), false, "no infected wound")
        player.wound = true
        world.rolls = { 0, 0 }
        EyeInfection.everyTenMinutes(player)
        T.eq(Eyes.infected(player, Eyes.LEFT), true)
        T.eq(Eyes.state(player, Eyes.LEFT), Eyes.HEALTHY, "it still sees")
        T.eq(world.said[1], "Left eye: infected")
        world.rolls = { EyeInfection.chancePerTick(0.1) + 0.001, 0 }
        EyeInfection.everyTenMinutes(player)
        T.eq(Eyes.infected(player, Eyes.RIGHT), false, "the other one is ten times safer meanwhile")
        world.rolls = { EyeInfection.chancePerTick(0.1) - 0.001, 0 }
        EyeInfection.everyTenMinutes(player)
        T.eq(Eyes.infected(player, Eyes.RIGHT), true)
    end)
end

function tests.what_keeps_an_infection_off()
    inGame(function(world)
        local function reached(change)
            local player = character()
            player.wound = true
            change(player)
            world.rolls = { 0, 0 }
            EyeInfection.everyTenMinutes(player)
            return Eyes.anyInfected(player)
        end
        SandboxVars.TotalBlindness.EyeInfectionChance = 1
        T.eq(reached(function() end), true)
        T.eq(reached(function(p) p.power = 10 end), false, "antibiotics")
        T.eq(reached(function(p) EyeInfection.applyDrops(p, bottle()) end), false, "drops")
        world.data = {}
        T.eq(reached(function(p) p.god = true end), false, "god mode")
        T.eq(reached(function(p) p.traits["totalblindness:totalblindness"] = true end), false, "nothing left to blind")
        SandboxVars.TotalBlindness.EyeInfectionChance = 0
        T.eq(reached(function() end), false, "switched off")
        SandboxVars.TotalBlindness = { EyeInfectionChance = 1, EyeInjuries = false }
        T.eq(reached(function() end), false, "all eye injuries off")
    end)
end

function tests.a_deaf_character_always_keeps_an_eye()
    local sees, blind, sick = { sees = true }, { sees = false }, { sees = true, infected = true }
    T.eq(#EyeInfection.open({ left = sees, right = sees }, true), 2)
    T.eq(#EyeInfection.open({ left = sick, right = sees }, true), 0)
    T.eq(#EyeInfection.open({ left = blind, right = sees }, true), 0)
    T.eq(EyeInfection.open({ left = blind, right = sees }, false)[1], Eyes.RIGHT)
    inGame(function(world)
        local player = character("base:deaf")
        EyeInfection.infect(player, Eyes.LEFT)
        Eyes.set(player, Eyes.RIGHT, Eyes.LOST)
        world.pass(player, 24 * 5)
        T.eq(Eyes.state(player, Eyes.LEFT), Eyes.HEALTHY, "the last one keeps seeing")
        T.eq(Eyes.infected(player, Eyes.LEFT), true)
    end)
end

function tests.left_alone_it_blinds_the_eye_after_the_worlds_days()
    inGame(function(world)
        local player = character()
        EyeInfection.infect(player, Eyes.RIGHT)
        world.pass(player, 71)
        T.eq(Eyes.state(player, Eyes.RIGHT), Eyes.HEALTHY)
        T.eq(world.said[2], "My eye is getting worse. There isn't much time.", "a warning halfway")
        world.pass(player, 2)
        T.eq(Eyes.state(player, Eyes.RIGHT), Eyes.BLIND, "three days by default: there, but blind")
        T.eq(Eyes.infected(player, Eyes.RIGHT), false, "nothing more to infect")
        T.eq(world.said[3], "Right eye: blind")
        T.eq(Eyes.anyBlind(player), true, "the serum and the surgery can help")
        world.pass(player, 1)
        T.eq(world.data.TotalBlindness.eyeInfections["dom|Dom Test"], nil, "nothing is kept once it is over")
    end)
end

function tests.drops_hold_it_and_antibiotics_cure_it()
    inGame(function(world)
        local player, drops = character(), bottle()
        T.eq(EyeInfection.applyDrops(player, drops), false, "healthy eyes")
        T.eq(drops.used, 0, "none wasted")
        EyeInfection.infect(player, Eyes.LEFT)
        world.pass(player, 24)
        local function level() return world.data.TotalBlindness.eyeInfections["dom|Dom Test"].left end
        T.near(level(), 0.4, 0.001, "a third of the way")
        T.eq(EyeInfection.courseOf(player), EyeInfection.WORSE)
        T.eq(EyeInfection.applyDrops(player, drops), true)
        T.eq(drops.used, 1)
        T.eq(EyeInfection.courseOf(player), EyeInfection.HELD)
        world.pass(player, 7.5)
        T.near(level(), 0.4, 0.001, "held")
        player.power = 50
        T.eq(EyeInfection.courseOf(player), EyeInfection.HEALING)
        T.near(EyeInfection.perHour(true, true, 3), 2 * EyeInfection.perHour(true, false, 3), 0.0001, "twice as fast")
        EyeInfection.applyDrops(player, drops)
        world.pass(player, 5.5)
        T.eq(Eyes.anyInfected(player), false, "cured")
        T.eq(world.said[#world.said], "The infection in my eye is gone.")
    end)
end

function tests.an_eye_that_goes_out_is_no_longer_infected()
    inGame(function()
        local player = character()
        EyeInfection.infect(player, Eyes.LEFT)
        Eyes.set(player, Eyes.LEFT, Eyes.LOST)
        T.eq(Eyes.infected(player, Eyes.LEFT), false)
        T.eq(Eyes.setInfected(player, Eyes.LEFT, true), false, "nothing there")
        Eyes.set(player, Eyes.LEFT, Eyes.HEALTHY)
        T.eq(Eyes.infected(player, Eyes.LEFT), false, "a new eye is clean")
    end)
end

function tests.the_health_panel_says_which_way_it_goes()
    inGame(function(world)
        local player = character()
        EyeInfection.infect(player, Eyes.LEFT)
        T.eq(HealthPanelEyes.lines(player)[1], "- Left eye: infected, getting worse")
        EyeInfection.applyDrops(player, bottle())
        T.eq(HealthPanelEyes.lines(player)[1], "- Left eye: infected, held back by the drops")
        player.power = 50
        T.eq(HealthPanelEyes.lines(player)[1], "- Left eye: infected, healing")
        world.client = true
        T.eq(HealthPanelEyes.lines(player)[1], "- Left eye: infected", "a client was not told which way yet")
        Eyes.tell(3, { course = "held" })
        T.eq(HealthPanelEyes.lines(player)[1], "- Left eye: infected, held back by the drops", "the server told it")
    end)
end

function tests.the_menu_says_why_drops_would_be_wasted()
    inGame(function()
        T.eq(EyeDropsMenu.reasonNot(true, 0), nil)
        T.eq(EyeDropsMenu.reasonNot(true, 0.5), nil, "nearly run out")
        T.eq(EyeDropsMenu.reasonNot(false, 0), "No infection for them to fight.")
        T.eq(EyeDropsMenu.reasonNot(true, 6.2), "The last drops still work, for about 7 h more.")
    end)
end

function tests.drops_spawn_next_to_vitamins()
    local saved = Events
    Events = { OnPreDistributionMerge = { Add = function() end } }
    package.loaded["TotalBlindness/EyeDropsLoot"] = nil
    local EyeDropsLoot = require("TotalBlindness/EyeDropsLoot")
    Events = saved
    local extra = EyeDropsLoot.companions("PillsVitamins", 10)
    T.eq(extra[1], "TotalBlindness.EyeDrops")
    T.eq(extra[2], 4)
    T.eq(EyeDropsLoot.companions("Pills", 10), nil)
end

return tests
