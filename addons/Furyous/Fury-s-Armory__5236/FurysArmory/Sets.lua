-- Fury's Armory: gear sets (2026.12.15.36, Albert: "for a LOT of trials we have to mix and match
-- sets with other players ... choose new sets to wear without having to create a whole new
-- variation").
--   A gear set is a name plus the pieces for one set location: Body, Jewelry, Monster, Back bar,
--   Mythic or One off. Which slots belong to which location is yours to change (Set locations).
--   Sets belong to the character, not to a variation: any set goes over any variation.
--   Wear puts the set's pieces on and touches nothing else. It runs the same Gear step as a load,
--   so Gear storage finds pieces in your bank and puts the replaced ones back.
--   Before anything moves, a set check counts the outfit you would end up in.
--   Mythic rule (Albert): a mythic takes a slot from a 5-piece set, so a piece of that set goes
--   on your shoulders to keep it whole, or on your head when the mythic is the shoulders or you
--   own no shoulder piece of it.
local A = FurysArmory

local function Clean(text) return zo_strformat("<<1>>", text or "") end

-- A to Z
A.SET_LOCS = {
    { id = "back",    label = "Back bar" },
    { id = "body",    label = "Body" },
    { id = "jewelry", label = "Jewelry" },
    { id = "monster", label = "Monster" },
    { id = "mythic",  label = "Mythic" },
    { id = "oneoff",  label = "One off" },
}
local LOC_NAME = {}
for _, l in ipairs(A.SET_LOCS) do LOC_NAME[l.id] = l.label end
function A.LocName(loc) return LOC_NAME[loc] or "?" end

-- top to bottom, as the character window shows them
A.SET_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
local SLOT_NAME = {
    [EQUIP_SLOT_HEAD] = "Head", [EQUIP_SLOT_SHOULDERS] = "Shoulders", [EQUIP_SLOT_CHEST] = "Chest",
    [EQUIP_SLOT_HAND] = "Hands", [EQUIP_SLOT_WAIST] = "Waist", [EQUIP_SLOT_LEGS] = "Legs",
    [EQUIP_SLOT_FEET] = "Feet", [EQUIP_SLOT_NECK] = "Neck", [EQUIP_SLOT_RING1] = "Ring 1",
    [EQUIP_SLOT_RING2] = "Ring 2", [EQUIP_SLOT_MAIN_HAND] = "Front bar, main hand",
    [EQUIP_SLOT_OFF_HAND] = "Front bar, off hand", [EQUIP_SLOT_BACKUP_MAIN] = "Back bar, main hand",
    [EQUIP_SLOT_BACKUP_OFF] = "Back bar, off hand",
}
function A.SlotName(e) return SLOT_NAME[e] or "?" end

-- The rows of the Set locations window: each bar is one row (both hands move together).
A.LOC_ROWS = {
    { name = "Head", slots = { EQUIP_SLOT_HEAD } },
    { name = "Shoulders", slots = { EQUIP_SLOT_SHOULDERS } },
    { name = "Chest", slots = { EQUIP_SLOT_CHEST } },
    { name = "Hands", slots = { EQUIP_SLOT_HAND } },
    { name = "Waist", slots = { EQUIP_SLOT_WAIST } },
    { name = "Legs", slots = { EQUIP_SLOT_LEGS } },
    { name = "Feet", slots = { EQUIP_SLOT_FEET } },
    { name = "Neck", slots = { EQUIP_SLOT_NECK } },
    { name = "Ring 1", slots = { EQUIP_SLOT_RING1 } },
    { name = "Ring 2", slots = { EQUIP_SLOT_RING2 } },
    { name = "Front bar weapons", slots = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND } },
    { name = "Back bar weapons", slots = { EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF } },
}

-- How the slots start out (Albert: body set, jewelry with the front bar, monster set).
local DEFAULT_LOC = {
    [EQUIP_SLOT_CHEST] = "body", [EQUIP_SLOT_HAND] = "body", [EQUIP_SLOT_WAIST] = "body",
    [EQUIP_SLOT_LEGS] = "body", [EQUIP_SLOT_FEET] = "body",
    [EQUIP_SLOT_NECK] = "jewelry", [EQUIP_SLOT_RING1] = "jewelry", [EQUIP_SLOT_RING2] = "jewelry",
    [EQUIP_SLOT_MAIN_HAND] = "jewelry", [EQUIP_SLOT_OFF_HAND] = "jewelry",
    [EQUIP_SLOT_HEAD] = "monster", [EQUIP_SLOT_SHOULDERS] = "monster",
    [EQUIP_SLOT_BACKUP_MAIN] = "back", [EQUIP_SLOT_BACKUP_OFF] = "back",
}

-- Set locations are the same on every character (one saved list).
function A.SlotLoc(e)
    local saved = A.SV().locations
    return saved and saved[e] or DEFAULT_LOC[e]
end

function A.SetSlotLoc(e, loc)
    local sv = A.SV()
    sv.locations = sv.locations or {}
    sv.locations[e] = loc
end

function A.ResetSlotLocs() A.SV().locations = nil end

function A.SlotsFor(loc)
    local out = {}
    for _, e in ipairs(A.SET_SLOTS) do
        if A.SlotLoc(e) == loc then out[#out + 1] = e end
    end
    return out
end

-- 2026.12.15.54 (Albert: Mythic said "No slot is marked Mythic yet" while he owns Oakensoul Ring):
-- the slots a set of this location starts with. Mythic works without marking a slot first: with
-- none marked, it gets the slots your own mythics go in (a ring: Ring 2).
function A.BaseSlots(loc, pool)
    local out = A.SlotsFor(loc)
    if loc ~= "mythic" or #out > 0 then return out end
    local has = {}
    for _, it in ipairs(pool or {}) do
        if A.PieceInfo(it.link).mythic then
            -- the last slot it fits (2026.12.15.56: this read the slot table before it existed)
            local last
            for _, e in ipairs(A.SET_SLOTS) do
                if A.PieceFits(it.link, e) then last = e end
            end
            if last then has[last] = true end
        end
    end
    for _, e in ipairs(A.SET_SLOTS) do
        if has[e] then out[#out + 1] = e end
    end
    return out
end

-- This character's gear sets: { [id] = { id, name, loc, tags = { dps, heal, tank }, slots, gear, at } }.
function A.Sets()
    local c = A.Char()
    c.sets = c.sets or {}
    c.nextSetId = c.nextSetId or 1
    c.wornSets = c.wornSets or {}
    return c.sets
end

------------------------------------------------------------------------------
-- Pieces
------------------------------------------------------------------------------
local FITS = {
    [EQUIP_TYPE_HEAD] = { EQUIP_SLOT_HEAD }, [EQUIP_TYPE_SHOULDERS] = { EQUIP_SLOT_SHOULDERS },
    [EQUIP_TYPE_CHEST] = { EQUIP_SLOT_CHEST }, [EQUIP_TYPE_HAND] = { EQUIP_SLOT_HAND },
    [EQUIP_TYPE_WAIST] = { EQUIP_SLOT_WAIST }, [EQUIP_TYPE_LEGS] = { EQUIP_SLOT_LEGS },
    [EQUIP_TYPE_FEET] = { EQUIP_SLOT_FEET }, [EQUIP_TYPE_NECK] = { EQUIP_SLOT_NECK },
    [EQUIP_TYPE_RING] = { EQUIP_SLOT_RING1, EQUIP_SLOT_RING2 },
    [EQUIP_TYPE_ONE_HAND] = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF },
    [EQUIP_TYPE_MAIN_HAND] = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_BACKUP_MAIN },
    [EQUIP_TYPE_TWO_HAND] = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_BACKUP_MAIN },
    [EQUIP_TYPE_OFF_HAND] = { EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_OFF },
}
local OFF_OF = { [EQUIP_SLOT_MAIN_HAND] = EQUIP_SLOT_OFF_HAND, [EQUIP_SLOT_BACKUP_MAIN] = EQUIP_SLOT_BACKUP_OFF }
local MAIN_OF = { [EQUIP_SLOT_OFF_HAND] = EQUIP_SLOT_MAIN_HAND, [EQUIP_SLOT_BACKUP_OFF] = EQUIP_SLOT_BACKUP_MAIN }
A.OFF_OF, A.MAIN_OF = OFF_OF, MAIN_OF

local infos = {}

-- What a piece is: { name, et, quality, trait, mythic, set, max }. set = its set's name, with
-- "Perfected" taken off so both kinds count as one set (the game counts them together).
function A.PieceInfo(link)
    local info = infos[link]
    if info then return info end
    local hasSet, setName, _, _, maxEquipped = GetItemLinkSetInfo(link, false)
    local trait = GetItemLinkTraitInfo(link)
    info = { name = Clean(GetItemLinkName(link)), et = GetItemLinkEquipType(link),
             quality = GetItemLinkFunctionalQuality(link), trait = "",
             mythic = GetItemLinkDisplayQuality(link) == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE }
    if trait ~= ITEM_TRAIT_TYPE_NONE then info.trait = Clean(GetString("SI_ITEMTRAITTYPE", trait)) end
    if hasSet then
        info.set = (Clean(setName):gsub("^Perfected ", ""))
        info.max = maxEquipped
        if maxEquipped == 1 then info.mythic = true end
    end
    infos[link] = info
    return info
end

function A.PieceFits(link, e)
    for _, slot in ipairs(FITS[A.PieceInfo(link).et] or {}) do
        if slot == e then return true end
    end
    return false
end

-- "Turning Tide Cuirass, Divines"
function A.PieceText(link)
    local info = A.PieceInfo(link)
    if info.trait ~= "" then return info.name .. ", " .. info.trait end
    return info.name
end

local RANK = { worn = 5, bag = 4, open = 3, bank = 2, chest = 1 }

-- Every piece of gear you own that this character can reach or see: what you wear, your bag, and
-- with Gear storage on your bank and the storage chests you opened since you logged in.
-- { kind, bag, slot, link, u, where }; kind "worn" for what you have on.
function A.SetPool()
    local pool = {}
    for _, e in ipairs(A.SET_SLOTS) do
        local link = GetItemLink(BAG_WORN, e)
        if link ~= "" then
            pool[#pool + 1] = { kind = "worn", bag = BAG_WORN, slot = e, link = link, where = "Worn",
                                u = Id64ToString(GetItemUniqueId(BAG_WORN, e)) }
        end
    end
    for _, it in ipairs(A.OwnedItems()) do
        if FITS[GetItemLinkEquipType(it.link)] and GetItemLinkActorCategory(it.link) ~= GAMEPLAY_ACTOR_CATEGORY_COMPANION then
            pool[#pool + 1] = it
        end
    end
    return pool
end

-- The pieces that can go in a slot, one line per kind of piece (copies count once, the nearest
-- copy named), A to Z. filter: part of a piece's or a set's name, lower case.
-- used (2026.12.15.40, Albert: "the item I picked for the front bar was on the list" of the back
-- bar): { [item id] = true }, the copies picked for the set's other slots. They are left out, so
-- a piece shows again only when you own another copy of it.
function A.PieceChoices(pool, e, filter, used)
    local best, out = {}, {}
    for _, it in ipairs(pool) do
        if not (used and used[it.u]) and A.PieceFits(it.link, e) then
            local info = A.PieceInfo(it.link)
            local words = zo_strlower(info.name .. " " .. (info.set or "") .. " " .. info.trait)
            if not filter or filter == "" or zo_plainstrfind(words, filter) then
                local sig = A.ItemSig(it.link)
                local have = best[sig]
                if not have then
                    best[sig] = it
                    out[#out + 1] = sig
                elseif RANK[it.kind] > RANK[have.kind] then
                    best[sig] = it
                end
            end
        end
    end
    local list = {}
    for _, sig in ipairs(out) do list[#list + 1] = best[sig] end
    table.sort(list, function(a, b)
        local ta, tb = zo_strlower(A.PieceText(a.link)), zo_strlower(A.PieceText(b.link))
        if ta ~= tb then return ta < tb end
        return A.PieceInfo(a.link).quality > A.PieceInfo(b.link).quality
    end)
    return list
end

-- 2026.12.15.53 (Albert searched "night terror" in a Body set and every slot said nothing fits:
-- his three pieces are jewelry): where the pieces with that in their name do fit. Returns
-- { { loc = "jewelry", n = 3 }, ... } in the order of A.SET_LOCS, without the location skip.
function A.PiecesElsewhere(pool, filter, skip)
    local count = {}
    for _, it in ipairs(pool) do
        local info = A.PieceInfo(it.link)
        if zo_plainstrfind(zo_strlower(info.name .. " " .. (info.set or "") .. " " .. info.trait), filter) then
            if info.mythic then
                -- a mythic is a Mythic set, whatever its slot is marked
                count.mythic = (count.mythic or 0) + 1
            else
                local seen = {}
                for _, slot in ipairs(FITS[info.et] or {}) do
                    local loc = A.SlotLoc(slot)
                    if loc and not seen[loc] then
                        seen[loc] = true
                        count[loc] = (count[loc] or 0) + 1
                    end
                end
            end
        end
    end
    local out = {}
    for _, l in ipairs(A.SET_LOCS) do
        if l.id ~= skip and count[l.id] then out[#out + 1] = { loc = l.id, n = count[l.id] } end
    end
    return out
end

-- Auto-fill: the best piece of a set you own for a slot. A worn one first, then your bag, then
-- the bank; the better quality among equals. used = { [item id] = true }: copies already picked.
function A.SetPieceFor(pool, set, e, used)
    local pick
    for _, it in ipairs(pool) do
        if not used[it.u] and A.PieceFits(it.link, e) then
            local info = A.PieceInfo(it.link)
            if info.set == set then
                if not pick or RANK[it.kind] > RANK[pick.kind]
                   or (RANK[it.kind] == RANK[pick.kind] and info.quality > A.PieceInfo(pick.link).quality) then
                    pick = it
                end
            end
        end
    end
    return pick
end

------------------------------------------------------------------------------
-- The set check (the same rules as the gear check you know): body and jewelry always count, of
-- the two bars the better one, a two-handed weapon counts twice. One off slots are left out.
------------------------------------------------------------------------------
local FRONT = { [EQUIP_SLOT_MAIN_HAND] = true, [EQUIP_SLOT_OFF_HAND] = true }
local BACK = { [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true }

-- outfit = { [equip slot] = { link, u } }. Gives { [set] = { best, max } } and the mythic's slot.
local function Count(outfit)
    local base, front, back, max, mythicAt = {}, {}, {}, {}, nil
    for e, piece in pairs(outfit) do
        local info = A.PieceInfo(piece.link)
        if info.mythic then mythicAt = e end
        if info.set and not info.mythic and A.SlotLoc(e) ~= "oneoff" then
            max[info.set] = info.max
            local n = info.et == EQUIP_TYPE_TWO_HAND and 2 or 1
            local into = FRONT[e] and front or (BACK[e] and back or base)
            into[info.set] = (into[info.set] or 0) + n
        end
    end
    local sets = {}
    for set, m in pairs(max) do
        sets[set] = { best = (base[set] or 0) + zo_max(front[set] or 0, back[set] or 0), max = m }
    end
    return sets, mythicAt
end

-- What the set check has to say about an outfit: a list of lines, empty when all is well.
function A.SetFindings(outfit)
    local sets, mythicAt = Count(outfit)
    local lines, shortByOne = {}, 0
    for set, s in pairs(sets) do
        if s.best > s.max then
            lines[#lines + 1] = zo_strformat("<<1>>: <<2>> pieces, the set only counts <<3>>", set, s.best, s.max)
        elseif s.best < s.max and ((s.max >= 3 and s.best >= 2) or s.max == 2) then
            lines[#lines + 1] = zo_strformat("<<1>>: <<2>> of <<3>>", set, s.best, s.max)
            if s.best == s.max - 1 then shortByOne = shortByOne + 1 end
        end
    end
    table.sort(lines)
    -- a mythic takes a slot, so one set one piece short is how it should be
    if mythicAt and #lines == 1 and shortByOne == 1 then return {} end
    return lines
end

------------------------------------------------------------------------------
-- Wearing
------------------------------------------------------------------------------
local function WornOutfit()
    local outfit = {}
    for _, e in ipairs(A.SET_SLOTS) do
        local link = GetItemLink(BAG_WORN, e)
        if link ~= "" then outfit[e] = { link = link, u = Id64ToString(GetItemUniqueId(BAG_WORN, e)) } end
    end
    return outfit
end

local function SamePiece(a, b)
    return a ~= nil and b ~= nil and (a.u == b.u or A.ItemSig(a.link) == A.ItemSig(b.link))
end

-- The piece a slot goes back to when a mythic leaves it: from the gear set you put on last for
-- that location, else from the saved set with the most pieces on you right now.
local function RestoreFor(e, outfit)
    local c = A.Char()
    local bestPiece, bestScore = nil, 0
    for id, set in pairs(A.Sets()) do
        local piece, on = nil, 0
        for _, g in ipairs(set.gear or {}) do
            if g.e == e then
                if not A.PieceInfo(g.link).mythic then piece = g end
            elseif SamePiece(outfit[g.e], g) then
                on = on + 1
            end
        end
        if piece then
            local score = on + (c.wornSets[set.loc] == id and 100 or 0)
            if score > bestScore then bestPiece, bestScore = piece, score end
        end
    end
    return bestPiece
end

-- The mythic rule. With a mythic in the outfit and a set one piece short, a piece of that set
-- you own goes on the shoulders (the head when the mythic is the shoulders, or no shoulder piece
-- is owned), as long as what is there now is a monster piece or nothing.
-- Gives the slot, the piece and the set's name, or nil and the set's name when none is owned.
local function MythicFill(outfit, pool)
    local sets, mythicAt = Count(outfit)
    if not mythicAt then return end
    local short = {}
    for set, s in pairs(sets) do
        if s.max >= 3 and s.best == s.max - 1 then short[#short + 1] = set end
    end
    if #short == 0 then return end
    table.sort(short)
    local used = {}
    for _, piece in pairs(outfit) do used[piece.u] = true end
    local order = { EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_HEAD }
    if mythicAt == EQUIP_SLOT_SHOULDERS then order = { EQUIP_SLOT_HEAD } end
    for _, set in ipairs(short) do
        for _, e in ipairs(order) do
            local there = outfit[e] and A.PieceInfo(outfit[e].link)
            local free = e ~= mythicAt and (not there or not there.set or there.max <= 2)
            if free then
                local it = A.SetPieceFor(pool, set, e, used)
                if it then return e, it, set end
            end
        end
    end
    return nil, nil, short[1]
end

-- Puts the outfit's changes on: set check first, then the Gear step.
--   gear     the pieces to put on ({ e, u, link }), in order
--   outfit   what you would wear afterwards
--   notes    lines for chat
--   onGo()   runs once it is decided (not on Cancel)
local function Go(name, gear, outfit, notes, onGo)
    local worn = WornOutfit()
    local list, mythics, back = {}, {}, {}
    for _, g in ipairs(gear) do
        if not SamePiece(worn[g.e], g) then
            -- 2026.12.15.47: only a piece of a saved gear set or variation may go back into the bank;
            -- anything else you had on stays in your bag
            if worn[g.e] and A.InSaved(worn[g.e].u, worn[g.e].link) then back[worn[g.e].u] = worn[g.e].link end
            -- the game allows one mythic, so a mythic goes on last, after the old one came off
            if A.PieceInfo(g.link).mythic then mythics[#mythics + 1] = g else list[#list + 1] = g end
        end
    end
    for _, g in ipairs(mythics) do list[#list + 1] = g end
    local function Run()
        if onGo then onGo() end
        if #notes > 0 then A.Msg(table.concat(notes, " ")) end
        if #list == 0 then
            A.Msg(name .. " is already on.")
            A.RefreshSets()
            return
        end
        A.WearGear(list, name, back)
    end
    local findings = A.SetFindings(outfit)
    if #findings == 0 then Run() return end
    local text = "With " .. name .. " on you would wear:\n\n" .. table.concat(findings, "\n")
        .. "\n\nNothing has moved yet. Put it on anyway? Cancel leaves everything as it is, so you can fix the set first."
    if #notes > 0 then text = text .. "\n\n" .. table.concat(notes, "\n") end
    A.Theme.Confirm("Set check", text, "Put it on anyway", Run)
end

-- pieces = { { e, u, link } }: a gear set's pieces, or one mythic.
local function Wear(name, pieces, onGo)
    if A.IsLoading() then A.Msg("Still loading. Try again in a moment.") return end
    local outfit = WornOutfit()
    local pool = A.SetPool()
    local notes, gear = {}, {}
    local oldAt, newMythic
    for e, piece in pairs(outfit) do
        if A.PieceInfo(piece.link).mythic then oldAt = e end
    end
    for _, g in ipairs(pieces) do
        if A.PieceInfo(g.link).mythic then newMythic = g end
    end
    if newMythic and oldAt and oldAt ~= newMythic.e and not SamePiece(outfit[oldAt], newMythic) then
        -- the game allows one mythic: the old one's slot gets its set piece back
        local restore = RestoreFor(oldAt, outfit)
        if not restore then
            A.Msg(zo_strformat("You wear <<1>>, and the game allows one mythic. No gear set of yours has a piece for that slot (<<2>>) to put in its place. Take it off yourself, then try again.",
                A.PieceInfo(outfit[oldAt].link).name, A.SlotName(oldAt)))
            return
        end
        notes[#notes + 1] = zo_strformat("<<1>> comes off (one mythic at a time); <<2>> goes in its place.", A.PieceInfo(outfit[oldAt].link).name, A.PieceInfo(restore.link).name)
        outfit[oldAt] = { link = restore.link, u = restore.u }
        gear[#gear + 1] = restore
        oldAt = nil
    end
    for _, g in ipairs(pieces) do
        if not newMythic and g.e == oldAt then
            notes[#notes + 1] = zo_strformat("Your mythic stays on (<<1>>), so <<2>> is left off.", A.SlotName(g.e), A.PieceInfo(g.link).name)
        else
            outfit[g.e] = { link = g.link, u = g.u }
            gear[#gear + 1] = g
            -- a two-handed weapon empties the other hand
            if OFF_OF[g.e] and A.PieceInfo(g.link).et == EQUIP_TYPE_TWO_HAND then outfit[OFF_OF[g.e]] = nil end
        end
    end
    local e, it, set = MythicFill(outfit, pool)
    if e then
        -- the set's own piece for that slot gives way
        for i = #gear, 1, -1 do
            if gear[i].e == e then
                notes[#notes + 1] = zo_strformat("<<1>> is left off.", A.PieceInfo(gear[i].link).name)
                table.remove(gear, i)
            end
        end
        outfit[e] = { link = it.link, u = it.u }
        gear[#gear + 1] = { e = e, u = it.u, link = it.link }
        notes[#notes + 1] = zo_strformat("Mythic on: <<1>> goes on your <<2>> to keep <<3>> whole.", A.PieceInfo(it.link).name, zo_strlower(A.SlotName(e)), set)
    elseif set then
        notes[#notes + 1] = zo_strformat("Mythic on: you own no shoulder or head piece of <<1>> to keep it whole, so your monster set stays.", set)
    end
    Go(name, gear, outfit, notes, onGo)
end

function A.WearSet(id)
    local set = A.Sets()[id]
    if not set then return end
    if #(set.gear or {}) == 0 then A.Msg(set.name .. " has no pieces yet. Press Edit and pick them.") return end
    Wear(set.name, set.gear, function() A.Char().wornSets[set.loc] = id end)
end

-- The mythics you own, one line per kind, A to Z.
function A.Mythics()
    local pool = A.SetPool()
    local seen, list = {}, {}
    for _, it in ipairs(pool) do
        if A.PieceInfo(it.link).mythic then
            local sig = A.ItemSig(it.link)
            if not seen[sig] then
                seen[sig] = it
                list[#list + 1] = sig
            elseif RANK[it.kind] > RANK[seen[sig].kind] then
                seen[sig] = it
            end
        end
    end
    local out = {}
    for _, sig in ipairs(list) do out[#out + 1] = seen[sig] end
    table.sort(out, function(a, b) return A.PieceInfo(a.link).name < A.PieceInfo(b.link).name end)
    return out
end

function A.WornMythic()
    for e, piece in pairs(WornOutfit()) do
        if A.PieceInfo(piece.link).mythic then return e, piece end
    end
end

-- Puts a mythic on, in its own slot (a ring: where a mythic ring is now, else Ring 2).
function A.WearMythic(it)
    local slots = FITS[A.PieceInfo(it.link).et]
    if not slots then return end
    local e = slots[1]
    if #slots > 1 then
        e = slots[2]
        local at = A.WornMythic()
        for _, slot in ipairs(slots) do
            if slot == at then e = slot end
        end
    end
    Wear(A.PieceInfo(it.link).name, { { e = e, u = it.u, link = it.link } })
end

-- Mythic > None: the mythic's slot gets its set piece back, and so do your shoulders and head
-- when the mythic rule put a 5-piece set's piece there.
function A.MythicOff()
    if A.IsLoading() then A.Msg("Still loading. Try again in a moment.") return end
    local outfit = WornOutfit()
    local at
    for e, piece in pairs(outfit) do
        if A.PieceInfo(piece.link).mythic then at = e end
    end
    if not at then A.Msg("You have no mythic on.") return end
    local name = A.PieceInfo(outfit[at].link).name
    local restore = RestoreFor(at, outfit)
    if not restore then
        A.Msg(zo_strformat("No gear set of yours has a piece for the mythic's slot (<<1>>), so there is nothing to put in its place. Make or wear a gear set with that slot, or change the piece yourself.", A.SlotName(at)))
        return
    end
    local gear, notes = { restore }, {}
    outfit[at] = { link = restore.link, u = restore.u }
    for _, e in ipairs({ EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_HEAD }) do
        if e ~= at then
            local piece = RestoreFor(e, outfit)
            local there = outfit[e] and A.PieceInfo(outfit[e].link)
            -- only where a bigger set's piece sits in a monster slot now
            if piece and there and there.set and there.max >= 3 and not SamePiece(outfit[e], piece) and A.PieceInfo(piece.link).set ~= there.set then
                outfit[e] = { link = piece.link, u = piece.u }
                gear[#gear + 1] = piece
                notes[#notes + 1] = zo_strformat("<<1>> goes back on your <<2>>.", A.PieceInfo(piece.link).name, zo_strlower(A.SlotName(e)))
            end
        end
    end
    Go(name .. " off", gear, outfit, notes)
end

------------------------------------------------------------------------------
-- For the page
------------------------------------------------------------------------------
-- Where a set's pieces are, in a few words, and whether all of it is on.
-- items: what A.OwnedItems() gave (read once for the whole list).
function A.SetWhere(set, items)
    if #(set.gear or {}) == 0 then return "|c8A86B0No pieces yet|r", false end
    local seen, order, on = {}, {}, true
    local function Add(text)
        if not seen[text] then
            seen[text] = 0
            order[#order + 1] = text
        end
        seen[text] = seen[text] + 1
    end
    for _, p in ipairs(A.GearPlan({ gear = set.gear }, items)) do
        if p.src == "worn" and not p.near then
            Add("|c5EE6A0On|r")
        else
            on = false
            if p.src == "worn" then Add("|cFFC857Near match on|r")
            elseif p.src == "later" then Add("|c5EE6A0Worn, other slot|r")
            elseif p.src == "bag" then Add("|c5CC2FFBag|r")
            elseif p.src == "missing" then Add("|cFF6B86Not found|r")
            else Add("|cFFC857" .. p.item.where .. "|r") end
        end
    end
    if on then return "|c5EE6A0On now|r", true end
    local parts = {}
    for _, text in ipairs(order) do
        parts[#parts + 1] = #order > 1 and (seen[text] .. " " .. text) or text
    end
    return table.concat(parts, ", "), false
end

function A.TagText(set)
    local tags = {}
    if set.tags and set.tags.dps then tags[#tags + 1] = "DPS" end
    if set.tags and set.tags.heal then tags[#tags + 1] = "Heal" end
    if set.tags and set.tags.tank then tags[#tags + 1] = "Tank" end
    if #tags == 0 then return "none" end
    return table.concat(tags, ", ")
end

-- The side panel's text for a set.
function A.SetText(set)
    local lines = { set.name, "", "Set location: " .. A.LocName(set.loc), "Tags: " .. A.TagText(set), "", "Pieces:" }
    local where = A.GearWhere({ gear = set.gear or {} })
    local have = {}
    for _, g in ipairs(set.gear or {}) do have[g.e] = g end
    for _, e in ipairs(set.slots or {}) do
        local g = have[e]
        if g then
            lines[#lines + 1] = "   " .. A.SlotName(e) .. ": " .. A.PieceText(g.link) .. (where[e] and ("  " .. where[e]) or "")
        else
            lines[#lines + 1] = "   " .. A.SlotName(e) .. ": |c8A86B0(empty)|r"
        end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Wear puts these pieces on and leaves the rest of what you have on alone. Double-click the set to wear it."
    if not A.StorageOn() then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "|c8A86B0Pieces are looked for on you and in your bag. To use your bank and storage chests too, turn on Fury's Armory settings > Gear storage.|r"
    end
    return table.concat(lines, "\n")
end

------------------------------------------------------------------------------
-- Groups (2026.12.15.41, Albert: "Groups so I can group sets together for a one click option")
--   A group is a name, tags and one gear set per set location. It points at the sets, it does
--   not copy them: change a set and every group that holds it follows.
------------------------------------------------------------------------------
-- { [id] = { id, name, tags, sets = { [location] = set id }, at } }
function A.Groups()
    local c = A.Char()
    c.groups = c.groups or {}
    c.nextGroupId = c.nextGroupId or 1
    return c.groups
end

-- When two sets of a group want the same slot the narrower location wins: later in this list.
local GROUP_ORDER = { "body", "jewelry", "monster", "back", "oneoff", "mythic" }
A.GROUP_LOCS = { "body", "jewelry", "monster", "back", "mythic", "oneoff" }   -- as the editor shows them

-- sets = { [location] = set id }. Gives the pieces that go on ({ e, u, link, loc }), the notes
-- about slots two sets wanted, and the locations whose set was deleted.
function A.GroupPieces(picks)
    local all = A.Sets()
    local bySlot, lost, gone = {}, {}, {}
    for _, loc in ipairs(GROUP_ORDER) do
        local id = picks[loc]
        local set = id and all[id]
        if id and not set then gone[#gone + 1] = loc end
        if set then
            for _, g in ipairs(set.gear or {}) do
                local before = bySlot[g.e]
                if before then
                    local key = before.set.name .. "\n" .. set.name
                    lost[key] = lost[key] or { winner = set.name, loser = before.set.name, slots = {} }
                    table.insert(lost[key].slots, zo_strlower(A.SlotName(g.e)))
                end
                bySlot[g.e] = { e = g.e, u = g.u, link = g.link, loc = loc, set = set }
            end
        end
    end
    local pieces = {}
    for _, e in ipairs(A.SET_SLOTS) do
        if bySlot[e] then pieces[#pieces + 1] = bySlot[e] end
    end
    local notes = {}
    for _, l in pairs(lost) do
        notes[#notes + 1] = zo_strformat("<<1>> and <<2>> both have a piece for: <<3>>. <<1>> wins there.", l.winner, l.loser, table.concat(l.slots, "; "))
    end
    table.sort(notes)
    return pieces, notes, gone
end

function A.WearGroup(id)
    local group = A.Groups()[id]
    if not group then return end
    local pieces, _, gone = A.GroupPieces(group.sets)
    if #pieces == 0 then A.Msg(group.name .. " has no sets with pieces. Press Edit and pick its sets.") return end
    for _, loc in ipairs(gone) do
        A.Msg(zo_strformat("<<1>>: the <<2>> set of this group was deleted, so those slots are left as they are.", group.name, A.LocName(loc)))
    end
    local gear = {}
    for i, p in ipairs(pieces) do gear[i] = { e = p.e, u = p.u, link = p.link } end
    Wear(group.name, gear, function()
        local worn = A.Char().wornSets
        for loc, setId in pairs(group.sets) do
            if A.Sets()[setId] then worn[loc] = setId end
        end
    end)
end

-- Where a group's pieces are, in a few words, and whether all of it is on.
function A.GroupWhere(group, items)
    local pieces = A.GroupPieces(group.sets)
    return A.SetWhere({ gear = pieces }, items)
end

-- The names of a group's sets, in the editor's order.
-- 2026.12.15.49: a short form of a set's name for a group's name. Several words: their first
-- letters ("Lucent Echoes" = LE, small words stay small: "Claw of Yolnahkriin" = CoY). One word:
-- its first six letters ("Tremorscale" = Tremor).
local SMALL = { of = true, the = true, ["and"] = true, a = true, an = true, ["in"] = true, to = true }
function A.Abbrev(name)
    local words = {}
    for word in string.gmatch(name, "[^%s%-]+") do words[#words + 1] = word end
    if #words == 0 then return "" end
    if #words == 1 then return string.sub(words[1], 1, 6) end
    local out = {}
    for _, word in ipairs(words) do
        local first = string.match(word, "^[%z\1-\127\194-\244][\128-\191]*") or ""
        out[#out + 1] = SMALL[zo_strlower(word)] and zo_strlower(first) or zo_strupper(first)
    end
    return table.concat(out)
end

-- The game set most pieces of a gear set belong to (its own name when none does).
function A.SetMainName(set)
    local count, best, bestCount = {}, nil, 0
    for _, g in ipairs(set.gear or {}) do
        local name = A.PieceInfo(g.link).set
        if name then
            count[name] = (count[name] or 0) + 1
            if count[name] > bestCount then best, bestCount = name, count[name] end
        end
    end
    return best or set.name
end

-- A name for a group from its sets, in the order of the set locations: "LE / PW / Tremor".
function A.GroupAutoName(picks)
    local parts, seen = {}, {}
    for _, loc in ipairs(A.GROUP_LOCS) do
        local set = picks[loc] and A.Sets()[picks[loc]]
        if set then
            local short = A.Abbrev(A.SetMainName(set))
            if short ~= "" and not seen[short] then
                seen[short] = true
                parts[#parts + 1] = short
            end
        end
    end
    return table.concat(parts, " / ")
end

function A.GroupSetNames(group)
    local all, names = A.Sets(), {}
    for _, loc in ipairs(A.GROUP_LOCS) do
        local id = group.sets[loc]
        if id then names[#names + 1] = all[id] and all[id].name or "|cFF6B86set deleted|r" end
    end
    return names
end

-- The gear sets you have on right now, one per location: { [location] = set id }. The set you
-- put on last for a location first, else any saved set that is fully on.
function A.SetsOnNow()
    local items, worn, out = A.OwnedItems(), A.Char().wornSets, {}
    local names = {}
    for id, set in pairs(A.Sets()) do
        local _, on = A.SetWhere(set, items)
        if on and (not out[set.loc] or worn[set.loc] == id or (worn[set.loc] ~= out[set.loc] and set.name < names[set.loc])) then
            out[set.loc], names[set.loc] = id, set.name
        end
    end
    return out
end

-- The side panel's text for a group.
function A.GroupText(group)
    local all = A.Sets()
    local pieces, notes = A.GroupPieces(group.sets)
    local where = A.GearWhere({ gear = pieces })
    local lines = { group.name, "", "Tags: " .. A.TagText(group) }
    for _, loc in ipairs(A.GROUP_LOCS) do
        local id = group.sets[loc]
        if id then
            local set = all[id]
            lines[#lines + 1] = ""
            if set then
                lines[#lines + 1] = "|c5CC2FF" .. A.LocName(loc) .. ": " .. set.name .. "|r"
                for _, p in ipairs(pieces) do
                    if p.loc == loc then
                        lines[#lines + 1] = "   " .. A.SlotName(p.e) .. ": " .. A.PieceText(p.link) .. (where[p.e] and ("  " .. where[p.e]) or "")
                    end
                end
            else
                lines[#lines + 1] = "|c5CC2FF" .. A.LocName(loc) .. ":|r |cFF6B86set deleted|r"
            end
        end
    end
    if #notes > 0 then
        lines[#lines + 1] = ""
        for _, note in ipairs(notes) do lines[#lines + 1] = "|cFFC857" .. note .. "|r" end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Wear puts every set of the group on in one go and leaves the other slots alone. Double-click the group to wear it."
    return table.concat(lines, "\n")
end
