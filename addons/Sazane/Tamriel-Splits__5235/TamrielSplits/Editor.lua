--[[
  Tamriel Splits — split editor (the logic behind Settings > Addons > Tamriel Splits > Edit splits)

  Editing keeps your records lined up with the rows:
   * Rename / change trigger names: nothing else changes.
   * Delete a row: its time merges into the next segment (that segment's best is cleared).
   * Add a row: the new row and the one after it start with no best segment.
   * Move a row: per-split PB times and bests around it are cleared (the old ones no longer fit).
  Your overall PB time is always kept. The "Trial complete" row stays last.
]]

local TS = TamrielSplits
local E = { name = nil, vet = true, row = 1, category = "dungeon" }

E.CATEGORIES = {
    { id = "dungeon", label = "Dungeons" },
    { id = "trial",   label = "Trials" },
    { id = "arena",   label = "Arenas" },
    { id = "other",   label = "Other" },
}
TS.Editor = E

----------------------------------------------------------------------
-- Which zone is being edited
----------------------------------------------------------------------
function E.ZoneChoices()
    local seen, list = {}, {}
    local function add(name, data)
        if not name then return end
        local k = TS.Norm(name)
        if not seen[k] and TS.ZoneCategory(name, data) == E.category then
            seen[k] = true
            list[#list + 1] = name
        end
    end
    for name in pairs(TS.Presets or {}) do add(name) end
    for _, parsed in pairs(TS.CodePresetPlaces()) do add(parsed.name) end
    for name in pairs(TS.Arenas or {}) do add(name) end
    for _, data in pairs(TS.sv.zones) do add(data.name, data) end
    -- Oldest first; anything not in the release list (new content) goes last, A-Z.
    if not E.releaseRank then
        E.releaseRank = {}
        for i, name in ipairs(TS.ReleaseOrder or {}) do E.releaseRank[TS.Norm(name)] = i end
    end
    local rank = E.releaseRank
    table.sort(list, function(a, b)
        local ra, rb = rank[TS.Norm(a)] or math.huge, rank[TS.Norm(b)] or math.huge
        if ra ~= rb then return ra < rb end
        return a < b
    end)
    return list
end

function E.SetCategory(cat)
    if cat == E.category then return end
    E.category = cat
    E.name = E.ZoneChoices()[1]
    E.row = 1
end

function E.Key()
    return E.name and TS.KeyFor(E.name, E.vet)
end

-- Returns the zone's records. With create=false, zones never visited return a read-only preview.
function E.Data(create)
    local key = E.Key()
    if not key then return nil end
    local data = TS.sv.zones[key]
    if data or not create then
        if data then return data end
        local route, _, types, trigs, extras, modes = TS.PresetRoute(E.name, E.vet)
        return { route = route, triggers = trigs, triggerTypes = types, extraConds = extras, condMode = modes, preview = true, vet = E.vet }
    end
    return TS.GetZoneData(key, E.name, E.vet)
end

function E.Route()
    local d = E.Data(false)
    return d and d.route or {}
end

function E.SelectCurrentZone()
    if TS.zone and TS.zone.eligible then
        E.name, E.vet = TS.zone.name, TS.zone.vet
        E.category = TS.ZoneCategory(TS.zone.name, TS.zone.data)
    elseif not E.name then
        E.name = E.ZoneChoices()[1]
    end
    E.row = 1
end

-- Editing is always allowed, even mid-run (so you can build splits while you play).
-- Adding, deleting, moving or replacing splits resets a run in progress there,
-- because its split times no longer line up with the list.
local function BeforeStructureChange(key)
    key = key or E.Key()
    if TS.IsRunning() and TS.run.zoneKey == key then
        TS.ResetRun(true)
        d(TS.Tag() .. " Run reset because its split list changed.")
    end
end
E.BeforeStructureChange = BeforeStructureChange

local function IsTrialRow(i)
    return E.Route()[i] == TS.TRIAL_END_LABEL
end

function E.CanEditRow(i)
    i = i or E.row
    return E.Route()[i] ~= nil and not IsTrialRow(i)
end

----------------------------------------------------------------------
-- Applying a change
----------------------------------------------------------------------
-- map[newIndex] = oldIndex (nil = new/empty). Returns a fresh table with no holes problems.
local function Remap(t, newN, map)
    local out = {}
    if not t then return out end
    for j = 1, newN do
        local old = map[j]
        if old then out[j] = t[old] end
    end
    return out
end

local function Apply(data, newN, map, clearPB, clearBest)
    BeforeStructureChange()
    data.route    = Remap(data.route, newN, map)
    data.triggers = Remap(data.triggers, newN, map)
    data.triggerTypes = Remap(data.triggerTypes, newN, map)
    data.extraConds = Remap(data.extraConds, newN, map)
    data.condMode = Remap(data.condMode, newN, map)
    data.best     = Remap(data.best, newN, map)
    if data.pb and data.pb.splits then
        data.pb.splits = Remap(data.pb.splits, newN, map)
        for _, j in ipairs(clearPB or {}) do data.pb.splits[j] = nil end
    end
    for _, j in ipairs(clearBest or {}) do data.best[j] = nil end
end

local function AfterEdit()
    local key = E.Key()
    -- your own edits stop the list following DefaultSplits.lua updates (Restore default turns it back on)
    local d = key and TS.sv.zones[key]
    if d then d.edited = true end
    if TS.zone and TS.zone.key == key and TS.zone.data then
        TS.BuildMatchers()
        TS.UI_Refresh()
    end
    if E.Refresh then E.Refresh() end
end

----------------------------------------------------------------------
-- Edit operations
----------------------------------------------------------------------
function E.Rename(text)
    local i = E.row
    if not E.CanEditRow(i) then return end
    text = zo_strtrim(text or "")
    if text == "" then return end
    local data = E.Data(true)
    local old = data.route[i]
    -- Keep matching the same boss: if this split had no custom trigger, its old name becomes the trigger.
    local kind = TS.RowType(data, i)
    if (kind == "boss" or kind == "kill") and not (data.triggers[i] and data.triggers[i] ~= "") and old ~= text then
        data.triggers[i] = (old:gsub(" & ", ", "))
    end
    data.route[i] = text
    for alias, label in pairs(data.aliases or {}) do
        if label == old then data.aliases[alias] = text end
    end
    AfterEdit()
end

function E.GetType()
    local d = E.Data(false)
    if not d or not d.route[E.row] then return "boss" end
    return TS.RowType(d, E.row)
end

function E.SetType(kind)
    local i = E.row
    if not E.CanEditRow(i) then return end
    local data = E.Data(true)
    data.triggerTypes = data.triggerTypes or {}
    local old = TS.RowType(data, i)
    data.triggerTypes[i] = (kind ~= "boss") and kind or nil
    -- Boss-name text doesn't make sense as area/quest/NPC text, so start those blank.
    local nameBased = { boss = true, kill = true }
    if nameBased[old] ~= nameBased[kind] then data.triggers[i] = nil end
    -- "Next fight ends" only confirms a boss kill; it goes when the split stops being a boss split.
    if old == "boss" and kind ~= "boss" and data.extraConds and data.extraConds[i] then
        local list = data.extraConds[i]
        for k = #list, 1, -1 do if list[k].kind == "combatEnd" then table.remove(list, k) end end
    end
    AfterEdit()
end

function E.TypeHint()
    local t = TS.TRIGGER_BY_ID[E.GetType()]
    return t and t.hint or ""
end

function E.GetTriggers()
    local d = E.Data(false)
    local t = d and d.triggers and d.triggers[E.row]
    if t and t ~= "" then return t end
    local kind = E.GetType()
    local label = d and d.route[E.row]
    if not label or (kind ~= "boss" and kind ~= "kill") then return "" end
    return (label:gsub(" & ", ", "))
end

function E.SetTriggers(text)
    local i = E.row
    if not E.CanEditRow(i) then return end
    local data = E.Data(true)
    text = zo_strtrim(text or "")
    local kind = TS.RowType(data, i)
    local default = (kind == "boss" or kind == "kill") and (data.route[i]:gsub(" & ", ", ")) or ""
    data.triggers[i] = (text ~= "" and text ~= default) and text or nil
    AfterEdit()
end

function E.Delete()
    local i = E.row
    if not E.CanEditRow(i) then return end
    local data = E.Data(true)
    local n = #data.route
    local map = {}
    for j = 1, n - 1 do map[j] = (j < i) and j or j + 1 end
    Apply(data, n - 1, map, nil, { i })
    E.row = math.max(1, math.min(i, n - 1))
    AfterEdit()
end

-- Adds a new split below the selected one (or as the first split if the list is empty).
function E.AddBelow(name)
    local data = E.Data(true)
    local n = #data.route
    local at = (n == 0) and 1 or (E.row + 1)
    -- Never add below "Trial complete"
    if n > 0 and data.route[n] == TS.TRIAL_END_LABEL and at > n then at = n end
    local map = {}
    for j = 1, n + 1 do
        if j < at then map[j] = j elseif j > at then map[j] = j - 1 end
    end
    Apply(data, n + 1, map, nil, { at, at + 1 })
    data.route[at] = (name and name ~= "") and name or "New split"
    E.row = at
    AfterEdit()
end

local function Swap(i, k)
    local data = E.Data(true)
    local n = #data.route
    local lo, hi = math.min(i, k), math.max(i, k)
    local map = {}
    for j = 1, n do map[j] = j end
    map[lo], map[hi] = hi, lo
    Apply(data, n, map, { lo, hi }, { lo, hi, hi + 1 })
    E.row = k
    AfterEdit()
end

function E.MoveUp()
    local i = E.row
    if E.CanEditRow(i) and i > 1 then Swap(i, i - 1) end
end

function E.MoveDown()
    local i = E.row
    local route = E.Route()
    if E.CanEditRow(i) and route[i + 1] and not IsTrialRow(i + 1) then Swap(i, i + 1) end
end

function E.HasPreset()
    return E.name ~= nil and TS.HasBuiltIn(E.name)
end

function E.RestoreDefault()
    BeforeStructureChange()
    local data = E.Data(true)
    if TS.CodeSig(E.name, E.vet) then
        -- from a DefaultSplits code: exactly as written (PB times carried over by split name)
        TS.ApplyCodeList(data)
    else
        local route, _, types, trigs, extras, modes = TS.PresetRoute(E.name, E.vet)
        local oldRoute, oldPB, oldBest = data.route, data.pb and data.pb.splits, data.best
        data.route, data.triggerTypes, data.triggers = route, types, trigs
        data.extraConds, data.condMode = extras, modes
        TS.AddCombatEndConds(data)          -- built-in boss splits wait for the fight to end
        E.SetTrashRows(data, true)          -- the built-in list includes trash splits
        -- carry PB times over by split name from the list as it was
        local newRoute = data.route
        data.route = oldRoute
        if data.pb then data.pb.splits = oldPB end
        data.best = oldBest
        TS.CarryRecords(data, newRoute)
        data.route = newRoute
    end
    E.row = 1
    AfterEdit()
    data.edited = nil                       -- back to following the built-in list
end

-- Clears PB, best segments and run history for the selected zone/difficulty. Splits stay as they are.
function E.ClearRecords()
    BeforeStructureChange()
    local key = E.Key()
    local data = key and TS.sv.zones[key]
    if not data then return end
    data.pb = nil
    data.best = {}
    data.history = {}
    if TS.zone and TS.zone.key == key then
        if TS.run and TS.run.finished then TS.run = nil end
        TS.UI_Refresh()
    end
    if E.Refresh then E.Refresh() end
end

----------------------------------------------------------------------
-- Custom instances (content without a built-in split list)
----------------------------------------------------------------------
function E.IsCustom()
    local key = E.Key()
    local d = key and TS.sv.zones[key]
    return d ~= nil and d.custom == true
end

-- Re-checks the place you're standing in (after adding/removing a custom instance).
local function RecheckHere()
    if TS.OnPlayerActivated and not TS.IsRunning() then TS.OnPlayerActivated() end
end

-- Creates (or selects, if it already exists) an instance with this name/type/difficulty.
function E.CreateInstance(name, category, vet)
    name = zo_strtrim(name or "")
    if name == "" then return false end
    local key = TS.KeyFor(name, vet)
    local data = TS.sv.zones[key]
    if not data then
        data = TS.GetZoneData(key, name, vet)
        data.custom = true
    end
    data.kind = data.kind or category
    if data.custom then data.kind = category end
    E.category = TS.ZoneCategory(name, data)
    E.name, E.vet, E.row = data.name, vet, 1
    RecheckHere()
    if E.Refresh then E.Refresh() end
    return true
end

-- Removes a custom instance you created (this difficulty only), including its records.
function E.DeleteInstance()
    if not E.IsCustom() then return end
    BeforeStructureChange()
    TS.sv.zones[E.Key()] = nil
    E.name = E.ZoneChoices()[1]
    E.row = 1
    RecheckHere()
    if E.Refresh then E.Refresh() end
end

----------------------------------------------------------------------
-- Share codes: the split list of one instance (no times), as one line of text
--   TS1~<instance>~<type>~<n|v>~<split>^<ends when>^<trigger text>~<split>^...
----------------------------------------------------------------------
local CODE_PREFIX = "TS1"
local ESC = { ["%"] = "%25", ["~"] = "%7E", ["^"] = "%5E", ["|"] = "%7C", ["\n"] = "%0A" }

local function Enc(str)
    return (tostring(str or ""):gsub("[%%~%^|\n]", ESC))
end

local function Dec(str)
    return (str:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local function SplitOn(str, sep)
    local out = {}
    for part in (str .. sep):gmatch("(.-)%" .. sep) do out[#out + 1] = part end
    return out
end

function E.ExportCode()
    if not E.name then return "" end
    local d = E.Data(false)
    local parts = { CODE_PREFIX, Enc(E.name), E.category, E.vet and "v" or "n" }
    for i, label in ipairs(d.route) do
        local kind = TS.RowType(d, i)
        if kind == "trial" then kind = "trial" end
        local trig = (d.triggers and d.triggers[i]) or ""
        local row = Enc(label) .. "^" .. kind .. "^" .. Enc(trig)
        local extras = d.extraConds and d.extraConds[i]
        local mode = d.condMode and d.condMode[i]
        if (extras and #extras > 0) or mode == "any" then
            row = row .. "^" .. (mode or "all")
            for _, c in ipairs(extras or {}) do row = row .. "^" .. c.kind .. "^" .. Enc(c.text or "") end
        end
        parts[#parts + 1] = row
    end
    return table.concat(parts, "~")
end

-- Returns a table describing the code, or nil and a reason.
function E.ParseCode(code)
    code = zo_strtrim(code or "")
    if code == "" then return nil, "Paste a share code above." end
    local fields = SplitOn(code, "~")
    if fields[1] ~= CODE_PREFIX or #fields < 4 then
        return nil, "That isn't a Tamriel Splits share code."
    end
    local name = Dec(fields[2])
    if name == "" then return nil, "The code has no instance name." end
    local cat = fields[3]
    local valid = { dungeon = true, trial = true, arena = true, other = true }
    if not valid[cat] then cat = "other" end
    local res = { name = name, category = cat, vet = (fields[4] == "v"), rows = {} }
    for i = 5, #fields do
        local f = SplitOn(fields[i], "^")
        local label = Dec(f[1] or "")
        local kind = f[2] or "boss"
        if label ~= "" then
            if kind ~= "trial" and not TS.TRIGGER_BY_ID[kind] then kind = "boss" end
            local row = { label = label, kind = kind, trigger = Dec(f[3] or "") }
            if f[4] == "any" or f[4] == "all" then
                row.mode = f[4]
                row.extras = {}
                for k = 5, #f - 1, 2 do
                    local ek = f[k]
                    if TS.TRIGGER_BY_ID[ek] then row.extras[#row.extras + 1] = { kind = ek, text = Dec(f[k + 1] or "") } end
                end
            end
            res.rows[#res.rows + 1] = row
        end
    end
    return res
end

-- Can't overwrite the splits of a run that's in progress.
function E.ImportBlocked(parsed, vets)
    do return false end   -- imports reset a run in progress instead of being blocked
    for _, vet in ipairs(vets) do
        if TS.run.zoneKey == TS.KeyFor(parsed.name, vet) then return true end
    end
    return false
end

-- Writes the imported split list into each chosen difficulty. Your times stay: personal best split
-- times move with splits that keep their name; best segments where the split before is unchanged.
function E.ImportCode(parsed, vets)
    if not parsed or E.ImportBlocked(parsed, vets) then return false end
    for _, vet in ipairs(vets) do
        local key = TS.KeyFor(parsed.name, vet)
        BeforeStructureChange(key)
        local data = TS.sv.zones[key]
        if not data then
            data = TS.GetZoneData(key, parsed.name, vet)
            local builtIn = TS.HasBuiltIn(parsed.name) or TS.ZoneCategory(parsed.name) == "arena"
            if not builtIn then data.custom = true end
        end
        if data.custom then data.kind = parsed.category end

        local route, types, trigs, extras, modes = {}, {}, {}, {}, {}
        for _, row in ipairs(parsed.rows) do
          if row.kind ~= "trial" then          -- an old "Trial complete" row is now part of the last split
            local i = #route + 1
            route[i] = row.label
            if row.kind ~= "boss" then types[i] = row.kind end
            if row.trigger ~= "" then trigs[i] = row.trigger end
            if row.extras and #row.extras > 0 then extras[i] = row.extras end
            if row.mode == "any" then modes[i] = "any" end
          end
        end
        TS.CarryRecords(data, route)        -- PB times stay with splits that keep their name
        data.route, data.triggerTypes, data.triggers = route, types, trigs
        data.extraConds, data.condMode = extras, modes
        TS.StripTrialEnd(data)
        if TS.zone and TS.zone.key == key and TS.zone.data then TS.BuildMatchers() end
    end
    E.name = parsed.name
    E.vet = vets[1]
    E.category = TS.ZoneCategory(parsed.name, TS.sv.zones[TS.KeyFor(parsed.name, vets[1])])
    E.row = 1
    if TS.OnPlayerActivated and not TS.IsRunning() then TS.OnPlayerActivated() end
    TS.UI_Refresh()
    if E.Refresh then E.Refresh() end
    return true
end

----------------------------------------------------------------------
-- Memory list (areas / enemies / NPC lines / quest updates seen in an instance)
----------------------------------------------------------------------
E.MEMORY_KINDS = {
    { id = "area",  label = "Areas" },
    { id = "enemy", label = "Enemies" },
    { id = "say",   label = "NPC lines" },
    { id = "quest", label = "Quests" },
}
E.memKind, E.memRow = "area", 1

function E.MemoryItems()
    local mem = E.name and TS.MemoryFor(E.name, false)
    return (mem and mem[E.memKind]) or {}
end

function E.SelectedMemory()
    return E.MemoryItems()[E.memRow]
end

-- Trigger type and short split name for a remembered entry.
local function MemoryTrigger(entry)
    local kind = E.memKind
    if kind == "enemy" then return (entry.tag == "boss") and "boss" or "kill", entry.text end
    if kind == "area" then return "area", entry.text end
    if kind == "quest" then return "quest", entry.text end
    return "say", entry.text
end

local function ShortName(entry)
    local base = entry.text
    if E.memKind == "say" and entry.tag then base = entry.tag .. " speaks" end
    if #base > 40 then base = base:sub(1, 38) .. "..." end
    return base
end

function E.CanUseMemory()
    return E.SelectedMemory() ~= nil and E.CanEditRow()
end

function E.CanAddMemory()
    return E.SelectedMemory() ~= nil and E.name ~= nil
end

-- Makes the selected split end on the remembered entry.
function E.UseMemory()
    local entry = E.SelectedMemory()
    if not entry or not E.CanEditRow() then return end
    local kind, text = MemoryTrigger(entry)
    local current = E.GetType()
    -- Adding another boss/enemy name to a name-based split keeps the names already there.
    if (kind == "boss" or kind == "kill") and current == kind then
        local existing = E.GetTriggers()
        if existing ~= "" and not TS.Norm(existing):find(TS.Norm(text), 1, true) then
            text = existing .. ", " .. text
        elseif existing ~= "" then
            text = existing
        end
    else
        E.SetType(kind)
    end
    E.SetTriggers(text)
end

-- Adds a new split below the selected one, set up from the remembered entry.
function E.AddFromMemory()
    local entry = E.SelectedMemory()
    if not entry then return end
    local kind, text = MemoryTrigger(entry)
    E.AddBelow(ShortName(entry))
    E.SetType(kind)
    E.SetTriggers(text)
end

function E.ForgetMemory()
    if E.name then TS.sv.memory[TS.Norm(E.name)] = nil end
    E.memRow = 1
    if E.Refresh then E.Refresh() end
end

----------------------------------------------------------------------
-- Trash splits: a "Trash" split before every boss, ending when that boss is engaged.
----------------------------------------------------------------------
local TRASH_LABEL = "Trash"

-- Adds (on = true) or removes (on = false) the trash split in front of each boss split of one instance.
-- PB split times at the boss kills stay; best segments of the boss splits restart (they measure something new).
function E.SetTrashRows(data, on)
    local route = data.route or {}
    local types = data.triggerTypes or {}
    local n = #route
    local newRoute, newTypes, newTrig, map, clearBest = {}, {}, {}, {}, {}
    local function kindOf(i) return TS.RowType(data, i) end
    local changed = false
    for i = 1, n do
        local kind = kindOf(i)
        local isTrash = (kind == "pull" and route[i] == TRASH_LABEL)
        if isTrash and not on then
            changed = true                                   -- drop it
            clearBest[#clearBest + 1] = #newRoute + 1          -- the boss after it measures from the boss before again
        elseif not isTrash then
            if on and kind == "boss" and not (i > 1 and kindOf(i - 1) == "pull") then
                newRoute[#newRoute + 1] = TRASH_LABEL
                newTypes[#newRoute] = "pull"
                map[#newRoute] = nil
                clearBest[#clearBest + 1] = #newRoute
                clearBest[#clearBest + 1] = #newRoute + 1
                changed = true
            end
            newRoute[#newRoute + 1] = route[i]
            map[#newRoute] = i
            newTypes[#newRoute] = types[i]
            newTrig[#newRoute] = data.triggers and data.triggers[i]
        else
            newRoute[#newRoute + 1] = route[i]
            map[#newRoute] = i
            newTypes[#newRoute] = types[i]
            newTrig[#newRoute] = data.triggers and data.triggers[i]
        end
    end
    if not changed then return false end
    local newN = #newRoute
    local function remap(t)
        local out = {}
        if not t then return out end
        for j = 1, newN do if map[j] then out[j] = t[map[j]] end end
        return out
    end
    data.best = remap(data.best)
    data.extraConds = remap(data.extraConds)
    data.condMode = remap(data.condMode)
    if data.pb and data.pb.splits then data.pb.splits = remap(data.pb.splits) end
    for _, j in ipairs(clearBest) do data.best[j] = nil end
    data.route, data.triggerTypes, data.triggers = newRoute, newTypes, newTrig
    return true
end

----------------------------------------------------------------------
-- Extra conditions: a split can need several triggers (all of them, or any one)
----------------------------------------------------------------------
E.MAX_CONDS = 5

-- Condition list of the selected split: { {kind=, text=}, ... } (first = "Ends when").
function E.Conds()
    local d = E.Data(false)
    local i = E.row
    if not d or not d.route[i] or d.route[i] == TS.TRIAL_END_LABEL then return {} end
    local out = { { kind = E.GetType(), text = E.GetTriggers() } }
    for _, c in ipairs((d.extraConds and d.extraConds[i]) or {}) do out[#out + 1] = { kind = c.kind, text = c.text or "" } end
    return out
end

local function Extras(create)
    local data = E.Data(create)
    if not data then return nil end
    data.extraConds = data.extraConds or {}
    if create and not data.extraConds[E.row] then data.extraConds[E.row] = {} end
    return data.extraConds[E.row], data
end

function E.CondKind(ci)
    local c = E.Conds()[ci]
    return c and c.kind or "boss"
end

function E.CondText(ci)
    local c = E.Conds()[ci]
    return c and c.text or ""
end

function E.SetCondKind(ci, kind)
    if not E.CanEditRow() then return end
    if ci == 1 then return E.SetType(kind) end
    local list = Extras(true)
    if list[ci - 1] then
        if list[ci - 1].kind ~= kind then list[ci - 1].text = "" end
        list[ci - 1].kind = kind
    end
    AfterEdit()
end

function E.SetCondText(ci, text)
    if not E.CanEditRow() then return end
    if ci == 1 then return E.SetTriggers(text) end
    local list = Extras(true)
    if list[ci - 1] then list[ci - 1].text = zo_strtrim(text or "") end
    AfterEdit()
end

function E.AddCond()
    if not E.CanEditRow() or #E.Conds() >= E.MAX_CONDS then return end
    local list = Extras(true)
    list[#list + 1] = { kind = "area", text = "" }
    AfterEdit()
end

function E.RemoveCond(ci)
    if not E.CanEditRow() or ci < 2 then return end
    local list, data = Extras(true)
    table.remove(list, ci - 1)
    if #list == 0 then data.extraConds[E.row] = nil end
    AfterEdit()
end

function E.GetMode()
    local d = E.Data(false)
    return (d and d.condMode and d.condMode[E.row]) or "all"
end

function E.SetMode(mode)
    if not E.CanEditRow() then return end
    local data = E.Data(true)
    data.condMode = data.condMode or {}
    data.condMode[E.row] = (mode == "any") and "any" or nil
    AfterEdit()
end

----------------------------------------------------------------------
-- "Cross a line": capturing the two ends of the line
----------------------------------------------------------------------
E.spotCi = 1

function E.Spot(ci)
    return TS.ParseSpot(E.CondText(ci or E.spotCi))
end

local function SaveSpot(ci, spot)
    E.SetCondText(ci, TS.SpotText(spot))
end

-- "Anyone in the group" on/off for a spot (stored as a "group " prefix on the spot text).
function E.SpotGroup(ci)
    return TS.SpotIsGroup(E.CondText(ci or E.spotCi))
end

function E.SetSpotGroup(ci, on)
    if not E.CanEditRow() then return end
    ci = ci or E.spotCi
    on = on and true or false
    if E.SpotGroup(ci) == on then return end
    local text = E.CondText(ci) or ""
    if on then text = "group " .. text else text = text:gsub("^%s*group%s*", "") end
    E.SetCondText(ci, text)
end

-- which: 1 = point A, 2 = point B
function E.SetSpotPoint(ci, which)
    if not E.CanEditRow() then return end
    local zone, x, y, z = TS.PlayerPos()
    if not zone then return end
    local spot = E.Spot(ci) or { shape = "line", group = E.SpotGroup(ci) }
    if spot.zone and spot.zone ~= zone then spot.p1, spot.p2 = nil, nil end   -- other zone: start over
    spot.zone = zone
    if which == 2 then spot.p2 = { x, y, z } else spot.p1 = { x, y, z } end
    SaveSpot(ci, spot)
end

-- Moves one end of the line by `metres` (default 1) after it was placed:
--   "toward" / "away": toward or away from where you stand now (on the ground plane)
--   "longer" / "shorter": away from or toward the other end, keeping the line's direction
-- Directions are worked out from positions, so no compass or camera maths is needed.
E.nudgePoint = 1
function E.NudgeSpot(ci, which, mode, metres)
    if not E.CanEditRow() then return false end
    local spot = E.Spot(ci)
    if not spot then return false end
    which = which or E.nudgePoint
    local p = (which == 2) and spot.p2 or spot.p1
    if not p then return false end
    local fx, fz
    if mode == "toward" or mode == "away" then
        local zone, x, _, z = TS.PlayerPos()
        if not zone or zone ~= spot.zone then return false end
        fx, fz = x, z
    else
        local other = (which == 2) and spot.p1 or spot.p2
        if not other then return false end
        fx, fz = other[1], other[3]
    end
    local dx, dz = fx - p[1], fz - p[3]
    local len = math.sqrt(dx * dx + dz * dz)
    if len < 1 then return false end
    local step = (metres or 1) * 100
    if mode == "toward" then step = math.min(step, len)                 -- don't overshoot your position
    elseif mode == "shorter" then step = math.min(step, len - 100)       -- keep the line at least 1 m long
    else step = -step end
    if step <= 0 and (mode == "toward" or mode == "shorter") then return false end
    p[1] = math.floor(p[1] + dx / len * step + 0.5)
    p[3] = math.floor(p[3] + dz / len * step + 0.5)
    SaveSpot(ci, spot)
    return true
end

-- Live readout for the line editor and the hint under the trigger.
function E.SpotStatus(ci)
    local spot = E.Spot(ci)
    if not spot or not spot.p1 then return "Set point A and point B." end
    if not spot.complete then return "Point A set. Now set point B." end
    local dist = TS.LineDistance(spot)
    if dist == nil then return "Line set. You're not in that zone right now." end
    local text = string.format("%d m from the line (fills when you cross it)", math.floor(dist + 0.5))
    if spot.group then text = text .. "  |c8C949E(anyone in group)|r" end
    return text
end

-- A fixed reference to one line (instance, split, condition), for drawing it on the ground.
function E.SpotGetter(ci)
    local key, row = E.Key(), E.row
    ci = ci or E.spotCi
    return function()
        local data = key and TS.sv.zones[key]
        if not data then
            -- not created yet: fall back to the built-in list preview
            if E.Key() == key then data = E.Data(false) else return nil end
        end
        local text
        if ci == 1 then text = data.triggers and data.triggers[row]
        else
            local ex = data.extraConds and data.extraConds[row] and data.extraConds[row][ci - 1]
            text = ex and ex.text
        end
        return TS.ParseSpot(text)
    end
end
