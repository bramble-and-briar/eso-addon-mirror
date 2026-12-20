-- ***** Pawprint's PVP Tools - Arrows *****



--------------------------------------------------
-- Initialize our namespace and variables
--------------------------------------------------
if not PVPTools then PVPTools = {} end
if not PVPTools.Arrows then PVPTools.Arrows = {} end
local PT = PVPTools
local AR = PVPTools.Arrows
local WM = WINDOW_MANAGER

local arrowTag = "|c62d27f[M&B] |r"

local nearArrow 	= {r ,g ,b}
local medArrow 		= {r, g, b}
local farArrow 		= {r, g, b}
-- lua unpack function

PT.leaderTarget	= nil
PT.calloutTarget	= nil

PT.controlLeaderArrowWindow 	= nil
PT.controlLeaderArrowTexture	= nil
PT.controlCalloutArrowWindow	= nil
PT.controlCalloutArrowTexture	= nil

PT.arrowTextures = {
	[1] = {"/esoui/art/icons/adr_adventureendingarrow.dds", 0},
	[2]	= {"/esoui/art/miscellaneous/gamepad/arrow_up.dds", 0},
	[3] = {"/esoui/art/housing/direction_perspective_arrow.dds", 0},
	[4]	= {"/esoui/art/housing/direction_arrow.dds", 0},
	[5] = {"/esoui/art/crowncrates/gamepad/gp_gemification_arrow.dds", 0},
	[6]	= {"/esoui/art/miscellaneous/gamepad/gp_scrollarrow_up.dds", 0},
	[7]	= {"/esoui/art/buttons/gamepad/gp_uparrow.dds", 0},
	[8]	= {"/esoui/art/buttons/large_uparrow_up.dds", 0},
	[9]	= {"/esoui/art/icons/gear_yffrebound_1hsword.dds", 0},
	[10]= {"/esoui/art/windows/gamepad/gp_windowpointer.dds", 0},
}

PT.arrowConditions = {
	["near"] 	= {},
	["medium"]	= {},
	["far"]		= {},

}


function AR.ToggleArrowModule()
	if PT.debug then PT.DebugEntry("PVPTools.Arrows.ToggleArrowModule") end
	
	PVPTools.ASV.settingsUseArrowsModule = not PVPTools.ASV.settingsUseArrowsModule
	
	if PVPTools.ASV.settingsUseArrowsModule then AR.InitializeArrows() end
	
	PVPTools.CheckEventRegistrations()
end


function AR.ToggleEnableArrow(arrow, control)
	if PT.debug then PT.DebugEntry("PVPTools.Arrows.ToggleLeaderArrow") end
	
	arrow.windowHidden = not arrow.windowHidden
	
	-- at some point we will need to do a check if the person is in group and if they are the leader for now we are just getting the framework established.  We need to copy the tests to the toggle module function too.
	control:SetHidden(arrow.windowHidden)
	--CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", PT.LAMpanel)
end

function AR.ToggleArrowMovable(arrow, control)
	if PT.debug then PT.DebugEntry("PVPTools.Arrows.ToggleArrowMovable") end
	
	arrow.windowLocked = not arrow.windowLocked
	control:SetMovable(not arrow.windowLocked)
	
end


function AR.OnArrowMoveStop(arrow, control)
	if PT.debug then PT.DebugEntry("PVPTools.Arrows.OnArrowMoveStop") end
	
	arrow.windowLocationX = control:GetLeft()
	arrow.windowLocationY = control:GetTop()
end


function AR.ToggleArrowResizeable(arrow, control)
	if PT.debug then PT.DebugEntry("PVPTools.Arrows.ToggleArrowResizeable") end
	
	arrow.resizeArrow = not arrow.resizeArrow
	PT.movmement = {
		initialWidth = 0,
		initialHeight = 0,
		initialMouseX = 0,
		initialMouseY = 0,
	}
	
	if arrow.resizeArrow then
		control:SetResizeHandleSize(16)
		control:SetMouseEnabled(true)
		control:SetHandler("OnResizeStart", AR.ArrowResizeOnStart(arrow, control, PT.movement))
		--control:setHandler("OnUpdate", function() end)
		control:SetHandler("OnResizeStop", AR.ArrowResizeOnStop(arrow, control, PT.movement))	
	else
		control:SetResizeHandleSize(0)
	end
	-- CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", PT.LAMpanel)
	
	-- -- Define the size of the grab/hit box area on the corner/edges (e.g., 16 pixels)
-- tTLW:SetResizeHandleSize(16)

-- -- Handlers for when resizing begins and ends
-- tTLW:SetHandler("OnResizeStart", function(self)
    -- -- Logic when user clicks and starts dragging the resize handle
-- end)

-- tTLW:SetHandler("OnResizeStop", function(self)
    -- local width, height = self:GetDimensions()
    -- -- Save or update child control dimensions here
-- end)
end

function AR.ArrowResizeOnStart(arrow, control, movement)
	d(arrow)
	d(control)
	d(movement)
	
end

function AR.ArrowResizeOnUpdate(arrow, control, movement)
d(arrow)
	d(control)
	d(movement)
end

function AR.ArrowResizeOnStop(arrow, control, movement)
d(arrow)
	d(control)
	d(movement)
end

function AR.SetArrowTexture(target, value)
	if PT.debug then PT.DebugEntry("PVPTools.Arrows.SetArrowTexture") end
	
	PVPTools.ASV.settingsArrows[target].arrowTexture = value
	
	if target == "Leader" then
		AR.UpdateArrow(PVPTools.ASV.settingsArrows[target], PT.controlLeaderArrowWindow, PT.controlLeaderArrowTexture)
	else
		AR.UpdateArrow(PVPTools.ASV.settingsArrows[target], PT.controlCalloutArrowWindow, PT.controlCalloutArrowTexture)
	end
end




function AR.InitializeArrows()
	if PT.debug then PT.DebugEntry("PVPTools.Arrows.InitializeArrows") end
	if PT.controlLeaderArrowWindow == nil then
		PT.controlLeaderArrowWindow, PT.controlLeaderArrowTexture = AR.CreateArrow(PVPTools.ASV.settingsArrows["Leader"])
	end
	
	PT.ASV.settingsArrows["Leader"].resizeArrow = false
	PT.ASV.settingsArrows["Callout"].resizeArrow = false
	
	CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", PT.LAMpanel)
	
	AR.ApplyArrowSettings(PVPTools.ASV.settingsArrows["Leader"], PT.controlLeaderArrowWindow, PT.controlLeaderArrowTexture)
	
end


function AR.CreateArrow(arrow)
	if PT.debug then PT.DebugEntry("PVPTools.Arrows.CreateArrow") end
	
	local windowName 	= "PVPTools_"..arrow.controlName
	local textureName 	= "PVPTools_"..arrow.controlName.."Texture"
	local TLW = WM:CreateTopLevelWindow(windowName)
	local AT = WM:CreateControl(textureName, TLW, CT_TEXTURE)
	
	return TLW, AT
end


function AR.ApplyArrowSettings(arrow, TLW, AT)
	if PT.debug then PT.DebugEntry("PVPTools.Arrows.ApplyArrowSettings") end
	
	TLW:SetDimensionConstraints(50, 50, 200, 200)
	TLW:SetClampedToScreen(true)
	TLW:ClearAnchors()
	TLW:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, arrow.windowLocationX, arrow.windowLocationY)
	TLW:SetDimensions(arrow.windowWidth, arrow.windowHeight)
	TLW:SetMovable(not arrow.windowLocked)
	TLW:SetMouseEnabled(true)
	TLW:SetHandler("OnMoveStop", function() PVPTools.Arrows.OnArrowMoveStop(arrow, TLW) end)
	TLW:SetAlpha(1)
	
	if PVPTools.ASV.settingsUseArrowsModule then
		TLW:SetHidden(arrow.windowHidden)
	else
		TLW:SetHidden(true)
	end
	
	AT:SetAnchorFill(topControl)
	AT:SetDrawLayer(1)
	AT:SetAlpha(arrow.windowAlpha)
	AT:SetTexture(PT.arrowTextures[arrow.arrowTexture][1])
end


function AR.UpdateArrow(arrow, topControl, textureControl, rotation, condition)
	if PT.debug then PT.DebugEntry("PVPTools.Arrows.UpdateArrow") end
	
	if not arrow or not topControl or not textureControl then return end
	
	-- local hiddenState = true
	-- if PVPTools.ASV.settingsUseArrowsModule then hiddenState = arrow.windowHidden else hiddenState = true end
	
	if not rotation then rotation = 0 end
	if not condition then condition = "none" end
	
	-- if condition == "none" then arrow.windowHidden = true end
	

	
end

