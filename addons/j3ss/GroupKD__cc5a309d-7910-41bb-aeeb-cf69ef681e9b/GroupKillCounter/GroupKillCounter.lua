-- GroupKillCounter: counts player kills from the moment you group up until the group ends.
GroupKillCounter = { name = "GroupKillCounter", version = "1.3.0" }
local GKC = GroupKillCounter
local NAME = GKC.name
local EM = EVENT_MANAGER

local SAME_KILL_MS = 8000     -- one death can be reported by several events; count it once
local RESUME_SECONDS = 900    -- relog/reload within this time keeps the score
local UNGROUP_CHECK_MS = 5000 -- ignore short "not grouped" blips while travelling
local LEAVE_SETTLE_MS = 2000  -- after leaving, let the game finish before looking for a new group

local ACCOUNT_DEFAULTS = {
    enabled = true,
    bigNumber = "group",      -- "group" or "mine"
    showTitle = true,
    showFooter = true,
    hop = true,
    chatRecap = true,
    keepSeconds = 30,
    scale = 80,               -- percent
    x = 0.5, y = 0.12,        -- 0..1 across the free screen space
    colors = {
        box          = { 0.10, 0.08, 0.15, 0.90 },
        border       = { 0.96, 0.66, 0.80, 1 },
        title        = { 0.96, 0.66, 0.80, 1 },
        final        = { 1.00, 0.84, 0.45, 1 },
        number       = { 1.00, 0.97, 0.90, 1 },
        flash        = { 0.96, 0.66, 0.80, 1 },
        smallWord    = { 0.60, 0.90, 0.78, 1 },
        smallNumber  = { 0.60, 0.90, 0.78, 1 },
        skullBone    = { 1.00, 1.00, 1.00, 1 },
        skullShade   = { 0.85, 0.85, 0.85, 1 },
        skullOutline = { 0.19, 0.20, 0.20, 1 },
        skullEyes    = { 0.19, 0.20, 0.20, 1 },
    },
}
local CHAR_DEFAULTS = { active = false, mine = 0, group = 0, lastSeen = 0 }

local sv, session
local window
local parts = {}            -- box, title, skull, number and footer; each redraws only when it changes
local style = 0             -- goes up when a setting changes, so every part redraws once
local drawQueued, needsDraw = false, true
local seenDeaths = {}
local unlocked, happy, showingFinal = false, false, false
local loading, dragging, leaving = false, false, false
local ungroupToken
local previewing, previewToken = false, 0
local hopToken, finalToken = 0, 0

---------------------------------------------------------------------------
-- Pixel art
---------------------------------------------------------------------------
local FONT = {
    ["0"]={"###","#.#","#.#","#.#","###"}, ["1"]={"##.",".#.",".#.",".#.","###"},
    ["2"]={"###","..#","###","#..","###"}, ["3"]={"###","..#",".##","..#","###"},
    ["4"]={"#.#","#.#","###","..#","..#"}, ["5"]={"###","#..","###","..#","###"},
    ["6"]={"###","#..","###","#.#","###"}, ["7"]={"###","..#","..#",".#.",".#."},
    ["8"]={"###","#.#","###","#.#","###"}, ["9"]={"###","#.#","###","..#","###"},
    A={".#.","#.#","###","#.#","#.#"}, E={"###","#..","##.","#..","###"},
    F={"###","#..","##.","#..","#.."}, G={".##","#..","#.#","#.#",".##"},
    I={"###",".#.",".#.",".#.","###"}, K={"#.#","#.#","##.","#.#","#.#"},
    L={"#..","#..","#..","#..","###"}, M={"#...#","##.##","#.#.#","#...#","#...#"},
    N={"#..#","##.#","#.##","#..#","#..#"}, O={"###","#.#","#.#","#.#","###"},
    P={"##.","#.#","##.","#..","#.."}, R={"##.","#.#","##.","#.#","#.#"},
    S={".##","#..",".#.","..#","##."}, U={"#.#","#.#","#.#","#.#","###"},
    Y={"#.#","#.#",".#.",".#.",".#."}, [" "]={"..","..","..","..",".."},
}
-- W = bone, S = shading, O = outline, E = eyes and nose
local SKULL = {
    ".......OOOOO.......",
    ".....OOWWWSSOO.....",
    "...OOWWWWWWWSSOO...",
    "..OWWWWWWWWWWWSSO..",
    "..OWWWWWWWWWWWWSO..",
    ".OWWWEEWWWWWEEWSSO.",
    ".OWWEEEEWWWEEEEWSO.",
    "OWWWEEEEWWWEEEEWSSO",
    "OWWWWEEWWWWWEEWWSSO",
    "OWWWWWWWWWWWWWWWSSO",
    "OWWWWWWWWEWWWWWWSSO",
    ".OWWWWWWEEEWWWWWSO.",
    ".OWWWWWWWWWWWWWSSO.",
    "..OWWWWWWWWWWWWSO..",
    "..OWWWWWWWWWWSSSO..",
    "...OOOWWWWWWSOOO...",
    "......OWOWOSO......",
    "......OWOWOSO......",
    "......OOOOOOO......",
}
local SKULL_SIZE = 19

local MIN_SCALE, MAX_SCALE = 50, 250

-- How many screen pixels one art pixel takes up. This can be a fraction, so any
-- percentage works; every edge is then rounded to a whole screen pixel to stay sharp.
local function ArtUnit()
    return 2 * sv.scale / 100 * GetUIGlobalScale()
end

local function Snap(artPixels, unit)
    return zo_max(1, zo_round(artPixels * unit))
end

-- Runs drawFunc only if this part looks different from last time. Positions are in screen pixels.
local function DrawPart(name, looks, x, y, drawFunc)
    local part = parts[name]
    if not part then
        part = { cells = {}, used = 0 }
        part.control = WINDOW_MANAGER:CreateControl(NAME .. name, window, CT_CONTROL)
        part.control:SetDimensions(1, 1)
        part.control:SetMouseEnabled(false)
        parts[name] = part
    end
    if part.x ~= x or part.y ~= y or part.style ~= style then
        part.x, part.y, part.style = x, y, style
        local screen = GetUIGlobalScale()
        part.control:ClearAnchors()
        part.control:SetAnchor(TOPLEFT, window, TOPLEFT, x / screen, y / screen)
    end
    looks = looks .. "/" .. style
    if part.looks == looks then return end
    part.looks = looks
    local before = part.used
    part.used = 0
    if drawFunc then drawFunc(part) end
    for i = part.used + 1, before do part.cells[i]:SetHidden(true) end
end

local function DrawRect(part, x, y, w, h, color, level)
    local index = part.used + 1
    part.used = index
    local cell = part.cells[index]
    if not cell then
        cell = WINDOW_MANAGER:CreateControl(part.control:GetName() .. index, part.control, CT_BACKDROP)
        cell:SetEdgeTexture("", 1, 1, 1)
        cell:SetEdgeColor(0, 0, 0, 0)
        cell:SetInsets(0, 0, 0, 0)
        cell:SetMouseEnabled(false)
        cell:SetDrawLevel(level or 1)
        part.cells[index] = cell
    end
    local screen = GetUIGlobalScale()
    cell:ClearAnchors()
    cell:SetAnchor(TOPLEFT, part.control, TOPLEFT, x / screen, y / screen)
    cell:SetDimensions(w / screen, h / screen)
    cell:SetCenterColor(color[1], color[2], color[3], color[4])
    cell:SetHidden(false)
end

-- Neighbouring pixels of one colour are merged into a single strip to keep this light.
local function DrawArt(part, rows, x, y, unit, palette)
    for r, row in ipairs(rows) do
        local top, bottom = zo_round((r - 1) * unit), zo_round(r * unit)
        local c = 1
        while c <= #row do
            local key = row:sub(c, c)
            local last = c
            while row:sub(last + 1, last + 1) == key do last = last + 1 end
            if palette[key] then
                local left, right = zo_round((c - 1) * unit), zo_round(last * unit)
                DrawRect(part, x + left, y + top, zo_max(1, right - left), zo_max(1, bottom - top), palette[key])
            end
            c = last + 1
        end
    end
end

-- Each letter starts on a whole screen pixel, so the same letter always looks the same.
local function GlyphStep(char, unit)
    return zo_round(#FONT[char][1] * unit) + Snap(1, unit)
end

local function TextWidth(text, unit)
    local width = 0
    for i = 1, #text do width = width + GlyphStep(text:sub(i, i), unit) end
    return width - Snap(1, unit)
end

local function DrawText(part, text, x, y, unit, color)
    local palette = { ["#"] = color }
    for i = 1, #text do
        local char = text:sub(i, i)
        DrawArt(part, FONT[char], x, y, unit, palette)
        x = x + GlyphStep(char, unit)
    end
end

local function PlaceWindow()
    if dragging then return end
    local freeX = GuiRoot:GetWidth() - window:GetWidth()
    local freeY = GuiRoot:GetHeight() - window:GetHeight()
    local scale = GetUIGlobalScale()
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
        zo_round(sv.x * freeX * scale) / scale, zo_round(sv.y * freeY * scale) / scale)
end

function GKC.Draw()
    needsDraw = false
    local unit = ArtUnit()
    local bigUnit = unit * 3
    local col = sv.colors
    local mineIsBig = sv.bigNumber == "mine"
    local number = tostring(mineIsBig and session.mine or session.group)
    local title = showingFinal and "FINAL" or (mineIsBig and "MY KILLS" or "GROUP KILLS")
    local smallWord = mineIsBig and "GROUP " or "MINE "
    local smallNumber = tostring(mineIsBig and session.group or session.mine)
    local footer = smallWord .. smallNumber

    -- Everything below is measured in screen pixels.
    local pad, gap, line = Snap(4, unit), Snap(4, unit), Snap(1, unit)
    local textHeight, skull = Snap(5, unit), Snap(SKULL_SIZE, unit)
    local digits = Snap(5, bigUnit)
    local numberWidth = zo_max(TextWidth(number, bigUnit), TextWidth("00", bigUnit))
    local rowWidth = skull + gap + numberWidth
    local inner = rowWidth
    if sv.showTitle then inner = zo_max(inner, TextWidth(title, unit)) end
    if sv.showFooter then inner = zo_max(inner, TextWidth(footer, unit)) end
    local w = inner + 2 * (pad + line)
    local top = line + pad + (sv.showTitle and textHeight + gap or 0)
    local footerY = top + skull + gap
    local h = top + skull + (sv.showFooter and gap + textHeight or 0) + pad + line
    local function Centre(width) return zo_floor((w - width) / 2) end

    DrawPart("Box", w .. "x" .. h, 0, 0, function(part)
        DrawRect(part, line, line, w - 2 * line, h - 2 * line, col.box, 0)
        -- border with little cut corners, the same thickness on every side
        DrawRect(part, 2 * line, 0, w - 4 * line, line, col.border)
        DrawRect(part, 2 * line, h - line, w - 4 * line, line, col.border)
        DrawRect(part, 0, 2 * line, line, h - 4 * line, col.border)
        DrawRect(part, w - line, 2 * line, line, h - 4 * line, col.border)
        DrawRect(part, line, line, line, line, col.border)
        DrawRect(part, w - 2 * line, line, line, line, col.border)
        DrawRect(part, line, h - 2 * line, line, line, col.border)
        DrawRect(part, w - 2 * line, h - 2 * line, line, line, col.border)
    end)

    DrawPart("Title", sv.showTitle and title or "", Centre(TextWidth(title, unit)), line + pad,
        sv.showTitle and function(part)
            DrawText(part, title, 0, 0, unit, showingFinal and col.final or col.title)
        end)

    -- A hop only moves the skull; it is never redrawn for a kill.
    local left = Centre(rowWidth)
    DrawPart("Skull", "skull", left, top - (happy and Snap(2, unit) or 0), function(part)
        DrawArt(part, SKULL, 0, 0, unit,
            { W = col.skullBone, S = col.skullShade, O = col.skullOutline, E = col.skullEyes })
    end)

    DrawPart("Number", number .. (happy and "!" or ""), left + skull + gap, top + zo_floor((skull - digits) / 2), function(part)
        DrawText(part, number, 0, 0, bigUnit, happy and col.flash or col.number)
    end)

    DrawPart("Footer", sv.showFooter and footer or "", Centre(TextWidth(footer, unit)), footerY,
        sv.showFooter and function(part)
            DrawText(part, smallWord, 0, 0, unit, col.smallWord)
            DrawText(part, smallNumber, TextWidth(smallWord, unit) + line, 0, unit, col.smallNumber)
        end)

    if window.boxW ~= w or window.boxH ~= h or window.boxStyle ~= style then
        window.boxW, window.boxH, window.boxStyle = w, h, style
        local screen = GetUIGlobalScale()
        window:SetDimensions(w / screen, h / screen)
        PlaceWindow()
    end
end

-- Many kills at once cause one redraw, and nothing is drawn while the box is hidden.
local function QueueDraw()
    needsDraw = true
    if drawQueued or window:IsHidden() then return end
    drawQueued = true
    zo_callLater(function()
        drawQueued = false
        if needsDraw and not window:IsHidden() then GKC.Draw() end
    end, 0)
end

---------------------------------------------------------------------------
-- Visibility
---------------------------------------------------------------------------
local HUD_SCENES = { "hud", "hudui", "siegeBar", "siegeBarUI" }

function GKC.UpdateVisibility()
    local onHud = false
    for _, sceneName in ipairs(HUD_SCENES) do
        if SCENE_MANAGER:IsShowing(sceneName) then onHud = true end
    end
    local wanted = sv.enabled and onHud and (session.active or showingFinal)
    local show = unlocked or previewing or wanted
    if show and needsDraw then GKC.Draw() end
    window:SetHidden(not show)
end

local function Refresh()
    style = style + 1
    needsDraw = true
    GKC.UpdateVisibility()
end

-- Shows the box for a few seconds while its size or position is being changed.
local function Preview()
    previewing = true
    previewToken = previewToken + 1
    local token = previewToken
    zo_callLater(function()
        if token == previewToken then
            previewing = false
            GKC.UpdateVisibility()
        end
    end, 4000)
    Refresh()
end

local function SetScale(percent)
    sv.scale = zo_clamp(zo_round(percent), MIN_SCALE, MAX_SCALE)
    Preview()
end

local function SetUnlocked(value)
    unlocked = value
    window:SetMovable(value)
    window:SetMouseEnabled(value)
    Refresh()
end

local function Say(text)
    CHAT_ROUTER:AddSystemMessage("|cF5A9CCGroupKillCounter|r " .. text)
end

---------------------------------------------------------------------------
-- Counting
---------------------------------------------------------------------------
local function Celebrate()
    if not sv.hop then return end
    happy = true
    hopToken = hopToken + 1
    local token = hopToken
    zo_callLater(function()
        if token == hopToken then
            happy = false
            QueueDraw()
        end
    end, 450)
end

local function CleanName(name)
    return zo_strlower((name:gsub("%^.*$", "")))
end

-- True the first time a death is reported, false for repeats of that same death.
local function IsNewDeath(victim)
    local now = GetGameTimeMilliseconds()
    for name, time in pairs(seenDeaths) do
        if now - time > SAME_KILL_MS then seenDeaths[name] = nil end
    end
    if seenDeaths[victim] then return false end
    seenDeaths[victim] = now
    return true
end

local function AddKill(isMine, victim)
    victim = CleanName(victim)
    if victim == "" or not IsNewDeath(victim) then return end
    session.group = session.group + 1
    if isMine then session.mine = session.mine + 1 end
    session.lastSeen = GetTimeStamp()
    if isMine or sv.bigNumber == "group" then Celebrate() end
    QueueDraw()
end

local function OnCombatEvent(_, _, isError, abilityName, _, _, _, sourceType, targetName)
    -- A blank ability name is the game's late report for an assist, not a final blow.
    if isError or abilityName == "" then return end
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then
        AddKill(true, targetName)
    elseif sourceType == COMBAT_UNIT_TYPE_GROUP then
        AddKill(false, targetName)
    end
end

local function OnKillFeed(_, _, killerDisplay, killerCharacter, _, _, victimDisplay, victimCharacter)
    -- Never count someone in your own group dying (falls, duels and so on).
    if victimDisplay == GetDisplayName() or (victimDisplay ~= "" and IsPlayerInGroup(victimDisplay)) then return end
    local isMine = killerDisplay == GetDisplayName()
        or (killerCharacter ~= "" and CleanName(killerCharacter) == CleanName(GetRawUnitName("player")))
    -- Only final blows by you or someone in your group count.
    if isMine or (killerDisplay ~= "" and IsPlayerInGroup(killerDisplay)) then
        AddKill(isMine, victimCharacter ~= "" and victimCharacter or victimDisplay)
    end
end

local function Listen(on)
    EM:UnregisterForEvent(NAME .. "Combat", EVENT_COMBAT_EVENT)
    EM:UnregisterForEvent(NAME .. "Feed", EVENT_PVP_KILL_FEED_DEATH)
    if on then
        EM:RegisterForEvent(NAME .. "Combat", EVENT_COMBAT_EVENT, OnCombatEvent)
        EM:AddFilterForEvent(NAME .. "Combat", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_KILLING_BLOW)
        EM:RegisterForEvent(NAME .. "Feed", EVENT_PVP_KILL_FEED_DEATH, OnKillFeed)
    end
end

---------------------------------------------------------------------------
-- Session: starts when you group, ends when you are no longer grouped
---------------------------------------------------------------------------
local function StartSession()
    session.active = true
    session.mine, session.group = 0, 0
    session.lastSeen = GetTimeStamp()
    seenDeaths = {}
    showingFinal = false
    finalToken = finalToken + 1
    Listen(true)
    Refresh()
end

local function EndSession()
    if not session.active then return end
    session.active = false
    Listen(false)
    if sv.chatRecap then
        Say(string.format("Group over! Your kills: %d. Group kills: %d.", session.mine, session.group))
    end
    finalToken = finalToken + 1
    showingFinal = sv.keepSeconds > 0
    if showingFinal then
        local token = finalToken
        zo_callLater(function()
            if token == finalToken then
                showingFinal = false
                Refresh()
            end
        end, sv.keepSeconds * 1000)
    end
    Refresh()
end

local function CheckGroup()
    if loading or leaving then return end
    if IsUnitGrouped("player") then
        ungroupToken = nil
        if not session.active then StartSession() end
    elseif session.active and not ungroupToken then
        local token = {}
        ungroupToken = token
        zo_callLater(function()
            if token ~= ungroupToken then return end
            ungroupToken = nil
            if not IsUnitGrouped("player") then EndSession() end
        end, UNGROUP_CHECK_MS)
    end
end

local function OnMemberLeft(_, _, _, isLocalPlayer)
    if not isLocalPlayer then return end
    ungroupToken = nil
    EndSession()
    -- The game can still say "grouped" for a moment here, which would start a false new count.
    leaving = true
    zo_callLater(function()
        leaving = false
        CheckGroup()
    end, LEAVE_SETTLE_MS)
end

local function OnPlayerDeactivated()
    loading = true
    ungroupToken = nil
    session.lastSeen = GetTimeStamp()
end

local function OnPlayerActivated(_, initial)
    loading = false
    if initial and session.active then
        if GetTimeStamp() - session.lastSeen > RESUME_SECONDS then
            session.active = false
        else
            Listen(true)
        end
    end
    CheckGroup()
    Refresh()
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
local function BuildSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end
    local function Toggle(key, name, tooltip)
        return { type = "checkbox", name = name, tooltip = tooltip, default = ACCOUNT_DEFAULTS[key],
            getFunc = function() return sv[key] end,
            setFunc = function(value) sv[key] = value; Refresh() end }
    end
    local function Color(key, name)
        local d = ACCOUNT_DEFAULTS.colors[key]
        return { type = "colorpicker", name = name, default = { r = d[1], g = d[2], b = d[3], a = d[4] },
            getFunc = function() return unpack(sv.colors[key]) end,
            setFunc = function(r, g, b, a) sv.colors[key] = { r, g, b, a or 1 }; Refresh() end }
    end
    local function Position(key, name)
        return { type = "slider", name = name, min = 0, max = 100, step = 1,
            default = zo_round(ACCOUNT_DEFAULTS[key] * 100),
            getFunc = function() return zo_round(sv[key] * 100) end,
            setFunc = function(value) sv[key] = value / 100; Preview() end }
    end
    LAM:RegisterAddonPanel(NAME .. "Panel", {
        type = "panel", name = NAME, displayName = NAME, version = GKC.version,
        registerForRefresh = true, registerForDefaults = true,
    })
    LAM:RegisterOptionControls(NAME .. "Panel", {
        Toggle("enabled", "Show the box"),
        { type = "header", name = "Size and position" },
        { type = "slider", name = "Size (%)", min = MIN_SCALE, max = MAX_SCALE, step = 5,
            default = ACCOUNT_DEFAULTS.scale,
            tooltip = "The box pops up for a few seconds while you change this, so you can see the new size.",
            getFunc = function() return sv.scale end, setFunc = SetScale },
        { type = "checkbox", name = "Show it now so I can place it", default = false,
            tooltip = "Keeps the box on screen, even in menus. With a mouse you can drag it, and scroll the wheel over it to resize. Turn this off when done.",
            getFunc = function() return unlocked end, setFunc = SetUnlocked },
        Position("x", "Left / right (%)"),
        Position("y", "Up / down (%)"),
        { type = "header", name = "Counting" },
        { type = "checkbox", name = "Big number is the whole group's kills", default = true,
            tooltip = "Off: the big number is your own final blows. On: it is every final blow by you or anyone in your group.",
            getFunc = function() return sv.bigNumber == "group" end,
            setFunc = function(value) sv.bigNumber = value and "group" or "mine"; Refresh() end },
        Toggle("showFooter", "Show the other total underneath"),
        Toggle("showTitle", "Show the title"),
        Toggle("hop", "Skull hops on a kill"),
        { type = "header", name = "When the group ends" },
        { type = "slider", name = "Keep the final score up (seconds)", min = 0, max = 300, step = 10,
            default = ACCOUNT_DEFAULTS.keepSeconds,
            getFunc = function() return sv.keepSeconds end,
            setFunc = function(value) sv.keepSeconds = value end },
        Toggle("chatRecap", "Put the final score in chat"),
        { type = "header", name = "Box colours" },
        Color("box", "Box background"), Color("border", "Box border"),
        { type = "header", name = "Word colours" },
        Color("title", "Title word"), Color("final", "FINAL word"), Color("smallWord", "Small word underneath"),
        { type = "header", name = "Number colours" },
        Color("number", "Big number"), Color("flash", "Big number flash on a kill"),
        Color("smallNumber", "Small number underneath"),
        { type = "header", name = "Skull colours" },
        Color("skullBone", "Skull"), Color("skullShade", "Skull shading"),
        Color("skullOutline", "Skull outline and teeth lines"), Color("skullEyes", "Eyes and nose"),
    })
end

local function OnSlash(text)
    text = zo_strlower(text or "")
    local percent = tonumber((text:gsub("%%", "")))
    if percent then
        SetScale(percent)
        Say("Size set to " .. sv.scale .. "%.")
    elseif text == "reset" then
        session.mine, session.group = 0, 0
        Refresh()
        Say("Score set back to 0.")
    elseif text == "test" then
        SetUnlocked(true)
        Celebrate()
        QueueDraw()
        Say("This is how a kill looks (nothing was added). Type /gkc to lock the box.")
    else
        SetUnlocked(not unlocked)
        Say(unlocked and "Unlocked: drag to move, scroll the mouse wheel over it to resize, then type /gkc again." or "Locked.")
    end
end

---------------------------------------------------------------------------
-- Start up
---------------------------------------------------------------------------
local function CreateWindow()
    window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
    window:SetHidden(true)
    window:SetClampedToScreen(true)
    window:SetMouseEnabled(false)
    window:SetHandler("OnMouseWheel", function(_, delta) SetScale(sv.scale + (delta > 0 and 5 or -5)) end)
    window:SetHandler("OnMoveStart", function() dragging = true end)
    window:SetHandler("OnMoveStop", function()
        dragging = false
        local freeX = GuiRoot:GetWidth() - window:GetWidth()
        local freeY = GuiRoot:GetHeight() - window:GetHeight()
        sv.x = zo_clamp(window:GetLeft() / freeX, 0, 1)
        sv.y = zo_clamp(window:GetTop() / freeY, 0, 1)
        PlaceWindow()
    end)
end

local function OnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EM:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("GroupKillCounter_SV", 2, "settings", ACCOUNT_DEFAULTS)
    session = ZO_SavedVars:NewCharacterIdSettings("GroupKillCounter_SV", 1, "session", CHAR_DEFAULTS)
    CreateWindow()
    BuildSettings()
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", GKC.UpdateVisibility)

    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, OnPlayerDeactivated)
    EM:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_JOINED, CheckGroup)
    EM:RegisterForEvent(NAME, EVENT_GROUP_UPDATE, CheckGroup)
    EM:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_LEFT, OnMemberLeft)
    EM:RegisterForEvent(NAME, EVENT_ALL_GUI_SCREENS_RESIZED, Refresh)
    SLASH_COMMANDS["/gkc"] = OnSlash
end
EM:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
