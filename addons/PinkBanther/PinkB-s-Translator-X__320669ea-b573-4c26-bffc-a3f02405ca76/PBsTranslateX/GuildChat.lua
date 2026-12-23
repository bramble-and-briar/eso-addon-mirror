-- In a guild advertisement "help", "teach", etc. describe what the guild
-- offers. Only take that reading when the entire list belongs to this frame.
local T = PBsTranslateX

local function list(text)
	-- Console messages frequently omit spaces or use several separators together.
	text = text:gsub(", & ", ", "):gsub(", and ", ", "):gsub(" & ", ", "):gsub(" and ", ", ")
	text = text:gsub(", also ", ", ")
	if text:find("^,") or text:find(",$") or text:find(", ,") then return end
	local parts = {}
	for item in text:gmatch("[^,]+") do parts[#parts + 1] = T.Trim(item) end
	return parts
end

local services = {
	["help farm sets"]="セット装備集め", ["help with farming sets"]="セット装備集め",
	["help farm gear"]="装備集め", ["help with gear"]="装備集め",
	["help with builds"]="ビルド作り", ["help with your build"]="ビルド作り",
	["help with clears"]="クリア", ["help with first clears"]="初クリア",
}
local lessons = {
	["teach all content"]="各コンテンツの攻略法", ["teach content"]="コンテンツの攻略法",
	["teach mechs"]="ギミック", ["teach mechanics"]="ギミック",
	["teach trial mechs"]="試練のギミック", ["teach trial mechanics"]="試練のギミック",
}
local clears = {
	["help everyone get their completes"]=true, ["help everyone get their clears"]=true,
	["help everyone clear"]=true, ["help everyone get clears"]=true,
}
local function support(text, seeking)
	local items = list(text)
	if not items then return end
	local help, teach, everyone = {}, {}, false
	local previous
	for _, item in ipairs(items) do
		-- A missing verb inherits the last activity, never a player request.
		item = item:gsub("^help me ", "help "):gsub("^help you ", "help ")
		if previous == teach and (item == "mechs" or item == "mechanics") then item = "teach " .. item end
		if previous == help and services["help with " .. item] then item = "help with " .. item end
		if services[item] then
			help[#help + 1], previous = services[item], help
		elseif lessons[item] then
			teach[#teach + 1], previous = lessons[item], teach
		elseif clears[item] then
			everyone, previous = true, nil
		else return end
	end
	local assistance = table.concat(help, "や", 1, math.min(2, #help))
	if #help > 2 then assistance = assistance .. "、" .. table.concat(help, "、", 3) end
	local out = {}
	if seeking then
		if #help > 0 then out[#out + 1] = assistance .. "を手伝って" end
		if #teach > 0 then out[#out + 1] = table.concat(teach, "や") .. "を教えて" end
		if everyone then out[#out + 1] = "みんなのクリアをサポートして" end
		if #out > 0 then return table.concat(out, "くれて、") .. "くれる" end
		return
	end
	if #help > 0 then out[#out + 1] = assistance .. "をお手伝いします" end
	if #teach > 0 then out[#out + 1] = table.concat(teach, "や") .. "を解説します" end
	if everyone then out[#out + 1] = "みんながクリアできるようサポートします" end
	if #out > 0 then return table.concat(out, "。") end
end

local guilds = T.ChatEngine.SlotMap("guildkind")
local modifiers = {
	["very active"]="活動がとても盛んな", active="活動が盛んな", casual="気軽に遊べる", chill="気軽に遊べる",
	["beginner friendly"]="初心者に優しい", ["new player friendly"]="初心者に優しい",
	["newbie friendly"]="初心者に優しい", friendly="気さくな", relaxed="のんびり遊べる",
}
local function kind(text)
	if not text then return end
	text = text:gsub("^an? ", ""):gsub("%-friendly ", " friendly "):gsub("^chill guild$", "casual guild")
	local prefix = ""
	for i = 1, 3 do
		if guilds[text] then return prefix .. guilds[text] end
		local part, rest = text:match("^(.-) (.+)$")
		if not modifiers[part] then part, rest = text:match("^(%a+ %a+) (.+)$") end
		if not modifiers[part] then return end
		prefix, text = prefix .. modifiers[part], rest
	end
end

local runs = {trials="試練", dungeons="ダンジョン", ["vet trials"]="ベテラン試練", ["normal trials"]="ノーマル試練",
	["vet dungeons"]="ベテランダンジョン", pledges="誓い"}
local times = {["twice a week"]="週に2回", ["twice weekly"]="週に2回", ["on weekends"]="週末", weekends="週末",
	nightly="毎晩", ["every night"]="毎晩", daily="毎日", ["every day"]="毎日", weekly="毎週", ["every week"]="毎週"}
local function invitation(text, question)
	local opening = text:match("^got room in (.+)$") or text:match("^any room in (.+)$")
		or text:match("^is there room in (.+)$") or text:match("^any spots in (.+)$")
	local group = kind(opening)
	if group then return group .. "に空きはありますか" end
	local run, time = text:match("^any guilds running (.-) (on .+)$")
	if not run then run, time = text:match("^any guilds running (.+) (%a+)$") end
	if runs[run] and times[time] then
		return times[time] .. "に" .. runs[run] .. "を開催しているギルドはありますか"
	end
	local what = text:match("^anyone lf (.+)$") or text:match("^anyone looking for (.+)$")
		or text:match("^are you looking for (.+)$")
	-- "Looking for ...?" is a pitch. "I'm looking for ..." is a request to join.
	local seeking = not what and not (question and text:find("^looking for "))
	what = what or text:match("^lf (.+)$") or text:match("^looking for (.+)$") or text:match("^im looking for (.+)$")
		or text:match("^im lf (.+)$") or text:match("^i am looking for (.+)$")
	if not what then return end
	local name, offers = what:match("^(.-) willing to (.+)$")
	if not name then name, offers = what:match("^(.-) that can (.+)$") end
	local guild = kind(name or what)
	if guild then
		if not offers then return guild .. (seeking and "を探しています" or "をお探しですか") end
		local details = support(offers, seeking)
		if details and seeking then return details .. guild .. "を探しています" end
		if details then return guild .. "をお探しですか？" .. details end
	end
	local base, activity, lesson = what:match("^(.-guild) that runs (.-) and helps new players learn (.+)$")
	if seeking and kind(base) and runs[activity] and lessons["teach " .. lesson] then
		return runs[activity] .. "を開催し、初心者に" .. lessons["teach " .. lesson] .. "を教えてくれる" .. kind(base) .. "を探しています"
	end
	local parent, run = what:match("^(.-guild) that runs (.+)$")
	if seeking and kind(parent) and runs[run] then return runs[run] .. "を開催する" .. kind(parent) .. "を探しています" end
	local group, event = what:match("^(.+) to run (.-) with$")
	guild = kind(group)
	if guild and runs[event] and seeking then return "一緒に" .. runs[event] .. "に行ける" .. guild .. "を探しています" end
end

local purposes = {["farm sets"]="セット装備集め", ["farm gear"]="装備集め",
	teach="攻略解説", ["teach mechs"]="ギミック解説", ["teach mechanics"]="ギミック解説"}
local function weekendGroup(item)
	item = item:gsub("^weekends? ", "weekend "):gsub(" veteran ", " vet "):gsub(" progression ", " prog ")
	return item == "weekend vet prog groups" or item == "weekend vet trial prog groups"
end
local function schedule(text)
	local plan = text:match("^the guild hosts (.+)$") or text:match("^our guild runs (.+)$")
		or text:match("^our guild hosts (.+)$") or text:match("^we host (.+)$") or text:match("^we run (.+)$")
	if not plan then return end
	local items = list(plan)
	if not items or not items[1] then return end
	local first, reason = items[1]:match("^(.-) to (.+)$")
	local event = first or items[1]
	local when = times[event:match("^trials (.+)$") or event:match("^(.+) trials$")]
	if not when then return end
	local goals, weekend = {}, false
	items[1] = reason or ""
	for i, item in ipairs(items) do
		if purposes[item] then
			goals[#goals + 1] = purposes[item]
		elseif weekendGroup(item) then
			weekend = true
		elseif i ~= 1 or reason then return end
	end
	local purpose = #goals > 0 and (table.concat(goals, "や") .. "のために") or ""
	local result = purpose .. when .. "試練を開催しています"
	if weekend then result = result .. "。週末にはベテラン試練の攻略練習会も開いています" end
	return result
end

local activities = {
	["dungeon groups"]="ダンジョン攻略", ["dungeon runs"]="ダンジョン攻略", ["vet dungeon groups"]="ベテランダンジョン攻略",
	["skyshard hunting"]="スカイシャード集め", ["skyshard hunts"]="スカイシャード集め", ["skyshard runs"]="スカイシャード集め",
	["world boss runs"]="ワールドボス討伐", ["trial groups"]="試練攻略", ["fishing groups"]="釣り",
}
local function groups(text)
	local rest = text:match("^we also have (.+)$") or text:match("^we have (.+)$")
		or text:match("^we also run (.+)$")
	if not rest then return end
	local items = list(rest)
	if not items then return end
	local more = items[#items] == "more"
	if more then table.remove(items) end
	if #items == 0 then return end
	for i, item in ipairs(items) do
		if not activities[item] then return end
		items[i] = activities[item]
	end
	return table.concat(items, "や") .. (more and "など" or "") .. (text:find("^we also") and "も" or "を") .. "行っています"
end

local traits = {
	["willing to help others"]="仲間を手伝いたい方", ["want to help others"]="仲間を手伝いたい方",
	["willing to learn"]="これから学びたい方", ["want to learn"]="これから学びたい方",
	["want to learn mechs"]="ギミックを学びたい方", ["want to learn mechanics"]="ギミックを学びたい方",
}
local function recruit(text)
	local rest = text:match("^looking for (.+)$") or text:match("^lf (.+)$") or text:match("^we are looking for (.+)$")
	if not rest then return end
	local active = rest:find("^active ")
	rest = rest:gsub("^active ", "")
	local who = rest:match("^players (.+)$") or rest:match("^members (.+)$")
	if not who then return end
	who = who:gsub("^who are ", ""):gsub("^who ", ""):gsub(" or who ", " or ")
	local a, b = who:match("^(.-) or (.+)$")
	local kinds = traits[who]
	if traits[a] and traits[b] then kinds = traits[a] .. "や" .. traits[b] end
	if kinds then
		if active then return kinds .. "など、積極的に活動できるメンバーを募集しています" end
		return kinds .. "を募集しています"
	end
end

local events = T.ChatEngine.SlotMap("guildevent")
local rules = T.ChatEngine.SlotMap("guildrule")
local contacts = T.ChatEngine.SlotMap("guildcontact")
local audiences = {
	["active players"]="積極的に活動できるメンバーを募集しています", ["active members"]="積極的に活動できるメンバーを募集しています",
	["new and experienced players"]="初心者から経験者まで募集中です",
	["new and returning players"]="新規・復帰プレイヤーを募集しています",
	["new members"]="新メンバーを募集しています", ["more members"]="メンバーを追加募集しています",
	["members"]="メンバーを募集しています", ["all roles"]="全ロール募集中です",
}

local function describe(text)
	local who = text:match("^we are (.+)$") or text:match("^were (.+)$") or text
	local intro, target = who:match("^(.-guild) looking for (.+)$")
	if not intro then intro, target = who:match("^(.-guild) recruiting (.+)$") end
	if not intro then intro, target = who:match("^(.-guild) lf (.+)$") end
	local guild = kind(intro or who)
	if guild and target and audiences[target] then
		if who ~= text then return guild .. "です。" .. audiences[target] end
		return guild .. "で" .. audiences[target]
	elseif guild and not target then return guild .. "です" end
	local request = who:match("^lfm for our (.+)$") or who:match("^lfm for (.+)$")
	if kind(request) then return kind(request) .. "でメンバー募集中" end
	local flag = who:match("^(.-guild) is recruiting$") or who:match("^(.-guild) recruiting$")
	if kind(flag) then return kind(flag) .. "でメンバー募集中です" end
	local event, time = who:match("^guild lf active players to run (.-) (.+)$")
	if runs[event] and times[time] then
		return times[time] .. "に一緒に" .. runs[event] .. "に行けるアクティブなメンバーを募集しています"
	end
	local recruiting = who:match("^recruiting (.+)$") or who:match("^looking for (.+)$")
	if audiences[recruiting] then return audiences[recruiting] end
end

local function timedEvent(item)
	for time, jp in pairs(times) do
		local event = item:match("^(.-) " .. time .. "$") or item:match("^" .. time .. " (.+)$")
		if events[event] then return event, jp end
	end
end
local function eventList(text)
	local offer = text:match("^we offer (.+)$")
	local plan = offer or text:match("^we run (.+)$") or text:match("^we host (.+)$") or text:match("^we also offer (.+)$")
	if not plan then return end
	local items = list(plan)
	if not items or not items[1] then return end
	local timed, other = {}, {}
	for _, item in ipairs(items) do
		local event, when = timedEvent(item)
		if event and not offer and runs[event] then
			timed[#timed+1] = when .. runs[event] .. "を"
		elseif event == "teaching trials" and not offer and #timed == 0 then
			timed[1] = when .. "には" .. events[event] .. "を開いています"
		elseif events[item] then other[#other+1] = events[item]
		else return end
	end
	local result = table.concat(timed, "、")
	if result:find("を$") then result = result .. "攻略しています" end
	if #other == 0 then return result end
	local join = #timed > 0 or text:find("^we also ")
	local names = table.concat(other, offer and "、" or "や")
	if offer then return names .. (join and "にも" or "に") .. "参加できます" end
	return result .. (#timed > 0 and "。" or "") .. names .. (join and "も" or "を") .. "行っています"
end

local function detail(text)
	text = text:gsub(" & ", " and "):gsub(" not required$", " optional"):gsub(" reqd$", " required")
		:gsub(" req$", " required"):gsub(" opt$", " optional"):gsub(" reqs$", " requirements")
		:gsub("^newbies? friendly$", "beginners welcome"):gsub("^new player friendly$", "beginners welcome")
		:gsub("^disc ", "discord "):gsub("^no mic needed$", "no mic required")
	local contact = text:match("^[%a/]+ me for (.+)$") or text:match("^[%a/]+ for (.+)$")
	local verb = text:match("^([%a/]+) ")
	if contact and (verb == "pm" or verb == "pst" or verb == "dm" or verb == "whisper" or verb == "/w" or verb == "msg") then
		contact = contact:gsub("^an ", ""):gsub("^more ", ""):gsub("^invite$", "inv")
		if contact == "inv" then return contacts["pst for inv"] end
		if contact == "details" or contact == "info" then return contacts["pst for info"] end
	end
	local dues = text:match("^([%d,.]+[kmg]?) weekly dues$") or text:match("^weekly dues ([%d,.]+[kmg]?)$")
	local amount = dues and T.ReadGoldAmount(dues)
	if amount then return "週会費は" .. amount .. "ゴールド" end
	if text == "returning player" then return "復帰勢です" end
	if text == "no mic" then return "マイクはありません" end
	return rules[text] or contacts[text] or describe(text)
end

local function adClause(text, question)
	local reading = invitation(text, question) or schedule(text) or groups(text) or recruit(text) or eventList(text)
	if reading then return reading end
	local offers = text:match("^we can (.+)$") or text:match("^we (.+)$")
	if offers then return support(offers) or detail(text) end
	return detail(text)
end

-- Ignore a period inside a handle or a link. Consume only complete adverts,
-- leaving unknown restrictions to the general reader with the original text.
function T.ReadGuildPost(source)
	if not source:find("[Gg][Uu][Ii][Ll][Dd]") and not source:find("^[%[<]") then return end
	local tag, rest = source:match("^(%[[^%]]+%])%s*(.*)$")
	if not tag then tag, rest = source:match("^(<[^>]+>)%s*(.*)$") end
	if not tag then tag, rest = source:match("^(|H%d+:guild:[^|]*|h[^|]*|h)%s*(.*)$") end
	local text = T.Lower(rest or source):gsub("’", ""):gsub("'", ""):gsub("%s+", " "):gsub("%s*,%s*", ", ")
		:gsub("%f[%w]any1%f[%W]", "anyone"):gsub("w/ ", "with ")
		:gsub("%f[%a]u%f[%A]", "you"):gsub(" & ", " and "):gsub("; ", ", "):gsub(" %- ", ", ")
	if text:find("[@|]") or text:find("://", 1, true) or text:find("%d%.%d") or text:find("^%s*[.?!]") then return end
	if not tag and (guilds[text] or text == "guild trader") then return end
	local out = {}
	for part, mark in text:gmatch("([^.!?]+)([.!?]*)") do
		if #out >= 16 then return end
		part = T.Trim(part)
		local ja
		if tag and #out == 0 then
			local head = part:gsub("^is ", ""):gsub("^now ", "")
			if head == "recruiting" or head == "looking for more members" or head == "recruiting new members" then
				ja = tag .. "がメンバー募集中"
			else
				local about = describe("we are " .. head)
				if not about then return end
				ja = tag .. "は" .. about
			end
		else
			ja = adClause(part, mark:find("?", 1, true))
			if not ja then
				local parts = {}
				for piece in part:gmatch("[^,]+") do
					local line = adClause(T.Trim(piece))
					if not line or #parts >= 12 then return end
					parts[#parts+1] = line
				end
				if #parts > 0 then ja = table.concat(parts, "。") end
			end
		end
		if not ja then return end
		local ending = mark:sub(1,1)
		if ja:find("お探しですか$") then ending = "?"
		elseif ending == "?" and ja:find("？",1,true) then ending = "." end
		out[#out+1] = ja .. (ending == "?" and "？" or ending == "!" and "！" or ending == "." and "。" or "")
	end
	if #out > 0 then return table.concat(out) end
end

function T.ReadGuildSentence(text)
	return invitation(text) or schedule(text) or groups(text) or recruit(text) or eventList(text) or contacts[text]
end
