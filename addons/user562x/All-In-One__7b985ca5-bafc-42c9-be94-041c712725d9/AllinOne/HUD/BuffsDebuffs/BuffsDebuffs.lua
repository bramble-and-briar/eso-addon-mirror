local ME = AllinOne
local VerticalBuffsDebuffs = {}
ME.BuffsDebuffs = VerticalBuffsDebuffs
VerticalBuffsDebuffs.featureName = "Buffs & Debuffs"
VerticalBuffsDebuffs.share = {}
local Shared = VerticalBuffsDebuffs.share
VerticalBuffsDebuffs.name = ME.name .. "_BuffsDebuffs"
VerticalBuffsDebuffs.savedVariables = nil
VerticalBuffsDebuffs.previewBuffs = false
VerticalBuffsDebuffs.previewDebuffs = false

VerticalBuffsDebuffs.layoutDefaults = {
    buffPosX           = 680,
    buffPosY           = 600,
    debuffPosX         = 1470,
    debuffPosY         = 600,
    buffSize           = 31,
    debuffSize         = 31,
    showBuffs          = false,
    showDebuffs        = false,
    showBuffText       = true,
    showDebuffText     = true,
    buffCap            = 0,
    debuffCap          = 0,
    buffStretch        = 100,
    debuffStretch      = 100,
}

VerticalBuffsDebuffs.capChoices = {
    { name = "All", value = 0  },
    { name = "5",   value = 5  },
    { name = "10",  value = 10 },
    { name = "15",  value = 15 },
    { name = "20",  value = 20 },
}

Shared.activeBuffs   = {}
Shared.activeDebuffs = {}

Shared.buffBoxes   = {}
Shared.debuffBoxes = {}

Shared.boxCounter = 0

Shared.fontCache   = {}
Shared.numberFonts = {}
Shared.entryPool   = {}
Shared.buffList    = {}
Shared.debuffList  = {}
Shared.previewList = nil

Shared.SIDE_MARGIN    = 8
Shared.BOX_GAP        = 6
Shared.RING_PAD       = 10
Shared.FRAME_PAD      = 14
Shared.MAX_EFFECTS    = 30
Shared.SHOW_THRESHOLD = 60

Shared.NAME_SCALE     = 26 / 31

Shared.PERMANENT_MS   = 3600000

Shared.ICON_CATEGORY = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_buffsAndDebuffs.dds"


local SAVED_NAME     = "AllinOne_VerticalBuffsDebuffs"
local OLD_SAVED_NAME = "VerticalBuffsDebuffs_SavedVars"

Shared.OLD_ADDON_TIP = "Still have the VerticalBuffsDebuffs add-on installed?\n" .. ME:Bullets({
    "Log in once with this version so your settings copy over",
    "Then uninstall it",
}) .. "\n\n" .. ME:TipWarn("With both installed, your buffs and debuffs show twice.")

local MOVE_SPEED   = 500
local SCALE_SPEED  = 10
Shared.SIZE_MIN     = 18
Shared.SIZE_MAX     = 60
local GRID_STEP    = 60
local GRID_LINE    = 2
local GRID_ALPHA   = 0.12
local CENTER_ALPHA = 0.35


Shared.ORANGE_THRESHOLD = 0.50
Shared.RED_THRESHOLD    = 0.25

Shared.PREVIEW_EFFECTS = {
    { name = "Major Sorcery",   duration = 20, elapsed = 2,  icon = "/esoui/art/icons/ability_mage_022.dds" },
    { name = "Minor Brutality", duration = 20, elapsed = 8,  icon = "/esoui/art/icons/ability_warrior_003.dds" },
    { name = "Major Resolve",   duration = 20, elapsed = 12, icon = "/esoui/art/icons/ability_armor_002.dds" },
    { name = "Minor Endurance", duration = 20, elapsed = 16, icon = "/esoui/art/icons/ability_rogue_051.dds" },
    { name = "Major Fortitude", duration = 20, elapsed = 18, icon = "/esoui/art/icons/ability_healer_012.dds" },
}

--------------------------------------------------
-- EVENT_EFFECT_CHANGED Handler
--------------------------------------------------
function VerticalBuffsDebuffs:OnEffectChanged(eventCode, changeType, effectSlot, effectName,
    unitTag, beginTime, endTime, stackCount, iconName, buffType,
    effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceUnitType)

    if unitTag ~= "player" then return end

    local isPermanent   = (endTime == 0)
    local totalDuration = endTime - beginTime

    if changeType == EFFECT_RESULT_GAINED or changeType == EFFECT_RESULT_UPDATED then
        local entry = Shared.activeBuffs[effectSlot] or Shared.activeDebuffs[effectSlot] or {}
        entry.name          = effectName
        entry.icon          = iconName
        entry.endTime       = endTime
        entry.isPermanent   = isPermanent
        entry.totalDuration = totalDuration
        if effectType == BUFF_EFFECT_TYPE_DEBUFF then
            Shared.activeDebuffs[effectSlot] = entry
            Shared.activeBuffs[effectSlot]   = nil
        else
            Shared.activeBuffs[effectSlot]   = entry
            Shared.activeDebuffs[effectSlot] = nil
        end

    elseif changeType == EFFECT_RESULT_FADED then
        Shared.activeBuffs[effectSlot]   = nil
        Shared.activeDebuffs[effectSlot] = nil
    end
end

--------------------------------------------------
-- Initial Effect Scan
--------------------------------------------------
function VerticalBuffsDebuffs:ScanExistingEffects()
    local numEffects = GetNumBuffs("player")

    if numEffects > 0 then
        Shared.activeBuffs   = {}
        Shared.activeDebuffs = {}
    end

    for i = 1, numEffects do
        local name, startTime, endTime, buffSlot, stackCount, iconName, buffType, effectType =
            GetUnitBuffInfo("player", i)
        if name and name ~= "" then
            local isPermanent   = (endTime == 0)
            local totalDuration = endTime - startTime
            local entry = {
                name          = name,
                icon          = iconName,
                endTime       = endTime,
                isPermanent   = isPermanent,
                totalDuration = totalDuration,
            }
            local slot = buffSlot or i
            if effectType == BUFF_EFFECT_TYPE_DEBUFF then
                Shared.activeDebuffs[slot] = entry
                Shared.activeBuffs[slot]   = nil
            else
                Shared.activeBuffs[slot]   = entry
                Shared.activeDebuffs[slot] = nil
            end
        end
    end
end

--------------------------------------------------
-- Scene Handling
--------------------------------------------------
function VerticalBuffsDebuffs:InitializeSceneHiding()
    LibUser562:WatchHud(function() VerticalBuffsDebuffs:RefreshDisplay() end)
end

--------------------------------------------------
-- Profile
--------------------------------------------------
function VerticalBuffsDebuffs:GetAccountProfile()
    if not self.accountVars then
        self.accountVars = ZO_SavedVars:NewAccountWide(
            SAVED_NAME,
            2,
            nil,
            self.layoutDefaults
        )
    end
    return self.accountVars
end

function VerticalBuffsDebuffs:GetCharacterProfile()
    if not self.characterVars then
        self.characterVars = ZO_SavedVars:NewCharacterIdSettings(
            SAVED_NAME,
            2,
            nil,
            self.layoutDefaults
        )
    end
    return self.characterVars
end

function VerticalBuffsDebuffs:GetToggleVars()
    if not self.toggleVars then
        self.toggleVars = ZO_SavedVars:NewCharacterIdSettings(
            SAVED_NAME,
            2,
            "CharacterToggle",
            {}
        )
        if self.toggleVars.useCharacterSettings == nil then
            self.toggleVars.useCharacterSettings = self.profileVars and self.profileVars.useCharacterSettings == true
        end
    end
    return self.toggleVars
end

function VerticalBuffsDebuffs:UsesCharacterSettings()
    return self:GetToggleVars().useCharacterSettings == true
end

function VerticalBuffsDebuffs:SeedCharacterProfile(account, character)
    for key in pairs(self.layoutDefaults) do
        character[key] = account[key]
    end
    character.seeded = true
end

function VerticalBuffsDebuffs:MigrateProfile(sv)
    if sv.fontSize then
        sv.buffSize   = sv.fontSize
        sv.debuffSize = sv.fontSize
        sv.fontSize   = nil
    end
end

function VerticalBuffsDebuffs:LoadProfile()
    local account = self:GetAccountProfile()
    self:MigrateProfile(account)

    if self:UsesCharacterSettings() then
        local character = self:GetCharacterProfile()
        self:MigrateProfile(character)

        if not character.seeded then
            self:SeedCharacterProfile(account, character)
        end

        self.savedVariables = character
    else
        self.savedVariables = account
    end
end

function VerticalBuffsDebuffs:SetUseCharacterSettings(value)
    value = value == true
    local toggle = self:GetToggleVars()
    if (toggle.useCharacterSettings == true) == value then return end

    toggle.useCharacterSettings = value
    self:LoadProfile()

    self:ApplyBuffPosition()
    self:ApplyDebuffPosition()
    self:RefreshDisplay()

    local panel = ME.settingsPanel
    if panel and panel.Refresh then
        panel:Refresh()
    end
end

--------------------------------------------------
-- Grid
--------------------------------------------------
function VerticalBuffsDebuffs:ShowGrid(show)
    if not show then
        if self.grid then self.grid:SetHidden(true) end
        return
    end
    local screenW, screenH = GuiRoot:GetDimensions()
    if not self.grid then
        self.grid = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_BuffsDebuffsGrid")
        self.grid:SetDrawLayer(DL_BACKGROUND)
        self.grid:SetDrawTier(DT_MEDIUM)
        self.grid:SetAnchorFill(GuiRoot)
        self.gridLines = {}
    end
    if self.gridW ~= screenW or self.gridH ~= screenH then
        self.gridW, self.gridH = screenW, screenH
        for i = 1, #self.gridLines do self.gridLines[i]:SetHidden(true) end
        local count = 0
        local function Line(vertical, at, alpha)
            count = count + 1
            local line = self.gridLines[count]
            if not line then
                line = WINDOW_MANAGER:CreateControl("AllinOne_BuffsDebuffsGridLine" .. count, self.grid, CT_TEXTURE)
                self.gridLines[count] = line
            end
            line:ClearAnchors()
            if vertical then
                line:SetAnchor(TOPLEFT, self.grid, TOPLEFT, at - GRID_LINE / 2, 0)
                line:SetDimensions(GRID_LINE, screenH)
            else
                line:SetAnchor(TOPLEFT, self.grid, TOPLEFT, 0, at - GRID_LINE / 2)
                line:SetDimensions(screenW, GRID_LINE)
            end
            line:SetColor(1, 1, 1, alpha)
            line:SetHidden(false)
        end
        local centerX, centerY = math.floor(screenW / 2), math.floor(screenH / 2)
        Line(true, centerX, CENTER_ALPHA)
        Line(false, centerY, CENTER_ALPHA)
        for x = centerX - GRID_STEP, 0, -GRID_STEP do Line(true, x, GRID_ALPHA) end
        for x = centerX + GRID_STEP, screenW, GRID_STEP do Line(true, x, GRID_ALPHA) end
        for y = centerY - GRID_STEP, 0, -GRID_STEP do Line(false, y, GRID_ALPHA) end
        for y = centerY + GRID_STEP, screenH, GRID_STEP do Line(false, y, GRID_ALPHA) end
    end
    self.grid:SetHidden(false)
end

--------------------------------------------------
-- Move
--------------------------------------------------
local function MoveKeys(isDebuff)
    local prefix = isDebuff and "debuff" or "buff"
    return prefix .. "PosX", prefix .. "PosY", prefix .. "Size", prefix .. "Stretch"
end

function VerticalBuffsDebuffs:StartMove(isDebuff)
    if self.moving then return end
    self.moving = isDebuff and "debuff" or "buff"
    local posX, posY, size, stretch = MoveKeys(isDebuff)
    local panel = isDebuff and self.debuffPanel or self.buffPanel
    local function Apply()
        if isDebuff then self:ApplyDebuffPosition() else self:ApplyBuffPosition() end
    end
    local started = LibUser562:StartMove({
        controls    = { panel },
        moveSpeed   = MOVE_SPEED,
        scaleSpeed  = SCALE_SPEED,
        sizeMin     = Shared.SIZE_MIN,
        sizeMax     = Shared.SIZE_MAX,
        defaults    = {
            x       = self.layoutDefaults[posX],
            y       = self.layoutDefaults[posY],
            size    = self.layoutDefaults[size],
            stretch = self.layoutDefaults[stretch],
        },
        getPosition = function() return self.savedVariables[posX], self.savedVariables[posY] end,
        setPosition = function(x, y)
            self.savedVariables[posX], self.savedVariables[posY] = x, y
            Apply()
        end,
        getSize     = function() return self.savedVariables[size] end,
        setSize     = function(value)
            self.savedVariables[size] = value
            self:RefreshDisplay()
        end,
        getStretch  = function() return self.savedVariables[stretch] or 100 end,
        setStretch  = function(percent)
            self.savedVariables[stretch] = percent
            ME:ApplyStretch(panel, percent, 0, 0.5)
        end,
        onShow      = function()
            self:ShowGrid(true)
            ME:SetPlacing(true)
            self:RefreshDisplay()
        end,
        onHide      = function()
            self.moving = nil
            self:ShowGrid(false)
            ME:SetPlacing(false)
            self:RefreshDisplay()
        end,
    })
    if not started then self.moving = nil end
end

function VerticalBuffsDebuffs:OnPlacing(placing)
    self.placing = placing == true
    self:RefreshDisplay()
end

--------------------------------------------------
-- Reset
--------------------------------------------------
function VerticalBuffsDebuffs:ResetSettings()
    if not self.savedVariables then return end

    for key, value in pairs(self.layoutDefaults) do
        self.savedVariables[key] = value
    end

    self.previewBuffs   = false
    self.previewDebuffs = false
    self:ApplyBuffPosition()
    self:ApplyDebuffPosition()
    self:RefreshDisplay()
end

--------------------------------------------------
-- Load
--------------------------------------------------
local function CopyOldSettings()
    if rawget(_G, SAVED_NAME) ~= nil then return end
    local old = rawget(_G, OLD_SAVED_NAME)
    if type(old) == "table" then
        _G[SAVED_NAME] = LibUser562.DeepCopy(old)
    end
end

function VerticalBuffsDebuffs:Init()
    CopyOldSettings()

    VerticalBuffsDebuffs.profileVars = ZO_SavedVars:NewAccountWide(
        SAVED_NAME,
        2,
        "Profile",
        {}
    )

    VerticalBuffsDebuffs:LoadProfile()

    VerticalBuffsDebuffs:CreatePanels()

    VerticalBuffsDebuffs:InitializeSceneHiding()

    VerticalBuffsDebuffs:RefreshDisplay()
end

--------------------------------------------------
-- Active
--------------------------------------------------
function VerticalBuffsDebuffs:IsWanted()
    local sv = self.savedVariables
    if not sv then return false end
    return sv.showBuffs == true or sv.showDebuffs == true or self.previewBuffs == true or self.previewDebuffs == true
end

function VerticalBuffsDebuffs:SetActive(on)
    on = on == true
    if on == (self.active == true) then return end
    self.active = on
    local name = VerticalBuffsDebuffs.name
    if on then
        if #Shared.buffBoxes == 0 then self:BuildBoxPools() end
        EVENT_MANAGER:RegisterForEvent(name, EVENT_EFFECT_CHANGED,
            function(...) VerticalBuffsDebuffs:OnEffectChanged(...) end)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
        EVENT_MANAGER:RegisterForUpdate(name, 100, function() VerticalBuffsDebuffs:RefreshDisplay() end)
        EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function() VerticalBuffsDebuffs:ScanExistingEffects() end)
        self:ScanExistingEffects()
    else
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_EFFECT_CHANGED)
        EVENT_MANAGER:UnregisterForUpdate(name)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_ACTIVATED)
        Shared.activeBuffs   = {}
        Shared.activeDebuffs = {}
        for _, box in ipairs(Shared.buffBoxes) do box:SetHidden(true) end
        for _, box in ipairs(Shared.debuffBoxes) do box:SetHidden(true) end
        if self.buffPanel then self.buffPanel:SetHidden(true) end
        if self.debuffPanel then self.debuffPanel:SetHidden(true) end
    end
end

function VerticalBuffsDebuffs:OnSettingsState(newState)
    if newState == SCENE_HIDDEN then
        if self.moving ~= nil then return end
        self.previewBuffs   = false
        self.previewDebuffs = false
        self:RefreshDisplay()
    end
end

function VerticalBuffsDebuffs:OnReset()
    self:ResetSettings()
end
