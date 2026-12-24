local ME = AllinOne
local Trackers = {}
ME.Trackers = Trackers

--------------------------------------------------
-- Config
--------------------------------------------------
local CRUX_ID          = 184220
local WARMASK_ID       = 252050
local MARK_ID          = 252048

local CRUX_DURATION    = 30
local WARMASK_DURATION = 60

local BOX_GAP          = 6
local RING_PAD         = 10
local FRAME_PAD        = 14
local UPDATE_MS        = 100
local CRUX_FONT_SCALE  = 1.5

local ORANGE_THRESHOLD = 0.50
local RED_THRESHOLD    = 0.25

local RING_R, RING_G, RING_B = 0.2, 1.0, 0.2

local SUBMENU_ICON = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_buffsAndDebuffs.dds"

local MOVE_SPEED  = 500
local SCALE_SPEED = 10
local SIZE_MIN    = 18
local SIZE_MAX    = 60

Trackers.charDefaults = {
    trackersUseCharacter = true,
}

Trackers.defaults = {
    trackerPosX   = 900,
    trackerPosY   = 400,
    trackerSize   = 31,
    trackerLayout = "Vertical",
    trackerStretch = 100,
    showCrux      = false,
    showWarmask   = false,
}

Trackers.layoutChoices = {
    { name = "Vertical",   value = "Vertical"   },
    { name = "Horizontal", value = "Horizontal" },
}

Trackers.preview = false

local state = {
    crux    = { active = false, stacks = 0, beginTime = 0, endTime = 0 },
    warmask = { active = false, beginTime = 0, endTime = 0 },
}

local icons = {
    crux    = nil,
    warmask = nil,
}

local boxes       = {}
local entries     = {}
local entryPool   = {}
local numberFonts = {}
local cruxFonts   = {}
local previewStart = 0
local ticking      = false

local function Sampling()
    return Trackers.preview == true or Trackers.moving == true or ME.placing == true
end

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function CharLayout()
    local cv = ME.charVariables
    if not cv then return nil end
    if type(cv.trackerCharLayout) ~= "table" then cv.trackerCharLayout = {} end
    local layout = cv.trackerCharLayout
    if not layout.seeded then
        local account = ME.savedVariables
        for key, value in pairs(Trackers.defaults) do
            local current = account and account[key]
            if current == nil then current = value end
            layout[key] = current
        end
        layout.seeded = true
    end
    return layout
end

function Trackers:UsesCharacterSettings()
    return ME.charVariables ~= nil and ME.charVariables.trackersUseCharacter == true
end

local function SV()
    if Trackers:UsesCharacterSettings() then
        return CharLayout() or ME.savedVariables
    end
    return ME.savedVariables
end

local function LayoutTip()
    if Trackers:UsesCharacterSettings() then return ME.SAVED_CHARACTER_TIP end
    return ME.SAVED_ACCOUNT_TIP
end

function Trackers:SetUseCharacterSettings(value)
    local cv = ME.charVariables
    if not cv then return end
    value = value == true
    if (cv.trackersUseCharacter == true) == value then return end
    cv.trackersUseCharacter = value
    self:ApplyPosition()
    self:RefreshDisplay()
    local panel = ME.settingsPanel
    if panel and panel.Refresh then panel:Refresh() end
end

local function GetTimerColor(remaining, totalDuration)
    if totalDuration <= 0 then
        return 0.2, 1.0, 0.2
    end

    local pct = remaining / totalDuration

    if pct <= RED_THRESHOLD then
        return 1.0, 0.2, 0.2
    elseif pct <= ORANGE_THRESHOLD then
        return 1.0, 0.55, 0.0
    end
    return 0.2, 1.0, 0.2
end

local function GetTimerText(remaining)
    local tenths = math.floor(remaining * 10)
    if tenths < 0 then tenths = 0 end

    return LibUser562.CachedText("%.1f", tenths / 10)
end

local function GetNumberFont(iconSize)
    local font = numberFonts[iconSize]
    if not font then
        font = string.format(
            "EsoUI/Common/Fonts/univers67.otf|%d|outline",
            math.max(12, math.floor(iconSize * 0.5))
        )
        numberFonts[iconSize] = font
    end
    return font
end

local function GetCruxFont(iconSize)
    local font = cruxFonts[iconSize]
    if not font then
        font = string.format(
            "EsoUI/Common/Fonts/univers67.otf|%d|outline",
            math.max(12, math.floor(iconSize * 0.5 * CRUX_FONT_SCALE))
        )
        cruxFonts[iconSize] = font
    end
    return font
end

local function GetIconSize(size)
    return math.floor(size * 1.60)
end

local function ValidIcon(path)
    return type(path) == "string" and path ~= "" and path ~= "/esoui/art/icons/icon_missing.dds"
end

local function ResolveIcons()
    if not ValidIcon(icons.crux) then
        icons.crux = GetAbilityIcon(CRUX_ID)
    end
    if not ValidIcon(icons.warmask) then
        local markIcon = GetAbilityIcon(MARK_ID)
        if ValidIcon(markIcon) then
            icons.warmask = markIcon
        else
            icons.warmask = GetAbilityIcon(WARMASK_ID)
        end
    end
end

--------------------------------------------------
-- Panel
--------------------------------------------------
function Trackers:ApplyPosition()
    self.panel:ClearAnchors()
    self.panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, SV().trackerPosX, SV().trackerPosY)
    ME:ApplyStretch(self.panel, SV().trackerStretch)
end

function Trackers:CreatePanel()
    self.panel = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_TrackerPanel")
    self.panel:SetClampedToScreen(true)
    self.panel:SetDrawLayer(DL_BACKGROUND)
    self.panel:SetDrawTier(DT_LOW)
    self.panel:SetDrawLevel(1)
    self.panel:SetHidden(true)
    self:ApplyPosition()

    for i = 1, 2 do
        local box = WINDOW_MANAGER:CreateControlFromVirtual(
            "AllinOne_TrackerBox" .. i,
            self.panel,
            "AllinOne_TrackerBox"
        )
        box.frame  = box:GetNamedChild("Frame")
        box.radial = box:GetNamedChild("Radial")
        box.inner  = box:GetNamedChild("Inner")
        box.icon   = box:GetNamedChild("Icon")
        box.number = box:GetNamedChild("Number")
        box.cdKey    = nil
        box.cdStamp  = nil
        box.cdExpire = 0
        box:SetHidden(true)
        boxes[i] = box
    end
end

local function SizeBox(box, iconSize)
    local frameSize = iconSize + FRAME_PAD

    if box.sizedFor ~= iconSize then
        local ringSize = iconSize + RING_PAD

        box:SetDimensions(frameSize, frameSize)
        box.frame:SetDimensions(frameSize, frameSize)
        box.radial:SetDimensions(ringSize, ringSize)
        box.inner:SetDimensions(iconSize, iconSize)
        box.icon:SetDimensions(iconSize, iconSize)
        box.number:SetDimensions(iconSize, iconSize)

        box.sizedFor = iconSize
        box.fontKind = nil
    end

    return frameSize
end

--------------------------------------------------
-- Entries
--------------------------------------------------
local function AcquireEntry()
    local pooled = #entryPool
    if pooled > 0 then
        local entry = entryPool[pooled]
        entryPool[pooled] = nil
        return entry
    end
    return {}
end

local function ClearEntries()
    for i = #entries, 1, -1 do
        entryPool[#entryPool + 1] = entries[i]
        entries[i] = nil
    end
end

local function AddCruxEntry(now)
    local entry
    if Sampling() then
        local cycle = (now - previewStart) % CRUX_DURATION
        entry = AcquireEntry()
        entry.key       = "crux"
        entry.remaining = CRUX_DURATION - cycle
        entry.total     = CRUX_DURATION
        entry.stamp     = math.floor((now - previewStart) / CRUX_DURATION)
        entry.stacks    = 3
    else
        local s = state.crux
        if not s.active or s.stacks <= 0 then return end
        local remaining = s.endTime - now
        if remaining <= 0 then return end
        entry = AcquireEntry()
        entry.key       = "crux"
        entry.remaining = remaining
        entry.total     = math.max(s.endTime - s.beginTime, remaining)
        entry.stamp     = s.endTime
        entry.stacks    = s.stacks
    end
    entries[#entries + 1] = entry
end

local function AddWarmaskEntry(now)
    local entry
    if Sampling() then
        local cycle = (now - previewStart + 18) % WARMASK_DURATION
        entry = AcquireEntry()
        entry.key       = "warmask"
        entry.remaining = WARMASK_DURATION - cycle
        entry.total     = WARMASK_DURATION
        entry.stamp     = math.floor((now - previewStart + 18) / WARMASK_DURATION)
        entry.stacks    = nil
    else
        local s = state.warmask
        if not s.active then return end
        local remaining = s.endTime - now
        if remaining <= 0 then return end
        entry = AcquireEntry()
        entry.key       = "warmask"
        entry.remaining = remaining
        entry.total     = math.max(s.endTime - s.beginTime, remaining)
        entry.stamp     = s.endTime
        entry.stacks    = nil
    end
    entries[#entries + 1] = entry
end

local function BuildEntries(now)
    ClearEntries()

    local sv = SV()
    local sampling = Sampling()
    if sv.showCrux or sampling then AddCruxEntry(now) end
    if sv.showWarmask or sampling then AddWarmaskEntry(now) end

    return entries
end

--------------------------------------------------
-- Refresh Display
--------------------------------------------------
function Trackers:RefreshDisplay()
    if not self.panel then return end

    if self.sceneHidden then
        self.panel:SetHidden(true)
        self:SetTicking(false)
        return
    end

    local now = GetGameTimeSeconds()
    local list = BuildEntries(now)

    local sv = SV()
    local horizontal = sv.trackerLayout == "Horizontal"
    local iconSize = GetIconSize(sv.trackerSize)

    local offset = 0
    local frameSize = iconSize + FRAME_PAD
    local visible = 0

    for i, box in ipairs(boxes) do
        local entry = list[i]
        if entry then
            frameSize = SizeBox(box, iconSize)

            if box.placedAt ~= offset or box.placedHorizontal ~= horizontal then
                box.placedAt, box.placedHorizontal = offset, horizontal
                box:ClearAnchors()
                if horizontal then
                    box:SetAnchor(TOPLEFT, self.panel, TOPLEFT, offset, 0)
                else
                    box:SetAnchor(TOPLEFT, self.panel, TOPLEFT, 0, offset)
                end
            end

            local icon = icons[entry.key]
            if box.iconPath ~= icon then
                box.iconPath = icon
                if ValidIcon(icon) then
                    box.icon:SetTexture(icon)
                    box.icon:SetHidden(false)
                else
                    box.icon:SetHidden(true)
                end
            end

            if box.cdKey ~= entry.key or box.cdStamp ~= entry.stamp or now >= box.cdExpire then
                box.cdKey    = entry.key
                box.cdStamp  = entry.stamp
                box.cdExpire = now + math.max(entry.remaining, 0)
                box.radial:SetFillColor(RING_R, RING_G, RING_B, 1)
                box.radial:StartCooldown(
                    math.max(entry.remaining, 0) * 1000,
                    entry.total * 1000,
                    CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_UNTIL, false
                )
            end

            local fontKind = entry.stacks and "crux" or "timer"
            if box.fontKind ~= fontKind then
                if entry.stacks then
                    box.number:SetFont(GetCruxFont(iconSize))
                    box.number:SetVerticalAlignment(TEXT_ALIGN_CENTER)
                else
                    box.number:SetFont(GetNumberFont(iconSize))
                    box.number:SetVerticalAlignment(TEXT_ALIGN_BOTTOM)
                end
                box.fontKind = fontKind
            end

            if entry.stacks then
                box.number:SetText(tostring(entry.stacks))
                box.number:SetColor(1, 1, 1, 1)
            else
                box.number:SetText(GetTimerText(entry.remaining))
                local r, g, b = GetTimerColor(entry.remaining, entry.total)
                box.number:SetColor(r, g, b, 1)
            end

            box:SetHidden(false)
            visible = visible + 1
            offset = offset + frameSize + BOX_GAP
        else
            box.cdKey    = nil
            box.cdStamp  = nil
            box.cdExpire = 0
            box:SetHidden(true)
        end
    end

    if visible > 0 then
        local length = offset - BOX_GAP
        if horizontal then
            self.panel:SetDimensions(length, frameSize)
        else
            self.panel:SetDimensions(frameSize, length)
        end
        self.panel:SetHidden(false)
    else
        self.panel:SetHidden(true)
    end
    self:SetTicking(visible > 0)
end

function Trackers:SetTicking(want)
    if want == ticking then return end
    ticking = want
    if want then
        EVENT_MANAGER:RegisterForUpdate(ME.name .. "_Trackers", UPDATE_MS, function() Trackers:RefreshDisplay() end)
    else
        EVENT_MANAGER:UnregisterForUpdate(ME.name .. "_Trackers")
    end
end

function Trackers:StartSample()
    previewStart = GetGameTimeSeconds()
    ResolveIcons()
end

function Trackers:SetPreview(value)
    value = value == true
    if value and not Sampling() then self:StartSample() end
    self.preview = value
    self:RefreshDisplay()
end

function Trackers:OnPlacing(placing)
    if placing and not self.preview and not self.moving then self:StartSample() end
    self:RefreshDisplay()
end

--------------------------------------------------
-- Move
--------------------------------------------------
function Trackers:StartMove()
    if self.moving then return end
    self.moving = true
    local started = LibUser562:StartMove({
        controls    = { self.panel },
        moveSpeed   = MOVE_SPEED,
        scaleSpeed  = SCALE_SPEED,
        sizeMin     = SIZE_MIN,
        sizeMax     = SIZE_MAX,
        defaults    = {
            x    = self.defaults.trackerPosX,
            y    = self.defaults.trackerPosY,
            size = self.defaults.trackerSize,
        },
        getPosition = function() return SV().trackerPosX, SV().trackerPosY end,
        setPosition = function(x, y)
            local sv = SV()
            sv.trackerPosX, sv.trackerPosY = x, y
            Trackers:ApplyPosition()
        end,
        getSize    = function() return SV().trackerSize end,
        setSize    = function(size)
            SV().trackerSize = size
            Trackers:RefreshDisplay()
        end,
        getStretch = function() return SV().trackerStretch or 100 end,
        setStretch = function(percent)
            SV().trackerStretch = percent
            ME:ApplyStretch(Trackers.panel, percent)
        end,
        onShow = function()
            if not Trackers.preview then Trackers:StartSample() end
            ME:SetPlacing(true)
            Trackers:RefreshDisplay()
        end,
        onHide = function()
            Trackers.moving = false
            ME:SetPlacing(false)
            Trackers:RefreshDisplay()
        end,
    })
    if not started then self.moving = false end
end

--------------------------------------------------
-- Effect Tracking
--------------------------------------------------
local function OnCruxChanged(eventCode, changeType, effectSlot, effectName,
    unitTag, beginTime, endTime, stackCount, iconName)

    local s = state.crux

    if changeType == EFFECT_RESULT_FADED then
        s.active = false
        s.stacks = 0
        Trackers:RefreshDisplay()
        return
    end

    s.active    = true
    s.stacks    = stackCount or 1
    s.beginTime = beginTime
    s.endTime   = (endTime and endTime > 0) and endTime or (GetGameTimeSeconds() + CRUX_DURATION)

    if ValidIcon(iconName) then icons.crux = iconName end
    Trackers:RefreshDisplay()
end

local function OnWarmaskChanged(eventCode, changeType, effectSlot, effectName,
    unitTag, beginTime, endTime, stackCount, iconName)

    local s = state.warmask

    if changeType == EFFECT_RESULT_FADED then
        s.active = false
        Trackers:RefreshDisplay()
        return
    end

    s.active    = true
    s.beginTime = beginTime
    s.endTime   = (endTime and endTime > 0) and endTime or (GetGameTimeSeconds() + WARMASK_DURATION)
    Trackers:RefreshDisplay()
end

function Trackers:ScanExistingEffects()
    state.crux.active    = false
    state.crux.stacks    = 0
    state.warmask.active = false

    local now = GetGameTimeSeconds()

    for i = 1, GetNumBuffs("player") do
        local _, startTime, endTime, _, stackCount, iconName,
              _, _, _, _, abilityId = GetUnitBuffInfo("player", i)

        if abilityId == CRUX_ID then
            state.crux.active    = true
            state.crux.stacks    = stackCount or 1
            state.crux.beginTime = startTime
            state.crux.endTime   = (endTime and endTime > 0) and endTime or (now + CRUX_DURATION)
            if ValidIcon(iconName) then icons.crux = iconName end
        elseif abilityId == WARMASK_ID then
            state.warmask.active    = true
            state.warmask.beginTime = startTime
            state.warmask.endTime   = (endTime and endTime > 0) and endTime or (now + WARMASK_DURATION)
        end
    end
end

function Trackers:RegisterEffects()
    EVENT_MANAGER:RegisterForEvent(ME.name .. "_Crux", EVENT_EFFECT_CHANGED, OnCruxChanged)
    EVENT_MANAGER:AddFilterForEvent(ME.name .. "_Crux", EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_ABILITY_ID, CRUX_ID,
        REGISTER_FILTER_UNIT_TAG, "player")

    EVENT_MANAGER:RegisterForEvent(ME.name .. "_Warmask", EVENT_EFFECT_CHANGED, OnWarmaskChanged)
    EVENT_MANAGER:AddFilterForEvent(ME.name .. "_Warmask", EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_ABILITY_ID, WARMASK_ID,
        REGISTER_FILTER_UNIT_TAG, "player")
end

--------------------------------------------------
-- Scene Handling
--------------------------------------------------
function Trackers:InitializeSceneHiding()
    local function OnSceneStateChange(oldState, newState)
        if newState == SCENE_SHOWING then
            Trackers.sceneHidden = true
            Trackers.panel:SetHidden(true)
        elseif newState == SCENE_HIDDEN then
            Trackers.sceneHidden = false
            Trackers:RefreshDisplay()
        end
    end

    local sceneNames = { "worldMap", "gameMenuInGame" }
    for i = 1, #sceneNames do
        local scene = SCENE_MANAGER:GetScene(sceneNames[i])
        if scene then
            scene:RegisterCallback("StateChange", OnSceneStateChange)
        end
    end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function Trackers:GetPreviewControls()
    if self.panel then return { self.panel } end
    return {}
end

function Trackers:GetOptions()
    local defaults = self.defaults

    return {
        {
            type    = "submenu",
            name    = "Trackers",
            icon    = SUBMENU_ICON,
            tooltip = function()
                ResolveIcons()
                local crux = ValidIcon(icons.crux) and ME:Icon(icons.crux) or ""
                local warmask = ValidIcon(icons.warmask) and ME:Icon(icons.warmask) or ""
                return "Shows timers on screen for:\n" .. ME:Bullets({ crux .. "Your Crux, for Arcanists", warmask .. "Your Huntsman's Warmask mark" })
                    .. "\n\n" .. LayoutTip()
            end,
            options = {
                {
                    type    = "toggle",
                    name    = "Character Settings",
                    default = Trackers.charDefaults.trackersUseCharacter,
                    tooltip = AllinOne.CHARACTER_SETTINGS_TIP .. "\n\n" .. AllinOne:DefaultTip("On"),
                    getFunc = function() return Trackers:UsesCharacterSettings() end,
                    setFunc = function(val) Trackers:SetUseCharacterSettings(val) end,
                },
                {
                    type    = "toggle",
                    name    = "Preview",
                    tooltip = AllinOne:PreviewTip("your trackers"),
                    getFunc = function() return Trackers.preview end,
                    setFunc = function(val) Trackers:SetPreview(val) end,
                },
                {
                    type       = "button",
                    name       = "Move / Scale",
                    buttonText = "Move / Scale",
                    tooltip    = AllinOne:MoveTip(),
                    func       = function() Trackers:StartMove() end,
                },
                {
                    type    = "toggle",
                    name    = "Crux",
                    preset  = "YES_NO",
                    default = defaults.showCrux,
                    tooltip = "Shows how many Crux you have and how long they last. For Arcanists.\n\n" .. ME:DefaultTip("No"),
                    sampleIcon = function()
                        ResolveIcons()
                        if ValidIcon(icons.crux) then return icons.crux, 96 end
                    end,
                    getFunc = function() return SV().showCrux end,
                    setFunc = function(val)
                        SV().showCrux = val
                        Trackers:RefreshDisplay()
                    end,
                },
                {
                    type    = "toggle",
                    name    = "Huntsman's Warmask",
                    preset  = "YES_NO",
                    default = defaults.showWarmask,
                    tooltip = "Shows how long the mark from your Huntsman's Warmask has left.\n\n" .. ME:DefaultTip("No"),
                    sampleIcon = function()
                        ResolveIcons()
                        if ValidIcon(icons.warmask) then return icons.warmask, 96 end
                    end,
                    getFunc = function() return SV().showWarmask end,
                    setFunc = function(val)
                        SV().showWarmask = val
                        Trackers:RefreshDisplay()
                    end,
                },
                {
                    type    = "dropdown",
                    name    = "Layout",
                    choices = Trackers.layoutChoices,
                    default = defaults.trackerLayout,
                    tooltip = "How your trackers line up when more than one is on:\n" .. ME:Bullets({
                        "Vertical: stacked in a column",
                        "Horizontal: side by side in a row",
                    }) .. "\n\n" .. ME:DefaultTip("Vertical"),
                    details = function()
                        local sv = SV()
                        ResolveIcons()
                        local shown = {}
                        if sv.showCrux and ValidIcon(icons.crux) then
                            shown[#shown + 1] = zo_iconFormat(icons.crux, 48, 48)
                        end
                        if sv.showWarmask and ValidIcon(icons.warmask) then
                            shown[#shown + 1] = zo_iconFormat(icons.warmask, 48, 48)
                        end
                        if #shown == 0 then
                            return "Turn on " .. ME:TipName("Crux") .. " or " .. ME:TipName("Huntsman's Warmask") .. " to see it here."
                        end
                        if sv.trackerLayout == "Horizontal" then
                            return table.concat(shown, "  ")
                        end
                        return table.concat(shown, "\n")
                    end,
                    getFunc = function() return SV().trackerLayout end,
                    setFunc = function(val)
                        SV().trackerLayout = val
                        Trackers:RefreshDisplay()
                    end,
                },
            },
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function Trackers:Init()
    ResolveIcons()
    self:CreatePanel()
    self:InitializeSceneHiding()
    self:RegisterEffects()
    self:RefreshDisplay()
end

function Trackers:OnSettingsState(newState)
    if newState == SCENE_HIDDEN and self.preview then
        self:SetPreview(false)
    end
end

function Trackers:OnPlayerActivated()
    ResolveIcons()
    self:ScanExistingEffects()
    self:RefreshDisplay()
end

function Trackers:ResetSkipKeys()
    local keys = {}
    if self:UsesCharacterSettings() then
        for key in pairs(self.defaults) do keys[#keys + 1] = key end
    end
    return keys
end

function Trackers:OnReset()
    self.preview = false
    if self:UsesCharacterSettings() then
        local layout = CharLayout()
        if layout then
            for key, value in pairs(self.defaults) do
                layout[key] = value
            end
        end
    end
    self:ApplyPosition()
    self:RefreshDisplay()
end

Trackers.charTables = { "trackerCharLayout" }

ME:RegisterFeature(Trackers)
