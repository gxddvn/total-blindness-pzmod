local SoundClassifier = require("TotalBlindness/SoundClassifier")

local tests = {}

local R, P, U = SoundClassifier.RECOGNIZED, SoundClassifier.PARTIAL, SoundClassifier.UNKNOWN

function tests.unknown_sources_stay_unknown_however_clear()
    T.eq(SoundClassifier.recognition(nil, 1, 0.45, true), U, "no source")
    T.eq(SoundClassifier.recognition("thunder", 1, 0.45, true), U, "a category we cannot show")
end

function tests.known_sources_need_a_clear_sound_and_a_captured_shape()
    T.eq(SoundClassifier.recognition("zombie", 0.8, 0.45, true), R, "clear and captured")
    T.eq(SoundClassifier.recognition("zombie", 0.45, 0.45, true), R, "at the threshold")
    T.eq(SoundClassifier.recognition("zombie", 0.3, 0.45, true), P, "faint: only its kind")
    T.eq(SoundClassifier.recognition("vehicle", 0.9, 0.45, false), P, "shape not captured: only its kind")
end

function tests.each_category_has_one_representation()
    T.eq(SoundClassifier.shownAs("zombie"), SoundClassifier.FIGURE, "zombie")
    T.eq(SoundClassifier.shownAs("person"), SoundClassifier.FIGURE, "person")
    T.eq(SoundClassifier.shownAs("animal"), SoundClassifier.FIGURE, "animal")
    T.eq(SoundClassifier.shownAs("vehicle"), SoundClassifier.OUTLINE, "vehicle")
    for _, category in ipairs({ "door", "window", "barricade", "machine", "object" }) do
        T.eq(SoundClassifier.shownAs(category), SoundClassifier.SPRITE, category)
    end
    T.eq(SoundClassifier.shownAs(nil), nil, "none")
end

function tests.louder_sounds_send_more_rings_and_stay_longer()
    local faintRings, faintMs = SoundClassifier.indicator(0.1, 1800, 4)
    local loudRings, loudMs = SoundClassifier.indicator(1, 1800, 4)
    T.eq(faintRings, 1, "a faint sound: one ring")
    T.eq(loudRings, 4, "the loudest: all rings")
    T.truthy(loudMs > faintMs, "louder stays longer")
    T.eq(SoundClassifier.indicator(7, 1800, 4), 4, "intensity is clamped")
end

return tests
