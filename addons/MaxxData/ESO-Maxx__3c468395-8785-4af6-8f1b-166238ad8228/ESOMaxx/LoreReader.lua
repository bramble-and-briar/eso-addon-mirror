local NAME = "ESOMaxxLoreReader"
local AUTO_READ_NAME = NAME .. "AutoRead"
local fonts = {
	Sans = "EsoUI/Common/Fonts/Univers67.slug",
	Serif = "EsoUI/Common/Fonts/ProseAntiquePSMT.slug",
}

function ESOMaxxInitializeLoreReader()
	local settings, title, body, scene, overlay, background, heading, scroll, scrollChild, textLabel, layoutLabel
	local pages, pageIndex = {}, 1
	local attached, viewing, warned, sceneShown, bookReceived = false, false, false, false, false
	local autoReadPending, autoReadGeneration = false, 0
	local nativeGroup, openGroup, readerGroup, nativeBook, nativeImage, bookWasHidden, imageWasHidden
	local ReadVisible

	local function Warn(message)
		if not warned then d("ESO Maxx: Accessible lore view unavailable: " .. message) warned = true end
	end

	local function Active()
		return settings and settings.enabled and settings.loreReaderEnabled
	end

	local function Font(size)
		return string.format("%s|%d|soft-shadow-thin", fonts[settings.loreReaderFont], size)
	end

	local function CancelAutoRead()
		autoReadGeneration = autoReadGeneration + 1
		if autoReadPending then
			EVENT_MANAGER:UnregisterForUpdate(AUTO_READ_NAME)
			autoReadPending = false
		end
	end

	local function NarrationEnabled()
		return type(GetSetting_Bool) == "function" and SETTING_TYPE_ACCESSIBILITY ~= nil
			and ACCESSIBILITY_SETTING_ACCESSIBILITY_MODE ~= nil and ACCESSIBILITY_SETTING_SCREEN_NARRATION ~= nil
			and GetSetting_Bool(SETTING_TYPE_ACCESSIBILITY, ACCESSIBILITY_SETTING_ACCESSIBILITY_MODE)
			and GetSetting_Bool(SETTING_TYPE_ACCESSIBILITY, ACCESSIBILITY_SETTING_SCREEN_NARRATION)
	end

	local function StopAvailable()
		return type(ClearNarrationQueue) == "function" and type(ClearActiveNarration) == "function" and NARRATION_TYPE_UI_SCREEN ~= nil
	end

	local function CanStop()
		return viewing and NarrationEnabled() and StopAvailable()
	end

	local function CanRead()
		return CanStop() and type(AddPendingNarrationText) == "function" and type(RequestReadPendingNarrationTextToClient) == "function"
			and type(body) == "string" and body ~= "" and type(pages[pageIndex]) == "string" and pages[pageIndex] ~= ""
	end

	local function NarrationGuidance()
		if settings.loreReaderTutorial and not NarrationEnabled() then
			d("ESO Maxx tutorial: Enable Accessibility Mode and Screen Narration through ESO's normal Options > Accessibility menu before reading aloud. Tutorial messages use system chat; enable ESO Narrate Chat to hear them.")
		end
	end

	local function StopNarration()
		if not StopAvailable() then
			d("ESO Maxx: Stop narration APIs are unavailable.") return false
		end
		local manager = SCREEN_NARRATION_MANAGER
		if manager and type(manager.GetQueuedNarration) == "function" and type(manager.ClearQueuedNarration) == "function" then
			local queued = manager:GetQueuedNarration(NARRATION_TYPE_UI_SCREEN)
			if queued and type(queued.GetCustomObjectName) == "function" and queued:GetCustomObjectName() == "loreReader" then
				manager:ClearQueuedNarration(NARRATION_TYPE_UI_SCREEN)
			end
		end
		ClearNarrationQueue(NARRATION_TYPE_UI_SCREEN)
		ClearActiveNarration()
		return true
	end

	local function RunAutomaticNarration()
		if not (Active() and viewing and sceneShown) then return end
		if settings.loreReaderInterrupt and not StopNarration() then return end
		if settings.loreReaderAutoRead then ReadVisible(true) end
	end

	local function ScheduleAutoRead()
		CancelAutoRead()
		if not settings.loreReaderAutoRead and not settings.loreReaderInterrupt then return end
		if not settings.loreReaderInterrupt or settings.loreReaderInterruptDelay == 0 then
			RunAutomaticNarration()
			return
		end
		if type(EVENT_MANAGER.RegisterForUpdate) ~= "function" or type(EVENT_MANAGER.UnregisterForUpdate) ~= "function" then
			d("ESO Maxx: Automatic lore narration timer is unavailable.") return
		end
		local generation = autoReadGeneration
		autoReadPending = true
		EVENT_MANAGER:RegisterForUpdate(AUTO_READ_NAME, settings.loreReaderInterruptDelay * 1000, function()
			if generation ~= autoReadGeneration then return end
			CancelAutoRead()
			RunAutomaticNarration()
		end)
	end

	local function Render()
		local width, height = GuiRoot:GetDimensions()
		local w, h = math.floor(width * 0.90), math.floor(height * 0.82)
		local textWidth, textHeight = w - 80, h - 110
		if textWidth <= 0 or textHeight <= 0 then Warn("screen dimensions are invalid.") return false end
		overlay:SetDimensions(w, h)
		background:SetCenterColor(settings.loreReaderBackgroundRed, settings.loreReaderBackgroundGreen, settings.loreReaderBackgroundBlue, settings.loreReaderBackgroundAlpha)
		heading:SetColor(settings.loreReaderTextRed, settings.loreReaderTextGreen, settings.loreReaderTextBlue, settings.loreReaderTextAlpha)
		textLabel:SetColor(settings.loreReaderTextRed, settings.loreReaderTextGreen, settings.loreReaderTextBlue, settings.loreReaderTextAlpha)
		heading:SetFont(Font(math.min(settings.loreReaderSize, 40)))
		textLabel:SetFont(Font(settings.loreReaderSize))
		layoutLabel:SetFont(Font(settings.loreReaderSize))
		heading:SetDimensions(textWidth, 60)
		scroll:SetDimensions(textWidth, textHeight)
		scrollChild:SetWidth(textWidth)
		textLabel:SetWidth(textWidth)
		layoutLabel:SetWidth(textWidth)
		heading:SetText(title or "")
		local text = body and body ~= "" and body or "Text is unavailable for this item. Return to the original view."
		text = text:gsub("|[cC]%x%x%x%x%x%x", ""):gsub("|[rR]", "")
		layoutLabel:SetText(text)
		local lineHeight, count = layoutLabel:GetFontHeight(), layoutLabel:GetNumLines()
		if not lineHeight or lineHeight <= 0 or not count or count < 1 then Warn("text layout could not be calculated.") return false end
		local capacity = math.floor(textHeight / lineHeight)
		if capacity < 1 then Warn("a line of text does not fit the reading area.") return false end
		local fittedPages, first = {}, 1
		while first <= count do
			local last = math.min(count, first + capacity - 1)
			local pageText
			while last >= first do
				pageText = layoutLabel:GetTextForLines(first, last)
				if type(pageText) ~= "string" then Warn("page text could not be calculated.") return false end
				textLabel:SetText(pageText)
				local measuredHeight = textLabel:GetTextHeight()
				if not measuredHeight or measuredHeight < 0 then Warn("page height could not be calculated.") return false end
				if measuredHeight <= textHeight then break end
				last = last - 1
			end
			if last < first then Warn("a line of text does not fit the reading area.") return false end
			fittedPages[#fittedPages + 1] = pageText
			first = last + 1
		end
		pages = fittedPages
		pageIndex = math.max(1, math.min(pageIndex, #pages))
		textLabel:SetText(pages[pageIndex])
		scroll:SetVerticalScroll(0)
		return true
	end

	local function CreateControls()
		if overlay then return true end
		if not GuiRoot or not ZO_LoreReader or not WINDOW_MANAGER or not CT_CONTROL or not CT_BACKDROP or not CT_LABEL or not CT_SCROLL or not SCROLL_BOUNDING_UNBOUND or not CENTER or not TOP or not TOPLEFT or not TEXT_ALIGN_CENTER then
			Warn("required controls are missing.") return false
		end
		overlay = WINDOW_MANAGER:CreateControl(nil, ZO_LoreReader, CT_CONTROL)
		overlay:SetAnchor(CENTER, GuiRoot, CENTER, 0, -35)
		overlay:SetHidden(true)
		background = WINDOW_MANAGER:CreateControl(nil, overlay, CT_BACKDROP)
		background:SetAnchorFill(overlay)
		heading = WINDOW_MANAGER:CreateControl(nil, overlay, CT_LABEL)
		heading:SetAnchor(TOP, overlay, TOP, 0, 20)
		heading:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
		scroll = WINDOW_MANAGER:CreateControl(nil, overlay, CT_SCROLL)
		scroll:SetAnchor(TOP, overlay, TOP, 0, 85)
		scroll:SetScrollBounding(SCROLL_BOUNDING_UNBOUND)
		scrollChild = WINDOW_MANAGER:CreateControl(nil, scroll, CT_CONTROL)
		scrollChild:SetAnchor(TOPLEFT, scroll, TOPLEFT, 0, 0)
		scrollChild:SetResizeToFitDescendents(true)
		textLabel = WINDOW_MANAGER:CreateControl(nil, scrollChild, CT_LABEL)
		textLabel:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, 0)
		layoutLabel = WINDOW_MANAGER:CreateControl(nil, overlay, CT_LABEL)
		layoutLabel:SetAnchor(TOPLEFT, overlay, TOPLEFT, 0, 0)
		layoutLabel:SetStoreLineEndingCharacterIndices(true)
		layoutLabel:SetHidden(true)
		return true
	end

	local function CloseView(restoreNative)
		CancelAutoRead()
		if not viewing then return end
		viewing = false
		KEYBIND_STRIP:RemoveKeybindButtonGroup(readerGroup)
		overlay:SetHidden(true)
		nativeBook:SetHidden(bookWasHidden)
		nativeImage:SetHidden(imageWasHidden)
		nativeBook, nativeImage = nil, nil
		if restoreNative and attached then
			KEYBIND_STRIP:AddKeybindButtonGroup(nativeGroup)
			KEYBIND_STRIP:AddKeybindButtonGroup(openGroup)
		end
	end

	local function OpenView()
		if not Active() or not attached or viewing or not CreateControls() then return end
		if not LORE_READER.bookContainer or not LORE_READER.overrideImageTexture then Warn("native book controls are missing.") return end
		if not Render() then return end
		nativeBook, nativeImage = LORE_READER.bookContainer, LORE_READER.overrideImageTexture
		bookWasHidden, imageWasHidden = nativeBook:IsHidden(), nativeImage:IsHidden()
		nativeBook:SetHidden(true) nativeImage:SetHidden(true)
		KEYBIND_STRIP:RemoveKeybindButtonGroup(openGroup)
		KEYBIND_STRIP:RemoveKeybindButtonGroup(nativeGroup)
		viewing = true
		overlay:SetHidden(false)
		KEYBIND_STRIP:AddKeybindButtonGroup(readerGroup)
		if not settings.loreReaderAutoRead then NarrationGuidance() end
		ScheduleAutoRead()
	end

	local function ScrollBy(direction)
		local previous = pageIndex
		pageIndex = math.max(1, math.min(#pages, pageIndex + direction))
		if pageIndex ~= previous then
			textLabel:SetText(pages[pageIndex])
			ScheduleAutoRead()
		end
		KEYBIND_STRIP:UpdateKeybindButtonGroup(readerGroup)
	end

	ReadVisible = function(automatic)
		CancelAutoRead()
		if not viewing then return end
		if type(AddPendingNarrationText) ~= "function" or type(RequestReadPendingNarrationTextToClient) ~= "function" or not NARRATION_TYPE_UI_SCREEN then
			d("ESO Maxx: Lore narration APIs are unavailable.") return
		end
		if type(body) ~= "string" or body == "" then d("ESO Maxx: No lore text is available to read.") return end
		local visibleText = pages[pageIndex]
		if type(visibleText) ~= "string" or visibleText == "" then d("ESO Maxx: Visible lore text is unavailable.") return end
		if type(GetSetting_Bool) ~= "function" or not SETTING_TYPE_ACCESSIBILITY or not ACCESSIBILITY_SETTING_ACCESSIBILITY_MODE or not ACCESSIBILITY_SETTING_SCREEN_NARRATION then
			d("ESO Maxx: Screen Narration setting APIs are unavailable.") return
		end
		if not NarrationEnabled() then NarrationGuidance() return end
		if not automatic and not StopNarration() then return end
		local ending = settings.loreReaderPageEnding
		if pageIndex == #pages then ending = settings.loreReaderLoreEnding end
		local narrationText = visibleText
		if pageIndex == 1 and type(title) == "string" and title ~= "" then narrationText = title .. "\n\n" .. narrationText end
		if ending ~= "None" then narrationText = narrationText .. "\n\n" .. ending .. "." end
		AddPendingNarrationText(narrationText)
		RequestReadPendingNarrationTextToClient(NARRATION_TYPE_UI_SCREEN)
	end

	local function AttemptStop()
		CancelAutoRead()
		if not NarrationEnabled() then return end
		StopNarration()
	end

	openGroup = { { name = "Accessible View", keybind = "UI_SHORTCUT_TERTIARY", callback = OpenView } }
	readerGroup = {
		{ name = "Re/Read", order = 7, gamepadOrder = 7, keybind = "UI_SHORTCUT_PRIMARY", callback = function() ReadVisible(false) end, enabled = CanRead },
		{ name = "Stop", order = 6, gamepadOrder = 6, keybind = "UI_SHORTCUT_SECONDARY", callback = AttemptStop, enabled = CanStop },
		{ name = "Prev", order = 5, gamepadOrder = 5, keybind = "UI_SHORTCUT_LEFT_TRIGGER", callback = function() ScrollBy(-1) end, enabled = function() return pageIndex > 1 end },
		{ name = "Next", order = 4, gamepadOrder = 4, keybind = "UI_SHORTCUT_RIGHT_TRIGGER", callback = function() ScrollBy(1) end, enabled = function() return pageIndex < #pages end },
		{ name = "Hide", order = 3, gamepadOrder = 3, keybind = "UI_SHORTCUT_TERTIARY", callback = function() CloseView(true) end },
		{ name = "Back", order = 2, gamepadOrder = 2, keybind = "UI_SHORTCUT_NEGATIVE", callback = function() SCENE_MANAGER:HideCurrentScene() end },
	}

	local function Detach(restoreNative)
		CancelAutoRead()
		if not attached then return end
		if viewing then CloseView(restoreNative) end
		KEYBIND_STRIP:RemoveKeybindButtonGroup(openGroup)
		attached, nativeGroup = false, nil
	end

	local function ClearBook()
		bookReceived, title, body = false, nil, nil
		pages, pageIndex = {}, 1
	end

	local function Attach()
		if not Active() or attached or not scene or not sceneShown or not bookReceived then return end
		local reader = LORE_READER
		if not reader or not reader.gamepadKeybindStripDescriptor then Warn("native reader controls are missing.") return end
		nativeGroup = reader.gamepadKeybindStripDescriptor
		attached = true
		KEYBIND_STRIP:AddKeybindButtonGroup(openGroup)
		if settings.loreReaderAutomatic then OpenView() end
	end

	local function OnSceneState(_, newState)
		if newState == SCENE_SHOWN then
			sceneShown = true
			Attach()
		elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
			Detach()
			sceneShown = false
			ClearBook()
		end
	end

	local function Initialize()
		if scene then return true end
		if not EVENT_SHOW_BOOK or not EVENT_HIDE_BOOK or not SCENE_SHOWN or not SCENE_HIDING or not SCENE_HIDDEN
			or not EVENT_MANAGER or not KEYBIND_STRIP or not SCENE_MANAGER or not GAMEPAD_LORE_READER_DEFAULT_SCENE then
			Warn("world-lore scene or input APIs are missing.") return false
		end
		scene = GAMEPAD_LORE_READER_DEFAULT_SCENE
		scene:RegisterCallback("StateChange", OnSceneState)
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SHOW_BOOK, function(_, newTitle, newBody)
			Detach(true)
			ClearBook()
			title, body, bookReceived = newTitle, newBody, true
			if sceneShown then Attach() end
		end)
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HIDE_BOOK, function()
			Detach()
			sceneShown = false
			ClearBook()
		end)
		if EVENT_INTERFACE_SETTING_CHANGED then
			EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INTERFACE_SETTING_CHANGED, function(_, settingType, settingId)
				if viewing and settingType == SETTING_TYPE_ACCESSIBILITY
					and (settingId == ACCESSIBILITY_SETTING_ACCESSIBILITY_MODE or settingId == ACCESSIBILITY_SETTING_SCREEN_NARRATION) then
					KEYBIND_STRIP:UpdateKeybindButtonGroup(readerGroup)
				end
			end)
		end
		return true
	end

	return function(newSettings)
		settings = newSettings
		CancelAutoRead()
		if not Active() then
			Detach(true)
			return
		end
		if Initialize() then
			if viewing then
				if Render() then
					KEYBIND_STRIP:UpdateKeybindButtonGroup(readerGroup)
					ScheduleAutoRead()
				else CloseView(true) end
			else Attach() end
		end
	end
end
