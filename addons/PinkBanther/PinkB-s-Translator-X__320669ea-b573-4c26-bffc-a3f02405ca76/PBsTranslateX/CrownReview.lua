-- ESO enables secure rendering in the Crown Store. Add-on SetText calls
-- can suppress the affected labels. Only read visible public controls there.
local addon = PBS_TRANSLATE_X
if not addon then return end
local T = addon.engine
local function currentScene()
	if not SCENE_MANAGER then return end
	local scene = SCENE_MANAGER.GetCurrentScene and SCENE_MANAGER:GetCurrentScene()
	if scene then return scene:GetName() end
	if SCENE_MANAGER.GetCurrentSceneName then return SCENE_MANAGER:GetCurrentSceneName() end
end

local function protected()
	if WINDOW_MANAGER and WINDOW_MANAGER.IsSecureRenderModeEnabled and WINDOW_MANAGER:IsSecureRenderModeEnabled() then
		return true
	end
	local scene = currentScene()
	return scene == "gamepad_market" or scene == "gamepad_market_bundle_contents" or scene == "market"
end

function addon.IsSecureUI()
	local ok, active = pcall(protected)
	return not ok or active
end

local function plain(text)
	if type(text) ~= "string" or #text > 4096 or not T.IsValidUTF8(text) then return end
	text = text:gsub("|[cC]%x%x%x%x%x%x", ""):gsub("|r", "")
	if text:find("[|@]") or text:find("<<", 1, true) or text:find("://", 1, true) then return end
	return T.Trim(text)
end

-- Last selection only, never stored in SavedVariables. The right panel is
-- shared with other scenes. Never collect it outside the gamepad market.
local last, nextRead, inStore = nil, 0, false
local function readPanel()
	local name = "ZO_GamepadTooltipTopLevelRightTooltip"
	local panel = _G[name] or (WINDOW_MANAGER and WINDOW_MANAGER:GetControlByName(name, ""))
	if not panel or panel:IsHidden() then return end
	local rows, remaining, bytes = {}, 96, 0
	local function visit(control, depth)
		remaining = remaining - 1
		if not control or depth > 12 or control:IsHidden() then return end
		local kind = control:GetType()
		if kind == CT_EDITBOX or kind == CT_TEXTBUFFER then return end
		if kind == CT_LABEL then
			local value = plain(control:GetText())
			if value and value:find("[A-Za-z]") and bytes + #value <= 4096 then
				rows[#rows + 1] = value
				bytes = bytes + #value
			end
			return
		end
		for i = 1, control:GetNumChildren() do
			if remaining <= 0 or #rows >= 12 then break end
			visit(control:GetChild(i), depth + 1)
		end
	end
	visit(panel, 1)
	return table.concat(rows, "\n")
end

function addon.ObserveCrown(now)
	if now < nextRead then return end
	nextRead = now + 200
	local scene = currentScene()
	if scene ~= "gamepad_market" and scene ~= "gamepad_market_bundle_contents" then return end
	local template = ZO_GAMEPAD_MARKET and ZO_GAMEPAD_MARKET.marketTemplate
	if template and ZO_GAMEPAD_MARKET_TEMPLATES and template ~= ZO_GAMEPAD_MARKET_TEMPLATES.CROWN_STORE then return end
	if not inStore then last, inStore = nil, true end
	local ok, text = pcall(readPanel)
	if ok and text then last = text elseif not ok then last = nil end
end

function addon.EndCrownVisit(clear)
	nextRead, inStore = 0, false
	if clear then last = nil end
end

function addon:ReviewCrown(argument)
	if self.IsSecureUI() then return end
	local text = argument ~= "" and argument or last
	text = plain(text)
	local printed = false
	for line in (text or ""):gmatch("[^\r\n]+") do
		local ok, ja = pcall(self.TranslateUILine, line, "crown")
		if ok and ja ~= line and not ja:find("|", 1, true) then
			self.Say(self:FormatTranslation(ja, "en2ja"))
			printed = true
		end
	end
	if not printed then self.Print(GetString(SI_PBSTRX_CROWN_EMPTY)) end
end
