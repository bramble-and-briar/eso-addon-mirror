local sam = JHUI_Samurai
local WM = GetWindowManager()
local SM = SCENE_MANAGER

sam.UI = { }
sam.UI.activeAlerts = { }

function sam._onMoveStop()
	local _, aPoint, _, aRelPoint, aOffX, aOffY = sam.UI.activeAlerts[1]:GetAnchor(0)
	local _, tPoint, _, tRelPoint, tOffX, tOffY = sam.UI.timedAlert:GetAnchor(0)
	sam.savedVars.activeOffsetX = aOffX
	sam.savedVars.activeOffsetY = aOffY
	sam.savedVars.activePoint = aPoint
	sam.savedVars.activeRelPoint = aRelPoint

	sam.savedVars.timedOffsetX = tOffX
	sam.savedVars.timedOffsetY = tOffY
	sam.savedVars.timedPoint = tPoint
	sam.savedVars.timedRelPoint = tRelPoint
	MyUIMover.Menu:SaveAnchor(sam.UI.activeAlerts[1])
	MyUIMover.Menu:SaveAnchor(sam.UI.timedAlert)
end

function sam.UI.spawnNotificationFrame()
	local newFrameNum = #sam.UI.activeAlerts + 1
	sam.UI.activeAlerts[newFrameNum] = WM:CreateControlFromVirtual("JHUI_Samurai_NOTI_" .. newFrameNum, sam.UI.window, "JHUI_SamuraiNotificationTemplate")
	sam.UI.activeAlerts[newFrameNum]:SetAnchor(BOTTOM, sam.UI.activeAlerts[newFrameNum - 1], TOP, 0, -10)
	sam.UI.activeAlerts[newFrameNum]:SetText("Notification #" .. tostring(newFrameNum))
	return newFrameNum
end

function sam.UI.getAvailableNotificationFrame()
	for num,frame in ipairs(sam.UI.activeAlerts) do
		if frame:IsControlHidden() then

			return num
		end
	end
	return sam.UI.spawnNotificationFrame()
end

function sam.UI.displayAlert(frameNum, formattedMessage)
	sam.UI.activeAlerts[frameNum]:SetText(formattedMessage)
	sam.UI.activeAlerts[frameNum]:SetHidden(false)
end

function sam.UI.hideAlert(frameNum)
	if sam.UI.activeAlerts[frameNum] then
		sam.UI.activeAlerts[frameNum]:SetHidden(true)
	end
end

function sam.UI.setHudDisplay(value)
	if value then
		SM:GetScene("hud"):AddFragment(sam.UI.windowFragment)
		SM:GetScene("hudui"):AddFragment(sam.UI.windowFragment)
	else
		SM:GetScene("hud"):RemoveFragment(sam.UI.windowFragment)
		SM:GetScene("hudui"):RemoveFragment(sam.UI.windowFragment)
	end
	local hud, hudui = SM:GetScene("hud"), SM:GetScene("hudui")
	local showing = (hud and hud.IsShowing and hud:IsShowing()) or (hudui and hudui.IsShowing and hudui:IsShowing())
	sam.UI.window:SetHidden(value and not showing)
	sam.UI.timedAlert:SetHidden(value)
	sam.UI.timedAlert:SetText("Timed Alert")
	sam.UI.timedAlert:SetMovable(not value)
	sam.UI.timedAlert:SetMouseEnabled(not value)
	for num,frame in ipairs(sam.UI.activeAlerts) do
		frame:SetHidden(value)
		frame:SetText("Notification #"..num)
	end
	sam.UI.activeAlerts[1]:SetMovable(not value)
	sam.UI.activeAlerts[1]:SetMouseEnabled(not value)
end

function sam.buildDisplay()
	local window = WM:CreateTopLevelWindow("JHUI_Samurai_DISPLAY")

	window:SetAnchorFill()
	window:SetMouseEnabled(false)
	window:SetMovable(false)
	window:SetHidden(false)
	window:SetResizeToFitDescendents(true)

	local noti1 = WM:CreateControlFromVirtual("JHUI_Samurai_NOTI_1", window, "JHUI_SamuraiNotificationTemplate")
	noti1:SetAnchor(sam.savedVars.activePoint, window, sam.savedVars.activeRelPoint, sam.savedVars.activeOffsetX, sam.savedVars.activeOffsetY)
	noti1:SetHandler("OnMoveStop", function(...) sam._onMoveStop() end)
	noti1:SetText("Notification #1")

	local timedAlert = WM:CreateControlFromVirtual("JHUI_Samurai_TIMED_ALERT", window, "JHUI_SamuraiNotificationTemplate")
	timedAlert:SetAnchor(sam.savedVars.timedPoint, window, sam.savedVars.timedRelPoint, sam.savedVars.timedOffsetX, sam.savedVars.timedOffsetY)
	timedAlert:SetFont("$(BOLD_FONT)|$(KB_40)|thick-outline")
	timedAlert:SetColor(1, 1, .25)
	timedAlert:SetText("Timer Notification")
	timedAlert:SetHandler("OnMoveStop", function(...) sam._onMoveStop() end)

	sam.UI.window = window
	sam.UI.windowFragment = ZO_HUDFadeSceneFragment:New(sam.UI.window)
	sam.UI.timedAlert = timedAlert
	sam.UI.activeAlerts[1] = noti1
	sam.UI.setHudDisplay(true)
end


-- Mover-only controls: use the same label template and timer font as live HUD.
-- Nothing here reserves an active-alert frame or fires a sound/combat event.
function sam.UI.getMoverPreview()
    if not sam.UI.previewWindow then
        local window=WM:CreateTopLevelWindow("JHUI_Samurai_MoverPreview")
        window:SetAnchorFill(GuiRoot)
        window:SetMouseEnabled(false)
        window:SetDrawTier(DT_HIGH)
        local a=WM:CreateControlFromVirtual("JHUI_Samurai_PreviewAlert",window,"JHUI_SamuraiNotificationTemplate")
        local t=WM:CreateControlFromVirtual("JHUI_Samurai_PreviewTimer",window,"JHUI_SamuraiNotificationTemplate")
        t:SetFont("$(BOLD_FONT)|$(KB_40)|thick-outline")
        t:SetColor(1,1,.25)
        a:SetText("|cFFCB30Interrupt!|r")
        t:SetText("Snipe: |cffcb304.8|r / |cFF00000.7|r\nPortal (next): |c88FFFF28.5|r")
        a:SetHidden(false);t:SetHidden(false)
        sam.UI.previewWindow=window
        sam.UI.previewAlert,sam.UI.previewTimer=a,t
    end
    local vars=MyUIMover.Vars or {}
    local function anchor(preview,live,name,point,rel,x,y)
        local saved=vars[name]
        preview:ClearAnchors()
        if type(saved)=="table" then
            preview:SetAnchor(saved[1],GuiRoot,saved[2],saved[3],saved[4])
        else
            preview:SetAnchor(point,GuiRoot,rel,x,y)
        end
    end
    local sv=sam.savedVars
    anchor(sam.UI.previewAlert,sam.UI.activeAlerts[1],"JHUI_Samurai_NOTI_1",sv.activePoint,sv.activeRelPoint,sv.activeOffsetX,sv.activeOffsetY)
    anchor(sam.UI.previewTimer,sam.UI.timedAlert,"JHUI_Samurai_TIMED_ALERT",sv.timedPoint,sv.timedRelPoint,sv.timedOffsetX,sv.timedOffsetY)
    sam.UI.previewWindow:SetHidden(false)
    return sam.UI.previewAlert,sam.UI.previewTimer
end
function sam.UI.hideMoverPreview()
    if sam.UI.previewWindow then sam.UI.previewWindow:SetHidden(true) end
end
