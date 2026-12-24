---Total Blindness test kit (docs/testing.md, "Test save"): a helper for the in-game tests, switched on only in a test
---save's mods.txt and never shipped (tools/package.py packs Contents/mods only).
---The first time a save loads, it lays named bags on each player's square: a weapon of each of the look's 31 classes
---(design D17), a garment of each of its 22 classes (D11), what the mod adds to read, hear and inject, and tools for
---the own-sound echoes (D9). The loot window lists each bag by its name. Right-clicking the world opens
---"Total Blindness test": Echolocation's level, zombies at the clicked square (standing, knocked down, crawling), a car
---there with its key and a full tank, god mode, a serum and the injections counted for the character (design D18), the
---state of each eye (D19), and the sandbox options the test plan switches. Those change at once:
---the debug menu's sandbox editor sets only the Java option (SandboxOptions.set [bytecode]), and the mod reads
---SandboxVars, which follow it only after a reload.
---"Photos for the release" (docs/release-media.md) stages a shot at the clicked square, sends a click and saves clean
---frames with the game's own Core.TakeFullScreenshot(name) into Zomboid/Screenshots/ [bytecode: a name without ".."
---is used as given, under ZomboidFileSystem.getScreenshotDir()]. The interface is hidden for the shot with vanilla's
---ISUIHandler.setVisibleAllUI, which keeps the mod's picture: the mod shows its world layer again at once
---(WorldLayer), and before the UI it draws in OnPreUIDraw, which UIManager.render fires before it checks visibleAllUi
---[bytecode].
local TestKit = {}

local TAG = "[TotalBlindnessTestKit] "
local KEY = "TotalBlindnessTestKit" -- player modData: { bags = true once laid, god = god mode wanted }

local BAG_TYPE = "Base.Bag_DuffelBag"

TestKit.BAGS = {
    {
        name = "Test: weapons, one of each class (5d, 5h)",
        items = {
            -- TF 5h's own list first, then one of every other class (gen_looks.py WEAPON_RULES)
            "Base.HandAxe", "Base.Axe", "Base.Machete", "Base.Crowbar", "Base.Pan", "Base.Shovel", "Base.Shotgun",
            "Base.BaseballBat", "Base.Hammer", "Base.KitchenKnife", "Base.SpearCrafted", "Base.MetalPipe",
            "Base.Pistol", "Base.Revolver", "Base.HuntingRifle", "Base.AssaultRifle", "Base.Sledgehammer",
            "Base.PickAxe", "Base.Katana", "Base.MeatCleaver", "Base.ChairLeg", "Base.GuitarAcoustic",
            "Base.CanoePadel", "Base.GardenFork", "Base.Plank", "Base.TennisRacket", "Base.Rake", "Base.Screwdriver",
            "Base.Golfclub", "Base.Molotov", "Base.ClosedUmbrellaBlack",
            "Base.9mmClip", "Base.Bullets9mmBox", "Base.ShotgunShellsBox",
        },
    },
    {
        name = "Test: clothes, one of each class (5b)",
        items = {
            "Base.Trousers_Denim", "Base.Shorts_LongDenim", "Base.Boilersuit", "Base.Jumper_RoundNeck",
            "Base.HoodieDOWN_WhiteTINT", "Base.HoodieUP_WhiteTINT", "Base.Jacket_Black", "Base.Jacket_Padded",
            "Base.JacketLong_Random", "Base.Vest_HighViz", "Base.Apron_White", "Base.PonchoYellowDOWN",
            "Base.Bag_Schoolbag", "Base.Bag_BigHikingBag", "Base.Bag_DuffelBag", "Base.Bag_Satchel",
            "Base.Hat_BaseballCap", "Base.Hat_BaseballCap_Reverse", "Base.Hat_Cowboy", "Base.Hat_Army",
            "Base.Hat_CrashHelmetFULL", "Base.Hat_WoolyHat",
        },
    },
    {
        name = "Test: braille, audiobooks, serum, map (17-23, 27)",
        items = {
            "TotalBlindness.BrailleBookCarpentry1", "TotalBlindness.BrailleBookCarpentry2", "Base.BookCarpentry1",
            "Base.Magazine_Popular", "Base.CDplayer", "Base.Battery", "Base.Battery", "Base.Disc_Retail",
            "Base.Disc_Retail", "TotalBlindness.OpticNerveSerum", "TotalBlindness.OpticNerveSerum",
            "TotalBlindness.OpticNerveSerum", "Base.MuldraughMap",
            "Base.Scalpel", "Base.Tweezers", "Base.SutureNeedle", "Base.AlcoholWipes",
        },
        -- retail CDs recorded with these audiobooks (Audiobooks.ID_PREFIX .. skill), as vanilla's "DBG: Change
        -- recording" does (InvContextMedia.changeRecording)
        audiobooks = { "Carpentry", "Cooking" },
    },
    {
        name = "Test: hammer, nails, planks, saw (7a)",
        items = {
            "Base.Hammer", "Base.Saw", "Base.Sledgehammer",
            "Base.Plank", "Base.Plank", "Base.Plank", "Base.Plank", "Base.Plank", "Base.Plank",
            "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails",
            "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails", "Base.Nails",
        },
    },
}

---The sandbox options the test plan switches: the first value is the default (Settings.DEFAULTS).
TestKit.OPTIONS = {
    { name = "EchoClickCooldown", label = "Click: pause between clicks (6)", values = { 0.8, 2 } },
    { name = "EchoAutoMinInterval", label = "Automatic: shortest interval (10)", values = { 0.5, 3 } },
    { name = "EchoEngineRadius", label = "Running car: tiles around it (5f)", values = { 4, 1 } },
    { name = "SerumSuccessChance", label = "Serum: chance of success (21)", values = { 0.25, 1, 0 } },
    { name = "SerumGuaranteedAfter", label = "Serum: always works from injection (21)", values = { 2, 1, 0 } },
    { name = "SurgerySuccessChance", label = "Surgery: chance of success (27)", values = { 0.25, 1 } },
}

TestKit.LEVELS = { 0, 1, 2, 3, 5, 8, 10 }

local function say(player, text)
    print(TAG .. text)
    if player ~= nil and HaloTextHelper ~= nil then
        HaloTextHelper.addText(player, text)
    end
end

local function state(player)
    local data = player:getModData()
    data[KEY] = data[KEY] or {}
    return data[KEY]
end

-- Loaded and ready, as vanilla's own spawned guns (SpawnItems.lua).
local function loadGun(gun)
    if gun:getMagazineType() ~= nil then
        gun:setContainsClip(true)
    end
    gun:setRoundChambered(true)
    gun:setCurrentAmmoCount(gun:getMaxAmmo())
end

local function fillBag(container, spec)
    local missing = {}
    for _, fullType in ipairs(spec.items) do
        local item = container:AddItem(fullType)
        if item == nil then
            table.insert(missing, fullType)
        elseif instanceof(item, "HandWeapon") and item:isRanged() then
            loadGun(item)
        end
    end
    for _, skill in ipairs(spec.audiobooks or {}) do
        local id = "TotalBlindness.Audiobook." .. skill
        local media = getZomboidRadio():getRecordedMedia():getMediaData(id)
        local disc = container:AddItem("Base.Disc_Retail")
        if media ~= nil and disc ~= nil then
            disc:setRecordedMediaData(media)
        else
            table.insert(missing, id)
        end
    end
    return missing
end

---Lays the bags on the player's square.
---@param player IsoPlayer
function TestKit.layBags(player)
    local square = player:getCurrentSquare()
    if square == nil then
        say(player, "no square under the player; bags not laid")
        return false
    end
    for _, spec in ipairs(TestKit.BAGS) do
        local bag = square:AddWorldInventoryItem(BAG_TYPE, 0.5, 0.5, 0)
        if bag == nil then
            say(player, "could not lay " .. spec.name)
        else
            bag:setName(spec.name)
            bag:setCustomName(true)
            local missing = fillBag(bag:getItemContainer(), spec)
            if #missing > 0 then
                print(TAG .. spec.name .. ": not created: " .. table.concat(missing, ", "))
            end
        end
    end
    say(player, #TestKit.BAGS .. " test bags at your feet (loot window)")
    print(TAG .. "bags laid at " .. square:getX() .. "," .. square:getY() .. "," .. square:getZ())
    return true
end

function TestKit.setGod(player, on)
    player:setGodMod(on)
    state(player).god = on
    say(player, "god mode " .. (on and "on" or "off"))
end

-- As vanilla's debug stats panel (ISStatsAndBody). Returns the level before, or nil without the perk.
local function setPerkLevel(player, level)
    local perk = Perks and Perks.Echolocation
    if perk == nil then
        return nil
    end
    local before = player:getPerkLevel(perk)
    player:setPerkLevelDebug(perk, level)
    player:getXp():setXPToLevel(perk, level)
    return before
end
TestKit.setPerkLevel = setPerkLevel -- the director (TotalBlindnessDirector.lua) raises it for its scenes too

function TestKit.setLevel(player, level)
    if setPerkLevel(player, level) == nil then
        say(player, "Perks.Echolocation is missing")
        return
    end
    say(player, "Echolocation " .. level)
end

function TestKit.option(name)
    local vars = SandboxVars and SandboxVars.TotalBlindness
    return vars and vars[name]
end

function TestKit.setOption(player, name, value)
    local ok, err = pcall(function()
        getSandboxOptions():set("TotalBlindness." .. name, value)
    end)
    if not ok then
        print(TAG .. "sandbox option " .. name .. " not saved: " .. tostring(err))
    end
    SandboxVars.TotalBlindness = SandboxVars.TotalBlindness or {}
    SandboxVars.TotalBlindness[name] = value
    say(player, name .. " = " .. tostring(value))
end

-- The mod's own serum module (design D18): the injections it counts for this character, in world ModData.
local function serumModule()
    local ok, Serum = pcall(require, "TotalBlindness/Serum")
    return ok and type(Serum) == "table" and Serum.tries ~= nil and Serum or nil
end

function TestKit.forgetInjections(player)
    local Serum = serumModule()
    if Serum == nil then
        say(player, "the mod's serum module has no injection count")
        return
    end
    Serum.setTries(player, 0)
    say(player, "serum injections forgotten")
end

function TestKit.giveSerum(player)
    player:getInventory():AddItem("TotalBlindness.OpticNerveSerum")
    say(player, "a serum in your inventory")
end

-- The state of each eye (design D19), changed as the game's events change it: through the mod's own module.
local EYE_SETS = {
    { label = "Left eye: blind", left = "blind" },
    { label = "Left eye: lost", left = "lost" },
    { label = "Right eye: blind", right = "blind" },
    { label = "Right eye: lost", right = "lost" },
    { label = "Both blind", left = "blind", right = "blind" },
    { label = "Both lost", left = "lost", right = "lost" },
    { label = "Left lost, right blind", left = "lost", right = "blind" },
    { label = "Left eye: infected", infect = "left" },
    { label = "Right eye: infected", infect = "right" },
    { label = "Left eye: healthy", left = "healthy" },
    { label = "Right eye: healthy", right = "healthy" },
    { label = "Both healthy", left = "healthy", right = "healthy" },
}

local function eyesModule()
    local ok, Eyes = pcall(require, "TotalBlindness/Eyes")
    return ok and type(Eyes) == "table" and Eyes.set ~= nil and Eyes or nil
end

local function eyesNow(Eyes, player)
    local function one(side)
        return side .. " " .. (Eyes.infected ~= nil and Eyes.infected(player, side) and "infected" or Eyes.state(player, side))
    end
    return one(Eyes.LEFT) .. ", " .. one(Eyes.RIGHT)
end

function TestKit.setEyes(player, spec)
    local Eyes = eyesModule()
    if Eyes == nil then
        say(player, "the mod's eyes module is missing")
        return
    end
    for _, side in ipairs(Eyes.SIDES) do
        if spec[side] ~= nil then
            Eyes.set(player, side, spec[side])
            if spec[side] == "healthy" and Eyes.setInfected ~= nil then
                Eyes.setInfected(player, side, false)
            end
        end
    end
    if spec.infect ~= nil then
        Eyes.set(player, spec.infect, "healthy")
        TestKit.modModule("EyeInfection").infect(player, spec.infect)
    end
    say(player, "eyes: " .. eyesNow(Eyes, player))
end

-- addZombiesInOutfit's arguments as vanilla's horde spawner passes them (ISSpawnHordeUI:onSpawn). Returns the
-- ArrayList of the zombies it made [bytecode: every overload returns one], which the director removes again.
local function addZombie(square, knockedDown, crawler)
    return addZombiesInOutfit(square:getX(), square:getY(), square:getZ(), 1, nil, nil, crawler, false, false,
        knockedDown, false, false, 1, false, 0, false, false)
end
TestKit.addZombie = addZombie

function TestKit.spawnZombies(player, square, count, knockedDown, crawler)
    for _ = 1, count do
        addZombie(square, knockedDown, crawler)
    end
    say(player, count .. (crawler and " crawler" or (knockedDown and " knocked-down zombie" or " zombie"))
        .. (count > 1 and "s" or ""))
end

-- As vanilla's scenarios and getKey/repair commands (Trailer3Scenario_Building, VehicleCommands).
-- quiet: no halo text over the character (photos), the log only.
function TestKit.spawnCar(player, square, quiet)
    local car = addVehicleDebug("Base.CarNormal", IsoDirections.N, nil, square)
    if car == nil then
        if quiet then
            print(TAG .. "no car: the square is taken")
        else
            say(player, "no car: the square is taken")
        end
        return
    end
    car:repair()
    local tank = car:getPartById("GasTank")
    if tank ~= nil then
        tank:setContainerContentAmount(tank:getContainerCapacity())
    end
    local battery = car:getPartById("Battery")
    if battery ~= nil and battery:getInventoryItem() ~= nil then
        battery:getInventoryItem():setUsedDelta(1)
    end
    player:getInventory():AddItem(car:createVehicleKey())
    if quiet then
        print(TAG .. "car here, its key in your inventory")
    else
        say(player, "car here, its key in your inventory")
    end
end

-- Photos for the release (docs/release-media.md). Each preset: what to stage at the clicked square (zombies, a car),
-- how long to wait, whether to click (and click again), and the frames to save. A still is taken once the wave has
-- reached its full range; a burst (`before`) starts just before the click so a GIF shows it from black to the fade.
-- S9 (traits) and S10 (sandbox page) are menus outside the world: take those with Cmd+Shift+4.
TestKit.PHOTOS = {
    { id = "s1-room", label = "S1 room: a click, the shot", pulse = true },
    { id = "s2-street", label = "S2 street: a car where you clicked, a click, the shot", car = true, pulse = true },
    { id = "s3-zombies", label = "S3 zombies: 4 where you clicked, a click, the shot", zombies = 4, wait = 1500,
      pulse = true },
    { id = "s4-self", label = "S4 yourself (zoom in first): a click, the shot", pulse = true },
    { id = "s5-hearing", label = "S5 hearing: 3 zombies where you clicked (behind a wall), 3 shots, no click",
      zombies = 3, wait = 3000, shots = 3, every = 1000 },
    { id = "s6-memory", label = "S6 memory (walk the house 5-6 times first): the shot, no click" },
    { id = "s7-fight", label = "S7 fight: in 2 s, 12 shots over 3 s while you hit", wait = 2000, shots = 12,
      every = 250 },
    { id = "s8-reading", label = "S8 reading (open the inventory first): the shot with the interface", keepUI = true },
}

TestKit.BURSTS = {
    { id = "g1-click", label = "G1 one click: 4 s of frames", wait = 800, pulse = true, before = 300, shots = 40,
      every = 100 },
    { id = "g2-frozen", label = "G2 frozen: 3 zombies where you clicked, two clicks 3 s apart, 7 s of frames",
      zombies = 3, wait = 1500, pulse = true, second = 3000, before = 300, shots = 56, every = 125 },
    { id = "g3-hearing", label = "G3 hearing: 3 zombies where you clicked, 5 s of frames, no click", zombies = 3,
      wait = 2000, shots = 40, every = 125 },
}

local SPREAD = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 1 } }
local PHOTO_LEVEL = 10 -- Echolocation for every shot: the widest wave (16 tiles by default)

local photoJobs = {}   -- { at = ms, run = function }, run by onTick in time order
local photoSession = nil

local function modModule(name)
    local ok, module = pcall(require, "TotalBlindness/" .. name)
    return ok and type(module) == "table" and module or nil
end
TestKit.modModule = modModule

---Whether a photo preset is running (the director waits for it, and the photo mode for a scene).
function TestKit.photosRunning()
    return photoSession ~= nil
end

local function later(ms, run)
    table.insert(photoJobs, { at = getTimestampMs() + ms, run = run })
end

local function pad3(n)
    if n < 10 then
        return "00" .. tostring(n)
    elseif n < 100 then
        return "0" .. tostring(n)
    end
    return tostring(n)
end

-- How long the wave takes to reach its full range (Pulse.growMs), in ms; 1 s when the mod can't tell.
local function waveMs(player)
    local Skill, Settings = modModule("EcholocationSkill"), modModule("Settings")
    if Skill == nil or Settings == nil then
        return 1000
    end
    local ok, ms = pcall(function()
        return Skill.range(player) / Settings.get("EchoWaveSpeed") * 1000
    end)
    return ok and type(ms) == "number" and ms or 1000
end

-- Hides the interface, the mod's debug numbers and automatic clicks for the shot; finishPhotos puts them back,
-- with the Echolocation level takePhotos raised.
local function beginPhotos()
    if photoSession == nil then
        return
    end
    local player, keepUI = photoSession.player, photoSession.keepUI
    local Controller, Config = modModule("EcholocationController"), modModule("Config")
    local index = player:getPlayerNum()
    if Controller ~= nil then
        photoSession.auto = Controller.isAutomatic(index)
        Controller.setAutomatic(index, false)
    end
    if Config ~= nil then
        photoSession.config = Config
        photoSession.overlay = Config.debugOverlay
        Config.debugOverlay = false
    end
    if not keepUI then
        ISUIHandler.setVisibleAllUI(false)
        photoSession.hidden = true
    end
end

local function finishPhotos()
    local session = photoSession
    if session == nil then
        return
    end
    photoSession = nil
    if session.hidden then
        ISUIHandler.setVisibleAllUI(true)
    end
    if session.level ~= nil and session.level ~= PHOTO_LEVEL then
        setPerkLevel(session.player, session.level)
    end
    if session.config ~= nil then
        session.config.debugOverlay = session.overlay
    end
    local Controller = modModule("EcholocationController")
    if Controller ~= nil and session.auto ~= nil then
        Controller.setAutomatic(session.player:getPlayerNum(), session.auto)
    end
    local first = session.saved[1]
    say(session.player, #session.saved .. (#session.saved == 1 and " photo" or " photos") .. " in Zomboid/Screenshots"
        .. (first and (": " .. first .. (#session.saved > 1 and " ..." or "")) or ""))
end

local function shoot(name)
    getCore():TakeFullScreenshot(name)
    if photoSession ~= nil then
        table.insert(photoSession.saved, name)
    end
    print(TAG .. "photo " .. name)
end

local function pulse(player)
    local Controller = modModule("EcholocationController")
    if Controller ~= nil then
        Controller.pulse(player, false)
    else
        print(TAG .. "photo: the mod's EcholocationController is missing, no click")
    end
end

local function stage(player, square, spec)
    if spec.car then
        TestKit.spawnCar(player, square, true)
    end
    local cell = getCell()
    for i = 1, spec.zombies or 0 do
        local offset = SPREAD[(i - 1) % #SPREAD + 1]
        local spot = cell and cell:getGridSquare(square:getX() + offset[1], square:getY() + offset[2], square:getZ())
        addZombie(spot or square, false, false)
    end
end

---Runs one photo preset or burst at the clicked square.
function TestKit.takePhotos(player, square, spec)
    if photoSession ~= nil then
        say(player, "photos still running")
        return
    end
    if TestKit.sceneRunning ~= nil and TestKit.sceneRunning() then
        say(player, "a trailer scene is running")
        return
    end
    -- the widest picture for the shot; finishPhotos gives the character their level back. Raised before the wave's
    -- timing below is worked out, which depends on it.
    photoSession = { player = player, keepUI = spec.keepUI, saved = {} }
    photoSession.level = setPerkLevel(player, PHOTO_LEVEL)
    if spec.zombies or spec.car then
        stage(player, square, spec)
    end
    local stamp = tostring(math.floor(getTimestampMs() / 1000) % 1000000)
    local shots, every = spec.shots or 1, spec.every or 0
    local start = math.max(300, spec.wait or 300) -- the context menu is closed by then
    local ready = 450                                -- the interface is hidden at 250 ms; a frame later it is gone
    local first = start
    later(250, beginPhotos)
    if spec.pulse then
        later(start, function() pulse(player) end)
        if spec.second then
            later(start + spec.second, function() pulse(player) end)
        end
        if spec.before then
            first = start - spec.before
        else
            first = start + waveMs(player) + 250
        end
    end
    first = math.max(ready, first)
    for i = 1, shots do
        local name = spec.id .. "-" .. stamp .. (shots > 1 and ("-" .. pad3(i)) or "") .. ".png"
        later(first + (i - 1) * every, function() shoot(name) end)
    end
    later(first + (shots - 1) * every + 400, finishPhotos)
    print(TAG .. "photos " .. spec.id .. ": " .. shots .. " frame(s) from " .. tostring(math.floor(first)) .. " ms")
end

local function onTick()
    if #photoJobs == 0 then
        return
    end
    local now = getTimestampMs()
    local due = {}
    local i = 1
    while i <= #photoJobs do
        if now >= photoJobs[i].at then
            table.insert(due, table.remove(photoJobs, i))
        else
            i = i + 1
        end
    end
    table.sort(due, function(a, b) return a.at < b.at end)
    for _, job in ipairs(due) do
        local ok, err = pcall(job.run)
        if not ok then
            print(TAG .. "photo step failed: " .. tostring(err))
            finishPhotos()
        end
    end
end

local function clickedSquare(player, worldobjects)
    local object = worldobjects and worldobjects[1]
    return object ~= nil and object:getSquare() or player:getCurrentSquare()
end

local function number(value)
    if type(value) ~= "number" or value == math.floor(value) then
        return tostring(value)
    end
    local text = string.gsub(string.format("%.2f", value), "0+$", "")
    return text
end

local function subMenu(context, title)
    local option = context:addOption(title, nil, nil)
    local menu = ISContextMenu:getNew(context)
    context:addSubMenu(option, menu)
    return menu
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
    local menu = subMenu(context, "Total Blindness test")

    local perk = Perks and Perks.Echolocation
    local now = perk and player:getPerkLevel(perk)
    local levels = subMenu(menu, "Echolocation level" .. (now and (": " .. now) or ""))
    for _, level in ipairs(TestKit.LEVELS) do
        levels:addOption(tostring(level) .. (level == now and "  (now)" or ""), player, TestKit.setLevel, level)
    end

    if square ~= nil then
        local zombies = subMenu(menu, "Zombies here")
        zombies:addOption("One", player, TestKit.spawnZombies, square, 1, false, false)
        zombies:addOption("Two (5e: two at once)", player, TestKit.spawnZombies, square, 2, false, false)
        zombies:addOption("One knocked down (5h: it gets up)", player, TestKit.spawnZombies, square, 1, true, false)
        zombies:addOption("One crawler (stays down)", player, TestKit.spawnZombies, square, 1, false, true)
        menu:addOption("Car here, key and full tank (5f)", player, TestKit.spawnCar, square)
    end

    menu:addOption("God mode: " .. (player:isGodMod() and "on, turn off" or "off, turn on"), player, TestKit.setGod,
        not player:isGodMod())

    local Serum = serumModule()
    local serum = subMenu(menu, "Serum (21)" .. (Serum and (": " .. Serum.tries(player) .. " injections so far") or ""))
    serum:addOption("One in my inventory", player, TestKit.giveSerum)
    serum:addOption("Forget my injections", player, TestKit.forgetInjections)

    local Eyes = eyesModule()
    if Eyes ~= nil then
        local eyes = subMenu(menu, "Eyes: " .. eyesNow(Eyes, player))
        for _, spec in ipairs(EYE_SETS) do
            eyes:addOption(spec.label, player, TestKit.setEyes, spec)
        end
    end

    local options = subMenu(menu, "Sandbox, at once")
    for _, spec in ipairs(TestKit.OPTIONS) do
        local current = TestKit.option(spec.name)
        local values = subMenu(options, spec.label .. ": " .. number(current))
        for i, value in ipairs(spec.values) do
            values:addOption(number(value) .. (i == 1 and "  (default)" or "") .. (value == current and "  (now)" or ""),
                player, TestKit.setOption, spec.name, value)
        end
    end

    menu:addOption("Lay the test bags again", player, TestKit.layBags)

    if square ~= nil then
        local photos = subMenu(menu, "Photos for the release")
        for _, spec in ipairs(TestKit.PHOTOS) do
            photos:addOption(spec.label, player, TestKit.takePhotos, square, spec)
        end
        local bursts = subMenu(photos, "GIF frames")
        for _, spec in ipairs(TestKit.BURSTS) do
            bursts:addOption(spec.label, player, TestKit.takePhotos, square, spec)
        end
    end
end

local function onGameStart()
    for i = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(i)
        if player ~= nil and not player:isDead() then
            local data = state(player)
            if data.god == nil then
                data.god = true
            end
            player:setGodMod(data.god)
            if not data.bags then
                data.bags = TestKit.layBags(player)
            end
            print(TAG .. "player " .. i .. ": god mode " .. tostring(data.god) .. ", bags laid " .. tostring(data.bags))
        end
    end
end

Events.OnGameStart.Add(onGameStart)
Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)
Events.OnTick.Add(onTick)
print(TAG .. "loaded")

return TestKit
