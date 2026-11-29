IAVT = {}
local ADDON = "IAVisionTracker"
local ICON, COLW, PAD = 40, 64, 4
local SCAN_MAX, SCAN_CHUNK, SCAN_DELAY_MS = 450000, 5000, 5

local CATEGORIES = {
    { key = "offense", title = "Offensive" },
    { key = "defense", title = "Defensive" },
    { key = "utility", title = "Utility"   },
    { key = "other",   title = "Other"     },
}

local win, built, builtCount = nil, false, 0
local cells = {}      -- list of { id=, icon=, count=, name= }
local scanning = false

---------------------------------------------------------------- saved data
local function SV()
    IAVisionTrackerSV = IAVisionTrackerSV or {}
    local sv = IAVisionTrackerSV
    sv.catalog = sv.catalog or {}      -- [abilityIdString] = { name, icon, bucket, avatar }
    return sv
end

---------------------------------------------------------------- helpers
local function BucketKey(bucket)
    if bucket == ENDLESS_DUNGEON_BUFF_BUCKET_TYPE_OFFENSE then return "offense" end
    if bucket == ENDLESS_DUNGEON_BUFF_BUCKET_TYPE_DEFENSE then return "defense" end
    if bucket == ENDLESS_DUNGEON_BUFF_BUCKET_TYPE_UTILITY then return "utility" end
    return "other"
end

-- Stacks of a vision in the CURRENT run (0 = not collected)
local function GetStacks(abilityId)
    local ok, n = pcall(GetNumStacksForEndlessDungeonBuff, abilityId)
    if ok and type(n) == "number" then return n end
    return 0
end

---------------------------------------------------------------- window
local fragment
local runActive = false

local function Counter(counterType)
    local ok, n = pcall(GetEndlessDungeonCounterValue, counterType)
    if ok and type(n) == "number" then return n end
    return nil
end

local function GetThreads()
    return Counter(ENDLESS_DUNGEON_COUNTER_TYPE_WIPES_REMAINING)
end

local function Commas(n)
    if ZO_CommaDelimitNumber then return ZO_CommaDelimitNumber(n) end
    return tostring(n)
end

-- Text block shown at the top of the window
local function BuildTitle(got, all)
    local lines = {}
    local arc = Counter(ENDLESS_DUNGEON_COUNTER_TYPE_ARC)
    local cycle = Counter(ENDLESS_DUNGEON_COUNTER_TYPE_CYCLE)
    local stage = Counter(ENDLESS_DUNGEON_COUNTER_TYPE_STAGE)
    if arc and cycle and stage then
        lines[#lines + 1] = string.format("Arc %d-%d-%d", arc, cycle, stage)
    end
    local ok, score = pcall(GetEndlessDungeonScore)
    if ok and type(score) == "number" then
        lines[#lines + 1] = "Score: " .. Commas(score)
    end
    local threads = GetThreads()
    if threads then lines[#lines + 1] = "Threads: " .. threads end
    lines[#lines + 1] = string.format("Visions: %d / %d", got, all)
    return table.concat(lines, "\n")
end

function IAVT.Refresh()
    if not win or win:IsHidden() then return end
    local sv = SV()
    local showAll = (sv.mode == "all")
    local names = (sv.names == true)
    local single = (sv.layout == "single") or names
    local TOP_Y = 50
    local HEAD_H = single and 22 or 36
    local cols, gotAll, allCount = {}, 0, 0

    for _, c in ipairs(win.cats) do
        local visible, got = {}, 0
        for _, cell in ipairs(c.cells) do
            local n = GetStacks(cell.id)
            allCount = allCount + 1
            if n > 0 then got = got + 1; gotAll = gotAll + 1 end
            if showAll or n > 0 then
                visible[#visible + 1] = cell
                cell.icon:SetHidden(false)
                cell.label:SetHidden(not names)
                cell.label:SetAlpha(n > 0 and 1 or 0.5)
                if n > 0 then
                    cell.icon:SetDesaturation(0)
                    cell.icon:SetAlpha(1)
                    cell.count:SetText(n > 1 and ("x" .. n) or "")
                else
                    cell.icon:SetDesaturation(1)
                    cell.icon:SetAlpha(0.35)
                    cell.count:SetText("")
                end
            else
                cell.icon:SetHidden(true)
                cell.label:SetHidden(true)
            end
        end
        c.header:SetHidden(true)
        if #visible > 0 then
            c.visible, c.got = visible, got
            cols[#cols + 1] = c
        end
    end

    win.title:SetText(BuildTitle(gotAll, allCount))
    TOP_Y = 10 + math.max(win.title:GetTextHeight(), 20) + 8

    local iconX = 6 + (COLW - ICON) / 2
    local width = math.max(170, (single and 1 or #cols) * COLW + 12 + (names and 150 or 0))
    local height = TOP_Y

    if single then
        -- one vertical list: Offensive, then Defensive, then Utility
        local y = TOP_Y
        for _, c in ipairs(cols) do
            c.header:SetHidden(false)
            c.header:SetText(string.format("%s  %d/%d", c.title, c.got, #c.cells))
            c.header:ClearAnchors()
            c.header:SetAnchor(TOPLEFT, win, TOPLEFT, 6, y)
            y = y + HEAD_H
            for i, cell in ipairs(c.visible) do
                cell.icon:ClearAnchors()
                cell.icon:SetAnchor(TOPLEFT, win, TOPLEFT, iconX, y + (i - 1) * (ICON + PAD))
            end
            y = y + #c.visible * (ICON + PAD) + 8
        end
        height = y
    else
        -- one narrow vertical column per category, side by side
        for ci, c in ipairs(cols) do
            local x = 6 + (ci - 1) * COLW
            c.header:SetHidden(false)
            c.header:SetText(string.format("%s\n%d/%d", c.title, c.got, #c.cells))
            c.header:ClearAnchors()
            c.header:SetAnchor(TOPLEFT, win, TOPLEFT, x, TOP_Y)
            for i, cell in ipairs(c.visible) do
                cell.icon:ClearAnchors()
                cell.icon:SetAnchor(TOPLEFT, win, TOPLEFT, x + (COLW - ICON) / 2,
                    TOP_Y + HEAD_H + (i - 1) * (ICON + PAD))
            end
            height = math.max(height, TOP_Y + HEAD_H + #c.visible * (ICON + PAD))
        end
    end

    if #cols == 0 then
        win.empty:SetHidden(false)
        win.empty:ClearAnchors()
        win.empty:SetAnchor(TOPLEFT, win, TOPLEFT, 6, TOP_Y)
        height = TOP_Y + 24
    else
        win.empty:SetHidden(true)
    end

    win.hover:SetWidth(width - 12)
    win:SetWidth(width)
    win:SetHeight(height + 6 + 34)   -- 34 = footer line that shows the hovered vision's name
end

-- Show or hide the window. It lives in the HUD scenes so it stays on screen during play
-- and tucks away with menus, maps, etc.
local function SetActive(active)
    runActive = active
    if not win then return end
    local ok = pcall(function()
        if not (HUD_SCENE and HUD_UI_SCENE and ZO_SimpleSceneFragment) then error("no hud scene") end
        if not fragment then
            fragment = ZO_SimpleSceneFragment:New(win)
            fragment:RegisterCallback("StateChange", function(_, newState)
                if newState == SCENE_FRAGMENT_SHOWN then IAVT.Refresh() end
            end)
        end
        if active then
            HUD_SCENE:AddFragment(fragment)
            HUD_UI_SCENE:AddFragment(fragment)
        else
            HUD_SCENE:RemoveFragment(fragment)
            HUD_UI_SCENE:RemoveFragment(fragment)
        end
    end)
    if not ok then win:SetHidden(not active) end   -- fallback: plain show/hide
    IAVT.Refresh()
end

local function RunIsActive()
    local ok, active = pcall(function()
        return IsInstanceEndlessDungeon() and IsEndlessDungeonStarted() and not IsEndlessDungeonCompleted()
    end)
    return ok and active == true
end

-- Called when a run starts / ends / you zone in. Shows the window while a run is going,
-- hides it when the run is over (no threads left) or you leave the Archive.
function IAVT.UpdateVisibility()
    if not win or SV().auto == false then return end
    SetActive(RunIsActive())
end

local function BuildWindow()
    if built then return end
    local sv = SV()

    local groups = {}
    for _, c in ipairs(CATEGORIES) do groups[c.key] = {} end
    local total = 0
    for idStr, v in pairs(sv.catalog) do
        local g = groups[v.bucket] or groups.other
        g[#g + 1] = { id = tonumber(idStr), name = v.name, icon = v.icon }
        total = total + 1
    end
    if total == 0 then return end
    built, builtCount = true, total

    win = WINDOW_MANAGER:CreateTopLevelWindow("IAVT_Window")
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    win:SetWidth(130)
    if sv.pos then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.pos.x, sv.pos.y)
    else
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 40, 200)
    end
    win:SetHandler("OnMoveStop", function()
        sv.pos = { x = win:GetLeft(), y = win:GetTop() }
    end)

    local bg = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0, 0, 0, 0.65)
    bg:SetEdgeColor(1, 1, 1, 0.3)
    bg:SetEdgeTexture("", 1, 1, 1)

    win.title = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.title:SetFont("ZoFontGameBold")
    win.title:SetAnchor(TOPLEFT, win, TOPLEFT, 6, 6)

    win.hover = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.hover:SetFont("ZoFontGameSmall")
    win.hover:SetDimensions(120, 32)
    win.hover:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    win.hover:SetMouseEnabled(false)
    win.hover:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 6, -4)

    win.empty = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.empty:SetFont("ZoFontGame")
    win.empty:SetText("No visions yet")
    win.empty:SetHidden(true)

    win.cats = {}
    for _, c in ipairs(CATEGORIES) do
        local list = groups[c.key]
        if #list > 0 then
            table.sort(list, function(a, b) return a.name < b.name end)
            local header = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
            header:SetFont("ZoFontGameSmall")
            local entry = { key = c.key, title = c.title, header = header, cells = {} }
            for _, v in ipairs(list) do
                local icon = WINDOW_MANAGER:CreateControl(nil, win, CT_TEXTURE)
                icon:SetDimensions(ICON, ICON)
                icon:SetTexture(v.icon)

                -- optional always-visible name beside the icon (/ianames)
                local label = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
                label:SetFont("ZoFontGameSmall")
                label:SetDimensions(150, ICON)
                label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
                label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
                label:SetMouseEnabled(false)
                label:SetText(v.name)
                label:SetAnchor(LEFT, icon, RIGHT, 6, 0)
                label:SetHidden(true)

                local count = WINDOW_MANAGER:CreateControl(nil, icon, CT_LABEL)
                count:SetMouseEnabled(false)
                count:SetFont("ZoFontGameBold")
                count:SetAnchor(BOTTOMRIGHT, icon, BOTTOMRIGHT, 0, 0)

                entry.cells[#entry.cells + 1] = { id = v.id, icon = icon, count = count, label = label,
                                                 name = v.name, catTitle = c.title }
            end
            win.cats[#win.cats + 1] = entry
        end
    end
end

---------------------------------------------------------------- hover (cursor mode)
-- Press "." (UI/cursor mode) and move the mouse over an icon. Instead of relying on
-- per-control mouse events, we check the cursor position against each icon's box.
local hovered

local function ClearHover()
    hovered = nil
    if win and win.hover then win.hover:SetText("") end
    pcall(function()
        if ZO_Tooltips_HideTextTooltip then ZO_Tooltips_HideTextTooltip() else ClearTooltip(InformationTooltip) end
    end)
end

local function ShowHover(cell)
    hovered = cell
    local n = GetStacks(cell.id)
    win.hover:SetText(string.format("%s (%s) x%d", cell.name, cell.catTitle, n))
    local text = string.format("%s\n%s  |  Stacks: %d", cell.name, cell.catTitle, n)
    pcall(function()
        if ZO_Tooltips_ShowTextTooltip then
            ZO_Tooltips_ShowTextTooltip(cell.icon, TOP, text)
        else
            InitializeTooltip(InformationTooltip, cell.icon, BOTTOM, 0, -5)
            SetTooltipText(InformationTooltip, text)
        end
    end)
    if SV().debug then d("[IAVisionTracker] hover: " .. tostring(cell.name)) end
end

local function PollHover()
    if not win or win:IsHidden() then
        if hovered then ClearHover() end
        return
    end
    local inCursorMode = true
    pcall(function() inCursorMode = SCENE_MANAGER:IsShowing("hudui") end)
    local found
    if inCursorMode then
        local mx, my = GetUIMousePosition()
        for _, c in ipairs(win.cats) do
            for _, cell in ipairs(c.cells) do
                local ic = cell.icon
                if not ic:IsHidden() then
                    if mx >= ic:GetLeft() and mx <= ic:GetRight() and my >= ic:GetTop() and my <= ic:GetBottom() then
                        found = cell
                        break
                    end
                end
            end
            if found then break end
        end
    end
    if found ~= hovered then
        if found then ShowHover(found) else ClearHover() end
    end
end

---------------------------------------------------------------- catalog scan
-- The game has no "list all visions" function, so we ask it about every ability id
-- and keep the ones it classifies as visions. Runs in small chunks, saved afterwards.
function IAVT.StartScan()
    if scanning then d("[IAVisionTracker] Scan already running.") return end
    scanning = true
    local sv = SV()
    local found, nextId = {}, 1
    d("[IAVisionTracker] Scanning ability list for visions (about 10-20 seconds)...")

    local function step()
        local last = math.min(nextId + SCAN_CHUNK - 1, SCAN_MAX)
        for id = nextId, last do
            local ok, buffType, isAvatar = pcall(GetAbilityEndlessDungeonBuffType, id)
            if ok and buffType == ENDLESS_DUNGEON_BUFF_TYPE_VISION then
                local ok2, bucket = pcall(GetAbilityEndlessDungeonBuffBucketType, id)
                found[tostring(id)] = {
                    name   = GetAbilityName(id),
                    icon   = GetAbilityIcon(id),
                    bucket = BucketKey(ok2 and bucket or nil),
                    avatar = isAvatar and true or false,
                }
            end
        end
        nextId = last + 1
        if nextId <= SCAN_MAX then
            zo_callLater(step, SCAN_DELAY_MS)
        else
            scanning = false
            local n = 0
            for _ in pairs(found) do n = n + 1 end
            if n == 0 then
                d("[IAVisionTracker] Scan finished but found no visions. Tell the addon author.")
                return
            end
            sv.catalog = found
            d(string.format("[IAVisionTracker] Scan done: %d visions found.", n))
            if not built then
                BuildWindow()
                IAVT.UpdateVisibility()
                d("[IAVisionTracker] Done. The window shows automatically during a run (or type /iavt).")
            elseif n ~= builtCount then
                d("[IAVisionTracker] Vision list changed. Type /reloadui to update the window.")
            end
        end
    end
    step()
end

---------------------------------------------------------------- commands
SLASH_COMMANDS["/iavt"] = function()
    if not win then
        d("[IAVisionTracker] No vision list yet. Type /iascan first.")
        return
    end
    SetActive(not runActive)
end

-- /iamode collected | all : compact view (only visions you hold) or full view (with missing ones)
SLASH_COMMANDS["/iamode"] = function(arg)
    local sv = SV()
    if arg == "all" or arg == "collected" then
        sv.mode = arg
    else
        sv.mode = (sv.mode == "all") and "collected" or "all"
    end
    d("[IAVisionTracker] View mode: " .. sv.mode)
    IAVT.Refresh()
end

-- /iaauto on | off : automatically show the window during a run
SLASH_COMMANDS["/iaauto"] = function(arg)
    local sv = SV()
    if arg == "on" then sv.auto = true
    elseif arg == "off" then sv.auto = false
    else sv.auto = not (sv.auto ~= false) end
    d("[IAVisionTracker] Auto show during runs: " .. ((sv.auto ~= false) and "ON" or "OFF"))
end

-- /ialayout columns | single : three narrow columns side by side, or one long vertical list
SLASH_COMMANDS["/ialayout"] = function(arg)
    local sv = SV()
    if arg == "columns" or arg == "single" then
        sv.layout = arg
    else
        sv.layout = (sv.layout == "single") and "columns" or "single"
    end
    d("[IAVisionTracker] Layout: " .. sv.layout)
    IAVT.Refresh()
end

-- /ianames on|off : always show each vision's name beside its icon (uses the single-list layout)
SLASH_COMMANDS["/ianames"] = function(arg)
    local sv = SV()
    if arg == "on" then sv.names = true
    elseif arg == "off" then sv.names = false
    else sv.names = not sv.names end
    d("[IAVisionTracker] Names beside icons: " .. (sv.names and "ON" or "OFF"))
    IAVT.Refresh()
end

-- /iadebug : prints a chat line whenever you hover an icon (to check hovering works)
SLASH_COMMANDS["/iadebug"] = function()
    local sv = SV()
    sv.debug = not sv.debug
    d("[IAVisionTracker] Debug: " .. (sv.debug and "ON" or "OFF"))
end

SLASH_COMMANDS["/iascan"] = IAVT.StartScan

SLASH_COMMANDS["/iaclear"] = function()
    SV().catalog = {}
    d("[IAVisionTracker] Vision list cleared. Type /reloadui, then /iascan.")
end

-- Prints what the addon currently knows, for troubleshooting
SLASH_COMMANDS["/iastatus"] = function()
    local sv = SV()
    local total, active = 0, 0
    for idStr, v in pairs(sv.catalog) do
        total = total + 1
        local n = GetStacks(tonumber(idStr))
        if n > 0 then
            active = active + 1
            d(string.format("%s | id=%s | stacks=%d | %s", v.name, idStr, n, v.bucket))
        end
    end
    d(string.format("[IAVisionTracker] %d visions in list, %d collected in this run.", total, active))
end

---------------------------------------------------------------- events
local function OnStackEvent(...)
    local sv = SV()
    -- keep a few raw events to confirm the argument order
    sv.rawEvents = sv.rawEvents or {}
    if #sv.rawEvents < 10 then
        local parts = {}
        for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
        sv.rawEvents[#sv.rawEvents + 1] = table.concat(parts, ", ")
    end
    IAVT.Refresh()
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    SV()
    BuildWindow()
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_BUFF_STACK_COUNT_UPDATED, OnStackEvent)
    local function Later() zo_callLater(IAVT.UpdateVisibility, 500) end
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_STARTED, Later)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_INITIALIZED, Later)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_COMPLETED, Later)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_COUNTER_VALUE_CHANGED, IAVT.Refresh)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_SCORE_UPDATED, IAVT.Refresh)
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Hover", 50, PollHover)

    local announced = false
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, function()
        if not announced then
            announced = true
            d("[IAVisionTracker] v0.9 loaded. Commands: /iavt  /iamode  /ialayout  /ianames  /iaauto  /iascan  /iastatus  /iaclear")
            if next(SV().catalog) == nil then IAVT.StartScan() end
        end
        zo_callLater(IAVT.UpdateVisibility, 500)
    end)
end)
