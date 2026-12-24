-- Each eye of a character (Eyes, design D19), blindness from it (BlindnessManager) and the health panel's lines.
local Eyes = require("TotalBlindness/Eyes")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local HealthPanelEyes = require("TotalBlindness/HealthPanelEyes")
local Strings = require("TotalBlindness/Strings")
local Lang = require("TotalBlindness/Lang")

local tests = {}
local BORN = "totalblindness:totalblindness"

local function character(...)
    local traits = {}
    for i = 1, select("#", ...) do traits[select(i, ...)] = true end
    local player = {}
    function player:getUsername() return "dom" end
    function player:hasTrait(trait) return traits[trait] == true end
    function player:getCharacterTraits()
        return { add = function(_, trait) traits[trait] = true end, remove = function(_, trait) traits[trait] = nil end }
    end
    return player, traits
end

local function count(traits)
    local n = 0
    for _ in pairs(traits) do n = n + 1 end
    return n
end

local function synced(fn)
    local saved, sent = sendSyncPlayerFields, 0
    sendSyncPlayerFields = function(_, flags)
        T.eq(flags, 2, "the traits only")
        sent = sent + 1
    end
    local ok, err = pcall(fn, function() return sent end)
    sendSyncPlayerFields = saved
    if not ok then error(err, 0) end
end

function tests.a_character_without_our_traits_sees_with_both_eyes()
    local player = character("base:keenhearing")
    T.eq(Eyes.state(player, Eyes.LEFT), Eyes.HEALTHY)
    T.eq(Eyes.state(player, Eyes.RIGHT), Eyes.HEALTHY)
    T.eq(BlindnessManager.isActive(player), false)
    T.eq(Eyes.anyBlind(player), false, "nothing for the serum")
end

function tests.the_starting_trait_is_both_eyes_blind_and_adds_no_injury()
    local player = character(BORN)
    T.eq(Eyes.state(player, Eyes.LEFT), Eyes.BLIND)
    T.eq(Eyes.state(player, Eyes.RIGHT), Eyes.BLIND)
    T.eq(Eyes.injury(player, Eyes.LEFT), nil, "not hurt in the game")
    T.eq(BlindnessManager.isActive(player), true, "as before")
end

function tests.one_eye_out_is_not_total_blindness_and_the_second_makes_it()
    synced(function(sent)
        local player, traits = character()
        T.eq(Eyes.set(player, Eyes.LEFT, Eyes.LOST), true)
        T.eq(Eyes.state(player, Eyes.LEFT), Eyes.LOST)
        T.eq(Eyes.state(player, Eyes.RIGHT), Eyes.HEALTHY)
        T.eq(BlindnessManager.isActive(player), false, "one eye still sees")
        T.eq(Eyes.set(player, Eyes.LEFT, Eyes.LOST), false, "no change")
        T.eq(sent(), 1, "sent once per change")
        Eyes.set(player, Eyes.RIGHT, Eyes.BLIND)
        T.eq(BlindnessManager.isActive(player), true, "the second eye: total blindness")
        T.eq(count(traits), 2, "one trait per eye")
        Eyes.set(player, Eyes.RIGHT, Eyes.LOST)
        T.eq(Eyes.state(player, Eyes.RIGHT), Eyes.LOST, "a blind eye can be put in another state")
        T.eq(count(traits), 2, "the old trait is gone")
        Eyes.set(player, Eyes.LEFT, Eyes.HEALTHY)
        T.eq(BlindnessManager.isActive(player), false, "one eye back is enough to see")
    end)
end

function tests.changing_an_eye_of_someone_blind_from_the_start_keeps_the_other_blind()
    synced(function()
        local player, traits = character(BORN)
        Eyes.set(player, Eyes.LEFT, Eyes.HEALTHY)
        T.eq(traits[BORN], nil, "their eyes are kept one by one now")
        T.eq(Eyes.state(player, Eyes.LEFT), Eyes.HEALTHY)
        T.eq(Eyes.state(player, Eyes.RIGHT), Eyes.BLIND)
        T.eq(BlindnessManager.isActive(player), false)
    end)
end

function tests.a_cure_reaches_blind_eyes_and_never_a_lost_one()
    synced(function(sent)
        local born, bornTraits = character(BORN)
        T.eq(Eyes.restoreSight(born), 2)
        T.eq(count(bornTraits), 0, "as the cure worked before")
        local mixed = character()
        Eyes.set(mixed, Eyes.LEFT, Eyes.LOST)
        Eyes.set(mixed, Eyes.RIGHT, Eyes.BLIND)
        T.eq(Eyes.anyBlind(mixed), true)
        T.eq(Eyes.restoreSight(mixed), 1)
        T.eq(Eyes.state(mixed, Eyes.LEFT), Eyes.LOST, "gone is gone")
        T.eq(Eyes.state(mixed, Eyes.RIGHT), Eyes.HEALTHY)
        T.eq(BlindnessManager.isActive(mixed), false)
        T.eq(Eyes.anyBlind(mixed), false, "no dose for a lost eye")
        local before = sent()
        T.eq(Eyes.restoreSight(mixed), 0)
        T.eq(sent(), before, "nothing changed, nothing sent")
    end)
end

function tests.the_health_panel_lists_hurt_eyes_only()
    synced(function()
        Lang.setChoice("EN")
        T.eq(#HealthPanelEyes.lines(character(BORN)), 0, "the starting trait adds no lines")
        local player = character()
        T.eq(#HealthPanelEyes.lines(player), 0)
        Eyes.set(player, Eyes.RIGHT, Eyes.BLIND)
        Eyes.set(player, Eyes.LEFT, Eyes.LOST)
        local lines = HealthPanelEyes.lines(player)
        T.eq(lines[1], "- " .. Strings.EN.IGUI_TotalBlindness_LeftEyeLost, "left first")
        T.eq(lines[2], "- " .. Strings.EN.IGUI_TotalBlindness_RightEyeBlind)
        Lang.reset()
    end)
end

function tests.head_joins_the_listed_parts_in_vanillas_order_once()
    local function same(part) return part end
    local function joined(parts) return table.concat(HealthPanelEyes.withHead(parts, 8, same), ",") end
    T.eq(joined({}), "8", "nothing else is hurt")
    T.eq(joined({ 0, 5 }), "0,5,8")
    T.eq(joined({ 0, 12 }), "0,8,12")
    T.eq(joined({ 0, 8, 12 }), "0,8,12", "already listed")
end

function tests.the_panels_methods_are_wrapped_and_a_failure_leaves_vanillas()
    synced(function()
        local saved = { panel = ISHealthPanel, box = ISHealthBodyPartListBox, types = BodyPartType, client = isClient,
            text = getTextManager, font = UIFont }
        local head = { getType = function() return 8 end }
        local hand = { getType = function() return 0 end }
        BodyPartType = { Head = 8, ToIndex = function(kind) return kind end }
        isClient = function() return false end
        getTextManager = function() return { getFontHeight = function() return 20 end } end
        UIFont = { Small = "small" }
        ISHealthPanel = { getDamagedParts = function() return { hand } end }
        ISHealthBodyPartListBox = { doDrawItem = function(_, y) return y + 25 end }
        HealthPanelEyes.install()
        local player = character()
        function player:getBodyDamage() return { getBodyPart = function() return head end } end
        local panel = { getPatient = function() return player end }
        T.eq(#ISHealthPanel.getDamagedParts(panel), 1, "healthy eyes: vanilla's list")
        Eyes.set(player, Eyes.LEFT, Eyes.LOST)
        T.eq(ISHealthPanel.getDamagedParts(panel)[2], head, "Head is listed for the eye")
        local drawn = {}
        local box = { parent = panel, drawText = function(_, text, x, y) drawn[#drawn + 1] = { text, x, y } end }
        T.eq(ISHealthBodyPartListBox.doDrawItem(box, 100, { item = { bodyPart = hand } }), 125, "another part: as it was")
        T.eq(ISHealthBodyPartListBox.doDrawItem(box, 100, { item = { bodyPart = head } }), 145, "one line higher")
        T.eq(#drawn, 1)
        T.eq(drawn[1][3], 120, "right under vanilla's last line")
        panel.getPatient = function() error("no patient") end
        T.eq(ISHealthBodyPartListBox.doDrawItem(box, 100, { item = { bodyPart = head } }), 125, "vanilla's own height")
        ISHealthPanel, ISHealthBodyPartListBox, BodyPartType, isClient, getTextManager, UIFont =
            saved.panel, saved.box, saved.types, saved.client, saved.text, saved.font
    end)
end

return tests
