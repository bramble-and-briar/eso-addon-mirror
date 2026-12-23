-- Hand-localized prose for named items (non-official). Each reference
-- identifies the corresponding English text, not the translation. Match
-- the entire normalized paragraph, never just an item name or a prefix.
-- Keep the lookup independent of ESO's language and of the chat lexicon.
local A=PBS_TRANSLATE_X
if not A then return end
local T=A.engine
local readings={
	-- https://eso-hub.com/en/collectibles/dread-etched-dragon-priest-mask
	[1710864912]={217,23345435,"ドラゴン・プリーストの仮面で、立ちはだかる者を恐怖に陥れよう！ 学者によると、かつてはある教団のものだったという。信徒たちはドラゴンの夢の中を歩き、主の教えを余すところなく学んだと語っていたそうだ。"},
	-- https://eso-hub.com/en/furniture/gryphon-nest
	[1908823960]={197,1456929879,"グリフォンのひなに、安心できる居場所を作ってやりたい？ それならサンゴの高所から持ち帰ったこの巣がうってつけだ！ 前の住人が取り返しに来る心配もない。"},
	-- https://eso-hub.com/en/furniture/apocrypha-fossil-arch
	[51421]={132,163994735,"この弓なりの化石は、かつてアポクリファの巨大生物の一部だったのかもしれない。今なら家のアーチとして使える。"},
	-- https://eso-hub.com/en/furniture/sweet-khenarthis-song
	[1968018027]={219,1967795865,"このタペストリーの深い青と金色、そしてそこに描かれた光景を眺めると、寝台の向かいに飾りたくなるかもしれない。朝、目を開けたときにも、夜、目を閉じるときにも眺められるように。"},
	-- https://eso-hub.com/en/furniture/colovian-tapestry-worn
	[585791824]={170,1447086704,"このタペストリーの鮮やかな青は、国境を越えてハンマーフェルから届いた染料の色だ。コロヴィアとの間に何世紀も続いた交易の歴史を今に伝えている。"},
	-- https://eso-hub.com/en/furniture/colovian-tapestry-pastoral-farm
	[1902626258]={133,1169932270,"ウェストウィールドの肥沃な大地には、どんな作物もよく育つ。その土地の恵みと農耕の伝統が、芸術にも息づいている。"},
	-- https://eso-hub.com/en/collectibles/blackwood-tapestry
	[68131344]={123,705421950,"暖かな色合いでブラックウッドを精緻に織り上げたタペストリー。芸術品として楽しめるうえ、この地方を歩くときの案内図にもなる。"},
	-- https://eso-hub.com/en/furniture/ysgramor-statue
	[1051604941]={75,273688579,"「我らすべての先駆者」と呼ばれるノルドの英雄、イスグラモルをたたえる像。"},
	-- https://eso-hub.com/en/furniture/blessed-dais-of-almalexia
	[596699323]={127,285361183,"優美にして壮麗。そして鋭い。まさにアルマレクシアその人のようだ。この祝福された壇を使いもせず、埃にまみれるままにする者に災いあれ。"},
	-- https://eso-hub.com/en/collectibles/reliquary-of-dark-designs
	[1922654390]={131,1953676340,"この聖遺物箱の複製が映し出す幻影は、本物の正しい使い方を示すために、ある魔術師が作り出したものだ。"},
	-- https://eso-hub.com/en/collectibles/terrorgleam-dragon-priest-mask
	[890547701]={216,169239761,"この仮面をかぶれば、あなたを目にした者は絶望するだろう。まばゆく輝く、混じりけのない金属で作られたこの品は、かつてある教団の女信徒が身に着けていた。彼女は目の前でドラゴンを侮辱した者を、一人残らず暗殺したという。"},
	-- https://eso-hub.com/en/collectibles/dragonhorn-curio
	[2092659130]={191,2018933477,"サイ・サハーンと共にヴァーロクジンを破った勝利を記念して、丹念に作られたドラゴンホーンの複製。ひと吹きすれば波動が広がる。ただし、ドラゴンには効かない。"},
	-- https://eso-hub.com/en/furniture/apocryphal-clothier-station
	[1003277975]={149,1227038694,"このアポクリファの織機は、サイファーのミデンの職人たちがモラへの敬意を込めて作った。もちろん、新たな入門者の衣を仕立てるという実用的な目的もあった。"},
	-- https://eso-hub.com/en/furniture/hubalajads-reflection
	[851373672]={128,745110936,"実物よりはるかに大きいのは相変わらずだが、元の像と違って、こちらの複製を据え付けるのに石工が十二人がかりで十二年も費やす必要はない。"},
	-- https://eso-hub.com/en/collectibles/replica-of-the-xinchei-konu
	[1719653532]={163,1565577440,"古代アルゴニアンの暦を精巧に再現した品。本物ほどの由緒はないかもしれないが、これ自体が石細工の傑作だ。"},
	-- https://eso-hub.com/en/collectibles/antiquities-a-primer
	[914246380]={123,1797674153,"過去の貴重な宝物を占いで見つけ、現地を探索し、発掘するまでを解説した入門書。古遺物研究家サークルのアマリエン著。"},
	-- https://eso-hub.com/en/furniture/stone-relief-yokudan
	[2109967558]={71,29120836,"アリクル砂漠の砂の下に眠る遺跡から発掘された遺物。"},
	-- https://eso-hub.com/en/furniture/shrine-to-dibella
	[648810754]={106,961850018,"ディベラの名のもとに大理石を彫り上げて作った広大な空間。ゴールドコーストの人々の篤い信仰を物語る。"},
	-- https://eso-hub.com/en/furniture/statue-lokkestiiz
	[1571269237]={100,173443398,"砂時計の上にとまるロクケスティーズの銀像。家を訪れる客の目を引くことだろう。"},
	-- https://eso-hub.com/en/furniture/tapestry-of-the-fire-drakes
	[59851419]={102,1739819704,"ファイアドレイクの紋章を意匠化した大きな壁掛けタペストリーが、風にかすかに揺れている。"},
}

-- Two bounded rolling hashes and byte length; no bit library is required.
-- Use double-safe arithmetic for Lua 5.1, LuaJIT and the ESO client.
function A.ReadCollectedLore(text)
	if #text<45 or #text>510 or text:find("[^A-Za-z ,.!?'%-\"%s]") then return end
	local s=T.Lower(text):gsub("%s+"," "):gsub("^ ",""):gsub(" $","")
	local h,b=17,31
	for i=1,#s do
		local c=s:byte(i)
		h=(h*131+c)%2147483647
		b=(b*257+c)%2147483629
	end
	local entry=readings[h]
	if not entry or entry[1]~=#s or entry[2]~=b or T.userLexicon[s] then return end
	return entry[3]
end
