-- Fury's Armory Toolset: builds shared with every character on this PC (2026.12.16.02, Albert's go on
-- the shared builds mockup, SB1-SB11).
--   One build, no copies: sv.shared.vars holds them, outside any character, so every character on
--   every account on this PC sees the same build. Their ids are text ("s3") so they never mix
--   with a character's own variation ids (numbers). A.Var(id) finds either kind.
--   A shared build goes on whatever base you are on (snap.anyBase) and finds its gear by
--   description (snap.hubGear, the same as an ESO-Hub import), so each character uses its own
--   copies. Save new with a shared build picked makes a variation of it (var.parent), listed
--   under it: its own build from then on.
local A = FurysArmory

local function T() return A.Theme end
local function Clean(text) return zo_strformat("<<1>>", text or "") end

function A.Shared()
    local sv = A.SV()
    sv.shared = sv.shared or { vars = {}, nextId = 1 }
    sv.shared.vars = sv.shared.vars or {}
    sv.shared.nextId = sv.shared.nextId or 1
    return sv.shared
end

function A.IsSharedId(id) return type(id) == "string" and id:sub(1, 1) == "s" end

-- A character's own variation (number id) or a shared build ("s<n>").
function A.Var(id)
    if id == nil then return nil end
    if A.IsSharedId(id) then return A.Shared().vars[tonumber(id:sub(2))] end
    return A.Char().vars[id]
end

-- Every shared build: { [id text] = var }.
function A.SharedVars()
    local out = {}
    for n, var in pairs(A.Shared().vars) do out["s" .. n] = var end
    return out
end

function A.ClassName(classId)
    if not classId or classId == 0 then return "" end
    return Clean(GetClassName(GetUnitGender("player"), classId))
end

-- The class a variation was made on: shared builds keep it; your own are yours.
function A.VarClass(var)
    return var.class or GetUnitClassId("player")
end

-- A build made ready for every character: gear by description, any base, the mundus kept as a
-- reminder, no outfit (outfits belong to one character).
function A.ToShared(snap)
    if not snap.hubGear then
        snap.hubGear = {}
        for _, g in ipairs(snap.gear or {}) do
            if g.link and g.link ~= "" then snap.hubGear[#snap.hubGear + 1] = A.HubPiece(g.e, g.link) end
        end
    end
    snap.gear = {}
    if not snap.hubMundus and #(snap.mundus or {}) > 0 then snap.hubMundus = snap.mundus end
    snap.anyBase = true
    snap.cpFill = true   -- 2026.12.16.05: another character may have fewer points: fill in order
    if snap.look then snap.look.outfit = nil end
    return snap
end

local function NewSharedId()
    local sh = A.Shared()
    local n = sh.nextId
    sh.nextId = n + 1
    return n
end

-- Is this name taken by a shared build or one of this character's variations?
function A.NameTaken(name, except)
    local low = zo_strlower(name)
    for id, var in pairs(A.Char().vars) do
        if id ~= except and zo_strlower(var.name) == low then return true end
    end
    for n, var in pairs(A.Shared().vars) do
        if "s" .. n ~= except and zo_strlower(var.name) == low then return true end
    end
    return false
end

-- SB2: moves a variation of this character to the shared list. Returns the new id.
function A.ShareVar(id, done)
    local c = A.Char()
    local var = c.vars[id]
    if not var then return end
    T().Confirm("Share " .. var.name,
        "Move " .. var.name .. " to \"Shared with all characters\"? Every character on every account on this PC will see it and can load it, on the base it was made on (the load checklist can skip that). It leaves this character's list, so there is still only one.\n\nIts gear is found by description, so each character uses its own copies.",
        "Share", function()
            local n = NewSharedId()
            A.Shared().vars[n] = { name = var.name, snap = A.ToShared(var.snap), at = os.time(), class = GetUnitClassId("player"),
                                   who = GetUnitName("player"), fav = var.fav, bag = var.keep == "bag" or nil, sets = var.sets }   -- 2026.12.18.18: its gear sets come along
            c.vars[id] = nil
            if c.current == id then c.current = "s" .. n end
            A.Msg(var.name .. " is shared with all your characters now.")
            if done then done("s" .. n) end
        end)
end

-- 2026.12.16.09 (Albert: "how do I stop sharing a build?"): Unshare moves a shared build into the
-- list of the character you are on. It still loads on any base with gear found by description.
-- Variations saved under it stay shared and move up a level, as with Delete.
function A.UnshareVar(id, done)
    local var = A.Var(id)
    if not var or not A.IsSharedId(id) then return end
    local n = tonumber(id:sub(2))
    local kids = {}
    for _, other in pairs(A.Shared().vars) do
        if other.parent == n then kids[#kids + 1] = other.name end
    end
    table.sort(kids)
    local text = "Move " .. var.name .. " to " .. Clean(GetUnitName("player")) .. "'s own list? Your other characters won't see it any more. It still loads on the base it was made on, with its gear found by description."
    if #kids > 0 then text = text .. "\n\nIts variations stay shared and move up a level: " .. table.concat(kids, ", ") .. "." end
    T().Confirm("Unshare " .. var.name, text, "Unshare", function()
        local c = A.Char()
        for _, other in pairs(A.Shared().vars) do
            if other.parent == n then other.parent = nil end
        end
        local own = c.nextId
        c.nextId = own + 1
        c.vars[own] = { name = var.name, snap = var.snap, at = var.at or os.time(), class = var.class, fav = var.fav,
                         keep = A.KeepBag(id) and "bag" or nil, sets = var.sets }
        A.Shared().vars[n] = nil
        if c.current == id then c.current = own end
        A.Msg(var.name .. " is in " .. Clean(GetUnitName("player")) .. "'s own list now.")
        if done then done(own) end
    end)
end

-- SB3: Save new with a shared build picked: a variation of it, saved under it.
function A.SharedSaveNew(parentId, typed, done)
    local parent = A.Var(parentId)
    if not parent then return end
    -- one level: a variation of a variation goes under the same shared build
    local topId = parent.parent and ("s" .. parent.parent) or parentId
    local top = A.Var(topId) or parent
    local name = typed ~= "" and typed or (top.name .. " - " .. A.ClassName(GetUnitClassId("player")))
    if A.NameTaken(name) then
        A.Msg("There is already a variation called " .. name .. ". Type another name in the box.")
        return
    end
    T().Confirm("Save new",
        zo_strformat("Save what you have on now as <<1>>, a variation of <<2>>?\n\nIt is saved under <<2>> in \"Shared with all characters\". It is its own build from now on: a later change to <<2>> doesn't change it. (To save a variation for this character only, pick one of its own first.)", name, top.name),
        "Save", function()
            local snap = A.Capture()
            if A.LookOn() then snap.look = A.LookCapture() end
            if A.QuickOn() then snap.quick = A.QuickCapture() end
            local n = NewSharedId()
            A.Shared().vars[n] = { name = name, snap = A.ToShared(snap), at = os.time(), class = GetUnitClassId("player"),
                                   who = GetUnitName("player"), parent = tonumber(topId:sub(2)), bag = true }
            A.Char().current = "s" .. n
            A.Msg("Saved " .. name .. " under " .. top.name .. ".")
            if done then done("s" .. n) end
        end)
end

local function Kids(id)
    local n, names = tonumber(id:sub(2)), {}
    for _, var in pairs(A.Shared().vars) do
        if var.parent == n then names[#names + 1] = var.name end
    end
    table.sort(names)
    return names
end

-- SB4: Update on a shared build changes it for everyone, after a pop-up.
function A.SharedUpdate(id, done)
    local var = A.Var(id)
    if not var then return end
    local kids = Kids(id)
    local text = "This build is shared. Every character that loads it from now on gets what you have on now."
    if #kids > 0 then text = text .. zo_strformat(" Its <<1>> (<<2>>) stay as they are.", #kids == 1 and "variation" or (#kids .. " variations"), table.concat(kids, ", ")) end
    T().Confirm("Update " .. var.name, text, "Update", function()
        local snap = A.Capture()
        if A.LookOn() then snap.look = A.LookCapture() else snap.look = var.snap.look end
        if A.QuickOn() then snap.quick = A.QuickCapture() else snap.quick = var.snap.quick end
        var.snap, var.at = A.ToShared(snap), os.time()
        var.class, var.who = GetUnitClassId("player"), GetUnitName("player")
        A.Char().current = id
        A.Msg("Updated " .. var.name .. " for all your characters.")
        if done then done() end
    end)
end

-- SB9: deleting a shared build keeps its variations; they move up a level.
function A.SharedDelete(id, done)
    local var = A.Var(id)
    if not var then return end
    local kids = Kids(id)
    local text = "Delete " .. var.name .. " for all your characters? This can't be undone."
    if #kids > 0 then text = text .. "\n\nIts variations stay and move up a level: " .. table.concat(kids, ", ") .. "." end
    T().Confirm("Delete", text, "Delete", function()
        local n = tonumber(id:sub(2))
        for _, other in pairs(A.Shared().vars) do
            if other.parent == n then other.parent = nil end
        end
        A.Shared().vars[n] = nil
        if A.Char().current == id then A.Char().current = nil end
        A.Msg("Deleted " .. var.name .. ".")
        if done then done() end
    end, nil, "danger")
end

-- SB5: before a shared build made on another class loads, what will and won't come along.
-- 2026.12.16.08: a build (shared or from ESO-Hub) with more lines of other classes than the game
-- allows opens the pick class lines pop-up instead (Lines.lua); the summary counts the lines that
-- really load (A.LineWant), and lines you can switch to count as usable (AH8).
function A.SharedCheck(id, go)
    local var = A.Var(id)
    if not var then return end
    local s = var.snap
    if not (s.anyBase or s.hub) then go() return end
    if A.linePicks then A.linePicks[id] = nil end
    local facts = A.LineFacts(s)
    if facts.need then A.ShowLines(id, var, facts, go) return end
    if not s.anyBase or A.VarClass(var) == GetUnitClassId("player") then go() return end
    local lines = A.LineReport(s, A.LineWant(s))
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Tip: fill the empty bar slots with your own class skills, then press Save new. It saves as \"" .. var.name .. " - " .. A.ClassName(GetUnitClassId("player")) .. "\" under " .. var.name .. "."
    T().Confirm("Load " .. var.name,
        zo_strformat("<<1>> was saved on a <<2>>. On this <<3>>:\n\n", var.name, A.ClassName(A.VarClass(var)), A.ClassName(GetUnitClassId("player"))) .. table.concat(lines, "\n"),
        "Load", go)
end

------------------------------------------------------------------------------
-- 2026.12.17.22 (Albert: handle Account Sync's character builds "the same way we are doing QoL"):
-- the first time Fury's Armory Toolset is on with Account Sync's saved builds found, each one is brought
-- over as a shared build, once. Account Sync's copy is only read. Its builds section steps aside
-- while Fury's Armory Toolset is on. Account Sync kept only the bars, the champion bar, the quickslots and
-- the gear, so the imported builds are partial (like a build made from an armory slot: loading one
-- buys and slots the bar skills and leaves your other skills alone), go on any base, and keep the
-- attributes you have (snap.noAttr).
------------------------------------------------------------------------------
local AS_TAG = " (Account Sync)"

-- Account Sync's saved builds: { [name] = build }, or nil when it isn't on at this login or has none.
local function AsBuilds()
    local AS = FurysAccountSync
    if not (AS and AS.SV and AS.SV()) then return nil end
    local builds = AS.SV().builds
    if type(builds) ~= "table" or next(builds) == nil then return nil end
    return builds
end

local function BarFrom(saved)
    local bar, classes = {}, {}
    for slot = A.FIRST_SLOT, A.LAST_SLOT do
        local id = saved and saved[slot] or 0
        local progression = id ~= 0 and SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(id) or nil
        local skill = progression and progression:GetSkillData()
        if skill then
            local line = skill:GetSkillLineData()
            bar[#bar + 1] = { s = slot, l = line:GetId(), i = skill:GetSkillIndex(), n = Clean(progression:GetName()),
                              k = progression:GetSkillProgressionKey() or 0 }
            if line:IsClassSkillLine() then
                local classId = line:GetClassId()
                classes[classId] = (classes[classId] or 0) + 1
            end
        elseif id ~= 0 then
            bar[#bar + 1] = { s = slot, keep = true, n = Clean(GetAbilityName(id)) }   -- scribed or unknown: left as it is
        else
            bar[#bar + 1] = { s = slot }
        end
    end
    return bar, classes
end

-- One Account Sync build as a Fury's Armory Toolset snap (before A.ToShared).
function A.SnapFromAs(b)
    local snap = { at = b.time or os.time(), partial = true, noAttr = true, mundus = {},
                   skills = {}, lines = {}, bars = {}, attr = {}, gear = {}, cp = {} }
    local seen, classes = {}, {}
    for _, cat in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        local bar, found = BarFrom(b.bars and b.bars[cat])
        for classId, n in pairs(found) do classes[classId] = (classes[classId] or 0) + n end
        for _, e in ipairs(bar) do
            if e.l and not seen[e.l .. ":" .. e.i] then
                seen[e.l .. ":" .. e.i] = true
                snap.skills[#snap.skills + 1] = { l = e.l, i = e.i, k = e.k, n = e.n }
            end
            e.k = nil
        end
        snap.bars[cat] = bar
    end
    for slot = 1, 12 do
        snap.cp[#snap.cp + 1] = { s = slot, id = (b.cp and b.cp[slot]) or 0 }
    end
    for equipSlot, link in pairs(b.gear or {}) do
        if type(link) == "string" and link ~= "" then snap.gear[#snap.gear + 1] = { e = equipSlot, u = "0", link = link } end
    end
    if b.quick and next(b.quick) then
        snap.quick = {}
        for slot, q in pairs(b.quick) do
            if q.kind == "item" then
                snap.quick[slot] = { t = ACTION_TYPE_ITEM, id = q.id, link = q.link, n = Clean(GetItemLinkName(q.link or "")) }
            elseif q.kind == "collectible" then
                snap.quick[slot] = { t = ACTION_TYPE_COLLECTIBLE, id = q.id, n = Clean(GetCollectibleName(q.id)) }
            elseif q.type then
                snap.quick[slot] = { t = q.type, id = q.id, n = "?" }
            end
        end
    end
    -- the class most of its class skills came from
    local best, most = nil, 0
    for classId, n in pairs(classes) do
        if n > most then best, most = classId, n end
    end
    return snap, best
end

-- Copies every Account Sync build in as a shared build. Ones brought over before are replaced.
-- Returns the number brought over (0 when there was nothing).
local function CopyAs()
    local builds = AsBuilds()
    if not builds then return 0 end
    local sh = A.Shared()
    for n, var in pairs(sh.vars) do
        if var.fromAs then
            sh.vars[n] = nil
            if A.Char().current == "s" .. n then A.Char().current = nil end
        end
    end
    local names = {}
    for name in pairs(builds) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local snap, classId = A.SnapFromAs(builds[name])
        local show = A.NameTaken(name) and (name .. AS_TAG) or name
        local n = NewSharedId()
        sh.vars[n] = { name = show, snap = A.ToShared(snap), at = snap.at, class = classId,
                       who = builds[name].char, fromAs = name, bag = true }
    end
    A.SV().asFrom = os.time()
    if FurysAccountSync and FurysAccountSync.RefreshWindow then FurysAccountSync.RefreshWindow() end
    A.RefreshWindow()
    A.RefreshSettings()
    return #names
end

local function AsImported(count)
    T().Confirm("Brought over from Account Sync",
        zo_strformat("<<1>> from Account Sync <<2>> now in \"Shared with all characters\", so every character on every account on this PC can load <<3>>.\n\nAccount Sync only kept the skill bars, champion bar, quickslots and gear: loading one buys and slots its bar skills, leaves your other skills and attributes as they are, and goes on any base.\n\nAccount Sync's builds section steps aside while Fury's Armory Toolset is on. Its copy is left as it was: Fury's Armory Toolset settings > Account Sync builds > Import from Account Sync runs this again.",
            count == 1 and "1 build" or (count .. " builds"), count == 1 and "is" or "are", count == 1 and "it" or "them"),
        "Got it", function() end, nil, "info")
end

-- The first time Fury's Armory Toolset is on with Account Sync builds found: by itself. Returns true when
-- it showed its pop-up.
function A.AutoImportAs()
    if A.SV().asFrom or not A.IsOn() or not AsBuilds() then return false end
    local count = CopyAs()
    if count > 0 then AsImported(count) return true end
    return false
end

-- The settings button: asks first, since it replaces the builds brought over before.
function A.ImportAs()
    if not AsBuilds() then
        T().Confirm("Import from Account Sync", "Nothing to bring over: Account Sync has no saved builds, or it isn't turned on in your AddOns list at this login.", "Got it", function() end, nil, "info")
        return
    end
    T().Confirm("Import from Account Sync", "Bring Account Sync's builds over again? Builds brought over before are replaced, with any changes you made to them here. Account Sync's copy is not changed.", "Import", function()
        local count = CopyAs()
        if count > 0 then AsImported(count) end
    end)
end

function A.AsImportedText()
    local at = A.SV().asFrom
    if not at then return "Not brought over from Account Sync yet." end
    return "Brought over from Account Sync on " .. T().Date(at) .. "."
end
