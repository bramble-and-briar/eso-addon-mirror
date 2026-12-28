local FONT_OPTIONS = {
    [1] = { name = "ESO Default", path = "$(GAMEPAD_MEDIUM_FONT)", scale = 1.0 },
    [2] = { name = "Cinematic Handwritten", path = "$(HANDWRITTEN_FONT)", scale = 1.0 },
    [3] = { name = "Tamrielic Parchment", path = "$(ANTIQUE_FONT)", scale = 1.0 },
    [4] = { name = "Skyrim Condensed", path = "$(BOLD_FONT)", scale = 0.95 },
    [5] = { name = "Clean Modern Sans", path = "$(MEDIUM_FONT)", scale = 1.0 },
}

local TAMRIEL_MONTHS = {
    "Morning Star", "Sun's Dawn", "First Seed", "Rain's Hand",
    "Second Seed", "Midyear", "Sun's Height", "Last Seed",
    "Hearthfire", "Frostfall", "Sun's Dusk", "Evening Star"
}

function CCIT:InitCameraAndHUD()
    self.lastShownSixHourBlock = -1

    EVENT_MANAGER:RegisterForEvent(self.name .. "_Cam", EVENT_PLAYER_COMBAT_STATE, function()
        self:UpdateCameraState()
        self:UpdateDynamicHUD()
    end)

    EVENT_MANAGER:RegisterForEvent(self.name .. "_Stealth", EVENT_STEALTH_STATE_CHANGED, function()
        self:UpdateCameraState()
    end)

    EVENT_MANAGER:RegisterForEvent(self.name .. "_Mount", EVENT_MOUNTED_STATE_CHANGED, function()
        self:UpdateCameraState()
    end)

    EVENT_MANAGER:RegisterForEvent(self.name .. "_Zone", EVENT_PLAYER_ACTIVATED, function()
        self:UpdateCameraState()
        self:UpdateDynamicHUD()
        self:TriggerLoreClock(true)
    end)

    -- Check every 10 seconds for the 6th in-game hour milestone (00:00, 06:00, 12:00, 18:00)
    EVENT_MANAGER:RegisterForUpdate(self.name .. "_ClockPoll", 10000, function()
        self:CheckSixHourMilestone()
    end)
end

function CCIT:UpdateCameraState()
    if not self.sv.dynamicCameraEnabled then return end

    local horiz = self.sv.exploreHoriz
    local vert = self.sv.exploreVert

    if self.sv.camPresetMode == "CINEMATIC" then
        if IsMounted() then
            horiz, vert = 0.0, 0.15
        elseif IsUnitInCombat("player") then
            horiz, vert = 0.35, 0.05
        elseif GetUnitStealthState("player") ~= STEALTH_STATE_NONE then
            horiz, vert = 0.75, -0.20
        else
            horiz, vert = 0.65, -0.10
        end
    else
        if IsMounted() then
            horiz, vert = self.sv.mountHoriz, self.sv.mountVert
        elseif IsUnitInCombat("player") then
            horiz, vert = self.sv.combatHoriz, self.sv.combatVert
        elseif GetUnitStealthState("player") ~= STEALTH_STATE_NONE then
            horiz, vert = self.sv.stealthHoriz, self.sv.stealthVert
        end
    end

    SetSetting(SETTING_TYPE_CAMERA, CAMERA_SETTING_THIRD_PERSON_HORIZONTAL_OFFSET, tostring(horiz))
    SetSetting(SETTING_TYPE_CAMERA, CAMERA_SETTING_THIRD_PERSON_VERTICAL_OFFSET, tostring(vert))
end

function CCIT:UpdateDynamicHUD()
    if not ZO_CompassFrame then return end
    if not self.sv.dynamicHudEnabled then
        ZO_CompassFrame:SetAlpha(1)
        return
    end

    -- Auto-hide compass during peaceful exploration; reveal in combat
    local inCombat = IsUnitInCombat("player")
    ZO_CompassFrame:SetAlpha(inCombat and 1.0 or 0.0)
end

function CCIT:ApplySelectedFont()
    local choice = FONT_OPTIONS[self.sv.selectedFont] or FONT_OPTIONS[2]
    local clockLabel = CCIT_HUDRootLoreClock
    if clockLabel then
        clockLabel:SetFont(string.format("%s|%d|soft-shadow-thick", choice.path, math.floor(32 * choice.scale)))
    end

    -- Apply chosen font to primary Gamepad Dialogue & Menu headers
    local targets = {
        ZoFontGamepad34, ZoFontGamepad27, ZoFontGamepad22,
        ZoInteractionPrompt, ZO_InteractWindowTargetAreaBodyText
    }
    for _, fontObj in ipairs(targets) do
        if fontObj and fontObj.SetFont then
            local _, size, style = fontObj:GetFontInfo()
            fontObj:SetFont(string.format("%s|%d|%s", choice.path, math.floor((size or 24) * choice.scale), style or "soft-shadow-thin"))
        end
    end
end

function CCIT:GetTamrielicDateTime()
    local timeStr = GetTimeString()
    local hour, minute = string.match(timeStr, "^(%d+):(%d+)")
    hour = tonumber(hour) or 0
    minute = tonumber(minute) or 0

    local monthIdx = tonumber(os.date("%m")) or 1
    local dayNum = tonumber(os.date("%d")) or 1
    local monthName = TAMRIEL_MONTHS[monthIdx] or "Morning Star"

    return string.format("%d %s, 2E 582  •  %02d:%02d", dayNum, monthName, hour, minute), hour
end

function CCIT:CheckSixHourMilestone()
    if not self.sv.loreClockEnabled then return end
    local _, hour = self:GetTamrielicDateTime()
    local block = math.floor(hour / 6)

    if block ~= self.lastShownSixHourBlock then
        self.lastShownSixHourBlock = block
        self:TriggerLoreClock(false)
    end
end

function CCIT:TriggerLoreClock(isZoneLoad)
    local label = CCIT_HUDRootLoreClock
    if not label or not self.sv.loreClockEnabled then return end

    local formatted, hour = self:GetTamrielicDateTime()
    if isZoneLoad then
        self.lastShownSixHourBlock = math.floor(hour / 6)
    end

    label:SetText(formatted)
    label:SetAlpha(1.0)

    EVENT_MANAGER:UnregisterForUpdate(self.name .. "_ClockFade")
    EVENT_MANAGER:RegisterForUpdate(self.name .. "_ClockFade", self.sv.clockFadeDuration, function()
        EVENT_MANAGER:UnregisterForUpdate(self.name .. "_ClockFade")
        label:SetAlpha(0.0)
    end)
end
