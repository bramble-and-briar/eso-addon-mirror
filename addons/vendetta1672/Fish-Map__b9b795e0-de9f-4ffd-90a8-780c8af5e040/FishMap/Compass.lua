-- Fish Map: a basic compass. Two styles: "Ring" (N E S W letters arranged in a circle around a center cross, turning with
-- the camera) and "Strip" (a horizontal bar).
-- Reads the camera heading from the game (GetPlayerCameraHeading) and slides N / NE / E ... labels past a center marker.
-- Everything is drawn from the heading every 50 ms; nothing is stored except the settings in FMAP.sv.compass.

local FMAP = FMAP
local CP = {}
FMAP.Compass = CP

local TWO_PI = math.pi * 2

CP.STYLES = { "Ring", "Strip" }
CP.FONTS = { "Standard", "Bold", "Header" }
local FONT_OBJECTS = { Standard = "ZoFontGame", Bold = "ZoFontGameBold", Header = "ZoFontHeader" }

local DIRS = {
	{ "N", 0 }, { "NE", 45 }, { "E", 90 }, { "SE", 135 }, { "S", 180 }, { "SW", 225 }, { "W", 270 }, { "NW", 315 },
}

local tlw, root, bg, marker, degLabel
local cross = {}   -- four bars of the center cross
local labels = {}   -- { control, angle, kind = "main" | "inter" | "tick" }
local registered = false
local lastFacing, lastText = nil, nil   -- redraw only when the heading actually changed
local canRotate = true

local function cfg() return FMAP.sv.compass end

local function FontName(style)
	local name = FONT_OBJECTS[style] or "ZoFontGame"
	if rawget(_G, name) == nil then name = "ZoFontGame" end
	return name
end

-- Direction you are facing in compass degrees (0 = north, 90 = east, clockwise).
-- The game's heading is 0 at north and grows counter-clockwise, so it is mirrored here.
-- "Flip direction" in the settings mirrors it back if your game turns out to report it the other way.
local haveHeading = rawget(_G, "GetPlayerCameraHeading") ~= nil
function CP.Facing()
	if not haveHeading then return nil end
	local deg = math.deg(GetPlayerCameraHeading()) % 360
	if not cfg().flip then deg = (360 - deg) % 360 end
	return deg
end

-- Signed angle from the facing direction to a direction, in -180..180.
function CP.Delta(angle, facing)
	return ((angle - facing + 540) % 360) - 180
end

function CP.ApplyLayout()
	if tlw == nil then return end
	local c = cfg()
	local ring = c.style ~= "Strip"
	local w, h = c.width, c.height
	if ring then w, h = c.radius * 2 + 40, c.radius * 2 + 40 end
	root:ClearAnchors()
	root:SetAnchor(CENTER, GuiRoot, CENTER, c.offsetX, c.offsetY)
	root:SetScale(c.scale)
	root:SetDimensions(w, h)
	bg:ClearAnchors()
	bg:SetAnchor(CENTER, root, CENTER, 0, 0)
	bg:SetDimensions(w, h)
	bg:SetCenterColor(c.bgR, c.bgG, c.bgB, c.bgAlpha)
	bg:SetHidden(ring)
	marker:ClearAnchors()
	marker:SetAnchor(CENTER, root, CENTER, 0, 0)
	marker:SetDimensions(3, h)
	marker:SetCenterColor(c.markR, c.markG, c.markB, 1)
	marker:SetHidden(ring)
	-- center cross (ring style): up / down / left / right bars around the middle
	local gap, len, thick = 8, 16, 4
	local spec = {
		{ 0, -(gap + len / 2), thick, len }, { 0, gap + len / 2, thick, len },
		{ -(gap + len / 2), 0, len, thick }, { gap + len / 2, 0, len, thick },
	}
	for i, p in ipairs(spec) do
		local bar = cross[i]
		bar:ClearAnchors()
		bar:SetAnchor(CENTER, root, CENTER, p[1], p[2])
		bar:SetDimensions(p[3], p[4])
		bar:SetCenterColor(c.crossR, c.crossG, c.crossB, 1)
		bar:SetHidden(not (ring and c.showCross))
	end
	local font = FontName(c.font)
	for _, l in ipairs(labels) do
		l.ctl:SetFont(font)
		if l.kind == "tick" then
			l.ctl:SetScale(c.fontSize * 0.7)
		else
			l.ctl:SetScale(c.fontSize)
		end
		l.ctl:SetColor(c.textR, c.textG, c.textB, 1)
	end
	degLabel:ClearAnchors()
	if ring then
		degLabel:SetAnchor(CENTER, root, CENTER, 0, 0)
	else
		degLabel:SetAnchor(TOP, root, BOTTOM, 0, 2)
	end
	degLabel:SetFont(font)
	degLabel:SetScale(c.fontSize)
	degLabel:SetColor(c.textR, c.textG, c.textB, 1)
	lastFacing, lastText = nil, nil
	CP.Update()
end

local function PlaceRing(l, c, facing)
	local show = l.kind == "main" or (l.kind == "inter" and c.showInter)
	if not show then l.ctl:SetHidden(true) return end
	local delta = CP.Delta(l.angle, facing)
	local rad = math.rad(delta)
	-- SetAnchor on the same anchor point replaces it, so no ClearAnchors is needed every frame
	l.ctl:SetAnchor(CENTER, root, CENTER, math.sin(rad) * c.radius, -math.cos(rad) * c.radius)
	l.ctl:SetAlpha(1)
	-- letters point outward from the center; the game rotates counter-clockwise, the ring runs clockwise
	if canRotate then l.ctl:SetTransformRotationZ(c.rotateLetters and -rad or 0) end
	l.ctl:SetHidden(false)
end

function CP.Update()
	if tlw == nil then return end
	local c = cfg()
	if not c.enabled then root:SetHidden(true); return end
	local facing = CP.Facing()
	if facing == nil then root:SetHidden(true); return end
	root:SetHidden(false)
	if facing == lastFacing then return end
	lastFacing = facing
	local ring = c.style ~= "Strip"
	local half = c.arc / 2
	local halfW = c.width / 2
	for _, l in ipairs(labels) do
		if ring then
			PlaceRing(l, c, facing)
		else
			if canRotate then l.ctl:SetTransformRotationZ(0) end
			local show = l.kind ~= "tick" or c.showTicks
			local delta = CP.Delta(l.angle, facing)
			if show and math.abs(delta) <= half then
				local x = delta / half * halfW
				l.ctl:SetAnchor(CENTER, root, CENTER, x, 0)
				local edge = math.abs(x) / halfW
				l.ctl:SetAlpha(edge > 0.7 and (1 - (edge - 0.7) / 0.3) or 1)
				l.ctl:SetHidden(false)
			else
				l.ctl:SetHidden(true)
			end
		end
	end
	degLabel:SetHidden(not c.showDegrees)
	if c.showDegrees then
		local text = math.floor(facing + 0.5) % 360
		if text ~= lastText then lastText = text; degLabel:SetText(tostring(text)) end
	end
end

function CP.Build()
	if tlw ~= nil then return end
	local wm = WINDOW_MANAGER
	tlw = wm:CreateTopLevelWindow("FishMapCompassTLW")
	tlw:SetMouseEnabled(false)
	root = wm:CreateControl("FishMapCompassRoot", tlw, CT_CONTROL)
	bg = wm:CreateControl("FishMapCompassBg", root, CT_BACKDROP)
	pcall(function() bg:SetEdgeColor(0, 0, 0, 0) end)
	marker = wm:CreateControl("FishMapCompassMarker", root, CT_BACKDROP)
	pcall(function() marker:SetEdgeColor(0, 0, 0, 0) end)
	local function addLabel(name, text, angle, kind)
		local ctl = wm:CreateControl(name, root, CT_LABEL)
		ctl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
		ctl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
		ctl:SetText(text)
		labels[#labels + 1] = { ctl = ctl, angle = angle, kind = kind }
	end
	for i, d in ipairs(DIRS) do
		addLabel("FishMapCompassDir" .. i, d[1], d[2], (d[2] % 90 == 0) and "main" or "inter")
	end
	for a = 15, 345, 15 do
		if a % 45 ~= 0 then addLabel("FishMapCompassTick" .. a, "|", a, "tick") end
	end
	for i = 1, 4 do
		cross[i] = wm:CreateControl("FishMapCompassCross" .. i, root, CT_BACKDROP)
		pcall(function() cross[i]:SetEdgeColor(0, 0, 0, 0) end)
	end
	degLabel = wm:CreateControl("FishMapCompassDeg", root, CT_LABEL)
	degLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	canRotate = pcall(function() labels[1].ctl:SetTransformRotationZ(0) end)
	CP.ApplyLayout()
end

function CP.SetEnabled(on)
	cfg().enabled = on and true or false
	CP.Update()
end

function CP.Init()
	local sv = FMAP.sv
	sv.compass = sv.compass or {}
	for k, v in pairs(FMAP.COMPASS_DEFAULTS) do
		if sv.compass[k] == nil then sv.compass[k] = v end
	end
	CP.Build()
	if not registered then
		registered = true
		-- run every rendered frame (smooth turning); the update does nothing unless the heading changed
		tlw:SetHandler("OnUpdate", CP.Update)
	end
end
