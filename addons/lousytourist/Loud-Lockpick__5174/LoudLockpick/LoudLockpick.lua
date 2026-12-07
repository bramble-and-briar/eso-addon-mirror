local ADDON_NAME = "LoudLockpick"
local NUM_CHAMBERS = 5
local Y_OFFSET_ADJUST = 2

local SOUND_OPTIONS = {
    { name = "Achievement Bell (Chime)",          id = SOUNDS.ACHIEVEMENT_AWARDED },
    { name = "Champion Point Gained (High Ping)", id = SOUNDS.CHAMPION_POINT_GAINED },
    { name = "Blacksmith Booster (Anvil Ring)",   id = SOUNDS.BLACKSMITH_EXTRACTED_BOOSTER },
    { name = "Duel Start (Loud Horn)",            id = SOUNDS.DUEL_START },
    { name = "Inventory Junked (Heavy Thud)",     id = SOUNDS.INVENTORY_ITEM_JUNKED },
    { name = "Blacksmith Improve (Boom + Clank)", id = SOUNDS.BLACKSMITH_IMPROVE_TOOLTIP_GLOW_SUCCESS },
}

local DEFAULTS = {
    selectedSound = SOUND_OPTIONS[1].name,
}

local savedVars
local vBars = {}
local state = {}

local function GetActiveSound()
    local selected = savedVars and savedVars.selectedSound
    for _, option in ipairs(SOUND_OPTIONS) do
        if option.name == selected then
            return option.id
        end
    end
    return SOUND_OPTIONS[1].id
end

local function InitSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local choices = {}
    for _, option in ipairs(SOUND_OPTIONS) do
        table.insert(choices, option.name)
    end

    LAM:RegisterAddonPanel(ADDON_NAME .. "Options", {
        type = "panel",
        name = "Loud Lockpick",
        displayName = "Loud Lockpick",
        author = "YourName",
        version = "1.0",
        registerForRefresh = true,
        registerForDefaults = true,
    })

    LAM:RegisterOptionControls(ADDON_NAME .. "Options", {
        {
            type = "dropdown",
            name = "Alert Sound",
            tooltip = "Sound played when a pin reaches its stress threshold.",
            choices = choices,
            getFunc = function() return savedVars.selectedSound end,
            setFunc = function(value)
                savedVars.selectedSound = value
                PlaySound(GetActiveSound())
            end,
            default = DEFAULTS.selectedSound,
        },
        {
            type = "button",
            name = "Test Selected Sound",
            func = function() PlaySound(GetActiveSound()) end,
        },
    })
end

local function HideBars()
    for i = 1, NUM_CHAMBERS do
        if vBars[i] then
            vBars[i]:SetHidden(true)
        end
    end
end

local function ResetAll(lockpick)
    HideBars()
    for i = 1, NUM_CHAMBERS do
        state[i] = { lastTop = nil, restTop = nil, pushingDown = false, lastSoundTime = 0, locked = false }

        local spring = lockpick and lockpick.springs and lockpick.springs[i]
        if spring and spring.SetColor then
            spring:SetColor(1, 1, 1, 1)
        end
    end
end

local function DrawHeightBar(spring, pin, index)
    local chamber = state[index]
    if not pin or not chamber or chamber.locked then return end

    local container = pin:GetParent() or ZO_LockpickPanel
    if not container then return end

    local bar = vBars[index]
    if not bar then
        bar = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "VBar" .. index, container, CT_TEXTURE)
        bar:SetColor(1, 0, 0, 1)
        bar:SetDrawLayer(DL_OVERLAY)
        bar:SetDrawLevel(100)
        bar:SetMouseEnabled(false)
        bar:SetKeyboardEnabled(false)
        bar:SetHitInsets(1000, 1000, -1000, -1000)
        vBars[index] = bar
    end

    local scale = container:GetScale()
    if not scale or scale == 0 then scale = GuiRoot:GetScale() end
    if not scale or scale == 0 then scale = 1 end

    local topY = ((pin:GetTop() - container:GetTop()) / scale) + Y_OFFSET_ADJUST
    local bottomControl = (spring and spring.GetBottom and spring) or pin
    local bottomY = (bottomControl:GetBottom() - container:GetTop()) / scale
    local height = math.max(bottomY - topY, 8)

    local gapX = (index == NUM_CHAMBERS)
        and (((pin:GetLeft() - container:GetLeft()) / scale) - 1)
        or  (((pin:GetRight() - container:GetLeft()) / scale) + 1)

    bar:SetParent(container)
    bar:SetDimensions(3, height)
    bar:ClearAnchors()
    bar:SetAnchor(TOPLEFT, container, TOPLEFT, gapX, topY)
    bar:SetHidden(false)

    chamber.locked = true
end

local function OnLockpickUpdate(self)
    if not self.springs then return end

    local now = GetFrameTimeMilliseconds()

    for i = 1, NUM_CHAMBERS do
        local spring = self.springs[i]
        local pin = spring and spring.pin
        local chamber = state[i]

        if pin and chamber then
            local top = pin:GetTop()
            if not chamber.restTop or top < chamber.restTop then
                chamber.restTop = top
            end

            if chamber.lastTop then
                local downwardDelta = top - chamber.lastTop
                local depthPressed = top - chamber.restTop

                if downwardDelta > 0.25 then
                    chamber.pushingDown = true
                end

                if chamber.pushingDown and depthPressed > 4 and downwardDelta <= 0.05 then
                    chamber.pushingDown = false

                    if (now - chamber.lastSoundTime) > 400 then
                        chamber.lastSoundTime = now
                        PlaySound(GetActiveSound())

                        if spring.SetColor then
                            spring:SetColor(1, 0.1, 0.1, 1)
                        end

                        DrawHeightBar(spring, pin, i)
                    end
                end
            end

            chamber.lastTop = top
        end
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    savedVars = ZO_SavedVars:NewAccountWide("LoudLockpickVars", 1, nil, DEFAULTS)
    InitSettingsMenu()
    ResetAll(LOCKPICK)

    if EVENT_BEGIN_LOCKPICK then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_BEGIN_LOCKPICK, function() ResetAll(LOCKPICK) end)
    end
    if EVENT_LOCKPICK_FAILED then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_LOCKPICK_FAILED, HideBars)
    end
    if EVENT_LOCKPICK_SUCCESS then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_LOCKPICK_SUCCESS, HideBars)
    end

    if ZO_Lockpick and ZO_Lockpick.UpdateLockpick then
        ZO_PostHook(ZO_Lockpick, "UpdateLockpick", OnLockpickUpdate)
    end
end)
