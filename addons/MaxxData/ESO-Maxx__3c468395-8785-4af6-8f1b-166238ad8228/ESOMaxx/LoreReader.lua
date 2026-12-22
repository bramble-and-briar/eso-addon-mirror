local NAME = "ESOMaxxLoreReader"
local fonts = {
	Sans = "EsoUI/Common/Fonts/Univers67.slug",
	Serif = "EsoUI/Common/Fonts/ProseAntiquePSMT.slug",
}

function ESOMaxxInitializeLoreReader()
	local settings, title, body, scene, overlay, background, heading, scroll, scrollChild, textLabel
	local offset, maxOffset, scrollStep = 0, 0, 1
	local attached, viewing, warned, sceneShown, bookReceived = false, false, false, false, false
	local nativeGroup, openGroup, readerGroup, nativeBook, nativeImage, bookWasHidden, imageWasHidden
	local ownsNarrator, changingNarrator, narratorChangedExternally = false, false, false
	local ReadVisible

	local function Warn(message)
		if not warned then d("ESO Maxx: Accessible lore view unavailable: " .. message) warned = true end
	end

	local function Active()
		return settings and settings.enabled and settings.experimentalEnabled and settings.loreReaderEnabled
	end

	local function Font(size)
		return string.format("%s|%d|soft-shadow-thin", fonts[settings.loreReaderFont], size)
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
		heading:SetDimensions(textWidth, 60)
		scroll:SetDimensions(textWidth, textHeight)
		scrollChild:SetWidth(textWidth)
		textLabel:SetWidth(textWidth)
		heading:SetText(title or "")
		local text = body and body ~= "" and body or "Text is unavailable for this item. Return to the original view."
		text = text:gsub("|[cC]%x%x%x%x%x%x", ""):gsub("|[rR]", "")
		textLabel:SetText(text)
		local lineHeight, textHeightActual = textLabel:GetFontHeight(), textLabel:GetTextHeight()
		if not lineHeight or lineHeight <= 0 or not textHeightActual or textHeightActual <= 0 then Warn("text layout could not be calculated.") return false end
		scrollStep = math.max(lineHeight, math.ceil(textHeight / lineHeight) * lineHeight)
		maxOffset = math.max(0, math.ceil(textHeightActual / scrollStep) - 1) * scrollStep
		offset = math.max(0, math.min(math.floor(offset / scrollStep) * scrollStep, maxOffset))
		scroll:SetVerticalScroll(offset)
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
		textLabel:SetStoreLineEndingCharacterIndices(true)
		return true
	end

	local function WriteNarrator(value)
		changingNarrator = true
		local success, message = pcall(SetSetting, SETTING_TYPE_ACCESSIBILITY, ACCESSIBILITY_SETTING_SCREEN_NARRATION, value, SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA)
		changingNarrator = false
		if not success then d("ESO Maxx: Screen Narration setting change failed: " .. tostring(message)) end
		return success
	end

	local function RestoreNarrator()
		if not ownsNarrator then return end
		ownsNarrator = false
		if GetSetting_Bool(SETTING_TYPE_ACCESSIBILITY, ACCESSIBILITY_SETTING_SCREEN_NARRATION) then
			if not WriteNarrator("0") or GetSetting_Bool(SETTING_TYPE_ACCESSIBILITY, ACCESSIBILITY_SETTING_SCREEN_NARRATION) then d("ESO Maxx: Could not restore Screen Narration. Check ESO accessibility settings.") end
		end
	end

	local function CloseView(restoreNative)
		if not viewing then return end
		RestoreNarrator()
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
		narratorChangedExternally = false
		overlay:SetHidden(false)
		KEYBIND_STRIP:AddKeybindButtonGroup(readerGroup)
		if settings.loreReaderAutoRead then ReadVisible(true) end
	end

	local function ScrollBy(direction)
		local previous = offset
		offset = math.max(0, math.min(maxOffset, offset + direction * scrollStep))
		scroll:SetVerticalScroll(offset)
		KEYBIND_STRIP:UpdateKeybindButtonGroup(readerGroup)
		if offset ~= previous and settings.loreReaderAutoRead then ReadVisible(true) end
	end

	ReadVisible = function(automatic)
		if type(AddPendingNarrationText) ~= "function" or type(RequestReadPendingNarrationTextToClient) ~= "function" or not NARRATION_TYPE_UI_SCREEN then
			d("ESO Maxx: Lore narration APIs are unavailable.") return
		end
		if type(body) ~= "string" or body == "" then d("ESO Maxx: No lore text is available to read.") return end
		local lineHeight, count = textLabel:GetFontHeight(), textLabel:GetNumLines()
		local _, viewportHeight = scroll:GetDimensions()
		if not lineHeight or lineHeight <= 0 or not count or count < 1 or not viewportHeight or viewportHeight <= 0 then
			d("ESO Maxx: Visible lore text could not be calculated.") return
		end
		local first = math.min(count, math.floor(offset / lineHeight) + 1)
		local last = math.min(count, math.ceil((offset + viewportHeight) / lineHeight))
		local visibleText = textLabel:GetTextForLines(first, last)
		if type(visibleText) ~= "string" or visibleText == "" then d("ESO Maxx: Visible lore text is unavailable.") return end
		if type(GetSetting_Bool) ~= "function" or type(SetSetting) ~= "function" or not SETTING_TYPE_ACCESSIBILITY or not ACCESSIBILITY_SETTING_ACCESSIBILITY_MODE or not ACCESSIBILITY_SETTING_SCREEN_NARRATION or not EVENT_INTERFACE_SETTING_CHANGED or not SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA then
			d("ESO Maxx: Screen Narration setting APIs are unavailable.") return
		end
		if not GetSetting_Bool(SETTING_TYPE_ACCESSIBILITY, ACCESSIBILITY_SETTING_ACCESSIBILITY_MODE) then
			d("ESO Maxx: Enable ESO Accessibility Mode to use lore narration.") return
		end
		if not GetSetting_Bool(SETTING_TYPE_ACCESSIBILITY, ACCESSIBILITY_SETTING_SCREEN_NARRATION) then
			if automatic and narratorChangedExternally then d("ESO Maxx: Auto read paused because Screen Narration was changed. Use Read / Replay to try again.") return end
			if not WriteNarrator("1") or not GetSetting_Bool(SETTING_TYPE_ACCESSIBILITY, ACCESSIBILITY_SETTING_SCREEN_NARRATION) then
				d("ESO Maxx: Could not enable Screen Narration. Check ESO accessibility settings.") return
			end
			ownsNarrator = true
		end
		local manager = SCREEN_NARRATION_MANAGER
		if manager and type(manager.GetQueuedNarration) == "function" and type(manager.ClearQueuedNarration) == "function" then
			local queued = manager:GetQueuedNarration(NARRATION_TYPE_UI_SCREEN)
			if queued and type(queued.GetCustomObjectName) == "function" and queued:GetCustomObjectName() == "loreReader" then
				manager:ClearQueuedNarration(NARRATION_TYPE_UI_SCREEN)
			end
		end
		AddPendingNarrationText(visibleText)
		RequestReadPendingNarrationTextToClient(NARRATION_TYPE_UI_SCREEN)
	end

	local function AttemptStop()
		if not settings.loreReaderAttemptStop then return end
		if type(ClearNarrationQueue) ~= "function" or type(ClearActiveNarration) ~= "function" or not NARRATION_TYPE_UI_SCREEN then
			d("ESO Maxx: Attempt Stop narration APIs are unavailable.") return
		end
		ClearNarrationQueue(NARRATION_TYPE_UI_SCREEN)
		ClearActiveNarration()
	end

	openGroup = { { name = "Accessible View", keybind = "UI_SHORTCUT_TERTIARY", callback = OpenView } }
	readerGroup = {
		{ name = "Scroll Up", keybind = "UI_SHORTCUT_LEFT_TRIGGER", callback = function() ScrollBy(-1) end, enabled = function() return offset > 0 end },
		{ name = "Scroll Down", keybind = "UI_SHORTCUT_RIGHT_TRIGGER", callback = function() ScrollBy(1) end, enabled = function() return offset < maxOffset end },
		{ name = "Read / Replay", keybind = "UI_SHORTCUT_PRIMARY", callback = function() ReadVisible(false) end },
		{ name = "Attempt Stop", keybind = "UI_SHORTCUT_SECONDARY", callback = AttemptStop, visible = function() return settings.loreReaderAttemptStop end },
		{ name = "Original View", keybind = "UI_SHORTCUT_TERTIARY", callback = function() CloseView(true) end },
		{ name = "Back", keybind = "UI_SHORTCUT_NEGATIVE", callback = function() SCENE_MANAGER:HideCurrentScene() end },
	}

	local function Detach(restoreNative)
		if not attached then return end
		if viewing then CloseView(restoreNative) end
		KEYBIND_STRIP:RemoveKeybindButtonGroup(openGroup)
		attached, nativeGroup = false, nil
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
			sceneShown, bookReceived, title, body = false, false, nil, nil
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
		if EVENT_INTERFACE_SETTING_CHANGED then
			EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INTERFACE_SETTING_CHANGED, function(_, system, id)
				if not changingNarrator and system == SETTING_TYPE_ACCESSIBILITY and id == ACCESSIBILITY_SETTING_SCREEN_NARRATION then
					ownsNarrator = false
					if viewing then narratorChangedExternally = true end
				end
			end)
		end
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SHOW_BOOK, function(_, newTitle, newBody)
			Detach(true)
			title, body, bookReceived, offset = newTitle, newBody, true, 0
			if sceneShown then Attach() end
		end)
		EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HIDE_BOOK, function() Detach() sceneShown, bookReceived, title, body = false, false, nil, nil end)
		return true
	end

	return function(newSettings)
		settings = newSettings
		if not Active() then Detach(true) return end
		if Initialize() then
			if viewing then
				if Render() then KEYBIND_STRIP:UpdateKeybindButtonGroup(readerGroup) else CloseView(true) end
			else Attach() end
		end
	end
end
