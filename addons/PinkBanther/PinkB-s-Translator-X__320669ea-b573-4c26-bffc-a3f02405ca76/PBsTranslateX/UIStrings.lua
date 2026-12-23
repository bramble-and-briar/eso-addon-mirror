-- Offline English to Japanese for visible UI text. The UI glossary is separate from
-- chat to keep shop headings and quest prompts out of conversational translations.
local addon = PBS_TRANSLATE_X
if not addon then return end
local T = addon.engine

-- Menu actions need different readings from chat ("back", "apply", "on", ...).
local labels = {
	accept = "承諾", account = "アカウント", add = "追加", all = "すべて", apply = "適用",
	audio = "音声", auto = "自動", back = "戻る", cancel = "キャンセル", category = "カテゴリー",
	character = "キャラクター", clear = "クリア", close = "閉じる", color = "色",
	confirm = "確認", continue = "続ける", controls = "操作", copy = "コピー",
	custom = "カスタム", default = "初期設定", defaults = "初期設定", delete = "削除",
	description = "説明", disable = "無効にする", disabled = "無効", display = "表示",
	done = "完了", edit = "編集", enable = "有効にする", enabled = "有効", exit = "終了",
	filter = "フィルター", general = "一般", help = "ヘルプ", hide = "非表示", inventory = "所持品",
	keybinds = "キー割り当て", language = "言語", loading = "読み込み中", map = "マップ", menu = "メニュー",
	next = "次へ", no = "いいえ", none = "なし", off = "オフ", ok = "OK", on = "オン",
	opacity = "不透明度", open = "開く", options = "オプション", previous = "前へ", preview = "プレビュー",
	profile = "プロファイル", remove = "削除", reset = "リセット", save = "保存", scale = "表示倍率",
	search = "検索", select = "選択", settings = "設定", show = "表示", size = "サイズ",
	sound = "サウンド", toggle = "切り替え", tooltips = "ツールチップ", volume = "音量", yes = "はい",
	["add-ons"] = "アドオン", ["addon settings"] = "アドオン設定", ["add-on settings"] = "アドオン設定",
	["apply changes"] = "変更を適用", ["font size"] = "フォントサイズ", ["general settings"] = "一般設定",
	["reset to defaults"] = "初期設定に戻す", ["restore defaults"] = "初期設定に戻す",
	["save changes"] = "変更を保存", ["custom settings"] = "カスタム設定", ["display name"] = "表示名",
	["key bindings"] = "キー割り当て", ["quick settings"] = "クイック設定", ["combat alerts"] = "戦闘通知",
	["health bars"] = "体力バー", ["damage numbers"] = "ダメージ数値", ["auto loot"] = "自動取得",
	["automatic updates"] = "自動更新", notifications = "通知", tooltip = "ツールチップ",

	-- Shop commands also appear in the shared keybind strip, outside the shop window.
	buy = "購入", sell = "売却", repair = "修理", purchase = "購入", buyback = "買い戻す",
	["buy back"] = "買い戻す", ["repair all"] = "すべて修理", ["sell all junk"] = "がらくたをすべて売却",
	["buy now"] = "今すぐ購入", ["confirm purchase"] = "購入の確認", ["purchase bundle"] = "セットを購入",
	["please confirm your purchase"] = "購入内容を確認してください", ["show details"] = "詳細を表示",
	["limited time offer"] = "期間限定オファー", ["limited time"] = "期間限定", ["on sale"] = "セール中",
	["available for a limited time only"] = "期間限定で販売中", ["limited time only"] = "期間限定",
	["crown experience scroll"] = "クラウン経験値の巻物", ["crown tri-restoration potion"] = "クラウン三種回復薬",
	["eso plus member"] = "ESO Plus メンバー", ["crown store"] = "クラウンストア", ["crown crates"] = "クラウン木枠箱", ["crown gems"] = "クラウンジェム",
	["buy crowns"] = "クラウンを購入", ["eso plus membership"] = "ESO Plus メンバーシップ",
	["available balance"] = "利用可能な残高", ["current balance"] = "現在の残高", ["crown balance"] = "クラウン残高",
	["normal cost"] = "通常価格", ["eso plus cost"] = "ESO Plus 価格", ["view benefits"] = "特典を表示",
	["all items are bound to your account"] = "すべてのアイテムはアカウントに紐づきます",
	["bound item"] = "譲渡不可のアイテム", ["bound items"] = "譲渡不可のアイテム",
	["bind on pickup"] = "入手すると譲渡不可", ["binds on pickup"] = "入手すると譲渡不可",
	["binds on equip"] = "装備すると譲渡不可",
	["bound on pickup"] = "入手すると譲渡不可", ["bind on equip"] = "装備すると譲渡不可",
	["this bundle includes"] = "セットの内容", ["add to cart"] = "カートに追加", ["as a gift"] = "ギフト用",
	["for me"] = "自分用", ["gift inventory"] = "ギフト目録", ["purchase as gift"] = "ギフトとして購入",
	["not enough gold"] = "ゴールドが不足しています", ["not enough crowns"] = "クラウンが不足しています",
	["non-combat pets"] = "非戦闘ペット", ["crown crate"] = "クラウン木枠箱", ["sell all"] = "すべて売却",
	["take all"] = "すべて取る", ["view contents"] = "中身を表示", ["view collection"] = "コレクションを表示",
	take = "取る", leave = "立ち去る", decline = "断る", use = "使う", read = "読む", equip = "装備する",
	unequip = "装備を外す", equipped = "装備中", locked = "ロック中", unlocked = "解除済み", stolen = "盗品",
	available = "利用可能", new = "新着", fine = "上質", superior = "上級", unique = "ユニーク", rare = "レア",
	consumables = "消耗品", supplies = "補給物資", collections = "コレクション", mount = "騎乗動物",
	featured = "注目", purchased = "購入済み", owned = "所有済み", unavailable = "利用不可",
	bundles = "セット", bundle = "セット", quantity = "数量", price = "価格", cost = "消費", free = "無料",
	mounts = "騎乗動物", pets = "ペット", costumes = "コスチューム", collectibles = "コレクション",
	crowns = "クラウン", gold = "ゴールド", merchant = "商人", value = "価値", total = "合計",
	["repair kit"] = "修理キット", ["soul gem"] = "魂石", ["crown repair kit"] = "クラウン修理キット",
	["flame damage"] = "炎ダメージ", ["fire damage"] = "炎ダメージ", ["frost damage"] = "氷結ダメージ",
	["shock damage"] = "雷撃ダメージ", ["magic damage"] = "魔法ダメージ", ["physical damage"] = "物理ダメージ",
	["poison damage"] = "毒ダメージ", ["disease damage"] = "病気ダメージ", ["bleed damage"] = "出血ダメージ",
	["damage taken"] = "被ダメージ", ["damage done"] = "与ダメージ", ["healing received"] = "被回復量",
	["health recovery"] = "体力再生", ["magicka recovery"] = "マジカ再生", ["stamina recovery"] = "スタミナ再生",
	["spell resistance"] = "呪文耐性", ["physical resistance"] = "物理耐性", ["cast time"] = "詠唱時間",
	["weapon damage"] = "武器ダメージ", ["spell damage"] = "呪文ダメージ", ["max health"] = "最大体力",
	["max magicka"] = "最大マジカ", ["max stamina"] = "最大スタミナ", ["critical chance"] = "クリティカル率",
	duration = "持続時間", range = "射程", cooldown = "クールダウン", level = "レベル", armor = "防御力",
	health = "体力", magicka = "マジカ", stamina = "スタミナ", damage = "ダメージ", enchantment = "付呪",

	["accept quest"] = "クエストを承諾", ["complete quest"] = "クエストを完了", ["abandon quest"] = "クエストを放棄",
	["quest journal"] = "クエスト日記", ["quest rewards"] = "クエスト報酬", ["show on map"] = "マップに表示",
	["optional steps"] = "任意の目標", objectives = "目標", rewards = "報酬", hints = "ヒント",
	goodbye = "さようなら", ["never mind"] = "やっぱりやめておく", ["tell me more"] = "もっと教えてください",
	["i need your help"] = "あなたの助けが必要です", ["i can help you"] = "力になります",
	["by the eight"] = "八大神にかけて", ["by the divines"] = "神々にかけて",
	["abnur tharn"] = "アブナー・サルン", ["queen ayrenn"] = "アイレン女王", ["king emeric"] = "エメリック王",
	["high king emeric"] = "エメリック上級王", ["razum-dar"] = "ラズム・ダー", ["molag bal"] = "モラグ・バル",
	["the prophet"] = "預言者", prophet = "預言者", harborage = "避難所", vestige = "面影", ["the vestige"] = "面影", ["the harborage"] = "避難所",
}

local actions = {
	show = "を表示", hide = "を非表示にする", enable = "を有効にする",
	disable = "を無効にする", reset = "をリセット", toggle = "を切り替える",
}

-- These are market statistics, including when an add-on supplies the
-- numbers, separators, currency suffixes or coloured spans in the same label.
local priceLabels = {
	["item avg"] = "平均価格", ["item average"] = "平均価格", ["item range"] = "価格帯",
	["exact avg"] = "同条件の平均価格", ["exact range"] = "同条件の価格帯",
	["accurate avg"] = "同条件の平均価格", ["accurate range"] = "同条件の価格帯",
	["precise avg"] = "同条件の平均価格", ["precise range"] = "同条件の価格帯",
}

local function Caption(key)
	local user = T.userLexicon[key]
	if user then return user.ja end
	if priceLabels[key] then return priceLabels[key] end
	if labels[key] then return labels[key] end
	local noun = T.As(T.uiNouns[key] or T.lexicon[key] or (T.cyrodiilLexicon[key] and T.LookupUI(key)), "n")
	return noun and noun.ja
end

-- Distinguish inventory names from imperatives such as "iron" and "hide".
local materials = {
	iron = "鉄", steel = "鋼鉄", silver = "銀", gold = "金", ebony = "黒檀", dwarven = "ドワーフ",
	orcish = "オーク", glass = "碧水晶", elven = "エルフ", daedric = "デイドラ", rubedite = "ルベダイト",
	maple = "カエデ", oak = "オーク", birch = "カバ", ash = "トネリコ", leather = "革", hide = "皮",
}
local equipment = {
	sword = "剣", greatsword = "大剣", dagger = "短剣", shield = "盾", bow = "弓", axe = "斧",
	["battle axe"] = "両手斧", mace = "メイス", maul = "大槌", staff = "杖", ["inferno staff"] = "業火の杖",
	["ice staff"] = "氷の杖", ["lightning staff"] = "稲妻の杖", ["restoration staff"] = "回復の杖",
	helmet = "兜", helm = "兜", cuirass = "胸当て", gauntlets = "篭手", boots = "ブーツ", greaves = "グリーヴ",
	jerkin = "ジャーキン", robe = "ローブ", breeches = "パンツ", hat = "帽子", sash = "サッシュ",
	shoes = "靴", gloves = "手袋", epaulets = "肩当て", pauldrons = "肩当て", belt = "ベルト",
	jack = "ジャック", guards = "脚当て", bracers = "腕当て", girdle = "ガードル", sabatons = "サバトン",
	ring = "指輪", necklace = "ネックレス", ingot = "インゴット", ore = "鉱石",
}
local readings = {
	abnur = "アブナー", tharn = "サルン", ayrenn = "アイレン", emeric = "エメリック",
	prophet = "預言者", harborage = "避難所", vestige = "面影", skywatch = "スカイウォッチ",
	razum = "ラズム", dar = "ダー", mannimarco = "マニマルコ", lyris = "リリス",
}
local function ReadTerm(word)
	-- Fantasy names can contain an apostrophe, e.g. Shal'Zara.
	local first, last = word:match("^([A-Za-z]+)'([A-Za-z]+)$")
	if first and #last >= 3 then word = first .. T.Lower(last) end
	return readings[T.Lower(word)] or addon.ToKatakana(word)
end

local function EquipmentName(key)
	local base, enchantment = key:match("^(.+) of (.+)$")
	local material, item = (base or key):match("^([a-z]+) (.+)$")
	if not materials[material] then return end
	local part = equipment[item] or equipment[(item:gsub("s$", ""))]
	if part then
		local custom = T.userLexicon[material]
		local head = T.userLexicon[item]
		local name = (custom and custom.ja or materials[material]) .. "の" .. (head and head.ja or part)
		if enchantment then
			local modifier = Caption(enchantment) or Caption((enchantment:gsub("s$", ""))) or ReadTerm(enchantment)
			if modifier then return modifier .. "の" .. name end
			return
		end
		return name
	end
end

-- Only use a nominal reading when every part is a noun or a plausible name.
-- Leave clauses to the existing parser. Keep multiword names together.
local function NounPhrase(words)
	local key = T.Lower(words)
	if key:find("^the ") and not Caption(key) then
		words, key = words:sub(5), key:sub(5)
	end
	local exact = Caption(key) or EquipmentName(key)
	if exact then return exact end
	if words:match("^#%d+#$") then return words end
	if words:find("[^A-Za-z '%-]") then return end
	local parts, count = {}, 0
	for word in words:gmatch("[A-Za-z']+") do
		count = count + 1
		if count > 6 then return end
		local lower = T.Lower(word)
		local user = T.userLexicon[lower]
		local entry = T.LookupUI(lower)
		local noun = T.As(entry, "n")
		local ja = user and user.ja or readings[lower] or (noun and (labels[lower] or noun.ja))
		if not ja and word:find("^[A-Z]") and not entry then ja = ReadTerm(word) end
		if not ja then return end
		parts[#parts + 1] = ja
	end
	if #parts > 0 then return table.concat(parts, "・") end
end

-- Crown Store cards and the right-hand tooltip use the same product name.
-- Match the name independently of the stack count and of title capitalization.
local crownNames = {
	aetherius = "エセリウス", ["bright-throat remembrance hound"] = "ブライトスロートの追憶の猟犬",
	["boneyard, grave-stakes"] = "ボーンヤード（墓の杭）", ["nova, sun bird"] = "太陽の鳥ノヴァ",
	["living constellation charger"] = "生ける星座の軍馬", ["remembrance runegathering"] = "追憶のルーン採集",
}
local rewardCounts = { one = "1", two = "2", three = "3", four = "4", five = "5", six = "6" }
local function CrateTheme(words)
	local key = T.Lower(words)
	local user = T.userLexicon[key]
	if user then return user.ja end
	if crownNames[key] then return crownNames[key] end
	-- Some tooltip titles are supplied in all caps. Restore title case for
	-- long theme words only, never convert ordinary UI acronyms such as ESO.
	words = words:gsub("[A-Z][A-Z][A-Z][A-Z][A-Z]+", function(word)
		return word:sub(1, 1) .. T.Lower(word:sub(2))
	end)
	return NounPhrase(words)
end

local function CrownText(words, key)
	local head, count = key:match("^(.-)( *%(#%d+#%))$")
	head, count = head or key, count or ""
	local name = T.userLexicon[head]
	if name then return name.ja .. count end
	if crownNames[head] then return crownNames[head] .. count end
	local base = head:match("^(.-) bundle$")
	local theme = (base or head):match("^(.-) crown crates?$") or (base or head):match("^(.-) crates?$")
	if theme and theme ~= "crown" then
		local title = CrateTheme(words:sub(1, #theme))
		if title then return title .. "の木枠箱" .. (base and "セット" or "") .. count end
	end
	local first, themeName = key:match("^a mystery collection of ()(.-)[ %-]related items$")
	if first then
		local title = CrateTheme(words:sub(first, first + #themeName - 1))
		if title then return title .. "にまつわるアイテムの詰め合わせです" end
	end
	local value = key:match("^you are guaranteed at least ([a-z]+) rewards?$")
	local amount = rewardCounts[value] or key:match("^you are guaranteed at least (#%d+#) rewards?$")
	if amount then return "報酬は必ず" .. amount .. "個以上手に入ります" end
	if key:match("^to view information about reward odds, open help *> *tutorials *> *crown store *> *crown crates$") then
		return "報酬の入手確率は「ヘルプ > チュートリアル > クラウンストア > クラウン木枠箱」で確認できます"
	end
end

local questActions = {
	{ "talk to ", "と話す" }, { "speak with ", "と話す" }, { "speak to ", "と話す" },
	{ "return to ", "に戻る" }, { "travel to ", "に移動する" }, { "go to ", "に行く" },
	{ "meet ", "に会う" }, { "find ", "を探す" }, { "defeat ", "を倒す" },
	{ "collect ", "を集める" }, { "investigate ", "を調べる" }, { "enter ", "に入る" },
	{ "rescue ", "を救出する" }, { "protect ", "を守る" }, { "follow ", "についていく" },
}

local function QuestObjective(words, key)
	for _, action in ipairs(questActions) do
		local prefix, suffix = action[1], action[2]
		if key:sub(1, #prefix) == prefix then
			local object = words:sub(#prefix + 1)
			local task, progress = object:match("^(.-)(: *#%d+#)$")
			if task then object = task end
			if prefix == "collect " or prefix == "defeat " then
				local number, subject = object:match("^(#%d+#) (.+)$")
				if number then
					object = subject
					suffix = "を" .. number .. (prefix == "defeat " and "体倒す" or "個集める")
				end
			end
			local who, where = object:match("^(.+) in (.+)$")
			local place = where and NounPhrase(where)
			if place then object = who end
			local missing = object:match("^[Tt]he missing (.+)$")
			local target = NounPhrase(missing or object)
			if target then
				local start = (place and place .. "で" or "") .. (missing and "失われた" or "")
				return start .. target .. suffix .. (progress or "")
			end
			return
		end
	end
end

-- Numeric and marked-up spans have been protected as #1#, #2#, ... . Match common
-- effect descriptions before the grammar can read "by" or "for" as a place or reason.
local units = {
	second = "秒", seconds = "秒", sec = "秒", secs = "秒", minute = "分", minutes = "分",
	hour = "時間", hours = "時間", day = "日", days = "日", meter = "メートル", meters = "メートル",
}
local function Trade(words, key)
	-- Use the original spelling for names, even when the verb is matched in lowercase.
	local action, number, start = key:match("^([a-z]+) (#%d+#) ()")
	if action == "buy" or action == "sell" then
		local item = NounPhrase(words:sub(start))
		if item then return item .. "を" .. number .. "個" .. Caption(action) end
	end
	local purchase, cost, currency = key:match("^(.-) for (#%d+#) ([a-z]+)$")
	local price = currency and Caption(currency)
	if price then
		price = cost .. price
	else
		-- Prices with a currency texture instead of a currency name.
		purchase, price = key:match("^(.-) for (#%d+# *#%d+#)$")
	end
	if price then
		if purchase == "purchase" or purchase == "buy" then return price .. "で購入" end
		local pos = purchase:match("^purchase ()") or purchase:match("^buy ()")
		local item = pos and NounPhrase(words:sub(pos, #purchase))
		if item then return item .. "を" .. price .. "で購入" end
	end
	local title, separator, amount, unit = words:match("^(.-)( *[:%-] +)(#%d+#) ([A-Za-z]+)$")
	if title and Caption(T.Lower(unit)) then
		local item = NounPhrase(title)
		if item then return item .. separator .. amount .. Caption(T.Lower(unit)) end
	end
end

local function Effect(key)
	local count, bonusText = key:match("^%((#%d+#) items?%) (.+)$")
	if count then
		local bonus = Effect(bonusText)
		if bonus then return "(" .. count .. "アイテム) " .. bonus end
		return
	end
	local heading, valueText = key:match("^([^:]+): +(.+)$")
	if heading and Caption(heading) then
		local value = Effect(valueText)
		if value then return Caption(heading) .. ": " .. value end
	end
	local text, duration, unit = key:match("^(.-) for (#%d+#) ([a-z]+)$")
	if not text then text, duration, unit = key:match("^(.-) over (#%d+#) ([a-z]+)$") end
	if duration and not units[unit] then return end
	local time = duration and duration .. units[unit] .. "間、" or ""
	text = text or key
	local value, resource = text:match("^restores? (#%d+#) (.+)$")
	if value then
		local attribute = resource:gsub("^of your ", ""):gsub("^of ", "")
		local missing = attribute:match("^missing (.+)$")
		local target = Caption(missing or attribute)
		if target and missing then target = "失った" .. target end
		if target then
			if attribute ~= resource then return time .. target .. "の" .. value .. "を回復する" end
			return time .. target .. "を" .. value .. "回復する"
		end
	end
	local buff = text:match("^grants? (.+)$")
	if buff and Caption(buff) then return time .. Caption(buff) .. "を付与する" end
	local action, stat, amount = text:match("^([a-z]+) (.-) by (#%d+#)$")
	if amount then
		local target = Caption((stat:gsub("^your ", "")))
		if target and (action == "increases" or action == "increase" or action == "adds") then
			return time .. target .. "が" .. amount .. "増加する"
		end
		if target and (action == "reduces" or action == "reduce" or action == "decreases") then
			return time .. target .. "が" .. amount .. "減少する"
		end
	end
	local damage, kind = text:match("^deals? (#%d+#) (.+)$")
	if damage and Caption(kind) then return time .. damage .. "の" .. Caption(kind) .. "を与える" end
	local number, name = text:match("^(#%d+#) (.+)$")
	if number and (units[name] or Caption(name)) then return number .. (units[name] or Caption(name)) end
	local bonus, attribute = text:match("^adds (#%d+#) (.+)$")
	if bonus and Caption(attribute) then return Caption(attribute) .. "を" .. bonus .. "追加" end
end

local vocabulary = {
	caption = Caption, noun = NounPhrase, term = ReadTerm, equipment = equipment,
	materials = materials, units = units,
}

local itemContexts = { tooltip=true, equipmentSlot=true, shop=true, crown=true }
-- Retry independently only after the whole-item and effect readers have
-- declined. Preserve an unresolved span verbatim. Splitting on arbitrary
-- commas would detach adjectives, material lists or stack conditions.
local bridges={but="しかし、",yet="それでも、",["and"]="また、",["while"]="一方、"}
local function RecoverDescription(words,key)
	if #words>480 or words:find("[^A-Za-z0-9 #',%-]") then return end
	local parts,links={},{}
	local start=1
	for pos,word,after in key:gmatch("() (%a+)%f[ ]()") do
		if bridges[word] and (key:sub(pos-1,pos-1)=="," or word=="but" or word=="yet") then
			if #parts>=3 then return end
			local finish=key:sub(pos-1,pos-1)=="," and pos-2 or pos-1
			local part=words:sub(start,finish)
			if not part:find(" ") then return end
			parts[#parts+1],links[#links+1]=part,bridges[word]
			start=after+1
		end
	end
	if #parts==0 or not words:find(" ",start,true) then return end
	if key:find(", and ",1,true) and not (key:find(" is ") or key:find(" are ") or key:find(" was ") or key:find(" were ")) then return end
	parts[#parts+1]=words:sub(start)
	local out,known={},false
	for i,part in ipairs(parts) do
		local entry=T.userLexicon[T.Lower(part)]
		out[i]=entry and entry.ja or addon.ReadItemLore(part,vocabulary)
		if out[i] then known=true end
	end
	if not known then return end
	for i,part in ipairs(parts) do
		if not out[i] then
			out[i]=part
			if not part:find("#",1,true) and not part:find("n't ") then
				local ja,stats=T.Translate(part,"ui")
				if stats.known>0 and stats.unknown==0 and not ja:find("[a-zA-Z]") then out[i]=ja end
			end
		end
		if links[i] then out[i]=out[i].."。"..links[i] end
	end
	return table.concat(out)
end

local function TranslateWords(words, context, ending, spans, depth)
	depth=depth or 0
	local key = T.Lower(words)
	if not T.userLexicon[key] and (words == "HUD" or words == "XP" or words == "CP") then return end
	if context == "equipmentSlot" and not T.userLexicon[key] then
		local part = addon.UIEquipmentSlot(key)
		if part then return part end
	end
	if T.Syntax.enabled and itemContexts[context] and not T.userLexicon[key] and ending ~= "?" then
		local count, effect = key:match("^%((#%d+#) items?%) (.+)$")
		if depth==0 and count and not effect:find("^%(") then
			local original=words:sub(-#effect)
			local ja=TranslateWords(original,context,ending,spans,depth+1)
			return "("..count.."アイテム) "..(ja or original)
		end
		local effectText = addon.ReadItemEffect(key,spans,vocabulary)
		if effectText then return effectText end
		-- A separate set bonus may precede a free-form trigger. Keep it
		-- attached to its amount even if the trigger needs general grammar.
		local bonus,tail=key:match("^(adds #%d+# [a-z ]+), (.+)$")
		if bonus and depth<5 then
			local value=addon.ReadItemEffect(bonus,spans,vocabulary)
			local remaining=words:sub(-#tail)
			if value then return value.."。"..(TranslateWords(remaining,context,ending,spans,depth+1) or remaining) end
		end
	end
	local caption = Caption(key) or EquipmentName(key)
	if caption then return caption end
	if words:find("[a-z][A-Z]") or words:find("[A-Za-z]#%d+#") then return end
	if context == "crown" or context == "tooltip" then
		local product = CrownText(words, key)
		if product then return product end
	end
	if words:find(">", 1, true) then return end
	if T.Syntax.enabled and context ~= "name" then
		local structured = addon.ReadUIStructure(words, context, ending, spans, vocabulary)
		if structured then return structured end
		if depth==0 and itemContexts[context] and ending=="." and not T.userLexicon[key] then
			local recovered=RecoverDescription(words,key)
			if recovered then return recovered end
		end
	end
	if context == "quest" or context == "story" or context == "book" or context == "subtitle" then
		local location = words:match("^[Ww]here is (.+)$")
		local target = location and NounPhrase(location)
		if target then return target .. "はどこですか" end
		local objective = QuestObjective(words, key)
		if objective then return objective end
	end
	local verb, object = key:match("^([a-z]+) (.+)$")
	if actions[verb] then
		local target = Caption((object:gsub("^the ", "")))
		if target then return target .. actions[verb] end
	end
	if words:find("#", 1, true) then
		local effect = Trade(words, key) or Effect(key)
		if effect then return effect end
		-- Never give a numeric bonus the chat reading of "adds" (extra enemies).
		if itemContexts[context] and T.Syntax.enabled and not T.userLexicon[key] then
			local amount, stat = key:match("^adds (#%d+#) (.+)$")
			if amount then
				local label = NounPhrase(words:sub(-#stat))
				if label then return label.."を"..amount.."追加" end
				return
			end
		end
		local head, tail = key:match("^(.-)(:.*)$")
		if not head then head, tail = key:match("^(.-)( +%([#0-9/ ]+%))$") end
		if not head then head, tail = key:match("^(.-)( +#%d+#)$") end
		if head and not tail:find("[a-z]") then
			local title = NounPhrase(words:sub(1, #head))
			if title then return title .. tail end
		end
	end
	if not words:find(" ", 1, true) then
		if key == "the" or key == "and" or key == "for" or key == "not" then return end
		if words:find("-", 1, true) then return NounPhrase(words) end
		local entry = T.LookupUI(key)
		if not entry then return ReadTerm(words) end
		local meaning = T.As(entry, "n") or T.As(entry, "a") or T.As(entry, "v")
		if meaning then return meaning.ja end
		return
	end
	if context == "shop" or context == "crown" or context == "tooltip" or context == "name" then
		local name = NounPhrase(words)
		if name then return name end
	end
	-- The tokenizer treats account tokens as opaque nouns. These local markers never
	-- reach chat, and their identity is verified before the text goes to a label.
	local input = words:gsub("#(%d+)#", " @PBUI%1 ")
	if ending == "?" then input = input .. "?" end
	local ja, stats = T.Translate(input, "ui", ReadTerm)
	if stats.known > 0 and stats.unknown == 0 then
		return (ja:gsub("@PBUI(%d+)", "#%1#"))
	end
end

local punctuation = { ["."] = "。", ["!"] = "！", ["?"] = "？" }

local function Sentence(sentence, context, spans, discourse)
	local start, body, finish = sentence:match("^([ \t]*)(.-)([ \t]*)$")
	if body == "" or #body > 1024 then return sentence end
	local prefix, rest = body:match("^(#%d+# +)(.+)$")
	if prefix and spans[tonumber(prefix:match("%d+"))]:match("^|[tT]") then
		start, body = start .. prefix, rest
	end
	local content, suffix = body:match("^(.-)( +#%d+#)$")
	if suffix and Caption(T.Lower(content)) then body, finish = content, suffix .. finish end
	local heading, prices = body:match("^([A-Za-z ]+)(:.*#%d+#.*)$")
	if heading and priceLabels[T.Lower(heading)] and not prices:gsub("#%d+#[Gg]?", ""):find("[A-Za-z]") then
		return start .. Caption(T.Lower(heading)) .. prices .. finish
	end
	local words, ending = body:match("^(.-)([.?!]+)$")
	if not words then words, ending = body:match("^(.-)(…)$") end
	if not words then words, ending = body:match("^(.-)(:)$") end
	words = (words or body):gsub("’", "'"):gsub(" +", " ")
	if not words:find("[A-Za-z]") then return sentence end
	local user = T.userLexicon[T.Lower(body)]
	if user and addon.ContainsJapanese(user.ja) and not user.ja:find("[|#]") then return start .. user.ja .. finish end
	local ja
	if itemContexts[context] and T.Syntax.enabled and ending~="?" and not T.userLexicon[T.Lower(words)] then
		ja=addon.ReadItemLore(words,vocabulary,discourse)
		if ja and discourse and discourse.previous and start==" " then
			local direct=T.Lower(words)
			local query=direct:match("^no one (%a+) ") or direct:match("^nobody (%a+) ")
			local first=direct:match("^(%a+) ")
			if discourse.current and (direct:find("^the %a+ ") or first=="it" or first=="its" or first=="they" or first=="his" or first=="her" or first=="their") or query=="knows" or query=="remembers" then
				start=""
			end
		end
	end
	if not ja then
		if words:find("[^A-Za-z0-9 #',:()/>+%-]") then return sentence end
		ja=TranslateWords(words, context, ending, spans)
	end
	if not ja or ja:find("|", 1, true) or ja:find("@PBUI", 1, true) then return sentence end
	local mark = punctuation[ending] or ending or ""
	if mark ~= "" and ja:sub(-#mark) == mark then mark = "" end
	return start .. ja .. mark .. finish
end

local function PlainText(text, context, spans)
	if T.Syntax.enabled and itemContexts[context] and #text>=45 and #text<=1024 and not T.userLexicon[T.Lower(text)] then
		local prose,suffix=text:match("^(.-%.)( This is a .+ house item%..*)$")
		local src=prose or text
		local translated=addon.ReadCollectedLore(src)
		if translated then
			if suffix then return translated..PlainText(suffix,context,spans) end
			return (text:match("^%s*") or "")..translated..(text:match("%s*$") or "")
		end
	end
	-- A quoted song title sometimes contains the final period.
	if T.Syntax.enabled and itemContexts[context] and text:find('^[Ww]hen activated,') and text:find('%."$') then
		local musical=text:gsub('%."$', '".')
		local result=Sentence(musical,context,spans)
		if result~=musical then return result end
	end
	-- Include punctuation in the source sentence. A failed clause leaves its original
	-- bytes in place and does not force the whole paragraph back to English.
	-- Only the last fully analysed subject is visible to the next
	-- sentence. No carry-over between calls, lines or recycled controls.
	local discourse=itemContexts[context] and text:find("[.!?]%s+%a") and {}
	return (text:gsub("[^.!?]+[.!?]*", function(sentence)
		if discourse then discourse.previous,discourse.current=discourse.current,nil end
		return Sentence(sentence, context, spans, discourse)
	end))
end

local function SameSpans(source, translated)
	local seen = {}
	for id in translated:gmatch("#(%d+)#") do
		if seen[id] then return false end
		seen[id] = true
	end
	for id in source:gmatch("#(%d+)#") do
		if not seen[id] then return false end
		seen[id] = nil
	end
	return not next(seen)
end

local function RenderLine(source, context)
	if not source:find("[A-Za-z]") or source:find("#",1,true) or source:find("<<", 1, true)
		or source:find("%%[0-9$%.%-]*[A-Za-z]") or source:find("://", 1, true)
		or source:find("[Ww][Ww][Ww]%.") or source:find("^%s*/") then return source end
	local original = source
	-- A structured identity row can be anonymous in a gamepad tooltip.
	-- Never send its value to noun translation, including the kana fallback.
	local field = source:match("^%s*([A-Za-z _%-]+)%s*:")
	if field and T.PlayerNames.IsField(field) then return source end
	if source:find("^%s*@") and context~="subtitle" then return source end
	local speaker = ""
	if context == "subtitle" then
		local name, separator, speech = source:match("^([^|:]+)(: +)(.+)$")
		if name then
			speaker = (T.PlayerNames.IsName(name) and name or NounPhrase(name) or name) .. separator
			source = speech
		end
	end
	local spans = {}
	local function Protect(value)
		spans[#spans + 1] = value
		return "#" .. #spans .. "#"
	end
	source = T.PlayerNames.Mask(source, "ui", Protect)
	if source:find("@",1,true) then return original end
	local parts, cursor = {}, 1
	while cursor <= #source do
		local pos = source:find("[|0-9#]", cursor)
		if not pos then parts[#parts + 1] = source:sub(cursor); break end
		if source:sub(pos, pos) == "#" then
			local last = source:find("#",pos+1,true)
			if not last then return original end
			parts[#parts+1] = source:sub(cursor,last)
			cursor = last+1
		elseif source:sub(pos, pos) == "|" then
			local raw = source:match("^|H.-|h.-|h", pos) or source:match("^|[tT][^|]+|[tT]", pos)
			if raw then
				parts[#parts + 1] = source:sub(cursor, pos - 1) .. Protect(raw)
				cursor = pos + #raw
			else
				local color = source:match("^|[cC]%x%x%x%x%x%x", pos) or source:match("^|r", pos)
				if not color then return original end
				parts[#parts + 1] = source:sub(cursor, pos - 1) .. color
				cursor = pos + #color
			end
		else
			-- Keep decimals, thousands separators and percentage signs in the same span.
			if pos > cursor and source:sub(pos - 1, pos - 1):find("[+%-]") then pos = pos - 1 end
			local number = source:match("^[+%-]?[0-9][0-9,./]*%%?", pos):gsub("[.,]+$", "")
			parts[#parts + 1] = source:sub(cursor, pos - 1) .. Protect(number)
			cursor = pos + #number
		end
	end
	local line = table.concat(parts)
	local function Restore(text)
		return (text:gsub("#(%d+)#", function(id) return spans[tonumber(id)] end))
	end
	if addon.ContainsJapanese(line) then return original end
	line = line:gsub("(|[cC]%x%x%x%x%x%x)([^|]-)(|r%%?)", function(open, body, close)
		local inner = PlainText(body, context, spans)
		if not SameSpans(body, inner) then inner = body end
		local marker = Protect(open .. Restore(inner) .. close)
		-- Keep the original until the enclosing sentence has assigned the
		-- role of a highlighted name, e.g. a slot rather than a container.
		if not body:find("#", 1, true) and close == "|r" then
			spans.colors = spans.colors or {}
			spans.colors[marker] = {open = open, text = body}
		end
		return marker
	end)
	if line:find("|", 1, true) then return original end
	local translated = PlainText(line, context, spans)
	-- Never drop or duplicate an inline link, texture or number during reordering.
	if not SameSpans(line, translated) then return original end
	return speaker .. Restore(translated)
end

local allowedContexts = {
	quest = true, story = true, book = true, name = true, subtitle = true,
	shop = true, crown = true, tooltip = true, equipmentSlot = true,
}

-- Normally ESO wraps visually. Some labels also contain hard breaks.
-- Only join plain continuation lines when a single complete parse accounts
-- for all of them. Preserve unrelated rows, blank lines and mark-up.
local continuation = {the=true, a=true, an=true, ["and"]=true, ["or"]=true,
	from=true, during=true, ["for"]=true, ["in"]=true, by=true, to=true, of=true,
	with=true, was=true, is=true, once=true, belonged=true, its=true}
function addon.UIBreak(source, first, context)
	local at, after = source:find("[\r\n]+", first)
	if not at or not T.Syntax.enabled or (context~="tooltip" and context~="shop" and context~="crown") then
		return at, after
	end
	local pos, last = at, after
	-- A known paragraph may wrap even after punctuation. Only a whole
	-- paragraph match can join arbitrary lines, never an isolated title.
	local prose = source:sub(first, at-1):find("^[A-Za-z ,!?.'%-\"]+$")
	local canJoin = true
	for _=1,6 do
		if pos-first>512 or last>pos and source:sub(pos,last)~="\r\n" then break end
		local word = source:sub(first,pos-1):match("([A-Za-z]+) *$")
		canJoin = canJoin and word and continuation[T.Lower(word)]
		if not canJoin and not prose then break end
		pos, last = source:find("[\r\n]+", last+1)
		local finish = pos and pos-1 or #source
		if finish-first>512 then break end
		local candidate = source:sub(first,finish):gsub("%s+", " "):gsub("’", "'")
		local body = candidate:match("^([A-Za-z ,'-]+)%. *$")
		if (canJoin and body and (addon.ReadItemLore(body,vocabulary)
				or addon.ReadUIStructure(body,context,".",{},vocabulary)))
			or (prose and addon.ReadCollectedLore(candidate)) then
			return pos, last, candidate
		end
		if not pos then break end
	end
	return at, after
end

function addon.TranslateUILine(source, context)
	if not allowedContexts[context] then return source end
	local text = RenderLine(source, context)
	if text ~= source and T.IsValidUTF8(text) and addon.ContainsJapanese(text) then return text end
	return source
end
