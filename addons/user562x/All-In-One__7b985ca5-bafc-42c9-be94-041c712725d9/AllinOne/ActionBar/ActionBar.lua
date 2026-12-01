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
function AB:RegisterEvents()
    local name = ME.name .. "_ActionBar"
    local function OnSlotsChanged() AB:RefreshIcons() end

    EVENT_MANAGER:RegisterForEvent(name, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, OnSlotsChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, OnSlotsChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_HOTBAR_SLOT_UPDATED, OnSlotsChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_ACTION_SLOT_UPDATED, OnSlotsChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_ACTIVE_QUICKSLOT_CHANGED, OnSlotsChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, OnSlotsChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_COLLECTIBLE_UPDATED, OnSlotsChanged)

    local foodName = name .. "_Food"
    EVENT_MANAGER:RegisterForEvent(foodName, EVENT_EFFECT_CHANGED,
        function(_, changeType, _, _, _, started, ending, _, icon, _, effectType, abilityType, _, _, _, abilityId)
            AB:OnEffectChanged(changeType, started, ending, icon, effectType, abilityType, abilityId)
        end)
    EVENT_MANAGER:AddFilterForEvent(foodName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(foodName, EVENT_PLAYER_ACTIVATED, function() AB:ScanFood() end)

    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_COMBAT_STATE, function(_, combat)
        Shared.inCombat = combat == true
        AB:UpdateVisibility()
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_DEAD, function()
        Shared.isDead = true
        AB:UpdateVisibility()
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ALIVE, function()
        Shared.isDead = false
        AB:UpdateVisibility()
    end)
end

function AB:RegisterScenes()
    LibUser562:WatchHud(function() AB:UpdateVisibility() end)
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function AB:Init()
    local account = ME.savedVariables
    if account then
        account.actionBarPromptReach = nil
        account.actionBarPromptSpace = nil
        account.actionBarReadout = nil
    end
    local saved = { account, Shared.SV() }
    for i = 1, #saved do
        local sv = saved[i]
        if type(sv) == "table" then
            if sv.actionBarPulse == false then
                sv.actionBarReadyPulsate = false
                sv.actionBarReadyGlow = false
                sv.actionBarReadyTint = false
            end
            sv.actionBarPulse = nil
            local mode = sv.actionBarReady
            if type(mode) == "string" then
                sv.actionBarReadyPulsate = mode == "Pulsate"
                sv.actionBarReadyGlow = mode == "Glow" or mode == "GlowColor"
                sv.actionBarReadyTint = mode == "Color" or mode == "GlowColor"
            end
            sv.actionBarReady = nil
            local readyOn = sv.actionBarReadyOn
            if type(readyOn) == "string" then
                sv.actionBarReadyUltimate = readyOn ~= "Potion"
                sv.actionBarReadyPotion = readyOn ~= "Ultimate"
            end
            sv.actionBarReadyOn = nil
            for _, pair in ipairs({ { "actionBarGlowStyle", "actionBarGlowColor" }, { "actionBarReadyStyle", "actionBarReadyColor" } }) do
                local c = sv[pair[2]]
                if sv[pair[1]] == "Custom" and (type(c) ~= "table"
                    or (math.abs((c.r or 1) - Shared.GOLD_R) < 0.01 and math.abs((c.g or 1) - Shared.GOLD_G) < 0.01 and math.abs((c.b or 1) - Shared.GOLD_B) < 0.01)) then
                    sv[pair[1]] = "Gold"
                end
            end
        end
    end
    self:CreatePanel()
    self:HookResourceBars()
    self:HookBuffs()
    self:WatchStack()
    self:RegisterEvents()
    self:RegisterScenes()
    Shared.ResolveColors()
    Shared.inCombat = IsUnitInCombat("player") == true
    Shared.isDead = IsUnitDead("player") == true
    self:Refresh()
end

function AB:OnPlayerActivated()
    Shared.ResolveColors()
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
