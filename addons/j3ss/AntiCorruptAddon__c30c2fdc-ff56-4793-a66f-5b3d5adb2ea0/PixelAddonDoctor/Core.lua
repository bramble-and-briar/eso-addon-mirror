-- Pixel Addon Doctor: shared helpers, the add-on list, and the diagnosis.
local PAD = { name = "PixelAddonDoctor", version = "1.2.0" }
PixelAddonDoctor = PAD

PAD.defaults = {
    session = 0,
    errors = {},          -- remembered between reloads so a crash is not lost
    badge = { x = 40, y = 220 },
    showBadge = true,
    popup = "on",         -- the game's error popup: "on", "auto" (closes itself) or "off"
    showAll = false,
    scanSeconds = 15,
}

-- What counts as a problem. Times are milliseconds of one frame (60 FPS = 16.7 ms per frame).
PAD.limits = {
    heavyMs = 1.5,        -- average per frame
    watchMs = 0.5,
    freezeMs = 50,        -- one single hitch
    stutterMs = 16.7,
    bigSaveMB = 10,
    freezeFrameMs = 250,  -- whole-game freeze, for the freeze counter
}

function PAD.Clean(text)
    text = tostring(text or "")
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|t.-|t", ""):gsub("|", "")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

function PAD.Say(text)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage("|c6DFFB0[Addon Doctor]|r " .. text)
    end
end

-- Refresh whatever is on screen (UI.lua replaces this).
function PAD.Changed() end

---------------------------------------------------------------------------
-- The add-on list
---------------------------------------------------------------------------
PAD.addons = {}       -- folder name -> info
local rootToName = {} -- "user:/addons/foo" -> folder name

local function NormalizePath(path)
    path = path:lower():gsub("\\", "/"):gsub("/+$", "")
    return path
end

function PAD.ReadAddons()
    local manager = GetAddOnManager()
    PAD.manager = manager
    for i = 1, manager:GetNumAddOns() do
        local name, title, author, _, enabled, state, outOfDate, isLibrary = manager:GetAddOnInfo(i)
        local info = PAD.addons[name]
        if not info then
            info = { name = name }
            PAD.addons[name] = info
            -- These describe how the add-on loaded this session, so they are read once.
            info.wasEnabled = enabled
        end
        info.state = state
        info.index = i
        info.title = PAD.Clean(title)
        if info.title == "" then info.title = name end
        info.author = PAD.Clean(author)
        info.enabled = enabled
        info.outOfDate = outOfDate
        info.isLibrary = isLibrary
        info.version = manager:GetAddOnVersion(i)
        info.deps = {}
        for j = 1, manager:GetAddOnNumDependencies(i) do
            local dep, exists, active, minVersion, version = manager:GetAddOnDependencyInfo(i, j)
            info.deps[#info.deps + 1] = { name = dep, exists = exists, active = active,
                minVersion = minVersion or 0, version = version or 0 }
        end
        if manager.GetUserAddOnSavedVariablesDiskUsageMB then
            info.saveMB = manager:GetUserAddOnSavedVariablesDiskUsageMB(i) or 0
        else
            info.saveMB = 0
        end
        if manager.GetAddOnRootDirectoryPath then
            local root = manager:GetAddOnRootDirectoryPath(i)
            if root and root ~= "" then
                rootToName[NormalizePath(root)] = name
                info.folder = root:match("^user:/[Aa]dd[Oo]ns/([^/]+)/?$")  -- nil if it lives inside another add-on
            end
        end
    end
end

-- "user:/AddOns/Foo/libs/LibBar/x.lua" -> "LibBar" if LibBar is its own add-on, otherwise "Foo".
function PAD.OwnerOfFile(path)
    local top = path:match("user:/[Aa]dd[Oo]ns/([^/\n]+)/")
    if not top then return nil end
    local dir = NormalizePath(path:match("(user:/.*)/") or path)
    while dir and dir:find("/", 7, true) do
        if rootToName[dir] then return rootToName[dir] end
        dir = dir:match("^(.*)/[^/]*$")
    end
    return top
end

function PAD.TitleOf(name)
    local info = PAD.addons[name]
    return info and info.title or name
end

function PAD.IsLibrary(name)
    local info = PAD.addons[name]
    return info and info.isLibrary or false
end

-- Switched-on add-ons that stop working if this one is turned off.
function PAD.NeededBy(name)
    local list = {}
    for _, info in pairs(PAD.addons) do
        if info.enabled then
            for _, dep in ipairs(info.deps) do
                if dep.name == name then list[#list + 1] = info.title end
            end
        end
    end
    table.sort(list)
    return list
end

function PAD.Toggle(name)
    local info = PAD.addons[name]
    if not info or not info.index or name == PAD.name then return end
    PAD.manager:SetAddOnEnabled(info.index, not info.enabled)
    PAD.ReadAddons()
    PAD.needsReload = true
    PAD.Changed()
end

---------------------------------------------------------------------------
-- Deleting. The game does not let any add-on remove files, so this switches the add-on
-- off and puts it on a list. "Delete Marked Addons.bat" reads that list on PC.
---------------------------------------------------------------------------
function PAD.LoadDeleteList()
    PixelAddonDoctorDelete = PixelAddonDoctorDelete or {}
    local still = {}
    for _, folder in ipairs(PixelAddonDoctorDelete) do
        for _, info in pairs(PAD.addons) do
            if info.folder == folder then still[#still + 1] = folder break end
        end
    end
    PixelAddonDoctorDelete = still   -- forgets the ones that are gone now
end

function PAD.IsMarked(name)
    local info = PAD.addons[name]
    if not info or not info.folder then return false end
    for i, folder in ipairs(PixelAddonDoctorDelete or {}) do
        if folder == info.folder then return i end
    end
    return false
end

function PAD.ToggleDelete(name)
    local info = PAD.addons[name]
    if not info or not info.folder or name == PAD.name then return end
    local at = PAD.IsMarked(name)
    if at then
        table.remove(PixelAddonDoctorDelete, at)
    else
        table.insert(PixelAddonDoctorDelete, info.folder)
    end
    -- Marked means off; undoing turns it back on.
    if info.enabled ~= (at and true or false) then PAD.Toggle(name) end
    PAD.Changed()
end

---------------------------------------------------------------------------
-- The diagnosis
---------------------------------------------------------------------------
local function FindLoadProblems(info)
    local out = {}
    if not info.wasEnabled or not PAD.manager:AreAddOnsEnabled() then return out end
    for _, dep in ipairs(info.deps) do
        if not dep.exists then
            out[#out + 1] = "Needs " .. dep.name .. ", which is not installed."
        elseif dep.version < dep.minVersion then
            out[#out + 1] = "Needs a newer " .. dep.name .. " (update it)."
        elseif not dep.active then
            out[#out + 1] = "Needs " .. dep.name .. ", which is turned off or did not load."
        end
    end
    if #out == 0 then
        if info.state == ADDON_STATE_ERROR_STATE_UNABLE_TO_LOAD then
            out[1] = "The game could not load it. Reinstall it."
        elseif info.state == ADDON_STATE_VERSION_MISMATCH and not PAD.manager:GetLoadOutOfDateAddOns() then
            out[1] = "Skipped because it is out of date. Update it."
        end
    end
    return out
end

-- Called once everything has loaded. Kept fixed after that, so turning things
-- on or off in the window does not look like a loading problem.
function PAD.SnapshotLoad()
    PAD.ReadAddons()
    for _, info in pairs(PAD.addons) do info.loadProblems = FindLoadProblems(info) end
end

local function Plural(n, word)
    return n .. " " .. word .. (n == 1 and "" or "s")
end
PAD.Plural = Plural

-- Builds one patient per add-on, worst first.
function PAD.Diagnose()
    local L = PAD.limits
    local byName, list = {}, {}

    local function Patient(name)
        local p = byName[name]
        if not p then
            p = { name = name, title = PAD.TitleOf(name), info = PAD.addons[name],
                score = 0, errors = 0, tags = {}, notes = {}, fixes = {}, errorList = {} }
            byName[name] = p
            list[#list + 1] = p
        end
        return p
    end
    local function Tag(p, text, color, points, short)
        p.tags[#p.tags + 1] = { text = text, color = color, points = points, short = short or text }
        p.score = p.score + points
    end

    for name, info in pairs(PAD.addons) do
        if info.wasEnabled or info.enabled or PAD.IsMarked(name) then Patient(name) end
    end

    -- Errors
    for _, e in ipairs(PAD.sv.errors) do
        local p = Patient(e.owner)
        p.errorList[#p.errorList + 1] = e
        if e.session == PAD.sv.session then
            p.errors = p.errors + e.count
            p[e.kind] = true
        else
            p.oldErrors = (p.oldErrors or 0) + e.count
        end
    end

    local scan = PAD.scan
    for _, p in ipairs(list) do
        table.sort(p.errorList, function(a, b)
            if a.session ~= b.session then return a.session > b.session end
            return a.count > b.count
        end)
        local info = p.info
        local isGame = p.name == PAD.GAME

        if p.errors > 0 then
            Tag(p, "ERRORS x" .. p.errors, "red", 40 + math.min(40, 8 * math.log(p.errors) / math.log(2)))
            local e = p.errorList[1]
            p.notes[#p.notes + 1] = "Threw " .. Plural(p.errors, "error") .. " since your last reload."
            p.notes[#p.notes + 1] = e.plain
            if e.via then
                p.notes[#p.notes + 1] = "It broke inside " .. PAD.TitleOf(e.via) .. " while this add-on was using it."
            end
            if e.guess then
                p.notes[#p.notes + 1] = "Best guess: the game did not name a file, only a matching window name."
            end
            if not isGame then
                p.fixes[#p.fixes + 1] = "Update it. If it still errors, turn it off or send the error below to its author."
            end
        elseif p.oldErrors then
            p.notes[#p.notes + 1] = "Had " .. Plural(p.oldErrors, "error") .. " before your last reload, none since."
        end
        if p.savefile then
            Tag(p, "CORRUPT SAVE", "red", 30)
            table.insert(p.fixes, 1, "Close ESO, then delete " .. p.name .. ".lua from the SavedVariables folder. This resets its settings.")
        end
        if p.taint then
            Tag(p, "BLOCKING GAME", "orange", 10)
            p.notes[#p.notes + 1] = "It is touching protected game buttons, which can make them stop working until you reload."
        end

        -- Lag and freezes
        local cost = scan and scan.addons[p.name]
        if cost and not isGame then
            p.cost = cost
            if cost.worst >= L.freezeMs then
                Tag(p, string.format("FREEZE %dms", cost.worst), "red", 35 + math.min(25, cost.worst / 20))
                p.notes[#p.notes + 1] = string.format("Froze the game for about %d ms in one go.", cost.worst)
            elseif cost.stutters > 0 then
                Tag(p, "STUTTER x" .. cost.stutters, "orange", 20)
                p.notes[#p.notes + 1] = string.format("Caused %s (worst %d ms).", Plural(cost.stutters, "stutter"), cost.worst)
            end
            if scan.kind == "lag" then
                if cost.avg >= L.heavyMs then
                    Tag(p, string.format("LAG %.1fms", cost.avg), "orange", 25 + math.min(40, cost.avg * 6))
                elseif cost.avg >= L.watchMs then
                    Tag(p, string.format("%.1fms", cost.avg), "yellow", 8 + cost.avg * 4)
                end
                if cost.avg >= 0.01 then
                    p.notes[#p.notes + 1] = string.format("Uses %.2f ms of every frame (%d%% of all add-on time).",
                        cost.avg, scan.totalAvg > 0 and cost.avg / scan.totalAvg * 100 or 0)
                end
            end
            if (cost.avg >= L.watchMs and scan.kind == "lag") or cost.worst >= L.stutterMs then
                local f = cost.top[1]
                if f then
                    p.notes[#p.notes + 1] = string.format("Slowest part: %s (%s).", f.name, f.where)
                end
                p.fixes[#p.fixes + 1] = "Turn off features you do not use in its settings, or turn it off and check again."
            end
        end

        -- Did not load, and oversized saves
        if info then
            local bad = info.loadProblems or {}
            if #bad > 0 then
                Tag(p, "NOT LOADED", "red", 30)
                for i = 1, math.min(3, #bad) do p.notes[#p.notes + 1] = bad[i] end
                p.fixes[#p.fixes + 1] = "Install or turn on what is missing, then reload."
            end
            if info.saveMB >= L.bigSaveMB then
                Tag(p, string.format("BIG SAVE %dMB", info.saveMB), "yellow", 10 + math.min(20, info.saveMB / 4))
                p.notes[#p.notes + 1] = string.format("Its saved data is %.1f MB, which slows loading screens and reloads.", info.saveMB)
                p.fixes[#p.fixes + 1] = "Clear old data in its settings."
            end
            if info.outOfDate then
                p.notes[#p.notes + 1] = "Marked out of date. That alone is usually harmless, but check for an update."
                p.score = p.score + 0.5
            end
            if info.enabled ~= info.wasEnabled then
                p.pending = info.enabled and "ON after reload" or "OFF after reload"
            end
            if PAD.IsMarked(p.name) then
                p.marked = true
                p.pending = "MARKED TO DELETE"
            end
        end
        table.sort(p.tags, function(a, b) return a.points > b.points end)
        if #p.notes == 0 then
            p.notes[1] = scan and "Nothing wrong found." or "No errors so far. Run Check Lag to measure it."
        end
        -- The game itself is never the "suspect" ahead of a real add-on.
        if isGame then p.score = math.min(p.score, 5) end
    end

    table.sort(list, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        local ca, cb = a.cost and a.cost.avg or 0, b.cost and b.cost.avg or 0
        if ca ~= cb then return ca > cb end
        return a.title:lower() < b.title:lower()
    end)

    PAD.patients = list
    return list
end

-- One plain sentence for the top of the window.
function PAD.Verdict(list)
    local top = list[1]
    local scan = PAD.scan
    if top and top.name ~= PAD.GAME and #top.tags > 0 and top.score >= 20 then
        return "Main suspect: " .. top.title, top.notes[1], top.tags[1].color
    end
    if scan and scan.kind == "freeze" then
        return "That freeze was not an add-on",
            string.format("The game froze for %d ms but add-ons only used %d ms of it. Likely loading, graphics or the server.",
                scan.freezeMs, scan.worstTotal), "mint"
    end
    if scan and scan.fps < 45 then
        return "Your low FPS is not mainly add-ons",
            string.format("%d FPS, and add-ons use %.1f ms of each %.1f ms frame. Look at graphics settings or crowded areas.",
                scan.fps, scan.totalAvg, scan.frameMs), "mint"
    end
    if top and top.name == PAD.GAME and top.errors > 0 then
        return "Errors, but no add-on was named", "Select the game's own entry to read the error.", "yellow"
    end
    if scan then
        return "Your add-ons look healthy",
            string.format("%d FPS. All add-ons together use %.1f ms of each frame.", scan.fps, scan.totalAvg), "mint"
    end
    return "No errors so far", "Press Check Lag to measure which add-ons slow you down.", "mint"
end
