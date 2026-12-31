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

function CCIT:InitClockAndFonts()
    self.lastShownSixHourBlock = -1

    EVENT_MANAGER:RegisterForEvent(self.name .. "_Zone", EVENT_PLAYER_ACTIVATED, function()
        self:ApplyAllFontsAndColors()
        self:TriggerLoreClock(true)
    end)

    EVENT_MANAGER:RegisterForUpdate(self.name .. "_ClockPoll", 10000, function()
        self:CheckSixHourMilestone()
    end)
end

function CCIT:ApplyFontGroup(controls, fontIdx, colorTbl, defaultSize)
    local choice = FONT_OPTIONS[fontIdx] or FONT_OPTIONS[2]
    local c = colorTbl or { r = 1, g = 1, b = 1, a = 1 }

    for _, ctrl in ipairs(controls) do
        if ctrl then
            if type(ctrl.SetFont) == "function" then
                local size = defaultSize or 24
                local style = "soft-shadow-thin"
                if type(ctrl.GetFontInfo) == "function" then
                    local _, existingSize, existingStyle = ctrl:GetFontInfo()
                    size = existingSize or size
                    style = existingStyle or style
                end
                local finalSize = math.floor(size * choice.scale)
                ctrl:SetFont(string.format("%s|%d|%s", choice.path, finalSize, style))
            end
            if type(ctrl.SetColor) == "function" then
                ctrl:SetColor(c.r, c.g, c.b, c.a or 1)
            end
        end
    end
end

function CCIT:ApplyAllFontsAndColors()
    -- 1. Menu Font & Color
    self:ApplyFontGroup({
        ZoFontGamepad34, ZoFontGamepad27, ZoFontGamepad22, ZoFontGamepad18
    }, self.sv.menuFont, self.sv.menuColor, 24)

    -- 2. Lore Clock Font & Color
    self:ApplyFontGroup({
        CCIT_HUDRootLoreClock
    }, self.sv.clockFont, self.sv.clockColor, 32)

    -- 3. Nameplates & Target Name Font & Color
    self:ApplyFontGroup({
        ZoFontGamepadNameplate,
        ZO_TargetUnitFramereticleoverName,
        ZO_TargetUnitFramereticleoverCaption
    }, self.sv.nameplateFont, self.sv.nameplateColor, 22)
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
    self:FadeControl(label, 1.0, 600)

    EVENT_MANAGER:UnregisterForUpdate(self.name .. "_ClockFade")
    EVENT_MANAGER:RegisterForUpdate(self.name .. "_ClockFade", self.sv.clockFadeDuration, function()
        EVENT_MANAGER:UnregisterForUpdate(self.name .. "_ClockFade")
        self:FadeControl(label, 0.0, 900)
    end)
end
