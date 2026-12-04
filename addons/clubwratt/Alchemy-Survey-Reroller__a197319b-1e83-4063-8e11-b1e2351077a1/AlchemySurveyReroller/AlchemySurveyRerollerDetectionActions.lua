-- AlchemySurveyRerollerDetectionActions.lua: where are the harvest nodes around me, and what are they called?
-- (HarvestMap's technique, as dev sandbox 3 runs it on console)
--
-- Every HARVEST_NODE compass pin the engine creates is handed to us by the XML (addedAnimation OnPlay/OnStop).
-- Every 50 ms each not-yet-located pin is sampled: strip position -> cot(angle) (Shinni's table), scale -> distance,
-- cast from the camera in the raw world frame. After 3 samples within 3 m the node is located and never resampled.
-- Every 100 ms the pins under the compass centre are named from the compass description. The centre is often over
-- several pins at once (a survey cluster 70-90 m away: all six); each entry is matched to its control by draw level,
-- which the engine derives from the pin's distance, so it differs per pin at any instant.
-- Both timers rest while Detection.paused (no survey report in the bag and no site): the pins are still kept.
--
-- ONE ADD-ON GETS THE PINS. Each add-on that declares the HARVEST_NODE pin type names its own addedAnimation, and
-- the engine keeps the last one applied. So this one shares: its XML callbacks hand each pin on to the others'
-- callbacks (dev sandbox 3, HarvestMap Console), and theirs are wrapped to hand each pin to this one. Whichever XML
-- the engine kept, every add-on sees every pin once (the handlers ignore a pin they already hold).
--
-- Pin controls arrive as USERDATA on console, not Lua tables: never guard with type(control) == "table".
local Detection = {}

local Utils = AlchemySurveyReroller.DetectionUtils
local NodeUtils = AlchemySurveyReroller.NodeUtils
local LogUtils = AlchemySurveyReroller.LogUtils

Detection.pins = {}        -- control -> node (every live pin)
Detection.located = {}     -- control -> node (subset with x/z)
-- The engine recycles pin controls: a located pin is removed and the same node handed back under another control.
-- A removed located node lingers here for GRACE_MS, so the pin that turns up on its spot keeps its name.
Detection.lingering = {}   -- node -> expiry frame ms
Detection.GRACE_MS = 8000
Detection.liveCount = 0
Detection.locatedCount = 0
Detection.distanceScale = 1
Detection.measure = nil
Detection.paused = false
Detection.chained = {}     -- names of the other add-ons' callbacks that are wrapped

-- the other add-ons that declare the HARVEST_NODE pin type, by the global callbacks their XML calls
local FOREIGN = {
    { added = "DevSandbox3_CompassPinAdded", removed = "DevSandbox3_CompassPinRemoved" },
    { added = "CraftingCompassPinAdded", removed = "CraftingCompassPinRemoved" },   -- HarvestMap Console
}
local wrappers = {}        -- global name -> the wrapper put there

local function IsControl(c)
    local t = type(c)
    return t == "userdata" or t == "table"
end

function Detection.OnPinAdded(control)
    if not IsControl(control) then LogUtils.Event("pin rejected: type %s", type(control)); return end
    if Detection.pins[control] then return end
    local _, ax, _, az = GetUnitRawWorldPosition("player")
    Detection.pins[control] = { control = control, samplesX = {}, samplesZ = {}, addX = (ax or 0) / 100, addZ = (az or 0) / 100, addMs = GetFrameTimeMilliseconds() }
    Detection.liveCount = Detection.liveCount + 1
    LogUtils.Debug("pin + live=%d", Detection.liveCount)
end

function Detection.OnPinRemoved(control)
    if not IsControl(control) then return end
    local node = Detection.pins[control]
    if not node then return end
    node.removed = true
    Detection.pins[control] = nil
    if Detection.located[control] then
        Detection.located[control] = nil
        Detection.locatedCount = Detection.locatedCount - 1
        Detection.lingering[node] = GetFrameTimeMilliseconds() + Detection.GRACE_MS
    end
    Detection.liveCount = Detection.liveCount - 1
    LogUtils.Debug("pin - live=%d located=%d%s", Detection.liveCount, Detection.locatedCount, node.x and string.format(" (was %.1f,%.1f)", node.x, node.z) or "")
end

local function ExpireLingering()
    local now = GetFrameTimeMilliseconds()
    for node, expiry in pairs(Detection.lingering) do
        if now >= expiry then Detection.lingering[node] = nil end
    end
end

---50 ms: HarvestMap OnUpdateNodeListHandler
local function SamplePositions()
    ExpireLingering()
    if Detection.paused or ZO_CompassContainer:IsHidden() then return end
    local m = Detection.measure
    Set3DRenderSpaceToCurrentCamera(m:GetName())
    local camX, camZ, camY = m:Get3DRenderSpaceOrigin()
    local forwardX, _fz, forwardY = m:Get3DRenderSpaceForward()
    local rightX, _rz, rightY = m:Get3DRenderSpaceRight()
    camX, camZ, camY = GuiRender3DPositionToWorldPosition(camX, camZ, camY)
    camX, camY = camX / 100, camY / 100
    local left, width = ZO_CompassContainer:GetLeft(), ZO_CompassContainer:GetWidth()
    for control, node in pairs(Detection.pins) do
        if not node.x then
            local relativeX = 2 * (control:GetCenter() - left) / width - 1
            local cot = Utils.ComputeCotangent(relativeX)
            local distance = (2 - control:GetScale()) * 100 * Detection.distanceScale
            -- pins outside the strip read center 0 / scale 0 until they come into view: skip silently
            if cot and distance < 190 then
                local fl = math.sqrt(forwardX * forwardX + forwardY * forwardY)
                local dirX, dirY = forwardX / fl + rightX * cot, forwardY / fl + rightY * cot
                local dl = math.sqrt(dirX * dirX + dirY * dirY)
                dirX, dirY = dirX / dl, dirY / dl
                local xs, zs = node.samplesX, node.samplesZ
                -- only the last 3 samples matter (IsStable); shift in place, no allocation
                xs[1], xs[2], xs[3] = xs[2], xs[3], camX + dirX * distance
                zs[1], zs[2], zs[3] = zs[2], zs[3], camY + dirY * distance
                if xs[1] and Utils.IsStable(xs, zs) then
                    node.x, node.z = xs[#xs], zs[#zs]
                    Detection.located[control] = node
                    Detection.locatedCount = Detection.locatedCount + 1
                    for old in pairs(Detection.lingering) do
                        local dx, dz = old.x - node.x, old.z - node.z
                        if dx * dx + dz * dz <= 9 then
                            -- the same node under a recycled pin: it keeps the name read on it
                            if old.name and not node.name then node.name, node.rich = old.name, old.rich end
                            Detection.lingering[old] = nil
                        end
                    end
                    LogUtils.Debug("located node at %.1f, %.1f (%dm)", node.x, node.z, math.floor(distance + 0.5))
                end
            end
        end
    end
end

---100 ms: HarvestMap OnUpdatePinTypeHandler - name the pins under the compass centre
local function NamePins()
    if Detection.paused then return end
    local c = ZO_CompassContainer
    local left, width = c:GetLeft(), c:GetWidth()
    for i = 1, c:GetNumCenterOveredPins() do
        if c:GetCenterOveredPinType(i) == MAP_PIN_TYPE_HARVEST_NODE then
            local desc = c:GetCenterOveredPinDescription(i)
            local key, rich = NodeUtils.Parse(desc)
            if key then
                local _, level = c:GetCenterOveredPinLayerAndLevel(i)
                local match
                for control, node in pairs(Detection.pins) do
                    if not node.name and control:GetDrawLevel() == level and (2 * (control:GetCenter() - left) / width - 1) < 0.14 then
                        if match then match = nil; break end -- ambiguous
                        match = node
                    end
                end
                if match then
                    match.name, match.rich = key, rich
                    LogUtils.Debug("named '%s'%s", tostring(desc), rich and " (a survey node)" or "")
                end
            end
        end
    end
end

---Forget the removed nodes still lingering within `r` metres of (x, z), so a pin that turns up on one of those
---spots inherits no name: at a survey site it is usually a node of the next set.
function Detection.ForgetLingeringNear(x, z, r)
    local r2 = r * r
    for node in pairs(Detection.lingering) do
        local dx, dz = node.x - x, node.z - z
        if dx * dx + dz * dz <= r2 then Detection.lingering[node] = nil end
    end
end

---Wrap the other add-ons' pin callbacks that exist by now, so a pin their XML is handed reaches this add-on too.
---Called whenever an add-on has loaded: theirs may load after this one.
function Detection.Chain()
    for _, foreign in ipairs(FOREIGN) do
        for which, name in pairs(foreign) do
            local theirs = _G[name]
            if type(theirs) == "function" and theirs ~= wrappers[name] then
                local ours = which == "added" and Detection.OnPinAdded or Detection.OnPinRemoved
                local wrapper = function(control)
                    theirs(control)
                    ours(control)
                end
                wrappers[name] = wrapper
                _G[name] = wrapper
                Detection.chained[#Detection.chained + 1] = name
            end
        end
    end
end

---Hand a pin this add-on's XML was given to the other add-ons' callbacks.
local function HandOn(which, control)
    for _, foreign in ipairs(FOREIGN) do
        local theirs = _G[foreign[which]]
        if type(theirs) == "function" then theirs(control) end
    end
end

local function OnActivated()
    Detection.Chain()
    local zoneid, x, y, z = GetUnitRawWorldPosition("player")
    local r1 = GetNormalizedWorldPosition(zoneid, x + 1000, y, z) - GetNormalizedWorldPosition(zoneid, x, y, z)
    local zoneid2, x2, y2, z2 = GetUnitWorldPosition("player")
    local r2 = GetRawNormalizedWorldPosition(zoneid2, x2 + 1000, y2, z2) - GetRawNormalizedWorldPosition(zoneid2, x2, y2, z2)
    Detection.distanceScale = (r1 and r1 ~= 0 and r2) and (r2 / r1) or 1
    LogUtils.Debug("player activated: distanceScale %.3f, pins shared with [%s]", Detection.distanceScale, table.concat(Detection.chained, ", "))
    if not Detection.running then
        EVENT_MANAGER:RegisterForUpdate(AlchemySurveyReroller.name .. "_Sample", 50, SamplePositions)
        EVENT_MANAGER:RegisterForUpdate(AlchemySurveyReroller.name .. "_Name", 100, NamePins)
        Detection.running = true
    end
end

function Detection.Initialize()
    Detection.measure = CreateControl(AlchemySurveyReroller.name .. "_Measure", GuiRoot, CT_CONTROL)
    Detection.measure:Create3DRenderSpace()
    EVENT_MANAGER:RegisterForEvent(AlchemySurveyReroller.name .. "_Deactivated", EVENT_PLAYER_DEACTIVATED, function()
        Detection.pins, Detection.located, Detection.lingering, Detection.liveCount, Detection.locatedCount = {}, {}, {}, 0, 0
    end)
    EVENT_MANAGER:RegisterForEvent(AlchemySurveyReroller.name .. "_Activated", EVENT_PLAYER_ACTIVATED, OnActivated)
    -- every add-on that loads after this one: wrap its callbacks before the first pin arrives
    EVENT_MANAGER:RegisterForEvent(AlchemySurveyReroller.name .. "_Chain", EVENT_ADD_ON_LOADED, Detection.Chain)
    Detection.Chain()
end

function AlchemySurveyReroller_CompassPinAdded(control)
    Detection.OnPinAdded(control)
    HandOn("added", control)
end
function AlchemySurveyReroller_CompassPinRemoved(control)
    Detection.OnPinRemoved(control)
    HandOn("removed", control)
end

AlchemySurveyReroller.Detection = Detection
