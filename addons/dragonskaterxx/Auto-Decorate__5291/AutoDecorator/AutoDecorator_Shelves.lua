-- Auto Decorator: books in bookcases. Pure math, no game calls.
--
-- The game doesn't tell where the boards of a bookcase are. The heights below were measured
-- on pictures of the empty bookcases. When you put something in a bookcase by hand, the addon
-- also learns from that (see LearnBoards in AutoDecorator_Stock.lua).

local AD = AutoDecorator
local Layout = AD.Layout
local Planner = AD.Planner
local Shelves = {}
AD.Shelves = Shelves

-- Icon of the bookcase, which is the same in every language -> its boards from the bottom up,
-- in thousandths of its height. w is the width between the side posts, the same way.
-- Bookcases that already have books in them are left out.
local BOARDS = {
    alt_fur_cabinet003 = "75 235 405",
    alt_fur_cabinet004 = "75 235 405",
    apc_fur_bookshelfmedium001 = "220 386 535 672",
    arg_duc_bookcase003 = "113 394 714",
    arg_fur_bookshelves001 = "471 617 763",
    ayl_duc_bookcasesmallstackable002 = "349 511 679",
    bad_fur_dedhighbookshelf001 = "262 397 543 684",
    bad_fur_dedlowbookshelf001 = "155 313 453 600 751",
    bad_fur_leybookcase001 = "295 601",
    bad_fur_leybookcasetall001 = "257 411 559 701",
    bad_fur_leybookcasetall002 = "122 322 518 730",
    bre_fur_bookcasetall001 = "115 277 437 603 779",
    bre_fur_bookcasetall002 = "w720 177 343 509 668 833",
    chl_fur_bookcaselow001 = "w780 376 557 740",
    els_fur_lowbookcase001 = "241 444 602 772",
    els_fur_medbookcase001 = "369 556 713",
    nib_fur_bookcasetall001 = "115 277 437 603 779",
    nib_fur_bookcasetall002 = "w720 177 343 509 668 833",
    nor_duc_shelflarge001 = "136 420 720",
    nor_duc_shelflarge002 = "138 431 715",
    nor_fur_bookcaselrg001 = "190 333 484 636 782",
    nor_fur_bookcasesm001 = "224 440 658",
    orc_fur_wtgbookcase001 = "203 464 627 802",
    orc_fur_wtgbookshelf001 = "203 464 627 802",
    orc_fur_wtgbookshelf002 = "203 361 523 672 831",
    red_fur_bookcasetall001 = "327 465 585",
    red_fur_varbookcase002 = "220 383 528 659 781",
    skr_fur_armoir002 = "556 769",
    skr_fur_armoirfancy002 = "522 668 800",
    skr_fur_bookshelf001 = "135 368 579 783",
    skr_fur_bookshelf002 = "150 361 569 782",
    skr_fur_bookshelffancy001 = "165 337 485 629 793",
    skr_fur_bookshelffancy002 = "173 343 502 641 791",
    skr_fur_bookshelffancy003 = "70 196 328 464 586 711 834",
    skr_fur_bookshelffancy004 = "68 190 319 452 577 702 831",
    skr_fur_bookshelffancy005 = "172 402 621 820",
    skr_fur_bookshelffancy006 = "368 500 644 783",
    skr_fur_markbookshelf001 = "414 602 770",
    skr_fur_vampirebookcase001 = "310 478 628 763",
    skr_fur_vampirebookcase002 = "59 245 416 591 767",
    skr_fur_vampirelabbookcase001 = "75 296 511 729",
    sum_fur_highbookcase001 = "171 330 483 631",
    sys_fur_drubookshelflow001 = "149 374 568 742",
    sys_fur_merchantcounterhutch003 = "187 385 663",
    tlv_fur_necbookcasehigh001 = "319 462 587 729",
    vrd_fur_hlabookcase001 = "61 313 558 782",
    vrd_fur_telshelvesorganic001 = "154 464 759",
}

local SAME_BOARD = 22             -- a height you showed by hand replaces a measured one this close
local BOARD_THICKNESS = 7
local TOP_SHARE = 0.88            -- under the top of a bookcase
local USUAL_WIDTH = 740           -- between the side posts, in thousandths
local BACK, FRONT = -0.6, 0.86    -- where a board begins and ends, from the middle of the bookcase
local SPARE = 2                   -- above things on a board
local EYE_LEVEL = 165
local LEAST_BOOKS, MOST_BOOKS = 2, 5 -- per bookcase
local MOST_SMALL = 2              -- vases and the like per bookcase
local SMALLEST_LEAN, LARGEST_LEAN = 0.14, 0.26 -- 8 to 15 degrees

local NONE = {}

local abs, floor, min, max = math.abs, math.floor, math.min, math.max
local GetOverlap = Layout.GetOverlap
local NewPiece, Add, GetLeft = Planner.NewPiece, Planner.Add, Planner.GetLeft

-- Heights of the boards above the bottom of a bookcase, or nil when nothing is known; and the
-- share of its width between the posts.
-- learned: the ones you showed by hand, also from the bottom of the bookcase.
function Shelves.GetBoards(icon, height, learned)
    local boards = {}
    local shares = BOARDS[(icon or ""):lower():match("housing_([%w_]+)") or ""] or ""
    local width = tonumber(shares:match("w(%d+)")) or USUAL_WIDTH
    for share in shares:gsub("w%d+", ""):gmatch("%d+") do boards[#boards + 1] = share * height / 1000 end
    for _, known in ipairs(learned or {}) do
        local nearest
        for i, board in ipairs(boards) do
            if abs(board - known) < SAME_BOARD and (not nearest or abs(board - known) < abs(boards[nearest] - known)) then
                nearest = i
            end
        end
        boards[nearest or #boards + 1] = known
    end
    table.sort(boards)
    return #boards > 0 and boards or nil, width / 1000
end

------------------------------------------------------------------------
-- One bookcase
------------------------------------------------------------------------

-- Puts a piece into a bookcase: side is its middle from the middle of the case, out the same
-- toward the front, bottom its height above the floor. hw, hd and height are what it takes up.
local function PutInCase(layout, case, piece, side, out, bottom, height)
    piece.x = case.x + case.ax * out + case.az * side
    piece.z = case.z + case.az * out - case.ax * side
    piece.px, piece.pz, piece.on = case.px, case.pz, case
    piece.base, piece.top = bottom, bottom + height
    for _, list in ipairs({ layout.solids, layout.hanging }) do
        for _, other in ipairs(list) do
            if other ~= case and piece.base < other.top and piece.top > other.base
                and GetOverlap(piece.x, piece.z, piece.ax, piece.az, piece.hd, piece.hw,
                    other.x, other.z, other.ax, other.az, other.hd, other.hw) > 1 then
                return false
            end
        end
    end
    Add(layout, piece, "tops")
    return true
end

-- An open book or a pile of them can't stand.
local function CanStand(model, space)
    return model.kind == "book" and model.width < model.depth and model.height >= 3
        and model.height <= model.width * 0.5 and model.depth <= space.clear and model.width + 7 <= space.depth
end

local function CanLie(model, space)
    return model.height <= space.clear and model.width + 9 <= space.depth and model.depth + 10 <= space.width - space.used
end

-- Takes a book that's left. taken: the ones already chosen for this board. Copies of one book
-- don't stand next to each other if there are others.
local function TakeBook(ctx, layout, space, fits, taken)
    return Planner.Pick(ctx, layout, ctx.stock.book, function(model)
        if not fits(model, space) then return nil end
        local count = 0
        for _, other in ipairs(taken) do
            if other == model then count = count + 1 end
        end
        if count >= GetLeft(ctx, layout, model) then return nil end
        return -2 * count
    end)
end

-- The things on one board are put from one end (hand 1: its right, -1: its left) toward the
-- other. space.used is how much of the board is taken from that end.
local function GetSide(space, halfWidth)
    return space.hand * (space.width / 2 - space.used - halfWidth)
end

-- Books side by side, spines to the front. The last one leans against the others, a single
-- one against the side of the bookcase. Returns how many.
local function StandBooks(ctx, layout, space, wanted)
    local books = {}
    for i = 1, wanted do
        books[i] = TakeBook(ctx, layout, space, CanStand, books)
        if not books[i] then break end
    end
    -- The tallest one at the end of the board, so that the leaning one has something to lean on.
    table.sort(books, function(a, b) return a.depth > b.depth end)
    local placed = 0
    for i, model in ipairs(books) do
        local tall, thick = model.depth, model.height
        local lean = 0
        if i == #books and (i > 1 or ctx.random() < 0.8) then
            lean = SMALLEST_LEAN + ctx.random() * (LARGEST_LEAN - SMALLEST_LEAN)
        end
        local sin, cos = math.sin(lean), math.cos(lean)
        local width, height = thick * cos + tall * sin, tall * cos + thick * sin
        if height > space.clear then lean, width, height = 0, thick, tall end
        -- The house's limit may be reached before all of them are placed.
        if space.used + width > space.width or GetLeft(ctx, layout, model) < 1 then break end
        local book = NewPiece(model, "book")
        book.ax, book.az = space.case.ax, space.case.az
        book.hw, book.hd = width / 2, model.width / 2
        book.isStanding, book.lean = true, lean ~= 0 and space.hand * lean or nil
        -- Nobody lines them up perfectly.
        local out = space.front - book.hd - 3 - ctx.random() * 4
        if not PutInCase(layout, space.case, book, GetSide(space, book.hw), out, space.bottom, height) then break end
        space.used = space.used + width + 0.5
        placed = placed + 1
    end
    return placed
end

-- Books on top of each other, each a little askew. Returns how many.
local function StackBooks(ctx, layout, space, wanted)
    local case, height, placed = space.case, 0, 0
    local under
    local clear = space.clear
    while placed < wanted do
        local model = TakeBook(ctx, layout, space, CanLie, NONE)
        if not model or under and (model.width > under.model.width + 4 or model.depth > under.model.depth + 4) then break end
        local book = NewPiece(model, "book")
        -- Its spine is at its left, and has to look to the front.
        local askew = (ctx.random() - 0.5) * (placed == 0 and 0.2 or 0.5)
        local sin, cos = math.sin(askew), math.cos(askew)
        book.ax, book.az = case.az * cos + case.ax * sin, case.az * sin - case.ax * cos
        local halfSide, halfOut = book.hd * cos + book.hw * abs(sin), book.hw * cos + book.hd * abs(sin)
        local side, out
        if under then
            side, out = space.stackSide, space.stackOut
        else
            side = GetSide(space, halfSide + 2 + ctx.random() * 6)
            out = space.front - halfOut - 3
            space.stackSide, space.stackOut, space.stackWidth = side, out, halfSide * 2 + 8
        end
        if not PutInCase(layout, case, book, side, out, space.bottom + height, model.height) then break end
        height, placed, under = height + model.height, placed + 1, book
        space.clear = space.clear - model.height
    end
    space.clear = clear
    if placed > 0 then space.used = space.used + space.stackWidth + 2 end
    return placed
end

local function FitsBoard(model, space)
    if not Planner.TOP_ROLES[model.role] or model.role == "toplight" or model.height > space.clear or model.depth > space.depth - 4 or model.width > 60
        or model.width + 10 > space.width - space.used then return nil end
    -- Taller ones fill the space better, up to a point.
    return min(model.height / space.clear, 0.7)
end

-- A vase or a cup at the other end of a board.
local function PutSmallThing(ctx, layout, space)
    -- Something else every time.
    local uses = ctx.style.shelfUses
    local first = floor(ctx.random() * #uses)
    for i = 0, #uses - 1 do
        local model = Planner.Pick(ctx, layout, ctx.uses[uses[(first + i) % #uses + 1]], FitsBoard, space)
        if model then
            local piece = NewPiece(model, model.role)
            piece.ax, piece.az = space.case.ax, space.case.az
            local spare = space.width - space.used - model.width
            local side = -space.hand * (space.width / 2 - piece.hw - (0.15 + ctx.random() * 0.35) * spare)
            local out = space.front - piece.hd - 4 - ctx.random() * max(0, space.depth - model.depth - 8) * 0.5
            return PutInCase(layout, space.case, piece, side, out, space.bottom, model.height)
        end
    end
    return false
end

-- The boards of a bookcase, those people look at first.
local function GetSpaces(ctx, case)
    local spaces, boards = {}, case.model.boards
    local hand = ctx.random() < 0.5 and 1 or -1
    for i, board in ipairs(boards) do
        local limit = boards[i + 1] and boards[i + 1] - BOARD_THICKNESS or max(case.model.height * TOP_SHARE, board + 20)
        spaces[i] = {
            case = case, bottom = case.base + board + (case.model.lift or 0), clear = limit - board - SPARE,
            width = case.hw * 2 * case.model.innerWidth, front = case.hd * FRONT, depth = case.hd * (FRONT - BACK), used = 0,
        }
        spaces[i].rank = abs(spaces[i].bottom - EYE_LEVEL) / 60 + ctx.random()
    end
    table.sort(spaces, function(a, b) return a.rank < b.rank end)
    for _, space in ipairs(spaces) do
        -- Not all at the same end.
        space.hand = hand
        hand = ctx.random() < 0.75 and -hand or hand
    end
    return spaces
end

local function FillCase(ctx, layout, case, books, smallThings)
    local placed = 0
    for _, space in ipairs(GetSpaces(ctx, case)) do
        if books > 0 then
            local wanted = min(books, ctx.random() < 0.45 and 3 or ctx.random() < 0.6 and 2 or 1)
            local isStack = ctx.random() < 0.3
            local count = isStack and StackBooks(ctx, layout, space, min(wanted, 2)) or StandBooks(ctx, layout, space, wanted)
            if count == 0 then
                -- This board is too low for the other way.
                count = isStack and StandBooks(ctx, layout, space, wanted) or StackBooks(ctx, layout, space, wanted)
            end
            books, placed = books - count, placed + count
        end
        if smallThings > 0 and ctx.random() < 0.6 and PutSmallThing(ctx, layout, space) then
            smallThings, placed = smallThings - 1, placed + 1
        end
        if books <= 0 and smallThings <= 0 then break end
    end
    return placed
end

------------------------------------------------------------------------
-- All bookcases of the room
------------------------------------------------------------------------

-- Does something already stand in a bookcase that was there before?
local function IsFilled(layout, case)
    for _, list in ipairs({ layout.solids, layout.hanging }) do
        for _, other in ipairs(list) do
            if other ~= case and other.base > case.base + 10 and other.base < case.top - 10
                and Layout.GetDistance(other.x, other.z, case.x, case.z, case.ax, case.az, case.hd, case.hw) <= 0 then
                return true
            end
        end
    end
    return false
end

local function CountLeft(ctx, layout, models)
    local count = 0
    for _, model in ipairs(models or {}) do count = count + max(0, GetLeft(ctx, layout, model)) end
    return count
end

local CASE_ROLES = { bookcase = true, tall = true, dresser = true }

-- A few books for every bookcase, and some for the tables. layout.emptyCases tells how many
-- bookcases got nothing.
function Planner.FillShelves(ctx, layout)
    layout.emptyCases = 0
    local cases = {}
    for _, piece in ipairs(layout.solids) do
        if CASE_ROLES[piece.role] and piece.model.boards and not piece.model.isFull
            and not (piece.isFixed and IsFilled(layout, piece)) then
            cases[#cases + 1] = piece
        end
    end
    if #cases == 0 then return end
    -- In a kitchen or a shop there are more pots than books.
    local style = ctx.style
    local isForBooks = style.isMixed or style.set.bookcase and not style.isWorkplace
    local share = CountLeft(ctx, layout, ctx.stock.book) * 0.75 / #cases
    local books = min(isForBooks and MOST_BOOKS or 2, max(LEAST_BOOKS, floor(share + 0.5)))
    local small = 0
    for _, use in ipairs(style.shelfUses) do small = small + CountLeft(ctx, layout, ctx.uses[use]) end
    local smallThings = min(isForBooks and MOST_SMALL or 6, small * 0.4 / #cases)
    for _, case in ipairs(cases) do
        local few = floor(smallThings) + (ctx.random() < smallThings % 1 and 1 or 0)
        if FillCase(ctx, layout, case, books + (ctx.random() < 0.3 and 1 or 0), few) == 0 then
            layout.emptyCases = layout.emptyCases + 1
        end
    end
end
