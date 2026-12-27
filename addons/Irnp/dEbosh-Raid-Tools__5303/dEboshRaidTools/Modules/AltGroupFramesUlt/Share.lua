-- Ultimate sharing is compatible with the data format of RdK Group Tool by Sordrak (@s0rdrak).
-- Источники ульт: 1) свой протокол, 2) RdK Group Tool, 3) ничего.
local NAME = "AltGroupFramesUltShare"
-- должен быть свободен: https://wiki.esoui.com/LibGroupBroadcast_IDs
local PROTOCOL_ID = 438
local STALE, HEARTBEAT, MIN_INTERVAL = 30, 10, 2
local SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1

ALTGF_ULT = {}

local received = {} -- [@account] = { id, points, cost, time }
local protocol, lastSent = nil, { time = 0 }
local channel

local function ReadBar(category)
	return {
		id = GetSlotBoundId(SLOT, category),
		cost = GetSlotAbilityCost(SLOT, COMBAT_MECHANIC_FLAGS_ULTIMATE, category) or 0,
	}
end

-- в адаптивном режиме: основная, затем запасная; пустые и одинаковые отбрасываются
local function ReadOwn()
	local bar = ALTGF_ULT.sv.shareBar
	local first, second
	if bar == "adaptive" then
		first, second = ReadBar(HOTBAR_CATEGORY_PRIMARY), ReadBar(HOTBAR_CATEGORY_BACKUP)
		if first.id == 0 then
			first, second = second, nil
		elseif second.id == 0 or second.id == first.id then
			second = nil
		end
	else
		first = ReadBar(bar == "front" and HOTBAR_CATEGORY_PRIMARY
			or bar == "back" and HOTBAR_CATEGORY_BACKUP
			or GetActiveHotbarCategory())
	end
	return {
		id = first.id, cost = first.cost,
		id2 = second and second.id or 0, cost2 = second and second.cost or 0,
		points = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE),
	}
end

local function Send()
	if not protocol or not ALTGF_ULT.sv.share or not IsUnitGrouped("player") then return end
	local own, now = ReadOwn(), GetGameTimeSeconds()
	local age = now - lastSent.time
	if age < MIN_INTERVAL then return end
	local ready, ready2 = own.points >= own.cost, own.points >= own.cost2
	local changed = own.id ~= lastSent.id or own.cost ~= lastSent.cost
		or own.id2 ~= lastSent.id2 or own.cost2 ~= lastSent.cost2
		or math.abs(own.points - (lastSent.points or 0)) >= 5
		or ready ~= lastSent.ready or ready2 ~= lastSent.ready2
	if not changed and age < HEARTBEAT then return end
	-- не принято библиотекой: не считаем отправленным, повторим на следующем тике
	if protocol:Send({ id = own.id, points = own.points, cost = own.cost, id2 = own.id2, cost2 = own.cost2 }) == false then
		return
	end
	channel.sent = channel.sent + 1
	lastSent = own
	lastSent.time, lastSent.ready, lastSent.ready2 = now, ready, ready2
end

local function FromRdK(unitTag)
	local group = RdKGTool and RdKGTool.util and RdKGTool.util.group
	local players = group and group.GetGroupInformation()
	for i = 1, players and #players or 0 do
		local player = players[i]
		local res = player and player.unitTag == unitTag and player.resources
		if res and res.ultimateId and res.ultimateId ~= 0 then
			local icon
			local list = RdKGTool.util.ultimates and RdKGTool.util.ultimates.ultimates
			for j = 1, list and #list or 0 do
				if list[j].id == res.ultimateId then icon = list[j].icon end
			end
			return { icon = icon, percent = res.ultimatePercent or 0, source = "rdk" }
		end
	end
end

-- Приём ульт от игроков с RdK, когда у нас самих RdK не стоит.
-- Формат взят из RdK Group Tool (@s0rdrak): LibGroupBroadcast, одно число из 4 байт:
-- b0 = номер ульты RdK, b1 = процент (старший бит занят под другое), b2/b3 = магия и стамина.
local RDK_PROTOCOLS = {
	{ 102, "RdKGroupToolLegacyProtocol", false },
	{ 105, "RdKGroupToolHeartbeatProtocol", true },
}
-- номер ульты RdK -> abilityId (для иконки)
local RDK_ABILITY = {
	28341, 23634, 24785, 22138, 21752, 22223, 32958, 29012, 15957, 33398,
	25411, 25091, 86109, 85532, 83619, 83552, 83216, 83272, 83600, 83465,
	39270, 32455, 32624, 16536, 35713, 38573, 38563, 115001, 122174, 115410,
	85982, 28341, 28341, 103478, 86113, 86117, 35508, 35460, 189791, 183676,
	183709,
}
local rdkReceived = {} -- [@account] = { ult, percent, time }
local rdkProtocol, rdkChannel
local rdkSent = 0 -- время последней отправки в формате RdK

-- abilityId -> номер ульты RdK: сначала тот же морф, иначе то же умение
local function RdKId(abilityId)
	local skillType, line, index, morph = GetSpecificSkillAbilityKeysByAbilityId(abilityId)
	local sameSkill
	for ult, known in ipairs(RDK_ABILITY) do
		if known == abilityId then return ult end
		local t, l, i, m = GetSpecificSkillAbilityKeysByAbilityId(known)
		if skillType and skillType ~= 0 and t == skillType and l == line and i == index then
			if m == morph then return ult end
			sameSkill = sameSkill or ult
		end
	end
	return sameSkill
end

local function Share100(value, max)
	return max > 0 and zo_min(100, zo_floor(value / max * 100)) or 0
end

-- Отдаёт ульту выбранной панели игрокам с RdK
local function SendRdK()
	local bar = ALTGF_ULT.sv.rdkBar
	if bar == "off" or not IsUnitGrouped("player") then return end
	-- "авто": без RdK берём активную панель, с RdK не трогаем его собственный выбор
	if bar == "auto" and RdKGTool then return end
	local own = ReadBar(bar == "front" and HOTBAR_CATEGORY_PRIMARY
		or bar == "back" and HOTBAR_CATEGORY_BACKUP
		or GetActiveHotbarCategory())
	if own.id == 0 or own.cost == 0 then return end
	local ult = RdKId(own.id)
	if not ult then return end

	if RdKGTool then -- отправляет сам RdK, меняем только выбранную в нём ульту
		local ro = RdKGTool.group and RdKGTool.group.ro
		local vars = ro and ro.charVars and ro.charVars.ro
		if vars then vars.selectedUltimateId = ult end
		return
	end

	local now = GetGameTimeSeconds()
	if not rdkProtocol or now - rdkSent < MIN_INTERVAL then return end
	local percent = Share100(GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE), own.cost)
	local magicka = Share100(GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA))
	local stamina = Share100(GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA))
	local numeric = ult * 16777216 + percent * 65536 + magicka * 256 + stamina
	if rdkProtocol:Send({ numeric = numeric }) ~= false then
		rdkSent = now
		rdkChannel.sent = rdkChannel.sent + 1
	end
end

local function OnRdKData(unitTag, data)
	local ult = zo_floor(data.numeric / 16777216)
	if not RDK_ABILITY[ult] then return end -- другие сообщения RdK (урон, синергии и т.п.)
	if rdkChannel then RaidTools.Received(rdkChannel, unitTag) end
	local name = GetUnitDisplayName(unitTag)
	if name == "" then return end
	local percent = zo_floor(data.numeric / 65536) % 256 % 128
	rdkReceived[name] = { ult = ult, percent = percent, time = GetGameTimeSeconds() }
end

local function SetupRdKReceiver(LGB, handler)
	if RdKGTool then return end -- RdK сам объявит эти протоколы, берём данные из него
	for _, info in ipairs(RDK_PROTOCOLS) do
		local id, protocolName, replace = unpack(info)
		-- pcall: другой аддон мог уже объявить этот ID
		local ok, err = pcall(function()
			local rdk = handler:DeclareProtocol(id, protocolName)
			rdk:AddField(LGB.CreateNumericField("numeric"))
			rdk:OnData(OnRdKData)
			local ready = rdk:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = replace })
			if replace then -- heartbeat: им же отправляем свои данные
				rdkProtocol = ready and rdk or nil
				rdkChannel = RaidTools.Channel("RdK", rdk, ready)
			end
		end)
		if not ok then
			d("AltGroupFramesUlt: не удалось подключить приём RdK (" .. id .. "): " .. tostring(err))
		end
	end
end

local function Entry(id, cost, points)
	return {
		icon = id > 0 and GetAbilityIcon(id) or nil,
		points = points,
		percent = cost > 0 and zo_floor(points / cost * 100) or 0,
	}
end

local function Normalize(data)
	local list = { Entry(data.id, data.cost, data.points) }
	if data.id2 > 0 then list[2] = Entry(data.id2, data.cost2, data.points) end
	return list
end

-- список из одной или двух ульт; nil = нечем делиться
function ALTGF_ULT.Get(unitTag)
	if AreUnitsEqual(unitTag, "player") then
		return Normalize(ReadOwn())
	end
	local name = GetUnitDisplayName(unitTag)
	local data = received[name]
	if data and GetGameTimeSeconds() - data.time < STALE then
		return Normalize(data)
	end
	-- RdK передаёт только одну выбранную ульту
	if RdKGTool then
		local one = FromRdK(unitTag)
		return one and { one }
	end
	local rdk = rdkReceived[name]
	if rdk and GetGameTimeSeconds() - rdk.time < STALE then
		return { { icon = GetAbilityIcon(RDK_ABILITY[rdk.ult]), percent = rdk.percent } }
	end
end

function ALTGF_ULT.SetupShare()
	local LGB = LibGroupBroadcast
	if not LGB then return end
	local handler = LGB:RegisterHandler("AltGroupFramesUlt")
	handler:SetDisplayName("Alt Group Frames Ultimates")
	handler:SetDescription("Ультимейты участников группы")
	protocol = handler:DeclareProtocol(PROTOCOL_ID, "ALTGF_Ultimate")
	protocol:AddField(LGB.CreateNumericField("id", { minValue = 0, maxValue = 524287, trimValues = true }))
	protocol:AddField(LGB.CreateNumericField("points", { minValue = 0, maxValue = 500, trimValues = true }))
	protocol:AddField(LGB.CreateNumericField("cost", { minValue = 0, maxValue = 500, trimValues = true }))
	protocol:AddField(LGB.CreateNumericField("id2", { minValue = 0, maxValue = 524287, trimValues = true }))
	protocol:AddField(LGB.CreateNumericField("cost2", { minValue = 0, maxValue = 500, trimValues = true }))
	protocol:OnData(function(unitTag, data)
		RaidTools.Received(channel, unitTag)
		local name = GetUnitDisplayName(unitTag)
		if name ~= "" then
			-- новый участник: сразу отдаём ему свои данные
			if not received[name] then lastSent.id = nil end
			data.time = GetGameTimeSeconds()
			received[name] = data
		end
	end)
	local ready = protocol:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = true })
	channel = RaidTools.Channel("ульты", protocol, ready)
	SetupRdKReceiver(LGB, handler)
	EVENT_MANAGER:RegisterForUpdate(NAME, 500, Send)
	EVENT_MANAGER:RegisterForUpdate(NAME .. "RdK", 1000, SendRdK)
	-- после телепорта и изменений в группе отправляем заново, не дожидаясь пульса
	for _, event in ipairs({ EVENT_PLAYER_ACTIVATED, EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_CONNECTED_STATUS }) do
		EVENT_MANAGER:RegisterForEvent(NAME, event, function() lastSent.id = nil end)
	end
end
