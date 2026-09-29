---What a blind player can tell about a heard sound (spec v2 §22–27, §61–62). The engine names a sound's
---source object (the last argument of OnWorldSound; the zombie itself for a polled zombie). Hearing turns
---that object into a category; how clearly the sound was heard decides how much of it is recognized:
---  * recognized: the source is shown in echolocation's language, frozen as it was: a skeletal figure for a
---    character, an abstract shape for anything else (EchoShapes, EchoPainter; spec v3);
---  * partial: the kind of source is known but the sound was faint or far, or its shape could not be
---    captured: the pulsing indicator with a small sign of the kind;
---  * unknown: the engine gave no usable source: only the pulsing indicator. Never a guessed shape (§62).
---Pure Lua: no game calls.
local SoundClassifier = {}

SoundClassifier.RECOGNIZED = "recognized"
SoundClassifier.PARTIAL = "partial"
SoundClassifier.UNKNOWN = "unknown"

-- Source categories. The character ones use the same names as GeometryScanner's character kinds.
SoundClassifier.ZOMBIE = "zombie"
SoundClassifier.PERSON = "person"
SoundClassifier.ANIMAL = "animal"
SoundClassifier.VEHICLE = "vehicle"
SoundClassifier.DOOR = "door"
SoundClassifier.WINDOW = "window"
SoundClassifier.BARRICADE = "barricade"
SoundClassifier.MACHINE = "machine"
SoundClassifier.OBJECT = "object"

-- How a recognized source is shown.
SoundClassifier.FIGURE = "figure" -- a character's skeletal silhouette in its pose
SoundClassifier.SHAPE = "shape"   -- an abstract shape: a vehicle's wireframe, a doorway, a window, planks, a box

local SHOWN_AS = {
    zombie = SoundClassifier.FIGURE,
    person = SoundClassifier.FIGURE,
    animal = SoundClassifier.FIGURE,
    vehicle = SoundClassifier.SHAPE,
    door = SoundClassifier.SHAPE,
    window = SoundClassifier.SHAPE,
    barricade = SoundClassifier.SHAPE,
    machine = SoundClassifier.SHAPE,
    object = SoundClassifier.SHAPE,
}

---@param category string|nil
---@return string|nil how a recognized sound of this category is shown; nil for no or an unknown category
function SoundClassifier.shownAs(category)
    if category == nil then
        return nil
    end
    return SHOWN_AS[category]
end

---@param category string|nil the source's category; nil when the engine gave none
---@param confidence number 0..1, how clearly it was heard
---@param recognizeFrom number the confidence from which a known source is recognized
---@param captured boolean whether its figure or shape could be captured
---@return string SoundClassifier.RECOGNIZED, PARTIAL or UNKNOWN
function SoundClassifier.recognition(category, confidence, recognizeFrom, captured)
    if SoundClassifier.shownAs(category) == nil then
        return SoundClassifier.UNKNOWN
    end
    if captured and confidence >= recognizeFrom then
        return SoundClassifier.RECOGNIZED
    end
    return SoundClassifier.PARTIAL
end

---The pulsing indicator for a sound (§26): louder sounds send more rings and stay longer.
---@param intensity number 0..1
---@param baseMs number how long a medium sound stays
---@param maxRings integer rings for the loudest sounds
---@return integer rings, number duration (ms)
function SoundClassifier.indicator(intensity, baseMs, maxRings)
    local level = math.max(0, math.min(1, intensity))
    local rings = 1 + math.floor(level * (maxRings - 1) + 0.5)
    return rings, baseMs * (0.7 + 0.6 * level)
end

return SoundClassifier
