local Surgery = require("TotalBlindness/Surgery")

local tests = {}

local function ready()
    local tools = {}
    for i = 1, #Surgery.TOOLS do tools[Surgery.TOOLS[i].key] = true end
    return { samePerson = false, patientBlind = true, surgeonLevel = 10, minLevel = 10, roomOk = true,
        patientSettled = true, distance = 1, tools = tools }
end

function tests.a_prepared_operation_can_start()
    T.eq(#Surgery.missing(ready()), 0, "nothing missing")
end

function tests.every_missing_requirement_is_listed()
    local facts = ready()
    facts.surgeonLevel = 7
    facts.roomOk = false
    facts.tools["UI_TotalBlindness_Surgery_SutureNeedle"] = false
    local missing = Surgery.missing(facts)
    T.eq(#missing, 3, "skill, room and the needle")
    T.eq(missing[1], "UI_TotalBlindness_Surgery_Skill", "skill first")
    local far = ready()
    far.distance = 5
    T.eq(Surgery.missing(far)[1], "UI_TotalBlindness_Surgery_Patient", "patient too far")
end

function tests.nobody_operates_on_themselves()
    local facts = ready()
    facts.samePerson = true
    local missing = Surgery.missing(facts)
    T.eq(#missing, 1, "only that")
    T.eq(missing[1], "UI_TotalBlindness_Surgery_NotYourself", "someone else must")
end

function tests.surgery_is_not_guaranteed()
    T.truthy(Surgery.succeeds(0.25, 0.1), "lucky")
    T.eq(Surgery.succeeds(0.25, 0.5), false, "unlucky")
end

return tests
