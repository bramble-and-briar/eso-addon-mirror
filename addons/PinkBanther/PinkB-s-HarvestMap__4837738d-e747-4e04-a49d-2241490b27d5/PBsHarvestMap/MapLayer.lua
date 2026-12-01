-- The icons on the minimap.
--
-- WHERE THEY ARE DRAWN. PB's MiniMap is the game's own map window parked on the HUD. The icons are children of
-- ZO_WorldMapContainer, the control that holds the map's tiles and the game's own pins, so the game moves them when the map
-- pans (no work here while walking) and everything that cuts the tiles cuts them too: the map's scroll window, and the
-- circle PB's MiniMap cuts out of it (SetCircularClip on ZO_WorldMapScroll). They sit below the game's own pins and below
-- PB's MiniMap's frames (tier HIGH, layer OVERLAY).
--
-- NOTHING STICKS OUT. Besides the clip, an icon is only shown while the whole of it is inside the shape on show
-- (Fits below): the circle of the compass style, the rectangle less the torn paper's reach of the parchment style, or the
-- plain rectangle. It does not depend on the clip working.
--
-- THE FULL MAP IS LEFT ALONE. The layer is hidden as soon as a map scene starts to show, and shown only on the HUD.
--
-- WHERE A NODE IS ON THE MAP. The game says where the player is on the open map (GetMapPlayerPosition) and in the world. The
-- map is the world by a 2x2 matrix (normally one scale and no turn: world +X is east and +Z south, measured on a PS5 by PB's
-- PlayerMarkerExtension), which is estimated from GetNormalizedWorldPosition, fitted to the player's own movement after 15 m,
-- and kept in the saved variables per map after 60 m. A node is then its world offset from the ANCHOR, a point where map and
-- world were read together -- taken while the player stands still where possible, because the two need not be read off
-- the same moment while riding (0.2.1 paired them on the move: icons up to 2 m off).
-- The open map is asked about only while it is a zone or sub-zone map on the HUD: on a console, one frame of such a question
-- with all of Tamriel open has filled the add-on memory pool (PB's MiniMap, PB's CyrodiilAlert).
local A = PBS_HARVESTMAP

-- made once: a name built per use would be garbage
A.MAP_FILES, A.PIN_FILES = {}, {}
for kind = 1, A.TYPES do
	A.MAP_FILES[kind] = string.format("PBsHarvestMap/assets/map%02d.dds", kind)
	A.PIN_FILES[kind] = string.format("PBsHarvestMap/assets/pin%02d.dds", kind)
end
local MARGIN = 2 -- pixels kept free inside the edge: the map may pan this far between two looks
local CIRCLE_FRAMED, CIRCLE_BARE = 0.42, 0.49 -- PB's MiniMap Compass.lua: the cut, as a part of the smaller side
local CORNER = 1.4143 -- an icon is a square: its corners reach this much farther than its sides
local PAPER = 0.03 -- how far the torn sheet reaches in over the map (measured on its texture: 12 of 444 texels)
local FIRST_CM, SURE_CM = 1500, 6000 -- walked before the map is measured, kept
local AGREE, FINE, LAG_CM = 0.03, 0.004, 400
local JUMP_CM = 100000 -- farther than this between two looks is not walking
local MAX_TURN = 0.2
local SAMPLE_CM = 500 -- walked between two pairs
local AFFINE_CM = 1500 -- the movement must spread this far in every direction before the two axes are measured apart
local PLAIN = 0.01 -- a turn or a difference of the axes smaller than this is noise
local STILL_CM, ANCHOR_CM, DRIFT_CM = 15, 10000, 600
local STEP_CM = 20000 -- the step the scale is estimated with

local abs, floor, min, max, sqrt = math.abs, math.floor, math.min, math.max, math.sqrt

A.map = { pins = {}, used = 0, shown = false, why = "not started", halfWidthCm = nil, reachCm = 0, inside = 0 }

-- ---------------------------------------------------------------------------------------
-- Is the minimap on show?
-- ---------------------------------------------------------------------------------------

local HOSTS = { "HUD_SCENE", "HUD_UI_SCENE", "SIEGE_BAR_SCENE", "SIEGE_BAR_UI_SCENE", "LOOT_SCENE" }

function A.OnHud()
	for i = 1, #HOSTS do
		local scene = _G[HOSTS[i]]
		if scene and scene:IsShowing() then
			return true
		end
	end
	return false
end

local function MapSceneUp()
	return (GAMEPAD_WORLD_MAP_SCENE ~= nil and GAMEPAD_WORLD_MAP_SCENE:IsShowing())
		or (WORLD_MAP_SCENE ~= nil and WORLD_MAP_SCENE:IsShowing())
end

function A.MinimapShowing()
	if not ZO_WorldMap or not ZO_WorldMapScroll or not ZO_WorldMapContainer or ZO_WorldMap:IsHidden() then
		return false, "the map window is not on the HUD (no minimap)"
	end
	if MapSceneUp() then
		return false, "the full map is open"
	end
	return true
end

-- ---------------------------------------------------------------------------------------
-- The shape
-- ---------------------------------------------------------------------------------------

A.shape = { kind = "rectangle", cx = 0, cy = 0, a = 0, b = 0, w = 0, h = 0 }

-- The part of the screen the icons may use: the circle's radius in `a`, or half the width and height in `a` and `b`.
function A:ReadShape()
	local shape = self.shape
	local scroll = ZO_WorldMapScroll
	local w, h = scroll:GetDimensions()
	shape.w, shape.h = w, h
	shape.cx, shape.cy = scroll:GetCenter()
	local mini = PBS_MINIMAP
	local account = type(mini) == "table" and type(mini.account) == "table" and mini.account or nil
	local style = account and account.mapStyle
	if account and (mini.compassClipApplied or style == "compass") then
		shape.kind = "circle"
		shape.a = min(w, h) * (account.showBorder and CIRCLE_FRAMED or CIRCLE_BARE)
		shape.b = shape.a
	elseif account and account.showBorder and (mini.parchmentActive or style == "parchment") then
		shape.kind = "parchment"
		shape.a, shape.b = w * (0.5 - PAPER), h * (0.5 - PAPER)
	else
		shape.kind = "rectangle"
		shape.a, shape.b = w * 0.5, h * 0.5
	end
	return shape
end

-- Is the whole of an icon inside the shape? dx, dy = its centre from the middle of the map window, half = half its size.
function A.Fits(shape, dx, dy, half)
	if shape.kind == "circle" then
		local room = shape.a - half * CORNER - MARGIN
		return room > 0 and dx * dx + dy * dy <= room * room
	end
	half = half + MARGIN
	return abs(dx) <= shape.a - half and abs(dy) <= shape.b - half
end

-- ---------------------------------------------------------------------------------------
-- Controls
-- ---------------------------------------------------------------------------------------

function A:CreateMapLayer()
	local m = self.map
	if m.layer then
		return true
	end
	local container = ZO_WorldMapContainer
	if not container then
		return false
	end
	local layer = WINDOW_MANAGER:CreateControl("PBsHarvestMapLayer", container, CT_CONTROL)
	layer:SetMouseEnabled(false)
	layer:SetAnchor(TOPLEFT, container, TOPLEFT, 0, 0)
	layer:SetAnchor(BOTTOMRIGHT, container, BOTTOMRIGHT, 0, 0)
	layer:SetHidden(true)
	m.layer = layer
	return true
end

-- As many icons as are needed, made when they are needed for the first time.
function A:EnsurePins(n)
	local m = self.map
	local size, alpha = self.sv.mapSize, self.sv.mapOpacity / 100
	for i = #m.pins + 1, n do
		local pin = WINDOW_MANAGER:CreateControl("PBsHarvestMapPin" .. i, m.layer, CT_TEXTURE)
		pin:SetMouseEnabled(false)
		pin:SetDrawTier(DT_HIGH)
		pin:SetDrawLayer(DL_CONTROLS)
		pin:SetDrawLevel(5) -- the game's pins start at 10
		pin:SetDimensions(size, size)
		pin:SetAlpha(alpha)
		pin:SetHidden(true)
		m.pins[i] = { control = pin, hidden = true, nx = 0, ny = 0, px = 0, py = 0 }
	end
end

function A:ApplyMapLook()
	local m = self.map
	for i = 1, #m.pins do
		local control = m.pins[i].control
		control:SetDimensions(self.sv.mapSize, self.sv.mapSize)
		control:SetAlpha(self.sv.mapOpacity / 100)
	end
end

local function SetShown(m, shown, why)
	m.why = why
	if m.shown ~= shown then
		m.shown = shown
		if m.layer then
			m.layer:SetHidden(not shown)
		end
	end
end

function A:HideMap(why)
	SetShown(self.map, false, why)
end

-- ---------------------------------------------------------------------------------------
-- The scale of the open map
-- ---------------------------------------------------------------------------------------

-- The matrix from the game's normalised position: a step along each axis of the ground. Which map that answers for is not
-- certain (the open one or the zone's own): the two guesses differ only in a city, and sv.nwZone remembers which one
-- walking proved right. It has no noise, so a measurement that agrees with it only confirms it.
local function Step(zone, x, y, z, ax, az, n0x, n0y)
	for sign = 1, -1, -2 do
		local n1x, n1y = GetNormalizedWorldPosition(zone, x + sign * ax * STEP_CM, y, z + sign * az * STEP_CM)
		if A.IsNumber(n1x) and A.IsNumber(n1y) and n1x > 0.0005 and n1x < 0.9995 and n1y > 0.0005 and n1y < 0.9995 then
			return (n1x - n0x) / (sign * STEP_CM), (n1y - n0y) / (sign * STEP_CM)
		end
	end
	return nil
end

function A:EstimateMatrix(mapId, zone, x, y, z)
	local m = self.map
	m.guessOpen, m.guessZone = nil, nil
	local n0x, n0y = GetNormalizedWorldPosition(zone, x, y, z)
	if not (A.IsNumber(n0x) and A.IsNumber(n0y)) or n0x <= 0.0005 or n0x >= 0.9995 or n0y <= 0.0005 or n0y >= 0.9995 then
		return nil
	end
	local a, c = Step(zone, x, y, z, 1, 0, n0x, n0y)
	local b, d = Step(zone, x, y, z, 0, 1, n0x, n0y)
	if not (a and b) or a <= 0 or d <= 0 or abs(c) > MAX_TURN * a or abs(b) > MAX_TURN * d or abs(a / d - 1) > MAX_TURN then
		return nil
	end
	local s = sqrt(a * d - b * c)
	if abs(a - d) < 0.002 * s and abs(b) < 0.002 * s and abs(c) < 0.002 * s then -- the answer has few digits
		a, b, c, d = s, 0, 0, s
	end
	local factor = 1
	local zoneMap = GetMapIdByZoneId(zone)
	if A.IsNumber(zoneMap) and zoneMap ~= 0 and zoneMap ~= mapId then
		local _, _, zoneWidth = GetUniversallyNormalizedMapInfo(zoneMap)
		local _, _, width = GetUniversallyNormalizedMapInfo(mapId)
		if A.IsNumber(zoneWidth) and A.IsNumber(width) and zoneWidth > 1e-6 and width > 1e-6 then
			factor = zoneWidth / width
		end
	end
	m.guessOpen, m.guessZone = s, s * factor
	if not self.sv.nwZone then
		factor = 1
	end
	return a * factor, b * factor, c * factor, d * factor
end

-- What the saved variables hold for a map: a number (one scale) or { a, b, c, d }.
local function Saved(value)
	if type(value) == "number" then
		return value, 0, 0, value
	elseif type(value) == "table" then
		return value[1], value[2], value[3], value[4]
	end
	return nil
end

local function SetMatrix(m, a, b, c, d)
	m.a, m.b, m.c, m.d = a, b, c, d
	m.s = a and sqrt(abs(a * d - b * c)) or nil
end

-- How far a matrix is from the one in use, as a part of its scale.
local function Difference(m, a, b, c, d)
	return max(abs(a - m.a), abs(b - m.b), abs(c - m.c), abs(d - m.d)) / sqrt(abs(a * d - b * c))
end

-- The sums of a straight-line fit of (map position) to (world position), both from the first pair.
local function Restart(m, x, z, nx, ny)
	m.x0, m.z0, m.nx0, m.ny0 = x, z, nx, ny
	m.lastX, m.lastZ, m.far = x, z, 0
	m.n, m.sx, m.sz, m.sxx, m.sxz, m.szz = 1, 0, 0, 0, 0, 0
	m.su, m.sv, m.sxu, m.szu, m.sxv, m.szv = 0, 0, 0, 0, 0, 0
end

local function Add(m, x, z, nx, ny)
	local dx, dz, u, v = x - m.x0, z - m.z0, nx - m.nx0, ny - m.ny0
	m.n, m.sx, m.sz = m.n + 1, m.sx + dx, m.sz + dz
	m.sxx, m.sxz, m.szz = m.sxx + dx * dx, m.sxz + dx * dz, m.szz + dz * dz
	m.su, m.sv = m.su + u, m.sv + v
	m.sxu, m.szu, m.sxv, m.szv = m.sxu + dx * u, m.szu + dz * u, m.sxv + dx * v, m.szv + dz * v
	m.lastX, m.lastZ = x, z
	m.far = max(m.far, dx * dx + dz * dz)
end

-- The matrix that fits best: a, b, c, d; nil when the map does not move as the player does.
local function Fit(m)
	local n = m.n
	local cxx, cxz, czz = m.sxx - m.sx * m.sx / n, m.sxz - m.sx * m.sz / n, m.szz - m.sz * m.sz / n
	local xu, zu = m.sxu - m.sx * m.su / n, m.szu - m.sz * m.su / n
	local xv, zv = m.sxv - m.sx * m.sv / n, m.szv - m.sz * m.sv / n
	if not (cxx + czz > 0) then
		return nil
	end
	-- one scale and a turn, of the matrix in use (which may know already that the axes differ), or of the plain ground
	local a0, b0, c0, d0 = 1, 0, 0, 1
	if m.s then
		a0, b0, c0, d0 = m.a, m.b, m.c, m.d
	end
	local t = (a0 * a0 + c0 * c0) * cxx + 2 * (a0 * b0 + c0 * d0) * cxz + (b0 * b0 + d0 * d0) * czz
	if not (t > 0) then
		return nil
	end
	local s = ((a0 * xu + b0 * zu) + (c0 * xv + d0 * zv)) / t
	local r = ((a0 * xv + b0 * zv) - (c0 * xu + d0 * zu)) / t
	if s <= 0 or abs(r) > MAX_TURN * s then
		return nil
	end
	if abs(r) < PLAIN * s then
		r = 0
	end
	local fa, fb, fc, fd = s * a0 - r * c0, s * b0 - r * d0, r * a0 + s * c0, r * b0 + s * d0
	s = sqrt(abs(fa * fd - fb * fc))
	t = cxx + czz
	-- the two axes apart, once the player has been about in every direction
	local det = cxx * czz - cxz * cxz
	local low = t / 2 - sqrt(max(0, t * t / 4 - det))
	if det > 0 and low > 0 and sqrt(low / n) >= AFFINE_CM then
		local a, b = (xu * czz - zu * cxz) / det, (zu * cxx - xu * cxz) / det
		local c, d = (xv * czz - zv * cxz) / det, (zv * cxx - xv * cxz) / det
		if abs(a / s - 1) < MAX_TURN and abs(d / s - 1) < MAX_TURN and abs(b) < MAX_TURN * s and abs(c) < MAX_TURN * s
			and (abs(a - d) > PLAIN * s or abs(b + c) > PLAIN * s) then
			return a, b, c, d
		end
	end
	return fa, fb, fc, fd
end

-- Keeps the matrix m.a ... m.d, map units per centimetre (m.s, its scale, is nil while it is not known).
function A:LearnScale(mapId, zone, x, y, z, nx, ny)
	local m = self.map
	if m.mapId ~= mapId or m.zone ~= zone then
		m.mapId, m.zone, m.bad = mapId, zone, 0
		m.anchor, m.standX, m.fitFar = nil, nil, nil
		m.guessOpen, m.guessZone = nil, nil
		local a, b, c, d = self:EstimateMatrix(mapId, zone, x, y, z)
		SetMatrix(m, Saved(self.sv.scale[mapId]))
		m.sure = m.s ~= nil
		m.how = m.sure and "kept from before" or (a and "estimated" or "not known yet (walk 15 m)")
		-- what was measured has noise in it, the estimate has none: when the two agree, the estimate is the better one
		if a and (not m.s or Difference(m, a, b, c, d) < AGREE) then
			SetMatrix(m, a, b, c, d)
		end
		Restart(m, x, z, nx, ny)
		return
	end
	local dx, dz = x - m.lastX, z - m.lastZ
	local d2 = dx * dx + dz * dz
	if d2 < SAMPLE_CM * SAMPLE_CM then
		return
	end
	if d2 > JUMP_CM * JUMP_CM then
		Restart(m, x, z, nx, ny)
		return
	end
	Add(m, x, z, nx, ny)
	if m.far < FIRST_CM * FIRST_CM then
		return
	end
	local a, b, c, d = Fit(m)
	if not a then
		-- the map moved another way than the player did: once may be a jump, twice is a map this cannot draw on
		m.bad = m.bad + 1
		if m.bad >= 2 then
			SetMatrix(m, nil)
			m.sure, m.how = false, "the map does not move as the player does"
			self.sv.scale[mapId] = nil
		end
		Restart(m, x, z, nx, ny)
		return
	end
	local s = sqrt(abs(a * d - b * c))
	if m.guessOpen then
		if abs(m.guessOpen / m.guessZone - 1) > 0.3 then
			self.sv.nwZone = abs(s - m.guessZone) < abs(s - m.guessOpen)
		end
		m.guessOpen = nil
	end
	local off = m.s and Difference(m, a, b, c, d) or 1
	-- The map position may lag behind the world position by a few metres while riding, which tilts a fit the more the shorter it is.
	-- The estimate and what was kept from before have no such tilt, so a fit replaces them only when it is off by more than
	-- that; a fit in use gives way to a clearly longer one.
	local far = sqrt(m.far)
	local long = far >= SURE_CM
	local replace
	if not m.s then
		replace = true
	elseif m.fitFar then
		replace = far > 1.5 * m.fitFar and off > 0.001
	else
		replace = off > max(FINE, LAG_CM / far)
	end
	if replace then
		SetMatrix(m, a, b, c, d)
		m.fitFar = far
	end
	if long then
		m.bad = 0
		m.sure, m.how = true, "measured by walking"
		if self.sv.scale[mapId] == nil or replace then
			self.sv.scale[mapId] = (m.b == 0 and m.c == 0 and m.a == m.d) and m.a or { m.a, m.b, m.c, m.d }
		end
		if m.n > 400 then -- an old fit must be able to follow
			Restart(m, x, z, nx, ny)
		end
	elseif not m.sure then
		m.how = "measured over 15 m"
	end
end

-- The point where map and world are paired. Standing still it is taken anew (and better); on the move it is kept.
local function UpdateAnchor(m, x, z, nx, ny)
	local still = m.standX ~= nil and abs(x - m.standX) <= STILL_CM and abs(z - m.standZ) <= STILL_CM
	m.standX, m.standZ = x, z
	local take = not m.anchor
	if not take then
		local dx, dz = x - m.ax, z - m.az
		local d2 = dx * dx + dz * dz
		if still then
			take = not m.anchorStill or d2 > 300 * 300
		elseif m.fitFar and not m.sure then
			take = d2 > 2500 * 2500
		else
			take = d2 > ANCHOR_CM * ANCHOR_CM and not m.anchorStill or d2 > 25 * ANCHOR_CM * ANCHOR_CM
		end
		if not take then
			-- far from what the anchor says: the matrix or the anchor is wrong
			local ex = nx - (m.anx + m.a * dx + m.b * dz)
			local ey = ny - (m.any + m.c * dx + m.d * dz)
			take = sqrt(ex * ex + ey * ey) / m.s > DRIFT_CM
		end
	end
	if take then
		m.anchor, m.anchorStill = true, still
		m.ax, m.az, m.anx, m.any = x, z, nx, ny
		m.version = nil -- place them anew
	end
end

-- ---------------------------------------------------------------------------------------
-- Placing
-- ---------------------------------------------------------------------------------------

-- Three times a second: which nodes, and where on the map.
function A:UpdateMap(zone, x, y, z)
	local m = self.map
	if not self.sv.map then
		return SetShown(m, false, "switched off in the settings")
	end
	local showing, why = A.MinimapShowing()
	if not showing then
		return SetShown(m, false, why)
	end
	local mapType = GetMapType()
	if mapType ~= MAPTYPE_ZONE and mapType ~= MAPTYPE_SUBZONE then
		return SetShown(m, false, "the open map is not a zone map")
	end
	local nx, ny, _, isShown, symbolic = GetMapPlayerPosition("player")
	local mapId = GetCurrentMapId()
	if isShown ~= true or symbolic == true or not A.IsNumber(nx) or not A.IsNumber(ny) or (nx == 0 and ny == 0)
		or not A.IsNumber(mapId) or mapId == 0 then
		return SetShown(m, false, "the player is not on the open map")
	end
	self:LearnScale(mapId, zone, x, y, z, nx, ny)
	local s = m.s
	if not s then
		return SetShown(m, false, "the map's scale is not known: " .. m.how)
	end
	if not self:CreateMapLayer() then
		return SetShown(m, false, "the map has no container")
	end
	UpdateAnchor(m, x, z, nx, ny)
	local cw, ch = ZO_WorldMapContainer:GetDimensions()
	if not (cw > 1 and ch > 1) then
		return SetShown(m, false, "the map has no size yet")
	end

	-- how far the window can see from the player, for the next look-up
	local shape = self:ReadShape()
	local ccx, ccy = ZO_WorldMapContainer:GetCenter()
	local ox, oy = ccx + (nx - 0.5) * cw - shape.cx, ccy + (ny - 0.5) * ch - shape.cy
	local perPixel = 1 / (cw * s)
	m.halfWidthCm = max(shape.w, shape.h) * 0.5 * perPixel
	m.reachCm = (sqrt(shape.w * shape.w + shape.h * shape.h) * 0.5 + sqrt(ox * ox + oy * oy)) * perPixel

	local near = self.near
	local n = min(near.n, self.sv.mapCount)
	self:EnsurePins(n)
	if m.version ~= near.version or m.placedMap ~= mapId or m.placedA ~= m.a or m.placedB ~= m.b or m.placedC ~= m.c or m.placedD ~= m.d then
		m.version, m.placedMap = near.version, mapId
		m.placedA, m.placedB, m.placedC, m.placedD = m.a, m.b, m.c, m.d
		m.cw = nil -- place them
		for k = 1, n do
			local pin = m.pins[k]
			local dx, dz = near.x[k] - m.ax, near.z[k] - m.az
			pin.nx, pin.ny = m.anx + m.a * dx + m.b * dz, m.any + m.c * dx + m.d * dz
			local kind = near.t[k]
			if pin.kind ~= kind then
				pin.kind = kind
				pin.control:SetTexture(A.MAP_FILES[kind])
			end
		end
		m.used = n
	end
	self:CullMap()
	SetShown(m, true, "shown")
end

-- Ten times a second while the layer is up: follow a change of zoom, and show only what is inside the shape.
function A:CullMap()
	local m = self.map
	local container = ZO_WorldMapContainer
	local cw, ch = container:GetDimensions()
	if m.cw ~= cw or m.ch ~= ch then
		m.cw, m.ch = cw, ch
		local layer = m.layer
		for k = 1, m.used do
			local pin = m.pins[k]
			pin.px, pin.py = pin.nx * cw, pin.ny * ch
			pin.control:ClearAnchors()
			pin.control:SetAnchor(CENTER, layer, TOPLEFT, pin.px, pin.py)
		end
		self.diag.placements = self.diag.placements + 1
	end
	local shape = self:ReadShape()
	local ccx, ccy = container:GetCenter()
	local left, top = ccx - cw * 0.5 - shape.cx, ccy - ch * 0.5 - shape.cy
	local half = self.sv.mapSize * 0.5
	local inside = 0
	for k = 1, #m.pins do
		local pin = m.pins[k]
		local show = k <= m.used and pin.nx > 0 and pin.nx < 1 and pin.ny > 0 and pin.ny < 1
			and A.Fits(shape, left + pin.px, top + pin.py, half)
		if show then
			inside = inside + 1
		end
		if pin.hidden == show then
			pin.hidden = not show
			pin.control:SetHidden(not show)
		end
	end
	m.inside = inside
end

A.loaded.MapLayer = true
