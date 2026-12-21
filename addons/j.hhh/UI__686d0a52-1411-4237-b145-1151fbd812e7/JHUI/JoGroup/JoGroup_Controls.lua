JHUI_JoGroup = JHUI_JoGroup or {}
local Jo = JHUI_JoGroup
local wim = GetWindowManager()
local anm = GetAnimationManager()
local sf = Jo.Scale()

Jo.container = {}
Jo.frame = {}
Jo.maxArrows = 3

-------------------------------------------------------------------------------------------------
--  Create Controls --
-------------------------------------------------------------------------------------------------
function Jo.CreateControls()
	local tlw = wim:CreateTopLevelWindow("JHUI_JoGroupContainer")
	tlw:SetDimensions(145, 60)
	tlw:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT)
	tlw:SetMovable(false)
	tlw:SetMouseEnabled(false)
	tlw:SetClampedToScreen(true)
	tlw:SetHidden(false)

	tlw.backdrop = wim:CreateControl(nil, tlw, CT_BACKDROP)
	tlw.backdrop:SetAnchorFill()
	tlw.backdrop:SetDrawLayer(1)
	tlw.backdrop:SetHidden(true)
	tlw.backdrop:SetCenterColor(1, 1, 1, 0)
	tlw.backdrop:SetEdgeColor(1, 1, 1, 0.6)
	tlw.backdrop:SetEdgeTexture(nil, 1, 1, (2*sf))

	Jo.container = tlw

	for i = 1, Jo.capacity do
		local frame = wim:CreateControl("JHUI_JoGroupUnit"..i, Jo.container, CT_CONTROL)
		frame:SetDimensions(145, 60)
		frame:SetAnchor(TOPLEFT, Jo.container, TOPLEFT)
		frame:SetMouseEnabled(false)

		frame.bgColor = wim:CreateControl(nil, frame, CT_BACKDROP)
		frame.bgColor:SetAnchorFill()
		frame.bgColor:SetDrawLayer(0)
		frame.bgColor:SetDrawLevel(0)
		frame.bgColor:SetCenterColor(0, 0, 0, 0)
		frame.bgColor:SetEdgeColor(0, 0, 0, 0)
		frame.bgColor:SetEdgeTexture(nil, 1, 1, (2*sf))

		frame.bg = wim:CreateControl(nil, frame, CT_TEXTURE)
		frame.bg:SetDimensions(150, 80)
		frame.bg:SetAnchor(BOTTOMLEFT, frame, BOTTOMLEFT, 0, 0)
		frame.bg:SetDrawLayer(0)
		frame.bg:SetDrawLevel(1)
		frame.bg:SetTexture("EsoUI/Art/HUD/Gamepad/LootHistoryBG.dds")
		frame.bg:SetAlpha(0.8)
		frame.bg:SetInheritAlpha(false)

		-- Healthbar
		frame.statusBar = wim:CreateControl(nil, frame, CT_CONTROL)
		frame.statusBar:SetDimensions(140, 20)
		frame.statusBar:SetAnchor(BOTTOM, frame, BOTTOM, 0, -(3*sf))

			frame.barBg = wim:CreateControl(nil, frame.statusBar, CT_BACKDROP)
			frame.barBg:SetAnchorFill()
			frame.barBg:SetDrawLayer(1)
			frame.barBg:SetDrawLevel(0)
			frame.barBg:SetCenterColor(0, 0, 0, 0.6)
			frame.barBg:SetEdgeColor(0, 0, 0, 1)
			frame.barBg:SetEdgeTexture(nil, 1, 1, (2*sf))
			frame.barBg:SetInheritAlpha(false)

			frame.bar = wim:CreateControl(nil, frame.statusBar, CT_STATUSBAR)
			frame.bar:SetDimensions(frame.statusBar:GetWidth()-(4*sf), frame.statusBar:GetHeight()-(4*sf))
			frame.bar:SetAnchor(TOP, frame.statusBar, TOP, 0, (2*sf))
			frame.bar:SetDrawLayer(1)
			frame.bar:SetDrawLevel(1)
			frame.bar:SetColor(0.4, 0.4, 0.4, 1)
			frame.bar:SetBarAlignment(0)
			frame.bar:SetMinMax(0, 1000)
			frame.bar:SetValue(1000)

				frame.gloss = wim:CreateControl(nil, frame.bar, CT_STATUSBAR)
				frame.gloss:SetDimensions(frame.bar:GetDimensions())
				frame.gloss:SetAnchor(TOP, frame.bar, TOP)
				frame.gloss:SetDrawLayer(1)
				frame.gloss:SetDrawLevel(3)
				frame.gloss:SetTexture("EsoUI/Art/Miscellaneous/timerBar_genericFill_gloss.dds")
				frame.gloss:SetTextureCoords(0, 1, 0, 0.8125)
				frame.gloss:SetBarAlignment(0)
				frame.gloss:SetMinMax(0, 1000)
				frame.gloss:SetValue(1000)

            -- One shared statusbar per unit for shielding OR healing absorption.
            -- Same anchor and remaining-width calculation as upstream JoGroup.
            frame.mitigation = wim:CreateControl(nil, frame.statusBar, CT_STATUSBAR)
            frame.mitigation:SetAnchor(TOPLEFT, frame.bar, TOPLEFT)
            frame.mitigation:SetDimensions(frame.bar:GetDimensions())
            frame.mitigation:SetDrawLayer(1)
            frame.mitigation:SetDrawLevel(2)
            frame.mitigation:SetBarAlignment(0)
            frame.mitigation:SetMinMax(0, 1)
            frame.mitigation:SetValue(0)
            frame.mitigation:SetHidden(true)

			frame.barBorder = wim:CreateControl(nil, frame.statusBar, CT_BACKDROP)
			frame.barBorder:SetAnchorFill()
			frame.barBorder:SetDrawLayer(1)
			frame.barBorder:SetDrawLevel(9)
			frame.barBorder:SetCenterColor(0, 0, 0, 0)
			frame.barBorder:SetEdgeColor(0, 0, 0, 1)
			frame.barBorder:SetEdgeTexture(nil, 1, 1, (2*sf))
			frame.barBorder:SetInheritAlpha(false)

		ZO_PreHookHandler(frame.bar, "OnMinMaxValueChanged", function(_, min, max)
			frame.gloss:SetMinMax(min, max)
            Jo.PositionMitigation(frame)
		end)
		ZO_PreHookHandler(frame.bar, "OnValueChanged", function(_, value)
			frame.gloss:SetValue(value)
            Jo.PositionMitigation(frame)
		end)

		-- Labels
		frame.dead = wim:CreateControl(nil, frame, CT_TEXTURE)
		frame.dead:SetDimensions(48, 48)
		frame.dead:SetAnchor(BOTTOM, frame, BOTTOM, 0, (2*sf))
		frame.dead:SetDrawLayer(2)
		frame.dead:SetDrawLevel(0)
		frame.dead:SetHidden(true)
		frame.dead:SetTexture("EsoUI/Art/Icons/Mapkey/mapkey_groupboss.dds")

		frame.info = wim:CreateControl(nil, frame, CT_LABEL)
		frame.info:SetAnchor(CENTER, frame.bar, CENTER)
		frame.info:SetDrawLayer(2)
		frame.info:SetDrawLevel(1)
		frame.info:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
		frame.info:SetVerticalAlignment(TEXT_ALIGN_BOTTOM)
		frame.info:SetColor(1, 1, 1, 1)
		frame.info:SetAlpha(1)
		frame.info:SetFont("$(BOLD_FONT)|13|soft-shadow-thick")
		frame.info:SetText("18000 (100%)")

		frame.hidden = wim:CreateControl(nil, frame, CT_TEXTURE)
		frame.hidden:SetDimensions(0, 18)
		frame.hidden:SetAnchor(BOTTOMRIGHT, frame.statusBar, TOPRIGHT, -sf, 0)
		frame.hidden:SetDrawLayer(2)
		frame.hidden:SetDrawLevel(2)
		frame.hidden:SetTexture("esoui/art/inventory/inventory_icon_hiddenby.dds")

		frame.food = wim:CreateControl(nil, frame, CT_TEXTURE)
		frame.food:SetDimensions(0, 18)
		frame.food:SetAnchor(TOPRIGHT, frame.hidden, TOPLEFT, -sf, 0)
		frame.food:SetDrawLayer(2)
		frame.food:SetDrawLevel(2)
		frame.food:SetTexture("esoui/art/icons/mapkey/mapkey_farm.dds")

		frame.name = wim:CreateControl(nil, frame, CT_LABEL)
		frame.name:SetDimensions(140, 15)
		frame.name:SetAnchor(BOTTOMLEFT, frame.statusBar, TOPLEFT, sf, -sf)
		frame.name:SetDrawLayer(2)
		frame.name:SetDrawLevel(1)
		frame.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
		frame.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
		frame.name:SetFont("$(BOLD_FONT)|13|soft-shadow-thin")
		frame.name:SetText("@Name")

		frame.arrow = {}
		for i = 1, Jo.maxArrows do
			local ok, arrow = pcall(wim.CreateControlFromVirtual,wim,nil,frame,"ZO_ArrowRegeneration_Gamepad_Template")
			if not ok or not arrow then break end
			frame.arrow[i] = arrow
			frame.arrow[i]:SetDimensions(16, 16)
			frame.arrow[i]:SetDrawLayer(3)
			frame.arrow[i]:SetDrawLevel(0)
			frame.arrow[i]:SetHidden(true)
			local okAnim, timeline = pcall(anm.CreateTimelineFromVirtual,anm,"ArrowRegenerationAnimation",frame.arrow[i])
			if not okAnim or not timeline then break end
			frame.arrow[i].animation = timeline
			frame.arrow[i].animation:SetHandler("OnStop", function() 
				frame.arrow[i]:SetHidden(true) 
			end)
		end

		Jo.frame["group"..i] = frame
	end
end
