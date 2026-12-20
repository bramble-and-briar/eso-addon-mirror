local ChronoglerTablet={[6771]=1,[141719]=2,[141720]=3,[141721]=4,[141722]=5,[141723]=6,[141724]=7,[141725]=8,[141726]=9,[141728]=11,[141727]=10,[141729]=12}
local AncestralTombRubbing={[114287]=1,[114288]=2,[114289]=3,[114298]=4,[114299]=5,[114300]=6,[114301]=7,[114302]=8,[114303]=9,[114304]=10,[114305]=11,[114306]=12,[114307]=13,[114308]=14,[114309]=15,[114310]=16,[114311]=17,[114312]=18,[114313]=19,[114314]=20,[114315]=21,[114316]=22,[114317]=23,[114318]=24,[114319]=25,[114320]=26,[114321]=27,[114322]=28,[114323]=29,[114324]=30}
local WrothgarRelics={[64578]=1,[64579]=2,[64580]=3,[64581]=4,[64582]=5,[64583]=6,[64584]=7,[64586]=8,[64587]=9,[64585]=10,[64589]=13,[64590]=14,[64591]=15,[64592]=16,[64594]=17,[64588]=18,[64593]=19,[64595]=20}
local RelicsOfSummerset={[133605]=1,[133606]=2,[133607]=3,[133608]=4,[133609]=5,[133610]=6,[133611]=7,[133612]=8,[133613]=9,[133614]=10,[133615]=11,[133616]=12,[133617]=13,[133618]=14,[133619]=15,[133620]=16,[133621]=17,[133622]=18,[133623]=19,[133624]=20}
local MuralMenderFragments={
[147519]=2,--Riverhold Fragment
[147520]=3,
[147521]=4,--Khenarthia
[147522]=5,--Dune
[147523]=6,--Verkarth
[147524]=7,--Merivale
[147525]=8,
[147526]=9,--Alabaster
[147527]=10,--Senchal
[147528]=11,
[147529]=12,
[147530]=13,
[147531]=14,
[147532]=15,
[147533]=16,
}
local PiecesOfHistory={
[7070]=1,	--Nishozo
[151942]=2,	--Amaffi
[151943]=3,	--Oranu
[153466]=4,	--Magpie
[153467]=5,	--Bufasa
[153468]=6,	--Seleiz
[153469]=7,	--Hiijar
[153470]=8,	--Grastia
[153471]=9,	--Dancer
[153472]=10,--Farro
[153473]=11,--Kesta
[153474]=12,--Jarro
}

local PrecursorItems = {
[129900]=1,	--Left arm
[129901]=2,	--Right arm
[129902]=3,	--Left leg
[129903]=4,	--Right leg
[129904]=5,	--Pelvis
[129905]=6,	--Chestpiece
[129906]=7,	--Spine
[129907]=8,	--Left hand
[129908]=9,	--Right hand
[129909]=10,--Dynamo
[129910]=11,--Calculus
[129911]=12,--Introspection
[129912]=13,--Reason
[129913]=14,--Staff
}

local Instruments={
[156666]=2,	--Lute of Blue Longing
[156797]=3,	--Chime of the Endless
[156798]=4,	--Tenderclaw
[156799]=5,	--Shadow of Rahjin
[156800]=6,	--Lilytongue
[156801]=7, --Sky talker
[156802]=8,	--Long Fire
[156803]=9,	--Hightmourn Dizi
[156804]=10,	--Jarlsbane
[156805]=11,	--King Thunder
[156806]=12,	--Jahar Fuso'ja
[156807]=13,	--Pan Flute of Morachellis
[156808]=14,	--Reman War Drum
[160510]=15,	--Ateian Fife
[160511]=16,	--Shiek-of-Silk
[160512]=17,	--Kothringi Leviathan Bugle
[160514]=18,	--Lodestone
[160515]=19,	--Dozzen Talharpa
}

local MiningSampleCollector={[7373]=1,[7375]=2,[7377]=3,[7385]=4,[7379]=5}


-- achevementId -> trophy table
MP.TrophyTables = {
	[1250] = WrothgarRelics,
	[1712] = AncestralTombRubbing,
	[1958] = PrecursorItems,
	[2099] = RelicsOfSummerset,
	[2320] = ChronoglerTablet,
	[2463] = MuralMenderFragments,
	[2534] = PiecesOfHistory,
	[2669] = Instruments,
	[2759] = MiningSampleCollector,
}