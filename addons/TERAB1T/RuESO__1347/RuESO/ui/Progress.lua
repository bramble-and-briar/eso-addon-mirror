--[[
    Database update progress indicator.
]]

local RuESO = RuESO

local Progress = {}
RuESO.Progress = Progress

function Progress:Initialize()
    self.control = RuESO_Progress
    self.label = self.control:GetNamedChild("Label")
end

-- Keyboard fonts are not loaded on console, where a label with one falls
-- back to a tiny default font. The style follows the input mode.
local STYLES = {
    keyboard = { font = "ZoFontWinH4", height = 40 },
    gamepad = { font = "ZoFontGamepad27", height = 52 },
}

function Progress:ApplyStyle()
    local style = IsInGamepadPreferredMode() and STYLES.gamepad or STYLES.keyboard
    if self.style ~= style then
        self.style = style
        self.label:SetFont(style.font)
        self.control:SetHeight(style.height)
    end
end

function Progress:Update(text, current, total)
    self:ApplyStyle()
    if current and total and total > 0 then
        text = string.format("%s: %d%%", text, zo_floor(current / total * 100))
    end
    self.label:SetText(text)
    self.control:SetHidden(false)
end

function Progress:Hide()
    self.control:SetHidden(true)
end
