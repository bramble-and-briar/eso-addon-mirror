local IAVT = {}
local ADDON = "IAVisionTracker"
local ICON, COLW, PAD = 40, 64, 4
local VICON, MAX_VERSES = 30, 3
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
local leftDown = false                  -- left mouse button state, from the window's mouse events
local trackedVerses = {}                -- verses seen via the game's buff-change callback

---------------------------------------------------------------- saved data
local function SV()
    IAVisionTrackerSV = IAVisionTrackerSV or {}
    local root = IAVisionTrackerSV
    local world = GetWorldName()            -- NA / EU megaserver: keep their settings apart
    if not root[world] then
        root[world] = {}
        -- carry over what older versions saved at the top level
        for _, key in ipairs({ "catalog", "pos", "scale", "mode", "layout", "names", "auto" }) do
            if root[key] ~= nil then
                root[world][key] = root[key]
                root[key] = nil
            end
        end
        root.partner, root.rawEvents, root.rawCallbacks, root.debug = nil, nil, nil, nil
    end
    local sv = root[world]
    sv.catalog = sv.catalog or {}           -- [abilityIdString] = { name, icon, bucket, avatar }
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
    return GetNumStacksForEndlessDungeonBuff(abilityId) or 0
end

---------------------------------------------------------------- window
local fragment
local runActive = false

local function Counter(counterType)
    return GetEndlessDungeonCounterValue(counterType)
end

local function GetThreads()
    return Counter(ENDLESS_DUNGEON_COUNTER_TYPE_WIPES_REMAINING)
end

local function Commas(n)
    return ZO_CommaDelimitNumber(n)
end

-- Verse(s) currently active. Several sources are combined, because the game does not document
-- which one is filled in for every situation (fresh pickup vs. after /reloadui). Sources 1 and 3
-- are undocumented calls, so they stay wrapped in pcall; 2 and 4 use documented behaviour.
local function GetActiveVerses()
    local set, list = {}, {}
    local function add(id)
        if type(id) == "number" and id > 0 and not set[id] then
            set[id] = true
            list[#list + 1] = id
        end
    end
    -- 1) the dedicated API
    pcall(function()
        local n = GetNumEndlessDungeonActiveVerses()
        for i = 1, n do add((GetEndlessDungeonActiveVerseAbility(i))) end
        if n > 0 and #list == 0 then
            for i = 0, n - 1 do add((GetEndlessDungeonActiveVerseAbility(i))) end
        end
    end)
    -- 2) verses appear as buffs on the player, and the game can say which abilities are verses
    for i = 1, GetNumBuffs("player") do
        local _, _, _, _, _, _, _, _, _, _, id = GetUnitBuffInfo("player", i)
        if id and GetAbilityEndlessDungeonBuffType(id) == ENDLESS_DUNGEON_BUFF_TYPE_VERSE then add(id) end
    end
    -- 3) the Endless Dungeon manager's table of buff stacks
    pcall(function()
        local t = ENDLESS_DUNGEON_MANAGER:GetAbilityStackCountTable()
        for id, n in pairs(t) do
            if type(n) == "number" and n > 0 and GetAbilityEndlessDungeonBuffType(id) == ENDLESS_DUNGEON_BUFF_TYPE_VERSE then
                add(id)
            end
        end
    end)
    -- 4) what we saw happen live
    for id, n in pairs(trackedVerses) do
        if n > 0 then add(id) end
    end
    return list
end

-- Text block shown at the top of the window
local function BuildTitle(got, all)
    local lines = { "Time: " .. IAVT.TimeText() }
    local arc = Counter(ENDLESS_DUNGEON_COUNTER_TYPE_ARC)
    local cycle = Counter(ENDLESS_DUNGEON_COUNTER_TYPE_CYCLE)
    local stage = Counter(ENDLESS_DUNGEON_COUNTER_TYPE_STAGE)
    if arc and cycle and stage then
        lines[#lines + 1] = string.format("Arc %d-%d-%d", arc, cycle, stage)
    end
    local score = GetEndlessDungeonScore()
    if type(score) == "number" then
        lines[#lines + 1] = "Score: " .. Commas(score)
    end
    local threads = GetThreads()
    if threads then lines[#lines + 1] = "Threads: " .. threads end
    lines[#lines + 1] = string.format("Visions: %d / %d", got, all)
    return table.concat(lines, "\n")
end

---------------------------------------------------------------- run timer
local function FormatTime(ms)
    local total = math.floor(ms / 1000)
    local h = math.floor(total / 3600)
    local m = math.floor((total % 3600) / 60)
    local sec = total % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, sec) end
    return string.format("%d:%02d", m, sec)
end

-- Elapsed run time in ms, taken only from the game's own run clock (survives /reloadui and relogging).
local function RunElapsedMs()
    if IsEndlessDungeonCompleted() then
        local final = GetEndlessDungeonFinalRunTimeMilliseconds()
        if final and final > 0 then return final end
    end

    local startMs = GetEndlessDungeonStartTimeMilliseconds()
    if startMs and startMs > 0 then
        -- the game does not say which clock this uses, so take whichever gives a believable time
        local candidates = { GetGameTimeMilliseconds() - startMs, GetTimeStamp() * 1000 - startMs }
        for _, e in ipairs(candidates) do
            if e >= 0 and e < 24 * 3600 * 1000 then return e end
        end
    end
    return nil
end

function IAVT.SetScale(v)
    v = math.max(0.5, math.min(2.0, v))
    SV().scale = v
    if win then win:SetScale(v) end
end

-- Put the window's top-left corner at (x, y), correcting for any scale-related offset error.
function IAVT.PlaceWindow(x, y)
    if not win then return end
    local ox, oy = x, y
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ox, oy)
    for i = 1, 3 do
        zo_callLater(function()
            local dx, dy = x - win:GetLeft(), y - win:GetTop()
            if math.abs(dx) > 0.5 or math.abs(dy) > 0.5 then
                ox, oy = ox + dx, oy + dy
                win:ClearAnchors()
                win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ox, oy)
            end
        end, i * 50)
    end
end

function IAVT.UpdateTimer()
    if not win or win:IsHidden() or not win.title then return end
    win.title:SetText(BuildTitle(IAVT.lastGot or 0, IAVT.lastAll or 0))
end

---------------------------------------------------------------- timer text
function IAVT.TimeText()
    local ms = RunElapsedMs()
    return ms and FormatTime(ms) or "--:--"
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

    IAVT.lastGot, IAVT.lastAll = gotAll, allCount
    win.title:SetText(BuildTitle(gotAll, allCount))
    local vy = 10 + math.max(win.title:GetTextHeight(), 20) + 6

    -- chosen verse(s) under the title
    local verses = GetActiveVerses()
    win.verseHeader:SetText(#verses > 0 and "Verse:" or "Verse: none")
    win.verseHeader:ClearAnchors()
    win.verseHeader:SetAnchor(TOPLEFT, win, TOPLEFT, 6, vy)
    vy = vy + 20
    for i, row in ipairs(win.verses) do
        local id = verses[i]
        if id then
            row.icon:SetTexture(GetAbilityIcon(id))
            row.icon:SetHidden(false)
            row.icon:ClearAnchors()
            row.icon:SetAnchor(TOPLEFT, win, TOPLEFT, 6, vy)
            row.label:SetText(GetAbilityName(id))
            row.label:SetHidden(false)
            vy = vy + VICON + 4
        else
            row.icon:SetHidden(true)
            row.label:SetHidden(true)
        end
    end
    TOP_Y = vy + 6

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

    win.hover:SetWidth(width - 44)
    for _, row in ipairs(win.verses) do row.label:SetWidth(width - 12 - VICON - 6) end
    win:SetWidth(width)
    win:SetHeight(height + 6 + 34)   -- 34 = footer line that shows the hovered vision's name
    IAVT.UpdateTimer()
end

-- Show or hide the window. It lives in the HUD scenes so it stays on screen during play
-- and tucks away with menus, maps, etc.
local function SetActive(active)
    runActive = active
    if not win then return end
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
    IAVT.Refresh()
end

local function RunIsActive()
    return IsInstanceEndlessDungeon() and IsEndlessDungeonStarted() and not IsEndlessDungeonCompleted()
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
    win:SetMovable(false)   -- moving and resizing are done by PollResize below (the engine's own move grabbed the corners too)
    win:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then leftDown = true end
    end)
    win:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then leftDown = false end
    end)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    win:SetWidth(130)
    if sv.pos then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.pos.x, sv.pos.y)
    else
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 40, 200)
    end
    win:SetScale(sv.scale or 1)
    -- Ctrl + mouse wheel over the window (cursor mode) resizes it
    win:SetHandler("OnMouseWheel", function(_, delta)
        if IsControlKeyDown() then IAVT.SetScale((SV().scale or 1) + delta * 0.05) end
    end)
    win:SetHandler("OnMoveStop", function()
        sv.pos = { x = win:GetLeft(), y = win:GetTop() }
    end)

    if sv.pos then IAVT.PlaceWindow(sv.pos.x, sv.pos.y) end

    local bg = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0, 0, 0, 0.65)
    bg:SetEdgeColor(1, 1, 1, 0.3)
    bg:SetEdgeTexture("", 1, 1, 1)

    win.title = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.title:SetFont("ZoFontGameBold")
    win.title:SetAnchor(TOPLEFT, win, TOPLEFT, 6, 6)

    -- resize grips (bottom-left and bottom-right corners); drag them in cursor mode
    win.grips = {}
    for _, side in ipairs({ "left", "right" }) do
        local g = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
        g:SetDimensions(16, 16)
        g:SetCenterColor(1, 1, 1, 0.45)
        g:SetEdgeColor(1, 1, 1, 0.9)
        g:SetEdgeTexture("", 1, 1, 1)
        g:SetMouseEnabled(false)
        g:SetAnchor(side == "left" and BOTTOMLEFT or BOTTOMRIGHT, win, side == "left" and BOTTOMLEFT or BOTTOMRIGHT, 0, 0)
        win.grips[side] = g
    end

    win.verseHeader = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.verseHeader:SetFont("ZoFontGameBold")
    win.verseHeader:SetMouseEnabled(false)
    win.verses = {}
    for i = 1, MAX_VERSES do
        local icon = WINDOW_MANAGER:CreateControl(nil, win, CT_TEXTURE)
        icon:SetDimensions(VICON, VICON)
        icon:SetHidden(true)
        local label = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
        label:SetFont("ZoFontGameSmall")
        label:SetDimensions(120, VICON)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMouseEnabled(false)
        label:SetAnchor(LEFT, icon, RIGHT, 6, 0)
        label:SetHidden(true)
        win.verses[i] = { icon = icon, label = label }
    end

    win.hover = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.hover:SetFont("ZoFontGameSmall")
    win.hover:SetDimensions(120, 32)
    win.hover:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    win.hover:SetMouseEnabled(false)
    win.hover:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 22, -4)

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
    ZO_Tooltips_HideTextTooltip()
end

local function ShowHover(cell)
    hovered = cell
    local n = cell.stacks or GetStacks(cell.id)
    win.hover:SetText(string.format("%s (%s) x%d", cell.name, cell.catTitle, n))
    ZO_Tooltips_ShowTextTooltip(cell.icon, TOP,
        string.format("%s\n%s  |  Stacks: %d", cell.name, cell.catTitle, n))
end

local function PollHover()
    if not win or win:IsHidden() then
        if hovered then ClearHover() end
        return
    end
    local found
    if SCENE_MANAGER:IsShowing("hudui") then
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

---------------------------------------------------------------- move + resize (cursor mode)
-- Everything is done by checking the cursor against the window, like the hover code.
--   * drag anywhere on the window  -> move it
--   * drag a bottom corner square  -> resize (scale); the opposite top corner stays put
local rs, mv, prevDown   -- active resize / move state, and last tick's mouse button state

local function LeftDown()
    return leftDown
end

local function Inside(c, mx, my, pad)
    pad = pad or 0
    return mx >= c:GetLeft() - pad and mx <= c:GetRight() + pad
        and my >= c:GetTop() - pad and my <= c:GetBottom() + pad
end

function IAVT.StartResize(side)
    if rs or mv or not win then return end
    local mx, my = GetUIMousePosition()
    rs = { side = side, scale = win:GetScale(), left = win:GetLeft(), top = win:GetTop(),
           right = win:GetRight(), mx = mx, my = my }
    win:ClearAnchors()
    if side == "right" then
        rs.ox, rs.oy = rs.left, rs.top
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    else
        rs.ox, rs.oy = rs.right, rs.top
        win:SetAnchor(TOPRIGHT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    end
end

local function StartMove(mx, my)
    mv = { dx = mx - win:GetLeft(), dy = my - win:GetTop() }
    mv.ox, mv.oy = win:GetLeft(), win:GetTop()
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, mv.ox, mv.oy)
end

local function EndDrag()
    if not (rs or mv) then return end
    local sv = SV()
    sv.pos = { x = win:GetLeft(), y = win:GetTop() }
    rs, mv = nil, nil
    IAVT.PlaceWindow(sv.pos.x, sv.pos.y)   -- back to a normal top-left anchor
end

local function PollResize()
    if not win or win:IsHidden() then rs, mv, prevDown = nil, nil, false return end
    local down = LeftDown()
    local mx, my = GetUIMousePosition()
    local pressed = down and not prevDown     -- the moment the button goes down
    prevDown = down

    if not rs and not mv then
        if pressed then
            if SCENE_MANAGER:IsShowing("hudui") then
                local onGrip
                for side, g in pairs(win.grips) do
                    if Inside(g, mx, my, 2) then onGrip = side break end
                end
                if onGrip then
                    IAVT.StartResize(onGrip)
                elseif Inside(win, mx, my) then
                    StartMove(mx, my)
                end
            end
        end
        return
    end

    if not down then EndDrag() return end

    if mv then
        -- follow the cursor; correct for any scale-related offset error as we go
        mv.ox = mv.ox + ((mx - mv.dx) - win:GetLeft())
        mv.oy = mv.oy + ((my - mv.dy) - win:GetTop())
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, mv.ox, mv.oy)
        return
    end

    local sx, sy
    if rs.side == "right" then
        sx = (mx - rs.left) / math.max(rs.mx - rs.left, 8)
    else
        sx = (rs.right - mx) / math.max(rs.right - rs.mx, 8)
    end
    sy = (my - rs.top) / math.max(rs.my - rs.top, 8)
    IAVT.SetScale(rs.scale * ((sx + sy) / 2))

    if rs.side == "right" then
        rs.ox = rs.ox + (rs.left - win:GetLeft())
        rs.oy = rs.oy + (rs.top - win:GetTop())
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    else
        rs.ox = rs.ox + (rs.right - win:GetRight())
        rs.oy = rs.oy + (rs.top - win:GetTop())
        win:ClearAnchors()
        win:SetAnchor(TOPRIGHT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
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
            local buffType, isAvatar = GetAbilityEndlessDungeonBuffType(id)
            if buffType == ENDLESS_DUNGEON_BUFF_TYPE_VISION then
                local bucket = GetAbilityEndlessDungeonBuffBucketType(id)
                found[tostring(id)] = {
                    name   = GetAbilityName(id),
                    icon   = GetAbilityIcon(id),
                    bucket = BucketKey(bucket),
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

-- /iascale 0.5-2.0 : resize the whole window (you can also drag a bottom corner in cursor mode)
SLASH_COMMANDS["/iascale"] = function(arg)
    local v = tonumber(arg)
    if not v then
        d(string.format("[IAVisionTracker] Window scale is %.2f. Drag a bottom corner in cursor mode, use /iascale 0.5 to 2.0, or Ctrl+mouse wheel over the window.", SV().scale or 1))
        return
    end
    IAVT.SetScale(v)
    d(string.format("[IAVisionTracker] Window scale: %.2f", SV().scale))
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
local function HookBuffCallback()
    -- arguments: buffType, abilityId, newStacks, previousStacks
    ENDLESS_DUNGEON_MANAGER:RegisterCallback("BuffStackCountChanged", function(buffType, abilityId, stacks)
        if buffType == ENDLESS_DUNGEON_BUFF_TYPE_VERSE and type(abilityId) == "number" then
            trackedVerses[abilityId] = (type(stacks) == "number" and stacks > 0) and stacks or nil
        end
        IAVT.Refresh()
    end)
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    SV()                        -- creates this server's saved data (and migrates older saves)
    BuildWindow()
    HookBuffCallback()
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_BUFF_STACK_COUNT_UPDATED, IAVT.Refresh)
    local function Later() zo_callLater(IAVT.UpdateVisibility, 500) end
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_STARTED, function()
        trackedVerses = {}
        Later()
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_INITIALIZED, Later)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_COMPLETED, Later)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_COUNTER_VALUE_CHANGED, IAVT.Refresh)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_SCORE_UPDATED, IAVT.Refresh)
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Hover", 50, PollHover)
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Resize", 30, PollResize)
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Timer", 1000, IAVT.UpdateTimer)

    local announced = false
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, function()
        if not announced then
            announced = true
            d("[IAVisionTracker] v0.22 loaded. Commands: /iavt  /iamode  /ialayout  /ianames  /iascale  /iaauto  /iascan  /iastatus  /iaclear")
            if next(SV().catalog) == nil then IAVT.StartScan() end
        end
        zo_callLater(IAVT.UpdateVisibility, 500)
    end)
end)
