-- Fury's Quality of Life - UI tweaks: quick menus, the smaller key bar, no camera turn. The game fades its windows
-- in and out over a fifth of a second. Each fading part of each menu keeps its own time, so this goes
-- through them once and sets a shorter one. The key bar at the bottom gets lower through the game's
-- own style table for it. Turning a switch off puts the game's own values back.

local QOL = FurysQualityOfLife

local FADE = "FadeSceneAnimation"
local timed = false
local GAME_BAR, SMALL_BAR = 55, 30
local GAME_BAR_ART = 128
local GAME_NAME_FONT, GAME_KEY_FONT, GAME_PADDING = "ZoFontKeybindStripDescription", "ZoFontKeybindStripKey", 40
local SMALL_NAME_FONT = "$(BOLD_FONT)|$(KB_18)|soft-shadow-thick"
local SMALL_KEY_FONT = "$(MEDIUM_FONT)|$(KB_15)|soft-shadow-thin"
local SMALL_PADDING = 26
local smallBar, barHooked = false, false
-- The game's scene names of the bag, the skills and the journal.
local TURN_SCENES = { "inventory", "skills", "questJournal" }
local PREVIEW_ENDED = "EndCurrentPreview"
local noTurn, turnHooked = false, false
local turns = {}
local keepActions, gameEnd = false, nil
-- The Add-Ons window's title sits this far under the window's top; the taller window puts it this far
-- under the screen's top.
local ADDONS_TITLE, ADDONS_TITLE_AT = 70, 50
-- room under the buttons, and how much longer the art is than what it must cover (its lower end fades)
local ADDONS_FOOT, ADDONS_ART = 35, 1.15
-- the dark sheet under the window: how dark, where it starts from the window's left, how wide
local ADDONS_SHADE, ADDONS_SHADE_X, ADDONS_SHADE_WIDTH = 0.9, 42, 957
local addonsShade
-- a text box on the dark sheet gets a thin light edge: how far outside the box, and its gray
local ADDONS_EDGE_OUT, ADDONS_EDGE_GRAY = 3, 0.6
local addonEdges, addonEdgeCount = {}, 0
-- most room the buttons under the list may take (a control parked far off the screen must not count)
local ADDONS_BELOW_MAX = 120
local tallAddons, addonsHooked = false, false
local addons

local function Retime(fragment, ms)
    if fragment.animationTemplate == FADE and fragment.duration then
        fragment.furyDuration = fragment.furyDuration or fragment.duration
        fragment.duration = ms and zo_min(ms, fragment.furyDuration) or fragment.furyDuration
    elseif fragment.showDuration and fragment.hideDuration then
        fragment.furyShow = fragment.furyShow or fragment.showDuration
        fragment.furyHide = fragment.furyHide or fragment.hideDuration
        -- Never longer than the game's own: its screen parts hide in 0, and a wait there makes the next
        -- window open one step later, after other addons have looked for it.
        fragment.showDuration = ms and zo_min(ms, fragment.furyShow) or fragment.furyShow
        fragment.hideDuration = ms and zo_min(ms, fragment.furyHide) or fragment.furyHide
    end
end

-- ms nil = the game's own times.
local function RetimeAll(ms)
    for _, scene in pairs(SCENE_MANAGER.scenes) do
        for _, fragment in ipairs(scene.fragments) do Retime(fragment, ms) end
    end
end

function QOL.RefreshUiMenus()
    local sv = QOL.SV()
    if sv.uiQuickMenus then
        timed = true
        RetimeAll(sv.uiMenuFade)
    elseif timed then
        timed = false
        RetimeAll(nil)
    end
end


-- A key's button is as high as the bar, so that it takes no clicks above it.
local function FitButton(_, button)
    local height = smallBar and SMALL_BAR or GAME_BAR
    button:SetDimensionConstraints(0, height, 0, height)
end

local function StyleBar(style)
    style.nameFont = smallBar and SMALL_NAME_FONT or GAME_NAME_FONT
    style.keyFont = smallBar and SMALL_KEY_FONT or GAME_KEY_FONT
    style.resizeToFitPadding = smallBar and SMALL_PADDING or GAME_PADDING
end

local function FitKeyBar()
    local height = smallBar and SMALL_BAR or GAME_BAR
    StyleBar(KEYBIND_STRIP_STANDARD_STYLE)
    StyleBar(KEYBIND_STRIP_CHAMPION_KEYBOARD_STYLE)
    ZO_KeybindStripControl:SetHeight(height)
    local back = ZO_KeybindStripMungeBackground
    back:SetHeight(height)
    back:GetNamedChild("Texture"):SetHeight(GAME_BAR_ART * height / GAME_BAR)
    -- The keys on screen right now take the new look at once; the rest take it when they come.
    for _, button in pairs(KEYBIND_STRIP.keybinds) do
        if type(button) == "userdata" then KEYBIND_STRIP:SetUpButton(button) end
    end
    KEYBIND_STRIP:UpdateAnchors()
end

-- How much lower the key bar is than the game's: the taller lists use that room.
function QOL.KeyBarSaving()
    return smallBar and GAME_BAR - SMALL_BAR or 0
end

function QOL.RefreshUiKeyBar()
    local want = QOL.SV().uiSmallBar == true
    if want == smallBar or IsInGamepadPreferredMode() then return end
    smallBar = want
    if not barHooked then
        barHooked = true
        SecurePostHook(KEYBIND_STRIP, "SetUpButton", FitButton)
    end
    FitKeyBar()
    QOL.RefitUiLists()
end

-- The camera turn is one part of the scene. Only a scene that had it from the game gets it back.
local function FitTurn(scene, want)
    local has = scene:HasFragment(FRAME_PLAYER_FRAGMENT)
    turns[scene] = turns[scene] or has
    if not turns[scene] or has == want then return end
    if want then
        scene:AddFragment(FRAME_PLAYER_FRAGMENT)
    else
        scene:RemoveFragment(FRAME_PLAYER_FRAGMENT)
    end
end

local function FitTurns(previewing)
    local want = previewing or not noTurn
    for _, name in ipairs(TURN_SCENES) do
        local scene = SCENE_MANAGER:GetScene(name)
        if scene then FitTurn(scene, want) end
    end
end

-- An item shown on the character needs the turn, or the player looks at their own back.
local function OnPreview()
    if noTurn and GetPreviewModeEnabled() then FitTurns(true) end
end

local function OnPreviewEnd()
    if noTurn then FitTurns(false) end
end

function QOL.RefreshUiTurn()
    local want = QOL.SV().uiNoTurn == true
    if want == noTurn then return end
    noTurn = want
    if not turnHooked then
        turnHooked = true
        SecurePostHook(ITEM_PREVIEW_KEYBOARD, "SharedPreviewSetup", OnPreview)
        ITEM_PREVIEW_KEYBOARD:RegisterCallback(PREVIEW_ENDED, OnPreviewEnd)
    end
    FitTurns(false)
end

-- The game's part that stops fishing, gathering and siege weapons when a menu opens also ends an
-- interaction that has not begun. This does only the second, so a key press is not left hanging.
local function SoftEnd(fragment)
    EndPendingInteraction()
    fragment:OnShown()
end

-- The part keeps its place in every screen: the mail window asks for the mailbox right after it, and a
-- part put at the end of the screen would cancel that request.
function QOL.RefreshUiActions()
    local want = QOL.SV().uiKeepActions == true
    if want == keepActions then return end
    keepActions = want
    local part = END_IN_WORLD_INTERACTIONS_FRAGMENT
    if want then
        gameEnd = rawget(part, "Show")
        part.Show = SoftEnd
    else
        part.Show = gameEnd   -- nil puts the class's own back
    end
end

-- Where the game (or another addon) has put the Add-Ons window, read when it first shows.
local function LowestIn(window)
    local low = 0
    for i = 1, window:GetNumChildren() do
        local child = window:GetChild(i)
        -- the game can answer nil for a child inside its count
        local counts = child and child:GetType() ~= CT_TEXTURE and not child:IsHidden()
        low = counts and zo_max(low, child:GetBottom()) or low
    end
    return low
end

-- the window as the game and other addons left it, read at its first showing
local function ReadAddons(window, list)
    local valid, point, to, toPoint, x, y = window:GetAnchor(0)
    addons = { valid = valid, point = point, to = to, toPoint = toPoint, x = x, y = y }
    addons.left, addons.top, addons.height = window:GetLeft(), window:GetTop(), window:GetHeight()
    addons.art = window:GetNamedChild("BGLeft"):GetHeight()
    addons.tier = window:GetDrawTier()
    addons.listTop, addons.listHeight = list:GetTop(), list:GetHeight()
    -- the buttons hang under the list: so much room they need below it
    addons.below = zo_clamp(LowestIn(window) - list:GetBottom(), 0, ADDONS_BELOW_MAX)
end

local function PlaceAddons(window, lift, grow)
    window:ClearAnchors()
    if tallAddons or not addons.valid then
        window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, addons.left, addons.top - lift)
    else
        window:SetAnchor(addons.point, addons.to, addons.toPoint, addons.x, addons.y)
    end
    window:SetHeight(addons.height + grow)
    -- above the chat, which would lie over the list's lower end
    window:SetDrawTier(tallAddons and DT_HIGH or addons.tier)
end

-- The window's art is see-through and the chat now lies under it: a dark sheet keeps the chat's text
-- from showing between the addons' names.
local function ShadeAddons(window)
    if not (addonsShade or tallAddons) then return end
    if not addonsShade then
        addonsShade = WINDOW_MANAGER:CreateControl(window:GetName() .. "FuryShade", window, CT_TEXTURE)
        addonsShade:SetDrawLayer(DL_BACKGROUND)
        addonsShade:SetColor(0, 0, 0, ADDONS_SHADE)
        addonsShade:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, addons.left + ADDONS_SHADE_X, 0)
    end
    addonsShade:SetDimensions(ADDONS_SHADE_WIDTH, GuiRoot:GetHeight())
    addonsShade:SetHidden(not tallAddons)
end

-- A text box another addon put in the window is dark on dark over the sheet: the edge is ours and
-- hangs on the window, the box itself is not touched.
local function EdgeBox(window, box)
    local edge = addonEdges[box]
    if not edge then
        addonEdgeCount = addonEdgeCount + 1
        edge = WINDOW_MANAGER:CreateControl(window:GetName() .. "FuryEdge" .. addonEdgeCount, window, CT_BACKDROP)
        edge:SetCenterColor(0, 0, 0, 0)
        edge:SetEdgeColor(ADDONS_EDGE_GRAY, ADDONS_EDGE_GRAY, ADDONS_EDGE_GRAY, 1)
        edge:SetEdgeTexture("", 1, 1, 1)
        edge:SetAnchor(TOPLEFT, box, TOPLEFT, -ADDONS_EDGE_OUT, -ADDONS_EDGE_OUT)
        edge:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, ADDONS_EDGE_OUT, ADDONS_EDGE_OUT)
        addonEdges[box] = edge
    end
    edge:SetHidden(not tallAddons or box:IsHidden())
end

local function EdgeBoxesIn(window, parent)
    for i = 1, parent:GetNumChildren() do
        local child = parent:GetChild(i)
        -- the game can answer nil for a child inside its count
        if child and child:GetType() == CT_EDITBOX then EdgeBox(window, child) end
    end
end

-- The text boxes sit in the window or one step down, in a holder another addon made.
local function EdgeAddons(window)
    if not (tallAddons or addonEdgeCount > 0) then return end
    EdgeBoxesIn(window, window)
    for i = 1, window:GetNumChildren() do
        local child = window:GetChild(i)
        if child then EdgeBoxesIn(window, child) end
    end
end

-- The title goes near the screen's top and the list grows until the buttons under it reach the
-- screen's bottom; the art stretches behind all of it.
local function FitAddons(manager)
    local window = manager and manager.control
    if not window or (not addons and not tallAddons) then return end
    local list = manager.list
    if not addons then ReadAddons(window, list) end
    local lift = tallAddons and zo_max(0, addons.top + ADDONS_TITLE - ADDONS_TITLE_AT) or 0
    local listEnd = GuiRoot:GetHeight() - ADDONS_FOOT - addons.below
    local grow = tallAddons and zo_max(0, listEnd - (addons.listTop - lift) - addons.listHeight) or 0
    PlaceAddons(window, lift, grow)
    ShadeAddons(window)
    EdgeAddons(window)
    local art = window:GetNamedChild("BGLeft")
    local artHeight = tallAddons and (GuiRoot:GetHeight() - addons.top + lift) * ADDONS_ART or addons.art
    art:SetHeight(artHeight)
    art:GetNamedChild("BGRight"):SetHeight(artHeight)
    -- With one anchor the list has the game's fixed height; with two, another addon ties it to the window.
    if not list:GetAnchor(1) then ZO_ScrollList_SetHeight(list, addons.listHeight + grow) end
    ZO_ScrollList_Commit(list)
end

function QOL.RefreshUiAddons()
    tallAddons = QOL.SV().uiTallAddons == true
    if addonsHooked or not tallAddons then return end
    addonsHooked = true
    SecurePostHook(ADD_ON_MANAGER, "OnShow", FitAddons)
end

function QOL.InitUiMenus()
    local sv = QOL.SV()
    if sv.uiTallAddons then QOL.RefreshUiAddons() end
    if sv.uiKeepActions then QOL.RefreshUiActions() end
    if sv.uiNoTurn then QOL.RefreshUiTurn() end
    if sv.uiQuickMenus then QOL.RefreshUiMenus() end
    if sv.uiSmallBar then QOL.RefreshUiKeyBar() end
end

local SWITCHES = { "uiTallLists", "uiSlimRows", "uiIconStill", "uiShortTop", "uiQuickMenus", "uiNoTurn", "uiKeepActions",
    "uiTallAddons", "uiLootFit", "uiSmallBar", "uiDarkBacks", "uiShortFooter", "uiCompassRed", "uiOpenQuests",
    "uiOpenSkills" }

-- PerfectPixel changes the same windows as these switches, and the two undo each other's work:
-- said once at login, in chat and on screen. Nothing of the other addon is touched.
function QOL.WarnUiDouble()
    local other = rawget(_G, "PP")
    if type(other) ~= "table" or other.ADDON_NAME ~= "PerfectPixel" then return end
    local sv = QOL.SV()
    for _, switch in ipairs(SWITCHES) do
        if sv[switch] then
            local text = GetString(SI_FURYSQUALITYOFLIFE_UI_DOUBLE)
            QOL.Msg(text)
            ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
            return
        end
    end
end
