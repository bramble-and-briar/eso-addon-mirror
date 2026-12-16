--[[
    Crown Beam
    Part of "Bad Batch", a PvP suite for The Elder Scrolls Online (console), by RustedHulk.

    Puts a marker on your group leader (the crown) so the group can find them
    in a fight: a tall beam of light like the one on an Elder Scroll carrier,
    a large crown over their head, or both.

    What add-ons can and can't do here (checked Dec 2026):
      * Add-ons can't create the game's own particle effects, so the real
        Elder Scroll beam can't be copied. Instead we draw our own textures
        in the 3D world with the UI's "3D render space" controls, the same
        method Lib3D, HarvestMap's in-world pins and group icon add-ons use.
        HarvestMap's in-world pins are listed as working on console.
      * 3D markers can't be drawn in dungeons and trials (the game hides
        positions there). Cyrodiil, Imperial City and battlegrounds are fine.

    How it draws:
      * A top-level window gets a 3D render space at origin (0, 0, 0).
      * Each texture gets its own 3D render space, a size in metres
        (Set3DLocalDimensions) and a position from
        WorldPositionToGuiRender3DPosition(GetUnitRawWorldPosition(leader)).
      * Every frame it follows the leader and turns to face the camera.

    Lines marked "GUESS:" are not confirmed in game yet.
]]

local ADDON_NAME = "BadBatch_CrownBeam"

CrownBeam = CrownBeam or {}
local CB = CrownBeam

CB.name        = ADDON_NAME
CB.displayName = "Crown Beam"
CB.version     = "0.7.6"

local SV_VERSION = 1

local TEX_BEAM  = "BadBatch/textures/crownbeam_beam.dds"
local TEX_CROWN = "BadBatch/textures/crownbeam_crown.dds"

-- GUESS: render space units are metres (world units are centimetres).
-- GUESS: a plane with yaw = camera heading faces the camera. If the crown
-- shows edge-on in game, set this to math.pi / 2.
local YAW_OFFSET = 0
local CROWN_ABOVE_FEET = 3.2   -- metres from the leader's feet to the crown's centre

local COLORS = {
    { name = "Gold",   data = "gold",   hex = "FFDF6E" },
    { name = "White",  data = "white",  hex = "FFFFFF" },
    { name = "Blue",   data = "blue",   hex = "6FB7FF" },
    { name = "Cyan",   data = "cyan",   hex = "4FF0FF" },
    { name = "Green",  data = "green",  hex = "5CFF7A" },
    { name = "Red",    data = "red",    hex = "FF4433" },
    { name = "Orange", data = "orange", hex = "FF9A3C" },
    { name = "Purple", data = "purple", hex = "C77DFF" },
}

CB.defaults = {
    enabled       = true,
    style         = "both",   -- "beam", "crown" or "both"
    color         = "gold",
    opacity       = 85,       -- %
    beamHeight    = 40,       -- metres
    beamWidth     = 1.5,      -- metres
    crownSize     = 1.5,      -- metres
    crownReadable = true,     -- grow the crown with distance so it stays readable
    throughWalls  = true,     -- draw on top of walls and hills
    dimNear       = 5,        -- metres; dim the marker when you are this close (0 = never)
    showOnSelf    = false,    -- show it on yourself when you are the crown
    pvpOnly       = true,     -- only in Cyrodiil, Imperial City and battlegrounds
}

local function ColorOf(key)
    for _, c in ipairs(COLORS) do
        if c.data == key then
            local hex = c.hex
            return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
        end
    end
    return 1, 0.87, 0.43
end

local GetPosition = GetUnitRawWorldPosition or GetUnitWorldPosition

---------------------------------------------------------------------------
-- Display
---------------------------------------------------------------------------

local function New3DTexture(parent, name, texture)
    local tex = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    tex.bbTexture = texture
    tex:SetTexture(texture)
    tex:Create3DRenderSpace()
    tex:SetHidden(true)
    return tex
end

function CB:CreateDisplay()
    local wm = WINDOW_MANAGER
    local tlw = wm:CreateTopLevelWindow(ADDON_NAME .. "_TLW")
    tlw:SetMouseEnabled(false)
    tlw:SetDrawLayer(DL_BACKGROUND)
    tlw:Create3DRenderSpace()
    tlw:Set3DRenderSpaceOrigin(0, 0, 0)
    self.tlw = tlw

    -- Two crossed planes, so the beam looks solid from any side even if
    -- the camera-facing turn is off.
    self.beams = {
        New3DTexture(tlw, ADDON_NAME .. "_Beam1", TEX_BEAM),
        New3DTexture(tlw, ADDON_NAME .. "_Beam2", TEX_BEAM),
    }
    for _, beam in ipairs(self.beams) do
        -- 0.4.1: plain alpha blending. Additive ("glow") blending was one of
        -- the unknowns when the beam didn't show on PS5 in 0.4.0.
        if beam.SetBlendMode and TEX_BLEND_MODE_ALPHA then
            beam:SetBlendMode(TEX_BLEND_MODE_ALPHA)
        end
    end
    self.crown = New3DTexture(tlw, ADDON_NAME .. "_Crown", TEX_CROWN)

    -- 0.5.6: shown and hidden by our own per-frame check (CB:HudUp) instead
    -- of a scene fragment. A fragment can get stuck hidden after some screen
    -- changes, which looked like the beam "randomly going away" until a
    -- /reloadui. Also shows while you're on a siege weapon.

    self:ApplyStyle()
end

-- True while the normal game view is up (not a menu or the map).
local HUD_SCENE_NAMES = { "hud", "hudui", "siegeBar", "siegeBarUI" }
function CB:HudUp()
    if not SCENE_MANAGER or not SCENE_MANAGER.IsShowing then return true end
    for _, name in ipairs(HUD_SCENE_NAMES) do
        if SCENE_MANAGER:IsShowing(name) then return true end
    end
    return false
end

-- 0.5.6: throws away and recreates every 3D surface, re-loads the pictures
-- and re-applies the settings. Runs after load screens, respawns, leader
-- changes, big jumps (teleports) and from the "Reset marker" button.
function CB:Rebuild(reason)
    if not self.tlw then return end
    local all = { self.beams[1], self.beams[2], self.crown }
    for _, tex in ipairs(all) do
        if tex.Destroy3DRenderSpace then tex:Destroy3DRenderSpace() end
    end
    if self.tlw.Destroy3DRenderSpace then self.tlw:Destroy3DRenderSpace() end
    self.tlw:Create3DRenderSpace()
    self.tlw:Set3DRenderSpaceOrigin(0, 0, 0)
    for _, tex in ipairs(all) do
        tex:Create3DRenderSpace()
        tex:SetTexture(tex.bbTexture)
        tex:SetHidden(true)
    end
    self.rebuilds = (self.rebuilds or 0) + 1
    self.lastRebuild = reason
    self.lastJumpCheck = nil
    self:ApplyStyle()
end

-- Re-loads a picture if the game dropped it.
function CB:CheckTextures()
    for _, tex in ipairs({ self.beams[1], self.beams[2], self.crown }) do
        if tex.IsTextureLoaded and not tex:IsTextureLoaded() then
            tex:SetTexture(tex.bbTexture)
        end
    end
end

-- Applies the settings that don't change every frame.
function CB:ApplyStyle()
    if not self.tlw then return end
    local sv = self.sv
    local r, g, b = ColorOf(sv.color)
    local useDepth = not sv.throughWalls
    for _, beam in ipairs(self.beams) do
        beam:SetColor(r, g, b, 1)
        beam:Set3DLocalDimensions(sv.beamWidth, sv.beamHeight)
        beam:Set3DRenderSpaceUsesDepthBuffer(useDepth)
    end
    self.crown:SetColor(r, g, b, 1)
    self.crown:Set3DRenderSpaceUsesDepthBuffer(useDepth)
    self:UpdateActive()
end

function CB:HideAll()
    for _, beam in ipairs(self.beams or {}) do beam:SetHidden(true) end
    if self.crown then self.crown:SetHidden(true) end
end

---------------------------------------------------------------------------
-- Who to mark
---------------------------------------------------------------------------

function CB:InAllowedZone()
    if not self.sv.pvpOnly then return true end
    local inAvA = IsPlayerInAvAWorld and IsPlayerInAvAWorld() or false
    local inBG  = IsActiveWorldBattleground and IsActiveWorldBattleground() or false
    return inAvA or inBG
end

-- Returns the unit tag to mark, or nil.
function CB:TargetTag()
    if GetFrameTimeMilliseconds() < (self.previewUntil or 0) then return "player" end
    if not IsUnitGrouped("player") then return nil end
    local tag = GetGroupLeaderUnitTag()
    if not tag or tag == "" then return nil end
    if AreUnitsEqual(tag, "player") then
        return self.sv.showOnSelf and "player" or nil
    end
    if not IsUnitOnline(tag) then return nil end
    return tag
end

---------------------------------------------------------------------------
-- Per-frame update
---------------------------------------------------------------------------

function CB:OnUpdate()
    local hudUp = self:HudUp()
    self.tlw:SetHidden(not hudUp)
    if not hudUp then return end -- a menu or the map is open: keep the last status

    local tag = self:TargetTag()
    if not tag then self.status = "no leader to mark" self:HideAll() return end

    local zoneId, x, y, z = GetPosition(tag)
    local myZone, px, py, pz = GetPosition("player")
    if not zoneId or zoneId ~= myZone or (x == 0 and y == 0 and z == 0) then
        self.status = "no position for " .. tag
        self:HideAll() -- different zone, or the game isn't sending their position
        return
    end
    self.status, self.statusTag = "marking", tag

    -- A big jump in your own position (teleport, respawn, wayshrine) can
    -- shift the game's 3D space: rebuild once to be safe.
    if self.lastJumpCheck then
        local jx, jy, jz = px - self.lastJumpCheck[1], py - self.lastJumpCheck[2], pz - self.lastJumpCheck[3]
        if jx * jx + jy * jy + jz * jz > 5000 * 5000 then -- 50 m in one frame
            self.lastJumpCheck = nil
            self:Rebuild("teleport")
            return
        end
    end
    self.lastJumpCheck = self.lastJumpCheck or {}
    self.lastJumpCheck[1], self.lastJumpCheck[2], self.lastJumpCheck[3] = px, py, pz

    local sv = self.sv
    local rx, ry, rz = WorldPositionToGuiRender3DPosition(x, y, z)
    local yaw = (GetPlayerCameraHeading and GetPlayerCameraHeading() or 0) + YAW_OFFSET

    -- Distance in metres (world units are cm).
    local dx, dy, dz = (x - px) / 100, (y - py) / 100, (z - pz) / 100
    local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
    self.statusDist = dist

    local alpha = sv.opacity / 100
    if tag ~= "player" and sv.dimNear > 0 and dist < sv.dimNear * 2 then
        -- Fade from full at 2x the distance down to 60% at the distance.
        local t = zo_clamp((dist - sv.dimNear) / sv.dimNear, 0, 1)
        alpha = alpha * (0.6 + 0.4 * t)
    end

    local showBeam  = sv.style == "beam" or sv.style == "both"
    local showCrown = sv.style == "crown" or sv.style == "both"

    for i, beam in ipairs(self.beams) do
        if showBeam then
            -- The texture's origin is its centre, so lift it by half its height.
            beam:Set3DRenderSpaceOrigin(rx, ry + sv.beamHeight / 2, rz)
            beam:Set3DRenderSpaceOrientation(0, yaw + (i - 1) * math.pi / 2, 0)
            beam:SetAlpha(alpha)
            beam:SetHidden(false)
        else
            beam:SetHidden(true)
        end
    end

    if showCrown then
        local size = sv.crownSize
        if sv.crownReadable and dist > 15 then
            size = size * math.min(dist / 15, 8) -- keeps about the same size on screen
        end
        self.crown:Set3DLocalDimensions(size, size)
        self.crown:Set3DRenderSpaceOrigin(rx, ry + CROWN_ABOVE_FEET + size / 2, rz)
        self.crown:Set3DRenderSpaceOrientation(0, yaw, 0)
        self.crown:SetAlpha(math.min(1, alpha + 0.15))
        self.crown:SetHidden(false)
    else
        self.crown:SetHidden(true)
    end
end

-- Runs the per-frame update only when there could be something to draw.
function CB:UpdateActive()
    local previewing = GetFrameTimeMilliseconds() < (self.previewUntil or 0)
    local masterOn = not (BadBatch and BadBatch.IsEnabled) or BadBatch:IsEnabled()
    local want = previewing or (masterOn and self.sv.enabled and IsUnitGrouped("player") and self:InAllowedZone())
    if want and not self.running then
        -- 0.5.6: an error in one frame no longer stops the marker for good.
        EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_Update", 0, function()
            self.lastTick = GetFrameTimeMilliseconds()
            local ok, err = pcall(self.OnUpdate, self)
            if not ok then
                self.lastError = tostring(err)
                self.errors = (self.errors or 0) + 1
                self:HideAll()
            end
        end)
        self.running = true
        self.lastTick = GetFrameTimeMilliseconds()
    elseif not want and self.running then
        EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_Update")
        self.running = false
        self:HideAll()
    end
end

-- One line for the menu: what the marker is doing right now.
function CB:StatusText()
    if not self.tlw then return "Display not created" end
    if not self.running then
        local masterOn = not (BadBatch and BadBatch.IsEnabled) or BadBatch:IsEnabled()
        if not masterOn then return "Off (The Bad Batch is off)" end
        if not self.sv.enabled then return "Off" end
        if not IsUnitGrouped("player") then return "Waiting: not in a group" end
        if not self:InAllowedZone() then return "Waiting: not in a PvP zone" end
        return "Not running"
    end
    if self.status == "marking" then
        local name = GetUnitDisplayName(self.statusTag) or self.statusTag or ""
        if self.statusTag == "player" then name = "you" end
        return string.format("Marking %s, %d m away", name, zo_round(self.statusDist or 0))
    end
    return "Running: " .. (self.status or "starting")
end

-- Second status line: how often it has repaired itself (for bug reports).
function CB:RepairText()
    local text = string.format("Repairs: %d", self.rebuilds or 0)
    if self.lastRebuild then text = text .. " (last: " .. self.lastRebuild .. ")" end
    if self.errors and self.errors > 0 then
        text = text .. string.format(" - errors: %d", self.errors)
    end
    return text
end

-- The "Reset marker" button and /crownbeam reset.
function CB:Reset()
    if self.running then
        EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_Update")
        self.running = false
    end
    self:Rebuild("reset")
end

-- Shows the marker on yourself for 10 seconds (no group needed).
function CB:Preview()
    self.previewUntil = GetFrameTimeMilliseconds() + 10000
    self:UpdateActive()
    zo_callLater(function() self:UpdateActive() end, 10100)
end

function CB:RegisterEvents()
    local function Update() self:UpdateActive() end
    if BadBatch and BadBatch.OnEnabledChanged then BadBatch:OnEnabledChanged(Update) end
    local em = EVENT_MANAGER

    -- 0.5.1: on a fresh login (not /reloadui) the group, the leader and the
    -- zone are often not known yet when EVENT_PLAYER_ACTIVATED fires, and the
    -- events that come later weren't all listened to, so the marker never
    -- switched on. Now it re-checks after loading, listens to more group
    -- events, and has a slow safety check every 2 seconds.
    em:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        -- Rebuild the 3D space after every load screen.
        self:Rebuild("load screen")
        Update()
        zo_callLater(Update, 1000)
        zo_callLater(Update, 3000)
        zo_callLater(Update, 8000)
    end)
    em:RegisterForEvent(ADDON_NAME, EVENT_GROUP_MEMBER_JOINED, Update)
    em:RegisterForEvent(ADDON_NAME .. "_Left", EVENT_GROUP_MEMBER_LEFT, Update)
    em:RegisterForEvent(ADDON_NAME, EVENT_GROUP_UPDATE, Update)
    em:RegisterForEvent(ADDON_NAME, EVENT_LEADER_UPDATE, function()
        self:Rebuild("new leader")
        Update()
    end)
    if EVENT_PLAYER_ALIVE then
        em:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ALIVE, function()
            self:Rebuild("respawn")
            Update()
        end)
    end
    if EVENT_GROUP_MEMBER_CONNECTED_STATUS then
        em:RegisterForEvent(ADDON_NAME, EVENT_GROUP_MEMBER_CONNECTED_STATUS, Update)
    end
    if EVENT_UNIT_CREATED then
        em:RegisterForEvent(ADDON_NAME .. "_UnitCreated", EVENT_UNIT_CREATED, Update)
        em:AddFilterForEvent(ADDON_NAME .. "_UnitCreated", EVENT_UNIT_CREATED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    end
    if EVENT_ZONE_CHANGED then
        em:RegisterForEvent(ADDON_NAME, EVENT_ZONE_CHANGED, Update)
    end
    -- Safety net every 2 seconds: switch on if needed, restart the per-frame
    -- update if it has stalled, and re-load dropped pictures every 30 s.
    local watchCount = 0
    em:RegisterForUpdate(ADDON_NAME .. "_Watch", 2000, function()
        if self.running and GetFrameTimeMilliseconds() - (self.lastTick or 0) > 4000 then
            EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_Update")
            self.running = false
            self:Rebuild("stalled")
        end
        Update()
        watchCount = watchCount + 1
        if watchCount >= 15 then
            watchCount = 0
            if self.running then self:CheckTextures() end
        end
    end)
end

---------------------------------------------------------------------------
-- Settings (Bad Batch menu)
---------------------------------------------------------------------------

function CB:RegisterBadBatchMenu()
    if not (BadBatch and BadBatch.RegisterTool) then return end
    local sv, def = self.sv, self.defaults
    local function Apply() self:ApplyStyle() end

    local function Toggle(key, label, tooltip, disabled)
        return {
            type = "toggle", label = label, tooltip = tooltip, default = def[key],
            get = function() return sv[key] end,
            set = function(value) sv[key] = value; Apply() end,
            disabled = disabled,
        }
    end
    local function Slider(key, label, tooltip, min, max, step, disabled)
        return {
            type = "slider", label = label, tooltip = tooltip, default = def[key],
            min = min, max = max, step = step,
            get = function() return sv[key] end,
            set = function(value) sv[key] = value; Apply() end,
            disabled = disabled,
        }
    end
    local function Off() return not sv.enabled end
    local function NoBeam() return not sv.enabled or sv.style == "crown" end
    local function NoCrown() return not sv.enabled or sv.style == "beam" end

    local colorChoices = {}
    for _, c in ipairs(COLORS) do colorChoices[#colorChoices + 1] = { name = c.name, data = c.data } end

    BadBatch:RegisterTool({
        id = "crownbeam",
        icon = "BadBatch/textures/crownbeam_crown.dds",
        name = "Crown Beam",
        order = 30,
        isOn = function() return sv.enabled end,
        description = "Marks your group leader (the crown) with a beam of light, a large crown, or both, so the group can find them.",
        pages = {
            {
                name = "Marker",
                description = "What the crown's marker looks like.",
                options = {
                    Toggle("enabled", "Enabled", "Marks your group leader (the crown) so you can find them."),
                    { type = "button", label = "Preview on me", buttonText = "PREVIEW",
                      tooltip = "Shows the marker on you for 10 seconds so you can see the style and colour. Close the menu to see it.",
                      onClick = function() self:Preview() end },
                    { type = "choice", label = "Style", default = def.style,
                      tooltip = "A tall beam of light, a large crown over their head, or both.",
                      choices = {
                          { name = "Beam", data = "beam" },
                          { name = "Large crown", data = "crown" },
                          { name = "Both", data = "both" },
                      },
                      get = function() return sv.style end,
                      set = function(value) sv.style = value; Apply() end,
                      disabled = Off },
                    { type = "choice", label = "Colour", default = def.color,
                      tooltip = "Colour of the beam and crown.",
                      choices = colorChoices,
                      get = function() return sv.color end,
                      set = function(value) sv.color = value; Apply() end,
                      disabled = Off },
                    Slider("opacity", "Opacity (%)", "How strong the marker is.", 20, 100, 5, Off),
                    { type = "button", label = "Reset marker", buttonText = "RESET",
                      tooltip = "Rebuilds the marker if it ever stops showing. No /reloadui needed.",
                      onClick = function() self:Reset() end },
                    { type = "info", label = "Status", diag = true, value = function() return self:StatusText() end },
                    { type = "info", label = "Repairs", diag = true, value = function() return self:RepairText() end },
                },
            },
            {
                name = "Size",
                description = "How big the beam and crown are, in metres.",
                options = {
                    Slider("beamHeight", "Beam height (m)", "How tall the beam is.", 10, 100, 5, NoBeam),
                    Slider("beamWidth", "Beam width (m)", "How wide the beam is.", 0.5, 5, 0.5, NoBeam),
                    Slider("crownSize", "Crown size (m)", "Size of the crown up close.", 1, 4, 0.5, NoCrown),
                    Toggle("crownReadable", "Grow crown with distance", "Makes the crown bigger when the leader is far away, so it stays easy to see.", NoCrown),
                },
            },
            {
                name = "When",
                description = "Where and when the marker shows.",
                options = {
                    Toggle("pvpOnly", "Only in PvP zones", "Only in Cyrodiil, Imperial City and battlegrounds.", Off),
                    Toggle("throughWalls", "Show through walls", "Draws the marker over walls and hills. Off hides it behind them.", Off),
                    Slider("dimNear", "Dim when closer than (m)", "Fades the marker when you're near the crown. 0 never dims.", 0, 20, 1, Off),
                    Toggle("showOnSelf", "Show on me when I'm the crown", "Shows the marker on you when you lead the group.", Off),
                },
            },
        },
    })
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function CB:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("CrownBeam_SV", SV_VERSION, nil, self.defaults)
    local validStyle = { beam = true, crown = true, both = true }
    if not validStyle[self.sv.style] then self.sv.style = self.defaults.style end

    self:CreateDisplay()
    self:RegisterBadBatchMenu()
    self:RegisterEvents()

    SLASH_COMMANDS["/crownbeam"] = function(arg)
        if arg and zo_strlower(arg) == "reset" then self:Reset() else self:Preview() end
    end
end

-- Bundled in the Bad Batch add-on: wait for "BadBatch" to load.
local HOST_ADDON = "BadBatch"

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= HOST_ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    CB:Initialize()
end)
