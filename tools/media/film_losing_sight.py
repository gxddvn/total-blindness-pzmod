#!/usr/bin/env python3
"""Films the clips of the "losing sight" trailer through tools/pzbridge: no hands, nothing on the screen.

usage: python3 tools/pzbridge/pz.py up --film --language EN && python3 tools/pzbridge/pz.py world --at 11930 6890 0
       python3 tools/media/film_losing_sight.py claw one-eye fall harvest surgery
The clips land in ~/Zomboid-bridge/Films/<name>.mp4; tools/media/trailer-losing-sight.json cuts them together.
"""
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "pzbridge"))
import pz  # noqa: E402

STREET = (11930, 6890)  # West Point: a corner with a tree, hedges and benches
PAVEMENT = (11928, 6893)  # beside it, free to walk along x: the keys S and D together
PREPARE = """
    local p, eyes = getPlayer(), require("TotalBlindness/Eyes")
    ISTimedActionQueue.clear(p)
    if p:isSitOnGround() then p:setVariable("forceGetUp", true) end
    local eye = require("TotalBlindness/Transplant").EYE_IN_CONTAINER
    while p:getInventory():getFirstTypeRecurse(eye) do
        p:getInventory():Remove(p:getInventory():getFirstTypeRecurse(eye))
    end
    ISUIHandler.setVisibleAllUI(false)
    getClimateManager():getClimateFloat(5):setEnableOverride(true) -- fog
    getClimateManager():getClimateFloat(5):setOverride(0, 1)
    getGameTime():setTimeOfDay(13)
    p:setGodMod(true)
    p:setInvisible(false)
    p:getBodyDamage():RestoreToFullHealth()
    p:setPerkLevelDebug(Perks.FromString("Echolocation"), 10)
    p:setPerkLevelDebug(Perks.Doctor, 10)
    local own = SandboxVars.TotalBlindness
    own.EyeChanceZombie, own.EyeChanceFall, own.EyeChanceBoth, own.TransplantSuccessChance = 1, 1, 0, 1
    local zombies = getCell():getZombieList()
    for i = zombies:size() - 1, 0, -1 do
        local z = zombies:get(i)
        z:removeFromWorld()
        z:removeFromSquare()
    end
    for dx = -12, 12 do
        for dy = -12, 12 do
            local square = getCell():getGridSquare(p:getX() + dx, p:getY() + dy, 0)
            local body = square and square:getDeadBody()
            if body then square:removeCorpse(body, false) end
            local glass = square and square:getBrokenGlass()
            if glass then square:transmitRemoveItemFromSquare(glass) end
        end
    end
    eyes.set(p, "left", LEFT)
    eyes.set(p, "right", RIGHT)
"""
ZOMBIE = """
    local p = getPlayer()
    local made = addZombiesInOutfit(math.floor(p:getX()) + DX, math.floor(p:getY()) + DY, 0, 1, OUTFIT, nil, false, false,
        false, false, false, false, 1, false, 0, false, false)
    local z = made:get(0)
    z:setUseless(USELESS)
    FILM = FILM or {}
    table.insert(FILM, z)
"""


def lua(code, **values):
    for name, value in values.items():
        code = code.replace(name, pz.lua_value(value))
    return pz.ask("lua", code)


def look(x, y):
    pz.ask(f"mouse {x} {y}")


def key(name, how="tap"):
    pz.ask(f"key {name} {how}")


def along(how):
    """Down the pavement: to the lower right of the picture."""
    key("s", how)
    key("d", how)


def stage(left="healthy", right="healthy", at=STREET, zoom=0.75):
    """The place as every clip begins: tidy, seen all around, the eyes as asked."""
    lua(f"getPlayer():teleportTo({at[0]}.5, {at[1]}.5, 0) FILM = {{}}")
    time.sleep(1.5)
    lua(PREPARE, LEFT="healthy", RIGHT="healthy")
    for _ in range(6):  # a step at a time: the next one counts from the zoom the game has reached
        if lua(f"local d = getCore():getZoom(0) - {zoom} if d ~= 0 then getCore():doZoomScroll(0, d > 0 and -1 or 1) end return d == 0") == "true":
            break
        time.sleep(0.3)
    time.sleep(1)
    pz.ask("button right down")
    for x, y in ((1800, 540), (1700, 1000), (960, 1000), (200, 1000), (100, 540), (200, 80), (960, 60), (1300, 300),
                 (1700, 80), (1800, 540)):  # what was never seen is black
        look(x, y)
        time.sleep(0.3)
    pz.ask("button right up")
    lua('local e, p = require("TotalBlindness/Eyes"), getPlayer() e.set(p, "left", LEFT) e.set(p, "right", RIGHT)',
        LEFT=left, RIGHT=right)


def zombie(dx, dy, useless=False, outfit="Generic01"):
    lua(ZOMBIE, DX=dx, DY=dy, USELESS=useless, OUTFIT=outfit)


def claw():
    """A walk down the street; a zombie comes, strikes, and half of the world is gone: the left one, as in the clips
    after it (the game picks the side)."""
    for _ in range(4):
        claw_take()
        if lua('return require("TotalBlindness/Eyes").state(getPlayer(), "left")') != "healthy":
            break


def claw_take():
    stage(at=PAVEMENT, zoom=0.5)
    zombie(9, 0)
    look(1910, 1070)
    pz.record("claw")
    lua("getPlayer():setGodMod(false) FILM[1]:pathToCharacter(getPlayer())")
    along("down")
    time.sleep(1.5)
    along("up")
    for _ in range(60):
        near = lua("local a, b = FILM[1], getPlayer() return math.sqrt((a:getX()-b:getX())^2 + (a:getY()-b:getY())^2)")
        if float(near) < 1.3:
            break
        time.sleep(0.1)
    time.sleep(0.5)
    lua("""local p = getPlayer() p:setAttackedBy(FILM[1])
        p:getBodyDamage():getBodyPart(BodyPartType.Head):setScratched(true, true)""")
    time.sleep(0.3)
    lua("getPlayer():setGodMod(true)")
    time.sleep(3.5)
    print(pz.cut())


def one_eye():
    """Turning with one eye: who stands in the dark is seen only when faced."""
    stage(left="lost")
    for dx, dy in ((5, -1), (3, -4), (-2, -5), (-5, 1), (2, 5)):
        zombie(dx, dy, useless=True)
    pz.ask("button right down")
    look(1500, 900)
    time.sleep(1)
    pz.record("one-eye")
    for i in range(110):
        x = 1500 - i * 11
        look(x, 900 - i * 7 if i < 90 else 270)
        time.sleep(0.045)
    time.sleep(0.8)
    print(pz.cut())
    pz.ask("button right up")


def fall():
    """Running with one eye, a fall on broken glass, black; then the click and the echo."""
    stage(left="lost", at=PAVEMENT, zoom=0.5)
    look(1910, 1070)
    pz.record("fall")
    lua("getPlayer():setGodMod(false)")
    key("shift", "down")
    along("down")
    time.sleep(1.3)
    lua("""local step = require("TotalBlindnessScenarios").Steps.trip
        step.start({ on = "glass" }, { player = getPlayer() })""")
    time.sleep(0.5)
    along("up")
    key("shift", "up")
    time.sleep(3.2)
    lua("getPlayer():setGodMod(true)")
    key("z")
    time.sleep(4.5)
    print(pz.cut())


def echo():
    """Blind: every click draws the street and who is coming."""
    stage(left="lost", right="lost", at=PAVEMENT)
    zombie(9, 1)
    look(1910, 1070)
    pz.record("echo")
    key("z")
    time.sleep(1.2)
    lua("FILM[1]:pathToCharacter(getPlayer())")
    for _ in range(3):
        along("down")
        time.sleep(0.7)
        along("up")
        key("z")
        time.sleep(1.3)
    print(pz.cut())


def corpse():
    """A zombie's body in front of the character, and what cutting an eye out takes."""
    zombie(1, 0, useless=True)
    time.sleep(0.4)
    lua("FILM[1]:Kill(getPlayer())")
    for _ in range(40):
        time.sleep(0.2)
        if lua("""for dx = -2, 2 do for dy = -2, 2 do
                    local square = getCell():getGridSquare(getPlayer():getX() + dx, getPlayer():getY() + dy, 0)
                    if square:getDeadBody() then BODY = square:getDeadBody() return true end
                end end return false""") == "true":
            return
    raise SystemExit("the zombie left no body")


def harvest():
    """One eye left: cutting another one out of a zombie."""
    stage(left="lost", at=(11938, 6893), zoom=0.5)
    corpse()
    look(1910, 1070)
    pz.record("harvest")
    lua("""local transplant, p = require("TotalBlindness/Transplant"), getPlayer()
        p:getInventory():AddItem(transplant.SPOON)
        p:getInventory():AddItem(transplant.CONTAINER)
        ISTimedActionQueue.add(TBHarvestEyeAction:new(p, BODY))""")
    for _ in range(60):
        time.sleep(0.25)
        if lua("""return getPlayer():getInventory():getCountTypeRecurse(
                require("TotalBlindness/Transplant").EYE_IN_CONTAINER) > 0""") == "true":
            break
    else:
        print("no eye was cut out")
    time.sleep(1)
    print(pz.cut())


def surgery():
    """Another survivor puts the eye in, and the dark half is gone."""
    stage(left="lost", at=(11931, 6892), zoom=0.5)
    lua("""local scenarios, p = require("TotalBlindnessScenarios"), getPlayer()
        local square = getCell():getGridSquare(p:getX(), p:getY() - 1, 0)
        DOCTOR = scenarios.makePerson(square, "Player", "Two")
        DOCTOR:setPerkLevelDebug(Perks.Doctor, 10)
        DOCTOR:faceThisObject(p)
        p:faceLocation(p:getX() + 5, p:getY())""")
    look(1910, 1070)
    time.sleep(0.7)
    lua('getPlayer():reportEvent("EventSitOnGround")')
    time.sleep(2.5)
    pz.record("surgery")
    lua("""DOCTOR:faceThisObject(getPlayer())
        local action = ISBaseTimedAction.new(ISBaseTimedAction, DOCTOR)
        action.maxTime = 400
        action.start = function(self) self:setActionAnim("Loot") self.character:SetVariable("LootPosition", "Mid") end
        action.isValid = function() return true end
        ISTimedActionQueue.add(action)""")
    time.sleep(4.5)
    lua("""local transplant, eyes, p = require("TotalBlindness/Transplant"), require("TotalBlindness/Eyes"), getPlayer()
        for _, tool in ipairs({ "Base.Scalpel", "Base.Tweezers", "Base.SutureNeedle", "Base.AlcoholWipes",
            transplant.EYE_IN_CONTAINER }) do DOCTOR:getInventory():AddItem(tool) end
        transplant.operate(DOCTOR, p, "left")
        print("operated: left " .. eyes.state(p, "left") .. ", right " .. eyes.state(p, "right"))""")
    time.sleep(3.5)
    print(pz.cut())
    lua("DOCTOR:removeFromWorld() DOCTOR:removeFromSquare()")


CLIPS = {"claw": claw, "one-eye": one_eye, "fall": fall, "echo": echo, "harvest": harvest, "surgery": surgery}

if __name__ == "__main__":
    for clip in sys.argv[1:] or CLIPS:
        CLIPS[clip]()
