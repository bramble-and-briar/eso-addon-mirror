local PGU = PixelGroupUlt
local EM = EVENT_MANAGER
local TICK_MS = 100

PGU.preview = false

local function CreateWindow()
    local root = WINDOW_MANAGER:CreateTopLevelWindow("PixelGroupUlt_Window")
    root:SetClampedToScreen(false)
    root:SetMouseEnabled(false)
    root:SetMovable(false)
    root:SetHidden(true)
    root:SetHandler("OnMoveStop", function(self)      -- PC mouse only
        PGU.SetPosition(self:GetLeft(), self:GetTop())
    end)
    PGU.root = root
    PGU.cards = {}
    PGU.CreateWarning()
    PGU.CreateCounters()
    for i = 1, PGU.MAX do PGU.cards[i] = PGU.NewCard(root) end
end

-- Full size of the block for a number of players, in UI units.
function PGU.BlockSize(count)
    local sv = PGU.sv
    local perColumn = zo_ceil(PGU.MAX / sv.columns)
    local cols, rows
    if sv.fill == "across" then
        cols, rows = zo_min(count, sv.columns), zo_ceil(count / sv.columns)
    else
        cols, rows = zo_ceil(count / perColumn), zo_min(count, perColumn)
    end
    local w = cols * PGU.CardWidth() + (cols - 1) * sv.gapX
    local h = rows * PGU.CardHeight() + (rows - 1) * sv.gapY + PGU.CountersHeight()
    return w * PGU.px, h * PGU.px
end

-- The pixel size in use: the chosen one, or smaller if a full group would run off the screen.
local function UpdatePixelSize()
    PGU.px = 1
    local w, h = PGU.BlockSize(PGU.MAX)
    local sv = PGU.sv
    if sv.scale == 0 then sv.scale = zo_round(sv.px * 50) end
    PGU.px = sv.scale / 50
    if PGU.sv.fitScreen then
        local most = zo_min((GuiRoot:GetWidth() - 20) / w, (GuiRoot:GetHeight() - 20) / h)
        PGU.px = zo_min(PGU.px, zo_max(.3, zo_floor(most * 50) / 50))
    end
end

-- After a layout change, pulls the block back so that a full group is visible.
function PGU.KeepOnScreen()
    UpdatePixelSize()
    local w, h = PGU.BlockSize(PGU.MAX)
    PGU.SetPosition(zo_min(PGU.sv.x, zo_max(0, GuiRoot:GetWidth() - w)), zo_min(PGU.sv.y, zo_max(0, GuiRoot:GetHeight() - h)))
end

function PGU.SetPosition(x, y)
    local sv = PGU.sv
    -- Always leave a grabbable piece on screen.
    sv.x = zo_clamp(zo_round(x), 0, zo_max(0, zo_floor(GuiRoot:GetWidth()) - 60))
    sv.y = zo_clamp(zo_round(y), 0, zo_max(0, zo_floor(GuiRoot:GetHeight()) - 60))
    PGU.root:ClearAnchors()
    PGU.root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.x, sv.y)
end

function PGU.Layout()
    local sv = PGU.sv
    UpdatePixelSize()
    PGU.SetPosition(sv.x, sv.y)
    PGU.root:SetDimensions(PGU.BlockSize(PGU.MAX))
    local H, top = PGU.CardHeight(), PGU.CountersHeight()
    local perColumn = zo_ceil(PGU.MAX / sv.columns)
    PGU.LayoutCounters()
    for i, card in ipairs(PGU.cards) do
        local col, row
        if sv.fill == "across" then
            col, row = (i - 1) % sv.columns, zo_floor((i - 1) / sv.columns)
        else
            col, row = zo_floor((i - 1) / perColumn), (i - 1) % perColumn
        end
        card:Layout(col * (PGU.CardWidth() + sv.gapX), top + row * (H + sv.gapY))
    end
    PGU.LayoutWarning()
    PGU.LayoutWorld()
    PGU.Try("Updating the cards", PGU.Refresh)
end

local function OnHud()
    return HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
end

local function ActiveHere()
    local sv = PGU.sv
    if not sv.enabled or not (sv.soloCard or IsUnitGrouped("player")) then return false end
    if sv.where == "always" then return true end
    local pvp = IsPlayerInAvAWorld() or IsActiveWorldBattleground()
    return (sv.where == "pvp") == (pvp == true)
end

-- The game's own group frames are only hidden while ours replace them.
local hidGameFrames = false
local function UpdateGameFrames(active)
    -- Only in a group, so a solo player keeps the companion frame.
    local want = active and PGU.sv.hideGameFrames and IsUnitGrouped("player")
    if want and not ZO_UnitFramesGroups:IsControlHidden() then
        ZO_UnitFramesGroups:SetHidden(true)
        hidGameFrames = true
    elseif not want and hidGameFrames then
        ZO_UnitFramesGroups:SetHidden(false)
        hidGameFrames = false
    end
end

-- The example group belongs to the settings screen and move mode. It must not stay up over
-- the game's other menus. The short wait covers the change from one of those screens to the other.
local WAIT_MS = 600
local lastInSettings
local function LeftSettings()
    local settings = SCENE_MANAGER:GetScene("LibHarvensAddonSettingsScene")
    if not settings then return false end
    local now = GetGameTimeMilliseconds()
    if settings:IsShowing() or PGU.mover.active or not lastInSettings then lastInSettings = now end
    return now - lastInSettings > WAIT_MS
end

function PGU.Refresh()
    local hud = OnHud()
    if PGU.preview and (hud or LeftSettings()) then PGU.SetPreview(false) return end

    if not PGU.preview then PGU.AutoLook() end
    local active = ActiveHere()
    UpdateGameFrames(active)
    PGU.UpdateWarning(active and hud)
    PGU.worldOn = active and hud
    local show = PGU.preview or (active and hud)
    PGU.root:SetHidden(not show)
    if not show then return end

    local group = PGU.preview and PGU.example or PGU.ReadGroup()
    if PGU.preview then
        -- Sort a copy, so the example can always go back to group order.
        local sorted = {}
        for i, m in ipairs(group) do sorted[i] = m end
        group = sorted
        PGU.SortMembers(group, #group)
        PGU.CountMembers(group)
    end
    PGU.UpdateCounters()
    for i, card in ipairs(PGU.cards) do
        if group[i] then card:Update(group[i]) else card:SetShown(false) end
    end
end

-- Example group, shown over the menus until the player is back in the game.
function PGU.SetPreview(on)
    PGU.preview = on
    if on then lastInSettings = GetGameTimeMilliseconds() end
    PGU.example = PGU.example or PGU.PreviewGroup()
    PGU.root:SetDrawTier(on and DT_HIGH or DT_LOW)
    local mouse = on and not IsInGamepadPreferredMode()
    PGU.root:SetMouseEnabled(mouse)
    PGU.root:SetMovable(mouse)
    PGU.Refresh()
end

local function ConnectLibraries()
    if LibGroupCombatStats then
        PGU.stats = LibGroupCombatStats.RegisterAddon(PGU.name, { "ULT" })
    end
    if LibGroupBroadcast then
        PGU.resources = LibGroupBroadcast:GetHandlerApi("GroupResources")
    end
end

local function Tick()
    PGU.UpdateNotice()
    if not PGU.Try("Updating the cards", PGU.Refresh) and hidGameFrames then
        -- Never leave the player with no group frames at all.
        ZO_UnitFramesGroups:SetHidden(false)
        hidGameFrames = false
    end
end

EM:RegisterForEvent(PGU.name, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= PGU.name then return end
    EM:UnregisterForEvent(PGU.name, EVENT_ADD_ON_LOADED)

    local defaults = {}
    for k, v in pairs(PGU.defaults) do defaults[k] = v end
    for k, v in pairs(PGU.lookDefaults) do defaults[k] = v end
    PGU.sv = ZO_SavedVars:NewAccountWide("PixelGroupUltSV", 1, nil, defaults)
    -- Each step stands alone: a broken library or menu must not take the cards down with it.
    PGU.Try("Reading group data", ConnectLibraries)
    local built = PGU.Try("Drawing the cards", function()
        CreateWindow()
        PGU.Layout()
    end)
    if built then
        EM:RegisterForUpdate(PGU.name .. "Tick", TICK_MS, Tick)
        EM:RegisterForEvent(PGU.name .. "Resize", EVENT_SCREEN_RESIZED, function() PGU.Try("Resizing", PGU.Layout) end)
        PGU.Try("Move mode", PGU.InitMover)
        PGU.Try("Settings menu", PGU.InitSettings)
        PGU.Try("Crown and arrow", PGU.InitWorld)
    end
    PGU.CheckLibraries()

    -- The console shows no error window. Report errors that come from this add-on.
    EM:RegisterForEvent(PGU.name .. "Errors", EVENT_LUA_ERROR, function(_, text)
        if text and zo_strfind(text, "PixelGroupUlt/", 1, true) then PGU.Problem(zo_strsub(text, 1, 200)) end
    end)

    EM:RegisterForEvent(PGU.name .. "Ready", EVENT_PLAYER_ACTIVATED, function()
        EM:UnregisterForEvent(PGU.name .. "Ready", EVENT_PLAYER_ACTIVATED)
        PGU.playerReady = true
        PGU.ShowNotice()
    end)
end)
