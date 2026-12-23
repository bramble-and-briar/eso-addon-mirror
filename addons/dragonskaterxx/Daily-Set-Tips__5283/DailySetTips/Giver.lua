-- The same information next to the crosshair while you look at a quest giver.
local DST = DailySetTips
local panel, body, label
local current, interactName -- what you look at; what the reticle offers to use
local WIDTH, PAD = 360, 12

local function CreatePanel()
	panel = WINDOW_MANAGER:CreateTopLevelWindow("DailySetTipsPanel")
	panel:SetMouseEnabled(false)
	panel:SetClampedToScreen(true)
	panel:SetAnchor(LEFT, GuiRoot, CENTER, 220, 0)
	body = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)BG", panel, "ZO_DefaultBackdrop")
	body:SetHidden(true)
	label = WINDOW_MANAGER:CreateControl("$(parent)Text", body, CT_LABEL)
	label:SetColor(0.77, 0.76, 0.62, 1)
	label:SetWidth(WIDTH)
	label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	label:SetAnchor(TOPLEFT, panel, TOPLEFT, PAD, PAD)

	local fragment = ZO_HUDFadeSceneFragment:New(panel)
	HUD_SCENE:AddFragment(fragment)
	HUD_UI_SCENE:AddFragment(fragment)
end

local function Update()
	local name
	if DST.sv.npc and not IsUnitInCombat("player") then
		if DoesUnitExist("reticleover") then
			if not IsUnitPlayer("reticleover") then name = GetUnitName("reticleover") end
		else
			name = interactName -- job boards are objects, not units
		end
	end
	if name == current then return end
	current = name
	body:SetHidden(true)
	if not name or name == "" then return end

	local questIds = {}
	local zone = DST.RewardZone(GetZoneId(GetUnitZoneIndex("player")))
	DST.AddQuestsByGiver(DST.Plain(name), zone, questIds)
	local source, text = DST.Describe(questIds)
	if not source then return end
	local title = string.format("|cFFFFFF%s|r", zo_strformat("<<1>>", name))
	local kind = DST.QuestLabel(questIds)
	if kind and DST.Plain(kind) ~= DST.Plain(name) then title = string.format("%s  |cE8C872%s|r", title, kind) end
	text = title .. "\n\n" .. text
	label:SetFont(DST.FontFor(text, WIDTH))
	label:SetText(text)
	panel:SetDimensions(WIDTH + 2 * PAD, label:GetTextHeight() + 2 * PAD)
	body:SetHidden(false)
end

function DST.UpdateGiver()
	current = nil
	body:SetHidden(true)
	Update()
end

function DST.StartGiver()
	CreatePanel()
	EVENT_MANAGER:RegisterForEvent("DailySetTips_Giver", EVENT_RETICLE_TARGET_CHANGED, Update)
	EVENT_MANAGER:RegisterForEvent("DailySetTips_Giver", EVENT_PLAYER_COMBAT_STATE, Update)
	EVENT_MANAGER:RegisterForEvent("DailySetTips_Giver", EVENT_ITEM_SET_COLLECTION_UPDATED, DST.UpdateGiver)
	EVENT_MANAGER:RegisterForEvent("DailySetTips_Giver", EVENT_STYLE_LEARNED, DST.UpdateGiver)
	EVENT_MANAGER:RegisterForEvent("DailySetTips_Giver", EVENT_QUEST_ADDED, function(_, journalIndex)
		-- Shared quests come from a player, so only listen to someone you talk to.
		if DoesUnitExist("interact") and not IsUnitPlayer("interact") then
			DST.LearnGiver(GetJournalQuestId(journalIndex), GetUnitName("interact"))
		end
	end)
	-- Runs every frame, so it does nothing unless the name changed.
	ZO_PreHook(RETICLE, "TryHandlingInteraction", function()
		local _, name = GetGameCameraInteractableActionInfo()
		if name ~= interactName then
			interactName = name
			Update()
		end
	end)
end
