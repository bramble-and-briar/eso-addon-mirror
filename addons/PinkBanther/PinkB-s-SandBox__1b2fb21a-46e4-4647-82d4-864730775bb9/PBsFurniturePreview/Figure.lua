-- The life-size person beside the previewed furnishing, and a 2 m measuring stick beside the person.
--
-- The 3D part is the one PB's PlayerMarkerExtension and WayPoint use on a PS5 (the client housing editor's way): a
-- top-level window with Create3DRenderSpace, textures with their own render space, placed with
-- WorldPositionToGuiRender3DPosition from RAW world centimetres (GetUnitRawWorldPosition), sized in metres with
-- Set3DLocalDimensions, and turned square to the screen with Set3DRenderSpaceOrientation(0, GetPlayerCameraHeading(), 0)
-- (copying a camera probe's angles turned like a world object on a PS5; the heading did not).
--
-- WHERE THE FURNISHING STANDS is not readable. The preview camera looks at it (the game frames the previewed thing in
-- the middle of the opening; the trader's and housing browser's opening is centred left-right), so the camera is read
-- with a probe (Set3DRenderSpaceToCurrentCamera) and the point on the camera's line of sight nearest the player's feet
-- is taken as the furnishing's place, moved along the line of sight by the "forward" setting; the person stands on the
-- floor the player stands on (previews that keep the world). The empty-world previews (trader, housing browser) put
-- the furnishing on a stage 1000 m above the player's x/z (PS5-measured, see STAGE_*): there the person stands on that
-- stage's floor beside the point of the line of sight over the player, facing the camera. In panelled previews
-- the two upright guides are projected from that floor onto a plane in the camera's 3D render space.
-- 3D controls are drawn in the empty world (PS5-measured with the red camera-space person).
-- /pbfp status and the caption's numbers ("diagnose")
-- show the camera, the player and that point, and the settings move the person.
--
-- SIZE: figure.dds is 128 x 512 with the person filling it from crown to sole, so a quad of (h / 4) x h metres shows a
-- person h tall. ruler.dds is the same idea for 2 m. On the stage the person stands past an edge estimated from the
-- camera's distance (STAGE_HALF_PER_DEPTH); elsewhere at DEFAULT_HALF_WIDTH.
local A, S = PBS_FURNITURE_PREVIEW, PBS_FURNITURE_PREVIEW_STRINGS
local em = EVENT_MANAGER

local FIGURE_TEXTURE = "PBsFurniturePreview/assets/figure.dds"
local RULER_TEXTURE = "PBsFurniturePreview/assets/ruler.dds"
local FIGURE_ASPECT = 128 / 512
local RULER_HEIGHT_M = 2
local RULER_WIDTH_M = RULER_HEIGHT_M * 32 / 512
local RULER_GAP_CM = 25
local DEFAULT_HALF_WIDTH_CM = 60
local NEAR_PLAYER_CM = 3000 -- farther than this, the preview is not at the player's place
-- THE EMPTY-WORLD STAGE (PS5-measured 2026-12-04, trader preview of a small pot): the camera was 1001.5 m above the player,
-- 2.0 m west and 2.0 m south of them, looking (0.65, -0.39, -0.65); its line of sight passes EXACTLY over the player's
-- x/z, 1000.3 m above their feet. So the game puts the furnishing on a stage at the player's x/z, lifted (1000 m), and
-- frames it from there. A camera this far above the player means that stage.
-- A second sample (a brazier on a pedestal, 2026-12-04): camera 1003.9 m up, line of sight over the player's x/z again,
-- 1001.1 m above their feet (its centre 108 cm above the stage floor), 7.12 m from the camera.
local STAGE_MIN_LIFT_CM = 5000
local STAGE_LIFT_STEP_CM = 10000 -- the lift is read as a whole number of 100 m (1000 m measured twice)
local STAGE_OVER_PLAYER_CM = 100 -- the line of sight passes this close over the player's x/z on the stage (0 measured)
-- The game frames the furnishing to fit the opening, so its distance from the camera grows with its size: half its
-- width is taken as this share of that distance (the brazier: about 85 cm at 712 cm), at least STAGE_MIN_HALF_CM.
local STAGE_HALF_PER_DEPTH = 0.12
local STAGE_MIN_HALF_CM = 30
-- When the lifted floor comes out at or above the line of sight's point (impossible: the game frames the furnishing's
-- middle), the floor is put this share of the camera distance below that point instead (the pot: 31 cm at 306 cm).
local STAGE_MIN_ABOVE_FLOOR_CM = 10
local STAGE_FLOOR_PER_DEPTH = 0.1
local MAX_ERRORS = 5
-- 1.0.1 measurement: a red person fixed in the CAMERA's space (the crown crates' way: a top-level locked to the camera
-- with Set3DRenderSpaceToCurrentCamera, children in metres, x right, y up, z ahead), drawn over everything. Seen in an
-- empty-world preview = 3D controls are drawn there, and it shows which side +x is.
local CAMERA_SPACE_NAME = "PBsFurniturePreviewCameraSpace"
local FIGURE_WINDOW_NAME = "PBsFurniturePreviewFigureWindow"
local GUIDE_PLANE_M = 5 -- the distance at which the PS5 camera-space test person was visible
local TEST_X_M, TEST_HEIGHT_M = 1.0, 2
-- PS5 2026-12-04: the red person showed, right of the centre: 3D controls ARE drawn in the empty world and +x is right.
-- Now only with /pbfp test.

local floor, sqrt, atan2 = math.floor, math.sqrt, math.atan2 or math.atan

A.figureDiag = { frames = 0, errors = 0 }
local diag = A.figureDiag

function A:CreateFigure()
	if self.fig then
		return self.fig
	end
	local window = WINDOW_MANAGER:CreateTopLevelWindow(FIGURE_WINDOW_NAME)
	window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
	window:SetMouseEnabled(false)
	window:Create3DRenderSpace()
	window:SetDrawLayer(DL_BACKGROUND)
	window:SetDrawTier(DT_LOW)
	window:SetHidden(true)

	local function Sprite(name, texture)
		local control = WINDOW_MANAGER:CreateControl(name, window, CT_TEXTURE)
		control:SetTexture(texture)
		control:SetMouseEnabled(false)
		control:Create3DRenderSpace()
		control:SetHidden(false)
		return control
	end
	local figure = Sprite("PBsFurniturePreviewFigure", FIGURE_TEXTURE)
	local ruler = Sprite("PBsFurniturePreviewRuler", RULER_TEXTURE)

	local cameraSpace = WINDOW_MANAGER:CreateTopLevelWindow(CAMERA_SPACE_NAME)
	cameraSpace:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
	cameraSpace:SetMouseEnabled(false)
	cameraSpace:Create3DRenderSpace()
	cameraSpace:SetHidden(true)
	local test = WINDOW_MANAGER:CreateControl("PBsFurniturePreviewCameraTest", cameraSpace, CT_TEXTURE)
	test:SetTexture(FIGURE_TEXTURE)
	test:SetMouseEnabled(false)
	test:Create3DRenderSpace()
	test:Set3DLocalDimensions(TEST_HEIGHT_M * FIGURE_ASPECT, TEST_HEIGHT_M)
	test:Set3DRenderSpaceOrigin(TEST_X_M, 0, GUIDE_PLANE_M)
	test:Set3DRenderSpaceOrientation(0, 0, 0)
	test:Set3DRenderSpaceUsesDepthBuffer(false)
	test:SetColor(1, 0.2, 0.2, 0.9)
	test:SetHidden(false)

	self.fig = { window = window, figure = figure, ruler = ruler, cameraSpace = cameraSpace, test = test }
	return self.fig
end

-- The camera: position (raw world cm) and forward direction, or nil.
function A:ReadCamera(useFigureWindow)
	local fig = self.fig
	local lock = self:Fn("Set3DRenderSpaceToCurrentCamera")
	local probe = useFigureWindow and fig.window or fig.cameraSpace
	local name = useFigureWindow and FIGURE_WINDOW_NAME or CAMERA_SPACE_NAME
	if not lock or not pcall(lock, name) then
		diag.probe = "camera unavailable"
		return nil
	end
	local ox, oy, oz = probe:Get3DRenderSpaceOrigin()
	local fx, fy, fz = probe:Get3DRenderSpaceForward()
	if type(ox) ~= "number" or type(fx) ~= "number" then
		diag.probe = "no answer"
		return nil
	end
	diag.probe = string.format("render %.1f,%.1f,%.1f fwd %.2f,%.2f,%.2f", ox, oy, oz, fx, fy, fz)
	local cx, cy, cz = self:Call("GuiRender3DPositionToWorldPosition", ox, oy, oz)
	if type(cx) ~= "number" then
		diag.probe = diag.probe .. " (no world position)"
		return nil
	end
	return cx, cy, cz, fx, fy, fz
end

-- The stage geometry: t along the line of sight to the point over the player's x/z, that point, the lift; or nil when
-- the camera is not on the empty-world stage.
local function Stage(px, py, pz, cx, cy, cz, fx, fy, fz)
	if not cx then return nil end
	local flat2 = fx * fx + fz * fz
	if flat2 < 0.0001 or cy - py <= STAGE_MIN_LIFT_CM then
		return nil
	end
	local t = ((px - cx) * fx + (pz - cz) * fz) / flat2
	if t <= 0 then
		return nil
	end
	local ax, ay, az = cx + fx * t, cy + fy * t, cz + fz * t
	local lift = floor((ay - py) / STAGE_LIFT_STEP_CM + 0.5) * STAGE_LIFT_STEP_CM
	return t, ax, ay, az, lift
end

-- Is the camera on the empty-world preview stage, looking at the point over the player? (a few calls, every poll)
function A:OnStage(source)
	if not self.fig then
		return false
	end
	local _, px, py, pz = self:Call("GetUnitRawWorldPosition", "player")
	if type(px) ~= "number" then
		return false
	end
	local cx, cy, cz, fx, fy, fz = self:ReadCamera()
	local t, ax, _, az, lift = Stage(px, py, pz, cx, cy, cz, fx, fy, fz)
	if not t or lift <= 0 then
		return false
	end
	-- A validated NPC purchase row already identifies the furnishing. Its stage
	-- can be framed around the vendor while the player's position is outside the opening.
	if source == "store" then return true end
	local tolerance = STAGE_OVER_PLAYER_CM
	if source == "market" then
		-- The market frames the object off-centre. It can be several metres from the centre ray
		-- and still inside the view. The frustum and t must be in the same units (cm here).
		local width = self:Call("GetWorldDimensionsOfViewFrustumAtDepth", t)
		if width then tolerance = math.max(tolerance, width * 0.5) end
	end
	return (ax - px) ^ 2 + (az - pz) ^ 2 <= tolerance ^ 2
end

local function Place(self, control, x, y, z, yaw)
	local rx, ry, rz = self:Call("WorldPositionToGuiRender3DPosition", floor(x + 0.5), floor(y + 0.5), floor(z + 0.5))
	if type(rx) ~= "number" then
		diag.place = "world->render: no answer"
		return false
	end
	diag.place = string.format("render %.1f,%.1f,%.1f", rx, ry, rz)
	control:Set3DRenderSpaceOrigin(rx, ry, rz)
	control:Set3DRenderSpaceOrientation(0, yaw, 0)
	return true
end

-- Project a world-vertical segment onto a camera-facing plane. Its head and feet are at
-- different depths in a pitched view. Neutral local rotation keeps the DDS head-up, as
-- on the front face of an ESO crown crate; the parent supplies the entire camera transform.
local function GuideDimensions(height, width, feetY, feetZ, fy, flat)
	local headZ = feetZ + height * fy
	local midZ = (feetZ + headZ) / 2
	local h = GUIDE_PLANE_M * ((feetY + height * flat) / headZ - feetY / feetZ)
	return h, GUIDE_PLANE_M * width / midZ
end

local function PlaceGuide(control, x, bottom, width, height)
	control:Set3DRenderSpaceOrientation(0, 0, 0)
	control:Set3DRenderSpaceOrigin(x, bottom + height / 2, GUIDE_PLANE_M)
	control:Set3DLocalDimensions(width, height)
	control:Set3DRenderSpaceUsesDepthBuffer(false)
end

local function ProjectionMatches(control, x, head, foot)
	local project = control.ProjectToScreen
	if type(project) ~= "function" then return false end
	local topOk, hx, hy = pcall(project, control, 0.5, 0)
	local bottomOk, fx, fy = pcall(project, control, 0.5, 1)
	if not (topOk and bottomOk and type(hx) == "number" and type(hy) == "number" and type(fx) == "number" and type(fy) == "number") then
		return false
	end
	diag.screen = string.format("screen head %.0f,%.0f  foot %.0f,%.0f", hx, hy, fx, fy)
	local tolerance = math.max(3, (foot - head) * 0.02)
	return hy < fy and math.abs(hx - x) <= tolerance and math.abs(fx - x) <= tolerance
		and math.abs(hy - head) <= tolerance and math.abs(fy - foot) <= tolerance
end

-- If the native control projects elsewhere (including sideways), draw the same physical
-- projection as ordinary UI textures, on the layer on which the housing caption is visible.
local function CreateScreenGuides(fig)
	if fig.screen then return end
	local window = WINDOW_MANAGER:CreateTopLevelWindow("PBsFurniturePreviewScreenWindow")
	window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
	window:SetMouseEnabled(false)
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetHidden(true)
	local function Texture(name, path)
		local control = WINDOW_MANAGER:CreateControl(name, window, CT_TEXTURE)
		control:SetTexture(path)
		control:SetMouseEnabled(false)
		return control
	end
	fig.screen = { window = window, figure = Texture("PBsFurniturePreviewScreenFigure", FIGURE_TEXTURE),
		ruler = Texture("PBsFurniturePreviewScreenRuler", RULER_TEXTURE) }
end

local function PlaceScreenGuide(control, x, foot, w, h)
	control:SetDimensions(w, h)
	control:ClearAnchors()
	control:SetAnchor(BOTTOM, GuiRoot, TOP, x - GuiRoot:GetWidth() / 2, foot)
end

local function PlaceInOpening(self, layout, depthCm, aboveFloorCm, fy, flat, sideCm, rulerOffsetCm, height, width)
	local sv, fig = self.sv, self.fig
	local forwardM = sv.figureForward / 100
	local belowM = math.max(0, aboveFloorCm) / 100
	local feetZ = depthCm / 100 - belowM * fy + forwardM * flat
	local feetY = -belowM * flat - forwardM * fy
	local tallest = sv.ruler and math.max(height, RULER_HEIGHT_M) or height
	if math.min(feetZ, feetZ + tallest * fy) <= 0 then return false end
	local frustumWidth, frustumHeight = self:Call("GetWorldDimensionsOfViewFrustumAtDepth", GUIDE_PLANE_M)
	if not frustumWidth or frustumWidth <= 0 or not frustumHeight or frustumHeight <= 0 then return false end
	local screenWidth, screenHeight = GuiRoot:GetWidth(), GuiRoot:GetHeight()
	local left = (layout.left / screenWidth - 0.5) * frustumWidth
	local right = (0.5 + layout.right / screenWidth) * frustumWidth
	local scale = GUIDE_PLANE_M / feetZ
	local x = (layout.target - 0.5) * frustumWidth + sideCm / 100 * scale
	local figureH, figureW = GuideDimensions(height, width, feetY, feetZ, fy, flat)
	if figureH <= 0 then return false end
	local minX, maxX = left + figureW / 2, right - figureW / 2
	local rulerH, rulerW
	local offset = rulerOffsetCm / 100 * scale
	if sv.ruler then
		rulerH, rulerW = GuideDimensions(RULER_HEIGHT_M, RULER_WIDTH_M, feetY, feetZ, fy, flat)
		minX = math.max(minX, left + rulerW / 2 - offset)
		maxX = math.min(maxX, right - rulerW / 2 - offset)
	end
	if minX <= maxX then
		x = math.max(minX, math.min(maxX, x))
	else
		x = (left + right) / 2 -- the whole group cannot fit at this magnification
	end
	-- Preserve an on-screen floor even when the camera frames a tiny furnishing so closely
	-- that the person's head is above the view. Pushing the soles down would put them under
	-- the stage. Only bring the pair back into view if the floor itself is off-screen.
	local bottom = -frustumHeight * (0.5 + ZO_GAMEPAD_QUADRANT_BOTTOM_OFFSET / screenHeight)
	local baseline = math.max(bottom, feetY * scale)
	if baseline >= frustumHeight / 2 then
		baseline = math.max(bottom, frustumHeight / 2 - math.max(figureH, rulerH or 0))
	end
	local sx, sy = screenWidth / frustumWidth, screenHeight / frustumHeight
	local centerX, foot = screenWidth / 2 + x * sx, screenHeight / 2 - baseline * sy
	if not fig.useScreen then
		PlaceGuide(fig.figure, x, baseline, figureW, figureH)
		if sv.ruler then PlaceGuide(fig.ruler, x + offset, baseline, rulerW, rulerH) end
		local now = GetFrameTimeMilliseconds()
		if not fig.window:IsHidden() and now >= fig.nextProjectionCheck then
			fig.nextProjectionCheck = now + 200
			if not ProjectionMatches(fig.figure, centerX, foot - figureH * sy, foot) then
				CreateScreenGuides(fig)
				fig.useScreen = true
				fig.window:SetHidden(true)
			end
		end
	end
	if fig.useScreen then
		local screen = fig.screen
		screen.window:SetDimensions(screenWidth, screenHeight)
		PlaceScreenGuide(screen.figure, centerX, foot, figureW * sx, figureH * sy)
		screen.figure:SetColor(0.6, 0.88, 1, sv.figureOpacity / 100)
		screen.ruler:SetHidden(not sv.ruler)
		if sv.ruler then
			PlaceScreenGuide(screen.ruler, centerX + offset * sx, foot, rulerW * sx, rulerH * sy)
			screen.ruler:SetColor(1, 1, 1, sv.figureOpacity / 100)
		end
		diag.mode = "projected UI guides"
		diag.screen = string.format("UI head %.0f,%.0f  foot %.0f,%.0f", centerX, foot - figureH * sy, centerX, foot)
	end
	diag.place = string.format("camera plane %.1f m, foot %.2f, head %.2f", GUIDE_PLANE_M, baseline, baseline + figureH)
	return true
end

function A:PlaceFigure()
	local fig, sv = self.fig, self.sv
	local zone, px, py, pz = self:Call("GetUnitRawWorldPosition", "player")
	if type(px) ~= "number" then
		diag.why = "no player position"
		return false
	end
	local heading = self:Call("GetPlayerCameraHeading") or 0
	local layout = self.watch.layout
	local inOpening = layout ~= nil and self.watch.info.emptyWorld
	local cx, cy, cz, fx, fy, fz = self:ReadCamera(inOpening)

	-- the furnishing's place and the screen's right, on the ground
	local ax, ay, az = px, py, pz
	local rightX, rightZ = -math.cos(heading), math.sin(heading)
	local ground = py
	local yaw = heading
	diag.lift, diag.aboveFloor, diag.floorFrom = nil, nil, "the player's feet"
	local flat = cx and sqrt(fx * fx + fz * fz) or 0
	local halfCm = DEFAULT_HALF_WIDTH_CM
	local t, sx, sy, sz, lift = Stage(px, py, pz, cx, cy, cz, fx, fy, fz)
	if inOpening and not t then return false end
	if t then
		-- the empty-world stage: the line of sight's point over the player's x/z is the furnishing, on a floor lifted
		-- by whole 100 m steps above the player's feet
		ax, ay, az = sx, sy, sz
		ground = py + lift
		diag.floorFrom = "lift"
		if inOpening and ay < ground then
			ground = ay
			diag.floorFrom = "framed point"
		elseif not inOpening and ay - ground < STAGE_MIN_ABOVE_FLOOR_CM then
			ground = ay - STAGE_FLOOR_PER_DEPTH * t
			diag.floorFrom = "depth"
		end
		halfCm = math.max(STAGE_MIN_HALF_CM, STAGE_HALF_PER_DEPTH * t)
		local hx, hz = fx / flat, fz / flat
		ax, az = ax + hx * sv.figureForward, az + hz * sv.figureForward
		rightX, rightZ = -hz, hx
		yaw = atan2(fx, fz) + math.pi -- the camera heading convention (PS5-measured): heading = bearing of the look - pi
		diag.depth = floor(t)
		diag.lift, diag.aboveFloor = lift, floor(ay - (py + lift))
		diag.cameraToPlayer = floor(sqrt((cx - px) ^ 2 + (cy - py) ^ 2 + (cz - pz) ^ 2))
		diag.anchorToPlayer = floor(sqrt((ax - px) ^ 2 + (az - pz) ^ 2))
		diag.probeYaw = atan2(fx, fz)
		diag.mode = inOpening and "camera guides" or "stage"
	elseif cx then
		local t = (px - cx) * fx + (py - cy) * fy + (pz - cz) * fz
		diag.depth = floor(t)
		t = t + sv.figureForward
		ax, ay, az = cx + fx * t, cy + fy * t, cz + fz * t
		if flat > 0.01 then
			rightX, rightZ = -fz / flat, fx / flat
		end
		local away = sqrt((ax - px) ^ 2 + (az - pz) ^ 2)
		diag.cameraToPlayer = floor(sqrt((cx - px) ^ 2 + (cy - py) ^ 2 + (cz - pz) ^ 2))
		diag.anchorToPlayer = floor(away)
		diag.probeYaw = flat > 0.01 and atan2(fx, fz) or nil
		if away > NEAR_PLAYER_CM then
			-- not at the player's place (an empty-world preview?): stand on the line of sight, a little below it
			ground = ay - 50
			diag.floorFrom = "the line of sight"
			diag.mode = "line of sight"
		else
			ground = py
			diag.mode = "player's floor"
		end
	else
		diag.mode = "no camera, at the player"
	end
	diag.heading, diag.zone = heading, zone
	diag.camera = cx and string.format("%d,%d,%d", floor(cx), floor(cy), floor(cz)) or "-"
	diag.player = string.format("%d,%d,%d", floor(px), floor(py), floor(pz))

	diag.halfCm = floor(halfCm)
	local height = sv.figureHeight / 100
	local figureWidth = height * FIGURE_ASPECT
	local defaultSide = inOpening and layout.defaultSide or 1
	local side = defaultSide * (halfCm + sv.figureGap + figureWidth * 50) + sv.figureSide
	local sign = side >= 0 and 1 or -1
	local rulerOffset = sign * (figureWidth * 50 + RULER_GAP_CM + RULER_WIDTH_M * 50)
	local feetX, feetZ = ax + rightX * side, az + rightZ * side
	diag.feet = string.format("%d,%d,%d", floor(feetX), floor(ground), floor(feetZ))

	local alpha = sv.figureOpacity / 100
	fig.figure:SetColor(0.6, 0.88, 1, alpha)
	fig.ruler:SetHidden(not sv.ruler)
	if sv.ruler then
		fig.ruler:SetColor(1, 1, 1, alpha)
	end
	if inOpening then
		diag.placed = PlaceInOpening(self, layout, t, ay - ground, fy, flat, side, rulerOffset, height, figureWidth)
		return diag.placed
	end
	fig.figure:Set3DLocalDimensions(figureWidth, height)
	fig.figure:Set3DRenderSpaceUsesDepthBuffer(sv.figureDepth)
	local ok = Place(self, fig.figure, feetX, ground + height * 50, feetZ, yaw)
	if sv.ruler then
		fig.ruler:Set3DLocalDimensions(RULER_WIDTH_M, RULER_HEIGHT_M)
		fig.ruler:Set3DRenderSpaceUsesDepthBuffer(sv.figureDepth)
		ok = Place(self, fig.ruler, feetX + rightX * rulerOffset, ground + RULER_HEIGHT_M * 50, feetZ + rightZ * rulerOffset, yaw) and ok
	end
	diag.placed = ok
	return ok
end

-- The red person in the camera's space (measurement, /pbfp test).
function A:PlaceCameraTest()
	local fig = self.fig
	if not self.cameraTest then
		fig.cameraSpace:SetHidden(true)
		return false
	end
	if not self:Fn("Set3DRenderSpaceToCurrentCamera") then
		diag.test = "no camera call"
		return false
	end
	self:Call("Set3DRenderSpaceToCurrentCamera", CAMERA_SPACE_NAME)
	if fig.cameraSpace:IsHidden() then
		fig.cameraSpace:SetHidden(false)
	end
	diag.testFrames = (diag.testFrames or 0) + 1
	diag.test = "on"
	return true
end

function A:ShowFigure()
	if not self.sv.figure and not self.cameraTest then
		return
	end
	self:CreateFigure()
	local inOpening = self.watch.layout and self.watch.info.emptyWorld
	self.fig.cameraRelative = inOpening
	self.fig.nextProjectionCheck = 0
	if inOpening and not self.watch.layout.market and self.sv.figure and self.sv.housingScreenGuides then
		CreateScreenGuides(self.fig)
		self.fig.useScreen = true
	end
	self.fig.window:SetDrawTier(inOpening and DT_HIGH or DT_LOW)
	self.fig.window:SetDrawLayer(inOpening and DL_OVERLAY or DL_BACKGROUND)
	diag.errors, diag.shownFrames, diag.testFrames = 0, 0, 0
	diag.lastError, diag.mode, diag.place, diag.screen = nil, nil, nil, nil
	em:UnregisterForUpdate(self.name .. "Figure")
	em:RegisterForUpdate(self.name .. "Figure", 0, function()
		local tested, testErr = pcall(self.PlaceCameraTest, self)
		if not tested then
			diag.test = "error " .. tostring(testErr)
			self.fig.cameraSpace:SetHidden(true)
		end
		if not self.sv.figure then
			return
		end
		local ok, err = pcall(self.PlaceFigure, self)
		diag.frames = diag.frames + 1
		local window = self.fig.useScreen and self.fig.screen.window or self.fig.window
		if ok and err then
			diag.shownFrames = diag.shownFrames + 1
			if window:IsHidden() then window:SetHidden(false) end
		else
			window:SetHidden(true)
		end
		if not ok then
			diag.errors = diag.errors + 1
			diag.lastError = tostring(err)
			if diag.errors >= MAX_ERRORS then
				self:HideFigure()
			end
		end
	end)
end

function A:HideFigure()
	em:UnregisterForUpdate(self.name .. "Figure")
	if self.fig then
		if self.fig.screen then self.fig.screen.window:SetHidden(true) end
		self.fig.useScreen = false
		self.fig.window:SetHidden(true)
		self.fig.cameraSpace:SetHidden(true)
		if self.fig.cameraRelative then
			self.fig.window:Set3DRenderSpaceOrigin(0, 0, 0)
			self.fig.window:Set3DRenderSpaceOrientation(0, 0, 0)
			self.fig.cameraRelative = false
		end
	end
end

-- After a preview closes: keep what was measured, for /pbfp status (the last SESSIONS_KEPT previews).
local SESSIONS_KEPT = 4
function A:FigureClosed()
	local info = self.watch and self.watch.info
	diag.lastSession = string.format("%s%s: mode %s, camera %s, player %s, camera-player %s cm, sight line-player %s cm, depth %s cm, lift %s, centre above floor %s, frames %d, probe %s, place %s, red test %s frames %d",
		info and info.kindName or "?", info and (info.emptyWorld and " (empty world)" or " (in the world)") or "", tostring(diag.mode), tostring(diag.camera),
		tostring(diag.player), tostring(diag.cameraToPlayer), tostring(diag.anchorToPlayer), tostring(diag.depth), tostring(diag.lift), tostring(diag.aboveFloor), diag.shownFrames or 0,
		tostring(diag.probe), tostring(diag.place), tostring(diag.test), diag.testFrames or 0)
	diag.lastSession = diag.lastSession .. string.format(", floor from %s, feet %s, half %s, ingame GUI hidden %s",
		tostring(diag.floorFrom), tostring(diag.feet), tostring(diag.halfCm), tostring(self.watch and self.watch.ingameHidden))
	if diag.screen then diag.lastSession = diag.lastSession .. ", " .. diag.screen end
	diag.sessions = diag.sessions or {}
	table.insert(diag.sessions, 1, diag.lastSession)
	diag.sessions[SESSIONS_KEPT + 1] = nil
end

-- Short lines for the caption (a photo of the preview is the measurement; short lines in a bigger font, because a
-- phone photo of the 1.0.3 numbers could not be read).
function A:FigureDiagLines()
	local fig = self.fig
	local window = fig and (fig.useScreen and fig.screen.window or fig.window)
	local placed = window and not window:IsHidden()
	local detail = placed and fig.cameraRelative and (diag.screen or diag.place) or diag.probe
	return {
		string.format("frames %d  err %d  %s  mode %s", diag.shownFrames or 0, diag.errors or 0,
			placed and "placed" or "hidden", tostring(diag.mode)),
		string.format("camera %s", tostring(diag.camera)),
		string.format("player %s", tostring(diag.player)),
		string.format("feet %s  floor from %s", tostring(diag.feet), tostring(diag.floorFrom)),
		string.format("depth %s  above floor %s  half %s", tostring(diag.depth), tostring(diag.aboveFloor), tostring(diag.halfCm)),
		string.format("%s%s", tostring(detail), diag.lastError and ("  err " .. diag.lastError) or ""),
	}
end

function A:FigureStatusLines()
	local yaw = diag.probeYaw and string.format("%.2f", diag.probeYaw) or "-"
	local lines = {
		string.format("figure: %s, placed frames %d, errors %d%s", self.sv.figure and "on" or "off", diag.shownFrames or 0, diag.errors or 0, diag.lastError and (", last: " .. diag.lastError) or ""),
		string.format("  mode %s, camera %s, player %s, camera-player %s cm, sight line-player %s cm, depth %s cm, heading %.2f, probe yaw %s",
			tostring(diag.mode), tostring(diag.camera), tostring(diag.player), tostring(diag.cameraToPlayer), tostring(diag.anchorToPlayer), tostring(diag.depth), diag.heading or 0, yaw),
		"  probe " .. tostring(diag.probe) .. ", person " .. tostring(diag.place) .. ", red test " .. tostring(diag.test) .. " " .. tostring(diag.testFrames or 0),
	}
	for i, session in ipairs(diag.sessions or { "-" }) do
		lines[#lines + 1] = string.format("  preview -%d: %s", i, session)
	end
	return lines
end

A.MARK("Figure")
