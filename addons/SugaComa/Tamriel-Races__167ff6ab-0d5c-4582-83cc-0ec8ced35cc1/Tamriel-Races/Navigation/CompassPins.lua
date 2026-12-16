local TR = TamrielRaces
local CompassPins = {}
TR.CompassPins = CompassPins

-- Anchor to the race HUD so its visibility follows the race panel.
function CompassPins:Refresh()
    local root = TR.HUD.controls and TR.HUD.controls.root
    if not root or not GetPlayerCameraHeading or not GetMapPlayerPosition then return end
    if not self.marker then
        local marker = WINDOW_MANAGER:CreateControl("TamrielRacesDirection", root, CT_TEXTURE)
        marker:SetTexture("EsoUI/Art/Compass/Target_Green_Circle.dds")
        marker:SetDimensions(36, 36)
        marker:SetHidden(true)
        self.marker = marker
    end

    local target = TR.RallyPoint:GetTarget()
    if not target then return self:Clear() end
    local x, y = TR.Util.GetCheckpointMapPosition(target)
    local px, py, _, shown, symbolic = GetMapPlayerPosition("player")
    if not x or not y or not px or not py or shown == false or symbolic
        or (px == 0 and py == 0) or (px == x and py == y) then
        self.marker:SetHidden(true)
        return
    end

    -- Map Y increases southward. ESO camera headings increase westward.
    local angle = math.atan2(x - px, py - y) + GetPlayerCameraHeading()
    angle = (angle + math.pi) % (2 * math.pi) - math.pi
    local offset = math.max(-1, math.min(1, angle / (math.pi / 4))) * 300
    self.marker:ClearAnchors()
    self.marker:SetAnchor(CENTER, root, TOP, offset, -28)
    self.marker:SetHidden(false)
end

function CompassPins:OnRouteCreated()
    self:Clear()
    EVENT_MANAGER:RegisterForUpdate("TamrielRacesDirection", 50, function() CompassPins:Refresh() end)
    self:Refresh()
end

function CompassPins:Clear()
    EVENT_MANAGER:UnregisterForUpdate("TamrielRacesDirection")
    if self.marker then self.marker:SetHidden(true) end
end

CompassPins.OnRaceFinished = CompassPins.Clear
CompassPins.ShutdownRace = CompassPins.Clear
TR.Controller:RegisterModule("CompassPins", CompassPins)
