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
CB.version     = "1.6.4"

local SV_VERSION = 1

local TEX_BEAM  = "BadBatch/textures/crownbeam_beam.dds"
local TEX_CROWN = "BadBatch/textures/crownbeam_crown.dds"

-- GUESS: render space units are metres (world units are centimetres).
-- GUESS: a plane with yaw = camera heading faces the camera. If the crown
-- shows edge-on in game, set this to math.pi / 2.
local YAW_OFFSET = 0
local CROWN_ABOVE_FEET = 3.2   -- metres from the leader's feet to the crown's centre

-- 0.8.1 style guide: the brand accents from the menu (BadBatch.style).
-- "cyan" (dropped) reads as blue.
local COLORS = {}
do
    local style = BadBatch and BadBatch.style
    for _, c in ipairs(style and style.accents or {}) do
        COLORS[#COLORS + 1] = { name = c.name, data = c.data, hex = c.hex }
    end
    if #COLORS == 0 then COLORS[1] = { name = "Gold", data = "gold", hex = "FFDF6E" } end
end
local OLD_COLOR = { cyan = "blue", yellow = "gold" }

CB.defaults = {
    enabled       = true,
    style         = "beam",   -- "beam", "crown" or "both" (0.8.3 first-time default: beam)
    color         = "red",    -- 0.8.3 first-time default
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
    key = OLD_COLOR[key] or key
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
    return tex -- picture and 3D surface: CB:CreateDisplay
end

-- 1.1.9: a /reloadui always brought a vanished marker back, and re-making
-- the 3D surfaces on the same controls (0.5.6) did not. A reload makes
-- brand-new controls, so a rebuild switches to a different set of controls.
-- 1.6.3 (PS5 "Low Add-On memory", RustedHulk): controls can't be deleted, so
-- a new set on every rebuild (every 2 minutes and after each menu) added up
-- all session. Rebuilds now take turns through MARKER_SETS sets. GUESS: a set
-- that stopped drawing works again after its rest with new 3D surfaces; if
-- not, the next rebuild moves on to another set. The Reset marker button
-- still makes a brand-new set.
local MARKER_SETS = 6

function CB:MakeSet()
    self.generation = (self.generation or 0) + 1
    local gen = self.generation
    local tlw = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_TLW" .. gen)
    tlw:SetMouseEnabled(false)
    tlw:SetDrawLayer(DL_BACKGROUND)
    -- Two crossed planes, so the beam looks solid from any side even if
    -- the camera-facing turn is off.
    local set = {
        tlw = tlw,
        beams = {
            New3DTexture(tlw, ADDON_NAME .. "_Beam1_" .. gen, TEX_BEAM),
            New3DTexture(tlw, ADDON_NAME .. "_Beam2_" .. gen, TEX_BEAM),
        },
    }
    for _, beam in ipairs(set.beams) do
        -- 0.4.1: plain alpha blending. Additive ("glow") blending was one of
        -- the unknowns when the beam didn't show on PS5 in 0.4.0.
        if beam.SetBlendMode and TEX_BLEND_MODE_ALPHA then
            beam:SetBlendMode(TEX_BLEND_MODE_ALPHA)
        end
    end
    set.crown = New3DTexture(tlw, ADDON_NAME .. "_Crown_" .. gen, TEX_CROWN)
    set.parts = { set.beams[1], set.beams[2], set.crown }
    return set
end

-- Puts the next set to use. brandNew: replace that set with new controls.
function CB:CreateDisplay(brandNew)
    self.sets = self.sets or {}
    self.setIndex = (self.setIndex or 0) % MARKER_SETS + 1
    local set = self.sets[self.setIndex]
    if brandNew or not set then
        set = self:MakeSet()
        self.sets[self.setIndex] = set
    end
    local tlw = set.tlw
    tlw:Create3DRenderSpace()
    tlw:Set3DRenderSpaceOrigin(0, 0, 0)
    tlw:SetHidden(false)
    for _, tex in ipairs(set.parts) do
        tex:Create3DRenderSpace()
        tex:SetTexture(tex.bbTexture)
        tex:SetHidden(true)
    end
    self.tlw, self.beams, self.crown, self.parts = tlw, set.beams, set.crown, set.parts

    -- 0.5.6: shown and hidden by our own per-frame check (CB:HudUp) instead
    -- of a scene fragment. A fragment can get stuck hidden after some screen
    -- changes. 1.1.9: the window itself now stays shown; only the beam and
    -- crown textures are hidden in menus (hiding a 3D window is a suspect).
    self.builtAt = GetFrameTimeMilliseconds()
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
function CB:Rebuild(reason, brandNew)
    if not self.tlw then return end
    -- Rest the old set.
    for _, tex in ipairs(self.parts) do
        tex:SetHidden(true)
        if tex.Destroy3DRenderSpace then tex:Destroy3DRenderSpace() end
    end
    self.tlw:SetHidden(true)
    if self.tlw.Destroy3DRenderSpace then self.tlw:Destroy3DRenderSpace() end
    self:CreateDisplay(brandNew)
    self.rebuilds = (self.rebuilds or 0) + 1
    self.lastRebuild = reason
    self.lastJumpCheck = nil
    -- 0.7.7: start the map scale's next sample afresh (keeps the scale itself).
    if self.cal then self.cal.anchor = nil end
    self.fresh = nil
end

-- Re-loads a picture if the game dropped it.
function CB:CheckTextures()
    for _, tex in ipairs(self.parts) do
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
-- Leader position (0.7.7)
---------------------------------------------------------------------------

-- 0.7.7 (reports of the marker vanishing, or getting stuck in one place):
-- GUESS: the game only streams a player's exact 3D position while they are
-- near you. Further away, GetUnitRawWorldPosition can keep returning the
-- last spot it knew (marker stuck there) or nothing (marker gone). The map
-- position of group members keeps updating across the whole zone, so:
--   * The leader's 3D position counts as "frozen" when it hasn't changed
--     for 1.5 s while their map pin has moved.
--   * When it is frozen or missing, the marker is placed from the map
--     instead: your own position plus the map distance between you,
--     converted to metres with a scale learned as you (or the leader, while
--     close) move. Height is taken from you, which the tall beam hides.
--   * With no usable map scale yet, the marker is hidden rather than left
--     stuck in the wrong place.
local FROZEN_MS = 1500

local function MapPos(tag)
    if not GetMapPlayerPosition then return nil end
    local nx, ny, _, shown = GetMapPlayerPosition(tag)
    if shown == false or not nx or (nx == 0 and ny == 0) then return nil end
    return nx, ny
end

local function MapKey()
    if GetCurrentMapId then return GetCurrentMapId() end
    if GetMapTileTexture then return GetMapTileTexture() end
    return "map"
end

-- Learns map-to-world scale (cm per map unit, per axis) from two points
-- whose world and map positions are both known.
function CB:LearnScale(dwx, dwz, dnx, dny, minCm)
    local cal = self.cal
    minCm = minCm or 3000
    -- A whole map is somewhere between 200 m and 2000 km across; anything
    -- else is a bad sample (map pin not caught up yet).
    local function Plausible(v) return math.abs(v) > 20000 and math.abs(v) < 200000000 end
    if math.abs(dwx) > minCm and math.abs(dnx) > 1e-5 then
        local sx = dwx / dnx
        if Plausible(sx) and (not cal.sx or (sx > 0) == (cal.sx > 0)) then
            cal.sx = cal.sx and (cal.sx * 0.7 + sx * 0.3) or sx
        end
    end
    if math.abs(dwz) > minCm and math.abs(dny) > 1e-5 then
        local sz = dwz / dny
        if Plausible(sz) and (not cal.sz or (sz > 0) == (cal.sz > 0)) then
            cal.sz = cal.sz and (cal.sz * 0.7 + sz * 0.3) or sz
        end
    end
end

function CB:Calibrate(px, pz, pnx, pny)
    local key = MapKey()
    if not self.cal or self.cal.map ~= key then
        self.cal = { map = key } -- different map, different scale
    end
    if not pnx then return end
    local a = self.cal.anchor
    if not a then
        self.cal.anchor = { px, pz, pnx, pny }
        return
    end
    local dwx, dwz = px - a[1], pz - a[2]
    if dwx * dwx + dwz * dwz > 3000 * 3000 then -- moved 30 m since the anchor
        self:LearnScale(dwx, dwz, pnx - a[3], pny - a[4])
        self.cal.anchor = { px, pz, pnx, pny }
    end
end

-- Returns x, y, z (world cm) for the tag and how it was found ("live" or
-- "map"), or nil and a reason.
function CB:LeaderPosition(tag, px, py, pz)
    local zoneId, x, y, z = GetPosition(tag)
    local myZone = GetPosition("player")
    local pnx, pny = MapPos("player")
    self:Calibrate(px, pz, pnx, pny)
    if tag == "player" then return px, py, pz, "live" end

    local lnx, lny = MapPos(tag)
    local now = GetFrameTimeMilliseconds()
    local rawOk = zoneId and zoneId == myZone and not (x == 0 and y == 0 and z == 0)

    -- Track when the 3D position last changed, and where the map pin was then.
    local f = self.fresh
    if not f or f.tag ~= tag then
        f = { tag = tag }
        self.fresh = f
    end
    local frozen = false
    if rawOk then
        if f.x ~= x or f.y ~= y or f.z ~= z then
            f.x, f.y, f.z, f.since, f.nx, f.ny = x, y, z, now, lnx, lny
            -- While it is live, the leader teaches the scale too, but only
            -- from 100 m+ apart (their map pin can lag a little behind).
            if lnx and pnx then self:LearnScale(x - px, z - pz, lnx - pnx, lny - pny, 10000) end
        elseif lnx and not f.nx then
            f.nx, f.ny = lnx, lny
        elseif lnx and f.nx and now - (f.since or now) > FROZEN_MS then
            local dnx, dny = lnx - f.nx, lny - f.ny
            local moved
            if self.cal.sx and self.cal.sz then
                local mx, mz = dnx * self.cal.sx, dny * self.cal.sz
                moved = mx * mx + mz * mz > 800 * 800 -- pin moved 8 m
            else
                moved = math.abs(dnx) + math.abs(dny) > 0.002
            end
            frozen = moved
        elseif not lnx and pnx and now - (f.since or now) > 10000 then
            -- Not moved for 10 s and gone from the map (e.g. a load screen
            -- on their side): the 3D position is likely left over.
            return nil, "leader not on the map"
        end
    end

    if rawOk and not frozen then return x, y, z, "live" end

    -- Fall back to the map.
    if lnx and pnx and self.cal.sx and self.cal.sz then
        self.mapUses = (self.mapUses or 0) + (self.lastSource ~= "map" and 1 or 0)
        return px + (lnx - pnx) * self.cal.sx, py, pz + (lny - pny) * self.cal.sz, "map"
    end
    if frozen then return nil, "position frozen, learning map scale" end
    return nil, "no position for " .. tag
end

---------------------------------------------------------------------------
-- Per-frame update
---------------------------------------------------------------------------

function CB:OnUpdate()
    local hudUp = self:HudUp()
    if not hudUp then
        -- A menu or the map is open: hide the marker, keep the last status.
        if not self.inMenuSince then
            self.inMenuSince = GetFrameTimeMilliseconds()
            self:HideAll()
        end
        return
    end
    if self.inMenuSince then
        -- 1.1.9: back from a menu, the map, a store or the like: make a fresh
        -- marker, as a /reloadui would (only after more than a second away).
        local away = GetFrameTimeMilliseconds() - self.inMenuSince
        self.inMenuSince = nil
        if away > 1000 then
            self:Rebuild("back from menu")
            return
        end
    end
    -- 1.1.9: and a fresh marker every 2 minutes while marking, so a marker
    -- that stopped drawing without any menu or event comes back by itself.
    if self.status == "marking" and GetFrameTimeMilliseconds() - (self.builtAt or 0) > 120000 then
        self:Rebuild("timed refresh")
        return
    end

    local tag = self:TargetTag()
    if not tag then self.status = "no leader to mark" self:HideAll() return end

    local _, px, py, pz = GetPosition("player")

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

    local x, y, z, source = self:LeaderPosition(tag, px, py, pz)
    if not x then
        self.status, self.lastSource = y, nil
        self:HideAll() -- different zone, or the game isn't sending their position
        return
    end
    self.status, self.statusTag, self.lastSource = "marking", tag, source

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
        return string.format("Marking %s, %d m away%s", name, zo_round(self.statusDist or 0),
            self.lastSource == "map" and " (from map)" or "")
    end
    return "Running: " .. (self.status or "starting")
end

-- Second status line: how often it has repaired itself (for bug reports).
function CB:RepairText()
    local text = string.format("Repairs: %d, marker sets made: %d", self.rebuilds or 0, self.generation or 0)
    if self.lastRebuild then text = text .. " (last: " .. self.lastRebuild .. ")" end
    if self.mapUses and self.mapUses > 0 then
        text = text .. string.format(" - map fallbacks: %d", self.mapUses)
    end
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
    self:Rebuild("reset", true)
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
    local function Slider(key, label, tooltip, min, max, step, disabled, unit, valueText)
        return {
            type = "slider", label = label, tooltip = tooltip, default = def[key],
            min = min, max = max, step = step, unit = unit, valueText = valueText,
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
                description = "What the crown's marker looks like. If the beam goes missing, press RESET below. If it still doesn't come back, type /reloadui in chat.",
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
                    Slider("opacity", "Opacity", "How strong the marker is.", 20, 100, 5, Off, "%"),
                    { type = "button", label = "Reset marker", buttonText = "RESET",
                      tooltip = "Rebuilds the marker if it ever stops showing. If the beam still doesn't come back, type /reloadui in chat.",
                      onClick = function() self:Reset() end },
                    { type = "info", label = "Status", diag = true, value = function() return self:StatusText() end },
                    { type = "info", label = "", diag = true, value = function() return self:RepairText() end },
                },
            },
            {
                name = "Size",
                description = "How big the beam and crown are, in metres.",
                options = {
                    Slider("beamHeight", "Beam height", "How tall the beam is.", 10, 100, 5, NoBeam, " m"),
                    Slider("beamWidth", "Beam width", "How wide the beam is.", 0.5, 5, 0.5, NoBeam, " m"),
                    Slider("crownSize", "Crown size", "Size of the crown up close.", 1, 4, 0.5, NoCrown, " m"),
                    Toggle("crownReadable", "Grow crown with distance", "Makes the crown bigger when the leader is far away, so it stays easy to see.", NoCrown),
                },
            },
            {
                name = "When",
                description = "Where and when the marker shows.",
                options = {
                    Toggle("pvpOnly", "Only in PvP zones", "Only in Cyrodiil, Imperial City and battlegrounds.", Off),
                    Toggle("throughWalls", "Show through walls", "Draws the marker over walls and hills. Off hides it behind them.", Off),
                    Slider("dimNear", "Dim when closer than", "Fades the marker when you're near the crown. 0 never dims.", 0, 20, 1, Off, " m",
                        function(v) v = zo_round(v or 0) return v == 0 and "Never" or (v .. " m") end),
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
    if OLD_COLOR[self.sv.color] then self.sv.color = OLD_COLOR[self.sv.color] end -- 0.8.1 brand colours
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
