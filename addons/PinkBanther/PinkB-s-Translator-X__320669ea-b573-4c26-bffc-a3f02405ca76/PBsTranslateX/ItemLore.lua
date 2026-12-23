-- Item descriptions are often fragments. A depiction, the creator and the
-- former owner modify the object. They are not commands to the player.
local A=PBS_TRANSLATE_X
if not A then return end
local T=A.engine

local objects={
	["drinking horn"]="角杯",["drinking cup"]="酒杯",["drinking vessel"]="酒器",
	["hunting horn"]="狩猟笛",["hunting bow"]="狩猟弓",["hunting knife"]="狩猟用のナイフ",
	["walking stick"]="杖",["writing desk"]="書き物机",["writing quill"]="羽根ペン",
	["fishing rod"]="釣り竿",["fishing net"]="漁網",["cooking pot"]="鍋",["oil lamp"]="オイルランプ",
	["crescent moon"]="三日月",["full moon"]="満月",["rising sun"]="朝日",["setting sun"]="夕日",
	["drinking mug"]="ジョッキ",["wedding ring"]="結婚指輪",["sealing wax"]="封蝋",
	woman="女性",man="男性",boy="少年",girl="少女",bard="吟遊詩人",noble="貴族",monk="僧侶",
	hand="手",arm="腕",head="頭",shoulder="肩",wrist="手首",finger="指",foot="足",feet="足元",
	waist="腰",palm="手のひら",face="顔",eye="目",wing="翼",leg="脚",tail="尾",
	raven="ワタリガラス",crow="カラス",falcon="ハヤブサ",butterfly="蝶",flower="花",rose="バラ",
	horn="角笛",bone="骨",shell="貝殻",heart="ハート",star="星",leaf="葉",
	strap="革ひも",quill="羽根ペン",mug="マグカップ",knife="ナイフ",axe="斧",spear="槍",
	["wax seal"]="封蝋",["few words"]="数語",["few pages"]="数ページ",["few lines"]="数行",
	frame="額縁",spoon="スプーン",fork="フォーク",bag="袋",jar="壺",cupboard="戸棚",
	["better days"]="よい時代",["the light of day"]="日の光",["light of day"]="日の光",
	house="家",victim="犠牲者",beast="獣",
	cityscape="街並み",lockpick="ロックピック",
	someone="誰か",somebody="誰か",anyone="誰か",anybody="誰か",trace="痕跡",drop="一滴",
	smudge="汚れ",rainwater="雨水",dew="露",tear="涙",frost="霜",cobweb="クモの巣",
	sky="空",gaze="まなざし",viewer="見る者",brush="絵筆",breeze="そよ風",wind="風",stonework="石造り",
	velvet="ビロード",coal="石炭",sunset="夕日",sunrise="日の出",ocean="海",cloud="雲",
	dream="夢",nightmare="悪夢",whisper="ささやき",secret="秘密",soul="魂",voice="声",
	word="言葉",marking="印",paper="紙",toy="おもちゃ",sound="音",noise="物音",
	bell="鈴",chime="風鈴",drum="太鼓",whistle="笛",flute="笛",paint="塗料",door="扉",window="窓",
	tray="盆",["serving tray"]="給仕用の盆",["drinking bowl"]="酒器",platter="大皿",plate="皿",dish="皿",
	["walking cane"]="杖",cane="杖",chair="椅子",table="テーブル",bed="寝台",buckle="留め金",string="弦",
	dye="染料",rust="錆",feather="羽根",pearl="真珠",ruby="ルビー",diamond="ダイヤモンド",jewel="宝石",
	resin="樹脂",metal="金属",mud="泥",ice="氷",soot="すす",flour="小麦粉",hair="髪",
	author="著者",writer="書き手",carver="彫り手",maker="作り手",artist="画家",painter="画家",
	recipient="受取人",sender="差出人",keyhole="鍵穴",boxwood="ツゲ",
	crack="ひび",hinge="蝶番",comb="櫛",pin="留め具",thread="糸",rope="ロープ",line="行",ember="残り火",
	markings="印",pattern="模様",stain="染み",scratch="傷",chain="鎖",
	shape="形",siege="包囲戦",festival="祭り",coronation="戴冠式",invasion="侵攻",fireplace="暖炉",
	["royal family"]="王家",["treasure chest"]="宝箱",["coat of arms"]="紋章",["total darkness"]="真っ暗な中",["the dark"]="暗闇",
	winter="冬",summer="夏",spring="春",autumn="秋",moonlight="月明かり",sunlight="日光",starlight="星明かり",darkness="暗闇",shadow="影",
	dawn="夜明け",dusk="夕暮れ",night="夜",rain="雨",snow="雪",mist="霧",fog="霧",
	keys="鍵",lantern="ランタン",torch="松明",locket="ロケット",neck="首",claw="爪",
	writing="文字",text="文面",message="伝言",signature="署名",rune="ルーン",words="言葉",
	medallion="メダリオン",sketch="スケッチ",drawing="絵",illustration="挿絵",lock="錠",
	poem="詩",story="物語",legend="伝説",spell="呪文",poet="詩人",song="歌",
	mirror="鏡",cloth="布",sheet="紙",liquid="液体",lamp="ランプ",fire="炎",flame="炎",
	band="帯",rim="縁",base="台座",side="側面",front="正面",bottom="底",inside="内側",
	scar="傷痕",scars="傷痕",stains="染み",kingdom="王国",woodland="森林",castle="城",
	deer="鹿",hawk="鷹",owl="フクロウ",fox="狐",dog="犬",cat="猫",mouse="ネズミ",snake="蛇",
	notes="メモ",names="名前",traces="痕跡",letters="手紙",["lock of hair"]="ひと房の髪",["high elves"]="ハイエルフ",["wood elves"]="ウッドエルフ",
	["dark elves"]="ダークエルフ",["precious stones"]="宝石",["the archive"]="保管庫",
	["a family"]="一家",["the wind"]="風",["the back"]="裏側",back="裏側",
	["its surface"]="表面",["its blade"]="刃",["its lid"]="蓋",image="姿",portraiture="肖像画",
	["latent power"]="秘められた力",["latent magic"]="秘められた魔力",["family crest"]="家紋",
	["ancient family"]="名家",["a king"]="とある王",["a queen"]="とある女王",
	["rithana-di-renada"]="リサナ・ディ・レナダ",["song of kingdoms"]="諸王国の歌",
	["alik'r desert"]="アリクル砂漠",["ancient song of kingdoms"]="古の「諸王国の歌」",
	["artisans of cipher's midden"]="サイファーのミデンの職人たち",["apocryphal loom"]="アポクリファの織機",
	mora="モラ",["many dwarven ruins"]="数多くのドワーフ遺跡",["morrowind"]="モロウウィンド",
	stones="石",gems="宝石",jewels="宝石",diamonds="ダイヤモンド",rubies="ルビー",scales="鱗",
	dragons="ドラゴン",bones="骨",feathers="羽根",carvings="彫刻",ships="船",ship="船",boat="小舟",clock="時計",oar="オール",oars="オール",road="道",smile="笑み",
	ruin="遺跡",palace="宮殿",island="島",cave="洞窟",garden="庭園",town="町",vines="つる草",ribbon="リボン",
	boots="ブーツ",robe="ローブ",cloak="マント",tunic="チュニック",pouch="小袋",skull="頭蓋骨",candle="ロウソク",
	traveler="旅人",adventurer="冒険者",dragonborn="ドラゴンボーン",child="子供",sailors="船乗りたち",
	wax="蝋",poison="毒",oil="油",dirt="土",leaves="葉",garlic="ニンニク",meat="肉",fish="魚",
	lemon="レモン",pepper="コショウ",leather="革",scent="香り",aroma="香り",
	ring="指輪",amulet="アミュレット",necklace="首飾り",pendant="ペンダント",brooch="ブローチ",
	coin="硬貨",coins="硬貨",key="鍵",seal="印章",crown="王冠",mask="仮面",gem="宝石",stone="石",
	sword="剣",blade="刃",dagger="短剣",bow="弓",shield="盾",staff="杖",helm="兜",armor="鎧",
	scabbard="鞘",hilt="柄",handle="取っ手",edge="刃先",surface="表面",lid="蓋",cover="表紙",
	statue="像",statuette="小像",figurine="置物",tapestry="タペストリー",painting="絵画",mural="壁画",
	banner="旗",flag="旗",carving="彫刻",bust="胸像",brazier="火鉢",trophy="記念品",relic="遺物",
	crystal="水晶",shard="破片",gemstone="宝石",fossil="化石",throne="玉座",box="箱",chest="宝箱",
	cup="杯",goblet="杯",bowl="器",vase="花瓶",urn="壺",bottle="瓶",vial="小瓶",flask="小瓶",
	tea="茶",wine="ワイン",ale="エール",mead="蜂蜜酒",drink="飲み物",brew="醸造酒",stew="シチュー",
	bread="パン",soup="スープ",cake="ケーキ",pie="パイ",fruit="果実",honey="蜂蜜",spices="香辛料",
	berries="ベリー",herbs="薬草",flowers="花",roses="バラ",smoke="煙",ash="灰",dust="埃",blood="血",
	salt="塩",water="水",milk="ミルク",apples="リンゴ",cinnamon="シナモン",mint="ミント",
	letter="手紙",book="本",note="書き置き",journal="日記",diary="日記",scroll="巻物",map="地図",
	volume="書物",tome="大冊",page="ページ",pages="ページ",ink="インク",parchment="羊皮紙",
	runes="ルーン",symbols="紋様",inscription="碑文",mark="印",name="名前",initials="頭文字",
	emblem="紋章",crest="紋章",sigil="印章",symbol="象徴",portrait="肖像",replica="複製品",
	copy="写し",model="模型",fragment="断片",piece="一片",collection="コレクション",pair="一対",
	gift="贈り物",token="証",reminder="思い出させる品",souvenir="記念品",memory="思い出",memories="思い出",
	king="王",queen="女王",prince="王子",princess="王女",warrior="戦士",hero="英雄",knight="騎士",
	merchant="商人",thief="盗賊",mage="魔術師",priest="司祭",scholar="学者",guard="衛兵",
	soldier="兵士",crew="乗組員",captain="船長",sailor="船乗り",hunter="狩人",owner="持ち主",wearer="身に着けた者",
	wizard="魔法使い",smith="鍛冶師",artisans="職人たち",family="家族",mother="母親",father="父親",
	dragon="ドラゴン",wolf="狼",lion="獅子",eagle="鷲",bird="鳥",horse="馬",serpent="蛇",bear="熊",
	gryphon="グリフォン",indrik="インドリク",netch="ネッチ",creature="生き物",sentinel="番人",
	sun="太陽",moon="月",stars="星々",sea="海",tree="木",forest="森",mountains="山々",river="川",
	ruins="遺跡",city="都市",village="村",desert="砂漠",sand="砂",sands="砂",tower="塔",temple="神殿",
	footprint="足跡",tide="潮",flood="洪水",promise="約束",oath="誓い",memory="記憶",age="時代",time="時",sheath="鞘",year="年",wave="波",tip="先端",day="日",hour="時間",floor="床",floorboard="床板",wall="壁",ground="地面",soil="土",ceiling="天井",siege="包囲戦",
	color="色",colour="色",hue="色合い",warmth="ぬくもり",joy="喜び",beauty="美しさ",strength="力",silence="静寂",
	echo="こだま",songbird="小鳥",hope="希望",sunbeam="陽光",storm="嵐",charm="魅力",reflection="映る姿",test="試練",room="部屋",binding="綴じ目",weather="風雨",sunshine="日差し",heat="熱",cold="寒さ",century="世紀",decade="10年",
	corner="隅",tide="潮",tomb="墓",grave="墓",vault="地下室",shore="岸",
	gate="門",bridge="橋",battle="戦い",war="戦争",guild="ギルド",empire="帝国",victory="勝利",
	["good luck"]="幸運",luck="幸運",fortune="幸運",power="力",magic="魔力",light="光",glow="光",
	["its owner"]="持ち主",["its wearer"]="身に着けた者",["its original owner"]="元の持ち主",
	["music box"]="オルゴール",["dragon priest"]="ドラゴン・プリースト",["wall tapestry"]="壁掛けタペストリー",
	["mage's guild"]="魔術師ギルド",["mages guild"]="魔術師ギルド",["fighters guild"]="戦士ギルド",
	["the rift"]="リフト",["rift"]="リフト",["infinite archive"]="果てしなき保管庫",
	["dwarven ruins"]="ドワーフの遺跡",["narsis dren"]="ナルシス・ドレン",["adytum gate"]="聖域の門",
	["zenithar abbey"]="ゼニタール修道院",["dragonstar arena"]="ドラゴンスター・アリーナ",
	["city of ash"]="灰の街",["banished cells"]="追放者の監房",["fungal grotto"]="フンガル洞窟",
	["ruins of mazzatun"]="マザッタン遺跡",["wayrest sewers"]="ウェイレスト下水道",
	["scrivener's hall"]="書記の館",["sanity's edge"]="正気の境界",["halls of fabrication"]="ホール・オブ・ファブリケーション",
	["exiled redoubt"]="エグザイルド・リダウト", rockgrove="ロックグローブ", xalvakka="ザルヴァッカ",
	["assembly general"]="アセンブリ・ジェネラル",["mighty chudan"]="強きチュダン",
	["clever alchemist"]="賢明な錬金術師",["daedric trickery"]="デイドラの策略",
	["shalidor's curse"]="シャリドールの呪い",["noble's conquest"]="貴族の征服",["threads of war"]="戦争の糸",
	["coldharbour's favorite"]="コールドハーバーのお気に入り",
}
local materials={gold="金",silver="銀",bronze="青銅",brass="真鍮",iron="鉄",steel="鋼",copper="銅",ivory="象牙",
	wood="木",oak="樫",bone="骨",stone="石",marble="大理石",glass="ガラス",leather="革",silk="絹",
	ebony="黒檀",crystal="水晶",clay="粘土",obsidian="黒曜石",["pure gold"]="純金",["solid gold"]="純金"}
local mods={
	first="最初の",second="2番目の",final="最後の",next="次の",previous="前の",missing="なくなった",
	round="丸い",straight="まっすぐな",curved="湾曲した",pointed="とがった",polished="磨き上げられた",
	moonless="月のない",starless="星のない",icy="氷のように冷たい",silent="静かな",lifeless="生気のない",
	painted="描かれた",bloodstained="血に染まった",master="熟練の",chipped="欠けた",dented="へこんだ",battered="傷だらけの",crumpled="しわくちゃの",tightly="きつく",
	abandoned="打ち捨てられた",discarded="捨てられた",crude="粗末な",worthless="価値のない",
	coiled="とぐろを巻いた",outspread="広げた",clenched="握りしめた",outstretched="差し出した",open="開いた",left="左",right="右",
	torn="破れた",burnt="焦げた",charred="黒焦げの",damaged="傷んだ",rusted="錆びた",
	ruined="崩れた",fragile="壊れやすい",heavy="重い",thin="薄い",wet="濡れた",folded="折り畳まれた",
	young="若い",traveling="旅の",travelling="旅の",dead="死んだ",jeweled="宝石をちりばめた",many="数多くの",
	ancient="古代の",old="古い",worn="使い込まれた",weathered="風雨にさらされた",faded="色あせた",
	tattered="ぼろぼろの",tarnished="くすんだ",broken="壊れた",cracked="ひびの入った",lost="失われた",
	forgotten="忘れ去られた",former="かつての",original="元の",last="最後の",fallen="倒れた",late="亡き",
	small="小さな",tiny="小さな",large="大きな",great="偉大な",massive="巨大な",miniature="小さな",
	beautiful="美しい",perfect="精巧な",fine="上質な",ornate="華麗な",elaborate="手の込んだ",simple="素朴な",
	exquisite="精緻な",intricate="複雑な",strange="奇妙な",mysterious="謎めいた",rare="珍しい",
	powerful="強力な",legendary="伝説の",famous="名高い",royal="王家の",sacred="神聖な",holy="聖なる",
	enchanted="魔法のかかった",magical="魔法の",cursed="呪われた",glowing="光り輝く",glimmering="きらめく",
	golden="金色の",wooden="木製の",silken="絹の",lacquered="漆塗りの",carved="彫りの入った",
	red="赤い",green="緑の",blue="青い",black="黒い",white="白い",violet="紫色の",
	faint="かすかな",soft="柔らかな",gentle="優しい",bright="まばゆい",warm="温かな",cold="冷たい",hot="熱い",
	sweet="甘い",spicy="香辛料の効いた",bitter="ほろ苦い",delicious="おいしい",hearty="食べ応えのある",
	rich="濃厚な",dark="暗い",precious="貴重な",fresh="新鮮な",velothi="ヴェロシの",
	imperial="帝国の",dwarven="ドワーフの",dwemer="ドゥーマーの",daedric="デイドラの",ayleid="アイレイドの",
	nord="ノルドの",breton="ブレトンの",khajiit="カジートの",elven="エルフの",argonian="アルゴニアンの",
	["dark elf"]="ダークエルフの",["high elf"]="ハイエルフの",["wood elf"]="ウッドエルフの",
	handwritten="手書きの",sealed="封をされた",empty="空の",rusty="錆びた",smooth="滑らかな",expensive="高価な",
	["finely crafted"]="精巧な",["hand-carved"]="手彫りの",["worn-out"]="使い古された",
}
local people={}
for word in ("sailor merchant knight warrior queen king mage scholar soldier priest guard smith hunter man woman captain wizard thief traveler owner"):gmatch("%a+") do
	people[word]=true
end
local reading=A.ItemReading
local function user(s)
	local entry=T.userLexicon[T.Lower(s)]
	return entry and entry.ja
end
local function bare(s)
	return (s:gsub("^[Aa]n? ",""):gsub("^[Tt]he ",""))
end
local function name(v,s)
	local key=T.Lower(s)
	local ja=user(s) or objects[key] or v.caption(key)
	if ja then return ja end
	if #s>65 or not s:match("^[A-Z][A-Za-z' %-]+$") then return end
	local result={}
	for word in s:gmatch("%S+") do
		if not word:match("^[A-Z]") or #result==5 then return end
		result[#result+1]=user(word) or v.term(word) or word
	end
	return table.concat(result,"・")
end
local function at(s,phrase)
	local i,j=T.Lower(s):find(T.Lower(phrase),1,true)
	if i and i>1 and j<#s then return s:sub(1,i-1),s:sub(j+1) end
end

-- Look up inflections in UI mode so that, for instance, an animal
-- running across a scene isn't interpreted as a dungeon run.
local senses = {
	sleep="眠る",run="走る",burn="燃える",roar="ほえる",howl="吠える",
	carry="運ぶ",lie="横たわる",stand="立つ",sit="座る",soar="舞う",kneel="ひざまずく",
}
local fallbackVerbs={decipher={ja="解読する",class="s"},unfold={ja="広げる",class="1"},
	unsheathe={ja="鞘から抜く",class="5"},mend={ja="修繕する",class="s"}}
local function verb(word)
	local token=T.Tag(T.Tokenize(word,"ui"),"ui")[1]
	local base=token and token.base or word
	local stem=word:match("^(.+)ing$")
	if stem and senses[stem] then base=stem end
	local entry=T.As(T.LookupUI(base),"v") or fallbackVerbs[base]
	return user(word) or user(base) or senses[base] or (entry and entry.ja),base,entry
end

-- Analyse a complete noun phrase before deciding how an "of", a possessive
-- or an adjective attaches. Do not accept a partial name as the whole phrase.
local function edgeSense(whole,ja)
	if whole and ja=="刃先" and reading.kind(whole)~="weapon" and not user("edge") and not user("edges") then return "縁" end
	return ja
end
local function noun(v,s,depth)
	depth=(depth or 0)+1
	if depth>7 or not s or #s>125 or s=="" then return end
	if user(s) then return user(s) end
	-- A comma after a modifier continues the noun, not a new sentence.
	local coordinated=T.Lower(s):match("(%a+), %a+")
	local det=T.Lower(s):match("^(%a+) ")
	local prefix=det=="this" and "この" or det=="these" and "これらの" or det=="its" and "その" or ""
	local key=T.Lower(s)
	if objects[key] then return objects[key] end
	s=prefix~="" and s:match("^%S+ (.+)$") or bare(s)
	key=T.Lower(s)
	local fixed=user(s) or objects[key] or materials[key] or reading.plural(key)
	if fixed then return prefix..fixed end
	if key:match("^#%d+#$") then return prefix..key end
	local function sub(w) return noun(v,w,depth) end
	local left,right=at(s," and ")
	if left then
		local x,y=sub(left),sub(right)
		if x and y then return prefix..x.."と"..y end
		return
	end
	left,right=at(s," of ")
	if left then
		local x,y=sub(left),sub(right)
		if x and y then
			if T.Lower(left)=="piece" then return prefix..y.."のかけら" end
			-- An edge inherits its sense from the whole, not the nearest adjective.
			x=edgeSense(T.Lower(right):match("(%a+)$"),x)
			return prefix..y.."の"..x
		end
		return
	end
	left,right=at(s,"'s ")
	if left then
		local owner,thing=sub(left),sub(right)
		if owner and thing then return prefix..owner.."の"..thing end
	end
	for pos in s:gmatch("() ") do
		local word=key:sub(1,pos-1)
		if coordinated and word==coordinated.."," then word=coordinated end
		local mod=mods[word] or (materials[word] and materials[word].."の")
		local head=key:match("(%a+)$")
		if word=="chipped" and reading.kind(head)=="vessel" then mod="縁の欠けた" end
		if word=="winter" or word=="summer" or word=="spring" or word=="autumn" then mod=objects[word].."の" end
		if word=="old" and reading.kind(head)=="person" then mod="年老いた" end
		if not mod and word:match("^%a+ing$") then mod=verb(word) end
		if key=="dark ale" then return prefix.."黒ビール" end
		if word=="dark" and (head=="liquid" or head=="ink" or head=="drink") then mod="黒っぽい" end
		local grade=word:match("^much (%a+)$")
		if grade then
			local adj=({larger="大きな",smaller="小さな",older="古い",heavier="重い"})[grade]
			if adj then mod="はるかに"..adj end
		end
		if word=="weathered" and (head=="book" or head=="scroll" or head=="letter" or head=="journal" or head=="diary" or head=="map") then mod="古びた" end
		if mod then
			if word==coordinated and mod:find("い$") then mod=mod:gsub("い$","く") end
			local rest=sub(s:sub(pos+1))
			if rest then return prefix..(user(word) or mod)..rest end
			return
		end
	end
	if s:find(" ") and not s:find("^[A-Z]") then return end
	local n=name(v,s)
	if n then return prefix..n end
end

local crafts={blacksmithing="鍛冶",woodworking="木工",alchemy="錬金術",clothing="裁縫",
	enchantment="付呪",enchanting="付呪",provisioning="調理",["jewelry crafting"]="宝飾"}
local sizes={small="小型",large="大型",standard="標準サイズ",tiny="極小",medium="中型",huge="特大"}
local tracks={
	["a frost melt melody"]="雪解けの旋律",["chim-el adabal"]="チムエル・アダバル",
	["oath of the keepers"]="守護者たちの誓い",["time's architect"]="時の設計者",
	["unfathomable knowledge"]="計り知れぬ知識",["glyphic motion"]="グリフの躍動",
	["steadfast armistice"]="揺るぎなき休戦",["duel of the seablades"]="海の剣士たちの決闘",
	["dreams and memories"]="夢と思い出",["sands of the alik'r"]="アリクルの砂",
	["invitation to chaos"]="混沌への誘い",
}
local moods={profound="深みのある",enigmatic="謎めいた",cryptic="神秘的な",recondite="奥深い",solemn="荘厳な",
	daring="勇壮な",poignant="胸に迫る",ominous="不穏な",["daggerfall covenant"]="ダガーフォール・カバナントの",
	["traditional new life festival song"]="ニューライフ・フェスティバルの伝統曲",
	["traditional imperial song"]="帝国の伝統曲",traditional="伝統曲",haunting="心に残る",melancholy="物悲しい"}
local function collection(v,raw,key)
	local size=key:match("^this is a (%a+) house item$")
	if sizes[size] then return sizes[size].."の家具" end
	local placed=key:gsub("^when placed in your home, it allows","when placed in your home, allows")
	local interaction=placed:match("^when placed in your home, allows you to interact with (.+)$")
	if interaction and noun(v,interaction) then return "家に設置すると、"..noun(v,interaction).."に触れられる" end
	local craft,tail=placed:match("^when placed in your home, allows you to craft ([a-z ]-) items(.*)$")
	if crafts[craft] then
		local set=tail:match("^ in the (.+) item set$")
		if tail~="" and not set then return end
		local label=set and (user(set) or objects[set] or raw:sub(#key-#tail+9,-10))
		return "家に設置すると、"..crafts[craft].."で"..(label and "「"..label.."」セットの" or "").."アイテムを作成できる"
	end
	if key:find("^when activated, plays a music box ") then
		local intro,work=at(raw,' "')
		local title=work and (work:match('^([^"]+)" composition$') or work:match('^([^"]+)"$'))
		if not title then return end
		title=title:gsub("%.$","")
		local mood=T.Lower(intro):match(" of the (.+)$")
		if mood and not moods[mood] then return end
		return "作動させると、"..(moods[mood] or "").."「"..(user(title) or tracks[T.Lower(title)] or title).."」をオルゴールの音色で奏でる"
	end
	local volume=raw:match('^[Rr]eprint volume from the "([^"]+)" book collection$')
	if volume then
		local place=volume:match("^(.-) [Ll]ore$")
		local n=place and name(v,place)
		return "蔵書「"..(user(volume) or n and n.."の伝承" or volume).."」の復刻版"
	end
	local guild,era,year=raw:match("^(.+) [Ee]dition, (#%d+#)[Ee] (#%d+#)$")
	if guild and name(v,guild) then return "第"..era.."紀"..year.."年、"..name(v,guild).."版" end
	local bust,area=at(raw," commemorating an Undaunted victory in ")
	if not bust then bust,area=at(raw," in honor of an Undaunted victory in ") end
	if bust then
		local place,roman=bare(area):match("^(.-) ([IV]+)$")
		local region=name(v,place or bare(area))
		if not region then return end
		local intro="アンドーンテッドの「"..region..(roman and " "..roman or "").."」での勝利を記念"
		local trophy,boss=at(bust," taken from ")
		if boss and T.Lower(trophy)=="trophy" then
			local foe=name(v,bare(boss))
			if foe then return intro.."して、"..foe.."から手に入れた戦利品" end
		else
			local obj=noun(v,bust)
			if obj then return intro.."する"..obj end
		end
	end
end

local passive={
	["bearing"]={"をあしらった"},["containing"]={"が入った"},["showing"]={"を描いた"},
	["engraved on"]={"に刻まれた","に刻まれている","が"},["etched into"]={"に刻まれた","に刻まれている","が"},
	["inscribed on"]={"に記された","に記されている","が"},["written in"]={"で書かれた","で書かれている"},
	["laced with"]={"を加えた","が入っている","には"},["scented with"]={"の香りをつけた","の香りがする","からは"},
	["gives off"]={nil,"を放つ"},["smells like"]={nil,"のような匂いがする","からは"},["smells strongly of"]={nil,"の強い匂いがする","からは"},
	["made of"]={"でできた","でできている"},["made from"]={"を材料に作られた","を材料に作られた"},
	["crafted from"]={"から作られた","から作られている"},["carved from"]={"から彫り出された","から彫り出された"},
	["woven from"]={"で織られた","で織られている"},["forged from"]={"から鍛え上げた","から鍛え上げられた"},
	["crafted by"]={"が作った","が作ったものだ"},["made by"]={"が作った","が作ったものだ"},
	["carved by"]={"が彫った","が彫ったものだ"},["written by"]={"が書いた","が書いたものだ"},
	["once owned by"]={"がかつて所有していた","がかつて所有していたものだ"},
	["worn by"]={"が身に着けていた","が身に着けていたものだ"},
	["once worn by"]={"がかつて身に着けていた","がかつて身に着けていたものだ"},
	["once used by"]={"がかつて使っていた","がかつて使っていたものだ"},
	["used by"]={"が使う","が使うものだ"},["found in"]={"で見つかった","で見つかった"},
	["recovered from"]={"から回収された","から回収された"},["taken from"]={"から持ち出された","から持ち出された"},
	["adorned with"]={"で飾られた","で飾られている"},["decorated with"]={"で飾られた","で飾られている"},
	["set with"]={"をあしらった","がはめ込まれている"},["covered in"]={"に覆われた","に覆われている"},
	["covered with"]={"に覆われた","に覆われている"},["engraved with"]={"が刻まれた","が刻まれている","には"},
	["inscribed with"]={"が刻まれた","が刻まれている","には"},["etched with"]={"が刻まれた","が刻まれている","には"},
	["filled with"]={"で満たされた","で満たされている"},["imbued with"]={"を宿した","が宿っている","には"},
	["depicting"]={"を描いた"},["depicts"]={nil,"が描かれている","には"},
	["bears"]={nil,"が記されている","には"},["contains"]={nil,"が入っている","には"},
	["smells of"]={nil,"の香りがする","からは"},["smells faintly of"]={nil,"のかすかな香りがする","からは"},
	["tastes of"]={nil,"の味がする"},["emits"]={nil,"を放つ"},
	["honoring"]={"をたたえる"},["commemorating"]={"を記念する"},
}
local histories={wore="身に着けた",owned="所有していた",wrote="書いた",carved="彫った",made="作った",built="建てた",used="使った"}
local comparisons={older="古い",younger="若い",larger="大きい",smaller="小さい",heavier="重い",lighter="軽い"}
local function history(v,s,key)
	local verb,object=key:match("^no one remembers who (%a+) (.+)$")
	local first=verb=="first"
	if first then verb,object=object:match("^(%a+) (.+)$") end
	if histories[verb] and noun(v,object) then
		local predicate=histories[verb]
		if verb=="wore" and (object:find("crown$") or object:find("helm$")) then predicate="かぶった" end
		return noun(v,object).."を"..(first and "最初に" or "")..predicate.."のが誰か、覚えている者はいない"
	end
	local trace=key:match("^only a trace of (.+) remains$")
	if trace and noun(v,trace) then return noun(v,trace).."はわずかに痕跡を残すのみだ" end
	local scent,place=at(s," lingers in ")
	if scent and T.Lower(scent):match("^[ta].- of ") then
		local what,where=noun(v,scent),noun(v,place)
		if what and where and (what:find("香り") or what:find("匂い") or what:find("記憶")) then
			return where.."には"..what.."が残っている"
		end
	end
	local a,adj,b=key:match("^(.-) is (%a+) than (.+)$")
	if comparisons[adj] then
		local emphasis=b:find(" itself$") and "そのもの" or ""
		local left,right=noun(v,a),noun(v,(b:gsub(" itself$","")))
		if left and right then return left.."は"..right..emphasis.."より"..comparisons[adj] end
	end
end

-- Keep the head and its dependents until we know what governs them.
-- In "a cup with a name cut into its rim", "its" refers to the cup,
-- but the thing cut into the rim is the name. "a cup with a brass rim"
-- has no such event. Preserve that distinction when choosing particles.
local depicting = {statue=true,statuette=true,portrait=true,figurine=true,painting=true,
	sketch=true,drawing=true,carving=true,bust=true,tapestry=true,mural=true,image=true}
local bearing = {scar="残っている",scars="残っている",crack="入っている",cracks="入っている",crest="描かれている",emblem="描かれている",image="描かれている",portrait="描かれている",
	name="刻まれている",initials="刻まれている",runes="刻まれている",inscription="刻まれている"}
reading.bearing=bearing
local incised = {scratched="刻まれ",etched="刻まれ",cut="刻まれ",carved="彫られ",engraved="刻まれ",
	inscribed="刻まれ",written="記され",painted="描かれ",drawn="描かれ",inlaid="はめ込まれ"}
local imposed = {shaken="振って",struck="叩いて",touched="触れて",played="演奏して",moved="動かして",
		opened="開けて",closed="閉じて",heated="熱して",cooled="冷やして",held="持って",wet="濡れて",submerged="沈めて",immersed="浸して",dropped="落として",
	broken="壊れて",damaged="傷んで",buried="埋めて",frozen="凍って",lit="火をつけて"}
local continued = {burns="火が消えない",glows="輝き続ける",shines="光り続ける",
	works="動き続ける",rings="鳴り続ける"}
local pref = {at="に向かって",toward="に向かって",above="の上を",over="の上を",
	beneath="の下で",under="の下で",near="のそばで",beside="のそばで",["in"]="で",on="の上で"}
local texts={ink=true,writing=true,inscription=true,letters=true,words=true,text=true}
local function degree(head,adj,action,complement)
	local _,base,entry=verb(action)
	local adjective=T.As(T.LookupUI(adj),"a")
	local cause
	if adj=="faded" or adj=="damaged" or adj=="worn" then
		cause=({faded="色あせ",damaged="傷ん",worn="すり切れ"})[adj]..(adj=="damaged" and "でいて" or "ていて")
	elseif adj=="faint" and (head=="name" or head=="initials" or head=="signature" or head=="mark" or head=="markings" or head=="marking") then cause="かすれていて"
	elseif adj=="faint" and texts[head] then cause="薄すぎて"
	elseif adj=="fragile" then cause="もろすぎて"
	elseif adj=="dull" and reading.kind(head)=="weapon" then cause="鈍すぎて"
	elseif adjective and adjective.class=="i" then cause=adjective.ja:sub(1,-4).."すぎて"
	elseif adjective and adjective.class=="na" then cause=adjective.ja.."すぎて" end
	if cause and entry and not user(base) and not user(adj) and not user(action) then
		local result=T.PotentialStem(entry.ja,entry.class).."ない"
		if base=="wear" then
			local action=A.ItemVerbs.sense(base,{head=head})
			result=T.PotentialStem(action[1],action[2]).."ない"
		end
		if base=="cut" then result="切れない" end
		if base=="fit" and complement:find("に$") then result="入らない" end
		return cause..complement..result
	end
end

-- Translate a location according to its semantic role. A liquid is
-- a medium, not a physical container for a visibility condition.
local light={moonlight=true,sunlight=true,starlight=true}
local function location(prep,place)
	if not place or place.site then return end
	if prep=="in" then
		return place.ja..(light[place.head] and "の下で" or "で")
	end
	if prep=="at" then return place.ja.."に" end
	if prep=="on" then return place.ja.."の上で" end
	if prep=="by" then return place.ja.."のそばで" end
	if prep=="behind" then return place.ja.."の裏で" end
	return pref[prep] and place.ja..pref[prep]
end
local perception={seen="見え",heard="聞こえ",read="読め",opened="開けられ",used="使え",found="見つけられ"}
local containers={book="記されている",tome="記されている",scroll="記されている",journal="記されている",diary="記されている"}

local function scene(v,s,key)
	if not (key:find(" with ",1,true) or key:find("ing ") or key:find(" from ",1,true)
		or key:find(" bears ",1,true) or key:find(" too ",1,true) or key:find(" even ",1,true)
		or key:find(" into ",1,true) or key:find(" on ",1,true) or key:find(" who ",1,true)
		or key:find(" has ",1,true) or key:find(" depicts ",1,true) or key:find(" can ",1,true)
		or key:find(" found ",1,true) or key:find(" said to ",1,true) or key:find(" that ",1,true)
		or key:find(" part of ",1,true) or key:find(" to the touch",1,true)) then return end
	local words,lower={},{}
	for w in s:gmatch("%S+") do
		if #words==36 then return end
		words[#words+1]=w
		lower[#lower+1]=T.Lower(w)
	end
	local function span(i,j) return table.concat(words," ",i,j) end
	local function atom(i,j)
		if i>j then return end
		local phrase=span(i,j)
		local ja=noun(v,phrase)
		if ja then
			local head=lower[j]
			for k=i+1,j-1 do if lower[k]=="of" then head=lower[k-1]; break end end
			return {head=head,ja=ja}
		end
	end
	local function event(detail)
		return detail.site.."に"..detail.ja.."が"..detail.event
	end
	local budget=45
	local function parse(i,j,depth)
		budget=budget-1
		if i>j or depth>6 or budget<0 then return end
		local function sub(a,b)
			local node=parse(a,b,depth+1)
			if node and not node.site then return node end
		end
		-- "on its cover" scopes over the entire image, not the person in it.
		if depth>1 and j-i>=3 and lower[j-2]=="on" and lower[j-1]=="its" then
			local image,site=sub(i,j-3),atom(j-1,j)
			if image and site and depicting[image.head] then
				image.site,image.event=site.ja:gsub("^その",""),"描かれ"
				return image
			end
		end
		for k=i+1,j-1 do
			local w=lower[k]
			local prev,nextWord=lower[k-1],lower[k+1]
			-- A depicted creature owns the following action, not its portrait.
			if w=="of" and depicting[prev] then
				local art,model=atom(i,k-1),sub(k+1,j)
				if art and model then return {head=art.head,ja=model.ja.."の"..art.ja} end
			elseif w=="with" then
				local interior=(lower[j]=="inside" or lower[j]=="within") and lower[j-1]~="the"
					and lower[j-1]~="its" and lower[j-1]~="on"
				local object,detail=sub(i,k-1),parse(k+1,interior and j-1 or j,depth+1)
				if object and detail then
					local mod=detail.ja.."の付いた"
					if detail.atEdge then mod=edgeSense(object.head,detail.atEdge).."に"..detail.sign.."の付いた" end
					if interior and not detail.site then mod="中に"..detail.ja.."が入った" end
					if detail.site then mod=event(detail).."た" end
					return {head=object.head,ja=mod..object.ja}
				end
			elseif incised[w] and (nextWord=="into" or nextWord=="on" or nextWord=="in") then
				local mark,site=sub(i,k-1),sub(k+2,j)
				if mark and site then
					if mark.head=="symbol" and not user(mark.head) then mark.ja="印" end
					mark.event=incised[w]
					mark.site=site.ja:gsub("^その","")
					return mark
				end
			elseif w=="found" and k+1<j then
				local thing=atom(i,k-1)
				local place=location(nextWord,sub(k+2,j))
				if thing and place then return {head=thing.head,ja=place.."見つかった"..thing.ja} end
			elseif w=="on" then
				local sign,location=atom(i,k-1),sub(k+1,j)
				if sign and location then
					return {head=sign.head,ja=location.ja.."の"..sign.ja,sign=sign.ja,atEdge=location.head=="edge" and location.ja}
				end
			elseif w=="from" then
				local part,source=atom(i,prev=="torn" and k-2 or k-1),sub(k+1,j)
				if part and source then
					if part.head=="page" and (prev=="torn" or lower[i]=="torn" or lower[i+1]=="torn") then
						return {head=part.head,ja=source.ja.."から破り取られた1ページ"}
					elseif people[source.head] or part.head=="gift" or part.head=="letter" then
						return {head=part.head,ja=source.ja.."からの"..part.ja}
					end
				end
			elseif w=="who" or w=="that" or (w:match("ing$") and not passive[w] and k>i+1) then
				-- An explicit relative and a reduced participle share the same actor.
				local actor=atom(i,k-1)
				local p=(w=="who" or w=="that") and k+1 or k
				if T.Syntax.L.BE[lower[p]] then p=p+1 end
				if actor and p<j then
					-- An attributive sense verb reverses its topic and stimulus in Japanese.
					local sense=passive[lower[p].." "..lower[p+1]]
					local start=p+2
					local strength=""
					if lower[p+1]=="faintly" or lower[p+1]=="strongly" then
						sense=passive[lower[p].." "..(lower[p+2] or "")]
						start,strength=p+3,(lower[p+1]=="faintly" and "かすかに" or "強く")
					end
					if sense and sense[2] and (lower[p]=="smells" or lower[p]=="tastes") then
						local stimulus=sub(start,j)
						if stimulus then
							local vessel=reading.kind(actor.head)=="vessel"
							if vessel and strength=="かすかに" then strength="ほんのり" end
							local pause=vessel and actor.ja:find("た") and "、" or ""
							return {head=actor.head,ja=strength..stimulus.ja..sense[2]..pause..actor.ja}
						end
					end
					local action,base=verb(lower[p])
					local rel=pref[lower[p+1]]
					local target=action and sub(p+(rel and 2 or 1),j)
					if target then
						if base=="wear" and not user(lower[p]) then
							action=(target.head=="crown" or target.head=="helm") and "かぶった" or "身に着けた"
						elseif (base=="hold" or base=="carry") and not user(lower[p]) then action="持った"
						elseif base=="live" and rel=="で" and not user(lower[p]) then
							action,rel=lower[p]=="lived" and "住んでいた" or "住む","に"
						end
						return {head=actor.head,ja=target.ja..(rel or "を")..action..actor.ja}
					end
				end
			end
			if k+2<=j then
				local link=passive[w.." "..nextWord]
				if depth>1 and link and link[1] then
					local obj,material=atom(i,k-1),sub(k+2,j)
					if obj and material then return {head=obj.head,ja=material.ja..link[1]..obj.ja} end
				end
			end
		end
		return atom(i,j)
	end
	local n=#words
	for i=2,n-1 do
		local w=lower[i]
		if w=="bears" or w=="depicts" or w=="has" then
			local obj,mark=parse(1,i-1,1),parse(i+1,n,1)
			if obj and mark and not obj.site then
				if mark.site then return obj.ja.."は"..event(mark).."ている" end
				if w~="has" then
					local sense=w=="depicts" and "描かれている" or bearing[mark.head]
					return obj.ja.."には"..mark.ja.."が"..(sense or "記されている")
				end
			end
		elseif T.Syntax.L.BE[w] and lower[i+1]=="too" and lower[i+3]=="to" and i+4<=n then
			local obj=parse(1,i-1,1)
			local complement=""
			if i+4<n then
				local prep=lower[i+5]=="in" or lower[i+5]=="into"
				local target=parse(i+(prep and 6 or 5),n,1)
				if not target or target.site then return end
				complement=target.ja..(prep and "に" or "を")
			end
			local effect=obj and not obj.site and degree(obj.head,lower[i+2],lower[i+4],complement)
			if effect then
				local ja=obj.head=="letters" and obj.ja:gsub("手紙$","文字") or obj.ja
				return ja.."は"..effect
			end
		elseif w=="can" then
			local only=lower[i+1]=="only"
			local p=i+(only and 2 or 1)
			local stem=perception[lower[p+1]]
			if lower[p]=="be" and stem and p+2<n then
				local obj=parse(1,i-1,1)
				local loc=location(lower[p+2],parse(p+3,n,1))
				if obj and loc then return obj.ja.."は"..loc..(only and "しか"..stem.."ない" or stem.."る") end
			end
		elseif T.Syntax.L.BE[w] and i+3<=n then
			local action,prep=lower[i+1],lower[i+2]
			local link=passive[action.." "..prep]
			local index=action=="once" and i+2 or i+1
			if lower[index]=="part" and lower[index+1]=="of" then
				local obj,whole=parse(1,i-1,1),parse(index+2,n,1)
				if obj and whole and not whole.site then
					return obj.ja.."は"..(action=="once" and "かつて" or "")..whole.ja.."の一部"..(T.Syntax.L.BE[w].past and "だった" or "だ")
				end
			elseif prep=="to" and i+4==n and lower[i+3]=="the" and lower[n]=="touch" then
				local obj,feel=parse(1,i-1,1),action=="warm" and "温かい" or mods[action]
				if obj and feel and feel:find("い$") then return obj.ja.."に触れると"..feel end
			elseif action=="said" and prep=="to" and (lower[i+3]=="contain" or lower[i+3]=="hold") then
				local obj,contents=parse(1,i-1,1),parse(i+4,n,1)
				if obj and contents and not contents.site then
					local state=containers[obj.head] or (contents.head=="power" and "宿っている" or "入っている")
					return obj.ja.."には"..contents.ja.."が"..state.."と言われている"
				end
			elseif incised[action] and (prep=="into" or prep=="on") then
				local mark,site=parse(1,i-1,1),parse(i+3,n,1)
				if mark and site then return mark.ja.."が"..site.ja.."に"..incised[action].."ている" end
			elseif link and link[2] and prep=="by" then
				local obj,creator=parse(1,i-1,1),parse(i+3,n,1)
				if obj and creator then return obj.ja.."は"..creator.ja..link[2] end
			end
		elseif w=="even" and (lower[i+1]=="when" or lower[i+1]=="if") then
			local endAt=lower[i-2]=="still" and i-3 or i-2
			local state=imposed[lower[i+2]]
			local predicate=continued[lower[i-1]]
			local place
			if lower[i+3]=="in" or lower[i+3]=="into" then place=parse(i+4,n,1) end
			if state and predicate and (i+2==n or place) then
				local obj=parse(1,endAt,1)
				if obj then return obj.ja.."は"..(place and place.ja.."に" or "")..state.."も"..predicate end
			end
		end
	end
	if key:find("^an? ") then
		local obj=parse(1,n,1)
		if obj and not obj.site then return obj.ja end
	end
end


local function describe(v,s,depth)
	if depth>3 then return end
	local key=T.Lower(s)
	if key:find("^it is said that ") then
		local clause=describe(v,s:sub(17),depth+1)
		if clause then return clause.."と言われている" end
		return
	end
	local obj,addition=at(s,", complete with ")
	if obj then
		local article,detail=noun(v,obj),noun(v,addition)
		if article and detail then return detail.."を備えた"..article end
	end
	local core,place=at(s," found outside ")
	if core then
		local what,region=at(place," in ")
		local head,where,zone=noun(v,core),noun(v,what),noun(v,region)
		if head and where and zone then return zone.."にある"..where.."の外で見られる"..head end
	end
	local first,rel
	for phrase in pairs(passive) do
		local pos=key:find(" "..phrase.." ",1,true)
		if pos and (not first or pos<first or pos==first and #phrase>#rel) then first,rel=pos,phrase end
	end
	if first then
		local article=s:sub(1,first-1)
		local subject,aux=article:match("^(.-) (%a+)$")
		local adv=""
		if aux=="still" then
			adv="今も"
			article=subject
			subject,aux=article:match("^(.-) (%a+)$")
		end
		local finite=aux=="is" or aux=="was" or aux=="were" or aux=="are"
		local head=noun(v,finite and subject or article)
		local link=passive[rel]
		local tail=s:sub(first+#rel+2)
		local by,patron=at(tail," in reverence for ")
		local honor=patron and noun(v,patron)
		local value=noun(v,honor and by or tail) or describe(v,tail,depth+1)
		if honor and value and head and rel=="crafted by" then return head.."は"..value.."が"..honor.."への敬意を込めて作ったものだ" end
		if head and value then
			if rel=="filled with" and not finite and (value:find("メモ") or value:find("手紙")) then
				return value.."で埋め尽くされた"..head
			end
			if link[1] and not finite then return adv..value..link[1]..head end
			if link[2] and (finite or not link[1]) then return head..(link[3] or "は")..adv..value..link[2] end
		end
		return
	end
	local item,old=at(s," once belonged to ")
	if not item then item,old=at(s," belonged to ") end
	if item and not key:find(" is said to ",1,true) then
		local head,owner=noun(v,item),noun(v,old)
		if head and owner then return head.."はかつて"..owner.."のものだった" end
		return
	end
	local subject,legend=at(s," is said to ")
	if subject then
		local head=noun(v,subject)
		local effect,target=at(legend," to ")
		local what=effect and (effect:match("^bring (.+)$") or effect:match("^grant (.+)$"))
		local gift,recipient=what and noun(v,what),target and noun(v,target)
		if head and gift and recipient then return head.."は"..recipient.."に"..gift.."をもたらすと言われている" end
		local owner=legend:match("^have once belonged to (.+)$") or legend:match("^have belonged to (.+)$")
		if head and owner and noun(v,owner) then return head.."はかつて"..noun(v,owner).."のものだったと言われている" end
		return
	end
	local object,source=at(s," from ")
	if object then
		local part,location=noun(v,object),noun(v,source)
		if part and location then
			if T.Lower(object):find("gift$") then return location.."からの"..part end
			return location.."に由来する"..part
		end
	end
end

local seasons={winter=true,summer=true,autumn=true,spring=true}
-- An Oxford comma can mark the contents of a container. Only take
-- this reading if every member is a noun phrase.
local receptacles={box=true,pouch=true,chest=true,bag=true,bowl=true,jar=true,bottle=true}
local function inventory(v,raw)
	local head,tail=at(raw," of ")
	if not head then return end
	local word=T.Lower(head):match("(%a+)$")
	local container=receptacles[word] and noun(v,head)
	if not container then return end
	local items={}
	for part in (tail:gsub(", and ",", ")..", "):gmatch("(.-), ") do
		local item=noun(v,part)
		if not item or #items>=8 then return end
		items[#items+1]=item
	end
	if #items>=2 then return table.concat(items,"、").."が入った"..container end
end

local readContext=reading.create(objects,people,noun,scene,describe,imposed,location,degree)
-- Resolve a detached circumstantial phrase before the noun reader sees
-- its comma. Do not split a comma between two adjectives or quoted names.
local function circumstance(s,v)
	local left,right=at(s,", ")
	if not left then return end
	local lead,core=left,right
	if T.Lower(right):find("^even ") then lead,core=right,left end
	local prep,where=T.Lower(lead):match("^even (%a+) (.+)$")
	if not prep then return end
	local head=where:match("(%a+)$")
	local place=noun(v,where)
	if not place then return end
	local loc=location(prep,{head=head,ja=place})
	if not loc then return end
	if prep=="in" and seasons[head] then loc=place.."で" end
	if prep=="in" and where=="the sun" and not user("sun") then loc="日なたで" end
	if prep=="in" and (head=="snow" or head=="rain" or head=="fog") then loc=place.."の中で" end
	local body=scene(v,core,T.Lower(core)) or describe(v,core,1) or readContext(v,core,T.Lower(core))
	if body then return loc.."も"..(lead==left and "、" or "")..body end
end

local negatives={["won't"]="will not",["can't"]="can not",["couldn't"]="could not",["hasn't"]="has not",["haven't"]="have not",["hadn't"]="had not",
	["don't"]="do not",["doesn't"]="does not",["didn't"]="did not",["isn't"]="is not",["aren't"]="are not",["wasn't"]="was not",["weren't"]="were not"}
function A.ReadItemLore(raw,v,discourse)
	if #raw>480 or raw:find("[^A-Za-z0-9 #',:%-\" ]") then return end
	if raw:find("n't",1,true) then
		raw=raw:gsub("%a+n't%f[%A]",function(word)
			if not user(word) then return negatives[T.Lower(word)] end
		end)
	end
	local key=T.Lower(raw)
	local result=collection(v,raw,key) or history(v,raw,key)
	if not result and key:find(", and ",1,true) then result=inventory(v,raw) end
	if not result and key:find("even ",1,true) then result=circumstance(raw,v) end
	if not result and not raw:find('"',1,true) then
		local subject
		result,subject=readContext(v,raw,key,discourse and discourse.previous)
		if discourse and result and subject and subject.head and subject.ja and not subject.ja:find("#",1,true) then
			-- Carry only lexical heads and reusable predicate senses to the
			-- next sentence. No parser spans, markup or previous context chain.
			discourse.current={head=subject.head,kind=subject.kind,ja=subject.ja,plural=subject.plural,sentence=true,
				activeEvent=subject.activeEvent,memory=subject.memory,attr=subject.attr,singleMember=subject.singleMember,loss=subject.loss}
		end
	end
	if result then return result end
	if raw:find('"',1,true) or not raw:find(" ",1,true) then return end
	if not (key:match("^an? ") or key:match("^the ") or key:match("^this ") or key:match("^these ")
		or key:match("^its ") or key:match("^it is said that ")) then return end
	result=scene(v,raw,key) or describe(v,raw,1)
	if result then return result end
	if key:match("^an? ") and not key:find("[,:]") then
		local head=key:match("(%a+)$")
		if objects[head] then return noun(v,raw) end
	end
end
