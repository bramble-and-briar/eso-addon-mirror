MapRadarHarvestPin =
    setmetatable(
    {},
    {
        __index = MapRadarPinBase
    }
)
-- ========================================================================================
-- ctor
-- texturePath and tint ({r, g, b}) are the pin type's, read once per type by MapRadar_LoadHarvestPins
function MapRadarHarvestPin:New(key, x, y, pinTypeId, texturePath, tint)
    -- A zone has thousands of nodes, so controls are only acquired while a node is in range
    local pin = MapRadarPinBase:New(key, x, y, false, true)
    setmetatable(pin, self)
    self.__index = self

    pin.pinTypeId = pinTypeId
    pin.texturePath = texturePath
    pin.tint = tint

    return pin
end

-- Applied to newly acquired controls (see MapRadarPinBase:AcquireControls)
function MapRadarHarvestPin:ApplyTexture()
    self.texture:SetTexture(self.texturePath)
end

function MapRadarHarvestPin:ApplyTint()
    local tint = self.tint
    self.texture:SetColor(tint.r, tint.g, tint.b, 1)
end
