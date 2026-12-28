local ME = AllinOne
local GF = ME.GroupFinder
local Shared = GF.share

--------------------------------------------------
-- Monitor Button
--------------------------------------------------
local function MonitorKeybind()
    local descriptor = {
        alignment           = KEYBIND_STRIP_ALIGN_LEFT,
        keybind             = "UI_SHORTCUT_RIGHT_STICK",
        sound               = SOUNDS.GAMEPAD_MENU_FORWARD,
        allInOneGroupFinder = true,
    }
    descriptor.name = function()
        if Shared.IsOn() then return "Stop Monitor" end
        return "Monitor"
    end
    descriptor.callback = function()
        if Shared.IsOn() then
            GF:SetEnabled(false)
        else
            GF:EnableFromGroupFinder()
        end
        if KEYBIND_STRIP.UpdateKeybindButton then KEYBIND_STRIP:UpdateKeybindButton(descriptor) end
    end
    return descriptor
end

local function RebuildGroup(descriptor, change)
    local wasActive = KEYBIND_STRIP.HasKeybindButtonGroup and KEYBIND_STRIP:HasKeybindButtonGroup(descriptor)
    if wasActive then KEYBIND_STRIP:RemoveKeybindButtonGroup(descriptor) end
    change()
    if wasActive then KEYBIND_STRIP:AddKeybindButtonGroup(descriptor) end
end

local function AddOuterKeybind(groupFinder)
    local descriptor = groupFinder and groupFinder.keybindStripDescriptor
    if not descriptor then return end
    for _, keybind in ipairs(descriptor) do
        if keybind.allInOneGroupFinder then return end
    end
    RebuildGroup(descriptor, function()
        local keybind = MonitorKeybind()
        keybind.visible = function()
            return ZO_GROUP_FINDER_MODES ~= nil and groupFinder.mode == ZO_GROUP_FINDER_MODES.SEARCH
        end
        descriptor[#descriptor + 1] = keybind
    end)
end

local function AddResultsKeybind(resultsList)
    if not resultsList or resultsList.allInOneGroupFinder then return end
    local areas = { resultsList.panelFocalArea, resultsList.filtersFocalArea, resultsList.appliedToListingArea }
    local shown = {}
    for _, area in ipairs(areas) do
        local descriptor = area and area.keybindDescriptor
        if descriptor and KEYBIND_STRIP.HasKeybindButtonGroup and KEYBIND_STRIP:HasKeybindButtonGroup(descriptor) then
            shown[#shown + 1] = descriptor
            KEYBIND_STRIP:RemoveKeybindButtonGroup(descriptor)
        end
    end
    for _, area in ipairs(areas) do
        local descriptor = area and area.keybindDescriptor
        if descriptor then
            for _, keybind in ipairs(descriptor) do
                if keybind.keybind == "UI_SHORTCUT_RIGHT_STICK" then keybind.keybind = "UI_SHORTCUT_LEFT_STICK" end
            end
        end
    end
    if resultsList.AddUniversalKeybind then resultsList:AddUniversalKeybind(MonitorKeybind()) end
    resultsList.allInOneGroupFinder = true
    for _, descriptor in ipairs(shown) do
        KEYBIND_STRIP:AddKeybindButtonGroup(descriptor)
    end
end

function Shared.InstallKeybinds()
    AddOuterKeybind(rawget(_G, "GROUP_FINDER_GAMEPAD"))
    local resultsScreen = rawget(_G, "GROUP_FINDER_SEARCH_RESULTS_LIST_SCREEN_GAMEPAD")
    AddResultsKeybind(resultsScreen and resultsScreen.resultsList)
    if Shared.hooksInstalled then return end
    Shared.hooksInstalled = true
    if ZO_GroupFinder_Gamepad then
        SecurePostHook(ZO_GroupFinder_Gamepad, "InitializeControls", AddOuterKeybind)
    end
    if ZO_GroupFinder_SearchResultsList_Gamepad then
        SecurePostHook(ZO_GroupFinder_SearchResultsList_Gamepad, "InitializeKeybinds", AddResultsKeybind)
    end
end

--------------------------------------------------
-- Panel
--------------------------------------------------
local function CreateLabel(parent, align)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetDrawLevel(6)
    return label
end

function GF:CreatePanel()
    local panel = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_GroupFinderPanel")
    panel:SetDrawLayer(DL_BACKGROUND)
    panel:SetDrawTier(DT_LOW)
    panel:SetDrawLevel(1)
    panel:SetMouseEnabled(false)
    panel:SetDimensions(10, 10)
    panel:SetHidden(true)
    self.panel = panel

    local frame = WINDOW_MANAGER:CreateControl("AllinOne_GroupFinderFrame", panel, CT_CONTROL)
    frame:SetAnchor(TOP, panel, TOP, 0, 0)
    self.frame = frame

    local box = ME:CreateScreenBox("AllinOne_GroupFinderBox", frame, 0)
    box.control:SetAnchorFill(frame)
    self.box = box

    self.title = CreateLabel(frame)
    self.count = CreateLabel(frame, TEXT_ALIGN_RIGHT)
    self.status = CreateLabel(frame)
    self.empty = CreateLabel(frame, TEXT_ALIGN_CENTER)

    local divider = WINDOW_MANAGER:CreateControl(nil, frame, CT_TEXTURE)
    divider:SetTexture(Shared.WHITE_TEXTURE)
    divider:SetDrawLevel(2)
    self.divider = divider
end

function GF:EnsurePanel()
    if self.panel then return end
    self:CreatePanel()
    ME:RaiseNewPreview(self)
    self:ApplyPosition()
end

local function GetRowControl(index)
    if Shared.rowControls[index] then return Shared.rowControls[index] end
    local frame = GF.frame
    local row = {}
    row.control = WINDOW_MANAGER:CreateControl(nil, frame, CT_CONTROL)
    row.box = ME:CreateScreenBox("AllinOne_GroupFinderRow" .. index, row.control, 3)
    row.box.control:SetAnchorFill(row.control)
    row.box:SetCorner(Shared.ROW_CORNER)
    if row.box.SetGlow then row.box:SetGlow(0) end
    row.eyebrow = CreateLabel(row.control)
    row.activity = CreateLabel(row.control)
    row.details = CreateLabel(row.control)
    row.population = CreateLabel(row.control, TEXT_ALIGN_RIGHT)
    row.newBadge = CreateLabel(row.control, TEXT_ALIGN_RIGHT)
    Shared.rowControls[index] = row
    return row
end

local function HideRows(first)
    for i = first, #Shared.rowControls do Shared.rowControls[i].control:SetHidden(true) end
end

local function RowAccent(data)
    if data.isAlarm then return Shared.ALARM_COLOR end
    if data.isVeteran then return Shared.VETERAN_COLOR end
    if data.primary ~= "" then return Shared.AccentColor() end
    return Shared.OTHER_COLOR
end

local function ChampionText(cp)
    cp = zo_floor(tonumber(cp) or 0)
    if cp <= 0 then return "" end
    local icon = ""
    if ZO_GetChampionIconMarkupStringInheritColor then
        icon = ZO_GetChampionIconMarkupStringInheritColor("100%")
    elseif ZO_GetChampionIconMarkupString then
        icon = ZO_GetChampionIconMarkupString("100%")
    end
    return icon .. cp
end

local ROW_ALPHA = 0.07

local function RenderRow(row, data, width, y)
    local accent = RowAccent(data)
    row.control:ClearAnchors()
    row.control:SetAnchor(TOPLEFT, GF.frame, TOPLEFT, Shared.PADDING, y)
    row.control:SetDimensions(width - Shared.PADDING * 2, Shared.ROW_HEIGHT)
    if data.isAlarm then
        row.box:SetFillColor(0.46, 0.025, 0.025, 0.92)
        row.box:SetEdgeColor(Shared.ALARM_COLOR[1], Shared.ALARM_COLOR[2], Shared.ALARM_COLOR[3], 0.9)
    else
        if row.box.SetGlow and Shared.SV().groupFinderBackground then
            row.box:SetFillColor(1, 1, 1, ROW_ALPHA)
        else
            row.box:SetFillColor(0.035, 0.075, 0.11, 0.78)
        end
        ME:ClearScreenEdge(row.box, accent[1], accent[2], accent[3], 0.55)
    end

    local inner = width - Shared.PADDING * 2 - 24
    local eyebrow = Shared.Upper(data.categoryText)
    local primary = Shared.Upper(data.primary):gsub("^%s+", ""):gsub("%s+$", "")
    if primary ~= "" and primary ~= eyebrow then
        local cp = ChampionText(data.minimumChampionPoints)
        if cp ~= "" then primary = primary .. "  •  " .. cp end
        eyebrow = eyebrow .. "  •  " .. primary
    end
    row.eyebrow:SetFont(Shared.Font(-9))
    row.eyebrow:SetText(eyebrow)
    row.eyebrow:SetColor(accent[1], accent[2], accent[3], 0.92)
    row.eyebrow:ClearAnchors()
    row.eyebrow:SetAnchor(TOPLEFT, row.control, TOPLEFT, 14, 4)
    row.eyebrow:SetDimensions(inner - 76, 18)

    local shownTitle = data.preferActivityTitle and data.activity or (data.title ~= "" and data.title or data.activity)
    local textWidth = inner - (data.supportsRoles and (Shared.ROLE_WIDTH + 8) or 0)
    row.activity:SetFont(Shared.Font(0))
    row.activity:SetText(shownTitle)
    row.activity:SetColor(Shared.TEXT_COLOR[1], Shared.TEXT_COLOR[2], Shared.TEXT_COLOR[3], 1)
    row.activity:ClearAnchors()
    row.activity:SetAnchor(TOPLEFT, row.control, TOPLEFT, 14, 20)
    row.activity:SetDimensions(textWidth, 28)

    local details = ""
    if data.description ~= "" then
        details = data.description
    elseif data.preferActivityTitle and data.title ~= "" and data.title ~= shownTitle then
        details = data.title
    elseif data.title ~= "" and data.activity ~= data.title then
        details = data.activity
    end
    if data.leader and data.leader ~= "" then
        local leader = data.leader
        local cp = ChampionText(data.leaderChampionPoints)
        if cp ~= "" then leader = leader .. " " .. cp end
        details = details ~= "" and (leader .. " · " .. details) or leader
    end
    row.details:SetFont(Shared.Font(-8))
    row.details:SetText(details)
    row.details:SetColor(Shared.TEXT_COLOR[1], Shared.TEXT_COLOR[2], Shared.TEXT_COLOR[3], 0.66)
    row.details:ClearAnchors()
    row.details:SetAnchor(BOTTOMLEFT, row.control, BOTTOMLEFT, 14, -5)
    row.details:SetDimensions(textWidth, 20)

    row.population:SetFont(Shared.Font(-7))
    row.population:SetText(data.roleText or "")
    row.population:SetColor(Shared.TEXT_COLOR[1], Shared.TEXT_COLOR[2], Shared.TEXT_COLOR[3], 0.88)
    row.population:ClearAnchors()
    row.population:SetAnchor(RIGHT, row.control, RIGHT, -10, 1)
    row.population:SetDimensions(Shared.ROLE_WIDTH, 26)
    row.population:SetHidden(not data.supportsRoles)

    row.newBadge:SetFont(Shared.Font(-10))
    row.newBadge:SetText(data.isNew and "NEW" or "")
    row.newBadge:SetColor(Shared.NEW_COLOR[1], Shared.NEW_COLOR[2], Shared.NEW_COLOR[3], 1)
    row.newBadge:ClearAnchors()
    row.newBadge:SetAnchor(TOPRIGHT, row.control, TOPRIGHT, -10, 4)
    row.newBadge:SetDimensions(58, 18)
    row.control:SetHidden(false)
end

local function PreviewData()
    local list = {}
    for i = 1, #Shared.PREVIEW_ROWS do
        local data = Shared.PREVIEW_ROWS[i]
        local copy = {}
        for k, v in pairs(data) do copy[k] = v end
        if data.roles then copy.roleText = Shared.RoleText(data.roles.tank, data.roles.heal, data.roles.dps) end
        list[i] = copy
    end
    return list
end

local function ShowingPreview()
    return GF.preview or GF.moving
end

local PAUSED_R, PAUSED_G, PAUSED_B = 0.82, 0.57, 0.24
local BUSY_R, BUSY_G, BUSY_B       = 1, 0.67, 0.22
local LIVE_R, LIVE_G, LIVE_B       = 0.39, 0.92, 0.55

local function OwnListing()
    return HasGroupListingForUserType ~= nil and GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING ~= nil
        and HasGroupListingForUserType(GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING)
end

local function Countdown()
    if not (Shared.timerQueued and Shared.nextScanAt) then return "" end
    local seconds = zo_max(math.ceil((Shared.nextScanAt - Shared.Now()) / 1000), 0)
    return string.format("  •  %d:%02d", zo_floor(seconds / 60), seconds % 60)
end

function GF:StatusText()
    if ShowingPreview() then
        local accent = Shared.AccentColor()
        return "Preview", accent[1], accent[2], accent[3]
    elseif Shared.paused then
        return "Paused  •  Not here", PAUSED_R, PAUSED_G, PAUSED_B
    elseif Shared.CategoryCount() == 0 then
        return "Paused", PAUSED_R, PAUSED_G, PAUSED_B
    elseif OwnListing() then
        return "Paused  •  Listed", PAUSED_R, PAUSED_G, PAUSED_B
    elseif Shared.scanActive then
        if Shared.scanPhase == "monitor" then
            local task = Shared.scanTasks[Shared.taskIndex]
            if task then return "Checking " .. Shared.CategoryName(task.category) .. "...", BUSY_R, BUSY_G, BUSY_B end
        end
        return "Restoring your filters...", BUSY_R, BUSY_G, BUSY_B
    elseif (Shared.backoff or 0) > 0 then
        return "Retrying" .. Countdown(), BUSY_R, BUSY_G, BUSY_B
    elseif not Shared.completedScan then
        return "Starting" .. Countdown(), BUSY_R, BUSY_G, BUSY_B
    end
    return "Live" .. Countdown(), LIVE_R, LIVE_G, LIVE_B
end

function GF:EmptyText()
    if Shared.paused then
        return "The Group Finder can't be used here."
    elseif Shared.CategoryCount() == 0 then
        return "Pick at least one category."
    elseif OwnListing() then
        return "Paused while your group is listed."
    elseif Shared.scanActive and Shared.scanPhase ~= "monitor" then
        return "Restoring your filters..."
    elseif Shared.scanActive then
        return "Checking the Group Finder..."
    elseif (Shared.backoff or 0) > 0 then
        return "The Group Finder is slow right now. Trying again soon."
    elseif not Shared.completedScan then
        return "Checking the Group Finder soon..."
    end
    return "No matching groups found."
end

function GF:RefreshStatus()
    if not self.panel or self.panel:IsHidden() then return end
    local text, r, g, b = self:StatusText()
    self.status:SetText(Shared.Upper(text))
    self.status:SetColor(r, g, b, 0.92)
    if not self.empty:IsHidden() then self.empty:SetText(self:EmptyText()) end
end

function GF:ApplyBox()
    if not self.box then return end
    local sv = Shared.SV()
    local show = sv.groupFinderBackground == true
    self.box:SetHidden(not show)
    if not show then return end
    local opacity = tonumber(sv.groupFinderBackgroundOpacity) or Shared.DEFAULTS.groupFinderBackgroundOpacity
    ME:StyleScreenBox(self.box, opacity / 100, Shared.BOX_CORNER)
end

function GF:ApplyPosition()
    if not self.panel then return end
    local sv = Shared.SV()
    self.panel:ClearAnchors()
    self.panel:SetAnchor(TOP, GuiRoot, CENTER, sv.groupFinderPosX, sv.groupFinderPosY)
    ME:ApplyStretch(self.panel, Shared.SV().groupFinderStretch)
end

function GF:Render()
    if not self.panel then
        if not self:ShouldShow() then return end
        self:EnsurePanel()
    end
    if not self:ShouldShow() then
        self.panel:SetHidden(true)
        self:UpdateTicking()
        return
    end

    local sv = Shared.SV()
    local screenW, screenH = GuiRoot:GetDimensions()
    local scale = zo_clamp(tonumber(sv.groupFinderScale) or Shared.DEFAULTS.groupFinderScale, Shared.SCALE_MIN, Shared.SCALE_MAX) / 100
    local width = zo_min(zo_clamp(tonumber(sv.groupFinderWidth) or Shared.DEFAULTS.groupFinderWidth, Shared.WIDTH_MIN, Shared.WIDTH_MAX),
        zo_floor(screenW * 0.88 / scale))
    local available = zo_floor(screenH * 0.86 / scale) - Shared.HEADER_HEIGHT - Shared.PADDING * 2
    local screenRows = zo_max(zo_floor((available + Shared.ROW_GAP) / (Shared.ROW_HEIGHT + Shared.ROW_GAP)), 2)
    local data = ShowingPreview() and PreviewData() or Shared.rows
    local maxRows = zo_clamp(tonumber(sv.groupFinderRows) or Shared.DEFAULTS.groupFinderRows, Shared.ROWS_MIN, Shared.ROWS_MAX)
    local visible = zo_min(#data, maxRows, screenRows)
    local contentRows = zo_max(visible, 1)
    local height = Shared.PADDING + Shared.HEADER_HEIGHT + contentRows * Shared.ROW_HEIGHT + (contentRows - 1) * Shared.ROW_GAP + Shared.PADDING

    self.frame:SetScale(scale)
    self.frame:SetDimensions(width, height)
    self.panel:SetDimensions(width * scale, height * scale)
    self:ApplyBox()

    self.title:SetFont(Shared.Font(3))
    self.title:SetText("GROUP FINDER")
    local accent = Shared.AccentColor()
    self.title:SetColor(accent[1], accent[2], accent[3], 1)
    self.title:ClearAnchors()
    self.title:SetAnchor(TOPLEFT, self.frame, TOPLEFT, Shared.PADDING, Shared.PADDING + 2)
    self.title:SetDimensions(width * 0.58, 30)

    self.count:SetFont(Shared.Font(-8))
    self.count:SetText(#data == 1 and "1 listing" or (#data .. " listings"))
    self.count:SetColor(Shared.TEXT_COLOR[1], Shared.TEXT_COLOR[2], Shared.TEXT_COLOR[3], 0.62)
    self.count:ClearAnchors()
    self.count:SetAnchor(TOPRIGHT, self.frame, TOPRIGHT, -Shared.PADDING, Shared.PADDING + 5)
    self.count:SetDimensions(width * 0.46, 22)

    self.status:SetFont(Shared.Font(-10))
    self.status:ClearAnchors()
    self.status:SetAnchor(TOPLEFT, self.frame, TOPLEFT, Shared.PADDING, Shared.PADDING + 33)
    self.status:SetDimensions(width - Shared.PADDING * 2, 20)

    self.divider:SetColor(accent[1], accent[2], accent[3], 0.24)
    self.divider:ClearAnchors()
    self.divider:SetAnchor(TOPLEFT, self.frame, TOPLEFT, Shared.PADDING, Shared.PADDING + Shared.HEADER_HEIGHT - 7)
    self.divider:SetDimensions(width - Shared.PADDING * 2, 1)

    local top = Shared.PADDING + Shared.HEADER_HEIGHT
    if visible == 0 then
        self.empty:SetFont(Shared.Font(-3))
        self.empty:SetColor(Shared.TEXT_COLOR[1], Shared.TEXT_COLOR[2], Shared.TEXT_COLOR[3], 0.68)
        self.empty:ClearAnchors()
        self.empty:SetAnchor(TOP, self.frame, TOP, 0, top)
        self.empty:SetDimensions(width - Shared.PADDING * 2 - 24, Shared.ROW_HEIGHT)
        self.empty:SetHidden(false)
        self.empty:SetText(self:EmptyText())
        HideRows(1)
    else
        self.empty:SetHidden(true)
        for i = 1, visible do
            RenderRow(GetRowControl(i), data[i], width, top + (i - 1) * (Shared.ROW_HEIGHT + Shared.ROW_GAP))
        end
        HideRows(visible + 1)
    end

    self.panel:SetHidden(false)
    self:RefreshStatus()
    self:UpdateTicking()
end

function GF:QueueRender()
    if Shared.renderQueued or not (self.panel or Shared.IsOn()) then return end
    Shared.renderQueued = true
    zo_callLater(function()
        Shared.renderQueued = false
        GF:Render()
    end, 0)
end

function GF:QueueStatus()
    if Shared.renderQueued then return end
    zo_callLater(function()
        if not Shared.renderQueued then GF:RefreshStatus() end
    end, 0)
end

function GF:UpdateTicking()
    local tick = self.panel ~= nil and not self.panel:IsHidden()
    if tick == Shared.statusTicking then return end
    Shared.statusTicking = tick
    if tick then
        EVENT_MANAGER:RegisterForUpdate(Shared.STATUS_NAME, Shared.STATUS_MS, function() GF:RefreshStatus() end)
    else
        EVENT_MANAGER:UnregisterForUpdate(Shared.STATUS_NAME)
    end
end

--------------------------------------------------
-- Visibility
--------------------------------------------------
function GF:ShouldShow()
    if ShowingPreview() then return true end
    if not Shared.IsOn() then return false end
    if ME.placing == true then return true end
    return Shared.GAMEPLAY_SCENES[Shared.CurrentSceneName() or ""] == true
end

function GF:OnPlacing()
    self:QueueRender()
end

function GF:SetPreview(value)
    self.preview = value == true
    self:Render()
end

function GF:Refresh(immediate)
    if not Shared.ready then return end
    self:Activate(Shared.IsOn(), immediate)
    self:ApplyPosition()
    self:Render()
end

--------------------------------------------------
-- Move
--------------------------------------------------
function GF:StartMove()
    if self.moving then return end
    self.movePreview = self.preview
    self.moving = true
    self:EnsurePanel()
    local started = LibUser562:StartMove({
        controls    = { self.panel },
        moveSpeed   = Shared.MOVE_SPEED,
        scaleSpeed  = Shared.SCALE_SPEED,
        sizeMin     = Shared.SCALE_MIN,
        sizeMax     = Shared.SCALE_MAX,
        bounds      = function()
            local screenW, screenH = GuiRoot:GetDimensions()
            return -screenW / 2, screenW / 2, -screenH / 2, screenH / 2
        end,
        defaults    = {
            x    = Shared.DEFAULTS.groupFinderPosX,
            y    = Shared.DEFAULTS.groupFinderPosY,
            size = Shared.DEFAULTS.groupFinderScale,
        },
        getPosition = function() return Shared.SV().groupFinderPosX, Shared.SV().groupFinderPosY end,
        setPosition = function(x, y)
            local sv = Shared.SV()
            sv.groupFinderPosX, sv.groupFinderPosY = x, y
            GF:ApplyPosition()
        end,
        getSize    = function() return Shared.SV().groupFinderScale end,
        setSize    = function(size)
            Shared.SV().groupFinderScale = size
            GF:Render()
        end,
        getStretch = function() return Shared.SV().groupFinderStretch or 100 end,
        setStretch = function(percent)
            Shared.SV().groupFinderStretch = percent
            ME:ApplyStretch(GF.panel, percent)
        end,
        onShow = function()
            ME:SetPlacing(true)
            GF:Render()
        end,
        onHide = function()
            GF.moving = false
            ME:SetPlacing(false)
            if GF.movePreview then
                GF.movePreview = false
                GF:SetPreview(true)
            else
                GF:Render()
            end
        end,
    })
    if not started then self.moving = false end
end
