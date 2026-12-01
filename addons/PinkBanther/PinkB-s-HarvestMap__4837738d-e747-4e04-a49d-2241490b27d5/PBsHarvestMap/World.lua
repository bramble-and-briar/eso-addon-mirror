-- The markers in the world: an upright pin standing on each node near the player, turned square to the screen.
--
-- The recipe is PB's WayPoint's and PB's PlayerMarkerExtension's, as they run on a PS5: a top-level window with
-- Create3DRenderSpace, child textures with a render space each, WorldPositionToGuiRender3DPosition for the place (raw world
-- centimetres in), and the turn about the vertical axis only: Set3DRenderSpaceOrientation(0, GetPlayerCameraHeading(), 0).
-- The window's own origin is put back to 0 because the game moves top-level 3D windows on long travel.
--
-- The places are worked out three times a second. Per frame (33 ms) there is one look at the heading, and one conversion to
-- notice that the game has moved its 3D origin; the markers are touched only when one of the two changed.
local A = PBS_HARVESTMAP

local FACE_MS = 33
local BASE_M, GROWTH, MAX_M = 1.4, 0.02, 22 -- the height of a marker: 1.4 m, and more the farther away it is
local HEADING_EPS = 0.004
local FADE = 0.55 -- how much fainter a marker is at the edge of the range

local abs, floor, min, sqrt = math.abs, math.floor, math.min, math.sqrt

A.world = { marks = {}, used = 0, shown = false, why = "not started", moves = 0 }

function A:CreateWorld()
	local w = self.world
	local window = WINDOW_MANAGER:CreateTopLevelWindow("PBsHarvestMapWorld")
	window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
	window:SetMouseEnabled(false)
	window:Create3DRenderSpace()
	window:SetDrawLayer(DL_BACKGROUND)
	window:SetDrawTier(DT_LOW)
	window:SetHidden(true)
	w.window = window
end

-- As many markers as are needed, made when they are needed for the first time.
function A:EnsureMarks(n)
	local w = self.world
	for i = #w.marks + 1, n do
		local control = WINDOW_MANAGER:CreateControl("PBsHarvestMapMark" .. i, w.window, CT_TEXTURE)
		control:SetMouseEnabled(false)
		control:Create3DRenderSpace()
		control:Set3DRenderSpaceUsesDepthBuffer(not self.sv.throughWalls)
		control:SetHidden(true)
		w.marks[i] = { control = control, hidden = true, x = 0, y = 0, z = 0 }
	end
end

function A:ApplyWorldLook()
	local marks = self.world.marks
	for i = 1, #marks do
		marks[i].control:Set3DRenderSpaceUsesDepthBuffer(not self.sv.throughWalls)
		marks[i].size, marks[i].alpha = nil, nil
	end
end

local function Convert(x, y, z)
	return WorldPositionToGuiRender3DPosition(floor(x + 0.5), floor(y + 0.5), floor(z + 0.5))
end

local function Place(mark)
	local rx, ry, rz = Convert(mark.x, mark.y, mark.z)
	if not (A.IsNumber(rx) and A.IsNumber(ry) and A.IsNumber(rz)) then
		return false
	end
	if mark.rx ~= rx or mark.ry ~= ry or mark.rz ~= rz then
		mark.control:Set3DRenderSpaceOrigin(rx, ry, rz)
		mark.rx, mark.ry, mark.rz = rx, ry, rz
	end
	return true
end

local function SetMarkHidden(mark, hidden)
	if mark.hidden ~= hidden then
		mark.hidden = hidden
		mark.control:SetHidden(hidden)
	end
end

function A:HideWorld(why)
	local w = self.world
	w.why, w.used = why, 0
	if w.shown then
		w.shown = false
		w.window:SetHidden(true)
		EVENT_MANAGER:UnregisterForUpdate(self.name .. "Face")
	end
end

-- Three times a second: which nodes, where, how big, how faint.
function A:UpdateWorld(zone, x, y, z)
	local w, sv, near = self.world, self.sv, self.near
	if not sv.world then
		return self:HideWorld("switched off in the settings")
	end
	if near.n == 0 then
		return self:HideWorld("no node near")
	end
	if not w.window then
		self:CreateWorld()
	end
	local range = sv.range * 100
	local scale, opacity = sv.worldSize / 100, sv.worldOpacity / 100
	local used, most = 0, sv.worldCount
	for k = 1, near.n do
		if used >= most then
			break
		end
		local dx, dy, dz = near.x[k] - x, near.y[k] - y, near.z[k] - z
		local d = sqrt(dx * dx + dy * dy + dz * dz)
		if d <= range then
			self:EnsureMarks(used + 1)
			local mark = w.marks[used + 1]
			-- in steps of 10 cm and 2 %, so that a slow walk does not rewrite every marker
			local size = floor(min(MAX_M, BASE_M + d / 100 * GROWTH) * scale * 10 + 0.5) / 10
			local alpha = floor(opacity * (1 - FADE * d / range) * 50 + 0.5) / 50
			mark.x, mark.y, mark.z = near.x[k], near.y[k] + size * 50, near.z[k]
			if Place(mark) then
				used = used + 1
				local control = mark.control
				local kind = near.t[k]
				if mark.kind ~= kind then
					control:SetTexture(A.PIN_FILES[kind])
					mark.kind = kind
				end
				if mark.size ~= size then
					control:Set3DLocalDimensions(size * 0.5, size)
					mark.size = size
				end
				if mark.alpha ~= alpha then
					control:SetColor(1, 1, 1, alpha)
					mark.alpha = alpha
				end
			end
		end
	end
	for i = 1, #w.marks do
		SetMarkHidden(w.marks[i], i > used)
	end
	w.used = used
	if used == 0 then
		return self:HideWorld("no node in range")
	end
	w.why = "shown"
	w.heading = nil -- a marker that just came in has not been turned yet
	self:Face()
	if not w.shown then
		w.shown = true
		w.window:SetHidden(false)
		EVENT_MANAGER:RegisterForUpdate(self.name .. "Face", FACE_MS, self.faceTick)
	end
end

function A:Face()
	local w = self.world
	local window, marks, used = w.window, w.marks, w.used
	if used == 0 then
		return
	end
	local ox, oy, oz = window:Get3DRenderSpaceOrigin()
	if ox ~= 0 or oy ~= 0 or oz ~= 0 then
		window:Set3DRenderSpaceOrigin(0, 0, 0)
	end
	local first = marks[1]
	local rx, ry, rz = Convert(first.x, first.y, first.z)
	if rx ~= first.rx or ry ~= first.ry or rz ~= first.rz then -- the game moved its 3D origin
		w.moves = w.moves + 1
		for i = 1, used do
			Place(marks[i])
		end
	end
	local heading = GetPlayerCameraHeading()
	if type(heading) ~= "number" or heading ~= heading then
		return
	end
	if not w.heading or abs(heading - w.heading) > HEADING_EPS then
		w.heading = heading
		for i = 1, used do
			marks[i].control:Set3DRenderSpaceOrientation(0, heading, 0)
		end
	end
end

A.loaded.World = true
