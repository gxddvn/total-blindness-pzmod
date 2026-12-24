-- The eyes in multiplayer (design D19): what the server tells the clients (EyesServer, Notice, ServerNews), and a fall
-- that only the player's own client sees (EyeHazardEvents).
local Eyes = require("TotalBlindness/Eyes")
local EyeHazards = require("TotalBlindness/EyeHazards")
local EyeInfection = require("TotalBlindness/EyeInfection")
local EyesServer = require("TotalBlindness/EyesServer")
local ServerNews = require("TotalBlindness/ServerNews")
local Notice = require("TotalBlindness/Notice")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local Lang = require("TotalBlindness/Lang")

package.loaded["TimedActions/ISDrinkFluidAction"] = true
local EyeHazardEvents = require("TotalBlindness/EyeHazardEvents")

local tests = {}
local BORN, LEFT_BLIND = "totalblindness:totalblindness", "totalblindness:lefteyeblind"

local GLOBALS = { "isClient", "isServer", "sendServerCommand", "sendClientCommand", "sendSyncPlayerFields",
    "getOnlinePlayers", "getNumActivePlayers", "getSpecificPlayer", "HaloTextHelper", "getTimestampMs", "ModData",
    "getGameTime" }

local function character(id, own, ...)
    local traits = {}
    for i = 1, select("#", ...) do traits[select(i, ...)] = true end
    local p = {}
    function p:getOnlineID() return id end
    function p:getUsername() return "player " .. id end
    function p:getDescriptor()
        return { getForename = function() return "Dom" end, getSurname = function() return "Test" end }
    end
    function p:getReduceInfectionPower() return 0 end
    function p:isLocalPlayer() return own end
    function p:isDead() return self.dead == true end
    function p:hasTrait(trait) return traits[trait] == true end
    function p:getCharacterTraits()
        return { add = function(_, t) traits[t] = true end, remove = function(_, t) traits[t] = nil end }
    end
    return p
end

-- The game around one test, on the side world.side ("client" or "server"): every global it changes is put back.
local function inGame(side, fn)
    local saved, world = {}, { side = side, online = {}, own = {}, toServer = {}, toClients = {}, said = {}, now = 0,
        hours = 100, data = {} }
    for _, name in ipairs(GLOBALS) do saved[name] = _G[name] end
    local course, landing = EyeInfection.courseOf, EyeHazards.onLanding
    isClient = function() return world.side == "client" end
    isServer = function() return world.side == "server" end
    sendSyncPlayerFields = function() end
    sendClientCommand = function(player, module, command) table.insert(world.toServer, { player, module, command }) end
    sendServerCommand = function(a, b, c, d)
        if d ~= nil then
            table.insert(world.toClients, { to = a, module = b, command = c, args = d })
        else
            table.insert(world.toClients, { module = a, command = b, args = c })
        end
    end
    getOnlinePlayers = function()
        return { size = function() return #world.online end, get = function(_, i) return world.online[i + 1] end }
    end
    getNumActivePlayers = function() return #world.own end
    getSpecificPlayer = function(i) return world.own[i + 1] end
    getTimestampMs = function() return world.now end
    getGameTime = function() return { getWorldAgeHours = function() return world.hours end } end
    ModData = { getOrCreate = function(name) world.data[name] = world.data[name] or {} return world.data[name] end }
    HaloTextHelper = { addBadText = function(_, text) table.insert(world.said, "bad: " .. text) end,
        addGoodText = function(_, text) table.insert(world.said, "good: " .. text) end }
    local ok, err = pcall(fn, world)
    EyeInfection.courseOf, EyeHazards.onLanding, Eyes.onChange = course, landing, nil
    Lang.reset()
    for _, name in ipairs(GLOBALS) do _G[name] = saved[name] end
    if not ok then error(err, 0) end
end

function tests.a_client_knows_another_players_eyes_from_the_server()
    inGame("client", function()
        local patient = character(7, false)
        T.eq(Eyes.anyBlind(patient), false, "nothing told yet")
        Eyes.tell(7, { traits = { [LEFT_BLIND] = true } })
        T.eq(Eyes.state(patient, "left"), Eyes.BLIND)
        T.eq(Eyes.state(patient, "right"), Eyes.HEALTHY)
        T.eq(BlindnessManager.isActive(patient), false)
        Eyes.tell(7, { traits = { [BORN] = true } })
        T.eq(BlindnessManager.isActive(patient), true, "blind from the start: the surgeon sees that too")
        T.eq(Eyes.anyBlind(patient), true)
        local own = character(7, true, "totalblindness:righteyelost")
        T.eq(Eyes.state(own, "right"), Eyes.LOST, "its own character: by the traits")
        T.eq(Eyes.state(own, "left"), Eyes.HEALTHY)
        Eyes.tell(7, { traits = {} })
        T.eq(Eyes.anyBlind(patient), false, "healed, or somebody new with the same online id")
    end)
end

function tests.whoever_enters_learns_about_everybody_and_everybody_about_them()
    inGame("server", function(world)
        EyeInfection.courseOf = function() return "held" end
        local newcomer, blind, infected = character(1, false, LEFT_BLIND), character(2, false, BORN),
            character(3, false, "totalblindness:righteyeinfected")
        world.online = { newcomer, blind, infected }
        EyesServer.onClientCommand("TotalBlindness", "echoXP", newcomer)
        EyesServer.onClientCommand("another mod", Eyes.COMMAND_ASK, newcomer)
        T.eq(#world.toClients, 0, "other commands")
        EyesServer.onClientCommand("TotalBlindness", Eyes.COMMAND_ASK, newcomer)
        T.eq(#world.toClients, 4)
        T.eq(world.toClients[1].to, newcomer)
        T.eq(world.toClients[1].args.id, 2)
        T.eq(world.toClients[1].args.traits[BORN], true)
        T.eq(world.toClients[1].args.course, nil)
        T.eq(world.toClients[2].args.course, "held", "the course of an infection")
        T.eq(world.toClients[3].to, nil, "about the newcomer: to all")
        T.eq(world.toClients[3].args.traits[LEFT_BLIND], true)
        T.eq(world.toClients[4].to, newcomer)
        T.eq(world.toClients[4].command, Eyes.COMMAND_ASK, "that was everybody")
        T.eq(world.toClients[4].args.id, 1)
        world.now = 500
        EyesServer.onClientCommand("TotalBlindness", Eyes.COMMAND_ASK, newcomer)
        T.eq(#world.toClients, 4, "asking all the time gets no answer")
        EyesServer.onClientCommand("TotalBlindness", Eyes.COMMAND_ASK, blind)
        T.eq(#world.toClients, 8, "somebody else does")
        world.now = 2000
        EyesServer.onClientCommand("TotalBlindness", Eyes.COMMAND_ASK, newcomer)
        T.eq(#world.toClients, 12, "asked again after the pause")
    end)
end

function tests.a_client_knows_from_the_server_that_the_drops_still_work()
    inGame("server", function(world)
        Eyes.onChange = EyesServer.publish
        local p, used = character(11, true, "totalblindness:righteyeinfected"), 0
        EyeInfection.applyDrops(p, { UseAndSync = function() used = used + 1 end })
        T.eq(used, 1)
        local record
        for _, sent in ipairs(world.toClients) do
            if sent.command == Eyes.COMMAND then record = sent.args end
        end
        T.eq(record ~= nil and record.dropsUntil, 100 + EyeInfection.DROPS_HOURS, "told at once")
        T.eq(record.course, EyeInfection.HELD)
        world.side, world.data = "client", {}
        T.eq(EyeInfection.dropsHours(character(12, true)), 0, "nothing told")
        Eyes.tell(11, record)
        world.hours = 102
        T.eq(EyeInfection.dropsHours(p), EyeInfection.DROPS_HOURS - 2)
        world.hours = 150
        T.eq(EyeInfection.dropsHours(p), 0, "they stopped working")
    end)
end

function tests.a_newcomer_asks_until_the_server_answers()
    inGame("client", function(world)
        local other, p = character(6, true), character(5, true)
        world.own, world.now = { other, p }, 100000
        ServerNews.update(1, p)
        T.eq(#world.toServer, 0, "nobody new")
        ServerNews.onPlayerCreated(1)
        ServerNews.update(0, other)
        ServerNews.update(1, p)
        ServerNews.update(1, p)
        T.eq(#world.toServer, 1)
        T.eq(world.toServer[1][3], Eyes.COMMAND_ASK)
        world.now = 103000
        ServerNews.update(1, p)
        T.eq(#world.toServer, 2, "no answer: the server did not know them yet")
        ServerNews.onServerCommand("TotalBlindness", Eyes.COMMAND, { id = 5, traits = {} })
        world.now = 106000
        ServerNews.update(1, p)
        T.eq(#world.toServer, 3, "news about them is not the answer")
        ServerNews.onServerCommand("TotalBlindness", Eyes.COMMAND_ASK, { id = 5 })
        world.now = 109000
        ServerNews.update(1, p)
        T.eq(#world.toServer, 3)
        world.side = "neither"
        ServerNews.onPlayerCreated(1)
        ServerNews.update(1, p)
        T.eq(#world.toServer, 3, "single player")
    end)
end

function tests.a_change_and_a_new_course_are_told_once()
    inGame("server", function(world)
        local course = "worse"
        EyeInfection.courseOf = function() return course end
        Eyes.onChange = EyesServer.publish
        local p = character(4, false)
        world.online = { p }
        EyesServer.everyMinute()
        T.eq(#world.toClients, 0, "nothing wrong with the eyes")
        Eyes.setInfected(p, "left", true)
        T.eq(#world.toClients, 1)
        T.eq(world.toClients[1].args.course, "worse")
        EyesServer.everyMinute()
        T.eq(#world.toClients, 1, "nothing new")
        course = "healing"
        EyesServer.everyMinute()
        EyesServer.everyMinute()
        T.eq(#world.toClients, 2)
        T.eq(world.toClients[2].args.course, "healing")
        world.side = "client"
        Eyes.tell(4, world.toClients[2].args)
        T.eq(Eyes.toldCourse(p), "healing", "its own client learns it too")
        T.eq(Eyes.toldCourse(character(99, true)), nil)
    end)
end

function tests.a_notice_from_the_server_is_shown_in_the_players_language()
    inGame("server", function(world)
        local p = character(5, true)
        Notice.bad(p, "IGUI_TotalBlindness_LeftEyeBlind")
        T.eq(#world.said, 0, "the server shows nothing itself")
        local sent = world.toClients[1]
        T.eq(sent.to, p)
        world.side, world.own = "client", { character(6, true), p }
        Lang.setChoice("UA")
        ServerNews.onServerCommand(sent.module, sent.command, sent.args)
        T.eq(world.said[1], "bad: " .. Lang.text("IGUI_TotalBlindness_LeftEyeBlind"))
        ServerNews.onServerCommand("another mod", sent.command, sent.args)
        ServerNews.onServerCommand(sent.module, sent.command, { id = 8, key = "IGUI_TotalBlindness_LeftEyeBlind" })
        T.eq(#world.said, 1, "not for this client's characters")
        ServerNews.onServerCommand(sent.module, Eyes.COMMAND, { id = 9, traits = { [LEFT_BLIND] = true } })
        T.eq(Eyes.state(character(9, false), "left"), Eyes.BLIND)
    end)
end

function tests.a_client_tells_of_a_fall_and_the_server_decides()
    inGame("client", function(world)
        local landed = 0
        EyeHazards.onLanding = function() landed = landed + 1 end
        local p = character(1, true)
        function p:isRunning() return true end
        function p:isBumpFall() return self.falling == true end
        function p:getBumpFallType() return "" end
        EyeHazardEvents.onPlayerUpdate(p)
        p.falling = true
        EyeHazardEvents.onPlayerUpdate(p)
        world.now = 2000
        EyeHazardEvents.onPlayerUpdate(p)
        T.eq(landed, 0, "a client never decides")
        T.eq(#world.toServer, 1)
        local command = world.toServer[1]
        world.side, world.now = "server", 10000
        EyeHazardEvents.onClientCommand(command[2], command[3], p)
        EyeHazardEvents.onClientCommand(command[2], command[3], p)
        T.eq(landed, 1, "nobody falls twice at once")
        world.now = 14000
        EyeHazardEvents.onClientCommand(command[2], "echoXP", p)
        T.eq(landed, 1)
        EyeHazardEvents.onClientCommand(command[2], command[3], p)
        T.eq(landed, 2)
        EyeHazards.forget(p)
    end)
end

function tests.the_server_watches_wounds_on_its_tick_and_forgets_the_dead_and_the_gone()
    inGame("server", function(world)
        local watchWounds, forget, seen, forgotten = EyeHazards.watchWounds, EyeInfection.forget, 0, 0
        EyeHazards.watchWounds = function(player)
            seen = seen + 1
            EyeHazards.onWeaponHit(nil, player, nil) -- as anything that is remembered about a character
        end
        EyeInfection.forget = function() forgotten = forgotten + 1 end
        local p, gone = character(1, false), character(2, false)
        world.online = { p, gone }
        EyeHazardEvents.onServerTick()
        T.eq(seen, 2)
        p.dead = true
        EyeHazardEvents.onServerTick()
        EyeHazardEvents.onServerTick()
        T.eq(seen, 4, "the living only")
        T.eq(forgotten, 1, "a death is dealt with once")
        T.eq(EyeHazards.isWatched(p), false)
        EyeHazards.forgetOthers({ [p] = true })
        T.eq(EyeHazards.isWatched(gone), false, "left the server")
        EyeHazards.watchWounds, EyeInfection.forget = watchWounds, forget
    end)
end

return tests
