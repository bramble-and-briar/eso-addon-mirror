-- Auto Decorator: the room styles. Pure data, no game calls.
--
-- A style says which groups of furniture a room gets, what hangs on its walls, stands in its
-- corners and lies on its tables. The groups themselves are built in AutoDecorator_Groups.lua,
-- the things on tables in AutoDecorator_Tops.lua.

local AD = AutoDecorator
local Split = AD.Split
local Styles = {}
AD.Styles = Styles

-- steps: { group, uses, first, most, per, from, ... }
--   group    name of a function in Planner.GROUPS
--   uses     what it takes, best first; without it the group knows itself
--   first    how early it gets its place, before some chance
--   most     how many, and one more for every "per" m2 of floor
--   from     smallest room for it, in m2; to, the room has to be smaller than this
--   name     what the option calls it, when it's not the group
--   near     role of the piece it belongs to
--   others   see the functions
-- walls:  { uses, how often }
-- floor:  what fills corners and gaps
-- tops:   kind of table -> name of an arrangement, where it's not the usual one
-- option: the setting that rooms of this style have in the window: its title, and
--         step, amounts: how many of that step a room gets, "auto": what the step says itself;
--         others, what else changes when it's a number;
--         or choices, each with an id, a label and what it changes: skip, names of steps it leaves
--         out; change, name -> fields of the step; hall, fields of the hall; mode, see Planner.FindHall
--         The first one is the usual one.
-- needs:  { uses, text }: what the room can't do without, most important first
-- fit:    use -> added to the choice of a model
-- pictures, fillers: more or less of them than usual (1)
-- full:   how much of the floor furniture may cover
-- odd:    creepy or magical uses that this style is about, oddThemes: the same for looks
-- also:   other uses it takes, for things that hang from the ceiling and the like
-- noRugs: a bare floor
-- isCozy: no hall, no matter how large the room is. A few groups, each with its own light and rug
-- hall:   what fills the middle of a large room, see GROUPS.hall in AutoDecorator_Halls.lua. shapes:
--         how often it's one long table, two or more lines with an aisle, rows across or single
--         tables; head, how often there's a head table; drops, the groups it takes the place of
-- shelf:  what stands in shelves next to books, or instead of them
local LIST = {
    {
        id = "mixed", label = "A bit of everything", isMixed = true,
        info = "Bedroom and living room in one, with whatever you own. Good for inn rooms and small homes.",
        option = { title = "Beds:", step = "bed", amounts = "1 2 auto" },
        steps = {
            { "bed", first = 10, most = 1, per = 70 },
            { "table", "table gametable kitchentable", first = 5, most = 1, per = 60 },
            { "sitting", first = 7, most = 1, per = 30, isSoft = true },
            { "desk", first = 5, most = 1, per = 45 },
            { "wall", role = "bookcase", first = 4, most = 2, per = 14 },
            { "wall", role = "hearth", first = 5, most = 1, per = 1000, from = 20 },
            { "nook", first = 1, most = 1, per = 22 },
            { "wall", role = "tall", first = 4, most = 1, per = 22 },
            { "wall", role = "dresser", first = 3.5, most = 1, per = 20 },
            { "wall", role = "counter", first = 2, most = 1, per = 60, from = 14 },
            { "seat", first = 0, most = 2, per = 25 },
            { "wall", role = "trunk", first = 1.5, most = 1, per = 25 },
            { "sidetable", first = -5, most = 1, per = 45 },
        },
        walls = { { "painting", 2 }, { "map", 0.5 }, { "tapestry banner", 1.5 }, { "mirror", 1 }, { "trophy plaque relief", 0.6 }, { "wreath", 0.3 } },
        floor = "plant basket divider amphora statue bust crate barrel sack keg clock standmirror instrument vase urn incense "
            .. "lectern displaycase pedestal easel terrarium musicbox",
        isCozy = true,
        needs = { { "bed table desk sofa", "a bed or a table" } },
    },
    {
        id = "bedroom", label = "Bedroom",
        info = "A bed with nightstands, wardrobe and dresser, a corner to read, and sofas or armchairs in a larger room.",
        option = { title = "Beds:", step = "bed", amounts = "1 2 auto" },
        steps = {
            { "bed", first = 14, most = 1, per = 60 },
            { "sitting", name = "lounge", first = 9, most = 1, per = 110, from = 55, isSoft = true, fire = true, free = 80 },
            { "wall", "wardrobe cupboard", first = 7, most = 1, per = 30 },
            { "wall", "vanity dresser sideboard", first = 6, most = 1, per = 22 },
            { "hearth", first = 5, most = 1, per = 1000, from = 28 },
            { "nook", first = 4, most = 1, per = 30 },
            { "wall", "standmirror", first = 2.5, most = 1, per = 1000 },
            { "wall", "trunk", first = 2, most = 1, per = 28 },
            { "desk", first = 1.5, most = 1, per = 1000, from = 16 },
            { "wall", "bookcase", first = 1.5, most = 1, per = 40, from = 12 },
            { "sitting", first = 0, most = 1, per = 60, from = 32, to = 55, isSoft = true },
            { "sidetable", first = -5, most = 1, per = 45 },
        },
        walls = { { "painting", 3 }, { "tapestry curtain", 1.2 }, { "mirror", 0.6 }, { "wreath", 0.2 } },
        floor = "plant divider vase amphora basket",
        isCozy = true,
        needs = { { "bed", "a bed" }, { "nightstand endtable", "nightstands" }, { "wardrobe dresser", "a wardrobe or a dresser" }, { "pillow", "pillows" } },
        fit = { brazier = -3, throne = -4 },
    },
    {
        id = "guests", label = "Guest room, bunks",
        info = "Several beds, each with a trunk, and a small table to share.",
        option = { title = "Beds:", step = "bed", amounts = "auto 2 4 6" },
        steps = {
            { "bed", first = 14, most = 2, per = 9 },
            { "wall", "wardrobe cupboard", first = 5, most = 1, per = 35 },
            { "wall", "trunk", first = 4, most = 1, per = 16 },
            { "table", first = 3, most = 1, per = 45, from = 14 },
            { "wall", "dresser sideboard basin", first = 2.5, most = 1, per = 40 },
            { "nook", first = 0, most = 1, per = 60, from = 20 },
            { "sidetable", first = -3, most = 1, per = 40 },
        },
        walls = { { "painting", 2 }, { "tapestry banner", 1 }, { "map", 0.7 }, { "mirror", 0.4 }, { "shelf", 0.8 } },
        floor = "plant divider basket",
        isCozy = true,
        needs = { { "bed bedroll", "beds" }, { "trunk", "trunks" }, { "nightstand endtable", "nightstands" } },
        fit = { throne = -4 }, full = 0.42,
    },
    {
        id = "kids", label = "Children's room",
        info = "A small bed, toys and games on low tables, a bookcase and a soft rug.",
        option = { title = "Beds:", step = "bed", amounts = "auto 1 2" },
        steps = {
            { "bed", first = 13, most = 1, per = 14 },
            { "wall", "cradle", first = 6, most = 1, per = 1000 },
            { "wall", "trunk", first = 5, most = 1, per = 14 },
            { "table", "gametable teatable endtable table", first = 5, most = 1, per = 40 },
            { "wall", "bookcase", first = 4, most = 1, per = 22 },
            { "wall", "wardrobe dresser", first = 4, most = 1, per = 28 },
            { "nook", first = 2, most = 1, per = 30 },
        },
        walls = { { "painting", 2 }, { "garland", 1.5 }, { "wreath", 0.5 }, { "tapestry", 0.6 }, { "shelf", 1 } },
        floor = "plant basket instrument divider",
        tops = { table = "play", sidetable = "play", trunk = "play", dresser = "play" },
        shelf = "toy game figurine trinket musicbox jar",
        isCozy = true,
        needs = { { "bed cradle", "a bed" }, { "toy game", "toys and games" }, { "trunk", "a trunk" } },
        fit = { throne = -4, brazier = -3 },
    },
    {
        id = "living", label = "Living room",
        info = "Sofas and armchairs around a low table, by the fire if you own a fireplace, with bookcases.",
        option = { title = "Sitting areas:", step = "sitting", amounts = "auto 1 2", others = { hearth = { noSeats = true } } },
        steps = {
            { "sitting", first = 14, most = 1, per = 34, fire = true, free = 34 },
            { "hearth", first = 6, most = 1, per = 1000, from = 45 },
            { "wall", "bookcase", first = 6, most = 2, per = 16 },
            { "nook", first = 4, most = 1, per = 20 },
            { "wall", "sideboard dresser cupboard", first = 4, most = 1, per = 28 },
            { "table", "gametable table", first = 1, most = 1, per = 55, from = 24 },
            { "wall", "clock instrument musicbox", first = 2, most = 1, per = 60 },
            { "desk", first = 0, most = 1, per = 1000, from = 36 },
            { "wall", "displaycase standmirror terrarium", first = 0, most = 1, per = 60 },
            { "sidetable", first = -4, most = 1, per = 40 },
        },
        walls = { { "painting", 3 }, { "tapestry curtain", 1.2 }, { "mirror", 0.7 }, { "map", 0.6 }, { "trophy plaque", 0.6 }, { "wreath", 0.3 } },
        floor = "plant amphora vase statue divider basket easel",
        isCozy = true,
        needs = { { "sofa pew armchair", "a sofa or armchairs" }, { "teatable", "a low table" }, { "fireplace", "a fireplace" }, { "pillow", "pillows" } },
        fit = { brazier = -1 },
    },
    {
        id = "dining", label = "Dining room",
        info = "A laid table with matching chairs in the middle, a sideboard with food, and candle light.",
        option = { title = "Middle of the room:", choices = {
            { id = "auto", label = "By room size" },
            { id = "one", label = "One table", mode = "cozy", change = { table = { most = 1, per = 100000, isCentered = true } } },
            { id = "long", label = "One long table", mode = "long" },
            { id = "several", label = "Several tables", mode = "cozy", change = { table = { most = 2, per = 45, tables = 12, join = 1 } } },
            { id = "rows", label = "Rows of tables", mode = "rows" },
        } },
        steps = {
            { "table", "table", first = 15, most = 1, per = 48, free = 95, room = 9, share = 0.3, join = 2 },
            { "wall", "sideboard dresser", first = 7, most = 1, per = 20 },
            { "wall", "buffet", first = 5, most = 1, per = 40 },
            { "wall", "cupboard", first = 5, most = 1, per = 25 },
            { "hearth", first = 6, most = 1, per = 1000, from = 26 },
            { "wall", "winerack", first = 2, most = 1, per = 40 },
            { "nook", first = 0, most = 1, per = 60, from = 28 },
            { "wall", "clock", first = 1, most = 1, per = 1000 },
            { "seat", first = -2, most = 1, per = 30 },
        },
        walls = { { "painting", 3 }, { "tapestry banner curtain", 1.2 }, { "mirror", 0.6 }, { "trophy", 0.5 }, { "plaque", 0.4 }, { "wreath garland", 0.4 } },
        floor = "plant amphora vase statue",
        tops = { sidetable = "drinks", dresser = "buffet", sideboard = "buffet", cupboard = "buffet" },
        shelf = "plate goblet cup bottle jar bowl pitcher",
        needs = { { "table", "a dining table" }, { "chair stool bench armchair", "chairs that match" }, { "plate meal setting bowl", "plates or meals" },
            { "goblet cup mug", "cups or goblets" }, { "sideboard dresser cupboard", "a sideboard" } },
        hall = { uses = "table", shapes = { one = 5, aisle = 1.5, cross = 2 }, head = 0.6, benches = 0.3 },
        fit = { throne = -1 },
    },
    {
        id = "kitchen", label = "Kitchen",
        info = "Stove and counters in a row, a work table in the middle, food, pots and spices, barrels and sacks.",
        option = { title = "Work tables:", step = "island", amounts = "auto 0 1 2" },
        steps = {
            { "line", "counter sideboard kitchentable", lead = "stove", first = 14, most = 1, per = 60, length = 3 },
            { "island", "kitchentable counter", first = 9, most = 1, per = 60, from = 13 },
            { "wall", "fireplace", first = 8, most = 1, per = 1000, from = 18 },
            { "wall", "cupboard", first = 6, most = 1, per = 18 },
            { "wall", "foodrack rack winerack", first = 4.5, most = 1, per = 12 },
            { "pile", "sack barrel crate basket producebox", first = 4, most = 1, per = 14 },
            { "wall", "cauldron keg basin", first = 3, most = 1, per = 22 },
            { "table", "table", first = 2, most = 1, per = 1000, from = 20 },
        },
        walls = { { "wallfood", 4 }, { "shelf", 3 }, { "painting", 0.7 }, { "plaque wreath", 0.5 } },
        floor = "basket sack plant barrel producebox",
        tops = { desk = "kitchen", dresser = "kitchen", sideboard = "kitchen", sidetable = "kitchen", trunk = "crate" },
        shelf = "jar spice bottle pot plate bowl mug teapot pitcher",
        needs = { { "stove fireplace", "a stove" }, { "counter kitchentable sideboard", "counters" }, { "pot kitchentool", "pots and kitchen tools" },
            { "produce producebox meat bread cheese fruitbowl", "food" }, { "wallfood", "herbs or sausages to hang up" }, { "barrel sack crate", "barrels and sacks" } },
        fit = { brazier = -2 }, full = 0.42, isWorkplace = true, also = "drop",
    },
    {
        id = "bar", label = "Bar, tavern",
        info = "A bar counter with stools and kegs behind it, soft seats by the fire, and a few tables with mugs and candles.",
        option = { title = "Tables:", choices = {
            { id = "few", label = "A few, and soft seats" },
            { id = "none", label = "None, just the bar", skip = "table" },
            { id = "many", label = "Many", change = { table = { per = 25, tables = 12 } } },
        } },
        steps = {
            { "bar", "counter", first = 14, most = 1, per = 1000, length = 3 },
            { "sitting", first = 10, most = 1, per = 220, from = 28, isSoft = true, fire = true, free = 80 },
            { "table", "table gametable teatable", first = 9, most = 2, per = 260, free = 75, room = 14, tables = 4, share = 0.14, best = 200, seats = 4, isLoose = true, isGrowing = true },
            { "hearth", first = 7, most = 1, per = 1000, from = 24 },
            { "wall", "keg winerack", first = 5, most = 1, per = 14, near = "counter" },
            { "wall", "sideboard cupboard dresser", first = 2.5, most = 1, per = 45 },
            { "pile", "keg barrel crate", first = 3, most = 1, per = 30, near = "counter" },
            { "wall", "instrument musicbox", first = 1.5, most = 1, per = 60 },
            { "center", "firepit", first = 2, most = 1, per = 1000, from = 70 },
            { "nook", first = 0, most = 1, per = 60, from = 30 },
        },
        walls = { { "trophy", 2.5 }, { "painting", 1.5 }, { "banner tapestry", 1.2 }, { "shelf", 1.5 }, { "notice plaque", 1 }, { "wallfood", 0.5 } },
        floor = "plant barrel keg crate",
        tops = { table = "tavern", gametable = "tavern", sidetable = "drinks", dresser = "drinks", sideboard = "drinks", barrel = "drinks", counter = "bar" },
        shelf = "bottle mug goblet jar pitcher",
        needs = { { "counter", "a bar counter" }, { "barstool stool", "bar stools" }, { "keg barrel winerack", "kegs or a wine rack" },
            { "mug goblet cup", "mugs" }, { "bottle pitcher", "bottles" }, { "table", "small tables" } },
        fit = { throne = -4 }, isCozy = true, also = "drop",
    },
    {
        id = "party", label = "Party room",
        info = "A buffet and drinks along the walls, music, banners and garlands, and a free floor to dance.",
        option = { title = "Buffets:", step = "buffet", amounts = "auto 1 2" },
        steps = {
            { "table", "table sideboard kitchentable", name = "buffet", first = 12, most = 2, per = 24, isBuffet = true },
            { "bar", "counter", first = 9, most = 1, per = 1000, from = 28, length = 2 },
            { "wall", "buffet", first = 9, most = 1, per = 18 },
            { "stage", "instrument musicbox", first = 8, most = 1, per = 1000, from = 18, isSmall = true },
            { "row", "bench chair sofa pew armchair", first = 6, most = 2, per = 20 },
            { "wall", "keg winerack", first = 4, most = 1, per = 30 },
            { "hearth", first = 10, most = 1, per = 1000, from = 40 },
            { "wall", "gift", first = 2, most = 1, per = 1000 },
            { "table", "table gametable", first = 1, most = 1, per = 45, from = 45 },
        },
        walls = { { "garland", 4 }, { "banner tapestry", 3 }, { "painting", 0.8 }, { "wreath", 1.5 }, { "mirror", 0.3 } },
        floor = "plant keg statue vase floorlight",
        tops = { table = "buffet", counter = "bar", sidetable = "drinks", dresser = "buffet", sideboard = "buffet", kitchentable = "buffet", gametable = "tavern" },
        hall = { uses = "table", shapes = { aisle = 3, apart = 1 }, benches = 0.4, aisle = 420, drops = "table row" },
        needs = { { "table sideboard counter", "tables for a buffet" }, { "feast dessert fruitbowl platter buffet", "food for the buffet" }, { "goblet mug cup bottle", "drinks" },
            { "garland banner", "garlands and banners" }, { "instrument musicbox", "instruments or a music box" } },
        keepMiddle = true, pictures = 1.3,
    },
    {
        id = "waiting", label = "Waiting room, hall",
        info = "Benches and chairs along the walls with small tables between them, plants beside the door.",
        option = { title = "Rows of seats:", step = "row", amounts = "auto 1 2 4" },
        steps = {
            { "row", "bench pew sofa armchair chair", first = 12, most = 2, per = 11 },
            { "doorway", "plant statue amphora floorlight vase", first = 11, most = 1, per = 1000 },
            { "wall", "dresser sideboard endtable", first = 7, most = 1, per = 30 },
            { "office", "desk counter lectern", first = 5, most = 1, per = 1000, from = 26 },
            { "wall", "wardrobe standmirror clock robe", first = 4, most = 1, per = 22 },
            { "hearth", first = 11, most = 1, per = 1000, from = 32 },
            { "wall", "statue bust displaycase pedestal", first = 3, most = 1, per = 20 },
            { "sitting", first = 2, most = 1, per = 60, from = 34, free = 30 },
        },
        walls = { { "painting", 3 }, { "banner tapestry", 1.6 }, { "mirror", 1 }, { "map", 0.6 }, { "plaque relief", 0.6 } },
        floor = "plant statue vase amphora",
        tops = { sidetable = "parlor", dresser = "parlor", sideboard = "parlor" },
        needs = { { "bench pew sofa armchair chair", "benches or chairs" }, { "endtable teatable nightstand", "small tables" }, { "plant", "potted plants" } },
        fit = { throne = -3 },
    },
    {
        id = "library", label = "Library",
        info = "Bookcases in rows, a reading table, armchairs with a light, a globe and a lectern.",
        option = { title = "Bookcases:", choices = {
            { id = "auto", label = "By room size" },
            { id = "walls", label = "Only at the walls", skip = "stacks" },
            { id = "rows", label = "Also in rows", change = { stacks = { from = 20, isWanted = true } } },
        } },
        steps = {
            { "wall", "bookcase", first = 12, most = 4, per = 6 },
            { "stacks", "bookcase", first = 13, most = 1, per = 1000, from = 45 },
            { "desk", first = 7, most = 1, per = 45 },
            { "table", "table", first = 6, most = 1, per = 60, from = 26, free = 130, room = 26 },
            { "nook", first = 6, most = 1, per = 18 },
            { "wall", "lectern", first = 4, most = 1, per = 45 },
            { "hearth", first = 3, most = 1, per = 1000, from = 45 },
            { "wall", "science displaycase statue bust", first = 2.5, most = 1, per = 26 },
            { "sitting", first = 2, most = 1, per = 70, from = 36 },
            { "bookpiles", first = 0, most = 1, per = 25 },
        },
        walls = { { "painting", 2.5 }, { "map", 2 }, { "tapestry banner", 1 }, { "shelf", 0.8 }, { "relief plaque", 0.4 } },
        floor = "plant bust statue vase science",
        tops = { table = "study", sidetable = "reading", dresser = "study", sideboard = "study" },
        shelf = "science figurine jar scroll vase bust",
        hall = { uses = "table", shapes = { one = 4, cross = 2, aisle = 1 }, benches = 0.1, lines = 3, drops = "table" },
        needs = { { "bookcase", "bookcases" }, { "book bookpile bookrow", "books" }, { "desk table", "a desk or a reading table" }, { "armchair chair", "a comfortable chair" },
            { "science", "a globe or an hourglass" } },
        fit = { brazier = -2 }, full = 0.42,
    },
    {
        id = "study", label = "Study, office",
        info = "A desk that faces the room, bookcases behind it, maps on the walls and chairs for visitors.",
        option = { title = "Desks:", choices = {
            { id = "auto", label = "By room size" },
            { id = "one", label = "One", skip = "desk" },
            { id = "two", label = "Two", change = { desk = { per = 100000, from = 0, isWanted = true } } },
        } },
        steps = {
            { "office", "desk", first = 14, most = 1, per = 1000 },
            { "wall", "bookcase", first = 8, most = 2, per = 14 },
            { "desk", first = 3, most = 1, per = 60, from = 24 },
            { "nook", first = 4.5, most = 1, per = 30 },
            { "wall", "dresser sideboard cupboard wardrobe", first = 4, most = 1, per = 26 },
            { "wall", "science lectern", first = 3, most = 1, per = 35 },
            { "sitting", first = 2.5, most = 1, per = 60, from = 26 },
            { "hearth", first = 2.5, most = 1, per = 1000, from = 30 },
            { "wall", "displaycase clock bust trunk", first = 1.5, most = 1, per = 30 },
        },
        walls = { { "map", 3 }, { "painting", 2.5 }, { "banner tapestry", 0.8 }, { "trophy plaque", 0.8 }, { "shelf", 0.6 } },
        floor = "plant bust statue vase easel",
        tops = { table = "study", dresser = "study", sideboard = "study", sidetable = "reading" },
        shelf = "science figurine scroll jar bust trinket",
        isCozy = true,
        needs = { { "desk", "a desk" }, { "bookcase", "bookcases" }, { "ink", "ink and quill" }, { "map", "maps" }, { "paper openbook scroll", "papers or an open book" } },
        fit = { brazier = -2 },
    },
    {
        id = "meeting", label = "Meeting room",
        info = "A big table with chairs all around, maps and papers on it, banners on the walls.",
        option = { title = "Tables:", choices = {
            { id = "one", label = "One big table", hall = { shapes = { one = 1 } } },
            { id = "several", label = "Several tables", change = { table = { most = 2, per = 45, tables = 12, join = 1 } }, hall = { shapes = { aisle = 2, cross = 2 } } },
        } },
        steps = {
            { "table", "table", first = 15, most = 1, per = 1000, free = 95, room = 9, share = 0.32, join = 2 },
            { "wall", "bookcase cupboard", first = 5, most = 1, per = 24 },
            { "wall", "lectern", first = 4, most = 1, per = 1000 },
            { "desk", first = 3, most = 1, per = 1000, from = 28 },
            { "wall", "dresser sideboard", first = 4, most = 1, per = 40 },
            { "wall", "trunk rack displaycase", first = 2, most = 1, per = 35 },
            { "hearth", first = 3, most = 1, per = 1000, from = 34 },
            { "seat", first = 0, most = 1, per = 25 },
        },
        walls = { { "map", 3 }, { "banner tapestry", 3 }, { "painting", 1 }, { "plaque trophy relief", 1 } },
        floor = "plant statue bust science",
        tops = { table = "meeting", dresser = "study", sideboard = "drinks", sidetable = "drinks" },
        shelf = "science scroll figurine jar",
        hall = { uses = "table", shapes = { one = 6, aisle = 1 }, head = 0.4, benches = 0.1 },
        needs = { { "table", "a big table" }, { "chair armchair stool bench", "chairs that match" }, { "map", "maps" }, { "paper scroll", "papers or scrolls" }, { "banner", "banners" } },
    },
    {
        id = "bath", label = "Bathroom",
        info = "A tub with a divider and towels, a basin under a mirror, candles and plants.",
        option = { title = "Tubs:", step = "bath", amounts = "1 2" },
        steps = {
            { "bath", "tub", first = 14, most = 1, per = 1000 },
            { "wall", "basin", first = 9, most = 1, per = 18, spot = "center" },
            { "wall", "vanity dresser sideboard", first = 5, most = 1, per = 25 },
            { "wall", "standmirror", first = 4, most = 1, per = 1000 },
            { "wall", "cupboard rack wardrobe", first = 3, most = 1, per = 30 },
            { "row", "bench stool", first = 3, most = 1, per = 25 },
            { "wall", "divider", first = 2, most = 1, per = 22 },
            { "wall", "trunk", first = 0, most = 1, per = 40 },
            { "sidetable", first = 1, most = 1, per = 25 },
        },
        walls = { { "mirror", 2.5 }, { "painting", 1.2 }, { "shelf", 2 }, { "tapestry", 0.4 } },
        floor = "plant basket amphora vase basin",
        tops = { sidetable = "bath", dresser = "bath", sideboard = "bath", trunk = "bath", vanity = "bath" },
        shelf = "towel toiletry jar bottle vase",
        needs = { { "tub", "a bath tub" }, { "basin", "a basin" }, { "mirror standmirror", "a mirror" }, { "towel toiletry", "towels, combs or perfume" }, { "divider", "a divider" } },
        fit = { brazier = -1 },
    },
    {
        id = "storage", label = "Storage, cellar",
        info = "Barrels, crates and sacks in stacks, kegs and wine racks along the walls, a lantern here and there.",
        option = { title = "Stacks of goods:", step = "pile", amounts = "auto 2 5" },
        steps = {
            { "pile", "barrel crate sack basket producebox", first = 11, most = 2, per = 6 },
            { "wall", "keg winerack", first = 9, most = 1, per = 9 },
            { "wall", "rack cupboard", first = 8, most = 1, per = 10 },
            { "wall", "foodrack press cauldron", first = 5, most = 1, per = 16 },
            { "wall", "trunk", first = 4, most = 1, per = 12 },
            { "wall", "workbench kitchentable table", first = 2, most = 1, per = 1000, from = 12 },
            { "wall", "firewood amphora", first = 2, most = 1, per = 20 },
        },
        walls = { { "wallfood", 3.5 }, { "shelf", 3 }, { "plaque notice", 0.4 } },
        floor = "barrel crate sack basket amphora firewood keg",
        tops = { table = "store", workbench = "store", kitchentable = "store", sidetable = "store", trunk = "store", dresser = "store", sideboard = "store" },
        shelf = "jar bottle pot spice cheese tool material",
        needs = { { "barrel crate sack", "barrels, crates and sacks" }, { "keg winerack", "kegs or wine racks" }, { "rack shelf", "storage shelves" }, { "wallfood foodrack", "food to hang up" } },
        fit = { barrel = 0.5 }, full = 0.5, pictures = 0.6, fillers = 1.8, isWorkplace = true, noRugs = true, also = "drop",
    },
    {
        id = "workshop", label = "Workshop",
        info = "Crafting stations and workbenches along the walls, tools and materials, and storage.",
        option = { title = "Crafting stations:", step = "station", amounts = "auto 2 4 8" },
        steps = {
            { "wall", "station", name = "station", first = 11, most = 3, per = 9 },
            { "wall", "workbench kitchentable", first = 9, most = 1, per = 22 },
            { "wall", "workstation", first = 8, most = 1, per = 14 },
            { "wall", "rack cupboard", first = 5, most = 1, per = 20 },
            { "pile", "crate barrel sack", first = 4, most = 1, per = 18 },
            { "wall", "trunk firewood", first = 3, most = 1, per = 25 },
            { "island", "workbench kitchentable table", first = 3, most = 1, per = 1000, from = 28 },
            { "wall", "dummy", first = 2, most = 1, per = 1000 },
            { "desk", first = 1, most = 1, per = 1000, from = 24 },
        },
        walls = { { "shelf", 2 }, { "plaque", 1 }, { "notice map", 0.8 }, { "banner", 0.7 }, { "painting", 0.5 } },
        floor = "crate barrel sack firewood basket",
        tops = { table = "work", kitchentable = "work", workbench = "work", sidetable = "work", desk = "work", dresser = "work", sideboard = "work", trunk = "work" },
        shelf = "tool material jar alchemy",
        needs = { { "station workstation", "crafting stations" }, { "workbench kitchentable table", "a workbench" }, { "tool", "tools" }, { "material", "materials" }, { "crate barrel", "crates and barrels" } },
        full = 0.44, isWorkplace = true, pictures = 0.7,
    },
    {
        id = "lab", label = "Alchemist's lab",
        info = "Tables full of flasks and open books, shelves with jars, a cauldron and strange plants.",
        option = { title = "Work tables:", step = "desk", amounts = "auto 1 2" },
        steps = {
            { "desk", "workbench desk", first = 12, most = 1, per = 24 },
            { "wall", "bookcase rack cupboard", first = 9, most = 2, per = 12 },
            { "wall", "station", first = 7, most = 1, per = 45 },
            { "island", "table kitchentable workbench", first = 6, most = 1, per = 60, from = 16 },
            { "wall", "cauldron", first = 8, most = 1, per = 1000 },
            { "wall", "press", first = 2, most = 1, per = 1000, from = 16 },
            { "wall", "lectern", first = 5, most = 1, per = 1000 },
            { "wall", "terrarium science displaycase", first = 4, most = 1, per = 16 },
            { "pile", "crate barrel amphora", first = 2, most = 1, per = 30 },
            { "nook", first = 0, most = 1, per = 1000, from = 24 },
            { "wall", "trunk", first = 1, most = 1, per = 40 },
        },
        walls = { { "shelf", 3 }, { "map", 1.2 }, { "wallfood", 1.2 }, { "painting", 0.8 }, { "tapestry", 0.6 }, { "relief trophy", 0.5 } },
        floor = "plant amphora terrarium science barrel",
        tops = { table = "alchemy", desk = "alchemy", workbench = "alchemy", kitchentable = "alchemy", sidetable = "alchemy", dresser = "alchemy", sideboard = "alchemy" },
        shelf = "alchemy jar bottle terrarium spice science",
        needs = { { "alchemy", "flasks and vials" }, { "desk workbench table", "a work table" }, { "bookcase rack shelf", "shelves" }, { "jar bottle", "jars and bottles" }, { "cauldron", "a cauldron" } },
        full = 0.42, isWorkplace = true, also = "drop",
    },
    {
        id = "inventor", label = "Inventor's workshop",
        info = "Dwarven and clockwork machines along the walls, a work table full of parts, and plans everywhere.",
        option = { title = "Machines:", step = "machine", amounts = "auto 1 3" },
        steps = {
            { "wall", "machine", name = "machine", first = 12, most = 2, per = 9 },
            { "desk", "workbench desk", first = 11, most = 1, per = 40 },
            { "wall", "station workstation", first = 6, most = 1, per = 24 },
            { "island", "workbench table kitchentable", first = 6, most = 1, per = 1000, from = 20 },
            { "wall", "bookcase rack cupboard", first = 5, most = 1, per = 18 },
            { "wall", "science displaycase lectern", first = 4, most = 1, per = 24 },
            { "center", "machine science", first = 3, most = 1, per = 1000, from = 40 },
            { "pile", "crate barrel", first = 2, most = 1, per = 30 },
            { "wall", "trunk", first = 1, most = 1, per = 35 },
        },
        walls = { { "map", 2.5 }, { "shelf", 2 }, { "plaque relief", 1.2 }, { "painting", 0.7 }, { "banner", 0.6 } },
        floor = "crate machine barrel science",
        tops = { table = "invent", kitchentable = "invent", workbench = "invent", sidetable = "invent", desk = "invent", dresser = "invent", sideboard = "invent",
            trunk = "invent" },
        shelf = "tool material science jar",
        needs = { { "machine", "Dwarven or clockwork machines" }, { "workbench desk table", "a work table" }, { "tool material", "tools and parts" }, { "map paper", "maps and plans" },
            { "science", "a globe or an hourglass" } },
        full = 0.42, isWorkplace = true, odd = "machine magiclight", oddThemes = "dwarven clockwork",
    },
    {
        id = "music", label = "Music room",
        info = "Instruments on a small stage, chairs in front of it, and a sofa to listen.",
        option = { title = "Sitting areas:", step = "sitting", amounts = "auto 0 1 2", others = { hearth = { noSeats = true } } },
        steps = {
            { "stage", "instrument musicbox", first = 14, most = 1, per = 1000 },
            { "sitting", first = 6, most = 1, per = 45, from = 22 },
            { "wall", "instrument musicbox", first = 5, most = 1, per = 14 },
            { "nook", first = 4, most = 1, per = 30 },
            { "wall", "bookcase", first = 3, most = 1, per = 35 },
            { "wall", "dresser sideboard", first = 3, most = 1, per = 45 },
            { "hearth", first = 2.5, most = 1, per = 1000, from = 36 },
            { "wall", "statue bust", first = 1, most = 1, per = 40 },
        },
        walls = { { "painting", 2.5 }, { "tapestry banner", 2 }, { "mirror", 0.6 }, { "plaque relief", 0.5 } },
        floor = "plant statue vase bust",
        tops = { sidetable = "music", dresser = "music", sideboard = "music" },
        shelf = "instrument figurine vase",
        isCozy = true,
        needs = { { "instrument", "instruments" }, { "chair stool bench", "chairs" }, { "sofa armchair", "a sofa" } },
        fit = { throne = -3 },
    },
    {
        id = "gallery", label = "Gallery, trophies",
        info = "Statues and display cases with space around them, paintings and trophies, a bench to look at them.",
        option = { title = "Free exhibits:", step = "exhibit", amounts = "auto 0 1 3" },
        steps = {
            { "center", "displaycase statue bust pedestal", name = "exhibit", first = 11, most = 1, per = 60, from = 14 },
            { "wall", "displaycase pedestal statue bust", first = 10, most = 3, per = 9 },
            { "center", "bench", first = 5, most = 1, per = 70, from = 24 },
            { "row", "bench", first = 4, most = 1, per = 60 },
            { "wall", "dresser sideboard", first = 2, most = 1, per = 50 },
            { "wall", "easel", first = 2, most = 1, per = 60 },
            { "nook", first = 1, most = 1, per = 1000 },
            { "wall", "terrarium science standmirror clock", first = 1, most = 1, per = 30 },
        },
        walls = { { "painting", 4 }, { "trophy", 3 }, { "tapestry", 1 }, { "relief plaque", 1.5 }, { "banner", 0.7 }, { "map", 0.5 } },
        floor = "plant statue vase amphora bust",
        tops = { sidetable = "display", dresser = "display", sideboard = "display" },
        needs = { { "statue bust displaycase", "statues or display cases" }, { "painting", "paintings" }, { "trophy", "trophies" }, { "figurine vase bust", "figurines for the pedestals" }, { "bench", "a bench" } },
        pictures = 1.6, full = 0.34,
    },
    {
        id = "shrine", label = "Shrine, chapel",
        info = "An altar between lights, rows of benches that face it, statues, incense and candles.",
        option = { title = "Benches:", choices = {
            { id = "auto", label = "In rows" },
            { id = "none", label = "None", skip = "row", change = { altar = { noRows = true } } },
        } },
        steps = {
            { "altar", "altar pedestal", first = 15, most = 1, per = 1000 },
            { "wall", "statue bust", first = 6, most = 2, per = 16 },
            { "wall", "lectern", first = 5, most = 1, per = 1000 },
            { "wall", "basin urn pedestal", first = 4, most = 1, per = 25 },
            { "row", "bench pew", first = 3, most = 1, per = 30 },
            { "wall", "bookcase", first = 0, most = 1, per = 1000, from = 20 },
        },
        walls = { { "tapestry banner", 3 }, { "relief", 2 }, { "painting", 1.2 }, { "plaque", 1 } },
        floor = "plant statue vase urn amphora",
        tops = { sidetable = "altar", dresser = "altar", sideboard = "altar", trunk = "altar", table = "altar", desk = "study" },
        shelf = "sacred incense urn vase scroll",
        needs = { { "altar", "an altar" }, { "bench pew", "benches" }, { "sacred incense", "holy things and incense" }, { "statue", "a statue" } },
        fit = { brazier = 1.5 },
    },
    {
        id = "throne", label = "Throne room",
        info = "The throne across from the door between fires and banners, and long tables along the sides.",
        option = { title = "Thrones:", choices = {
            { id = "one", label = "One" },
            { id = "two", label = "Two, side by side", change = { throne = { isPair = true } } },
        } },
        steps = {
            { "throne", "throne armchair", first = 15, most = 1, per = 1000 },
            { "aisle", "table", first = 13, most = 1, per = 45, from = 24, benches = 0.8 },
            { "wall", "statue bust", first = 6, most = 2, per = 18 },
            { "hearth", first = 4, most = 1, per = 1000, from = 60, noSeats = true },
            { "center", "firepit", first = 1, most = 1, per = 1000, from = 90 },
            { "row", "bench pew", first = 3, most = 1, per = 35 },
            { "wall", "displaycase trunk sideboard", first = 2, most = 1, per = 45 },
        },
        walls = { { "banner", 4 }, { "tapestry", 2.5 }, { "trophy plaque", 1.2 }, { "painting", 1 }, { "relief", 1 } },
        floor = "statue plant vase brazier",
        tops = { table = "feast", sideboard = "feast", dresser = "feast", sidetable = "drinks" },
        hall = { uses = "table", shapes = { aisle = 1 }, benches = 0.8, first = 10, front = 420, aisle = 260, drops = "table aisle row" },
        needs = { { "throne", "a throne" }, { "banner tapestry", "banners" }, { "brazier floorlight", "braziers" }, { "table", "long tables" }, { "bench chair", "benches" }, { "statue", "statues" } },
        fit = { brazier = 2, throne = 2 }, pictures = 1.2,
    },
    {
        id = "garden", label = "Garden room",
        info = "Potted plants all around, a bench or a tea table between them, vases and a small statue.",
        option = { title = "Sitting areas:", step = "sitting", amounts = "auto 1 2" },
        steps = {
            { "sitting", first = 11, most = 1, per = 45, free = 24 },
            { "wall", "plant", first = 9, most = 4, per = 5 },
            { "table", "teatable table endtable", first = 6, most = 1, per = 40, free = 80, room = 12 },
            { "row", "bench pew", first = 5, most = 1, per = 25 },
            { "wall", "terrarium statue basin", first = 5, most = 1, per = 18 },
            { "center", "statue plant basin", first = 3, most = 1, per = 1000, from = 26 },
            { "nook", first = 2, most = 1, per = 30 },
            { "wall", "sideboard dresser workbench", first = 1, most = 1, per = 45 },
        },
        walls = { { "garland wreath", 2.5 }, { "painting", 1.5 }, { "shelf", 1.2 }, { "tapestry", 0.6 }, { "relief", 0.5 } },
        floor = "plant vase amphora basket",
        tops = { table = "garden", sidetable = "garden", dresser = "garden", sideboard = "garden", workbench = "garden", pedestal = "garden" },
        shelf = "vase plant terrarium jar",
        isCozy = true,
        needs = { { "plant", "potted plants" }, { "bench sofa chair armchair", "a bench or chairs" }, { "teatable table", "a tea table" }, { "vase", "flowers in vases" }, { "teapot cup", "a teapot and cups" } },
        fit = { brazier = -2 }, fillers = 2, full = 0.42, also = "drop",
    },
    {
        id = "shop", label = "Shop",
        info = "A counter for the shopkeeper, goods on racks behind it, crates and baskets along the walls.",
        option = { title = "Display tables:", step = "island", amounts = "auto 0 1 2" },
        steps = {
            { "bar", "counter desk sideboard", first = 14, most = 1, per = 1000, length = 2, noStools = true },
            { "wall", "rack cupboard bookcase winerack", first = 9, most = 2, per = 10 },
            { "wall", "displaycase", first = 6, most = 1, per = 20 },
            { "pile", "crate barrel basket sack producebox", first = 5, most = 1, per = 12 },
            { "island", "table kitchentable", first = 5, most = 1, per = 50, from = 20, noStools = true },
            { "wall", "trunk foodrack", first = 3, most = 1, per = 25 },
            { "row", "bench stool chair", first = 0, most = 1, per = 50 },
        },
        walls = { { "shelf", 3 }, { "tapestry banner", 1 }, { "plaque notice", 1.2 }, { "painting", 0.7 }, { "wallfood", 0.8 } },
        floor = "crate barrel basket plant amphora sack",
        tops = { table = "goods", counter = "goods", sideboard = "goods", dresser = "goods", sidetable = "goods", kitchentable = "goods", desk = "goods", trunk = "goods" },
        shelf = "jar bottle vase material trinket pot jewelry",
        needs = { { "counter", "a counter" }, { "rack shelf bookcase", "shelves for goods" }, { "crate barrel basket", "crates and baskets" }, { "jar bottle vase trinket", "goods to sell" }, { "displaycase", "a display case" } },
        full = 0.42, isWorkplace = true, also = "drop",
    },
    {
        id = "crypt", label = "Crypt, dungeon",
        info = "Coffins along the walls, an altar with candles, urns and bones. Creepy on purpose.",
        option = { title = "Coffins:", step = "coffin", amounts = "auto 1 2 6" },
        steps = {
            { "altar", "altar", first = 11, most = 1, per = 1000, noRows = true },
            { "wall", "coffin", name = "coffin", first = 11, most = 2, per = 11 },
            { "wall", "torture cage", first = 7, most = 1, per = 14 },
            { "wall", "statue pedestal", first = 6, most = 1, per = 18 },
            { "wall", "remains", first = 3, most = 1, per = 14 },
            { "wall", "bookcase workbench", first = 1, most = 1, per = 45 },
            { "pile", "barrel crate amphora", first = 0, most = 1, per = 35 },
        },
        walls = { { "relief", 2 }, { "banner tapestry", 2 }, { "trophy plaque", 1 } },
        floor = "urn statue amphora remains",
        tops = { table = "ritual", workbench = "ritual", kitchentable = "ritual", sidetable = "ritual", dresser = "ritual", sideboard = "ritual", pedestal = "ritual",
            altar = "ritual", coffin = "ritual", desk = "ritual" },
        shelf = "urn remains sacred jar",
        needs = { { "coffin", "coffins" }, { "altar", "an altar" }, { "urn remains", "urns and bones" }, { "candle brazier", "candles or braziers" } },
        fit = { brazier = 1 }, pictures = 0.7, noRugs = true, odd = "remains torture cage coffin magiclight", oddThemes = "daedric vampiric ayleid",
    },
}
Styles.LIST = LIST

------------------------------------------------------------------------
-- Which furnishings a style can use
------------------------------------------------------------------------

-- Every room takes these.
local ALWAYS = "candle lamp lantern floorlight sconce chandelier hanglight brazier magiclight rug pelt pillow footstool runner"
-- The groups that choose for themselves, and what they choose from.
local GROUP_USES = {
    bed = "bed bedroll nightstand endtable trunk",
    table = "table chair armchair stool bench",
    aisle = "table chair armchair stool bench",
    sitting = "sofa pew bench armchair chair teatable endtable gametable",
    hearth = "fireplace armchair chair endtable teatable sofa hearthtool firewood",
    desk = "desk workbench chair armchair stool",
    office = "chair armchair stool bookcase",
    nook = "armchair chair endtable nightstand teatable footstool",
    seat = "armchair chair",
    row = "endtable plant nightstand teatable",
    sidetable = "endtable nightstand teatable chair armchair",
    bar = "barstool stool keg winerack cupboard rack bookcase sideboard barrel",
    altar = "bench pew chair statue",
    throne = "statue bench",
    stage = "chair stool bench armchair",
    island = "stool barstool",
    bath = "divider stool endtable basket",
    bookpiles = "bookpile",
    stacks = "bookcase",
}
local MAIN_FAMILIES = { bed = true, table = true, lowtable = true, desk = true, seat = true, storage = true, bookcase = true, trunk = true,
    hearth = true, counter = true }

local AMOUNT_LABELS = { auto = "By room size", ["0"] = "None", ["1"] = "One", ["2"] = "Two", ["3"] = "Three", ["4"] = "Four", ["5"] = "Five", ["6"] = "Six", ["8"] = "Eight" }

local function PrepareOption(option)
    if option.step then
        option.choices = {}
        for _, amount in ipairs(Split(option.amounts)) do
            local choice = { id = amount, label = AMOUNT_LABELS[amount] }
            if amount ~= "auto" then
                choice.change = { [option.step] = { most = tonumber(amount), per = 100000, from = 0, isExact = true,
                    -- What you asked for comes before the rest.
                    isWanted = #option.choices > 0 } }
                for name, fields in pairs(option.others or {}) do choice.change[name] = fields end
            end
            if amount == "0" then choice.skip = option.step end
            option.choices[#option.choices + 1] = choice
        end
    end
    for _, choice in ipairs(option.choices) do choice.skip, choice.change = Split(choice.skip or ""), choice.change or {} end
end

-- Fills in what can be told from the data. All from AutoDecorator_Tops.lua: topUses, name of an
-- arrangement -> list of uses; usualTops, kind of surface -> name of its usual arrangement;
-- comesFrom, kind of surface -> what a style must have to have such a surface.
function Styles.Prepare(topUses, usualTops, comesFrom)
    for index, style in ipairs(LIST) do
        style.index = index
        style.set = {}            -- use -> true
        style.main = {}           -- the same without small things and what hangs on walls
        style.order = {}          -- the same as a list, the most important ones first
        local function Take(uses)
            for _, use in ipairs(type(uses) == "string" and Split(uses) or uses or {}) do
                if not style.set[use] then
                    style.set[use] = true
                    style.order[#style.order + 1] = use
                end
            end
        end
        table.sort(style.steps, function(a, b) return a.first > b.first end)
        for number, step in ipairs(style.steps) do
            step.group, step.number = step[1], number
            step.name = step.name or step.group
            step.key = step[1] .. " " .. (step[2] or step.role or "")
            step.uses = step[2] and Split(step[2]) or nil
            step.lead = step.lead and Split(step.lead) or nil
            Take(step.lead)
            Take(step.uses)
        end
        for _, step in ipairs(style.steps) do Take(GROUP_USES[step.group]) end
        PrepareOption(style.option)
        local hall = style.hall
        if hall then
            hall.group, hall.first, hall.most, hall.per = "hall", hall.first or 20, 1, 100000
            hall.uses, hall.instead = Split(hall.uses), {}
            for _, group in ipairs(Split(hall.drops or "table nook seat sidetable")) do hall.instead[group] = true end
        end
        if style.isMixed then
            for use, family in pairs(AD.Catalog.FAMILY) do
                if MAIN_FAMILIES[family] then style.main[use] = true end
            end
        else
            for use in pairs(style.set) do style.main[use] = true end
        end
        Take(ALWAYS)
        for _, wall in ipairs(style.walls) do
            wall.uses, wall.weight = Split(wall[1]), wall[2]
            Take(wall.uses)
        end
        style.floorUses = Split(style.floor)
        Take(style.floorUses)
        Take(style.also)
        -- given: only what the style itself says.
        style.given, style.tops = style.tops or {}, {}
        local groups = {}
        for _, step in ipairs(style.steps) do
            groups[step.group] = true
            if step.isBuffet then groups.isBuffet = true end
        end
        -- In a fixed order: pairs has none.
        local names = {}
        for surface, name in pairs(usualTops) do
            name = style.given[surface] or name
            style.tops[surface] = name
            local source = comesFrom[surface] or surface
            if style.isMixed or style.set[source] or groups[source] then names[#names + 1] = name end
        end
        table.sort(names)
        for _, name in ipairs(names) do Take(topUses[name]) end
        style.shelfUses = Split(style.shelf or "vase figurine jar jewelry goblet science bust trinket magic remains")
        Take(style.shelfUses)
        style.fit = style.fit or {}
        style.oddUses = {}
        for _, use in ipairs(Split(style.odd or "")) do style.oddUses[use] = true end
        for _, theme in ipairs(Split(style.oddThemes or "")) do style.oddUses[theme] = true end
        for _, need in ipairs(style.needs) do need.uses, need.text = Split(need[1]), need[2] end
    end
end

-- Returns the mixed one for a style that doesn't exist.
function Styles.Get(id)
    for _, style in ipairs(LIST) do
        if style.id == id then return style end
    end
    return LIST[1]
end

-- The choice of the style's option with this id, else the usual one.
function Styles.GetChoice(style, id)
    for _, choice in ipairs(style.option.choices) do
        if choice.id == id then return choice end
    end
    return style.option.choices[1]
end

local function Change(fields, changes)
    if not changes then return fields end
    local copy = {}
    for name, value in pairs(fields) do copy[name] = value end
    for name, value in pairs(changes) do copy[name] = value end
    return copy
end

-- The style's steps and its hall, the way a choice wants them.
function Styles.GetSteps(style, choice)
    local steps = {}
    for _, step in ipairs(style.steps) do
        local isSkipped = false
        for _, name in ipairs(choice.skip) do isSkipped = isSkipped or step.name == name end
        if not isSkipped then steps[#steps + 1] = Change(step, choice.change[step.name]) end
    end
    return steps, style.hall and Change(style.hall, choice.hall)
end

-- May a room in this style have such a thing? The mixed one takes all that isn't odd or in need
-- of a room of its own.
local NOT_MIXED = {}
for _, use in ipairs(Split("station workstation dummy tub altar press stove torture cage coffin machine corner buffet wallfood gift")) do
    NOT_MIXED[use] = true
end

local function TakesUse(style, use, useOdd)
    if AD.Catalog.ODD[use] and not useOdd and not style.oddUses[use] then return false end
    if style.isMixed then return not NOT_MIXED[use] end
    return style.set[use] == true
end

-- The same for a model. oddTheme: the name of a creepy or magical look, nil for all others.
function Styles.TakesModel(style, model, useOdd)
    if model.oddTheme and not useOdd and not style.oddUses[model.oddTheme] then return false end
    return TakesUse(style, model.kind, useOdd)
end
