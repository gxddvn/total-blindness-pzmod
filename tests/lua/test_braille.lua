local BrailleReading = require("TotalBlindness/BrailleReading")
local BrailleLoot = require("TotalBlindness/BrailleLoot")
local LootLists = require("TotalBlindness/LootLists")
local LearningData = require("TotalBlindness/LearningData")

local tests = {}

function tests.every_vanilla_skill_book_has_a_braille_edition()
    T.eq(#LearningData.brailleBooks, 120, "24 skills x 5 volumes")
    T.eq(BrailleReading.brailleFor("BookCarpentry1"), "TotalBlindness.BrailleBookCarpentry1", "plain name")
    T.eq(BrailleReading.brailleFor("Base.BookMaintenance5"), "TotalBlindness.BrailleBookMaintenance5", "with module")
    T.eq(BrailleReading.brailleFor("ComicBook"), nil, "not a skill book")
    T.eq(BrailleReading.brailleFor(nil), nil, "nothing")
    T.truthy(BrailleReading.isBrailleType("TotalBlindness.BrailleBookCooking3"), "braille type")
    T.eq(BrailleReading.isBrailleType("Base.BookCooking3"), false, "print")
end

function tests.print_is_closed_to_the_blind_and_braille_to_the_sighted()
    T.eq(BrailleReading.problem(true, false), BrailleReading.CANNOT_SEE, "blind reader, print")
    T.eq(BrailleReading.problem(false, true), BrailleReading.IS_BRAILLE, "sighted reader, braille")
    T.eq(BrailleReading.problem(true, true), nil, "blind reader, braille")
    T.eq(BrailleReading.problem(false, false), nil, "sighted reader, print")
end

function tests.braille_books_join_every_loot_list_that_has_the_printed_one()
    local shelf = { items = { "BookCarpentry1", 10, "Base.BookCooking2", 4, "Hammer", 8 } }
    local tables = {
        ProceduralDistributions = { list = { BookstoreBooks = shelf, Other = { items = { "Nails", 5 } } } },
        Rooms = { bedroom = { shelves = { items = { "BookFishing5", 2 }, junk = { items = { "BookTrapping1", 1 } } } } },
    }
    tables.Rooms.alias = tables.Rooms.bedroom -- the same table reached twice
    local added = LootLists.addToTables(tables, BrailleLoot.companions(0.5), {})
    T.eq(added, 4, "four printed books, each once")
    T.eq(shelf.items[7], "TotalBlindness.BrailleBookCarpentry1", "appended after the originals")
    T.eq(shelf.items[8], 5, "half the weight")
    T.eq(shelf.items[10], 2, "half of 4")
    T.eq(#tables.ProceduralDistributions.list.Other.items, 2, "lists without books are untouched")
    T.eq(tables.Rooms.bedroom.shelves.junk.items[3], "TotalBlindness.BrailleBookTrapping1", "junk lists too")
end

return tests
