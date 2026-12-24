-- Fury's Tank Toolset - Combat warning. A big word (Block, Dodge, Interrupt...) on screen when the
-- game itself gives that combat tip. The game sends the tip only when its own setting is on (Settings
-- > Combat > Active Combat Tips). While this is on, the game's own small tip is not shown, so you see
-- only this one. Size, place and sound are yours to pick.

local TT = FurysTankTools

local NAME = "FurysTankTools_Warn"
local MAX_SHOW = 4000            -- ms: the word goes away after this even if the tip stays
local FADE_SHOW = 600            -- ms: how long it stays after the tip ends
local REPEAT_GAP = 120           -- ms between the plays of "Times it plays"
local WIDTH, HEIGHT = 520, 96

local win, box, word, line, grip
local listening = false
local hooked = false
local shownId                    -- the tip on screen now
local token = 0                  -- makes an older timer do nothing

TT.WARN_GAME_SOUND = "ACTIVE_COMBAT_TIP_SHOWN"
TT.WARN_NO_SOUND = "none"

-- The sound choices: no sound, the game's own tip sound, then the taunt list's sounds.
function TT.WarnSoundChoices()
    local names, keys = { GetString(SI_FURYSTANKTOOLS_NO_SOUND), GetString(SI_FURYSTANKTOOLS_THE_GAME_S_TIP_SOUND) },
        { TT.WARN_NO_SOUND, TT.WARN_GAME_SOUND }
    local more, moreKeys = TT.TauntSoundChoices()
    for index = 1, #more do
        names[#names + 1] = more[index]
        keys[#keys + 1] = moreKeys[index]
    end
    return names, keys
end

function TT.PlayWarnSound()
    local sv = TT.SV()
    local sound = SOUNDS[sv.warnSound]
    if sv.warnSound == TT.WARN_NO_SOUND or not sound then return end
    PlaySound(sound)
    for index = 2, sv.warnTimes do
        zo_callLater(function() PlaySound(sound) end, (index - 1) * REPEAT_GAP)
    end
end

local function Hide()
    shownId = nil
    if box then box:SetHidden(not TT.SV().moving) end
end

local function HideLater(ms)
    token = token + 1
    local mine = token
    zo_callLater(function()
        if mine == token then Hide() end
    end, ms)
end

local function OnShow(_, tipId)
    local sv = TT.SV()
    if not sv.warnOn then return end
    if LibFury.Roles.Follow() and not TT.IsTankRole() then return end
    local name, tipText = GetActiveCombatTipInfo(tipId)
    shownId = tipId
    word:SetText(zo_strformat("<<1>>", name))
    if tipText ~= "" and tipText ~= name then
        line:SetText(zo_strformat("<<1>>", tipText))
    else
        line:SetText("")
    end
    box:SetHidden(false)
    TT.PlayWarnSound()
    HideLater(MAX_SHOW)
end

local function OnRemove(_, tipId)
    if tipId ~= shownId then return end
    HideLater(FADE_SHOW)
end

-- The game's own tip: skipped while the warning is on (a pre-hook that says "done").
local function HookGameTip()
    if hooked then return end
    hooked = true
    ZO_PreHook(ACTIVE_COMBAT_TIP_SYSTEM, "OnDisplayActiveCombatTip", function()
        return TT.SV().warnOn
    end)
end

local function Listen(want)
    if want == listening then return end
    listening = want
    if want then
        EVENT_MANAGER:RegisterForEvent(NAME .. "Show", EVENT_DISPLAY_ACTIVE_COMBAT_TIP, OnShow)
        EVENT_MANAGER:RegisterForEvent(NAME .. "Remove", EVENT_REMOVE_ACTIVE_COMBAT_TIP, OnRemove)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Show", EVENT_DISPLAY_ACTIVE_COMBAT_TIP)
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Remove", EVENT_REMOVE_ACTIVE_COMBAT_TIP)
        Hide()
    end
end

-- Whether the game's combat tips setting lets tips through (Off sends none).
function TT.GameTipsOn()
    return tonumber(GetSetting(SETTING_TYPE_ACTIVE_COMBAT_TIP, 0)) ~= ACT_SETTING_OFF
end

local function OnMoveStop()
    local sv = TT.SV()
    local x, y = win:GetCenter()
    local cx, cy = GuiRoot:GetCenter()
    sv.warnX, sv.warnY = zo_round(x - cx), zo_round(y - cy)
end

local function Build()
    local T = TT.Theme
    win = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win:SetClampedToScreen(true)
    win:SetHandler("OnMoveStop", OnMoveStop)
    -- The window is never scaled (its place stays put); the box inside it is.
    box = WINDOW_MANAGER:CreateControl(NAME .. "Box", win, CT_CONTROL)
    box:SetAnchor(CENTER, win, CENTER, 0, 0)
    box:SetDimensions(WIDTH, HEIGHT)
    word = WINDOW_MANAGER:CreateControl(NAME .. "Word", box, CT_LABEL)
    word:SetFont(TT.Theme.Font("$(ANTIQUE_FONT)|54|soft-shadow-thick"))
    word:SetColor(1, 0.82, 0.48, 1)
    word:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    word:SetAnchor(TOP, box, TOP, 0, 0)
    line = WINDOW_MANAGER:CreateControl(NAME .. "Line", box, CT_LABEL)
    line:SetFont(TT.Theme.Font(LibFury.FONT_18_THICK))
    T.Paint(line, T.SUB)
    line:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    line:SetAnchor(TOP, word, BOTTOM, 0, 0)
    -- Shown only while moving: a frame to grab.
    box.moveBg = T.Rect(NAME .. "MoveBg", box, T.STRIPE, DL_BACKGROUND, 1)
    box.moveBg:SetAnchorFill(box)
    box.moveBg:SetAlpha(0.7)
    grip = LibFury.RoleBox.SizeGrip(T, win, { low = 50, high = 300, step = 10,
        get = function() return TT.SV().warnSize end,
        set = function(size)
            TT.SV().warnSize = size
            TT.RefreshWarn()
        end })
    box:SetHidden(true)
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

function TT.RefreshWarn()
    local sv = TT.SV()
    Listen(sv.warnOn)
    if sv.warnOn then HookGameTip() end
    if not win then
        if not (sv.warnOn or sv.moving) then return end
        Build()
    end
    local scale = sv.warnSize / 100
    box:SetScale(scale)
    win:SetDimensions(WIDTH * scale, HEIGHT * scale)
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, CENTER, sv.warnX, sv.warnY)
    win:SetMouseEnabled(sv.moving)
    win:SetMovable(sv.moving)
    grip:SetHidden(not sv.moving)
    box.moveBg:SetHidden(not sv.moving)
    if sv.moving then
        word:SetText(GetString(SI_FURYSTANKTOOLS_WARN_BLOCK))
        line:SetText(GetString(SI_FURYSTANKTOOLS_COMBAT_WARNING_DRAG_TO_MOVE))
        box:SetHidden(false)
    elseif not shownId then
        box:SetHidden(true)
    end
end

-- The settings' Test button: shows the word and plays the sound as a tip would.
-- The settings show no game screen, so the settings close first.
function TT.TestWarn()
    if not win then Build() end
    SCENE_MANAGER:ShowBaseScene()
    TT.RefreshWarn()
    word:SetText(GetString(SI_FURYSTANKTOOLS_WARN_BLOCK))
    line:SetText(GetString(SI_FURYSTANKTOOLS_A_TEST_OF_THE_COMBAT_WARNING))
    box:SetHidden(false)
    shownId = -1
    TT.PlayWarnSound()
    HideLater(2500)
end

function TT.InitWarn()
    -- One heavy-hit warning: while this one is on, another role toolset's warning for a heavy
    -- hit on you stays quiet (LibFury.RoleBox).
    LibFury.RoleBox.Claim("heavy", "tank", function()
        return TT.SV().warnOn == true and not (LibFury.Roles.Follow() and not TT.IsTankRole())
    end)
    TT.RefreshWarn()
end
