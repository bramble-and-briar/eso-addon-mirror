-- The settings panel (LibHarvensAddonSettings): the search box and the buttons. The results are drawn beside it
-- (Window.lua) while it is open. The panel's rows are pooled and shared with other add-ons' panels, so every row
-- reads its value from the saved settings (getFunction).

local A, S = PBS_ITEMSEARCH, PBS_ITEMSEARCH_STRINGS

function A:InitSettings()
	local L = LibHarvensAddonSettings
	if not L then
		return
	end
	local panel = L:AddAddon(self.title)
	if not panel then
		return
	end
	self.panel = panel
	panel.author, panel.version, panel.allowDefaults = self.author, self.version, false

	CALLBACK_MANAGER:RegisterCallback("LibHarvensAddonSettings_AddonSelected", A.Guard(function(_, addonSettings)
		A.window:OnAddonSelected(addonSettings)
	end))

	local redraw = A.Guard(function()
		A.window:Update()
	end)

	panel:AddSetting({ type = L.ST_LABEL, label = S.note })

	panel:AddSetting({
		type = L.ST_EDIT,
		label = S.queryField,
		tooltip = S.queryTooltip,
		maxChars = self.MAX_QUERY_CHARS,
		getFunction = function()
			return self.sv.query
		end,
		-- The library calls this twice for one confirm (on Enter, then when the box loses focus): the second call
		-- brings the same text and changes nothing (the search is kept until the text or the records change). The
		-- text is made of whole characters (A.CleanText reads bytes, never a locale-dependent class): the library puts
		-- what getFunction returns straight back into the console's text box.
		setFunction = function(text)
			local query = A.CleanText(text)
			if query ~= self.sv.query then
				self.sv.query = query
				self.page = 1
			end
			redraw()
		end,
	})

	local function button(label, text, handler)
		panel:AddSetting({
			type = L.ST_BUTTON,
			label = label,
			buttonText = text,
			clickHandler = A.Guard(handler),
		})
	end

	button(S.nextPage, S.pageButton, function()
		if self:TurnPage(1) then
			redraw()
		end
	end)
	button(S.prevPage, S.pageButton, function()
		if self:TurnPage(-1) then
			redraw()
		end
	end)
	button(S.clearLabel, S.clearButton, function()
		self.sv.query = ""
		self.page = 1
		if panel.UpdateControls then
			panel:UpdateControls()
		end
		redraw()
	end)
	button(S.statusLabel, S.statusButton, function()
		self:PrintStatus()
	end)
end

PBS_ITEMSEARCH_MARK("Settings")
