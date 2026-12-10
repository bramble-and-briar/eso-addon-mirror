-- Explicit button-driven routing only. No enemy, room or target detection.
WWDpadRouting = {}
local R = WWDpadRouting
local config, say
local cursors, diverted = {}, {}
local inFlight = {}

local function Trim(name)
    return type(name) == "string" and name:match("^%s*(.-)%s*$") or ""
end

local function Normalize(name)
    name = Trim(name)
    if zo_strformat then name = zo_strformat("<<1>>", name) end
    return (zo_strlower or string.lower)(name)
end

local function SelectedContext()
    local ww = WizardsWardrobe
    local zone, pageId = ww.selection.zone, ww.selection.pageId
    local character = ww.storage and ww.storage.selectedCharacterId or ww.currentCharacterId or "player"
    local key = tostring(character) .. ":" .. zone.tag .. ":" .. tostring(pageId)
    return key, zone, pageId
end

local function Context()
    local ww = WizardsWardrobe
    local key, zone, pageId = SelectedContext()
    if not diverted[key] and not inFlight[key] then cursors[key] = ww.currentIndex end
    if cursors[key] == nil then cursors[key] = ww.currentIndex end
    local page = ww.setups and ww.setups[zone.tag] and ww.setups[zone.tag][pageId]
    return key, zone, pageId, page, cursors[key]
end

local function Indices(page)
    local indices = {}
    for index, setup in pairs(page) do
        if type(index) == "number" and index > 0 and type(setup) == "table" then
            local populated = type(setup.code)=="string" and setup.code~=""
            for _,field in ipairs({"gear","cp","food"}) do
                if type(setup[field])=="table" and next(setup[field]) then populated=true end
            end
            for _,bar in pairs(setup.skills or {}) do
                if type(bar)=="table" and next(bar) then populated=true end
            end
            if populated then indices[#indices + 1] = index end
        end
    end
    table.sort(indices)
    return indices
end

local function MakePlan(key, zone, pageId, page, index, direct)
    return {zone = zone, pageId = pageId, index = index, context = key, direct = direct, setupRef = page[index]}
end

function R.Plan(direct, quiet)
    local function Report(message) if not quiet then say(message) end end
    local key, zone, pageId, page, currentIndex = Context()
    if type(page) ~= "table" or not next(page) then
        Report("Keine Setups auf der ausgewaehlten WW-Seite.")
        return
    end
    if direct then
        local target = Normalize(config.targetSetupName)
        if target == "" then
            Report("Fuer Hotkey 2 zuerst einen Setupnamen eintragen, z.B. Miniboss.")
            return
        end
        local match
        for _,index in ipairs(Indices(page)) do
            local setup=page[index]
            if Normalize(setup.name) == target then
                if match then
                    Report("Setupname ist mehrfach vorhanden. Bitte einen eindeutigen Namen verwenden.")
                    return
                end
                match = index
            end
        end
        if not match then
            Report("Setup nicht auf dieser WW-Seite gefunden: " .. config.targetSetupName)
            return
        end
        return MakePlan(key, zone, pageId, page, match, true)
    end
    local indices = Indices(page)
    if #indices == 0 then say("Keine Setups auf der ausgewaehlten WW-Seite."); return end
    local index = indices[1]
    for _, candidate in ipairs(indices) do
        if candidate > currentIndex then index = candidate; break end
    end
    local plan = MakePlan(key, zone, pageId, page, index, false)
    plan.adjacent = not diverted[key]
    return plan
end

function R.IsCurrent(plan)
    -- Verification must not overwrite the saved normal index while a direct
    -- jump has finished in WW but has not yet been committed by this add-on.
    local ww = WizardsWardrobe
    if not plan or not ww or not ww.selection or not ww.selection.zone or not ww.selection.pageId then return false end
    local key, zone, pageId = SelectedContext()
    local page = ww.setups and ww.setups[zone.tag] and ww.setups[zone.tag][pageId]
    return plan and key == plan.context and page and page[plan.index] == plan.setupRef
end

function R.PlanForBoss(name)
    local key, zone, pageId, page = Context()
    if type(page) ~= "table" then return end
    local target = Normalize(name)
    if target == "" then return end
    -- Explicit WW conditions take precedence over setup labels.
    for pass = 1, 2 do
        local match
        for _, index in ipairs(Indices(page)) do
            local setup = page[index]
            local value = pass == 1 and setup.condition and setup.condition.boss or (pass == 2 and setup.name)
            if type(value) == "string" and Normalize(value) == target then
                if match then return end -- ambiguous: do not guess
                match = index
            end
        end
        if match then return MakePlan(key, zone, pageId, page, match, true) end
    end
end

function R.Begin(plan)
    -- Freeze the normal cursor before WW changes its index. Detection may
    -- inspect this context while the direct jump is still being processed.
    if not diverted[plan.context] and not inFlight[plan.context] then
        cursors[plan.context] = WizardsWardrobe.currentIndex
    end
    inFlight[plan.context] = true
end

function R.Abort(plan)
    if plan then inFlight[plan.context] = nil end
end

function R.Commit(plan)
    if not plan then return end
    R.Abort(plan)
    if plan.direct then
        diverted[plan.context] = true
    else
        cursors[plan.context] = plan.adjacent and WizardsWardrobe.currentIndex or plan.index
        diverted[plan.context] = nil
    end
end

function R.GetTargetName() return config.targetSetupName end
function R.SetTargetName(name) config.targetSetupName = Trim(name) end

function R.UseLoadedName()
    local ww = WizardsWardrobe
    if not ww or not ww.selection or not ww.selection.zone or not ww.selection.pageId then
        say("Zuerst das gewuenschte Setup in WW laden.")
        return
    end
    local page = ww.setups and ww.setups[ww.selection.zone.tag]
        and ww.setups[ww.selection.zone.tag][ww.selection.pageId]
    local setup = page and page[ww.currentIndex]
    if not setup or Trim(setup.name) == "" then
        say("Zuerst das gewuenschte Setup in WW laden.")
        return
    end
    R.SetTargetName(setup.name)
    say("Ziel fuer Hotkey 2: " .. config.targetSetupName)
end

function R.Initialize(settings, output)
    config, say = settings, output
    config.targetSetupName = Trim(config.targetSetupName)
end
