-- The settings panel (LibHarvensAddonSettings): the person beside the game's furniture previews, status.
--
-- A console hides the chat window while a menu is open, so the panel shows its own log. The rows are pooled and shared
-- with other add-ons' panels, so every row reads its value back from the saved variables. UpdateControls is called
-- whenever something changed (as PBsQuickChat / PBsEquipmentChanger do on a PS5).
--
-- The panel is made at EVENT_ADD_ON_LOADED, and once more at player activation if the library was not there yet; when
-- it cannot be made the banner says why (a PS5 showed no menu for 0.9.0, cause not measured).
local A, S = PBS_FURNITURE_PREVIEW, PBS_FURNITURE_PREVIEW_STRINGS

A.panelInfo = { refreshes = 0 }

function A:RefreshPanel()
	local panel = self.panel
	if not (panel and panel.UpdateControls) then
		return
	end
	local info = self.panelInfo
	info.refreshes = info.refreshes + 1
	local ok, err = pcall(panel.UpdateControls, panel)
	if not ok then
		info.error = tostring(err)
	end
end

function A:PanelStatusLine()
	return string.format("panel: %s, refreshes %d%s", self.panel and ("made at " .. tostring(self.panelBy)) or ("none: " .. tostring(self.panelWhy)),
		self.panelInfo.refreshes, self.panelInfo.error and (", error " .. self.panelInfo.error) or "")
end

function A:InitSettings(by)
	if self.panel then
		return
	end
	local L = LibHarvensAddonSettings
	if type(L) ~= "table" or type(L.AddAddon) ~= "function" then
		-- not loaded (yet): tried again at player activation, and said in the banner
		self.panelWhy = "LibHarvensAddonSettings " .. (L == nil and "not loaded" or "without AddAddon")
		return
	end
	local panel = L:AddAddon(self.title)
	if not panel then
		self.panelWhy = "AddAddon returned nothing"
		return
	end
	self.panel, self.panelWhy, self.panelBy = panel, nil, by
	panel.author, panel.version, panel.allowDefaults = self.author, self.version, false

	local function refresh()
		self:RefreshPanel()
	end
	local function label(text)
		panel:AddSetting({ type = L.ST_LABEL, label = text })
	end
	local function section(text)
		panel:AddSetting({ type = L.ST_SECTION, label = text })
	end
	local function button(labelText, buttonText, click)
		panel:AddSetting({
			type = L.ST_BUTTON,
			label = labelText,
			buttonText = buttonText,
			clickHandler = function()
				click()
				refresh()
			end,
		})
	end
	local function toggle(key, after)
		panel:AddSetting({
			type = L.ST_CHECKBOX,
			label = S[key],
			default = self.defaults[key],
			getFunction = function()
				return self.sv[key]
			end,
			setFunction = function(value)
				self:Set(key, value)
				if after then
					zo_callLater(after, 50)
				end
			end,
		})
	end
	local function slider(key, min, max, step, format)
		panel:AddSetting({
			type = L.ST_SLIDER,
			label = S[key],
			min = min,
			max = max,
			step = step,
			format = format or "%d",
			default = self.defaults[key],
			getFunction = function()
				return self.sv[key]
			end,
			setFunction = function(value)
				self:Set(key, value)
			end,
		})
	end
	local function refreshWatch()
		self:RefreshWatch()
	end

	label(S.note)

	-- the person
	section(S.figureSection)
	toggle("figure", refreshWatch)
	toggle("inWorld", refreshWatch)
	toggle("caption", refreshWatch)
	toggle("diagnose", refreshWatch)
	slider("figureHeight", 100, 250, 1)
	slider("figureSide", -400, 400, 10)
	slider("figureGap", 0, 300, 10)
	slider("figureForward", -1000, 1000, 10)
	slider("figureOpacity", 20, 100, 5)
	toggle("ruler")
	toggle("figureDepth")
	toggle("housingScreenGuides", refreshWatch)

	section(S.otherSection)
	label(function()
		return self:LogText()
	end)
	button(S.statusLabel, S.statusButton, function()
		self:PrintStatus()
	end)
end

A.MARK("Settings")
