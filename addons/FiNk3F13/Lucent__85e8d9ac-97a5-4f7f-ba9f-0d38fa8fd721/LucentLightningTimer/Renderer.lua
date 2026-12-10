-- Original standalone world-space marker renderer by FiNk3--F13--.
-- Uses ESO's native SPACE_WORLD controls; no addon or external library API.
LucentLightningTimerRenderer = {}
local R = LucentLightningTimerRenderer
R.__index = R

function R.New(prefix)
    local self = setmetatable({markers = {}, size = 100, prefix = prefix or "LucentLightningTimer"}, R)
    self.root = WINDOW_MANAGER:CreateTopLevelWindow(self.prefix .. "World")
    self.root:SetMouseEnabled(false)
    self.root:SetDrawTier(DT_HIGH)
    return self
end

function R:SetSize(percent)
    self.size = percent
    for _, marker in pairs(self.markers) do
        marker.control:SetTransformScale(0.011 * percent / 100)
    end
end

function R:Hide(tag)
    if self.markers[tag] then self.markers[tag].control:SetHidden(true) end
end

function R:HideAll()
    for tag in pairs(self.markers) do self:Hide(tag) end
end

function R:Create(tag)
    local control = WINDOW_MANAGER:CreateControl(self.prefix .. "Marker" .. tag, self.root, CT_CONTROL)
    control:SetSpace(SPACE_WORLD)
    control:SetDimensions(100, 100)
    control:SetAnchor(CENTER, GuiRoot, CENTER)
    control:SetTransformNormalizedOriginPoint(0.5, 0.5)
    control:SetTransformScale(0.011 * self.size / 100)
    control:SetMouseEnabled(false)
    control:SetHidden(true)
    local ring = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
    ring:SetDimensions(100, 100)
    ring:SetAnchor(CENTER, control, CENTER)
    -- ESO's own circular frame avoids reliance on an uploaded/custom DDS.
    ring:SetTexture("EsoUI/Art/Miscellaneous/Gamepad/gp_passiveFrame_64.dds")
    ring:SetDrawLayer(DL_CONTROLS)
    ring:SetDrawTier(DT_HIGH)
    local label = WINDOW_MANAGER:CreateControl(nil, control, CT_LABEL)
    label:SetDimensions(100, 100)
    -- Optical correction for the bold font's digit baseline: the visible glyphs
    -- sit above the label box centre, so align them slightly lower in the ring.
    label:SetAnchor(CENTER, ring, CENTER, 0, 6)
    label:SetFont("$(GAMEPAD_BOLD_FONT)|60|thick-outline")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetDrawLayer(DL_TEXT)
    label:SetDrawTier(DT_HIGH)
    label:SetColor(1, 1, 1, 1)
    local marker = {control = control, ring = ring, label = label}
    self.markers[tag] = marker
    return marker
end

function R:BeginFrame()
    local originX, _, originZ = GuiRender3DPositionToWorldPosition(0, 0, 0)
    self.originX, self.originZ = originX, originZ
    self.zone = GetUnitRawWorldPosition("player")
    local x, y, z = GetCameraForward(SPACE_WORLD)
    self.pitch = zo_atan2(y, math.sqrt(x * x + z * z))
    self.yaw = zo_atan2(x, z) - math.pi
end

function R:Show(tag, text, warning, now, color)
    local zone, x, y, z = GetUnitRawWorldPosition(tag)
    if zone ~= self.zone or (x == 0 and y == 0 and z == 0)
        or (tag ~= "player" and not IsGroupMemberInSameWorldAsPlayer(tag)) then
        self:Hide(tag)
        return
    end
    local marker = self.markers[tag] or self:Create(tag)
    -- Raw positions use centimetres. The world UI uses metres with a shifted
    -- horizontal origin. Raise the centre with the marker size, so the ring's
    -- lower edge stays above the head even at 250% instead of covering it.
    local height = 260 + 55 * self.size / 100
    marker.control:SetTransformOffset((x - self.originX) / 100, (y + height) / 100,
        (z - self.originZ) / 100)
    marker.control:SetTransformRotation(self.pitch, self.yaw, 0)
    if marker.text ~= text then marker.label:SetText(text) marker.text = text end
    if warning then
        local pulse = (math.sin(now * math.pi * 2 / 0.7) + 1) / 2
        marker.ring:SetColor(1, 0.1 + 0.2 * pulse, 0.03, 0.7 + 0.3 * pulse)
        marker.ring:SetScale(1 + 0.15 * pulse)
        if (now % 1) < 0.5 then
            marker.label:SetColor(1, 1, 1, 1)
        else
            marker.label:SetColor(1, 0.1, 0.05, 1)
        end
    else
        marker.ring:SetColor(color and color[1] or 0.15, color and color[2] or 0.8,
            color and color[3] or 1, 0.95)
        marker.ring:SetScale(1)
        marker.label:SetColor(1, 1, 1, 1)
    end
    marker.control:SetHidden(false)
end
