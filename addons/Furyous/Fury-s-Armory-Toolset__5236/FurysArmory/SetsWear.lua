-- Gear sets: the set check, putting a set or a mythic on, and taking a mythic off. See Sets.lua.

local A = FurysArmory
local I = A.setsInner
local FITS, OFF_OF, RANK = I.FITS, I.OFF_OF, I.RANK

-- The set check (the same rules as the gear check you know): body and jewelry always count, of
-- the two bars the better one, a two-handed weapon counts twice.
local FRONT = { [EQUIP_SLOT_MAIN_HAND] = true, [EQUIP_SLOT_OFF_HAND] = true }
local BACK = { [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true }

-- outfit = { [equip slot] = { link, u } }. Gives { [set] = { best, max } } and the mythic's slot.
local function Count(outfit)
    local base, front, back, max, mythicAt = {}, {}, {}, {}, nil
    for e, piece in pairs(outfit) do
        local info = A.PieceInfo(piece.link)
        if info.mythic then mythicAt = e end
        if info.set and not info.mythic then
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
            lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_PIECES_THE_SET_ONLY_COUNTS), set, s.best, s.max)
        elseif s.best < s.max and ((s.max >= 3 and s.best >= 2) or s.max == 2) then
            lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_OF_2), set, s.best, s.max)
            if s.best == s.max - 1 then shortByOne = shortByOne + 1 end
        end
    end
    table.sort(lines)
    -- a mythic takes a slot, so one set one piece short is how it should be
    if mythicAt and #lines == 1 and shortByOne == 1 then return {} end
    return lines
end

-- Wearing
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
            if g.e == e and not A.PieceInfo(g.link).mythic then
                piece = g
            elseif g.e ~= e and SamePiece(outfit[g.e], g) then
                on = on + 1
            end
        end
        if piece then
            local score = on + (c.wornSets[set.kind] == id and 100 or 0)
            if score > bestScore then bestPiece, bestScore = piece, score end
        end
    end
    return bestPiece
end

-- Puts the outfit's changes on: set check first, then the Gear step.
local function Go(name, gear, outfit, notes, onGo)
    local worn = WornOutfit()
    local list, mythics, back = {}, {}, {}
    for _, g in ipairs(gear) do
        if not SamePiece(worn[g.e], g) then
            -- Only a piece of a saved gear set or variation may go back into the bank; anything else
            -- you had on stays in your bag
            if worn[g.e] and A.InSaved(worn[g.e].u, worn[g.e].link) then
                back[worn[g.e].u] = worn[g.e].link
            end
            -- the game allows one mythic, so a mythic goes on last, after the old one came off
            if A.PieceInfo(g.link).mythic then mythics[#mythics + 1] = g else list[#list + 1] = g end
        end
    end
    for _, g in ipairs(mythics) do list[#list + 1] = g end
    local function Run()
        if onGo then onGo() end
        if #notes > 0 then A.Msg(table.concat(notes, " ")) end
        if #list == 0 then
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_IS_ALREADY_ON_2), tostring(name)))
            A.RefreshSets()
            return
        end
        A.WearGear(list, name, back)
    end
    local findings = A.SetFindings(outfit)
    if #findings == 0 then Run() return end
    local text = zo_strformat(GetString(SI_FURYSARMORY_WITH_ON_YOU_WOULD_WEAR_NOTHING_HAS), tostring(name), table.concat(findings, "\n"))
    if #notes > 0 then text = text .. "\n\n" .. table.concat(notes, "\n") end
    A.Theme.Confirm(GetString(SI_FURYSARMORY_SET_CHECK), text, GetString(SI_FURYSARMORY_PUT_IT_ON_ANYWAY), Run)
end

-- pieces = { { e, u, link } }: a gear set's pieces, or one mythic.
local function Wear(name, pieces, onGo)
    if A.IsLoading() then A.Msg(GetString(SI_FURYSARMORY_STILL_LOADING_TRY_AGAIN_IN_A)) return end
    local outfit = WornOutfit()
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
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_YOU_WEAR_AND_THE_GAME_ALLOWS),
                A.PieceInfo(outfit[oldAt].link).name, A.SlotName(oldAt)))
            return
        end
        notes[#notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_COMES_OFF_ONE_MYTHIC_AT_A), A.PieceInfo(outfit[oldAt].link).name,
            A.PieceInfo(restore.link).name)
        outfit[oldAt] = { link = restore.link, u = restore.u }
        gear[#gear + 1] = restore
        oldAt = nil
    end
    for _, g in ipairs(pieces) do
        if not newMythic and g.e == oldAt then
            notes[#notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_YOUR_MYTHIC_STAYS_ON_SO_IS), A.SlotName(g.e),
                A.PieceInfo(g.link).name)
        else
            outfit[g.e] = { link = g.link, u = g.u }
            gear[#gear + 1] = g
            -- a two-handed weapon empties the other hand
            if OFF_OF[g.e] and A.PieceInfo(g.link).et == EQUIP_TYPE_TWO_HAND then
                outfit[OFF_OF[g.e]] = nil
            end
        end
    end
    Go(name, gear, outfit, notes, onGo)
end

function A.WearSet(id)
    local set = A.Sets()[id]
    if not set then return end
    if set.kit then A.Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_CARRIED_NOT_WORN), set.name)) return end
    if #(set.gear or {}) == 0 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_HAS_NO_PIECES_YET_PRESS_EDIT_AND), tostring(set.name)))
        return
    end
    Wear(set.name, set.gear, function() A.Char().wornSets[set.kind] = id end)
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
    if A.IsLoading() then A.Msg(GetString(SI_FURYSARMORY_STILL_LOADING_TRY_AGAIN_IN_A)) return end
    local outfit = WornOutfit()
    local at
    for e, piece in pairs(outfit) do
        if A.PieceInfo(piece.link).mythic then at = e end
    end
    if not at then A.Msg(GetString(SI_FURYSARMORY_YOU_HAVE_NO_MYTHIC_ON)) return end
    local name = A.PieceInfo(outfit[at].link).name
    local restore = RestoreFor(at, outfit)
    if not restore then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_NO_GEAR_SET_OF_YOURS_HAS), A.SlotName(at)))
        return
    end
    local gear, notes = { restore }, {}
    outfit[at] = { link = restore.link, u = restore.u }
    for _, e in ipairs({ EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_HEAD }) do
        if e ~= at then
            local piece = RestoreFor(e, outfit)
            local there = outfit[e] and A.PieceInfo(outfit[e].link)
            -- only where a bigger set's piece sits in a monster slot now
            if piece and there and there.set and there.max >= 3 and not SamePiece(outfit[e], piece)
                    and A.PieceInfo(piece.link).set ~= there.set then
                outfit[e] = { link = piece.link, u = piece.u }
                gear[#gear + 1] = piece
                notes[#notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_GOES_BACK_ON_YOUR), A.PieceInfo(piece.link).name, A.SlotName(e))
            end
        end
    end
    Go(zo_strformat(GetString(SI_FURYSARMORY_OFF_3), tostring(name)), gear, outfit, notes)
end

I.Wear = Wear
