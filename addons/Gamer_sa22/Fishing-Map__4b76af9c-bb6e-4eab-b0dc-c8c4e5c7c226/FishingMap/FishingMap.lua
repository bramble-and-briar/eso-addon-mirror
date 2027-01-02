local LMP = LibMapPins
local GPTF = LibGamepadTooltipFilters
local AddonName="FishingMap"
local VisualName="Fishing Map"
local Localization={
	en={Lake="Lake",Foul="Foul",River="River",Salt="Salt",Oily="Oily",Mystic="Mystic"},
	de={Lake="Seewasser",Foul="Brackwasser",River="Flusswasser",Salt="Salzwasser",Oily="Ölwasser",Mystic="Mythenwasser"},
	es={Lake="Lago",Foul="Sucia",River="Río",Salt="Salada",Oily="Aceitos",Mystic="Mística"},
	fr={Lake="Lac",Foul="Sale",River="Rivière",Salt="Mer",Salt2="Salée",Oily="Huile",Mystic="Mystique"},
	jp={Lake="湖",Foul="汚水",River="川",Salt="塩",Oily="油",Mystic="秘術"},
	ru={Lake="озерная вода",Foul="сточная вода",River="речная вода",Salt="морская вода",Oily="маслянистая вода",Mystic="мистическая вода"},
	zh={Lake="湖泊",Foul="脏水",Foul2="污秽",River="河流",Salt="咸水",Oily="油污",Mystic="神秘"},
	
	br={Lake="Lago",Foul="Sujo",River="Rio",Salt="Sal",Oily="Óleo",Mystic="Místico"},
	ua={Lake="Озерна",Foul="Стічна",River="Річкова",Salt="Морська",Oily="Масляниста",Mystic="Містична"},
	it={Lake="Lago",Foul="Acqua Sporca",River="Fiume",Salt="Mare",Oily="Oleosa",Mystic="Mistico"},
	}
local LocalizationFishingHole={	
	en={Salt="Saltwater Fishing Hole",Lake="Lake Fishing Hole",River="River Fishing Hole",Foul="Foul Fishing Hole",NewLife="New Life Fishing Hole",Oily="Oily Fishing Hole",Mystic="Mystic Fishing Hole",AbysFoul="Foul Abyssal Fishing Hole",},
	de={Salt="Fischgrund (Salzwasser)^m",Lake="Fischgrund (Seewasser)^m",River="Fischgrund (Flusswasser)^m",Foul="Fischgrund (Brackwasser)^m",NewLife="Neujahrsfest-Fischgrund^m",Oily="Fischgrund (Ölwasser)^m",Mystic="Fischgrund (Mythenwasser)^m",AbysFoul="abgründiger Fischgrund (Brackwasser)^m",},
	es={Salt="lugar de pesca de agua salada^m",Lake="lugar de pesca de lago^m",River="lugar de pesca de río^m",Foul="lugar de pesca de agua sucia^m",NewLife="lugar de pesca de la Nueva Vida^m",Oily="lugar de pesca aceitoso^m",Mystic="lugar de pesca místico^m",AbysFoul="lugar de pesca abisal de agua sucia^m",},
	fr={Salt="trou de pêche d'eau de mer^m",Lake="trou de pêche lacustre^m",River="trou de pêche de rivière^m",Foul="trou de pêche sale^m",NewLife="trou de pêche de la Nouvelle vie^m",Oily="trou de pêche huileux^m",Mystic="trou de pêche mystique^m",AbysFoul="trou de pêche sale abyssal",},
	jp={Salt="塩水の釣り穴",Lake="湖の釣り穴",River="川の釣り穴",Foul="汚水の釣り穴",NewLife="ニュー・ライフの釣り穴",Oily="油の釣り穴",Mystic="秘術の釣り穴",AbysFoul="深淵の汚水の釣り穴",},
	ru={Salt="Место для рыбалки на море",Lake="Место для рыбалки на озере",River="Место для рыбалки на реке",Foul="Место для рыбалки в сточной воде",NewLife="Место для рыбалки на Празднике Новой жизни",Oily="Место для рыбалки (маслянистая вода)",Mystic="Место для рыбалки (мистическая вода)",AbysFoul="Место для рыбалки в сточной воде (бездонное море)",},
	zh={Salt="咸水钓鱼点",Lake="湖泊钓鱼点",River="河流钓鱼点",Foul="脏水钓鱼点",NewLife="新生钓鱼点",Oily="油污钓鱼点",Mystic="神秘商人钓鱼点",AbysFoul="污秽深渊钓鱼点",},
}
local lang=GetCVar("language.2") if not Localization[lang] then lang="en" end
local function Loc(string)
	return Localization[lang][string] or Localization[lang]["en"] or string
end

local SavedVars, SavedGlobal
local DefaultVars = 
{	
	["AllFish"] = false,
    ["ForceShowFish"]={[1]=0,[2]=0,[3]=0,[4]=0,},
	["FishingMap_Nodes"]=true,
	["fishIconSelected"]={[1]=1,[2]=1,[3]=1,[4]=1,[5]=1,},
	["pinsize"] = 20,
	["useCharacterSettings"] = false,
	["newlife"] = false,
}
local DefaultGlobal = {
	["accountWideProfile"] = DefaultVars,
}

local function GetFMSettings()
	if SavedVars.useCharacterSettings then
		return SavedVars
	else
		return SavedGlobal.accountWideProfile
	end
end

--Data base
local PinManager
local cordsDump = ""
local UpdatingMapPin=false
local lastLoc = ""
local devMode=false

local FishIcon={
	[1]={--Foul
		"/esoui/art/icons/crafting_slaughterfish.dds",
		"/esoui/art/icons/crafting_fishing_caliginousbristleworm.dds",
		"/esoui/art/icons/crafting_fishing_illuminatedhalosaur.dds",
		},
	[2]={--River
		"/esoui/art/icons/crafting_fishing_river_betty.dds",	
		"/esoui/art/icons/crafting_fishing_salmon.dds",
		},
	[3]={--Lake
		"/esoui/art/icons/crafting_fishing_perch.dds",
		"/esoui/art/icons/crafting_fishing_shad.dds",
		},
	[4]={--Salt
		"/esoui/art/icons/crafting_fishing_merringar.dds",	
		"/esoui/art/icons/crafting_fishing_longfin.dds",		
		},
	[5]={--NewLife
		"/esoui/art/icons/achievement_newlifefestival_005.dds",	
		},
	}
local FishTypeToID = {
	Foul=1,
	River=2,
	Lake=3,
	Salt=4,
	Oily=1,--clockwork_base
	Mystic=4,--artaeum_base
	AbysFoul=1,
	NewLife=5,
}
local NumToFish={
    [1]="Foul",
	[2]="River",
	[3]="Lake",
	[4]="Salt",
}

local function FishNameToId(name)
	-- gets globalName
	local failed = true
	for globalName,locName in pairs(LocalizationFishingHole[lang]) do 
		if zo_strformat(SI_INTERACT_PROMPT_FORMAT_INTERACTABLE_NAME, locName) == name then
			name = globalName
			failed = false
			break
		end
	end	
	if failed then return "?" end
	return FishTypeToID[name]
end

local FishingZones={
	[3]=471,--Glenumbra
	[19]=472,--Stormhaven
	[20]=473,--Rivenspire
	[41]=477,--Stonefalls
	[57]=478,--Deshaan
	[58]=486,--Malabal Tor
	[92]=475,--Bangkorai
	[101]=480,--Eastmarch
	[103]=481,--Rift
	[104]=474,--Alik'r Desert
	[108]=485,--Greenshade
	[117]=479,--Shadowfen
	[181]=489,--Cyrodiil
	[255]=490,--Coldhabour
	[381]=483,--Auridon
	[382]=487,--Reaper's March
	[383]=484,--Grahtwood
	[888]=916,--Carglorn
	[280]=493,--Bleakrock
	[534]=491,--Stros M'Kai
	[535]=491,--Betnikh
	[537]=492,--Khenarthi's Roost
	--DLC
	[584]=1186,--Imperial City
	[684]=1340,--Wrothgar
	[816]=1351,--Hew's Bane
	[823]=1431,--Gold Coast
	[849]=1882,--Vvardenfell
	[980]=2027,--Clockwork City
	[981]=2027,--Clockwork City Brass Fortress
	[1011]=2191,--Summerset
	[1027]=2240,--Arteum
	[726]=2295,--Murkmire
	[1086]=2412,--Northern Elsweyr
	[1133]=2566,--Southern Elsweyr
	[1160]=2655,--Greymoor: Western Skyrim
	[1161]=2655,--Greymoor: Blackreach: Greymoor Caverns
	[1207]=2861,--Markarth: The Reach
	[1208]=2861,--Markarth: Blackreach: Arkthzand Cavern
	[1261]=2981,--Blackwood
	[1286]=3144,--Deadlands
	[1318]=3269,--High Isle
	[1383]=3500,--Firesong
	[1414]=3636,--Necrom
	[1413]=3636,--Apocrypha
	[1443]=3948,--Gold Road
	[1502]=4404,--West/East Solstice
	[36]=4766,--Jerall
	u48_overland_base_west=4404,
	u48_overland_base_east=4460,
}
local ZoneIdToParentId={
[0]=0,[3]=3,[11]=347,[19]=19,[20]=20,[22]=104,[31]=382,[36]=36,[38]=92,[41]=41,[57]=57,[58]=58,[63]=57,[64]=103,[92]=92,[101]=101,[103]=103,[104]=104,[108]=108,[117]=117,[124]=383,[126]=383,[130]=20,[131]=58,[134]=117,[137]=108,[138]=58,[142]=19,
[144]=3,[146]=19,[148]=117,[159]=159,[162]=20,[166]=3,[168]=92,[169]=92,[176]=108,[181]=181,[189]=57,[190]=57,[191]=41,[200]=200,[201]=201,[203]=203,[207]=207,[209]=209,[212]=57,[213]=117,[214]=117,[216]=41,[217]=217,[218]=218,[219]=219,[222]=3,
[223]=3,[224]=20,[227]=92,[229]=92,[232]=117,[233]=117,[234]=117,[235]=117,[236]=117,[237]=104,[238]=104,[239]=104,[241]=41,[242]=41,[243]=41,[245]=41,[248]=57,[249]=57,[252]=57,[253]=57,[254]=57,[255]=57,[256]=3,[257]=103,[259]=103,[260]=101,
[261]=101,[262]=101,[263]=101,[264]=101,[265]=101,[266]=101,[267]=267,[268]=58,[269]=58,[270]=117,[271]=117,[272]=117,[273]=117,[274]=117,[275]=117,[280]=280,[281]=281,[283]=41,[284]=3,[287]=41,[288]=41,[289]=41,[290]=41,[291]=41,[296]=41,[306]=57,
[308]=104,[309]=3,[310]=3,[311]=3,[312]=3,[313]=3,[314]=3,[315]=19,[316]=19,[317]=19,[318]=19,[319]=19,[320]=19,[321]=20,[322]=20,[323]=20,[324]=20,[325]=20,[326]=20,[327]=104,[328]=104,[329]=104,[330]=104,[331]=104,[332]=104,[333]=92,[334]=92,
[335]=92,[336]=92,[337]=92,[338]=92,[339]=101,[341]=103,[347]=347,[353]=101,[359]=101,[360]=101,[361]=101,[362]=101,[363]=101,[364]=101,[365]=347,[367]=347,[369]=347,[370]=347,[371]=347,[372]=347,[374]=347,[378]=58,[379]=58,[380]=381,[381]=381,
[382]=382,[383]=383,[385]=385,[386]=41,[388]=381,[389]=383,[390]=381,[392]=381,[393]=381,[394]=381,[395]=381,[396]=381,[397]=381,[398]=381,[399]=381,[400]=381,[401]=381,[402]=103,[403]=103,[404]=103,[405]=57,[406]=57,[407]=57,[408]=57,[409]=57,
[410]=57,[411]=58,[412]=103,[413]=103,[414]=103,[415]=103,[416]=381,[417]=347,[418]=347,[419]=347,[420]=347,[421]=347,[422]=347,[424]=424,[426]=3,[430]=19,[431]=103,[434]=383,[435]=383,[438]=383,[439]=383,[440]=383,[442]=383,[444]=383,[447]=383,
[449]=101,[451]=382,[453]=382,[454]=382,[455]=382,[456]=382,[457]=382,[458]=382,[460]=382,[461]=382,[462]=382,[463]=382,[464]=382,[465]=382,[466]=382,[467]=382,[468]=58,[469]=58,[470]=58,[471]=58,[472]=58,[473]=58,[475]=383,[477]=383,[478]=383,
[480]=103,[481]=103,[482]=103,[484]=103,[485]=103,[486]=381,[487]=382,[492]=41,[493]=181,[494]=181,[495]=181,[496]=181,[497]=181,[499]=181,[500]=181,[501]=181,[502]=181,[503]=181,[504]=181,[505]=181,[506]=181,[507]=181,[508]=849,[509]=849,[510]=849,
[511]=181,[512]=512,[513]=513,[514]=514,[515]=515,[516]=849,[517]=726,[518]=726,[520]=1261,[525]=181,[526]=382,[527]=527,[531]=181,[532]=181,[533]=181,[534]=534,[535]=535,[537]=537,[539]=535,[542]=381,[547]=108,[548]=108,[549]=383,[552]=108,
[553]=108,[554]=108,[555]=108,[556]=108,[557]=347,[559]=108,[560]=103,[561]=108,[562]=382,[565]=382,[567]=567,[569]=104,[572]=572,[573]=573,[574]=574,[575]=108,[576]=108,[577]=108,[578]=108,[579]=108,[580]=108,[584]=181,[587]=20,[591]=20,[592]=20,
[594]=92,[595]=595,[596]=596,[628]=20,[635]=888,[636]=888,[637]=57,[638]=888,[639]=888,[640]=19,[641]=3,[642]=642,[643]=584,[676]=816,[677]=684,[678]=181,[681]=108,[684]=684,[688]=181,[689]=684,[691]=684,[692]=684,[693]=684,[694]=684,[695]=684,
[697]=684,[698]=684,[699]=684,[700]=684,[701]=684,[702]=684,[703]=684,[704]=684,[705]=684,[706]=684,[707]=684,[708]=684,[710]=684,[711]=684,[712]=684,[715]=684,[719]=719,[724]=684,[725]=382,[726]=726,[745]=41,[746]=381,[747]=383,[748]=108,[749]=58,
[750]=382,[751]=888,[752]=19,[753]=3,[754]=92,[755]=20,[756]=104,[757]=41,[758]=101,[759]=117,[760]=57,[761]=103,[763]=763,[764]=764,[765]=823,[766]=823,[767]=767,[769]=823,[770]=770,[771]=771,[773]=117,[780]=684,[808]=1160,[809]=809,[810]=381,
[811]=535,[814]=684,[816]=816,[817]=816,[821]=816,[823]=823,[824]=823,[825]=823,[826]=823,[827]=823,[828]=823,[829]=823,[831]=823,[832]=823,[833]=823,[834]=834,[836]=823,[837]=823,[841]=841,[842]=842,[843]=117,[844]=816,[845]=816,[848]=117,
[849]=849,[882]=383,[883]=888,[888]=888,[889]=888,[890]=888,[891]=888,[892]=888,[893]=888,[894]=888,[895]=888,[896]=888,[897]=888,[898]=888,[899]=888,[900]=888,[901]=888,[902]=888,[903]=888,[904]=888,[905]=888,[906]=888,[907]=888,[908]=888,
[909]=888,[910]=888,[911]=888,[913]=888,[914]=888,[915]=888,[916]=888,[918]=849,[919]=849,[920]=849,[921]=849,[922]=849,[923]=849,[924]=849,[925]=849,[926]=849,[927]=849,[928]=849,[929]=849,[930]=57,[931]=383,[932]=20,[933]=19,[934]=41,[935]=381,
[936]=3,[946]=849,[947]=849,[948]=849,[949]=849,[950]=849,[951]=849,[952]=849,[953]=849,[955]=849,[956]=849,[957]=849,[958]=849,[959]=849,[960]=849,[961]=849,[962]=849,[963]=849,[964]=849,[965]=849,[966]=849,[968]=849,[969]=849,[970]=849,[971]=849,
[972]=849,[973]=888,[974]=888,[975]=849,[977]=977,[980]=980,[981]=980,[982]=981,[983]=980,[985]=980,[986]=980,[989]=980,[991]=980,[992]=980,[993]=980,[996]=849,[999]=999,[1000]=981,[1007]=888,[1009]=92,[1010]=19,[1011]=1011,[1012]=381,[1013]=1011,
[1014]=1011,[1015]=1011,[1016]=1027,[1017]=1011,[1018]=1011,[1019]=1011,[1020]=1011,[1021]=1011,[1023]=1011,[1025]=1011,[1026]=1011,[1027]=1027,[1029]=1011,[1030]=1011,[1032]=1011,[1035]=1035,[1036]=1011,[1037]=1011,[1038]=1011,[1040]=1027,
[1044]=823,[1046]=1011,[1047]=1011,[1051]=1011,[1052]=382,[1055]=108,[1063]=1027,[1064]=103,[1066]=726,[1067]=726,[1069]=726,[1071]=726,[1072]=1072,[1073]=726,[1074]=41,[1075]=381,[1076]=3,[1077]=726,[1079]=726,[1080]=101,[1081]=823,[1082]=726,
[1083]=726,[1086]=1086,[1088]=1086,[1089]=1086,[1090]=1086,[1091]=1086,[1092]=1086,[1094]=1086,[1095]=1086,[1096]=1086,[1106]=1086,[1108]=726,[1109]=101,[1111]=1086,[1112]=1086,[1119]=1086,[1121]=1086,[1122]=1086,[1123]=383,[1125]=101,[1133]=1133,
[1134]=1133,[1135]=1133,[1137]=1133,[1138]=1133,[1139]=1133,[1146]=1133,[1148]=1133,[1152]=684,[1153]=92,[1154]=1086,[1155]=20,[1160]=1160,[1161]=1161,[1165]=1165,[1166]=1160,[1168]=1160,[1169]=1161,[1170]=1160,[1177]=1160,[1178]=1160,[1179]=1160,
[1186]=1160,[1187]=1161,[1191]=1191,[1193]=1133,[1195]=1160,[1196]=1160,[1197]=1161,[1201]=1160,[1207]=1207,[1208]=1208,[1209]=1207,[1210]=1207,[1220]=1161,[1221]=1160,[1227]=1207,[1228]=823,[1229]=57,[1238]=1261,[1239]=1261,[1246]=1261,[1248]=1261,
[1253]=1261,[1254]=1261,[1255]=1261,[1256]=1261,[1257]=1261,[1258]=1261,[1259]=1261,[1260]=1261,[1261]=1261,[1262]=19,[1263]=1261,[1265]=1160,[1267]=3,[1268]=1261,[1271]=823,[1272]=1261,[1275]=1261,[1276]=1261,[1277]=1261,[1280]=108,[1282]=1282,
[1283]=1283,[1284]=1282,[1285]=1286,[1286]=1286,[1289]=1289,[1290]=1286,[1291]=1286,[1293]=1282,[1294]=1286,[1295]=1286,[1296]=1261,[1297]=1286,[1298]=1286,[1300]=1300,[1301]=1011,[1302]=20,[1304]=1283,[1306]=58,[1307]=1261,[1311]=849,[1312]=849,
[1313]=1318,[1314]=1314,[1316]=1318,[1317]=1318,[1318]=1318,[1319]=1318,[1320]=1318,[1321]=1318,[1322]=1318,[1324]=1318,[1325]=1443,[1326]=1318,[1327]=1318,[1328]=1318,[1329]=1318,[1330]=1318,[1331]=1318,[1332]=1318,[1333]=1318,[1334]=1318,
[1335]=1318,[1336]=1318,[1337]=1318,[1338]=1318,[1342]=1283,[1343]=1286,[1344]=1318,[1345]=535,[1360]=1318,[1361]=1318,[1364]=1318,[1367]=1383,[1368]=1383,[1369]=1383,[1370]=1383,[1371]=1383,[1373]=1383,[1374]=1383,[1375]=1383,[1376]=1383,
[1377]=1383,[1378]=1318,[1379]=1383,[1381]=1383,[1382]=1318,[1383]=1383,[1385]=1383,[1387]=1383,[1389]=41,[1390]=103,[1391]=1391,[1392]=382,[1393]=1413,[1394]=1413,[1395]=1413,[1396]=1414,[1397]=1414,[1398]=1413,[1399]=1413,[1400]=1413,[1401]=1413,
[1402]=1414,[1403]=1414,[1404]=1414,[1405]=1414,[1406]=1414,[1407]=1414,[1408]=1414,[1409]=1413,[1410]=1413,[1411]=1413,[1412]=1414,[1413]=1413,[1414]=1414,[1415]=1414,[1416]=1413,[1417]=1413,[1420]=1413,[1421]=1413,[1422]=1414,[1423]=1414,
[1424]=1413,[1425]=1414,[1427]=1414,[1429]=381,[1432]=1318,[1434]=1414,[1435]=1435,[1436]=1413,[1437]=981,[1439]=1439,[1440]=1443,[1441]=1413,[1442]=1443,[1443]=1443,[1444]=1443,[1445]=1443,[1446]=1443,[1447]=1443,[1448]=1443,[1449]=1443,
[1453]=1443,[1454]=1443,[1455]=1443,[1456]=1443,[1457]=1011,[1458]=1413,[1459]=1443,[1460]=1443,[1462]=1443,[1463]=267,[1464]=1443,[1465]=1443,[1466]=1443,[1467]=1443,[1470]=1207,[1471]=684,[1472]=1383,[1474]=1413,[1475]=1475,[1478]=1443,
[1481]=726,[1482]=1443,[1483]=1318,[1484]=104,[1485]=1318,[1487]=1133,[1488]=1186,[1495]=1443,[1496]=1443,[1497]=816,[1498]=1011,[1499]=1086,[1500]=1161,[1501]=103,[1502]=1502,[1504]=181,[1505]=20,[1506]=20,[1508]=1508,[1509]=1502,[1510]=1510,
[1511]=1502,[1512]=1502,[1513]=1502,[1514]=1502,[1516]=1502,[1518]=1502,[1520]=1502,[1521]=1502,[1522]=1502,[1524]=1502,[1526]=1502,[1527]=1502,[1528]=1502,[1529]=1502,[1530]=1502,[1531]=1502,[1532]=1502,[1533]=1533,[1536]=3,[1537]=1502,
[1538]=19,[1547]=1443,[1548]=1502,[1551]=1502,[1552]=1502,[1553]=1502,[1554]=1261,[1555]=1502,[1557]=888,[1559]=1283,[1561]=1443,[1562]=1559,[1563]=1559,[1564]=1559,[1565]=1559,[1568]=1559,[1569]=534,[1570]=823,[1574]=3,[1575]=3,[1577]=3,
[1578]=3,[1579]=1579,[1583]=1583,[1592]=108,[1593]=382,[1597]=1207,[1610]=1261,
}
 -- used to refresh pins when getting a new fish              
local FishingAchievements={[471]=true,[472]=true,[473]=true,[474]=true,[475]=true,[477]=true,[478]=true,[479]=true,[480]=true,[481]=true,[483]=true,[484]=true,[485]=true,[486]=true,[487]=true,[489]=true,[490]=true,[491]=true,[492]=true,[493]=true,[916]=true,[1186]=true,[1339]=true,[1340]=true,[1351]=true,[1431]=true,[1882]=true,[2191]=true,[2240]=true,[2295]=true,[2412]=true,[2566]=true,[2655]=true,[2861]=true,[2981]=true,[3144]=true,[3269]=true,[3500]=true,[3636]=true,[3948]=true,[4404]=true,[4460]=true,[4691]=true,[4766]=true}
local FishingLangFix={
	[3500]={[4]=4},
	[2655]={[5]=4},
	[2295]={[8]=2,[9]=4,[10]=1},
	[472]={[1]=1},
	[2027]={[8]=1},
} 
local FishingPinData={name="FishingMap_Nodes",done=false,pin={},maxDistance=0.05,level=101,texture="/esoui/art/icons/achievements_indexicon_fishing_up.dds",k=1.25,}
local function GetFishingAchievement(subzone)
	if GetFMSettings().AllFish then return {[1]=true,[2]=true,[3]=true,[4]=true,[5]=true} end
	local zoneId = GetZoneId(GetCurrentMapZoneIndex())
	local id=FishingZones[subzone] or FishingZones[zoneId] or FishingZones[ZoneIdToParentId[zoneId] ]
	if id then
		local LangFix=FishingLangFix[id]
		local total={
			Foul=GetFMSettings().ForceShowFish[1],
			River=GetFMSettings().ForceShowFish[2],
			Lake=GetFMSettings().ForceShowFish[3],
			Salt=GetFMSettings().ForceShowFish[4],
			Oily=0,Mystic=0,Foul2=0,Salt2=0}
		for i=1,GetAchievementNumCriteria(id) do
			local AchName,a,b=GetAchievementCriterion(id,i)
			if LangFix and LangFix[i] then
				total[NumToFish[LangFix[i] ] ]=total[NumToFish[LangFix[i] ] ]+b-a
			else
				for water in pairs(total) do
					if string.match(AchName:lower(),Loc(water):lower()) then
						total[water]=total[water]+b-a
					end
				end
			end
		end
		total.Salt=total.Salt+total.Mystic+total.Salt2 total.Foul=total.Foul+total.Oily+total.Foul2 total.River=total.River		
		return {[1]=total.Foul>0,[2]=total.River>0,[3]=total.Lake>0,[4]=total.Salt>0,[5]=GetFMSettings().newlife}
	end
	return false
end

local currentLoadingCoroutine = nil
local currentLoadingMap = ""

-- Helper to stop any existing loading process
local function AbortPinLoading()
    EVENT_MANAGER:UnregisterForUpdate(AddonName .. "_PinLoader")
    currentLoadingCoroutine = nil
end
-- Cheap to Run Create Pin that does only what I need
local function customCreatePin(pinType, pinTag, xLoc, yLoc)
    local pin, pinKey = PinManager:AcquireObject()
    pin:SetData(pinType, pinTag)
    pin:SetOriginalPosition(xLoc, yLoc)
    pin:SetLocation(xLoc, yLoc)
        
    local customPinData = PinManager.customPins[pinType]
    if customPinData then
        PinManager:MapPinLookupToPinKey(customPinData.pinTypeString, pinType, pinTag, pinKey)
    end
end
--Callbacks
local function MapPinAddCallback()
    if GetMapType() > MAPTYPE_ZONE or not PinManager:IsCustomPinEnabled(FishingPinData.id) then return end
    local subzone = GetMapTileTexture():match("[^\\/]+$"):lower():gsub("%.dds$", ""):gsub("_[0-9]+$", "")
    -- check if were adding pins, if same map exit, othewise stop loading old pins so we can add new
    if currentLoadingCoroutine ~= nil then
        if currentLoadingMap == subzone then return end
        AbortPinLoading()
    end
    currentLoadingMap = subzone

	local workQueue = {}
    local subzonesToProcess = {}

	--Add the map we want target 
    if subzone == "u48_overland_base" then
        table.insert(subzonesToProcess, "u48_overland_base_east")
        table.insert(subzonesToProcess, "u48_overland_base_west")
    else
        table.insert(subzonesToProcess, subzone)
    end

	-- Process's Subzones
	-- Get data from FishingMap_Nodes and checks if we need to show the data
	-- Add data(pins) to workQueue so we have 1 big table to process
    for _, name in ipairs(subzonesToProcess) do
        local mapData = FishingMapNodes[name]
        local achStatus = GetFishingAchievement(name)
        if mapData and achStatus then
			for i = 1, #mapData do
				local pinData = mapData[i]
				if achStatus[pinData[3]] then
					workQueue[#workQueue+1] = pinData
				end
			end
        end
    end
	local pinIndex = 1
	local frameBudget = 0.005

    currentLoadingCoroutine = function()
        local startTime = GetGameTimeSeconds()
        while pinIndex <= #workQueue do
			local pinData = workQueue[pinIndex]
			FishingPinData.texture = FishIcon[pinData[3]][GetFMSettings().fishIconSelected[pinData[3]]]
			customCreatePin(FishingPinData.id, {[1]=pinData[3]}, pinData[1], pinData[2])
			pinIndex = pinIndex + 1
			if pinIndex % 10 == 0 then
				if (GetGameTimeSeconds() - startTime) > frameBudget then
					return
				end
			end
		end
        AbortPinLoading()
    end

    -- Start Coroutine
    EVENT_MANAGER:RegisterForUpdate(AddonName .. "_PinLoader", 0, function()
        if currentLoadingCoroutine then
            currentLoadingCoroutine()
        else
            AbortPinLoading()
        end
    end)
end

local function GetToolTipText()
return zo_iconFormat(FishIcon[1][GetFMSettings().fishIconSelected[1]],35,35).." "..Loc("Foul").."\n"
	 ..zo_iconFormat(FishIcon[2][GetFMSettings().fishIconSelected[2]],35,35).." "..Loc("River").."\n"
	 ..zo_iconFormat(FishIcon[3][GetFMSettings().fishIconSelected[3]],35,35).." "..Loc("Lake").."\n"
	 ..zo_iconFormat(FishIcon[4][GetFMSettings().fishIconSelected[4]],35,35).." "..Loc("Salt").."\n"
	 ..zo_iconFormat(FishIcon[5][GetFMSettings().fishIconSelected[5]],35,35).." "..Loc("NewLife")
end
local function updatePinSize(n)
	GetFMSettings().pinsize=n
	if ZO_MapPin.PIN_DATA[FishingPinData.id] and FishingPinData.k then ZO_MapPin.PIN_DATA[FishingPinData.id].size=n*FishingPinData.k end
	PinManager:RefreshCustomPins(FishingPinData.id)
end

local PinTooltipCreator={
	tooltip=1,
	creator=function(pin)
		local _, pinTag=pin:GetPinTypeAndTag()
		local name,icon
		icon=FishIcon[pinTag[1]][GetFMSettings().fishIconSelected[pinTag[1]]]
		name="X: "..pin.normalizedX.." Y: "..pin.normalizedY.." ID: "..pinTag[1]
		if IsInGamepadPreferredMode() or IsConsoleUI() then
			ZO_MapLocationTooltip_Gamepad:LayoutIconStringLine(ZO_MapLocationTooltip_Gamepad.tooltip, icon, zo_strformat("<<1>>", name), ZO_MapLocationTooltip_Gamepad.tooltip:GetStyle("mapLocationTooltipWayshrineHeader"))
		else
			InformationTooltip:AddLine(zo_strformat("<<1>> <<2>>",zo_iconFormat(icon,24,24), name), "ZoFontGameOutline", ZO_SELECTED_TEXT:UnpackRGB())
		end
	end
}

local function logCords(n,subzone,cords)
		if n == "?" then 
			CHAT_ROUTER:AddSystemMessage("No Fishing hole detected")
			return
		end
		if lastLoc ~= subzone then
			if lastLoc ~= "" then cordsDump = cordsDump .. "},"end
			cordsDump = cordsDump.. subzone .. "={"
			lastLoc = subzone				
		end
		cordsDump = cordsDump .. "{"..cords..","..n.."},"		
		CHAT_ROUTER:AddSystemMessage("Logged")
	end
	local function SolsticeCheck(x,y)
		local pointA = {["x"]=.466,["y"]=.270}
		local pointB = {["x"]=.666,["y"]=.793}
		local dire = (x-pointA.x)*(pointB.y-pointA.y)-(y-pointA.y)*(pointB.x-pointA.x)
		if dire<0 then return "u48_overland_base_west" else return "u48_overland_base_east" end
	end
	local function getFishingHoleInfo(x,y)
		local subzone = GetMapTileTexture():match("[^\\/]+$"):lower():gsub("%.dds$", ""):gsub("_[0-9]+$", "")		
		local xStr = string.gsub(math.floor(x*1000)/1000, "^0%.", ".")
		local yStr = string.gsub(math.floor(y*1000)/1000, "^0%.", ".")
		local cords = xStr..","..yStr
		if subzone == "u48_overland_base" then subzone = SolsticeCheck(xStr,yStr) end
	return subzone, cords
	end

local function SettingsMenu()
	local LHAS = LibHarvensAddonSettings
	if LHAS == nil then return end
   local options = {
        allowDefaults = false, 
        allowRefresh = true, 
       -- defaultsFunction = function() 
        --    CHAT_ROUTER:AddSystemMessage("Fishing Map settign have been reset to Default")
       -- end,
    }
    local settings = LHAS:AddAddon(VisualName,options)
    if not settings then return end
	
	settings:AddSetting({
        type = LHAS.ST_LABEL,
        label = "Go To \n Map -> Options -> Filters \n To Turn On & Off",
    })

	--Slider to Adjust Pin Size
    settings:AddSetting({
        type = LHAS.ST_SLIDER,
        label = "Pin Size \n Small <- -> Large",
		tooltip = "Default: "..DefaultVars.pinsize,
		default = DefaultVars.pinsize, 
        setFunction = function(value)
           updatePinSize(value)
        end,
        getFunction = function()
            return GetFMSettings().pinsize
        end,
        min = 16,
        max = 40,
        step = 1
    })	
	local section = {
        type = LHAS.ST_SECTION,
        label = "Icon Change",
    }
    settings:AddSetting(section)
	for i = 1, 4 do	
		settings:AddSetting({
			type = LHAS.ST_ICONPICKER,
			label = Loc(NumToFish[i]),
			items = FishIcon[i],		
			getFunction = function()
				return GetFMSettings().fishIconSelected[i]
			end,
			setFunction = function(combobox, index, item)
				GetFMSettings().fishIconSelected[i]=index
				PinManager:RefreshCustomPins(FishingPinData.id)
			end,
			default = DefaultVars.fishIconSelected[i],
		})
	end
	settings:AddSetting({
        type = LHAS.ST_SECTION,
        label = "Force Show Fish",
    })
	settings:AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Show All Fish", 
		tooltip = "When Off will only show fish you need to collect.",
		default = DefaultVars.AllFish, 
        setFunction = function(value)
           GetFMSettings().AllFish = value
		   PinManager:RefreshCustomPins(FishingPinData.id)
        end,
        getFunction = function()
            return GetFMSettings().AllFish
        end,
    })
	
	for i = 1, 4 do
		local function boolToNumber(bool)
			 if bool then return 1 else return 0 end
		end
		settings:AddSetting({
			type = LHAS.ST_CHECKBOX,
			label = "Force Show "..Loc(NumToFish[i]), 
			tooltip = "Turn on when you want to see the fish on the map even if you have it done",
			default = false, 
			setFunction = function(value)	
			   GetFMSettings().ForceShowFish[i] = boolToNumber(value)
			   PinManager:RefreshCustomPins(FishingPinData.id)
			end,
			getFunction = function()
				return GetFMSettings().ForceShowFish[i]==1
			end,
			disable = function() return GetFMSettings().AllFish end,
		})
	end
	settings:AddSetting({
			type = LHAS.ST_CHECKBOX,
			label = "Show "..LocalizationFishingHole[lang].NewLife, 
			default = DefaultVars.newlife, 
			setFunction = function(value)	
			   GetFMSettings().newlife = value
			   PinManager:RefreshCustomPins(FishingPinData.id)
			end,
			getFunction = function()
				return GetFMSettings().newlife
			end,
	})
	settings:AddSetting({
        type = LHAS.ST_SECTION,
        label = "Logging / Report",
    })
	settings:AddSetting({
            type = LHAS.ST_BUTTON,
            label = "LOG Fishing Hole",
            tooltip = "Log Hole",
            buttonText = "LOG",
            clickHandler = function(control, button)
				local action, interactableName = GetGameCameraInteractableActionInfo()
				interactableName = FishNameToId(interactableName)
				local x,y=GetMapPlayerPosition("player")
				local subzone, cords = getFishingHoleInfo(x,y)
				CHAT_ROUTER:AddSystemMessage(subzone .. "={{"..cords..","..interactableName.."}},")
				logCords(interactableName,subzone,cords)
			end,
        })
	settings:AddSetting({
        type = LHAS.ST_LABEL,
        label = "Found a Missing Fishing Hole? \nStand in the Middle of it \n and type '/fmloc 1' in chat to Log it.",
    })

	settings:AddSetting({
            type = LHAS.ST_BUTTON,
            label = "Submit Logged",
            tooltip = "Open link then click submit \n Type '/fmclear' in chat to clear logged holes",
            buttonText = "Open URL",
            clickHandler = function(control, button)
                RequestOpenUnsafeURL("https://docs.google.com/forms/d/e/1FAIpQLSczE1-xzjbFgRrXSMdMBxZuQgM2eGnBUpiOFvqB8Hve-MfEfA/viewform?usp=pp_url&entry.550722213=" ..cordsDump.."},")
            end,
        })
	
	settings:AddSetting({
        type = LHAS.ST_BUTTON,
        label = "Submit Feedback / Request",
		tooltip = "link to a form where you can leave feedback or even leave a request",
		buttonText = "Open URL",
		clickHandler = function(control, button)
			RequestOpenUnsafeURL("https://docs.google.com/forms/d/e/1FAIpQLScYWtcIJmjn0ZUrjsvpB5rwA5AlsLvasHUIcKqzIYcogo9vjQ/viewform?usp=pp_url&entry.550722213="..VisualName)
		end,
	})
	
end

local function SetUpSlashCommands()
	SLASH_COMMANDS["/fmpinsize"]=function(n)	
		n=tonumber(n)		
		if n and n>=16 and n<=40 then
			updatePinSize(n)
		else
			CHAT_ROUTER:AddSystemMessage("/fmpinsize {Number} \n Number = 16 to 40")
		end
	end
	
	SLASH_COMMANDS["/fmclear"]=function()
		cordsDump = ""
		lastLoc = ""
		CHAT_ROUTER:AddSystemMessage("logged fishingSpots cleared")
	end
	--saves the cord it given by "/fmloc #" and "/fmwploc #"
	
	SLASH_COMMANDS["/fmloc"]=function(n)
		local action, interactableName = GetGameCameraInteractableActionInfo()
		interactableName = FishNameToId(interactableName)
		local x,y=GetMapPlayerPosition("player")
	    local subzone, cords = getFishingHoleInfo(x,y)
		CHAT_ROUTER:AddSystemMessage(subzone .. "={{"..cords..","..interactableName.."}},")
		n=tonumber(n)	
		if n then
			logCords(interactableName,subzone,cords)
		end
	end
		
	SLASH_COMMANDS["/fmwploc"]=function(n)
		local x, y = GetMapPlayerWaypoint()
		local subzone, cords = getFishingHoleInfo(x,y)
		if not n then n="" end
		CHAT_ROUTER:AddSystemMessage(subzone .. "={{" .. cords .. ","..n.."},}")
		n=tonumber(n)	
		if n and n>=1 and n<=4 then
			logCords(n,subzone,cords)
		end
	end
	SLASH_COMMANDS["/fmnewlife"]=function(n)
		GetFMSettings().newlife = not GetFMSettings().newlife
		 PinManager:RefreshCustomPins(FishingPinData.id)
		
	end
	SLASH_COMMANDS["/fmsubmit"]=function()
		RequestOpenUnsafeURL("https://docs.google.com/forms/d/e/1FAIpQLSczE1-xzjbFgRrXSMdMBxZuQgM2eGnBUpiOFvqB8Hve-MfEfA/viewform?usp=pp_url&entry.550722213=" ..cordsDump.."},")
	end
	SLASH_COMMANDS["/fmreport"]=function()
		RequestOpenUnsafeURL("https://docs.google.com/forms/d/e/1FAIpQLScYWtcIJmjn0ZUrjsvpB5rwA5AlsLvasHUIcKqzIYcogo9vjQ/viewform?usp=pp_url&entry.550722213="..VisualName)
	end
	SLASH_COMMANDS["/fmdev"]=function(n)
		if devMode==false then
			ZO_MapPin.TOOLTIP_CREATORS[FishingPinData.id]=PinTooltipCreator
			devMode = true
		end
	end
end

local function OnAchievementUpdate(achievementId,link)
	local function RefreshPins(name)
		EVENT_MANAGER:RegisterForUpdate("CallLater_"..name, 1000,
		function()
			EVENT_MANAGER:UnregisterForUpdate("CallLater_"..name)
			PinManager:RefreshCustomPins(name)
		end)
	end
	if FishingAchievements[achievementId] and GetFMSettings().FishingMap_Nodes then
		RefreshPins(FishingPinData.id)
	end
end
local function RegisterEvents()
	EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_ACHIEVEMENT_UPDATED,function(_,achievementId,link) OnAchievementUpdate(achievementId)end)
	EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_ACHIEVEMENT_AWARDED,function(_,_,_,achievementId,link) OnAchievementUpdate(achievementId)end)
end

local function OnLoad(eventCode,addonName)
	if addonName ~= AddonName then return end
	EVENT_MANAGER:UnregisterForEvent(AddonName,EVENT_ADD_ON_LOADED)
	local serverName = GetWorldName()
	SavedGlobal = ZO_SavedVars:NewAccountWide("FishingMapSavedVariables", 1, serverName, DefaultGlobal)
	SavedVars = ZO_SavedVars:NewCharacterIdSettings("FishingMapSavedVariables",1, serverName, SavedGlobal.accountWideProfile) 	
	PinManager=ZO_WorldMap_GetPinManager()
	SettingsMenu()
	RegisterEvents()
	
	FishingPinData.size = FishingPinData.size or GetFMSettings().pinsize*FishingPinData.k
	FishingPinData.id = LMP:AddPinType(FishingPinData.name,function() MapPinAddCallback() end,nil,FishingPinData)
	--pin filter--
	local icon = zo_iconFormat(FishingPinData.def_texture or FishingPinData.texture or "", 24, 24)
    local label = icon .. " Fishing Holes"
	LMP:AddPinFilter(FishingPinData.id, label, false, GetFMSettings())	
	
	if GPTF then GPTF:AddTooltip(FishingPinData.id,GetToolTipText()) end	
	SetUpSlashCommands()
	
end
EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_ADD_ON_LOADED,OnLoad)
