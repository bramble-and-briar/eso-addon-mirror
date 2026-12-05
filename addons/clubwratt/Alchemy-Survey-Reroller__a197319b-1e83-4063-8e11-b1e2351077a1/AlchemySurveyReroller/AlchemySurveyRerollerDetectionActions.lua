-- AlchemySurveyRerollerDetectionActions.lua: where are the harvest nodes around me, and what are they called?
-- (HarvestMap's technique, as dev sandbox 3 runs it on console)
--
-- Every HARVEST_NODE compass pin the engine creates is handed to us by the XML (addedAnimation OnPlay/OnStop).
-- Every 50 ms each not-yet-located pin is sampled: strip position -> cot(angle) (Shinni's table), a distance, cast
-- from the camera in the raw world frame. After 3 samples within 3 m the node is located: node.x, node.z.
--
-- THE DISTANCE. HarvestMap takes it from the pin's scale, which is only roughly right (field, dev sandbox 3: a place
-- taken from far lands metres off along the line of sight). The game knows it exactly:
--   GetCenterOveredPinDistance(i)  for a pin under the compass centre, in cm. Field (dev sandbox 3, 1359 readings,
--     2026-11-24): it runs 7-8.5 m while the player harvests the node at his feet and changes while he stands still
--     harvesting, so it is measured from the CAMERA, like the cast.
--   a pin's draw level             for every pin: (2^32 - level) / distance is one constant for all pins at a time,
--     to five digits (6385 at one site, 7534 at another: per zone or session, so it is measured, never assumed).
-- So each pin under the centre calibrates `Detection.k` (levels per cm), and every pin's distance is then read from
-- its level. Until the first pin has passed under the centre in a zone, and whenever the level's distance is far
-- from the scale's, the scale's is used and the place is `rough`: it is taken again once k is known (node.moved).
-- Not known: whether that distance is level (2D) or slanted (3D). Both are worked out with the camera's height above
-- the player's feet and the middle is taken; a reading where they lie more than AMBIGUITY_M apart is not used.
--
-- THE BEST READING. A first place is taken whenever three samples agree, also mid-turn and at the strip's edge. A
-- located node is therefore read again when the reading is a good one - the camera hardly turning, the pin near
-- the strip's centre, twice running the same - and from markedly nearer than the best so far (NEARER): node.bx,
-- node.bz, node.bm (the distance it was read from). An error across the line of sight grows with the distance, so
-- the nearest good reading is the best, and a place moves a few times at most and then stays.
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
local TWO32 = 4294967296
local TURN_MAX = 0.01      -- a good reading: the camera turned less than this since the last tick (rad; 11 degrees a second),
local CENTRE_COT = 0.27    -- the pin within 15 degrees of where the camera looks,
local AMBIGUITY_M = 0.3    -- the level and the slanted distance this close together,
local MIN_M = 3            -- from this far at least,
local AGREE_M, AGREE_PER_M = 0.3, 0.01   -- and the reading before it, a tick ago, within 0.3 m + 1 % of the distance
local NEARER = 0.7         -- a reading replaces the best so far from this share of its distance or nearer
local READ_MAX_M = 150     -- a good reading is taken from this near at most
local AHEAD_COS = 0.95     -- a pin is asked for one only within 18 degrees of where the camera looks
local K_SAME = 0.003       -- two calibrations this close (as a share) are the same constant
local K_MIN_CM = 500       -- a pin this far or farther calibrates
local SCALE_M, SCALE_PER_M = 5, 0.15     -- the level's distance within 5 m + 15 % of the scale's, else it is not believed
Detection.k = nil          -- draw levels per cm of camera distance; nil until a pin has been under the centre here
Detection.kPairs = 0       -- calibrations that agreed with it
Detection.unbelieved = 0   -- pins whose level distance was far from the scale's (since k was set)
local kLogs = 0
local prevFX, prevFY       -- the camera's forward at the last tick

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

---A pin under the compass centre gives its draw level and its distance: the constant between them.
local function Calibrate(level, cm)
    local k = (TWO32 - level) / cm
    if k <= 0 then return end
    local old = Detection.k
    if old and math.abs(k / old - 1) <= K_SAME then
        Detection.kPairs = Detection.kPairs + 1
        return
    end
    Detection.k, Detection.kPairs, Detection.unbelieved = k, 1, 0
    -- places taken with another constant, or with none, are taken again
    for _, node in pairs(Detection.pins) do
        node.exact, node.bx, node.bz, node.bm, node.cx = nil, nil, nil, nil, nil
        node.samplesX[1], node.samplesX[2], node.samplesX[3] = nil, nil, nil
    end
    if kLogs < 20 then
        kLogs = kLogs + 1
        LogUtils.Event("distance: %.1f levels per cm, from a pin %.1fm off%s", k, cm / 100, old and string.format(" (was %.1f)", old) or "")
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
    local _, _, playerH = GetUnitRawWorldPosition("player")
    local up = camZ / 100 - (playerH or camZ) / 100   -- the camera's height above the player's feet
    local left, width = ZO_CompassContainer:GetLeft(), ZO_CompassContainer:GetWidth()
    local fl = math.sqrt(forwardX * forwardX + forwardY * forwardY)
    if fl < 1e-6 then return end   -- looking straight down
    forwardX, forwardY = forwardX / fl, forwardY / fl
    local steady = prevFX ~= nil and forwardX * prevFX + forwardY * prevFY > 0 and math.abs(forwardX * prevFY - forwardY * prevFX) <= TURN_MAX
    prevFX, prevFY = forwardX, forwardY
    local k, scale = Detection.k, Detection.distanceScale
    local now = GetFrameTimeMilliseconds()
    for control, node in pairs(Detection.pins) do
        -- Which pins are worth asking the engine about this tick: one without a place; one placed by its scale
        -- now that the level's distance is known; and, the camera at rest, one that lies ahead and has no good
        -- reading yet or is markedly nearer than its best (worked out from its place, without touching the pin).
        local ask = not node.x or (k ~= nil and not node.exact and not node.unbelieved)
        if not ask and steady and node.exact then
            local dx, dz = node.x - camX, node.z - camY
            local d2 = dx * dx + dz * dz
            local within = node.bm and node.bm * NEARER + 1 or READ_MAX_M
            ask = d2 <= within * within and dx * forwardX + dz * forwardY > AHEAD_COS * math.sqrt(d2)
        end
        local cot, byScale
        if ask then
            cot = Utils.ComputeCotangent(2 * (control:GetCenter() - left) / width - 1)
            byScale = (2 - control:GetScale()) * 100 * scale
        end
        -- pins outside the strip read center 0 / scale 0 until they come into view: skip silently
        if cot and byScale < 190 then
            local distance, exact, apart = byScale, false, 0
            if k then
                local slant = (TWO32 - control:GetDrawLevel()) / k / 100 * scale
                if slant > 0 and math.abs(slant - byScale) <= SCALE_M + SCALE_PER_M * byScale then
                    -- level or slanted: the middle of the two
                    local flat = slant > up and math.sqrt(slant * slant - up * up) or 0
                    apart = slant - flat
                    distance, exact = slant - apart / 2, true
                elseif not node.unbelieved then
                    node.unbelieved = true
                    Detection.unbelieved = Detection.unbelieved + 1
                    if Detection.unbelieved <= 5 then LogUtils.Event("distance: a pin's level says %.1fm, its scale %.1fm: the scale's is used", slant, byScale) end
                end
            end
            local dirX, dirY = forwardX + rightX * cot, forwardY + rightY * cot
            local dl = math.sqrt(dirX * dirX + dirY * dirY)
            local x, z = camX + dirX / dl * distance, camY + dirY / dl * distance
            if not node.x or (exact and not node.exact) then
                -- the first place; or, for a node placed by the scale, the place by its level
                local xs, zs = node.samplesX, node.samplesZ
                -- only the last 3 samples matter (IsStable); shift in place, no allocation
                xs[1], xs[2], xs[3] = xs[2], xs[3], x
                zs[1], zs[2], zs[3] = zs[2], zs[3], z
                if xs[1] and Utils.IsStable(xs, zs) then
                    local again = node.x ~= nil
                    node.x, node.z, node.firstM, node.exact = xs[3], zs[3], distance, exact
                    if again then
                        node.moved = true   -- Survey matches it to its place anew
                    else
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
                    end
                    LogUtils.Debug("located node at %.1f, %.1f (%dm%s)", node.x, node.z, math.floor(distance + 0.5), exact and "" or ", by its scale")
                end
            elseif exact and steady and cot >= -CENTRE_COT and cot <= CENTRE_COT and apart <= AMBIGUITY_M and distance >= MIN_M
                and (not node.bm or distance <= node.bm * NEARER) then
                -- a good reading from markedly nearer than the best so far: taken once the next one agrees with it
                local cx, cz = node.cx, node.cz
                local agree = AGREE_M + AGREE_PER_M * distance
                if cx and now - node.cMs <= 150 and (cx - x) * (cx - x) + (cz - z) * (cz - z) <= agree * agree then
                    node.bx, node.bz, node.bm, node.bup = (cx + x) / 2, (cz + z) / 2, distance, up
                    node.bscale = byScale
                    node.cx = nil
                else
                    node.cx, node.cz, node.cMs = x, z, now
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
            local _, level = c:GetCenterOveredPinLayerAndLevel(i)
            -- the distance the game holds for this pin, beside its draw level (pcall: absent in some builds)
            local ok, cm = pcall(c.GetCenterOveredPinDistance, c, i)
            if ok and type(cm) == "number" and cm >= K_MIN_CM and type(level) == "number" then Calibrate(level, cm) end
            if key then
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
    Detection.k, Detection.kPairs, Detection.unbelieved = nil, 0, 0   -- measured anew in every zone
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
