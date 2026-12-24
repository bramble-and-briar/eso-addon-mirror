local ME = AllinOne
local AB = ME.ActionBar
local Shared = AB.share

--------------------------------------------------
-- Move
--------------------------------------------------
function AB:StartMove()
    if not Shared.IsEnabled() or self.moving then return end
    self.movePreview = self.preview
    self.moving = true
    local started = LibUser562:StartMove({
        controls     = { self.panel, self.miniPanel, self.arrowPanel },
        inputControl = self.panel,
        moveSpeed    = Shared.MOVE_SPEED,
        scaleSpeed   = Shared.SCALE_SPEED,
        sizeMin      = Shared.SIZE_MIN,
        sizeMax      = Shared.SIZE_MAX,
        defaults     = {
            x    = self.defaults.actionBarPosX,
            y    = self.defaults.actionBarPosY,
            size = self.defaults.actionBarSize,
        },
        getPosition = function() return Shared.SV().actionBarPosX, Shared.SV().actionBarPosY end,
        setPosition = function(x, y)
            local sv = Shared.SV()
            sv.actionBarPosX, sv.actionBarPosY = x, y
            AB:ApplyPosition()
        end,
        getSize    = function() return Shared.SV().actionBarSize end,
        setSize    = function(size)
            Shared.SV().actionBarSize = size
            AB:Layout()
        end,
        getStretch = function() return Shared.SV().actionBarStretch or 100 end,
        setStretch = function(percent)
            Shared.SV().actionBarStretch = percent
            AB:ApplyStretch()
        end,
        onShow = function()
            AB:RefreshIcons()
            ME:SetPlacing(true)
        end,
        onHide = function()
            AB.moving = false
            ME:SetPlacing(false)
            if AB.movePreview then
                AB.movePreview = false
                AB:SetPreview(true)
            else
                AB:UpdateVisibility()
            end
        end,
    })
    if not started then self.moving = false end
end

--------------------------------------------------
-- Events
--------------------------------------------------
local BAR_NAME  = ME.name .. "_ActionBar"
local FOOD_NAME = BAR_NAME .. "_Food"

local function OnSlotsChanged()
    AB:RefreshIcons()
end

local SLOT_EVENTS = {
    EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED,
    EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED,
    EVENT_HOTBAR_SLOT_UPDATED,
    EVENT_ACTION_SLOT_UPDATED,
    EVENT_ACTIVE_QUICKSLOT_CHANGED,
    EVENT_ACTIVE_WEAPON_PAIR_CHANGED,
    EVENT_COLLECTIBLE_UPDATED,
}

local function OnEffect(_, changeType, _, _, _, started, ending, stackCount, icon, _, effectType, _, _, _, _, abilityId)
    AB:OnStacksChanged(changeType, stackCount, abilityId)
    AB:OnEffectChanged(changeType, started, ending, icon, effectType, abilityId)
end

local function OnCombat(_, combat)
    Shared.inCombat = combat == true
    AB:UpdateVisibility()
end

local function OnDead()
    Shared.isDead = true
    AB:UpdateVisibility()
end

local function OnAlive()
    Shared.isDead = false
    AB:UpdateVisibility()
end

function AB:Listen(on)
    if on == (Shared.listening == true) then return end
    Shared.listening = on
    if on then
        Shared.inCombat = IsUnitInCombat("player") == true
        Shared.isDead = IsUnitDead("player") == true
        for i = 1, #SLOT_EVENTS do EVENT_MANAGER:RegisterForEvent(BAR_NAME, SLOT_EVENTS[i], OnSlotsChanged) end
        EVENT_MANAGER:RegisterForEvent(FOOD_NAME, EVENT_EFFECT_CHANGED, OnEffect)
        EVENT_MANAGER:AddFilterForEvent(FOOD_NAME, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
        EVENT_MANAGER:RegisterForEvent(BAR_NAME, EVENT_PLAYER_COMBAT_STATE, OnCombat)
        EVENT_MANAGER:RegisterForEvent(BAR_NAME, EVENT_PLAYER_DEAD, OnDead)
        EVENT_MANAGER:RegisterForEvent(BAR_NAME, EVENT_PLAYER_ALIVE, OnAlive)
    else
        for i = 1, #SLOT_EVENTS do EVENT_MANAGER:UnregisterForEvent(BAR_NAME, SLOT_EVENTS[i]) end
        EVENT_MANAGER:UnregisterForEvent(FOOD_NAME, EVENT_EFFECT_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(BAR_NAME, EVENT_PLAYER_COMBAT_STATE)
        EVENT_MANAGER:UnregisterForEvent(BAR_NAME, EVENT_PLAYER_DEAD)
        EVENT_MANAGER:UnregisterForEvent(BAR_NAME, EVENT_PLAYER_ALIVE)
    end
end

function AB:RegisterScenes()
    LibUser562:WatchHud(function() AB:UpdateVisibility() end)
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function AB:Init()
    self:RegisterScenes()
    self:Refresh()
end

function AB:OnPlayerActivated()
    Shared.inCombat = IsUnitInCombat("player") == true
    Shared.isDead = IsUnitDead("player") == true
    self:Refresh()
end

function AB:SetUseCharacterSettings(value)
    local cv = ME.charVariables
    if not cv then return end
    value = value == true
    if (cv.actionBarUseCharacter == true) == value then return end
    cv.actionBarUseCharacter = value
    if not Shared.IsEnabled() then self.preview = false end
    self:Refresh()
    local panel = ME.settingsPanel
    if panel and panel.Refresh then panel:Refresh() end
end

function AB:ResetSkipKeys()
    local keys = {}
    if self:UsesCharacterSettings() then
        for key in pairs(self.defaults) do keys[#keys + 1] = key end
    end
    return keys
end

function AB:OnReset()
    self.preview = false
    if self:UsesCharacterSettings() then
        local settings = Shared.CharSettings()
        if settings then
            for key, value in pairs(self.defaults) do
                if type(value) == "table" then
                    local copy = {}
                    for k, v in pairs(value) do copy[k] = v end
                    settings[key] = copy
                else
                    settings[key] = value
                end
            end
            settings.seeded = true
        end
    end
    self:Refresh()
end

AB.charTables = { "actionBarCharSettings" }

ME:RegisterFeature(AB)
