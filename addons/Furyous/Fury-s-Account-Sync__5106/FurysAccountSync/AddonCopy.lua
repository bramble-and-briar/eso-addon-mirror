-- Fury's Account Sync - addon settings and the base game's window layout
-- An addon's saved data is one file per PC with a section for every account, and the game loads the
-- whole file. So while you're logged in on one account, the main account's settings for every
-- running addon are already in memory. Copying them is a table copy. A UI reload afterwards makes
-- each addon read its new settings and writes them to disk.

local AS = FurysAccountSync

local WIDE = "$AccountWide"
local UNDO_DAYS = 7    -- 2026.12.22.03 (Albert): a week, was a month; undo copies were 3.8 MB of his saved file

-- The parts of the base game's per-character saved data that hold where its windows sit.
local LAYOUT_PARTS = {
    { key = "Chat",                  name = GetString(SI_FURYSACCOUNTSYNC_CHAT_WINDOW) },
    { key = "PerformanceMeters",     name = GetString(SI_FURYSACCOUNTSYNC_FRAME_RATE_AND_PING_METER) },
    { key = "ZO_HUDTracker_Manager", name = GetString(SI_FURYSACCOUNTSYNC_QUEST_TRACKER) },
    -- Where the HUD windows sit after you move them in the game's own HUD editor. The game keeps
    -- this once per account, not per character.
    { key = "ZO_HUDManager",         name = GetString(SI_FURYSACCOUNTSYNC_HUD_POSITIONS), wide = true },
}

local function Copy(value, depth)
    if type(value) ~= "table" then return value end
    depth = depth or 0
    local out = {}
    if depth > 60 then return out end
    for k, v in pairs(value) do out[k] = Copy(v, depth + 1) end
    return out
end

local function Same(a, b, depth)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    depth = depth or 0
    if depth > 60 then return true end
    for k, v in pairs(a) do
        if not Same(v, b[k], depth + 1) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

------------------------------------------------------------------------------
-- Kept parts as a tree (2026.12.19.04)
------------------------------------------------------------------------------
-- keep is nil (nothing kept), or a table where keep[k] == true keeps part k as each account has it
-- and keep[k] == { ... } keeps some of the parts inside k. keep["*"] stands for every key at that
-- step. The flat lists of earlier versions ({ log = true }) are trees one step deep.
local function SubKeep(keep, k)
    if type(keep) ~= "table" then return nil end
    local own, any = keep[k], keep["*"]
    if own == true or any == true then return true end
    if own == nil then return any end
    if any == nil then return own end
    local both = {}
    for key, v in pairs(any) do both[key] = v end
    for key, v in pairs(own) do
        if both[key] == nil or v == true then both[key] = v end
    end
    return both
end

local EMPTY = {}

-- Same, leaving out the kept parts. A part that holds only kept parts counts as missing.
local function SameExcept(a, b, keep, depth)
    if keep == nil then return Same(a, b, depth) end
    depth = depth or 0
    if a == nil and type(b) == "table" then a = EMPTY end
    if b == nil and type(a) == "table" then b = EMPTY end
    if type(a) ~= "table" or type(b) ~= "table" then return Same(a, b, depth) end
    if depth > 60 then return true end
    for k, v in pairs(a) do
        local sub = SubKeep(keep, k)
        if sub ~= true and not SameExcept(v, b[k], sub, depth + 1) then return false end
    end
    for k, v in pairs(b) do
        local sub = SubKeep(keep, k)
        if sub ~= true and a[k] == nil and not SameExcept(nil, v, sub, depth + 1) then return false end
    end
    return true
end

-- The main's settings without the kept parts, plus this account's kept parts (as they are, not
-- copied: they never leave this account). Either side can be nil. Returns nil when nothing is left.
local function Merge(main, mine, keep, depth)
    depth = depth or 0
    if keep == nil then
        if main == nil then return nil end
        return Copy(main, depth)
    end
    local out = {}
    if type(main) == "table" then
        for k, v in pairs(main) do
            local sub = SubKeep(keep, k)
            if sub ~= true then
                if type(sub) == "table" and type(v) == "table" and depth < 60 then
                    out[k] = Merge(v, type(mine) == "table" and mine[k] or nil, sub, depth + 1) or {}
                else
                    out[k] = Copy(v, depth + 1)
                end
            end
        end
    end
    if type(mine) == "table" then
        for k, v in pairs(mine) do
            local sub = SubKeep(keep, k)
            if sub == true then
                out[k] = v
            elseif type(sub) == "table" and type(v) == "table" and out[k] == nil and depth < 60 then
                out[k] = Merge(nil, v, sub, depth + 1)
            end
        end
    end
    if main == nil and next(out) == nil then return nil end
    return out
end

------------------------------------------------------------------------------
-- What was copied already (1.0.1)
------------------------------------------------------------------------------
-- Some addons change their own settings a little every time they load: HarvestMap turns its pin
-- colors into color objects and works out pin sizes, and the game moves the chat window to fit
-- the screen. Right after a copy those parts no longer match the main's, although nothing on the
-- main changed. Before 1.0.1 that showed as "1 part differs" again and again, and every Apply
-- copied the same thing and asked for another UI reload. Now a fingerprint of what was copied is
-- kept per account: a part is listed again only when the main's own settings changed since.
local function Fingerprint(value, keep)
    local parts = {}
    local function walk(v, depth, kept)
        local t = type(v)
        if t ~= "table" then
            parts[#parts + 1] = t:sub(1, 1) .. tostring(v)
            return
        end
        if depth > 60 then return end
        local keys = {}
        for k in pairs(v) do
            if SubKeep(kept, k) ~= true then keys[#keys + 1] = k end
        end
        table.sort(keys, function(a, b)
            local ta, tb = type(a), type(b)
            if ta ~= tb then return ta < tb end
            if ta == "number" or ta == "string" then return a < b end
            return tostring(a) < tostring(b)
        end)
        parts[#parts + 1] = "{"
        for _, k in ipairs(keys) do
            parts[#parts + 1] = tostring(k) .. "="
            walk(v[k], depth + 1, SubKeep(kept, k))
        end
        parts[#parts + 1] = "}"
    end
    walk(value, 0, keep)
    local text = table.concat(parts, ",")
    -- a short checksum, so the saved file stays small
    local h1, h2 = 0, #text
    for i = 1, #text do
        local b = text:byte(i)
        h1 = (h1 * 31 + b) % 2147483629
        h2 = (h2 * 37 + b + i) % 2147483587
    end
    return string.format("%d:%x:%x", #text, h1, h2)
end

local function CopiedRecord()
    local rec = AS.AccountRecord()
    if type(rec.copied) ~= "table" then rec.copied = {} end
    return rec.copied
end

-- True when exactly these settings of the main were copied to this account before.
local function AlreadyCopied(key, value, keep)
    local copied = CopiedRecord()[key]
    return copied ~= nil and copied == Fingerprint(value, keep)
end

local function RememberCopy(key, value, keep)
    CopiedRecord()[key] = Fingerprint(value, keep)
end

-- Forgets the copies of one addon (name) or of everything (nil), after an undo.
function AS.ForgetCopies(name)
    local copied = CopiedRecord()
    if not name then
        AS.AccountRecord().copied = {}
        return
    end
    for key in pairs(copied) do
        if key:sub(1, #name + 1) == name .. "/" then copied[key] = nil end
    end
end

local function AddonKey(name, profile) return name .. "/" .. tostring(profile) end

local function LayoutKey(part)
    if part.wide then return "layout/" .. WIDE .. "/" .. part.key end
    return "layout/" .. tostring(GetCurrentCharacterId()) .. "/" .. part.key
end

-- How many top-level parts of the main's settings differ from this account's, leaving out the
-- parts that are kept.
local function DiffParts(mainWide, myWide, keep)
    local n = 0
    myWide = myWide or EMPTY
    for k, v in pairs(mainWide) do
        local sub = SubKeep(keep, k)
        if sub ~= true and not SameExcept(v, myWide[k], sub) then n = n + 1 end
    end
    for k, v in pairs(myWide) do
        local sub = SubKeep(keep, k)
        if sub ~= true and mainWide[k] == nil and not SameExcept(nil, v, sub) then n = n + 1 end
    end
    return n
end

local function WideOf(profile, account)
    local node = profile[account]
    if type(node) ~= "table" then return nil end
    local wide = node[WIDE]
    if type(wide) ~= "table" then return nil end
    return wide
end

------------------------------------------------------------------------------
-- HarvestMap
------------------------------------------------------------------------------
-- HarvestMap doesn't use the usual layout. Its settings sit in Harvest_SavedVars.account under the
-- account name without the "@", and it only uses them when its own "account-wide settings" option
-- is on. Otherwise every character has its own, and there is nothing to copy for the account.
local function IsHarvest(name)
    local rule = AS.Rule(name)
    return type(rule) == "table" and rule.layout == "harvest"
end

local function BareName(account)
    if account:sub(1, 1) == "@" then return account:sub(2) end
    return account
end

-- The table that holds one settings table per account, the main's settings (only when the main
-- uses account-wide settings) and this account's.
local function HarvestNodes(name, main, me)
    local root = _G[name]
    local accounts = type(root) == "table" and root.account
    if type(accounts) ~= "table" then return nil end
    local mainNode = accounts[BareName(main)]
    if type(mainNode) ~= "table" or mainNode.accountWideSettings ~= true then mainNode = nil end
    local myNode = accounts[BareName(me)]
    if type(myNode) ~= "table" then myNode = nil end
    return accounts, mainNode, myNode
end

------------------------------------------------------------------------------
-- Addon settings
------------------------------------------------------------------------------
-- Every listed addon that is running here and whose settings differ from the main's:
-- { name = saved variable, profile = profile key, parts = how many parts differ, added = no settings here yet }
function AS.AddonPlan()
    local list = {}
    local main, me = AS.SV().main, GetDisplayName()
    if not main or main == me then return list end
    for _, name in ipairs(AS.CopiedNames()) do
        local copied, keep = AS.CopyRule(name)
        copied = copied and AS.IsPicked(name)
        local root = copied and _G[name]
        if copied and IsHarvest(name) then
            local _, mainNode, myNode = HarvestNodes(name, main, me)
            if mainNode then
                local parts = DiffParts(mainNode, myNode, keep)
                if parts > 0 and not AlreadyCopied(AddonKey(name, "account"), mainNode, keep) then
                    list[#list + 1] = { name = name, profile = "account", parts = parts, added = (myNode == nil) }
                end
            end
        elseif type(root) == "table" then
            for profileKey, profile in pairs(root) do
                if type(profile) == "table" then
                    local mainWide = WideOf(profile, main)
                    if mainWide then
                        local myWide = WideOf(profile, me)
                        local parts = DiffParts(mainWide, myWide, keep)
                        if parts > 0 and not AlreadyCopied(AddonKey(name, profileKey), mainWide, keep) then
                            list[#list + 1] = { name = name, profile = profileKey, parts = parts, added = (myWide == nil) }
                        end
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return tostring(a.profile) < tostring(b.profile)
    end)
    return list
end

-- The record of what copying replaced on this account: for each addon, the settings the account
-- had before the FIRST copy. Later copies don't overwrite that, so undo goes back to the account's
-- own settings and not just to the previous copy. Filled by the two copy functions below and stored
-- with AS.KeepUndo.
function AS.UndoRecord()
    local undo = AS.SV().undo[GetDisplayName()]
    if type(undo) ~= "table" then
        undo = { time = GetTimeStamp(), from = AS.SV().main, items = {}, layouts = {} }
    end
    if not undo.items then undo.items = {} end
    if not undo.layouts then undo.layouts = {} end
    return undo
end

function AS.KeepUndo(undo)
    if #undo.items > 0 or next(undo.layouts) ~= nil then AS.SV().undo[GetDisplayName()] = undo end
end

-- Copies the main's settings for everything in the list. What this account had goes into the undo
-- record. Returns how many were copied.
function AS.CopyAddons(list, undo)
    local sv = AS.SV()
    local main, me = sv.main, GetDisplayName()
    local copied = 0
    local have = {}
    for _, item in ipairs(undo.items) do have[item.name .. "/" .. tostring(item.profile)] = true end
    for _, e in ipairs(list) do
        local root = _G[e.name]
        local profile = type(root) == "table" and root[e.profile]
        local mainWide = not IsHarvest(e.name) and type(profile) == "table" and WideOf(profile, main)
        if IsHarvest(e.name) then
            local accounts, mainNode, myNode = HarvestNodes(e.name, main, me)
            if mainNode then
                -- a new table, for the same reason as below
                accounts[BareName(me)] = Copy(mainNode)
                RememberCopy(AddonKey(e.name, e.profile), mainNode, {})
                if not have[e.name .. "/" .. tostring(e.profile)] then
                    undo.items[#undo.items + 1] = { name = e.name, profile = e.profile, old = myNode or false, harvest = true }
                end
                copied = copied + 1
            end
        elseif mainWide then
            local _, keep = AS.CopyRule(e.name)
            local mine = profile[me]
            local madeNode = false
            if type(mine) ~= "table" then
                mine = {}
                profile[me] = mine
                madeNode = true
            end
            local old = mine[WIDE]
            local hadOld = type(old) == "table"
            -- the main's settings, minus the parts every account keeps for itself, plus this
            -- account's kept parts
            local new = Merge(mainWide, hadOld and old or nil, keep) or {}
            -- for undo: this account's settings without the kept parts
            local stash = false
            if hadOld then stash = Merge(old, nil, keep) or {} end
            -- A new table, not a change to the old one: the running addon keeps writing to the old
            -- one until the reload, and that must not land on top of the copy.
            mine[WIDE] = new
            RememberCopy(AddonKey(e.name, e.profile), mainWide, keep)
            if not have[e.name .. "/" .. tostring(e.profile)] then
                undo.items[#undo.items + 1] = { name = e.name, profile = e.profile, old = stash, madeNode = madeNode or nil }
            end
            copied = copied + 1
        end
    end
    return copied
end

------------------------------------------------------------------------------
-- Base game window layout (kept per character in the game's own saved data)
------------------------------------------------------------------------------
local function CharacterNode(account, character)
    local root = ZO_Ingame_SavedVariables
    if type(root) ~= "table" then return nil end
    local profile = root["Default"]
    if type(profile) ~= "table" then return nil end
    local acct = profile[account]
    if type(acct) ~= "table" then return nil end
    local node = acct[character]
    if type(node) ~= "table" then return nil end
    return node
end

-- Where a layout part sits: the character's own node, or the account-wide node for a "wide" part.
-- Returns the main's node, this account's node and the undo key ("$AccountWide" or the character).
local function LayoutNodes(part)
    local sv = AS.SV()
    local snap = sv.snapshot
    if not snap or not snap.char or not sv.main or sv.main == GetDisplayName() then return nil end
    if part.wide then
        return CharacterNode(sv.main, WIDE), CharacterNode(GetDisplayName(), WIDE), WIDE
    end
    local character = GetUnitName("player")
    return CharacterNode(sv.main, snap.char), CharacterNode(GetDisplayName(), character), character
end

-- The layout parts of the main that differ here: { key, name }.
function AS.LayoutPlan()
    local list = {}
    for _, part in ipairs(LAYOUT_PARTS) do
        local from, to = LayoutNodes(part)
        if from and to and type(from[part.key]) == "table" and not Same(from[part.key], to[part.key])
            and not AlreadyCopied(LayoutKey(part), from[part.key]) then
            list[#list + 1] = part
        end
    end
    return list
end

-- Returns how many parts were copied. The old ones go into the undo record.
function AS.CopyLayout(list, undo)
    local n = 0
    for _, part in ipairs(list) do
        local from, to, undoKey = LayoutNodes(part)
        if from and to and type(from[part.key]) == "table" then
            local old = undo.layouts[undoKey]
            if not old then
                old = {}
                undo.layouts[undoKey] = old
            end
            if old[part.key] == nil then old[part.key] = to[part.key] or false end
            to[part.key] = Copy(from[part.key])
            RememberCopy(LayoutKey(part), from[part.key])
            n = n + 1
        end
    end
    return n
end

------------------------------------------------------------------------------
-- The main account's other characters (2026.12.12.01): they take the main character's chat window,
-- frame rate and ping meter and quest tracker. HUD positions are kept once per account, so they are
-- the same on every character here already.
------------------------------------------------------------------------------
-- The main character's layout parts that differ on the character you're on: { key, name }.
function AS.MainLayoutPlan()
    local list = {}
    local mainName = AS.MainCharName()
    if not AS.IsMain() or AS.IsMainChar() or not mainName then return list end
    local me = GetDisplayName()
    local from, to = CharacterNode(me, mainName), CharacterNode(me, GetUnitName("player"))
    if not from or not to or from == to then return list end
    for _, part in ipairs(LAYOUT_PARTS) do
        if not part.wide and type(from[part.key]) == "table" and not Same(from[part.key], to[part.key])
            and not AlreadyCopied(LayoutKey(part), from[part.key]) then
            list[#list + 1] = part
        end
    end
    return list
end

-- Copies the parts MainLayoutPlan listed. Returns how many were copied.
function AS.CopyMainLayout(list)
    local mainName = AS.MainCharName()
    local me = GetDisplayName()
    local from, to = CharacterNode(me, mainName), CharacterNode(me, GetUnitName("player"))
    if not from or not to then return 0 end
    local n = 0
    for _, part in ipairs(list) do
        if type(from[part.key]) == "table" then
            to[part.key] = Copy(from[part.key])
            RememberCopy(LayoutKey(part), from[part.key])
            n = n + 1
        end
    end
    return n
end

-- Accounts that copied before 1.0.1 have no fingerprints yet. Once per account: what still shows as
-- different although this account already copied it from the current snapshot (it has an undo
-- record for it) counts as copied, so it doesn't ask for one more needless copy and reload.
function AS.SeedCopies()
    local sv = AS.SV()
    local snap = sv.snapshot
    if not snap or not sv.main or sv.main == GetDisplayName() then return end
    local rec = AS.AccountRecord()
    if rec.copiedSeeded or (rec.addonsAt or 0) < (snap.time or 0) then return end
    rec.copiedSeeded = true
    local undo = AS.SV().undo[GetDisplayName()]
    if type(undo) ~= "table" then return end
    local had = {}
    for _, item in ipairs(undo.items or {}) do had[AddonKey(item.name, item.profile)] = true end
    local main = sv.main
    for _, e in ipairs(AS.AddonPlan()) do
        local key = AddonKey(e.name, e.profile)
        if had[key] then
            local _, keep = AS.CopyRule(e.name)
            if IsHarvest(e.name) then
                local _, mainNode = HarvestNodes(e.name, main, GetDisplayName())
                if mainNode then RememberCopy(key, mainNode, {}) end
            else
                local root = _G[e.name]
                local profile = type(root) == "table" and root[e.profile]
                local mainWide = type(profile) == "table" and WideOf(profile, main)
                if mainWide then RememberCopy(key, mainWide, keep) end
            end
        end
    end
    for _, part in ipairs(AS.LayoutPlan()) do
        local from, _, undoKey = LayoutNodes(part)
        local old = undo.layouts and undo.layouts[undoKey]
        if from and type(old) == "table" and old[part.key] ~= nil then RememberCopy(LayoutKey(part), from[part.key]) end
    end
end

------------------------------------------------------------------------------
-- Undo
------------------------------------------------------------------------------
function AS.UndoInfo()
    return AS.SV().undo[GetDisplayName()]
end

-- Puts one addon's settings back from its undo item. Returns true when it was put back.
local function RestoreItem(item, me)
    local root = _G[item.name]
    if item.harvest then
        local accounts = type(root) == "table" and root.account
        if type(accounts) ~= "table" then return false end
        if type(item.old) == "table" then accounts[BareName(me)] = item.old else accounts[BareName(me)] = nil end
        return true
    end
    local profile = type(root) == "table" and root[item.profile]
    local mine = type(profile) == "table" and profile[me]
    if type(mine) ~= "table" then return false end
    local _, keep = AS.CopyRule(item.name)
    local current = mine[WIDE]
    local old = type(item.old) == "table" and item.old or nil
    -- the kept parts (stats, logs) never left, so they stay as they are now
    local restored = Merge(old, type(current) == "table" and current or nil, keep)
    if old and not restored then restored = {} end
    mine[WIDE] = restored
    if item.madeNode and next(mine) == nil then profile[me] = nil end
    return true
end

-- The names of the addons this account can undo, sorted.
function AS.UndoNames()
    local undo = AS.SV().undo[GetDisplayName()]
    local seen, names = {}, {}
    for _, item in ipairs(undo and undo.items or {}) do
        if not seen[item.name] then
            seen[item.name] = true
            names[#names + 1] = item.name
        end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

-- The undo name that matches what was typed, whatever its capitals.
function AS.FindUndoName(typed)
    typed = zo_strlower(zo_strtrim(typed or ""))
    for _, name in ipairs(AS.UndoNames()) do
        if zo_strlower(name) == typed then return name end
    end
    return nil
end

-- Puts back one addon's settings and unticks it, so the next Apply leaves it alone. The rest of
-- the undo record stays. Returns how many of its profiles were put back. The caller reloads the UI.
function AS.UndoOneAddon(name)
    local sv = AS.SV()
    local me = GetDisplayName()
    local undo = sv.undo[me]
    if not undo then return 0 end
    local n, rest = 0, {}
    for _, item in ipairs(undo.items or {}) do
        -- an addon that is off on this character can't be put back now: its undo data stays
        if item.name == name and RestoreItem(item, me) then
            n = n + 1
        else
            rest[#rest + 1] = item
        end
    end
    undo.items = rest
    if n > 0 then
        AS.ForgetCopies(name)
        AS.SetPicked(name, false)
    end
    if #rest == 0 and next(undo.layouts or {}) == nil then sv.undo[me] = nil end
    return n
end

-- Puts back the addon settings and window layout this account had before copying replaced them.
-- Returns how many things were put back. The caller reloads the UI.
function AS.UndoAddons()
    local sv = AS.SV()
    local me = GetDisplayName()
    local undo = sv.undo[me]
    if not undo then return 0 end
    local n, left = 0, {}
    for _, item in ipairs(undo.items or {}) do
        -- an addon that is off on this character can't be put back now: its undo data stays
        if RestoreItem(item, me) then n = n + 1 AS.ForgetCopies(item.name) else left[#left + 1] = item end
    end
    for character, parts in pairs(undo.layouts or {}) do
        local to = CharacterNode(me, character)
        if to then
            for key, old in pairs(parts) do
                if old == false then to[key] = nil else to[key] = old end
                n = n + 1
            end
        end
    end
    if #left > 0 then
        undo.items, undo.layouts = left, {}
    else
        sv.undo[me] = nil
        AS.ForgetCopies()
    end
    return n
end

-- 2026.12.22.03 (Albert): pChat keeps each character's chat window in chatConfSync, by character
-- id. Copies before this version took the main's list to every account (it is kept per account
-- now, Rules.lua), so every account held every character's chat window: about 6 MB of his saved
-- file, loaded at each login. At each login this drops the characters that aren't on this
-- account. pChat never reads them here. "lastChar" (what pChat gives a new character) stays.
-- Only when pChat's settings are ticked for copying, and only once the game lists this account's
-- characters, the one you are on included.
function AS.TrimPChatLayouts()
    if not (AS.SV().pick or {}).PCHAT_OPTS then return end
    local root = rawget(_G, "PCHAT_OPTS")
    local world = type(root) == "table" and root[GetWorldName()]
    local account = type(world) == "table" and world[GetDisplayName()]
    local wide = type(account) == "table" and account["$AccountWide"]
    local layouts = type(wide) == "table" and wide.chatConfSync
    if type(layouts) ~= "table" then return end
    local mine = {}
    for i = 1, GetNumCharacters() do
        local id = select(7, GetCharacterInfo(i))
        if id then mine[tostring(id)] = true end
    end
    if not mine[tostring(GetCurrentCharacterId())] then return end
    for key in pairs(layouts) do
        if key ~= "lastChar" and not mine[tostring(key)] then layouts[key] = nil end
    end
end

-- Undo data is kept for a week from an account's first copy, so the saved file doesn't grow for good.
function AS.PruneUndo()
    local sv = AS.SV()
    local cutoff = GetTimeStamp() - UNDO_DAYS * 86400
    for account, undo in pairs(sv.undo) do
        if type(undo) ~= "table" or (undo.time or 0) < cutoff then sv.undo[account] = nil end
    end
end
