local ObjectKinds = require("TotalBlindness/ObjectKinds")
local EchoShapes = require("TotalBlindness/EchoShapes")

local tests = {}

function tests.furniture_categories_come_from_the_tile_names()
    T.eq(ObjectKinds.categoryOf("Oak Round Table"), "table", "table")
    T.eq(ObjectKinds.categoryOf("Bedside Table"), "table", "bedside table is a table, not a bed")
    T.eq(ObjectKinds.categoryOf("Armchair"), "seat", "armchair")
    T.eq(ObjectKinds.categoryOf("Leather Couch"), "couch", "couch before chair")
    T.eq(ObjectKinds.categoryOf("Bookcase"), "shelf", "bookcase")
    T.eq(ObjectKinds.categoryOf("Fridge"), "tall", "fridge")
    T.eq(ObjectKinds.categoryOf("Kitchen Cabinet"), "counter", "cabinet is not a bin")
    T.eq(ObjectKinds.categoryOf(nil, nil, "wardrobe"), "tall", "container type")
    T.eq(ObjectKinds.categoryOf(nil, "Metal Shelves", nil), "shelf", "group name")
    T.eq(ObjectKinds.categoryOf("Lamp", nil, nil), nil, "unknown names say nothing")
    T.truthy(ObjectKinds.shape("table").legs, "a table stands on legs")
    T.eq(EchoShapes.boxShape(nil).height, 0.5, "an unknown object is a plain block")
end

function tests.animal_heights_follow_the_games_types()
    T.eq(EchoShapes.animalHeight("cow"), 0.75, "cow")
    T.eq(EchoShapes.animalHeight("cowcalf"), 0.5, "a calf has its own type")
    T.eq(EchoShapes.animalHeight("cowcalfangus"), 0.5, "a breed of calf, not of cow")
    T.eq(EchoShapes.animalHeight("rabdoe"), 0.18, "a rabbit doe is not a deer")
    T.eq(EchoShapes.animalHeight("rabbuck"), 0.18, "nor a rabbit buck")
    T.eq(EchoShapes.animalHeight("doewhitetailed"), 0.65, "a deer doe")
    T.eq(EchoShapes.animalHeight("turkeyhen"), 0.28, "a turkey hen is not a chicken")
    T.eq(EchoShapes.animalHeight("henleghorn"), 0.22, "a chicken hen")
    T.eq(EchoShapes.animalHeight("mousefemale"), 0.06, "a mouse")
    T.eq(EchoShapes.animalHeight(nil), 0.4, "unknown type")
    T.near(EchoShapes.animalHeight("wolf", true), 0.24, 1e-9, "an unknown young one is smaller")
end

local function edge(kind, x1, y1, x2, y2, dist, open)
    return { kind = kind, x1 = x1, y1 = y1, x2 = x2, y2 = y2, z = 0, dist = dist or 1, open = open }
end

function tests.neighbouring_wall_edges_merge_into_runs_and_the_rest_stays_whole()
    local snapshot = { x = 0.5, y = 3.5, shapes = {
        edge("wall", 0, 0, 1, 0), edge("wall", 1, 0, 2, 0), edge("wall", 2, 0, 3, 0), -- one run along y = 0
        edge("wall", 4, 0, 5, 0),                                                    -- a gap: its own run
        edge("wall", 0, 0, 0, 1), edge("wall", 0, 1, 0, 2),                          -- one run along x = 0
        edge("door", 0, 2, 0, 3, 1, true), edge("window", 3, 0, 4, 0),
        { kind = "object", x = 2, y = 2, z = 0, dist = 2.1, category = "table", facing = "S" },
        { kind = "stairs", x = 5, y = 1, z = 0, dist = 5, stairs = "north", piece = 0 },
    }, entities = { { kind = "zombie", x = 3.2, y = 3.1, z = 0, dist = 2.7, fx = -1, fy = 0, pose = "walk" } },
        vehicles = {} }
    local shapes = EchoShapes.build(snapshot)
    local count = {}
    for i = 1, #shapes do
        count[shapes[i].kind] = (count[shapes[i].kind] or 0) + 1
        if i > 1 then
            T.truthy(shapes[i - 1].dist <= shapes[i].dist, "nearest first")
        end
    end
    T.eq(count.wall, 3, "three runs")
    T.eq(count.door, 1, "one door")
    T.eq(count.window, 1, "one window")
    T.eq(count.box, 1, "one table")
    T.eq(count.stairs, 1, "one flight part")
    T.eq(count.figure, 1, "one zombie")
    for i = 1, #shapes do
        local s = shapes[i]
        if s.kind == "wall" and s.y1 == 0 and s.y2 == 0 and s.x1 == 0 then
            T.eq(s.x2, 3, "the run along y = 0 ends at 3")
        elseif s.kind == "door" then
            T.truthy(s.open, "the open door stays open")
        elseif s.kind == "box" then
            T.eq(s.category, "table", "category kept")
            T.eq(s.facing, "S", "and which way it faces")
        end
    end
end

function tests.characters_become_figures_and_nothing_else_does()
    local figure = EchoShapes.figure({ kind = "animal", x = 1, y = 2, z = 0, fx = 1, fy = 0, pose = "stand",
        height = 0.75 })
    T.eq(figure.kind, EchoShapes.FIGURE, "an animal is a figure")
    T.eq(figure.character, "animal", "that knows what it is")
    T.eq(figure.dist, 0, "a heard character has no pulse distance")
    T.eq(EchoShapes.figure({ kind = "wall" }), nil, "a wall is not")
end

function tests.planes_on_the_cameras_side_of_the_pulse_are_cut_down()
    -- The pulse is sent from the middle of a room from (0, 0) to (4, 4): its south and east walls face the camera.
    local snapshot = { x = 2, y = 2, shapes = {
        edge("wall", 0, 0, 4, 0), edge("wall", 0, 0, 0, 4),   -- north and west: behind the player
        edge("wall", 0, 4, 4, 4), edge("wall", 4, 0, 4, 3),   -- south and east: in front
        edge("door", 4, 3, 4, 4), edge("window", 1, 0, 2, 0),
    }, entities = {}, vehicles = {} }
    local cut = {}
    for _, s in ipairs(EchoShapes.build(snapshot)) do
        cut[s.kind .. " " .. s.x1 .. "," .. s.y1 .. "-" .. s.x2 .. "," .. s.y2] = s.cut
    end
    T.eq(cut["wall 0,0-4,0"], false, "north wall at full height")
    T.eq(cut["wall 0,0-0,4"], false, "west wall at full height")
    T.eq(cut["wall 0,4-4,4"], true, "south wall cut")
    T.eq(cut["wall 4,0-4,3"], true, "east wall cut")
    T.eq(cut["door 4,3-4,4"], true, "a door in the east wall too")
    T.eq(cut["window 1,0-2,0"], false, "a window in the north wall stays whole")
end

function tests.a_segment_is_cut_to_the_circle()
    local a, b = EchoShapes.inside(-2, 0, 2, 0, 0, 0, 1)
    T.near(a, 0.25, 1e-9, "enters at -1")
    T.near(b, 0.75, 1e-9, "leaves at +1")
    T.eq(EchoShapes.inside(-2, 5, 2, 5, 0, 0, 1), nil, "misses the circle")
    local c, d = EchoShapes.inside(0, 0, 0.5, 0, 0, 0, 3)
    T.eq(c, 0, "wholly inside from the start")
    T.eq(d, 1, "to the end")
    T.near(EchoShapes.nearestDistance(-2, 3, 2, 3, 0, 0), 3, 1e-9, "nearest point of a run")
end

function tests.a_swept_run_shows_only_beyond_the_new_front()
    local parts = EchoShapes.visibleParts(-4, 0, 4, 0, 0, 0, 10, { originX = 0, originY = 0, currentFront = 2 })
    T.eq(#parts, 4, "two pieces, left and right of the new front")
    T.near(parts[2], 0.25, 1e-9, "the left piece ends where the new front begins")
    T.near(parts[3], 0.75, 1e-9, "the right piece starts where the new front ends")
    T.eq(#EchoShapes.visibleParts(-4, 0, 4, 0, 0, 0, 10, nil), 2, "not swept: the whole reached part")
    T.eq(#EchoShapes.visibleParts(-4, 0, 4, 0, 0, 0, 10, { originX = 0, originY = 0, currentFront = 20 }), 0,
        "the new front covers it all")
end

-- «стовпи не показуються в ехо взагалі, по друге кусти теж не показуються, в трете мусор не треба показувати як
-- мусорники ... теж саме з камнем, якщо великий камень, то покажи його як камень» (the owner, 2026-10-23, design D16).
function tests.trash_on_the_ground_is_litter_and_a_bin_stays_a_bin()
    T.eq(ObjectKinds.named("Trash", nil, nil, false), "litter", "trash_01: a low pile, no bin")
    T.eq(ObjectKinds.named("Bin", "Wheelie", nil, true), "crate", "a wheelie bin is a bin")
    T.eq(ObjectKinds.named("Dumpster", "Blue", "dumpster", true), "crate", "so is a dumpster, by its IsTrashCan")
    T.eq(ObjectKinds.named("Box", "Public Mail", "postbox", false), "crate", "a mailbox stays a box")
end

function tests.boulders_hedges_bushes_and_graves_by_their_names()
    T.eq(select(2, ObjectKinds.named("Boulder", "Large[1]")), "large", "a large boulder")
    T.eq(select(2, ObjectKinds.named("Boulder", "Medium[2]")), "medium", "a medium one")
    T.eq(ObjectKinds.named("LargeStone", nil), nil, "a small stone one walks over is not shown")
    T.eq(select(2, ObjectKinds.named("Hedge", "Tall Corner")), "tall", "a tall hedge")
    T.eq(select(2, ObjectKinds.named("Hedge", "Low")), "low", "a low one")
    T.eq(ObjectKinds.named("Ornamental Bush", nil), "bush", "an ornamental bush")
    T.eq(ObjectKinds.named("Bush", nil, "fruitbusha"), "bush", "a berry bush, though a container")
    T.eq(ObjectKinds.named("Gravestone", "Arched"), "grave", "a gravestone")
end

function tests.poles_by_name_and_by_flags_but_no_poster_or_fence()
    T.eq(select(2, ObjectKinds.named("Pole", "American Flag")), "tall", "a flag pole")
    T.eq(select(2, ObjectKinds.named("Fence Post", nil)), "short", "a fence post")
    T.eq(select(2, ObjectKinds.named("Meter", "Parking")), "short", "a parking meter")
    T.eq(ObjectKinds.named("Poster", "Movie"), nil, "a poster is no post")
    T.eq(ObjectKinds.named("Sign", "Stop"), nil, "a sign needs its flags: most hang on walls")
    T.eq(ObjectKinds.pole(nil, "Tree", false, false, false), "tall", "a street lamp: a tree's collision shape")
    T.eq(ObjectKinds.pole("Sign", nil, true, true, false), "sign", "a stop sign")
    T.eq(ObjectKinds.pole("Road Sign", nil, false, true, true), "sign", "a road sign, solid as it is")
    T.eq(ObjectKinds.pole("Sign", nil, false, false, false), nil, "a sign on a wall")
    T.eq(ObjectKinds.pole(nil, nil, true, false, false), "short", "something thin that stops a car")
    T.eq(ObjectKinds.pole(nil, nil, true, false, true), nil, "something solid that stops a car is a block")
    T.eq(ObjectKinds.pole(nil, nil, false, true, false), nil, "a fence animals can be tied to is no pole")
end

function tests.flat_rocks_are_the_boulders_tilesets_low_solid_tiles()
    T.truthy(ObjectKinds.flatRock("boulders_3", true, true), "a low solid stone")
    T.truthy(not ObjectKinds.flatRock("boulders_40", false, false), "the tileset's ground is no rock")
    T.truthy(not ObjectKinds.flatRock("trash_01_2", true, true), "another tileset")
    T.truthy(not ObjectKinds.flatRock(nil, true, true), "no sprite name")
end

return tests
