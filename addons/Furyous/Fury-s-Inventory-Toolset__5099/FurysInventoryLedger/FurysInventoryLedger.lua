-- Fury's Inventory Toolset
-- Catalogs every item you own, everywhere, and exports it in an Excel-friendly format.
-- Author: Furyous

FurysInventoryLedger = FurysInventoryLedger or {}
local FIL = FurysInventoryLedger
FIL.inner = {}   -- what the files below share
local I = FIL.inner

FIL.name    = "FurysInventoryLedger"
FIL.title   = "Fury's Inventory Toolset"
FIL.version = "2026.12.29.04"
-- The Excel export is in Fury's Tools, a Windows program; this page has the download.
FIL.toolsUrl = "https://toolset.furyous.me/windows-tools/"
FIL.COPY_SCENE    = "FurysInventoryLedgerCopy"
FIL.SUMMARY_SCENE = "FurysInventoryLedgerSummary"

-- Controls > Addon Keybinds: the key names are in lang/en.lua (actions in Bindings.xml)

local ACCOUNT_OWNER = "(Account)"

local function Msg(text, ...)
    FIL.Theme.Chat(zo_strformat(text, ...))   -- the shared chat line (LibFury)
end

-- I.SV: whole saved-variable table
-- I.acct: this account+server's data
-- I.charRec: this character's record

-- A name as the game shows it. Each text is formatted once: many links share a name or a set.
local formatted = {}
local function FormatName(s)
    if not s or s == "" then return "" end
    local name = formatted[s]
    if not name then
        name = zo_strformat(SI_TOOLTIP_ITEM_NAME, s)
        formatted[s] = name
    end
    return name
end

local function FormatTime(ts)
    if not ts then return "" end
    return os.date("%Y-%m-%d %H:%M", ts)
end

-- Set by every read; the daily totals are only rebuilt when it is set.
I.dirty = true
-- Set only when what you own really changed (an item, a count, a character), not by a read that found
-- the same things. The saved Excel list is only rebuilt when it is set.
I.exportDirty = false

-- Making a container changes nothing by itself. Store (below) says what changed once the read is done.
-- Before, every read counted as a change, also one that found the same things.
local function NewContainer(owner, location, container)
    return { owner = owner, location = location, container = container, updated = GetTimeStamp(), items = {} }
end

-- Counts up each time the saved items change; every list made from them remembers the count it was
-- made at. It starts at 0, not at nothing.
FIL.dataRev = 0

-- Something you own changed: the daily totals are due, and (unless only a wallet changed) every
-- list made from the items is out of date.
local function Changed(walletOnly)
    I.dirty = true
    if not walletOnly then FIL.dataRev = FIL.dataRev + 1 end
end

-- Packed items (saved data version 2) A container's items are saved as one line of text each in
-- cont.p: "qty;flags;link or name".
local unpacked = {}   -- container -> its items as tables, this session only
-- Each container's rows for the copy window and the Excel list (see ContainerRows)
local rowCache = {}   -- container -> { acct, rows, lines }
local idLists = {}    -- container -> { [item ID] = quantity }, for the tooltip line (Features.lua)
FIL.idLists = idLists

-- A container that is no longer kept: forget everything remembered for it.
local function Drop(cont)
    if not cont then return end
    unpacked[cont] = nil
    rowCache[cont] = nil
    idLists[cont] = nil
end

local function PackItem(it)
    if it.l then
        return it.q .. ";" .. (it.b and "b" or "") .. (it.s and "s" or "") .. ";" .. it.l
    end
    return it.q .. ";" .. (it.cur and "c" or "n") .. ";" .. (it.n or "")
end

local function UnpackItem(line)
    local q, flags, rest = line:match("^(%d+);(%a*);(.*)$")
    if not q then return nil end
    q = tonumber(q)
    if flags == "c" then return { n = rest, q = q, cur = true } end
    if flags == "n" then return { n = rest, q = q } end
    local it = { l = rest, q = q }
    if flags:find("b", 1, true) then it.b = true end
    if flags:find("s", 1, true) then it.s = true end
    return it
end

local function SameItem(a, b)
    return a ~= nil and b ~= nil and a.l == b.l and a.n == b.n and a.q == b.q
        and (a.b or false) == (b.b or false) and (a.s or false) == (b.s or false) and (a.cur or false) == (b.cur or false)
end

-- Packs a container's items. Each line is read back and compared first; if any item does
-- not survive the trip the container is left exactly as it was (old layout, still readable).
local function Seal(cont)
    local items = cont.items
    local lines = {}
    for i, it in ipairs(items) do
        local line = PackItem(it)
        if not SameItem(it, UnpackItem(line)) then return cont end
        lines[i] = line
    end
    cont.p = lines
    cont.items = {}
    unpacked[cont] = items
    return cont
end

-- The items of a container as a list of tables, whichever layout it was saved in.
local function Items(cont)
    if not cont then return {} end
    if not cont.p then return cont.items or {} end
    local items = unpacked[cont]
    if not items then
        items = {}
        for _, line in ipairs(cont.p) do items[#items + 1] = UnpackItem(line) end
        unpacked[cont] = items
    end
    return items
end

-- Puts a freshly read container in place. When it holds exactly what the old one held, the
-- Excel list does not need a rebuild for it.
local function SameContents(a, b)
    if not a or not b or not a.p or not b.p or #a.p ~= #b.p then return false end
    if a.owner ~= b.owner or a.location ~= b.location or a.container ~= b.container then return false end
    for i = 1, #a.p do
        if a.p[i] ~= b.p[i] then return false end
    end
    return true
end

-- A read that found exactly what the saved container holds keeps that container (with the new time and
-- sizes) and changes nothing else: its lists stay, the inventory window does not build its list again,
-- the daily totals are not counted again.
local function Store(tbl, key, cont, walletOnly)
    Seal(cont)
    local old = tbl[key]
    if SameContents(old, cont) then
        old.updated, old.size, old.used = cont.updated, cont.size, cont.used
        rowCache[old] = nil   -- its copy window rows carry the time of the read
        Drop(cont)            -- the new copy is thrown away
        return
    end
    I.exportDirty = true
    Drop(old)                 -- the old copy is replaced
    tbl[key] = cont
    Changed(walletOnly)
end

-- Adds one stack to a container, merging identical items (same link, bound and stolen state).
local function AddItem(cont, index, link, qty, bound, stolen)
    if not link or link == "" or not qty or qty <= 0 then return end
    local key = link .. (bound and "#b" or "") .. (stolen and "#s" or "")
    local entry = index[key]
    if entry then
        entry.q = entry.q + qty
    else
        entry = { l = link, q = qty, b = bound or nil, s = stolen or nil }
        index[key] = entry
        cont.items[#cont.items + 1] = entry
    end
end

-- Reads one slot of a real bag into a container record.
local function ReadSlot(cont, index, bagId, slot)
    local link = GetItemLink(bagId, slot, LINK_STYLE_DEFAULT)
    if link ~= "" then
        local stack = GetSlotStackSize(bagId, slot)
        AddItem(cont, index, link, stack, IsItemBound(bagId, slot), IsItemStolen(bagId, slot))
    end
end

-- The step that reads a real bag into a container record, one slot per call.
local function BagStep(cont, bagId, index)
    if bagId == BAG_VIRTUAL then
        local last
        return function()
            last = GetNextVirtualBagSlotId(last)
            if not last then return true end
            ReadSlot(cont, index, bagId, last)
        end
    end
    local slot, size = 0, nil
    return function()
        size = size or GetBagSize(bagId)
        if slot >= size then return true end
        ReadSlot(cont, index, bagId, slot)
        slot = slot + 1
    end
end

local function CollectibleLabel(collectibleId)
    if not collectibleId or collectibleId == 0 then return "" end
    local name = zo_strformat("<<1>>", GetCollectibleName(collectibleId))
    local nick = GetCollectibleNickname(collectibleId)
    if nick and nick ~= "" then
        return zo_strformat("<<1>>", nick) .. " (" .. name .. ")"
    end
    return name
end

I.ACCOUNT_OWNER, I.Msg, I.FormatName, I.FormatTime, I.NewContainer = ACCOUNT_OWNER, Msg, FormatName, FormatTime, NewContainer
I.rowCache, I.Drop, I.Seal, I.Items, I.SameContents, I.Store = rowCache, Drop, Seal, Items, SameContents, Store
I.AddItem, I.BagStep, I.CollectibleLabel = AddItem, BagStep, CollectibleLabel
