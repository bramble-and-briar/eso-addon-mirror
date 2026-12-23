-- Auto invite (2026.12.13.10, Albert): invite by code, in a small window of its own.
-- The work and the panel are LibFury's (LibFury.Invite), the same one Fury's Guild Toolset shows
-- on its Auto invite tab: one setting and one listener for both. This file adds the window, the
-- on/off switch in the settings, /fautoinvite, the key and the chat lines. Off on a new install:
-- nothing is built until you open the window.
local QOL = FurysQualityOfLife
local Invite = LibFury.Invite
local SCENE = "FurysQualityOfLifeAutoInvite"
local WIDTH, HEIGHT = 600, 750   -- 2026.12.13.13: taller for the Code ad row; .18.03 its button row

local win, panel
local built = false

local function S() return QOL.SV() end

local function Place()
    local spot = S().autoInviteSpot
    win:ClearAnchors()
    if spot then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
end

function QOL.AutoInviteMoved()
    if built then S().autoInviteSpot = { x = zo_round(win:GetLeft()), y = zo_round(win:GetTop()) } end
end

local function Build()
    if built then return end
    built = true
    local T = QOL.Theme
    win = FurysQualityOfLifeAutoInvite
    win:SetDimensions(WIDTH, HEIGHT)
    T.Window(win)
    T.SetTitle(win, GetString(SI_FURYSQUALITYOFLIFE_AUTO_INVITE), QOL.version)
    T.CloseTip(win:GetNamedChild("Close"))
    if T.NotMain then T.NotMain(win) end   -- 2026.12.21.10: a side window, not a main window (One window at a time)
    T.TitleIcons(win, win:GetNamedChild("Close"))   -- 2026.12.21.08 (one-product review, A2): the other Fury addons' icons in the title bar, like every Fury window
    panel = Invite:Panel(T, win, "FurysQualityOfLifeAutoInvitePanel", { buttons = true })
    panel.root:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 62)
    panel.root:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -16)

    local fragment = ZO_SimpleSceneFragment:New(win)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            Place()
            panel:Update()
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            T.HideTip()
        end
    end)
    local scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end

local function Off()
    QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_AUTO_INVITE_IS_TURNED_OFF_QUALITY))
end

function QOL.ToggleAutoInvite()
    if not S().autoInvite then Off() return end
    Build()
    if SCENE_MANAGER:IsShowing(SCENE) then
        SCENE_MANAGER:Hide(SCENE)
    else
        SCENE_MANAGER:Show(SCENE)
    end
end

-- Settings button: back to the middle of the screen.
function QOL.ResetAutoInviteSpot()
    S().autoInviteSpot = nil
    if built and not win:IsHidden() then Place() end
end

-- The settings switch: turning it off turns Auto invite off too, unless Fury's Guild Toolset
-- still shows it.
function QOL.RefreshAutoInvite()
    Invite:HostChanged()
    if not S().autoInvite and built and SCENE_MANAGER:IsShowing(SCENE) then SCENE_MANAGER:Hide(SCENE) end
end

-- /fautoinvite: open or close the window; on, off.
local function Slash(args)
    local cmd = zo_strlower(zo_strtrim(args or ""))
    if not S().autoInvite then Off() return end
    if cmd == "on" then
        if not Invite:IsOn() then Invite:TurnOn() end
    elseif cmd == "off" then
        if Invite:IsOn() then Invite:TurnOff() else QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_AUTO_INVITE_IS_ALREADY_OFF)) end
    else
        QOL.ToggleAutoInvite()
    end
end

function QOL.InitAutoInvite()
    Invite:AddHost({
        name = "Quality of Life",
        active = function() return S().autoInvite == true end,
        chat = function(text, kind) QOL.Msg(text, "autoinvite", kind) end,
        open = function() if not (built and SCENE_MANAGER:IsShowing(SCENE)) then QOL.ToggleAutoInvite() end end,
    })
    QOL.Theme.Slash(Slash, "/fautoinvite")
end
