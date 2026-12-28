local A=CZEncounterGuide
A.catalog={}
A.byKey={}
-- Original index based on public game facts; the game activity API supplements it.
local function entry(key, kind, id, en, zh)
    local v={key=key, kind=kind, zoneId=id, name={en,zh or en}, bosses={}, sets={}, achievements={}, motifs={}}
    A.catalog[#A.catalog+1]=v
    A.byKey[key]=v
    return v
end
local function d(key,id,en,zh) return entry(key,"dungeon",id,en,zh) end
local function t(key,id,en,zh) return entry(key,"trial",id,en,zh) end
local function a(key,id,en,zh) return entry(key,"arena",id,en,zh) end
d("fg1",283,"Fungal Grotto I","真菌岩洞 I")
d("fg2",934,"Fungal Grotto II","真菌岩洞 II")
d("sp1",144,"Spindleclutch I","蛛丝之握洞穴 I")
d("sp2",936,"Spindleclutch II","蛛丝之握洞穴 II")
d("bc1",380,"Banished Cells I","放逐地牢 I")
d("bc2",935,"Banished Cells II","放逐地牢 II")
d("dc1",63,"Darkshade Caverns I","暗影洞穴 I")
d("dc2",930,"Darkshade Caverns II","暗影洞穴 II")
d("eh1",126,"Elden Hollow I","艾尔登洞穴 I")
d("eh2",931,"Elden Hollow II","艾尔登洞穴 II")
d("ws1",146,"Wayrest Sewers I","途歇城下水道 I")
d("ws2",933,"Wayrest Sewers II","途歇城下水道 II")
d("ch1",130,"Crypt of Hearts I","心灵地穴 I")
d("ch2",932,"Crypt of Hearts II","心灵地穴 II")
d("coa1",176,"City of Ash I","灰烬之城 I")
d("coa2",681,"City of Ash II","灰烬之城 II")
d("arx",148,"Arx Corinium","科林涅姆堡垒")
d("blackheart",38,"Blackheart Haven","黑心港口")
d("blessed",64,"Blessed Crucible","受佑熔炉")
d("direfrost",449,"Direfrost Keep","恐霜要塞")
d("selene",31,"Selene's Web","夕月之网")
d("tempest",131,"Tempest Island","风暴岛")
d("vault",11,"Vaults of Madness","疯狂密室")
d("volen",22,"Volenfell","沃伦费尔")
d("icp",678,"Imperial City Prison","帝都监狱")
d("wgt",688,"White-Gold Tower","白金塔")
d("cos",848,"Cradle of Shadows","暗影摇篮")
d("rom",843,"Ruins of Mazzatun","马扎顿遗迹")
d("brf",973,"Bloodroot Forge","血根熔炉")
d("fh",974,"Falkreath Hold","佛克瑞斯领地")
d("fl",1009,"Fang Lair","獠牙巢穴")
d("scp",1010,"Scalecaller Peak","唤鳞者之巅")
d("mhk",1052,"Moon Hunter Keep","月狩要塞")
d("mos",1055,"March of Sacrifices","献祭之境")
d("fr",1080,"Frostvault","冰霜宝库")
d("dom",1081,"Depths of Malatar","马拉塔深渊")
d("mgf",1122,"Moongrave Fane","月幕古庙")
d("lom",1123,"Lair of Maarselok","马尔塞洛克巢穴")
d("ice",1152,"Icereach","冰境")
d("ug",1153,"Unhallowed Grave","亵渎之墓")
d("sg",1197,"Stone Garden","石园")
d("ct",1201,"Castle Thorn","荆棘城堡")
d("bdv",1228,"Black Drake Villa","黑龙别墅")
d("cauldron",1229,"The Cauldron","大锅")
d("rp",1267,"Red Petal Bastion","红花堡垒")
d("tdc",1268,"The Dread Cellar","恐惧地窖")
d("sr",1302,"Shipwright's Regret","船匠的遗憾")
d("ci",1301,"Coral Aerie","珊瑚巢穴")
d("ed",1360,"Earthen Root Enclave","土根飞地")
d("gd",1361,"Graven Deep","墓穴深处")
d("bs",1389,"Bal Sunnar","巴尔桑纳")
d("sh",1390,"Scrivener's Hall","书记员大厅")
d("op",1470,"Oathsworn Pit","誓约深坑")
d("bv",1471,"Bedlam Veil","混乱帷幕")
d("er",1496,"Exiled Redoubt","流亡哨所")
d("ls",1497,"Lep Seclusa","莱普隐所")
d("nc",1551,"Naj-Caldeesh","Naj-Caldeesh")
d("bgf",1552,"Black Gem Foundry","黑宝石铸造厂")
-- Major new releases are added from the installed game's activity list as available.
t("aa",638,"Aetherian Archive","以太档案馆")
t("hrc",636,"Hel Ra Citadel","赫尔拉堡垒")
t("so",639,"Sanctum Ophidia","蛇之圣所")
t("mol",725,"Maw of Lorkhaj","洛卡吉之喉")
t("hof",975,"Halls of Fabrication","制造大厅")
t("as",1000,"Asylum Sanctorium","庇护圣所")
t("cr",1051,"Cloudrest","云栖城")
t("ss",1121,"Sunspire","太阳尖塔")
t("ka",1196,"Kyne's Aegis","凯恩之盾")
t("rg",1263,"Rockgrove","石林")
t("dsr",1344,"Dreadsail Reef","恐帆礁")
t("se",1427,"Sanity's Edge","理智边缘")
t("lc",1478,"Lucent Citadel","卢晶堡垒")
t("oc",1548,"Ossein Cage","Ossein Cage")
t("oo",1565,"Opulent Ordeal","Opulent Ordeal")
a("dsa",635,"Dragonstar Arena","龙星竞技场")
a("ma",677,"Maelstrom Arena","漩涡竞技场")
a("brp",1082,"Blackrose Prison","黑玫瑰监狱")
a("vh",1227,"Vateshran Hollows","瓦特什兰洞穴")
a("ia",1436,"Infinite Archive","无限档案馆")

d("nmw",nil,"Timeless Wallow","永恒泥潭 · 夜市")
d("nmg",nil,"Gossamer Crypt","蛛丝墓穴 · 夜市")
d("nmm",nil,"Mournful Catacomb","哀悼陵墓 · 夜市")
for _,key in ipairs({"nmg","nmm","nmw","oo"}) do A.byKey[key].singleDifficulty=true end
A.byKey.mos.solo={"Use solo rules for this variant. Warm Welcome doubles incoming enemy damage. Weary Submission halves Health, Magicka and Stamina recovery. Pulled Punches reduces your damage by 30%. Reserve resources for dodge and break free.","单人版按入口开启的词缀调整。Warm Welcome 使敌人伤害翻倍，Weary Submission 使生命、魔力、耐力恢复减半，Pulled Punches 使自身伤害降低 30%。预留翻滚和解控资源。四人版的分工与挑战旗不适用于此模式。"}
A.byKey.mhk.solo={"Warm Welcome doubles enemy damage. Revoke of Respite halves healing received. Alleviating Assault lets direct hits heal enemies at most once every three seconds. Favor sustained effects. Group assignments do not apply.","单人版按入口开启的词缀调整。Warm Welcome 使敌人伤害翻倍，Revoke of Respite 使受疗减半，Alleviating Assault 会让敌人受到直接伤害时回血，每三秒至多触发一次，优先持续伤害。四人版的分工与挑战旗不适用于此模式。"}
for _,v in ipairs(A.catalog) do
    local k=v.key
    v.shortCode={[k]=true,["v"..k]=true,["n"..k]=true}
end
for alt,k in pairs({vma="ma",vdsa="dsa",vbrp="brp",vvh="vh",vas2="as",vcr3="cr",vlchm="lc",vsshm="ss",vdsrhm="dsr",vrghm="rg",dreadcellar="tdc",vca="ci",vcahm="ci",vcoa2="coa2",vscalecaller="scp",vmos="mos",vcauldron="cauldron",vsg="sg"}) do A.byKey[k].shortCode[alt]=true end
