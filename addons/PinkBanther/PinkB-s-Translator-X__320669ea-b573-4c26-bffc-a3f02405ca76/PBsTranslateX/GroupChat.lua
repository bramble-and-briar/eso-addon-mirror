-- Read party chat as complete activities, roles and clauses. Unconsumed text
-- goes back to the normal translator. No guessing about missing counts or roles.
local T = PBsTranslateX
local G = {}
T.GroupChat = G

local function starts(text, prefix)
	if text:sub(1, #prefix) == prefix then return text:sub(#prefix + 1) end
end
local function ends(text, suffix)
	if text:sub(-#suffix) == suffix then return text:sub(1, -#suffix - 1) end
end
local function stripEnd(text, endings)
	for _, s in ipairs(endings) do
		local prefix = ends(text, s)
		if prefix then return prefix, s end
	end
end

-- Shared by recruitment, requests for help and time clauses in either direction.
local activities, names = {}, {}
-- A code may have a completely different meaning in ordinary conversation.
-- Only use this sense when a role, activity or invitation is expected.
for _, term in ipairs(T.ChatPatterns.slots.run) do names[term[1]] = term[2] end
local function activity(ja, en, verb, ...)
	activities[ja] = { en = en, verb = verb }
	names[en:gsub("^a ", "")] = ja
	for _, alias in ipairs({...}) do names[alias] = ja end
end
activity("ダンジョン", "a dungeon", "run", "dungeons")
activity("ノーマルダンジョン", "a normal dungeon", "run", "norm dungeon")
activity("ベテランダンジョン", "a veteran dungeon", "run", "vet dungeon", "vet dungeons")
activity("ランダムダンジョン", "a random dungeon", "run", "random")
activity("ランダムノーマルダンジョン", "a random normal dungeon", "run", "rnd", "random normal", "random norm")
activity("ランダムベテランダンジョン", "a random veteran dungeon", "run", "rvd", "random vet", "random veteran")
activity("試練", "a trial", "run", "trials")
activity("ノーマル試練", "a normal trial", "run", "normal trials")
activity("ベテラン試練", "a veteran trial", "run", "vet trial", "vet trials")
activity("クエスト", "a quest", "do", "quests")
activity("デイリー", "dailies", "do", "daily quests")
activity("デイリークエスト", "a daily quest", "do")
activity("アンドーンテッドの誓い", "pledges", "run", "pledge", "undaunted pledges")
activity("ベテランの誓い", "vet pledges", "run", "veteran pledges")
activity("ワールドボス", "a world boss", "kill", "wb", "world bosses")
activity("イベント", "the event", "do", "event")
activity("ドラゴン", "a dragon", "kill", "dragons")
activity("ドルメン", "dolmens", "run", "dolmen")
activity("シロディール", "Cyrodiil", "go to", "cyro", "cyrodiil")
activities["誓い"] = activities["アンドーンテッドの誓い"]
activities["ランダム"] = activities["ランダムダンジョン"]
activities["ランダムノーマル"] = activities["ランダムノーマルダンジョン"]
activities["ランダムベテラン"] = activities["ランダムベテランダンジョン"]
local function trial(key)
	if key:match("^[vn][a-z]+%+?[0-3]?$") then
		local entry = T.lexicon[key]
		if entry and T.Lower(entry.ja) == key and entry.ja:find("[A-Z]") then return entry.ja end
	end
end
local function activityJA(text)
	return names[text:gsub("^a ", "")] or trial(text) or T.EnglishPatterns.objects.run[text]
end
local function activityEN(text)
	if activities[text] then return activities[text] end
	local code = trial(T.Lower(text))
	if code then return { en = code, verb = "run" } end
end

local roles = {
	t = "タンク", tank = "タンク", tanks = "タンク", h = "ヒーラー", heals = "ヒーラー", heal = "ヒーラー",
	healer = "ヒーラー", healers = "ヒーラー", d = "DPS", dd = "DPS", dds = "DPS", dps = "DPS",
}
local roleNames = { ["タンク"] = "tank", ["ヒーラー"] = "healer", ["ヒラ"] = "healer", ["火力"] = "DPS", DPS = "DPS", DD = "DPS" }
local roleActions = { tank = "tank", healer = "heal", DPS = "DPS" }
local function roleEN(name, count, more)
	local role = roleNames[name]
	if not role then return end
	if not count then return (role == "DPS" and "" or "a ") .. role end
	if tonumber(count) > 1 and role ~= "DPS" then role = role .. "s" end
	return count .. (more and " more " or " ") .. role
end

-- Parse the whole list, including the second count in タンク1人とDPS2人.
local function roleListEN(value, more)
	local parts = {}
	value = value:gsub("(%d+)名", "%1人"):gsub("一人", "1人"):gsub("二人", "2人"):gsub("三人", "3人")
	value = value:gsub("が(%d+)人", "%1人"):gsub("(%d+)人の", "%1人")
	for word in (value:gsub("と", ","):gsub("・", ",") .. ","):gmatch("(.-),") do
		local name, count = word:match("^(.-)(%d+)人$")
		if not count then count, name = word:match("^(%d+)人(.+)$") end
		local role = roleEN(name or word, count, more)
		if not role or #parts == 3 then return end
		parts[#parts + 1] = role
	end
	if #parts > 0 then return table.concat(parts, " and ") end
end

local times = {
	{ "今日の夜", "tonight" }, { "今夜", "tonight" }, { "明日の夜", "tomorrow night" }, { "明日", "tomorrow" },
	{ "今日", "today" }, { "今から", "now" }, { "これから", "now" }, { "今晩", "tonight" }, { "週末", "this weekend" },
}
local recruit = { "くれる人募集しています", "くれる人募集中", "くれる人募集", "くれる方募集", "くれる人いますか",
	"くれる人いませんか", "くれる方いますか", "くれる方いませんか", "くれませんか", "もらえませんか", "もらえますか", "くれる" }
local seeking = { "人募集しています", "人募集中", "人募集", "方募集", "人いますか", "人いませんか", "方いますか", "方いませんか" }

local function partyEN(text)
	local when = ""
	text = text:gsub("いっしょに", "一緒に"):gsub("一緒に", ""):gsub("くださる", "くれる")
	text = text:gsub("を募集", "募集"):gsub("募集しています$", "募集"):gsub("募集します$", "募集")
	text = text:gsub("募集です$", "募集"):gsub("募集中です$", "募集"):gsub("募集中$", "募集")
	local soft = starts(text, "もしよかったら")
	text = soft and (starts(soft, ",") or soft) or text
	for _ = 1, 4 do
		local rest = starts(text, "誰か")
		if not rest then
			for _, time in ipairs(times) do
				rest = starts(text, time[1])
				if rest then when = " " .. time[2]; break end
			end
		end
		if not rest then break end
		text = starts(rest, ",") or rest
	end
	local wants = stripEnd(text, recruit)
	local looking = stripEnd(text, seeking)
	local help = wants and ends(wants, "手伝って")
	if help then
		local target = ends(help, "を") or help
		local kill = ends(target, "倒すの")
		target = kill and (ends(kill, "を") or kill) or target
		local task = activityEN(target)
		if task then return "Can anyone help me " .. (kill and "kill " or "with ") .. task.en .. when .. "?" end
	end
	local invitation = stripEnd(text, { "行きませんか", "行かないですか", "やりませんか", "倒しませんか", "周回しませんか" })
	if wants or looking or invitation then
		local action = invitation or stripEnd(wants or looking, {
			"行って", "行ける", "行きたい", "行く", "やって", "やりたい", "やる", "倒して", "倒す", "周回して", "周回する",
		})
		if action then
			local task = activityEN(stripEnd(action, {"に", "へ", "を"}) or action)
			if task then
				if looking and not wants and not invitation and not ends(text, "人募集") and not ends(text, "方募集") then return "Anyone up for " .. task.en .. when .. "?" end
				local lead = soft and "Would you like to " or "Anyone want to "
				return lead .. task.verb .. " " .. task.en .. " with me" .. when .. "?"
			end
		end
	end
	local list = stripEnd(text, {"募集しています", "募集中", "募集します", "募集"})
	if list then
		local taskName, needs = list:match("^(.+)の(.+)$")
		local task = taskName and activityEN(taskName)
		if not task then needs = nil end
		list = needs or list
		local more = starts(list, "あと")
		local role = roleListEN(more or list, more ~= nil)
		if role then return "Looking for " .. role .. (task and " for " .. task.en or "") .. when .. "." end
	end
	local join = stripEnd(text, {"で参加してもいいですか", "で参加できますか", "で入ってもいいですか"})
	if join and roleEN(join) then return "Can I join as " .. roleEN(join) .. when .. "?" end
	local can = stripEnd(text, {"出せます", "できます"})
	if can then
		local one, two = can:match("^(.+)か(.+)$")
		if roleNames[one] and roleNames[two] then
			return "I can " .. roleActions[roleNames[one]] .. " or " .. roleActions[roleNames[two]] .. when .. "."
		end
	end
end

local function partyJA(text)
	local ask = ends(text, " inv pls") or ends(text, " inv please")
	local base = ask or text
	local role, target = base:match("^([a-z]+) lfg (.+)$")
	if not role then role, target = base:match("^([a-z]+) lf grp (.+)$") end
	if not role then role, target = base:match("^lfg (%a+) for (.+)$") end
	if not role then role, target = base:match("^lfg as (%a+) (.+)$") end
	if role and roles[role] then
		local place = activityJA(starts(target, "for ") or target)
		if place then return roles[role] .. "で" .. place .. "のグループを探しています" .. (ask and "、招待お願いします" or "") end
	end
	local space = text:match("^room for a (%a+)$") or text:match("^got room for a (%a+)$")
	if roles[space] then return roles[space] .. "の空きはありますか" end
	local invitation = starts(text, "anyone down for ") or starts(text, "anyone wanna ") or starts(text, "anyone want to ")
	if invitation then
		local time = ""
		for _, t in ipairs(times) do
			local before = ends(invitation, " " .. t[2])
			if before then invitation, time = before, (t[2] == "tonight" and "今夜" or t[1]); break end
		end
		invitation = ends(invitation, " with me") or invitation
		local place = activityJA(starts(invitation, "run ") or starts(invitation, "do ") or invitation)
		if place then return time .. "誰か一緒に" .. place .. "に行きませんか" end
	end
	local needed = ends(text, " if needed") or ends(text, " if you need one") or ends(text, " if you still need")
	if needed then
		local can = starts(needed, "i can ") or starts(needed, "can ")
		if can then
			local first, second = can:match("^(%a+) or (%a+)$")
			if roles[first] and roles[second] then return "必要なら" .. roles[first] .. "か" .. roles[second] .. "を出せます" end
			if roles[can] then return "必要なら" .. roles[can] .. "を出せます" end
		end
	end
	local n, what = text:match("^need (%d+) more (%a+) then were good$")
	if n and roles[what] then return "あと" .. roles[what] .. "が" .. n .. "人いれば揃います" end
end

-- An h in 1h is a role only inside a role list. Don't read elapsed time
-- or one-handed equipment as a healer. Keep +0..+3 attached to trial IDs.
local flags = {
	["no rush"]="急ぎません", asap="至急お願いします", ["chill run"]="気楽に行きましょう",
	pst = "ささやいてください", pm = "個人チャットで連絡してください", kwtd = "ギミック理解者限定",
	["last boss only"] = "ラスボスのみ", ["last boss"] = "ラスボス", ["fresh run"] = "最初から",
	["link clear"] = "クリア実績をリンクしてください", ["no mic"] = "マイクなし", ["hm"] = "ハードモード",
}
local function recruitmentJA(text)
	local count, rest = text:match("^lf(%d+)m (.+)$")
	rest = rest or starts(text, "lfm ") or starts(text, "lf ") or text:match("^lf(%d+[a-z]+%d+.+)$")
	if not rest then return end
	rest = rest:gsub(", ", " "):gsub(" 4 ", " for "):gsub(" *& *", " ")
	-- In a fused role list such as 1t1h2dd, only split after a role code.
	rest = rest:gsub("([thd])(%d+)", "%1 %2")
	local notes = {}
	for _ = 1, 4 do
		local before
		for flag, ja in pairs(flags) do
			before = ends(rest, " " .. flag)
			if before then table.insert(notes, 1, ja); rest = before; break end
		end
		if not before then break end
	end
	local activity, specs = rest:match("^(.-) need (.+)$")
	if activity then
		for flag, ja in pairs(flags) do
			local before = ends(activity, " " .. flag)
			if before then activity = before; table.insert(notes, 1, ja); break end
		end
	else
		specs, activity = rest:match("^(.+) for (.+)$")
	end
	if not specs then
		for split in rest:gmatch("() ") do
			if activityJA(rest:sub(split + 1)) then
				specs, activity = rest:sub(1, split - 1), rest:sub(split + 1)
				break
			elseif activityJA(rest:sub(1, split - 1)) then
				activity, specs = rest:sub(1, split - 1), rest:sub(split + 1)
				break
			end
		end
	end
	local place = activity and activityJA(activity)
	if not place then return end
	local needs, total, roleName = {}, 0
	specs = specs:gsub(" *%+ *", " "):gsub(" and ", " "):gsub("(%d+) (%a+)", "%1%2")
	for spec in specs:gmatch("%S+") do
		local amount, word = spec:match("^(%d+)(%a+)$")
		local role = roles[word or spec]
		if not role or #needs == 3 then return end
		if not amount then
			if #needs > 0 or spec ~= specs or not count then return end
			amount = count
		end
		if #amount > 2 or tonumber(amount) == 0 then return end
		roleName = role
		total = total + tonumber(amount)
		needs[#needs + 1] = role .. amount .. "人"
	end
	if #needs == 0 or (count and tonumber(count) ~= total) then return end
	local label = place .. "で" .. table.concat(needs, "と") .. "募集"
	if count then
		if #needs == 1 then label = place .. "の" .. roleName .. "をあと" .. count .. "人募集"
		else label = place .. "であと" .. count .. "人募集、" .. table.concat(needs, "と") end
	end
	return label .. (#notes > 0 and "、" .. table.concat(notes, "、") or "")
end

local function normalize(text)
	return (T.Lower(text):gsub("’", ""):gsub("'", ""):gsub("%s+", " "):gsub("w/ ", "with "):gsub("^oom ", "out of mag ")
		:gsub("%f[%w]any1%f[%W]", "anyone"):gsub("%f[%w]anybody%f[%W]", "anyone")
		:gsub("%f[%w]u%f[%W]", "you"):gsub("%f[%w]ur%f[%W]", "your"))
end

-- Short, reusable clauses. A reason (ので), deadline (まで), or condition
-- (なら) takes a separate clause, so a request keeps its own negation.
local jaPhrases = {
	["ごめん"]="Sorry", ["ごめん落ちた"]="Sorry, I disconnected.", ["回線落ちた"]="I disconnected",
	["再招待してくれる"]="Can you reinvite me?", ["子供が起きた"]="My kid woke up", ["少し離席します"]="I'll be AFK for a bit",
	["せっかく誘ってくれたのにごめん"]="Sorry I can't make it, thanks for inviting me.", ["すみません"]="Sorry", ["ごめんなさい"]="Sorry",
	["初見です"]="First time here", ["初めてです"]="It's my first time here",
	["ギミックわかりません"]="I don't know the mechanics", ["ギミックがわかりません"]="I don't know the mechanics",
	["誰か説明してくれませんか"]="Can someone explain?", ["説明してもらえますか"]="Could you explain?",
	["ギミックを説明してもらえますか"]="Could you explain the mechanics?",
	["再招待お願いします"]="Please reinvite me", ["再招待してください"]="Please reinvite me",
	["もう一度招待してもらえますか"]="Could you invite me again?", ["もう一度招待してください"]="Please invite me again",
	["誰かグループに招待してくれませんか"]="Can someone invite me to the group?",
	["まだ空きありますか"]="Any spots left?", ["まだ空きはありますか"]="Any spots left?",
	["初心者でも大丈夫ですか"]="Is it OK if I'm new?", ["初心者でも大丈夫です"]="Beginners are welcome",
	["初心者歓迎"]="Beginners are welcome", ["初見歓迎"]="First-timers are welcome", ["初見の方歓迎"]="First-timers are welcome", ["初心者の方歓迎"]="Beginners are welcome",
	["今向かってる"]="I'm on my way", ["落ちた"]="I disconnected", ["回線が落ちた"]="I disconnected",
	["少し待ってください"]="Please wait a moment", ["少し待ってもらえますか"]="Could you wait a moment?",
	["ちょっと待って"]="Hold on a second", ["少しゆっくりお願いします"]="Please take it a bit slower",
	["ゆっくりお願いします"]="Please take it slow", ["先に行ってください"]="Please go on ahead",
	["もう一周だけ行けます"]="I can only do one more run", ["もう一周行けます"]="I can do one more run", ["キャラを変えてきます"]="I'll switch characters",
	["手伝いに行きます"]="I'll come help", ["参加します"]="I'll join", ["招待します"]="I'll invite you",
	["すぐに招待します"]="I'll invite you right away", ["教えてください"]="Let me know",
	["これが最後です"]="This is my last run", ["クエスト共有お願いします"]="Please share the quest",
	["クエストを共有してください"]="Please share the quest", ["トイレ行ってきます"]="Bio break",
	["今日はもう落ちます"]="I'm logging off now", ["今日はもう寝ます"]="I'm going to bed now",
	["気にしないで"]="No worries", ["よくあることだよ"]="It happens", ["翻訳を使っています"]="I'm using a translator",
	["久しぶり"]="Long time no see", ["元気にしてた"]="How have you been?",
	["また一緒に遊びましょう"]="Let's play together again", ["また一緒に遊ぼう"]="Let's play together again",
	["招待ありがとう"]="Thanks for the invite", ["よろしくお願いします"]="Looking forward to playing with you!",
	["待ってくれてありがとう"]="Thanks for waiting for me", ["せっかくだからもう一周しませんか"]="Since we're here, want to do one more run?",
}
local reasons = {
	["初見な"]="It's my first time here", ["初めてな"]="It's my first time here",
	["回線が落ちた"]="I disconnected", ["今向かってる"]="I'm on my way", ["今向かっています"]="I'm on my way",
	["英語が苦手な"]="My English isn't very good", ["明日は仕事な"]="I have work tomorrow",
	["クエストを読んでいる"]="I'm reading the quest", ["クエスト中な"]="I'm doing the quest",
	["キャラを変えている"]="I'm switching characters", ["今キャラを変えてる"]="I'm switching characters",
	["ロード中な"]="I'm still loading", ["まだロード中な"]="I'm still loading",
	["まだクエストが終わっていない"]="I haven't finished the quest yet",
}
local function minutes(n)
	return n .. (n == "1" and " minute" or " minutes")
end
local function reasonEN(key)
	if reasons[key] then return reasons[key] end
	local count = key:match("^あと(%d+)分で落ちないといけない$") or key:match("^あと(%d+)分でログアウトする$")
	if count then return "I have to log off in " .. minutes(count) end
	local who = key:match("^(.+)がまだロード中な$")
	if roleNames[who] then return "The " .. roleNames[who] .. " is still loading" end
end
local commands = {
	["始めないで"]="start", ["ボスを攻撃しないで"]="attack the boss", ["ボスを引かないで"]="pull the boss",
	["先に行かないで"]="go ahead without me", ["入らないで"]="go in", ["抜けないで"]="leave the group",
	["攻撃しないで"]="attack", ["スキップしないで"]="skip it", ["進まないで"]="move on",
}
local function commandEN(text)
	local needs = stripEnd(text, {"必要です", "必要"})
	if needs then
		needs = ends(needs, "が") or needs
		local remaining = starts(needs, "あと")
		local role = roleListEN(remaining or needs, false)
		if role then return (remaining and "We still need " or "We need ") .. role end
	end
	local key = ends(text, "ください") or text
	local notYet = starts(key, "まだ")
	local action = commands[notYet or key]
	if action then return "Please don't " .. action .. (notYet and " yet" or "") end
	local n = key:match("^あと(%d+)分待って$")
	if n then return "Please wait " .. n .. " more " .. (n == "1" and "minute" or "minutes") end
	local duration = key:match("^(%d+)分で戻ります$")
	if duration then return "Be back in " .. minutes(duration) end
	local role = stripEnd(key, {"に着替えてきます","に変えてきます","に切り替えます"})
	if roleNames[role] then return "I'll switch to my " .. roleNames[role] end
end
local function lowerInitial(line)
	if line:match("^I[%s']") or line:match("^[A-Z][A-Z]") then return line end
	return (line:gsub("^[A-Z]", T.Lower))
end

local function clauseEN(text, depth)
	if depth > 6 or text == "" then return end
	local phrase = jaPhrases[text] or partyEN(text) or commandEN(text) or reasonEN(text)
	if phrase then return phrase end

	local explain = stripEnd(text, {"を説明してもらえますか", "を教えてもらえますか", "を説明してくれませんか"})
	if explain then
		local topic = ({ ["ギミック"]="the mechanics", ["やり方"]="how to do this", ["ルール"]="the rules",
			["ボスのギミック"]="the boss mechanics", ["次のボスのギミック"]="the next boss mechanics" })[explain]
		if topic then return "Could you explain " .. topic .. "?" end
	end
	local condition, rest = text:match("^(.-)なら,?(.+)$")
	if rest then
		condition = starts(condition, "もし") or condition
		local still = starts(condition, "まだ")
		local role = ends(still or condition, "が必要")
		if roleNames[role] then
			local result = clauseEN(rest, depth + 1)
			if result then
				return "If you " .. (still and "still " or "") .. "need " .. roleEN(role) .. ", " .. lowerInitial(result)
			end
		end
	end
	local cause, request = text:match("^(.-)ので,?(.+)$")
	if not cause then cause, request = text:match("^(.-)から,?(.+)$") end
	if cause then
		local reason = reasonEN(cause) or jaPhrases[cause]
		if reason then
			local result = clauseEN(request, depth + 1)
			if result then
				local join = result:match("^Could ") or result:match("^Can ")
				return reason .. (join and ", " or ", so ") .. lowerInitial(result)
			end
		end
	end
	local subject, action = text:match("^(.-)の準備ができるまで,?(.+)$")
	if subject == "みんな" or subject == "全員" then
		local result = action and commandEN(action)
		if result then return result .. " until everyone is ready" end
	end
	local when, nextClause = text:match("^(.-)たら,?(.+)$")
	if when then
		local after
		if when == "準備ができ" then after = "when you're ready"
		elseif when == "戻っ" then after = "when you're back"
		else
			local before = ends(when, "が終わっ")
			local task = before and activityEN(starts(before, "今の") or before)
			if task then
				local article = starts(before, "今の") and "this " or "the "
				after = "when I'm done with " .. article .. task.en:gsub("^a ", ""):gsub("^the ", "")
			end
		end
		if after then
			local action = clauseEN(nextClause, depth + 1)
			if action then return action:gsub("[.?]$", "") .. " " .. after .. (ends(action, "?") and "?" or "") end
		end
	end
	local head, body = text:match("^(.-),(.+)$")
	if head then
		local first, second = clauseEN(head, depth + 1), clauseEN(body, depth + 1)
		if first and second then
			if first:match("[.!?]$") then return first .. " " .. second end
			return first .. ", " .. lowerInitial(second)
		end
	end
end

-- Index by the first word, including the possible starts of a variable
-- phrase. The same learned template can then fill unobserved slot pairs.
local compiled = T.ChatPatterns
local byFirst = {}
local function indexFrame(key, frame)
	local bucket = byFirst[key] or {}
	if bucket[#bucket] ~= frame then bucket[#bucket + 1] = frame end
	byFirst[key] = bucket
end
local function firstWord(s)
	return s:match("^[a-z]+") or s:sub(1, 1)
end
for _, frame in ipairs(compiled.frames) do
	local tokens = frame[1]
	if tokens[1] ~= "" then
		indexFrame(firstWord(tokens[1]), frame)
	elseif tokens[2] == "num" or tokens[2] == "price" or tokens[2] == "gold" then
		for n = 0, 9 do indexFrame(tostring(n), frame) end
	elseif tokens[2] == "who" then
		indexFrame("@", frame)
	else
		for _, choice in ipairs(compiled.slots[tokens[2]]) do indexFrame(firstWord(choice[1]), frame) end
	end
end

local units = {
	s="秒", sec="秒", secs="秒", second="秒", seconds="秒", m="分", min="分", mins="分", minute="分", minutes="分",
	h="時間", hr="時間", hrs="時間", hour="時間", hours="時間",
}
local function duration(text)
	local amount, unit = text:match("^(%d+) *(%a+)$")
	if amount and units[unit] then return amount .. units[unit] end
end
-- Typed number fields only. Do not rewrite ordinary words, place names,
-- account names or amounts in the source text. Syntax loads after this file.
function G.NumberAt(text, pos)
	local digits, finish = text:match("^([1-9]%d?%d?)()",pos)
	if digits then return finish, digits end
	local word, nextPos = text:match("^(%a+)()",pos)
	local names = T.Syntax.L.NUMWORD
	local n = names[word]
	if not n or n >= 100 or T.userLexicon[word] then return end
	if n >= 20 and n % 10 == 0 then
		local one, after = text:match("^[ %-](%a+)()",nextPos)
		if names[one] and names[one] < 10 and not T.userLexicon[one] then
			n, nextPos = n + names[one], after
		end
	end
	return nextPos, tostring(n)
end
-- Duration elision is local to a named departure or real-life obligation.
-- Do not reinterpret a bare price, rank or cooldown as minutes.
local function departureDuration(raw)
	if raw:match("^%a") then
		local after, amount = G.NumberAt(raw,1)
		if after then
			local unit = raw:sub(after)
			if unit ~= "" and not unit:match("^ %a+$") then return end
			raw = amount .. unit
		end
	end
	if raw:match("^[1-9]%d?%d?$") and tonumber(raw) <= 180 then return raw .. "分" end
	local hours, unit, mins, other = raw:match("^(%d%d?) *(%a+) *(%d%d?) *(%a+)$")
	if hours then
		if units[unit] == "時間" and units[other] == "分" and tonumber(mins) < 60 then
			return hours .. "時間" .. mins .. "分"
		end
		return
	end
	if raw:match("^[1-9]%d?%d? *%a+$") then return duration(raw) end
	if raw == "an hour" then return "1時間" end
	if raw == "half an hour" then return "30分" end
end

G.Duration = departureDuration

local function readSlot(text, pos, key)
	if key == "deadlinein" then
		local value = departureDuration(text:sub(pos))
		if value then return #text+1, value end
		return
	end
	if key == "gold" or key == "counter" then
		local raw = text:match("^[%d,]+ gold", pos) or text:match("^[%d,.]+[kmg]", pos)
		local amount = raw and T.ReadGoldAmount((raw:gsub(" gold$", "g")))
		if amount then return pos + #raw, amount .. "ゴールド" end
	elseif key == "pct" then
		local rate = text:match("^%d%d?%d?%.%d%d?", pos) or text:match("^%d%d?%d?", pos)
		local value = tonumber(rate)
		if value and value > 0 and value <= 100 then return pos + #rate, rate end
	elseif key == "num" or key == "price" then
		local count = (key == "price" and text:match("^%d+%.%d+", pos)) or text:match("^%d+", pos)
		if count and #count <= 7 then return pos + #count, count end
	elseif key == "who" then
		local handle = text:match("^@[A-Za-z0-9_.%-]+", pos)
		if handle then return pos + #handle, handle end
	else
		for _, term in ipairs(compiled.slots[key]) do
			local last = pos + #term[1] - 1
			if text:sub(pos, last) == term[1] then return last + 1, term[2] end
		end
	end
end

local function wholeSlot(key, text)
	if not text then return end
	local pos, translation = readSlot(text, 1, key)
	if pos == #text + 1 then return translation end
end

-- A comma in a template can be omitted in chat. Only relax a literal
-- word separator; never delete punctuation from a value (prices, names).
local function matchFrame(text, frame, reader)
	reader = reader or readSlot
	local tokens, pos = frame[1], 1
	local values = {}
	for i = 1, #tokens, 2 do
		local nextPos = pos + #tokens[i]
		if text:sub(pos, nextPos - 1) ~= tokens[i] then
			if not tokens[i]:find(", ",1,true) then return end
			local plain = tokens[i]:gsub(", ", " ")
			nextPos = pos + #plain
			if text:sub(pos, nextPos - 1) ~= plain then return end
		end
		pos = nextPos
		if i < #tokens then
			local value
			local key = tokens[i + 1]
			pos, value = reader(text, pos, key)
			if not pos then return end
			values[#values + 1] = value
			if frame[3] then values[key] = value end
		end
	end
	if pos == #text + 1 then
		local rendered = frame[2]:gsub("#(%d+)", function(n) return values[tonumber(n)] end)
		-- A tagged clause may be inflected or joined to a second clause.
		-- Pass the semantic fields along without parsing the Japanese output.
		if frame[3] then return rendered, values end
		return rendered
	end
end

local function availability(ja, fields)
	-- If the role is explicit in both clauses, avoid repeating it.
	local role = fields.willing and fields.willing:match("^(.+)を出せます$")
	if role and fields.wanted and fields.wanted:find(role,1,true) then
		return (ja:gsub(fields.willing, "私が担当できます", 1))
	end
	if fields.returning == "代わりの人が見つかる" and fields.standin == "代わりに入れます" then
		return (ja:gsub(fields.standin, "私が入れます", 1))
	end
	return ja
end

local function learnedJA(text, trade)
	-- Without a trading cue "I only have 5m" can refer to time.
	if not trade and (text:find("^i only have %d+m$") or text:find("^i can do %d+m$")) then return end
	local bucket = byFirst[firstWord(text)]
	if bucket then
		for _, frame in ipairs(bucket) do
			local ja, fields = matchFrame(text, frame)
			if ja and frame[3] == "availability" then return availability(ja, fields), "availability" end
			if ja and frame[3] == "obligation" then
				-- "log in" without an offer to stay may mean signing in.
				if text:find("^gotta log in ") then return end
				return ja, "obligation"
			end
			if ja then return ja end
		end
	end
end

-- Interpret "give me five" as a delay only with a complete offer. A buyer asking for five items is ambiguous.
local function delay(raw)
	if not raw then return end
	local approx = raw:match("^about (.+)$") or raw:match("^around (.+)$") or raw:match("^roughly (.+)$")
	local span = departureDuration(approx or raw)
	if span then return span .. (approx and "くらい" or "") end
end
local function backIn(text)
	local time = text:match("^ill be back in (.+)$") or text:match("^be back in (.+)$")
		or text:match("^i should be back in (.+)$") or text:match("^ill be back (.+) later$")
	local span = delay(time)
	if span then return span .. (text:find("^i should ") and "で戻れると思います" or "で戻ります") end
end
local function limitedOffer(text)
	local offer, need = text:match("^(.-) if (.+)$")
	local condition = wholeSlot("wanted",need)
	if need and not condition then return end
	local role, time = (offer or text):match("^(.-) for (.+)$")
	if not role then return end
	local standin = wholeSlot("standin",role)
	local reserve = T.cyrodiilPriority and T.CyroChat.SaveSpot(role)
	if not standin and not reserve then return end
	local more = time:match("^another (.+)$")
	local span = delay(more or time)
	if not span then return end
	if reserve then
		if not need and not more then return span .. (ends(span,"くらい") and "、" or "間、") .. reserve end
		return
	end
	local link = condition and (ends(span,"くらい") and "" or "ほど") or "なら"
	return (condition and condition .. "なら" or "") .. (more and "あと" or "") .. span .. link .. standin
end
local function schedule(text)
	if text:find(" for ",1,true) then
		local offer = limitedOffer(text)
		if offer then return offer end
	end
	local brb = text:match("^brb in (.+)$")
	if brb then
		local time = delay(brb)
		if time then return time .. "で戻ります" end
		return
	end
	if not text:find(" then ",1,true) and not text:find("back in ",1,true)
		and not text:find("^give me ") and not text:find("^gimme ") then return end
	local first, nextAction = text:match("^(.-),? then (.+)$")
	if not first then first, nextAction = text:match("^(.-), (.+)$") end
	if not first then first, nextAction = text:match("^(.-) (ill be back)$") end
	if not first then return backIn(text) end
	first = first:gsub(" and$", "")
	local wait = first:match("^give me (.+)$") or first:match("^gimme (.+)$") or first:match("^give us (.+)$")
	local span = delay(wait)
	if span then
		if nextAction == "ill be back" or nextAction == "ill be right back" then
			return span .. "待ってください。戻ってきます"
		end
		local offer, untilWhen = nextAction:match("^(.-) until (.+)$")
		local role = wholeSlot("standin",offer or nextAction)
		local limit = wholeSlot("returning",untilWhen)
		if role and (not untilWhen or limit) then
			return span .. "待ってください。その後は" .. (limit and limit .. "まで" or "") .. role
		end
	end
	local back = backIn(nextAction)
	if back then
		local duty, kind = learnedJA(first)
		if kind == "obligation" then return duty .. "。" .. back end
	end
end

-- A different auxiliary or a separable "pick ... up" can hide a known
-- commitment. Only accept the rewrite when a complete timed frame matches.
local function commitment(text)
	if not text:find(" in ",1,true) then return end
	local offer, duty = text:match("^(.-),? but (.+)$")
	duty = duty or text
	local action = duty:match("^ive got to (.+)$") or duty:match("^i gotta (.+)$") or duty:match("^gotta (.+)$")
		or duty:match("^i need to (.+)$") or duty:match("^need to (.+)$")
		or duty:match("^i have to (.+)$") or duty:match("^have to (.+)$")
	if not action then return end
	action = action:gsub("^go pick ", "pick "):gsub("^pick ([a-z ]-) up ", "pick up %1 ")
	local key = "i have to " .. action
	if offer then
		offer = offer:gsub("%f[%a]i would ", "id "):gsub("%f[%a]id like to ", "id "):gsub("%f[%a]id love to ", "id ")
		key = offer .. ", but " .. key
	end
	if key ~= text then return key end
end

-- Accept the short units and missing commas used in chat only when
-- the entire rewritten condition still matches a known English pattern.
local function conditionalVariant(text)
	if not (text:find(" but ",1,true) or text:find(" if ",1,true) or text:find("^if ") or text:find(" in ",1,true)) then return end
	local key = text:gsub("(%d) *mins?%f[%A]", "%1 minutes"):gsub("([^,]) but ", "%1, but ")
	if key:find("^if ") then
		local boundary = readSlot(key, 4, "wanted")
		if boundary and key:sub(boundary,boundary) == " " then
			key = key:sub(1,boundary-1) .. "," .. key:sub(boundary)
		end
		key = key:gsub("^(if [^,]-) (can i )", "%1, %2"):gsub("^(if [^,]-) (can you )", "%1, %2")
			:gsub("^(if [^,]-) (i can )", "%1, %2"):gsub("^(if [^,]-) (we can )", "%1, %2")
	end
	local offer = key:match("^(.-),? is that ok$") or key:match("^(.-),? is that okay$")
	local candidate = offer or key
	if candidate:find(" in ",1,true) then
		local pos = readSlot(candidate,1,"limited")
		if pos and candidate:sub(pos,pos) == " " and readSlot(candidate,pos+1,"timedexit") then
			candidate = candidate:sub(1,pos-1) .. "," .. candidate:sub(pos)
		end
	end
	local ja, kind
	if candidate ~= text then ja, kind = learnedJA(candidate) end
	if not ja then
		local variant = commitment(candidate)
		if not variant then return end
		ja, kind = learnedJA(variant)
		if kind ~= "availability" and kind ~= "obligation" then return end
	end
	if not offer then return ja, kind end
	if kind == "availability" then return ja .. "。それでもいいですか" end
end

-- The teacher examples also provide reusable fragments for composite chat.
-- Only types that can stand as a complete clause are eligible here.
local fragments = {}
for _, key in ipairs({"request", "followup", "shorthand", "shortask", "past", "reasonfull", "advice", "encourage"}) do
	for _, term in ipairs(compiled.slots[key]) do fragments[term[1]] = term[2] end
end

local realLife = {}
for _, term in ipairs(compiled.slots.reallife) do realLife[term[1]] = term[2] end

local breaks = { bio="トイレ休憩", food="食事", dinner="夕食", lunch="昼食", work="仕事", phone="電話", call="電話", coffee="コーヒー休憩" }
local function statusJA(text)
	local action, time, reason = text:match("^(%a+) (%d+ *%a+) (%a+)$")
	if not action then action, reason, time = text:match("^(%a+) (%a+) (%d+ *%a+)$") end
	if not action then action, time = text:match("^(%a+) (%d+ *%a+)$") end
	local span = time and duration(time)
	if span and (not reason or breaks[reason]) then
		if action == "brb" then return (reason and breaks[reason] .. "、" or "") .. span .. "で戻ります" end
		if action == "afk" then return (reason and breaks[reason] .. "で" or "") .. span .. (reason and "離席します" or "ほど離席します") end
		if action == "omw" and not reason then return "あと" .. span .. "で着きます" end
	end
	local delay = text:match("^try again in (.+)$")
	if delay and duration(delay) then return duration(delay) .. "後にもう一度挑戦しましょう" end
	local left = text:match("^i have to log off in (.+)$")
	if left and duration(left) then return duration(left) .. "後にログアウトしないといけません" end
	local role = text:match("^swapping to (%a+)$") or text:match("^switching to (%a+)$")
	if roles[role] then return roles[role] .. "に切り替えます" end
	local load = text:match("^the (%a+) is still loading$") or text:match("^(%a+) still loading$")
	if roles[load] then return roles[load] .. "はまだロード中です" end
	local town = text:match("^lf port to (.-) pls$")
	if town then
		local entry = T.As(T.lexicon[town], "n")
		if entry then return entry.ja .. "への移動を手伝ってください" end
	end
	local spare = text:match("^anyone got a spare (.+)$")
	if spare then
		local item = T.As(T.lexicon[spare], "n")
		if item then return "誰か余っている" .. item.ja .. "を持っていませんか" end
	end
end

local enPhrases = {
	["id love to tag along"]="ぜひ一緒に行きたいです", ["id love to come"]="ぜひ参加したいです",
	["i didnt get any loot"]="戦利品はもらえませんでした", ["i got no loot"]="戦利品はもらえませんでした",
	["well explain the mechanics before we pull"]="戦闘前にギミックを説明します",
	["i dont think i can make it tonight"]="今夜は参加できそうにありません",
	["i dont think i can make it today"]="今日は参加できそうにありません",
	["go ahead without me"]="私抜きで先に進んでください", ["ill catch up"]="あとで追いつきます",
	["i still need it for my collection"]="コレクション用にまだ必要です",
	["thanks for the heads up"]="先に教えてくれてありがとう", ["ill keep that in mind"]="覚えておきます",
	["can we do this another time"]="また今度でもいいですか", ["ill wait"]="待ってるよ",
	["my bad"]="ごめん", ["i thought everyone was ready"]="みんな準備ができたと思っていました",
	["you made my day"]="おかげで今日はいい日になりました", ["that made my day"]="それを聞いてうれしくなりました",
	["you just made my day"]="おかげで今日はいい日になりました", ["youre a lifesaver"]="本当に助かりました",
	["thanks for sticking around"]="残ってくれてありがとう", ["thanks for bearing with me"]="付き合ってくれてありがとう",
	["gotta head out"]="もう出かけないといけません", ["i gotta head out"]="もう出かけないといけません",
	["i owe you one"]="この借りは今度返します", ["let me know if you ever need help"]="手伝いが必要になったらいつでも教えてください",
	["i lost track of time"]="時間を忘れていました", ["lets call it a night"]="今夜はここまでにしましょう",
	["ill sit this one out"]="今回は見送ります", ["ill tag along"]="私もついていきます",
	["that was close"]="危ないところでした", ["i can fill"]="空いているロールで入れます",
	["can we take a rain check"]="また今度でもいいですか", ["can i take a rain check"]="また今度にさせてもらえますか",
	["sry guys"]="みんなごめん", ["pls explain mechs"]="ギミックの説明をお願いします",
	["pls wait for us before you pull"]="戦闘を始める前に私たちを待ってください", ["focus the adds"]="雑魚に攻撃を集中してください", ["first time here"]="ここは初めてです",
	["can someone explain the mechs"]="誰かギミックを説明してもらえますか", ["can someone explain the mechanics"]="誰かギミックを説明してもらえますか", ["im new here"]="ここは初めてです",
	["idk mechs"]="ギミックが分かりません", ["i dont know mechanics"]="ギミックが分かりません",
	["rdy when you r"]="そっちがよければいつでも行けます", ["no rush"]="急がなくていいよ",
	["take your time"]="ゆっくりでいいよ", ["mb didnt see the aoe"]="ごめん、範囲攻撃が見えていませんでした",
	["anyone still need the quest"]="まだクエストが必要な人はいますか",
	["i got kicked out of the game"]="ゲームから落とされました", ["im still loading"]="まだロード中です",
	["im stuck on the loading screen"]="ロード画面で止まっています", ["im doing the quest"]="クエスト中です",
	["lets take a break"]="休憩しましょう", ["lets try again"]="もう一度挑戦しましょう",
	["i have to switch characters first"]="先にキャラを切り替えないといけません",
	["ill have to switch characters first"]="先にキャラを切り替えないといけません",
	["ill send you an invite"]="招待を送ります", ["ill invite you"]="招待します", ["ill invite you again"]="再招待します",
	["i wish i could join you"]="一緒に行きたいです", ["id love to join"]="ぜひ参加したいです",
	["i have to work tomorrow"]="明日は仕事です", ["hows everyone doing tonight"]="今夜はみんな調子どう",
	["thanks for waiting for me"]="待ってくれてありがとう", ["thanks for waiting"]="待ってくれてありがとう",
	["sorry to keep you waiting"]="お待たせしてすみません", ["someones at the door"]="誰か来たようです",
	["ill be right back"]="すぐ戻ります", ["my game crashed"]="ゲームが落ちました",
	["sorry for the wait"]="待たせてごめんなさい", ["really appreciate it"]="本当に助かります",
	["dont worry"]="心配しないでください", ["well explain the mechanics as we go"]="進みながらギミックを説明します",
}
local prefix = {
	{"no worries ", "気にしないで、"}, {"take your time ", "ゆっくりでいいよ。"}, {"no rush ", "急がなくていいよ、"}, {"sorry guys ", "みんなごめん、"}, {"im omw ", "今向かっています、"}, {"sry guys ", "みんなごめん、"}, {"sry ", "ごめん、"}, {"sec ", "ちょっと待って、"}, {"omw ", "今向かっています、"},
	{"first time here so ", "ここは初めてで、"}, {"first time here ", "ここは初めてで、"},
	{"im new here and ", "ここは初めてで、"}, {"im new here ", "ここは初めてで、"},
}
local negativeActions = {
	pull="戦闘を始め", ["pull the boss"]="ボス戦を始め", start="始め", leave="抜け", rez="蘇生し",
	["attack the boss"]="ボスを攻撃し", ["go in"]="中に入ら", ["run ahead"]="先に行か",
}
for _, term in ipairs(compiled.slots.action) do negativeActions[term[1]] = term[2] end
local function untilJA(howLong)
	local subject = howLong:match("^the (%a+) is back$") or howLong:match("^the (%a+) gets back$")
	if roles[subject] then return roles[subject] .. "が戻る" end
	return wholeSlot("until", howLong) or ({["everyone is ready"]="全員の準備ができる", ["we are ready"]="こちらの準備ができる",
		["im ready"]="私の準備ができる", ["i get back"]="私が戻る"})[howLong]
end
-- Keep item, quantity, unit price and payment separate. k cannot mean
-- "okay" directly after a price. Reject a partially parsed order.
local function priceJA(text)
	local op, n, item, price, unit, mode = text:match("^(wt[bs]) (%d+) (.-) (%d+%.?%d*)([kmg]) ea (%a+)$")
	if not op or (mode ~= "pst" and mode ~= "cod") or #n > 6 or price:sub(-1) == "." then return end
	local name = T.EnglishPatterns.objects.material[item]
	if not name then return end
	local how = mode == "cod" and "代金引換で" or ""
	local tail = mode == "pst" and "。ささやいてください" or ""
	return name .. "を" .. n .. "個、1個" .. price .. (unit == "g" and "ゴールド" or unit)
		.. "で" .. how .. (op == "wtb" and "買います" or "売ります") .. tail
end

-- Interpret "got" separately. The player already has these roles, and
-- they must never be added to the requested headcount.
local function recruited(specs)
	specs = specs:gsub("([thd])(%d+)", "%1 %2"):gsub(" and ", " "):gsub("(%d+) (%a+)", "%1%2")
	local terms = {}
	for code in specs:gmatch("%S+") do
		local n, key = code:match("^(%d+)(%a+)$")
		local role = roles[key or code]
		if not role or #terms >= 3 or (n and (#n > 2 or tonumber(n) == 0)) then return end
		terms[#terms + 1] = role .. (n and n .. "人" or "")
	end
	if #terms > 0 then return table.concat(terms, "と") end
end
local function shortRoster(text)
	local line, have = text:match("^(.-) got (.+)$")
	if have then
		local needs, run = line:match("^need (.-) for (.+)$")
		if not run then needs, run = line:match("^lf(%d+%a+) (.+)$") end
		local place = run and activityJA(run)
		local required, filled = needs and recruited(needs), recruited(have)
		if place and required and filled then
			return place .. "で" .. required .. "募集。" .. filled .. "はいます"
		end
	end
	local count, group = text:match("^lf(%d+)m (.+)$")
	group = group or starts(text, "lfm ")
	if group then
		local list, current, size, note = group:match("^(.+) (%d+)/(%d+)(.*)$")
		if list and #size <= 2 and tonumber(current) < tonumber(size) and
			(not count or tonumber(current) + tonumber(count) <= tonumber(size)) then
			local src = (count and "lf" .. count .. "m " or "lfm ") .. list .. note
			local ja = recruitmentJA(src)
			if ja then return size .. "人中" .. current .. "人、" .. ja end
		end
	end
end


local function shorthandJA(text)
	local delay, requested = text:match("^(brb .-) dont (.-) yet$")
	if delay and negativeActions[requested] then
		local back = statusJA(delay)
		if back then return back:gsub("戻ります$", "戻るので、まだ") .. negativeActions[requested] .. "ないでください" end
	end
	local travel, reason = text:match("^(lf port to .- pls) (.+)$")
	if travel and fragments[reason] then
		local ask = statusJA(travel)
		if ask then return ask .. "。" .. fragments[reason] end
	end
	local phase, ask = text:match("^dc (mid %a+) (.+)$")
	if phase and wholeSlot("phase", phase) and fragments[ask] then
		return wholeSlot("phase", phase) .. "に回線が落ちました。" .. fragments[ask]
	end
	local who, time, command = text:match("^(%a+) dc brb (%d+ *%a+) dont (.+)$")
	if roles[who] and duration(time) and negativeActions[command] then
		return roles[who] .. "が回線落ち。" .. duration(time) .. "で戻るので、" .. negativeActions[command] .. "ないでください"
	end
	local n, spec, note = text:match("^need (%d+) *(%a+) (.+)$")
	if roles[spec] and #n <= 2 and tonumber(n) > 0 then
		local last = starts(note, "last boss only ")
		local suffix = flags[last or note]
		if suffix and (last or note == "no rush" or note == "asap") then
			return (last and "ラスボスのみ、" or "") .. roles[spec] .. n .. "人募集、" .. suffix
		end
	end
	local run, current, size, open, role = text:match("^lfm (.-) (%d+)/(%d+) need (%d+) *(%a+)$")
	if run and roles[role] and activityJA(run) and #size <= 2 and tonumber(open) > 0
		and tonumber(current) + tonumber(open) <= tonumber(size) then
		return activityJA(run) .. "、" .. size .. "人中" .. current .. "人。" .. roles[role] .. open .. "人募集"
	end
end

local catchUp = {
	["catch you all"]="またみんなと会いましょう", ["catch you guys"]="またみんなと会いましょう",
	["catch you"]="また会いましょう", ["see you"]="また会いましょう", ["cya"]="またね",
}
local function farewellJA(text)
	local early = ends(text, " if i get home in time")
	local phrase, day = (early or text):match("^(.-) (%a+)$")
	local when = ({tomorrow="明日", later="あとで", tonight="今夜"})[day]
	if when and catchUp[phrase] and (early or starts(phrase, "catch ")) then
		return (early and "間に合うように帰れたら、" or "") .. when .. catchUp[phrase]
	end
end

local function conditionJA(text)
	local hurry = ends(text, " if youre in a hurry")
	if hurry then return "急いでいるなら、", hurry end
	local another, nextStep = text:match("^if you find another (%a+),? (.+)$")
	if roles[another] then return "別の" .. roles[another] .. "が見つかったら、", nextStep end
	local wipe = starts(text, "if we wipe again ") or starts(text, "if we wipe again, ")
	if wipe then return "また全滅したら、", wipe end
	local who, action = text:match("^if youre still short a (%a+),? (.+)$")
	if not who then action, who = text:match("^(.-) if youre still short a (%a+)$") end
	if who and roles[who] then return "まだ" .. roles[who] .. "が足りなければ、", action end
	local member, state, rest = text:match("^if the (%a+) is (.-), (.+)$")
	local event = ({["still loading"]="まだロード中なら", ["still in combat"]="まだ戦闘中なら",
		["down"]="倒れていたら", ["back"]="戻ってきたら", ["not ready"]="まだ準備できていなければ",
		["afk"]="離席中なら", ["ready"]="準備できたら"})[state]
	if event and roles[member] then return roles[member] .. "が" .. event .. "、", rest end
end

local function quickJA(text, nested)
	local eta, request = text:match("^omw (%d+ *%a+) (.+)$")
	if eta and duration(eta) then
		local when = "あと" .. duration(eta) .. "で着くので、"
		local action = negativeActions[request:match("^dont (.-) yet$")]
		if action then return when .. "まだ" .. action .. "ないでください" end
		if request == "pls wait" or request == "wait pls" then return when .. "待ってください" end
	end
	local left = starts(text, "dc ") or starts(text, "dced ") or starts(text, "disconnected ")
	if left then
		local away = starts(left, "brb ") and statusJA(left)
		if away then return "回線が落ちました、" .. away end
		if left == "inv pls" or left == "reinv pls" or left == "reinvite pls" then return "回線が落ちました、再招待お願いします" end
		if left == "can you reinv" or left == "can you reinvite me" then return "回線が落ちたので再招待してもらえますか" end
	end
	local instruction = starts(text, "pls ") or starts(text, "please ") or text
	local command = instruction:match("^dont (.-) yet$")
	if command then
		local action = negativeActions[command]
		if action then return "まだ" .. action .. "ないでください" end
	end
	local wait = instruction:match("^wait for the (%a+) to get back before you start the next fight$")
	if roles[wait] then return roles[wait] .. "が戻ってから次の戦闘を始めてください" end
	local act, howLong = instruction:match("^dont (.-) until (.+)$")
	if not act then
		howLong, act = text:match("^until (.-),? dont (.+)$")
		if howLong then
			howLong = ends(howLong, " please") or ends(howLong, " pls") or howLong
			howLong = ends(howLong, ",") or howLong
		end
	end
	if act and negativeActions[act] then
		local condition = untilJA(howLong)
		if condition then return condition .. "まで" .. negativeActions[act] .. "ないでください" end
	end
	if not command then
		local stop = instruction:match("^dont (.+)$")
		if negativeActions[stop] and (nested or text ~= instruction) then return negativeActions[stop] .. "ないでください" end
	end
end

-- A full reason or reply can also be a sentence of its own. Keep partial
-- predicates ("loading back in", "skip", etc.) inside their learned frame.
local replies = {}
for _, key in ipairs({"catchup", "checkin", "recap", "later", "brief", "nextstep", "interruption", "roleoffer"}) do
	for _, term in ipairs(compiled.slots[key]) do replies[term[1]] = term[2] end
end
local function conversation(text)
	local canonical = text:gsub("^pls ", "please "):gsub("^ty ", "thanks "):gsub("^mb, ", "my bad, ")
		:gsub("^do you still need ", "still need "):gsub("^can any1 ", "can someone "):gsub("^can anyone ", "can someone ")
		:gsub("^im still learning the mechs$", "im still learning the mechanics")
		:gsub("^anyone need q$", "anyone need the quest"):gsub("^anyone need quest$", "anyone need the quest")
		:gsub("^sry dc ", "sry dc, "):gsub("^sry dcd ", "sry dc, ")
	if replies[canonical] then return replies[canonical] end
	if canonical ~= text then
		local known = learnedJA(canonical)
		if known then return known end
	end
	local task, cause = canonical:match("^please dont (.-), (.+) is doing the quest$")
	if cause == "my friend" or cause == "the tank" or cause == "the healer" then
		local pause = wholeSlot("pause", task)
		local actor = cause == "my friend" and "フレンド" or roles[cause:sub(5)]
		if actor and pause then return actor .. "がクエストを進めているので、" .. pause .. "ないでください" end
	end
	local role, when = canonical:match("^let me know if you need (.-) (%a+)$")
	local who = wholeSlot("backup", role)
	local time = ({tonight="今夜", later="あとで", tomorrow="明日", today="今日"})[when]
	if who and time then return time .. who .. "が必要なら教えてください" end
end

-- Reuse the same advice and offers when the condition is written first.
local numbers = {one="1", two="2", three="3", four="4", five="5", six="6"}
local function plansJA(text, nested)
	local role = text:match("^we already have a (%a+)$")
	if roles[role] then return roles[role] .. "はもういます" end
	local intention = wholeSlot("intent", starts(text, "i was going to "))
	if intention then return intention .. "つもりでした" end
	local avoid = wholeSlot("avoid", starts(text, "id rather not "))
	if avoid then return avoid end
	local offer = nested and starts(text, "i can ")
	if offer then
		local what = wholeSlot("offer", offer)
		if what then return what end
	end
	local mins, cond = text:match("^we can try again in (.-) if (.+)$")
	if mins and duration(mins) and (cond == "everyone is still around" or cond == "everyone is still here") then
		return "まだみんながいれば" .. duration(mins) .. "後に再挑戦できます"
	end
	local need, tail = text:match("^if you still need a (%a+),? (.+)$")
	if roles[need] then
		local after = tail:match("^i can switch after this (.+)$")
		local where = after and activityJA(after)
		if where then return "まだ" .. roles[need] .. "が必要なら、この" .. where .. "が終わったら代われます" end
	end
	local when = text:match("^let me know when (.+)$")
	local events = { ["youre ready"]="準備ができたら", ["youre back"]="戻ったら", ["you get back"]="戻ったら",
		["youre done"]="終わったら", ["youre online"]="ログインしたら" }
	if events[when] then return events[when] .. "教えてください" end
	local n, actor, place = text:match("^we only need (%w+) more (%a+) for (.+)$")
	if roles[actor] and activityJA(place) and (tonumber(n) or numbers[n]) then
		return activityJA(place) .. "に" .. roles[actor] .. "があと" .. (numbers[n] or n) .. "人必要です"
	end
	local favor = wholeSlot("kindness", starts(text, "thanks for "))
	if favor then return favor .. "ありがとう" end
	local task = text:match("^im happy to help with the (.+)$") or text:match("^i can help with the (.+)$")
	if task and activityJA(task) then
		return activityJA(task) .. (text:find("^im happy") and "は喜んで手伝います" or "を手伝えます")
	end
	local remaining = text:match("^i only have about (.-) before i have to log off$")
	if remaining and duration(remaining) then return "ログアウトまであと" .. duration(remaining) .. "くらいしかありません" end
	local object = text:match("^i already have the (.+)$")
	if object then
		local item = T.As(T.lexicon[object], "n")
		local name = (item and item.ja) or ({ helm="兜", helmet="兜", ring="指輪", necklace="ネックレス" })[object]
		if name then return name .. "はもう持っています" end
	end
	local explain = text:match("^can someone explain (.+)$")
	if explain then
		explain = starts(explain, "them ") or starts(explain, "the mechanics ") or explain
		if explain == "before we pull" or explain == "before we start" then
			return (explain == "before we pull" and "戦闘前に" or "始める前に") .. "誰か説明してもらえますか"
		end
	end
	local function whereToGet(key)
		local quest = key:match("^where i can pick up the (.+) for this event$")
		if quest and activityJA(quest) then return "このイベントの" .. activityJA(quest) .. "をどこで受けられるか誰か知っていますか" end
	end
	local ask = starts(text, "does anyone know ") or starts(text, "anyone know ")
	if ask then return whereToGet(ask) end
end

local conditions = {
	{ "if we wipe again", "また全滅したら" }, { "if anyone needs it", "必要な人は" },
	{ "if you need it", "必要なら" }, { "as soon as everyone is ready", "全員の準備ができ次第" },
	{ "before you go through the door", "扉を通る前に" }, { "if you havent done this before", "初めてでも" },
}
local coordinated = {
	["we can start"]="始められます", ["just whisper me"]="ささやいてください", ["whisper me"]="ささやいてください",
	["please wait for me"]="待ってください", ["wait for me"]="待ってください",
}
local function conditionalJA(text)
	for _, pair in ipairs(conditions) do
		local other = starts(text, pair[1] .. " ") or starts(text, pair[1] .. ", ") or ends(text, " " .. pair[1])
		local action = other and (coordinated[other] or enPhrases[other])
		if action then return pair[2] .. action end
	end
end

-- Explicit conjunctions and omitted punctuation use the same bounded reader.
-- Try a boundary only if both sides have complete readings; never take a
-- partial translation as an excuse to discard a qualifier, a player or a link.
local connectors = {
	{", then ", "、それから"}, {", so ", "ので、"}, {", but ", "が、"}, {", and ", "、"},
	{", ", "、"}, {" then ", "、それから"}, {" but ", "が、"}, {" so ", "ので、"},
	{" and now ", "、今"}, {" and ", "、"}, {" can someone ", "、", "can someone "},
	{" dont ", "、", "dont "}, {" pls ", "、", "pls "},
}
local function joinJA(left, join, right)
	if join == "、" and ends(left, "いけません") then return left .. "。" .. right end
	if join == "、" and ends(left, "ください") and (ends(right, "ください") or ends(right, "します")) then return left .. "。" .. right end
	if join == "、今" and ends(left, "落ちました") then return ends(left, "落ちました") .. "落ちて、今" .. right end
	if join == "、それから" and ends(left, "ください") then return left .. "。それから" .. right end
	if join == "、" and ends(left, "ましょう") and ends(right, "ましょう") then
		local action = ends(left, "しましょう")
		if action then return action .. "して、" .. right end
	end
	if join == "、" and ends(left, "ません") and ends(right, "もらえますか") then
		return ends(left, "ません") .. "ないので、" .. right
	end
	if join == "、それから" and ends(left, "です") then return left .. "。" .. right end
	if join == "、今" and ends(left, "されました") then return ends(left, "されました") .. "されて、今" .. right end
	if join == "ので、" or join == "、今" or join == "、" then
		if ends(left, "ていました") and join == "ので、" then left = ends(left, "ていました") .. "ていた"
		elseif ends(left, "います") and join == "ので、" then left = ends(left, "います") .. "いる"
		elseif ends(left, "です") and join == "ので、" then left = ends(left, "です") .. "な"
		elseif ends(left, "ています") then left = ends(left, "ています") .. "ている"
		elseif ends(left, "しました") then left = ends(left, "しました") .. "して" end
	end
	return left .. join .. right
end
-- Match the condition independently of the conclusion. A condition must use
-- every word, including negation and the direction of a payment. The caller
-- reads the consequence against the same bounded clause budget.
local terms = T.ChatEngine.SlotMap("term")
local replies = T.ChatEngine.SlotMap("dealreply")
-- Without a price or a condition a short reply can also refer to loot or
-- an invitation. Leave ambiguous lines with the existing conversation reader.
local standalone = T.ChatEngine.SlotMap("reassure")
standalone["no worries"] = nil
for key, ja in pairs(replies) do
	if key ~= "deal" and key ~= "ill take it" and key ~= "ill take them" and key ~= "ill take both"
		and key ~= "ill take them all" and key ~= "ill take them both" then standalone[key] = ja end
end

local largerCounts = {seven="7", eight="8", nine="9", ten="10", eleven="11", twelve="12", twenty="20"}
local function countJA(n)
	return numbers[n] or largerCounts[n] or (n and n:match("^[1-9]%d?%d?%d?$"))
end
-- "If you can do 40k for both" quotes the price the other player must
-- accept. Never infer a number, a fee payer, or a unit from a prior message.
local function quoteIf(key)
	local reduced = starts(key, "you drop it to ") or starts(key, "you lower it to ")
		or starts(key, "you can drop it to ") or starts(key, "you can lower it to ")
		or starts(key, "youre willing to go down to ") or starts(key, "you can go down to ")
	if reduced then
		local amount = wholeSlot("gold", reduced)
		if amount then return amount .. "まで下げてもらえる" end
	end
	local offer = starts(key, "you can do ") or starts(key, "youll take ") or starts(key, "you can take ")
	if offer then
		local pos, amount = readSlot(offer, 1, "gold")
		if amount then
			local unit = pos > #offer and "" or wholeSlot("basis", offer:match("^ (.+)$", pos))
			if unit then
				local suffix = starts(key, "you can do ") and "にしてもらえる" or "で譲ってもらえる"
				return unit .. amount .. suffix
			end
		end
	end
	local floor = starts(key, "you wont go below ") or starts(key, "you cant go below ")
	local limit = wholeSlot("gold", floor)
	if limit then return limit .. "より値下げできない" end
	local ceiling = wholeSlot("gold", starts(key, "you cant pay more than "))
	if ceiling then return ceiling .. "より多くは払えない" end
end

local function termJA(key)
	key = key:gsub("^you are ", "youre "):gsub("^your willing to ", "youre willing to ")
	local stem = terms[key] or quoteIf(key)
	if stem then return stem end
	local actor, purchase = key:match("^(%a+) buy (.+)$")
	if actor == "i" or actor == "you" then
		local n = countJA(purchase:match("^all (%w+)$"))
		if n then return n .. "個とも買う" end
		local minimum = countJA(purchase:match("^(%w+) or more$") or purchase:match("^at least (%w+)$"))
		if minimum then return minimum .. "個以上買う" end
		local minimumStacks = countJA(purchase:match("^(%w+) stacks? or more$") or purchase:match("^at least (%w+) stacks?$"))
		if minimumStacks then return minimumStacks .. "スタック以上買う" end
		local stacks, name = purchase:match("^(%w+) stacks? of (.+)$")
		local material = stacks and T.TradeMaterial(name)
		if countJA(stacks) and material then return material .. "を" .. countJA(stacks) .. "スタック買う" end
		local qty, what = purchase:match("^(%w+) (%a+)$")
		if countJA(qty) and (what == "stacks" or what == "items") then
			return countJA(qty) .. (what == "stacks" and "スタック" or "個") .. "買う"
		end
	end
end

local continuations = {{"買う","買って"}, {"引き取る","引き取って"}, {"行く","行って"},
	{"来る","来て"}, {"する","して"}, {"払う","払って"}, {"もらえる","もらえて"}}
local function combinedTerms(key)
	local first, nextTerm = key:match("^(.-) and (.+)$")
	if not first then return termJA(key) end
	local left = termJA(first)
	if not left then return end
	-- An omitted second subject inherits the first only for a known action.
	local actor = first:match("^(%a+) ")
	if (actor == "i" or actor == "you") and (nextTerm:find("^pay ") or nextTerm:find("^cover ")
		or nextTerm:find("^buy ") or nextTerm:find("^pick ")) then
		nextTerm = actor .. " " .. nextTerm
	end
	local right = termJA(nextTerm)
	if not right then return end
	for _, form in ipairs(continuations) do
		local head = ends(left, form[1])
		if head then return head .. form[2] .. right end
	end
end

local outcomes = T.ChatEngine.SlotMap("outcome")
local readiness = T.ChatEngine.SlotMap("readiness")
local function readyJA(key)
	if readiness[key] then return readiness[key] end
	local a, b = key:match("^(.-) and (.+)$")
	if readiness[a] and readiness[b] then
		-- These predicates end in いる, both for presence and ongoing states.
		return readiness[a]:gsub("いる$", "いて") .. readiness[b]
	end
end

local function interval(text)
	if not text then return end
	local n, unit = text:match("^(%a+) (%a+)$")
	if countJA(n) then text = countJA(n) .. " " .. unit end
	return duration(text)
end

local function partyIf(key)
	local actor, back, time = key:match("^the (%a+) doesnt (.-) in (.+)$")
	if roles[actor] and interval(time) and (back == "make it back" or back == "come back"
		or back == "get back" or back == "return") then
		return interval(time) .. "以内に" .. roles[actor] .. "が戻らなければ"
	end
	local role, delay = key:match("^were still missing an? (%a+) after (.+)$")
	if not role then role, delay = key:match("^were still short an? (%a+) after (.+)$") end
	if roles[role] and interval(delay) then
		return interval(delay) .. "たっても" .. roles[role] .. "が足りなければ、"
	end
	local vacancy, by = key:match("^we cant find (.-) before (.+)$")
	local needed, before = wholeSlot("vacancy", vacancy), wholeSlot("cutoff", by)
	if needed and before then return before .. "までに" .. needed .. "が見つからなければ、" end
	local item = wholeSlot("drop", starts(key, "no one else needs ") or starts(key, "nobody else needs "))
	if item then return "ほかに" .. item .. "が必要な人がいなければ、" end
	local retry = wholeSlot("retry", "if " .. key) or wholeSlot("condition", "if " .. key)
	if retry then return retry .. "、" end
end

local function partyResult(text)
	local other = starts(text, "otherwise, ") or starts(text, "otherwise ")
	if other then
		local result = outcomes[other] or replies[other] or learnedJA(other)
		if result then return "そうでなければ" .. result end
	end
	local bare = text:gsub("^please ", ""):gsub("^pls ", "")
	local kick = bare:match("^dont kick the (%a+) unless they ask to leave$")
	if roles[kick] then return roles[kick] .. "本人が抜けたいと言わない限り、キックしないでください" end
	local who = bare:match("^dont kick (%a+) yet$")
	local pronoun = ({him="彼", her="彼女", them="その人"})[who]
	if pronoun then return "まだ" .. pronoun .. "をキックしないでください" end
	local avoid, tries = bare:match("^dont (.-) until weve tried it (.+)$")
	if negativeActions[avoid] then
		local n = ({once="1", twice="2"})[tries] or countJA(tries:match("^(%w+) times$"))
		if n then return n .. "回試すまでは" .. negativeActions[avoid] .. "ないでください" end
	end
	local request = starts(bare, "could you ") or starts(bare, "can you ")
	if request then
		local what = ends(request, " instead of breaking it down") or ends(request, " instead of deconstructing it")
		if what == "save it for my alt" or what == "keep it for my alt" then
			return "分解せずにサブキャラ用に取っておいてもらえますか"
		elseif what == "trade it to me" or what == "give it to me" then
			return "分解せずに私に譲ってもらえますか"
		end
	end
end

local function qualifier(kind, key)
	if kind == "if" then
		local cond = partyIf(key)
		if cond then return cond end
	elseif kind == "unless" then
		local negative = wholeSlot("exception", key)
		if negative then return negative .. "、" end
		local result = readyJA(key)
		if result then return result .. "場合を除き、" end
	elseif kind == "even if" then
		local concession = wholeSlot("concession", key)
		if concession then return concession .. "、" end
	elseif kind == "only if" then
		local result = readyJA(key)
		if result then return result .. "場合に限り、" end
	end
	local stem = combinedTerms(key)
	local trade = stem ~= nil
	stem = stem or wholeSlot("groupterm", key)
	if stem then
		if kind == "unless" then return stem .. "場合を除き、", trade end
		if kind == "only if" then return stem .. "場合に限り、", trade end
		if kind == "if" or kind == "as long as" or kind == "provided that" then return stem .. "なら、", trade end
	end
end

local scopes = {"only if", "even if", "unless", "as long as", "provided that", "if"}
local function scopedJA(text, read)
	local command, cond = text:match("^only (.-) if (.+)$")
	local action = wholeSlot("positive", command)
	if action and readyJA(cond) then return readyJA(cond) .. "場合だけ、" .. action end
	local apology = text:match("^(.+), sorry$") or text:match("^(.+), sry$")
	if apology then
		local value = read(apology)
		if value then return "ごめんなさい、" .. value end
	end
	local budget = starts(text, "im interested but ") or starts(text, "im interested, but ")
	if budget then
		local value = read(budget)
		if value then return "興味はありますが、" .. value end
	end
	for _, kind in ipairs(scopes) do
		local rest = starts(text, kind .. " ")
		if rest then
			-- With no comma, accept a boundary only after a known condition.
			local pos = 0
			for i = 1, 12 do
				pos = rest:find(" ", pos + 1, true)
				if not pos then break end
				local key = rest:sub(1, pos - 1):gsub(",$", "")
				local when, offer = qualifier(kind, key)
				if when then
					local main = rest:sub(pos + 1):gsub("^then ", "")
					local value = read(main, offer)
					if value then return when .. value end
				end
			end
		end
	end
	-- A leading condition scopes over the remaining sentence, including
	-- a narrower exception ("if we wipe, take a break unless ...").
	for _, kind in ipairs(scopes) do
		local first, last = text:find(" " .. kind .. " ", 1, true)
		if first then
			local before = text:sub(1, first - 1):gsub(",$", "")
			if kind == "only if" then before = before:gsub(",? but$", "") end
			local when, offer = qualifier(kind, text:sub(last + 1))
			if when then
				local value = read(before, offer)
				if value then return when .. value end
			end
		end
	end
end

local function clauseJA(text, depth, budget, mark, previous)
	if depth > 6 or budget.left <= 0 or text == "" then return end
	budget.left = budget.left - 1
	-- Resolve "them" only where the plural subject is explicit.
	if text:find("the adds spawn, ", 1, true) then
		text = text:gsub(" and kill them first$", " and kill the adds first")
	end
	if text:find("/ea", 1, true) or text:find("/stack", 1, true) then
		text = text:gsub(" gold/", "g/"):gsub("([kmg])/ea%f[%A]", "%1 ea"):gsub("([kmg])/stack%f[%A]", "%1 per stack")
	end
	if T.cyrodiilPriority then
		local report, kind, fields = T.CyroChat.Read(text, matchFrame, mark, previous)
		if report then return report, kind, fields end
	end
	if text:find(", but then ", 1, true) then
		local plan = learnedJA((text:gsub(", but then ", " but then ")))
		if plan then return plan end
	end
	if previous == "availability" and mark == "?" and (text == "is that ok" or text == "is that okay") then
		return "それでもいいですか"
	end
	local result, kind = learnedJA(text)
	if not result then result, kind = conditionalVariant(text) end
	if not result then result = schedule(text) end
	if result then return result, kind end
	local simple = enPhrases[text] or wholeSlot("limited",text) or realLife[text] or (depth == 1 and conversation(text)) or (depth > 1 and fragments[text]) or partyJA(text) or recruitmentJA(text) or statusJA(text)
		or quickJA(text, depth > 1) or plansJA(text, depth > 1) or conditionalJA(text) or shorthandJA(text) or shortRoster(text) or priceJA(text) or farewellJA(text)
		or T.ReadEnglishPattern(text, depth == 1)
	if simple then return simple end
	local extra = standalone[text] or partyResult(text)
	if extra then return extra end
	local cap, counter = text:match("^(.-), (would .+)$")
	if cap and (cap:find("^cant afford ") or cap:find("^i cant afford ")) then
		local rejection = learnedJA(cap)
		local alternative = rejection and clauseJA(counter, depth + 1, budget)
		if alternative then return rejection .. "。" .. alternative end
	end
	local main, alternative = text:match("^(.-), (otherwise .+)$")
	if alternative then
		local second = partyResult(alternative)
		local first = second and clauseJA(main, depth + 1, budget)
		if first then return first .. "。" .. second end
	end
	local lead, after = text:match("^(.-), just (.+)$")
	if after == "let me know" then
		local previous = learnedJA(lead)
		if previous and ends(previous, "待てます") then
			return ends(previous, "待てます") .. "待てるので、ひと声かけてください"
		end
	end
	local reminder = lead and partyResult(after)
	if reminder then
		local previous = clauseJA(lead, depth + 1, budget)
		if previous then return previous .. "。" .. reminder end
	end
	local before, note = text:match("^(.-), (.+)$")
	local ending = wholeSlot("feeling", note) or wholeSlot("reassure", note)
	if ending then
		local previous = learnedJA(before)
		if previous then return previous .. "。" .. ending end
	end
	if text:find("if ", 1, true) or text:find("unless ", 1, true) or text:find("as long as ", 1, true)
		or text:find("provided that ", 1, true) or text:find(", s", 1, true) or text:find("^im interested") then
		local value = scopedJA(text, function(part, offer)
			-- "I'll take it" is a purchase in a negotiation and a claim in a loot roll.
			if offer and part:find("%d+m$") then
				local price = learnedJA(part, true)
				if price then return price end
			end
			return (offer and replies[part]) or outcomes[part] or replies[part] or clauseJA(part, depth + 1, budget)
		end)
		if value then return value end
	end
	local conditionText, follow = conditionJA(text)
	if conditionText then
		local action = clauseJA(follow, depth + 1, budget)
		if action then return conditionText .. action end
	end
	local lead = text:match("^(%a+) ")
	if lead == "if" or lead == "when" or lead == "after" or lead == "before" then
		local pos, condition = readSlot(text, 1, "condition")
		if not condition and lead ~= "when" then
			local field = lead == "if" and "provided" or lead
			pos, condition = readSlot(text, #lead + 2, field)
			if condition and lead == "before" then condition = condition .. "前に" end
		end
		if condition then
			local rest = text:match("^,? (.+)$", pos)
			local action = rest and clauseJA(rest, depth + 1, budget)
			if action then return condition .. "、" .. action end
		end
	end
	for _, pair in ipairs(prefix) do
		local rest = starts(text, pair[1])
		local value = rest and clauseJA(rest, depth + 1, budget)
		if value then return pair[2] .. value end
	end
	for _, rule in ipairs(connectors) do
		local first, last = text:find(rule[1], 1, true)
		if first then
			local before, kind = clauseJA(text:sub(1, first - 1), depth + 1, budget)
			if before then
				local after, other = clauseJA((rule[3] or "") .. text:sub(last + 1), depth + 1, budget)
				if kind == "captured" and (other == "missing" or other == "outstanding") then return end
				if after and T.cyrodiilPriority and rule[1] == " dont " then return before .. "。" .. after end
				if after then return joinJA(before, rule[2], after) end
			end
		end
	end
end

local punctuation = { ["?"]="？", ["!"]="！", ["."]="。" }

-- Retry only after the original parse failed. Leave senders, links and
-- arbitrary unknown text intact. A substitution must yield a complete parse.
local shorthand = {
	abt="about", arnd="around", anothr="another", ppl="people", grp="group", grps="groups",
	bc="because", b4="before", thru="through", rt="right", some1="someone", ure="youre", prolly="probably",
	pls="please", plz="please", thx="thanks", atm="at the moment", wut="what", cud="could",
	["&"]="and",
}
local function expand(text)
	return (text:gsub("[%w&]+",shorthand):gsub("%f[%a]other 2%f[%W]", "other two")
		:gsub("in the q%f[%A]","in the queue"))
end

-- Missing punctuation in alliance chat. Test at most six boundaries
-- with one shared work budget. Neither half may use word-by-word fallback.
-- A single pronoun loss or new queue position can be supplied by Refine.
local leads = {
	all=true, another=true, other=true, the=true, some=true, still=true, just=true, only=true, need=true,
	i=true, im=true, we=true, my=true, they=true, last=true, now=true, one=true, two=true, meet=true,
	rally=true, regroup=true, can=true, could=true, dont=true, please=true, anyone=true, inv=true,
	is=true, ["if"]=true, farm=true, mill=true, mine=true, inc=true, camp=true, fc=true,
}
local function runOn(text, mark, previous, budget, nested)
	if #text < 12 or #text > 360 or text:find("[@|%$]") or text:find("/",1,true) and not text:find("%d/3") then return end
	local tries = 0
	for pos, word in text:gmatch("() ([%w]+)") do
		if tries >= 6 or budget.left < 2 then return end
		if pos > 5 and (leads[word] or word:find("^%d+$")) and text:find(" ",pos+1,true) then
			local left = text:sub(1,pos-1):gsub("[,;]$","")
			local right = text:sub(pos+1)
			tries = tries+1
			-- A speculative prefix must not exhaust the remaining budget by
			-- recursively probing every connector in a long announcement.
			local allowance = math.min(4,budget.left)
			local probe = {left=allowance}
			local before, kind, fields = clauseJA(left,1,probe,".",previous)
			budget.left = budget.left - (allowance - probe.left)
			if before or left:find("lost ",1,true) then
				local after, other, detail = clauseJA(right,1,budget,mark,kind)
				if kind == "captured" and (other == "outstanding" or other == "missing") then
					-- These require validation as one connected resource report.
					local connected, tag = T.CyroChat.Read(left .. ", " .. right,matchFrame,mark,previous)
					if connected then return {{key=text,kind=tag,translation=connected,mark=mark}} end
				elseif after or right:find("lost ",1,true) or kind == "interrupted" then
					local pair = {
						{key=left,kind=kind,fields=fields,mark="",translation=before},
						{key=right,kind=other,fields=detail,mark=mark,translation=after},
					}
					T.CyroChat.Refine(pair,{})
					if pair[1].translation and pair[2].translation then return pair end
				elseif not nested and before and budget.left >= 2 then
					local tail = runOn(right,mark,kind,budget,true)
					if tail then
						table.insert(tail,1,{key=left,kind=kind,fields=fields,mark="",translation=before})
						return tail
					end
				end
			end
		end
	end
end

-- Split only at explicit sentence boundaries. If one sentence is ordinary
-- conversation, let the existing translator read it in full, including its
-- unknown words. Never split a decimal, a link, a handle, or a URL.
local guildLeads = {the=true, we=true, our=true, looking=true, lf=true, anyone=true}
local function sentences(text, japanese)
	if #text > 1500 or text:find("[@|\1\2]") or text:find("://", 1, true)
		or text:find("^%s*[.?!]") then return end
	if not japanese and text:find("%a%.%a") and T.Lower(text):find("%f[%a]guild%f[%A]") then
		-- Only repair missing spaces before a new clause in guild chat.
		text = text:gsub("%.([A-Za-z]+) ", function(word)
			if guildLeads[T.Lower(word)] then return ". " .. word .. " " end
		end)
	end
	if text:find("%a%.%a") then return end
	-- Protect numeric punctuation before both sentence splitting and comma
	-- normalization. Do not open a new split point in a version or address.
	if text:find("%.%d") then
		if japanese then return end
		-- A leading decimal (.5m) must never be read as punctuation plus 5m.
		text = text:gsub(" %.(%d+[kKmM])%f[%A]", " 0\1%1"):gsub(" %.(%d+%%)", " 0\1%1")
		text = text:gsub("(%d)%.(%d+[kKmM])%f[%A]", "%1\1%2"):gsub("(%d)%.(%d+%%)", "%1\1%2")
		-- "Can't afford 2m, would 1.8 work?" omits the unit in the
		-- counter. Preserve that ambiguity rather than multiplying it.
		text = text:gsub("([Ww][Oo][Uu][Ll][Dd] +%d+)%.(%d+ +[Ww][Oo][Rr][Kk])%f[%A]", "%1\1%2")
		if text:find("%.%d") then return end
	end
	if japanese then text = text:gsub("？", "?"):gsub("！", "!"):gsub("。", ".") end
	local parts, found = {}, false
	local previous -- immediate prior clause in this message only
	local reviewContext = false
	local budget = { left = 32 }
	for source, mark in text:gmatch("([^.!?]+)([.!?]*)") do
		if #parts >= 16 then return end
		source = T.Trim(source):gsub("\1", ".")
		if source ~= "" then
			local result, sourceKey, kind, fields
			if japanese then
				local key = source:gsub("%s+", ""):gsub("、", ","):gsub("，", ","):gsub("分かりません", "わかりません")
				key = key:gsub("[Dd][Pp][Ss]", "DPS")
				result = clauseEN(key, 1)
				if result and not result:find("[.!?]$") then result = result .. mark end
			else
				local key = normalize(source):gsub("(%d),%f[%d]", "%1\2"):gsub(", *", ", "):gsub("\2", ",")
					:gsub("somebody ", "someone ")
				key = key:gsub("%f[%w]till?%f[%W]", "until"):gsub("idk the mechs", "idk mechs"):gsub("i dont know the mechanics", "i dont know mechanics")
				result = T.ReadGuildSentence(key)
				if result and mark == "?" and result:find("？", 1, true) then mark = "." end
				if not result and T.cyrodiilPriority and mark:sub(1,1) == "?" then
					result = T.CyroChat.CampQuestion(key, matchFrame)
				end
				result = result or T.ReadTrade(source)
				if not result then result, kind, fields = clauseJA(key, 1, budget, mark, previous) end
				if not result and budget.left > 0 then
					local alternative = expand(key)
					if alternative ~= key then
						if T.cyrodiilPriority and mark == "?" then result = T.CyroChat.CampQuestion(alternative,matchFrame) end
						if not result then result, kind, fields = clauseJA(alternative,1,budget,mark,previous) end
						if result then key = alternative end
					end
					if not result and T.cyrodiilPriority then
						local units = runOn(alternative,mark,previous,budget)
						if units then
							-- Keep real neighbors for subsequent context resolution.
							if #parts + #units > 16 then return end
							for i=1,#units-1 do
								local unit = units[i]
								unit.mark, unit.translation, unit.original = ".", unit.translation .. "。", unit.key
								parts[#parts+1] = unit
							end
							local last = units[#units]
							source = last.key
							key, kind, fields, result = last.key, last.kind, last.fields, last.translation
							reviewContext = true
						end
					end
				end
				if T.cyrodiilPriority then
					sourceKey = key
					if kind == "progress" or kind == "interrupted" or key:find("lost ",1,true) then reviewContext = true end
				end
				previous = kind
				if result then result = result .. (punctuation[mark:sub(1, 1)] or "") end
			end
			if result then found = true end
			parts[#parts + 1] = { original = source .. mark, translation = result, mark = mark, key = sourceKey, kind = kind, fields = fields }
		end
	end
	if reviewContext then T.CyroChat.Refine(parts, punctuation) end
	if not japanese and T.Discourse and T.Syntax.enabled then
		for i, part in ipairs(parts) do
			if not part.translation then
				local previous = parts[i-1]
				local source = part.original:sub(1,#part.original-#part.mark)
				local value, tree = T.Discourse.Read(source,part.mark,previous and previous.tree)
				if value then
					part.translation = value .. (punctuation[part.mark:sub(1,1)] or "")
					if not part.mark:find("?",1,true) then part.tree = tree end
					found = true
				end
			end
		end
	end
	if found then return parts end
end

function G.ReadEnglish(text)
	if #text > 1500 then return end
	local post = T.ReadGuildPost(text)
	if post then return post end
	local offer, mark = T.ReadTrade(text)
	if offer then
		if mark then return offer .. mark end
		return offer .. (text:find("!$") and text:find("%.%s") and "！" or "。")
	end
	if text:find("%d%.%d") and text:find("^[Ww][Tt][BbSs] ") then
		local clean = normalize(T.Trim(text))
		return learnedJA(clean) or priceJA(clean)
	end
	-- Preserve account names exactly, including their case. Nonmatching lines
	-- with handles or links are still handled by the original tokenizer.
	if text:sub(1, 1) == "@" then
		local who, body, mark = text:match("^(@[A-Za-z0-9_.%-]+),? +([^@|]+)([.!?])$")
		if not who then who, body = text:match("^(@[A-Za-z0-9_.%-]+),? +([^@|]+)$") end
		if not who then return end
		local key = normalize(body)
		local ja = learnedJA(who .. " " .. key)
		if not ja and T.cyrodiilPriority then
			local report = (mark == "?" and T.CyroChat.CampQuestion(key, matchFrame)) or T.CyroChat.Read(key, matchFrame, mark)
			if not report then
				local alternative = expand(key)
				if alternative ~= key then report = T.CyroChat.Read(alternative,matchFrame,mark) end
			end
			if report then ja = who .. "、" .. report end
		end
		if ja then return ja .. (punctuation[mark] or "") end
		return
	end
	local parts = sentences(text, false)
	if not parts then return end
	if #parts == 1 then return parts[1].translation end
	local results, stats = {}, {known = 0, unknown = 0}
	for i, part in ipairs(parts) do
		if part.translation then
			results[i] = part.translation
			for _ in part.original:gmatch("[A-Za-z]+") do stats.known = stats.known + 1 end
		else
			local line, info = T.Translate(part.original, "sentence")
			if line == "" then return end
			results[i] = line
			stats.known, stats.unknown = stats.known + info.known, stats.unknown + info.unknown
		end
	end
	return table.concat(results), stats
end

function G.ReadJapanese(text)
	local parts = sentences(text, true)
	if not parts then return end
	for _, entry in pairs(T.userLexicon) do
		if entry.ja and text:find(entry.ja, 1, true) then return end
	end
	local results, unknown, known = {}, {}, 0
	for i, part in ipairs(parts) do
		if part.translation then
			results[i], known = part.translation, known + 1
		else
			local line, missing, count = T.TranslateJaToEn(part.original:sub(1, #part.original - #part.mark) .. (part.mark == "?" and "？" or ""), true)
			if line == "" then return end
			for _, word in ipairs(missing) do unknown[#unknown + 1] = word end
			known = known + count
			if not line:find("[.!?]$") then line = line .. part.mark end
			results[i] = line
		end
	end
	return table.concat(results, " "), unknown, known
end
