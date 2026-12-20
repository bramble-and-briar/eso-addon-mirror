--MapPins - The Elder Scrolls Online addon by Hoft, active support of art1ink and many players that helps with a new pins and localizations.
--Adds additional pins on your ingame map. Was made to work the fast as posible and with minimal memory usage.
--Supports CustomCompassPins, that can be installed separately.
--Apologize for the "one file" format. This was made to use all data and functions as local (stupid views of the author to safety and memory usage).
--Slash commands: /pinsize 16-40 - sets a size of the pins. /loc - receives current player map and coords. /loc2 - receives player waypoint coords.
--Full instruction how you can help to add new pins is here (ru, en version): https://forum.bandits-clan.ru/topic/75303-map-pins-collecting-data/?tab=comments#comment-1198876
--Thanks for help to: GaelicCat, Gamer1986PAN, Runs, Gandalf, Kibert, Bence, Daniel, Kelly, Danzio, demidaddy, Teva, Akotar, Zym, SuppeFuss165, remosito, Telmatoscopus and other players.

local AddonName="MapPins"
local Localization=MapPins_Localization or {}
local lang=GetCVar("language.2") if not Localization[lang] then lang="en" end
local function Loc(string)
	return Localization[lang][string] or Localization[lang]["en"] or string
end
--Data base
local Bosses
local function Load_Bosses()
Bosses={
u48_base_calindvalegardenspd={
{.557,.575,4471},--Brooding Infernium (Group Event)
{.452,.762,4472,1},--Stone Raiser
{.637,.824,4472,2},--Stone Gryphon
{.737,.449,4472,3},--Infested Lurcher
{.194,.519,4472,4},--Tender and the Ensnared Ogrim
},
u48_ssl_delve_base_1={{.504,.468,4260}},--Lector Fenworine
u46_base_lotwc={{.492,.609,4261}},--Riuzzan the Ravenous
u48_delve_sithis_crest_01={{.078,.305,4262}},--Whisper of the Sacred Stones
u46_base_cotp={
{.286,.764,4265,1},--Xerno and Paxinar the Overseer
{.32,.464,4265,2},--Feidhera
{.693,.768,4265,3},--The Festering Flesh
{.346,.124,4265,4},--King Kaalnorg
{.699,.416,4265,5},--Gob the Gluttonous
{.608,.284,4264}},--Defeat Captain Xiha (Group Event)
u46_base_sanguinehdlv={{.566,.635,4257}},--Vale of Revelry Explorer
u46_base_lostvillage={{.87,.32,4259}},--Tainted Leel Explorer
u46_carapacecaverns_base={{.347,.534,4258}},--Carapace Cavern Explorer
u42_leftwheal_ext2_base={--Gold Road Provided by art1ink
{.606,.815,4001,1},--Swarmkeeper Xvarcon
{.827,.498,4001,2},--Hrakkzur
{.314,.572,4001,3},--Zvartek the Weapon Master
{.071,.526,4001,4},--Klynklaynk
{.456,.123,4001,5},--Olashyn and Ranishyn
{.271,.622,4000}},--Yrrkkyyn (Group Event)
u42_silorn_base={
{.809,.453,4002},--Viikor Brazen Hoor (Group Event)
{.933,.323,4003,1},--Shaman Rezzutum and Bone-Breaker
{.688,.716,4003,2},--Bllodmane and Spitetooth
{.429,.757,4003,3},--Shepherd of the Doomed
{.111,.474,4003,4},--Juxheis the Dread
{.371,.219,4003,5}},--Galrok the Burning
u42_fyrelightcave_base={{.774,.707,3954}},--Fyrelight Cave Explorer
u42_base_haldain={{.729,.357,3955}},--Haldain Lumber Camp Explorer
u42_base_nonungalo={{.732,.461,3956}},--Nonungalo Explorer
u42_base_towerbelli={{.262,.661,3957}},--Fort Colovia Explorer
ui_maps_u42_varenswall_ext={{.62,.317,3958}},--Varen's Watch Explorer
u42_windcave_base={{.371,.501,3959}},--Legion's Rest Explorer
--Necrom Provided by art1ink.
u38_eggmine_base={{.513,.464,3620}},--Anchre Egg Mine Explorer
u38_camonnaruhn_base={{.587,.214,3621}},--Camonnaruhn Explorer
u38_quires_wind_base={{.25,.725,3622}},--Quires Wind Explorer
u38_disquiet_study_base={{.442,.628,3623}},--Disquiet Study Explore
u38_corpusclebight_01_base={{.520,.113,3624}},--Fathoms Drift Explorer
u38_corpusclebight_02_base={{.520,.113,3624}},--Fathoms Drift Explorer`
u38_apogee_wind_base={{.53,.795,3625}},--Apogee Explorer
u38_underweave_central_base={
{.498,.796,3659,1},--Caz'iunes the Executioner
{.371,.191,3659,2},--Creepclaw
{.593,.35,3657}},--All-Seeing Ky'zuu (Group Event)
u38_underweave_process02_base={--The Underweave Conqueror
{.327,.311,3659,3}},--Qacath the Silent
u38_underweave_heart_base={{.517,.847,3659,4}},--Kynreve Kev'ni
u38_underweave_process01_base={{.872,.736,3659,5}},--Loremaster Trigom
u38_gorne_main={--Gorne Conqueror
{.579,.126,3660,1},--Stupulag
{.154,.215,3660,2},--Zygiite
{.885,.593,3660,3},--Solenm
{.6,.68,3660,4},--Staxuira
{.121,.548,3660,5},--Keeag
{.567,.421,3658}},--Gorne Group Event
u36_galenisland_base={--Firesong Provided by art1ink.
{.493,.45,3548},--Preserver of Galen Hunter
{.138,.298,3548},--Preserver of Galen Hunter
{.486,.315,3548}},--Preserver of Galen Hunter
u36_embervine_base={{.252,.304,3489}},--Embervine Explorer
u36_lkh_base={{.583,.523,3490}},--Fauns' Thicket Explorer
--High Isle. Provided by art1ink.
u34_firepotcave_base={{.642,.476,3275}},--Esh'curnu the Bahemoth
u34_hauntedsepulcherint_base={{.353,.472,3277}},--Lord Leobet
u34_breakwatercave_base={{.104,.673,3276}},--Brineclaw
u34_shipwreckshoalsint_base={{.295,.832,3278}},--Reef Viper & Captine Ithala
u34_whalefall_cay_base={{.401,.303,3279}},--Jailer Mannick
u34_coralcliffsext_base={{.557,.718,3280}},--Madena Bracques
u34_ghosthaven_base={--Ghost Haven Bay Conqueror
{.478,.618,3282,3},--Captain Tuvacca
{.406,.466,3282,4},--Captain Marlay
{.484,.244,3282,5}},--Captain Fauvette
u34_ghosthavenext_base={--Ghost Haven Bay Conqueror & Ghost Haven Bay Group Event]
{.791,.518,3281},--Hadilid Broodmother
{.575,.203,3282,2},--Razor Fangs
{.672,.801,3282,1}},--Captain Altait
u34_tots_crypt_intt_base={{.51,.653,3283}},--The Crimson Mother (Crimson Coin Group Event)
u34_crimsoncoin_ext_base={
{.383,.631,3284,1},--Blighted Carapace
{.551,.334,3284,2},--Anya Mouz thr Unclean
{.694,.699,3284,3},--Chillspine
{.838,.478,3284,4},--Crimson Apprentice
{.691,.245,3284,5}},--Shambleback
--The Deadlands. Provided by art1ink.
u32_dreaded_refuge_int_base={{.501,.443,3135}},--The Brandfire Reformatory (Kynreeve Brosuroth)
u32_folly_delve_base={{.547,.451,3136}},--False Martyrs' Folly (Kurkron the Mangler)
u30_oblivion_portal_base={{.411,.217,3076},{.208,.599,3076},{.223,.43,3076},{.427,.454,3076},{.442,.549,3076},{.538,.485,3076},{.771,.555,3076},{.551,.706,3076},{.585,.294,3076}},--Atoll of Immolation
u30_oblivion_portal_tower_base={{.478,.574,3076}},
u30_oblivion_portal_boss_base={{.745,.493,3076}},
u32deadlandszone_base={{.234,.636,3197},{.465,.612,3197},{.786,.291,3197},{.619,.47,3197}},--Havocrel Spawn Locations
--Blackwood. Provided by art1ink.
u30_undertowcavern_base={{.501,.152,2971,1}},--Druvaakh the Smasher
u30_xanmeeroverlook_ext_base={{.516,.457,2971,2}},--Raj-Kall Ioraxeek
vaultdelve_int03_base={{.36,.653,2971,3}},--Karzikon the Razorsworn
arpeniah_base={{.166,.38,2971,4}},arpeniah2_base={{.163,.38,2971,4}},arpenial_base={{.163,.38,2971,4}},arpenial3_base={{.163,.38,2971,4}},--Shadow Knight Nassuphae
u30_bloodruncave_base={{.289,.648,2971,5}},--Tumma-Maxath
vunalk1_base={{.29,.427,2971,6}},vunalk2_base={{.29,.427,2971,6}},--Choking Vine
zhmain_base={--Zenithar's Abbey
{.354,.47,2997,1},--Grapnur the Crusher and Burthar Meatwise
{.205,.719,2997,2},--The Frigid Temptress
{.366,.174,2997,3},--Gloom-Tooth
{.546,.487,2997,4},--Arbitrator Tasellis
{.88,.535,2997,5}},--Fulciinius the Bone Miser
zhgroupevent_base={{.613,.518,2995}},--Ra'back the Trap Master
u30_silenthalls_ext01_base={--The Silent Halls
{.604,.348,2996,1},--Kao'kuul
{.328,.709,2996,2}},--The Silent Sentry
u30_silenthalls_int01_base={--The Silent Halls
{.229,.593,2996,3},--The Rootwhisperer
{.556,.178,2996,4}},--Vor'chul the Beastbreaker
u30_silenthalls_int02_base={--The Silent Halls
{.455,.756,2996,5},--Dread Irenan
{.623,.281,2994}},--Warlord Iaza
briarrockruins_ext_base={{.121,.583,2853,1,{167824,167526}}},
gloomreach_base={{.287,.513,2852}},gloomreach2_base={{.287,.513,2852}},gloomreach2b_base={{.287,.513,2852}},gloomreach2c_base={{.287,.513,2852}},gloomreach3_base={{.287,.513,2852}},gloomreach5_base={{.287,.513,2852}},
labyrinthian_base={{.812,.697,2717,1},{.842,.286,2717,2}},labyrinthianb_base={{.391,.572,2717,3},{.688,.408,2717,4},{.833,.598,2717,5},{.137,.516,2714}},
nchuthnkarst_base={{.099,.557,2718,1},{.379,.112,2718,2},{.616,.25,2718,3},{.623,.425,2718,4},{.34,.472,2718,5},{.774,.511,2715}},
frozencoast_base={{.715,.183,2641}},
dragonhome_base={{.351,.293,2640}},
chillwinddepths_base={{.44,.197,2639}},
shadowgreen_upper_base={{.304,.472,2643}},shadowgreen_lower_base={{.356,.484,2643,1,{160769,160733,160897,160878,160922,161122,161047}}},
thescraps_base={{.279,.606,2644,1,{160769,160733,160897,160878,160922,161122,161047}}},
midnightbarrow_base={{.631,.113,2642,1,{160769,160733,160897,160878,160922,161122,161047}}},
houseofembersoutside_base={{.457,.277,2557}},moonlitcove01_base={{.431,.42,2558}},moonlitcove02_base={{.431,.42,2558}},moonlitcove05_base={{.431,.42,2558}},
rimmennecropolis_base={{.09,.475,2441,1},{.91,.745,2441,2},{.8,.402,2441,3},{.106,.678,2441,4},{.491,.253,2441,5},{.5,.658,2444}},
orcrest_base={{.54,.641,2443,1},{.275,.787,2443,2},{.601,.425,2443,3},{.429,.437,2443,4},{.39,.573,2443,5},{.781,.292,2445}},
orcrest2_base={{.543,.644,2443,1},{.273,.787,2443,2},{.597,.424,2443,3},{.422,.438,2443,4},{.393,.568,2443,5},{.784,.289,2445}},
orcrestsewer_base={{.492,.49,2443,5,{149468,149511}}},
tombofserpents_base={{.506,.46,2399,1,{149552,149179,149325,149487,149094,149361}}},
abodeofignominy_base={{.175,.753,2396,1,{149552,149179,149325,149487,149094,149361}}},
predatorrise_base={{.566,.426,2397,1,{149552,149179,149325,149487,149094,149361}}},
desertwind_base={{.557,.18,2398,1,{149552,149179,149325,149487,149094,149361}}},desertwind2a_base={{.557,.18,2398,1,{149552,149179,149325,149487,149094,149361}}},thetangle_base={{.454,.624,2401,1,{149552,149179,149325,149487,149094,149361}}},thescab_base={{.475,.191,2400,1,{149552,149179,149325,149487,149094,149361}}},
ui_map_tsofeercavern01={{.778,.354,2286,1,{142439,142574,142297,142372,142643,142700}}},teethofsithis02b_base={{.53,.681,2287,1,{142742,142664,142397,142352,142559,142574}}},
kingshavenext_base={{.153,.423,2007,1}},etonnir_01_base={{.132,.772,2007,2}},archonsgrove_base={{.125,.581,2007,3}},torhamekhard_01_base={{.661,.16,2007,4}},torhamekhard_02_base={{.658,.158,2007,4}},wastencoraldale_base={{.61,.342,2007,5}},traitorsvault01_base={{.713,.767,2007,6}},
sunhold_base={{.418,.157,2095,1},{.65,.421,2182,1},{.805,.763,2182,2},{.439,.803,2182,3},{.596,.376,2182,5},{.453,.265,2182,4}},
sum_karnwasten_base={{.905,.732,2096,1},{.215,.458,2181,1},{.18,.678,2181,2},{.642,.816,2181,3},{.657,.512,2181,4},{.525,.604,2181,5}},
["aba-loria_base"]={{.752,.632,432,1}},
aldunz_base={{.719,.554,416,1}},
argentmine2_base={{.718,.247,1299,1}},
atanazruins_base={{.559,.461,245,1}},
avancheznel_base={{.517,.551,331,1}},
badmanscave_base={{.72,.73,1053,1},{.59,.44,1053,2},{.43,.72,1053,3},{.53,.68,1053,4},{.18,.40,380,1}},
bahrahasgloom_base={{.656,.680,1355,1}},
barrowtrench_base={{.310,.602,559,1}},
bearclawmine_base={{.281,.621,225,1}},
bewan_base={{.569,.284,293,1}},
blackvineruins_base={{.549,.259,281,1}},
bloodmaynecave_base={{.137,.353,730,1},{.475,.386,730,2},{.392,.446,730,3}},
bonesnapruinssecret_base={{.596,.59,1054,1},{.66,.42,1054,2},{.44,.33,1054,3},{.33,.54,1054,4},{.28,.73,1054,5},{.50,.78,1054,6},{.40,.17,714,1}},
breakneckcave_base={{.271,.301,731,1},{.277,.588,731,2}},
brokenhelm_base={{.575,.705,330,1}},
brokentuskcave_base={{.340,.273,246,1}},
burrootkwamamine_base={{.775,.505,576,1}},
capstonecave_base={{.718,.166,736,1}},
caracdena_base={{.582,.631,553,1}},
caveoftrophies_base={{.568,.362,434,1}},
chidmoskaruins_base={{.680,.386,247,1}},
clawsstrike_base={{.876,.691,456,1},{.876,.691,456,1}},
coldperchcavern_base={{.750,.484,1298,1}},
coldrockdiggings_base={{.212,.826,419,1}},
corpsegarden_base={{.255,.416,269,1}},
crackedwoodcave_base={{.701,.380,742,1},{.329,.085,742,2},{.344,.356,742,3}},
molavar_base={{.47,.41,884,1}},
rkundzelft_base={{.49,.37,885,1}},
kardala_base={{.62,.36,888,1}},
rkhardahrk={{.15,.49,890,1}},
haddock_base={{.74,.32,891,1}},
chiselshriek_base={{.68,.25,892,1}},
burriedsands_base={{.74,.30,893,1}},
mtharnaz_base={{.17,.62,894,1},{.392,.549,894,1}},
balamath_base={{.77,.26,896,1}},
thaliasretreat_base={{.28,.15,899,1}},
cryptoftarishzizone_base={{.56,.65,900,1}},
hircineshaunt_base={{.21,.77,901,1}},
serpentsnest_base={{.49,.23,886,1}},
ilthagsundertower_base={{.21,.46,887,1}},
lothna_base={{.61,.34,889,1}},
howlingsepulchersoverland_base={{.78,.46,895,1}},
fearfang_base={{.19,.59,897,1}},
exarchsstronghold_base={{.40,.82,898,1}},
crestshademine_base={{.451,.438,227,1}},
crimsoncove_base={
{.597,.102,1051,6}, -- Reja Laransdottir
{.599,.76,460,1}, -- Flat Tooth (Group Challenge)
{.531,.467,1051,2}, -- Povaren One-Eye
{.343,.555,1051,4}, -- Old Strongclaw
{.682,.526,1051,5}, -- Rokut the Mauler
{.546,.314,1051,3}},  -- Yiralai the Wicked
crimsoncove02_base={
{.871,.292,1051,7}, -- Viro Redhands
{.687,.338,1051,1}}, -- Pilot Ostrala
crowswood_base={{.37,.52,368,1},{.60,.41,368,2},{.29,.58,368,3},{.25,.86,368,4},{.56,.37,368,5},{.67,.57,379,1}},
cryptoftheexiles_base={{.175,.592,541,1}},
cryptwatchfort_base={{.461,.803,220,1}},
deadmansdrop_base={{.378,.713,274,1}},
delsclaim_base={{.803,.165,288,1}},
depravedgrotto_base={{.707,.580,433,1}},
desolatecave_base={{.802,.377,268,1}},
dessicatedcave_base={{.357,.248,574,1}},
divadschagrinmine_base={{.731,.558,414,1},{.731,.558,414,1}},
eboncrypt_base={{.665,.470,219,1}},
ebonmeretower_base={{.543,.845,329,1}},
echocave_base={{.280,.188,737,1}},
emberflintmine_base={{.425,.683,203,1}},
enduum_base={{.701,.088,217,1}},
entilasfolly_base={{.133,.453,290,1}},
erokii_base={{.699,.698,231,1},{.699,.698,231,1},{.699,.698,231,1}},
fardirsfolly_base={{.760,.159,457,1}},
farangelsdelve_base={{.267,.492,224,1}},
flyleafcatacombs_base={{.680,.193,228,1}},
forgottencrypts_base={{.76,.55,370,1},{.72,.27,370,2},{.56,.42,370,3},{.48,.16,370,4},{.58,.91,388,1}},
fortgreenwall_base={{.675,.835,332,1}},
gandranen_base={{.760,.606,248,1}},
garlasagea_base={{.593,.420,1427,1}},
gurzagsmine_base={{.751,.469,555,1}},
hallofthedead_base={{.76,.79,376,1},{.42,.90,376,2},{.24,.75,376,3},{.66,.93,376,4},{.34,.88,376,5},{.42,.22,376,6},{.76,.50,381,1}},
harridanslair_base={{.212,.769,558,1}},
haynotecave_base={{.316,.483,732,1},{.549,.193,732,2}},
hightidehollow_base={{.487,.290,206,1}},
hildunessecretrefuge_base={{.841,.277,232,1},{.841,.277,232,1},{.841,.277,232,1}},
hoarvorpit_base={{.681,.451,298,1}},
hrotacave_base={{.864,.797,1426,1}},
icehammersvault_base={{.472,.487,252,1}},
ilessantower_base={{.421,.489,215,1}},
innerseaarmature_base={{.262,.831,202,1}},
jaggerjaw_base={{.472,.112,544,1}},
jodeslight_base={{.520,.588,458,1},{.520,.588,458,1}},
kennelrun_base={{.425,.351,1297,1}},
kingscrest_base={{.846,.512,743,1}},
koeglinmine_base={{.442,.340,222,1}},
kunasdelve_base={{.193,.303,453,1}},
kwamacolony_base={{.539,.751,264,1}},
lipsandtarn_base={{.392,.177,738,1},{.253,.586,738,2}},
lostcity_base={{.42,.88,396,1},{.66,.72,396,2},{.66,.45,396,3},{.34,.58,396,4},{.46,.94,396,5},{.34,.63,707,1}},
lowerbthanuel_base={{.535,.426,265,1}},
malsorrastomb_base={{.779,.374,436,1}},
mehrunesspite_base={{.296,.393,292,1}},
mephalasnest_base={{.109,.493,205,1}},
minesofkhuras_base={{.327,.224,218,1}},
mobarmine_base={{.098,.622,578,1}},
muckvalleycavern_base={{.187,.690,744,1},{.782,.159,744,2},{.375,.888,744,3}},
murciensclaim_base={{.621,.358,540,1},{.621,.358,540,1},{.621,.358,540,1}},
narilnagaia_base={{.756,.618,567,1}},
nesalas_base={{.637,.722,573,1}},
newtcave_base={{.148,.319,745,1},{.611,.733,745,2}},
nisincave_base={{.108,.645,733,1},{.600,.601,733,2}},
norvulkruins_base={{.601,.675,226,1}},
obsidianscar_base={{.68,.75,378,1},{.56,.88,378,2},{.89,.44,378,3},{.71,.23,378,4},{.24,.39,378,5},{.59,.17,378,6},{.24,.42,378,7},{.38,.14,713,1}},
oldorsiniummap01_base={{.089,.926,1239,1},{.089,.926,1239,2},{.089,.926,1239,3},{.089,.926,1239,4},{.089,.926,1239,5},{.089,.926,1238,1}},
oldorsiniummap02_base={{.169,.851,1239,3},{.528,.489,1239,1},{.528,.489,1239,2},{.528,.489,1239,4},{.528,.489,1239,5},{.528,.489,1238,1}},
oldorsiniummap03_base={{.310,.891,1239,1},{.685,.875,1239,3},{.316,.044,1239,2},{.316,.044,1239,4},{.316,.044,1239,5},{.316,.044,1238,1}},
oldorsiniummap04_base={{.070,.521,1239,4},{.980,.655,1239,1},{.980,.655,1239,3},{.980,.655,1239,2},{.980,.655,1239,5},{.980,.655,1238,1}},
oldorsiniummap05_base={{.489,.271,1239,2},{.333,.959,1239,1},{.333,.959,1239,3},{.777,.663,1239,5},{.114,.295,1239,4},{.201,.205,1238,1}},
oldorsiniummap06_base={{.759,.571,1239,5},{.021,.669,1238,1},{.021,.669,1239,1},{.021,.669,1239,2},{.021,.669,1239,3},{.021,.669,1239,4}},
oldorsiniummap07_base={{.154,.741,1238,1},{.338,.958,1239,1},{.338,.958,1239,2},{.338,.958,1239,3},{.338,.958,1239,4},{.338,.958,1239,5},{.711,.987,1239,1},{.711,.987,1239,2},{.711,.987,1239,3},{.711,.987,1239,4},{.711,.987,1239,5}},
oldsordscave_base={{.855,.153,253,1},{.855,.153,253,1},{.855,.153,253,1}},
ondil_base={{.500,.270,289,1}},
onkobrakwamamine_base={{.643,.552,249,1}},
orcsfingerruins_base={{.770,.745,230,1}},
pariahcatacombs_base={{.307,.217,223,1}},
portdunwatch_base={{.611,.443,221,1},{.611,.443,221,1}},
potholecavern_base={{.620,.462,734,1},{.604,.697,734,2},{.537,.133,734,3}},
--quickwatercave_base={{.329,.443,746,1},{.402,.437,746,2}},
quickwatercave_base={{.401,.916,746,1},{.390,.840,746,2}},	--By Kelinmiriel
quickwaterdepths_base={{.183,.456,746,2}},
razakswheel_base={{.79,.36,1055,1},{.43,.42,1055,2},{.77,.62,1055,3},{.37,.58,1055,4},{.71,.51,1055,5},{.68,.79,1055,6},{.86,.52,708,1}},
rkindaleftoutside_base={{.108,.468,1236,2},{.273,.395,1236,3},{.566,.438,1235,1},{.569,.743,1236,4},{.580,.527,1236,1}},
rkindaleftint01_base={{.687,.789,1236,4},{.960,.487,1236,1},{.960,.487,1236,2},{.960,.487,1236,3},{.960,.487,1235,1}},
rkindaleftint02_base={{.518,.466,1235,1}},
redrubycave_base={{.379,.220,739,1},{.780,.262,739,2}},
rootsofsilvenar_base={{.859,.583,282,1}},
rootsunder_base={{.59,.60,1049,1},{.22,.56,1049,2},{.89,.45,1049,3},{.75,.46,1049,4},{.60,.75,1049,5},{.51,.34,1049,6},{.66,.17,470,1}},
rubblebutte_base={{.628,.459,543,1}},
rulanyilsfall_base={{.26,.55,1050,1},{.34,.35,1050,2},{.64,.44,1050,3},{.79,.39,1050,4},{.50,.44,1050,5},{.13,.38,1050,6},{.83,.66,445,1}},
sandblownmine_base={{.908,.670,420,1},{.908,.670,420,1}},
sanguinesdemesne_base={{.06,.51,300,1},{.81,.69,300,2},{.39,.44,300,3},{.51,.19,300,4},{.53,.28,300,5},{.85,.55,300,6},{.19,.26,372,1}},
santaki_base={{.358,.211,412,1}},
serpenthollowcave_base={{.225,.571,735,1},{.402,.267,735,2}},
shaelruins_base={{.751,.709,286,1}},
sharktoothgrotto1_base={{.165,.621,1356,1}},
sharktoothgrotto2_base={{.165,.621,1356,1}},
sheogorathstongue_base={{.214,.615,208,1},{.214,.615,208,1}},
shrineofblackworm_base={{.637,.706,250,1}},
shroudhearth_base={{.614,.518,333,1}},
silumm_base={{.814,.478,216,1}},
snaplegcave_base={{.510,.384,334,1}},
softloamcavern_base={{.687,.659,207,1}},
stormcragcrypt_base={{.795,.151,255,1}},
thebastardstomb_base={{.803,.735,256,1}},
thechillhollow_base={{.658,.409,251,1}},
thelionsden_base={{.66,.31,374,1},{.73,.34,374,2},{.70,.57,374,3},{.33,.22,374,4},{.82,.20,374,5},{.38,.13,374,6},{.68,.53,374,7},{.11,.87,371,1}},
theunderroot_base={{.339,.270,550,1}},
thefrigidgrotto_base={{.729,.301,254,1}},
thevilemansefirstfloor_base={{.36,.55,1052,2},{.69,.28,1052,3},{.69,.51,1052,4},{.33,.13,1052,5},{.47,.90,469 ,1}},
thevilemansesecondfloor_base={{.33,.61,1052,1},{.65,.41,1052,6}},
thibautscairn_base={{.218,.207,454,1}},
thukozods_base={{.787,.743,1300,1}},
toadstoolhollow_base={{.266,.306,740,5}},
toadstoolhollowlower_base={{.085,.527,740,1},{.279,.522,740,2},{.307,.751,740,3},{.303,.344,740,4}},
tomboftheapostates_base={{.636,.607,297,1}},
toothmaulgully_base={{.48,.78,390,1},{.24,.27,390,2},{.61,.67,390,3},{.28,.43,390,4},{.45,.63,390,5},{.48,.65,468,1}},
tribulationcrypt_base={{.688,.206,229,1}},
triplecirclemine_base={{.564,.322,266,1}},
trollstoothpick_base={{.578,.520,539,1}},
underpallcave_base={{.301,.172,741,1},{.717,.607,741,2}},
unexploredcrag_base={{.470,.550,267,1}},
vahtacen_base={{.145,.653,747,1}},
vaultofhamanforgefire_base={{.676,.670,435,1}},
villageofthelost_base={{.85,.41,1056,1},{.19,.67,1056,2},{.32,.27,1056,3},{.34,.67,1056,4},{.72,.35,1056,5},{.77,.57,1056,6},{.48,.45,1056,7},{.38,.23,874,1}},
vindeathcave_base={{.319,.769,575,1}},
viridianwatch_base={{.723,.488,542,1}},
wailingmaw_base={{.606,.349,437,1}},
wansalen_base={{.369,.866,291,1}},
watchershold_base={{.634,.250,1301,1}},
weepingwindcave_base={{.643,.310,455,1}},
wormrootdepths_base={{.687,.371,577,1}},
yldzuun_base={{.818,.779,423,1}},
zthenganaz_base={{.893,.332,1302,1}},
hallsofregulation_2_base={{.728,.403,2019,1}},
shadowcleft_base={{.360,.214,2017,1}},
drinithtombfw01_base={{.723,.813,1857,1}},
koradurfw02_base={{.271,.746,1857,2}},
cavernsofkogoruhnfw03_base={{.097,.242,1857,3}},
forgottendepthsfw04_base={{.195,.497,1857,4}},
forgottenwastesext_base={{.579,.502,1857,5},{.225,.552,1855,1}},
nchuleftingth2_base={{.465,.666,1854,2}},
nchuleftingth3_base={{.361,.266,1854,3}},
nchuleftingth4_base={{.121,.464,1854,1},{.435,.439,1854,4}},
nchuleftingth5_base={{.478,.404,1854,5}},
nchuleftingth6_base={{.499,.591,1846,1}},
matusakin_base={{.543,.620,1861,1}},
pulklower_base={{.800,.508,1862,1}},
nchuleftdepths_base={{.485,.417,1863,1}},
zainsipilu_base={{.137,.782,1860,1}},
khartagpoint_base={{.757,.195,1858,1}},
ashalmawia02_base={{.349,.315,1859,1}},
hallsofregulation_2_base={{.728,.402,2016,1}},
}
end
local BossesAchievements={[4472]=true,[4471]=true,[4272]=true,[4271]=true,[4265]=true,[4264]=true,[4262]=true,[4261]=true,[4260]=true,[4259]=true,[4258]=true,[4257]=true,[4003]=true,[4002]=true,[4001]=true,[4000]=true,[3959]=true,[3958]=true,[3957]=true,[3956]=true,[3955]=true,[3954]=true,[3660]=true,[3659]=true,[3658]=true,[3657]=true,[3625]=true,[3624]=true,[3623]=true,[3622]=true,[3621]=true,[3620]=true,[3548]=true,[3490]=true,[3489]=true,[3284]=true,[3283]=true,[3282]=true,[3281]=true,[3280]=true,[3279]=true,[3278]=true,[3277]=true,[3276]=true,[3275]=true,[3197]=true,[3136]=true,[3135]=true,[3076]=true,[2997]=true,[2996]=true,[2995]=true,[2994]=true,[2971]=true,[2853]=true,[2852]=true,[2718]=true,[2717]=true,[2715]=true,[2714]=true,[2644]=true,[2643]=true,[2642]=true,[2641]=true,[2640]=true,[2639]=true,[2558]=true,[2557]=true,[2445]=true,[2444]=true,[2443]=true,[2442]=true,[2441]=true,[2440]=true,[2401]=true,[2400]=true,[2399]=true,[2398]=true,[2397]=true,[2396]=true,[2287]=true,[2286]=true,[2182]=true,[2181]=true,[2096]=true,[2095]=true,[2017]=true,[2016]=true,[2007]=true,[1863]=true,[1862]=true,[1861]=true,[1860]=true,[1859]=true,[1858]=true,[1857]=true,[1856]=true,[1855]=true,[1854]=true,[1846]=true,[1691]=true,[1523]=true,[1427]=true,[1426]=true,[1425]=true,[1356]=true,[1355]=true,[1302]=true,[1301]=true,[1300]=true,[1299]=true,[1298]=true,[1297]=true,[1239]=true,[1238]=true,[1236]=true,[1235]=true,[1064]=true,[1063]=true,[1062]=true,[1061]=true,[1059]=true,[1058]=true,[1057]=true,[1056]=true,[1055]=true,[1054]=true,[1053]=true,[1052]=true,[1051]=true,[1050]=true,[1049]=true,[901]=true,[900]=true,[899]=true,[898]=true,[897]=true,[896]=true,[895]=true,[894]=true,[893]=true,[892]=true,[891]=true,[890]=true,[889]=true,[888]=true,[887]=true,[886]=true,[885]=true,[884]=true,[874]=true,[747]=true,[746]=true,[745]=true,[744]=true,[743]=true,[742]=true,[741]=true,[740]=true,[739]=true,[738]=true,[737]=true,[736]=true,[735]=true,[734]=true,[733]=true,[732]=true,[731]=true,[730]=true,[714]=true,[713]=true,[708]=true,[707]=true,[578]=true,[577]=true,[576]=true,[575]=true,[574]=true,[573]=true,[567]=true,[559]=true,[558]=true,[555]=true,[553]=true,[550]=true,[544]=true,[543]=true,[542]=true,[541]=true,[540]=true,[539]=true,[470]=true,[469]=true,[468]=true,[460]=true,[458]=true,[457]=true,[456]=true,[455]=true,[454]=true,[453]=true,[445]=true,[437]=true,[436]=true,[435]=true,[434]=true,[433]=true,[432]=true,[423]=true,[420]=true,[419]=true,[416]=true,[414]=true,[412]=true,[396]=true,[390]=true,[388]=true,[381]=true,[380]=true,[379]=true,[378]=true,[377]=true,[376]=true,[374]=true,[372]=true,[371]=true,[370]=true,[368]=true,[334]=true,[333]=true,[332]=true,[331]=true,[330]=true,[329]=true,[300]=true,[298]=true,[297]=true,[293]=true,[292]=true,[291]=true,[290]=true,[289]=true,[288]=true,[286]=true,[282]=true,[281]=true,[274]=true,[269]=true,[268]=true,[267]=true,[266]=true,[265]=true,[264]=true,[256]=true,[255]=true,[254]=true,[253]=true,[252]=true,[251]=true,[250]=true,[249]=true,[248]=true,[247]=true,[246]=true,[245]=true,[232]=true,[231]=true,[230]=true,[229]=true,[228]=true,[227]=true,[226]=true,[225]=true,[224]=true,[223]=true,[222]=true,[221]=true,[220]=true,[219]=true,[218]=true,[217]=true,[216]=true,[215]=true,[208]=true,[207]=true,[206]=true,[205]=true,[203]=true,[202]=true,}
local SkyShards
local function Load_SkyShards()
SkyShards={
blackreach_base={
{.767,.370,2687,16,469},
{.084,.366,2687,18,471},
{.494,.663,2687,12,465},},
u28_blackreach_base={{.739,.332,2857,6,477}},
u38_telvannipeninsula_base={
{.719,.318,3672,12,539},
{.786,.500,3672,13,540},
{.242,.690,3672,17,544},},
artaeum_base={{.398,.442,1845,18,423}},
hallowedwastes_base={
{.203,.732,556,12,238},
{.779,.347,556,16,242},
{.656,.836,556,10,236},
{.670,.269,556,11,237}},
greensmarrow_base={
{.338,.829,683,16,140},
{.203,.745,683,13,137},
{.744,.832,683,14,138},
{.180,.331,683,15,139}},
reticulatedspine_base={
{.864,.384,687,16,54},
{.554,.916,687,13,51},
{.313,.228,687,15,53}},
kragenmoor_base={{.914,.058,397,14,20}},
daenia_base={
{.998,.289,409,12,190},
{.258,.611,409,16,194},
{.471,.587,409,10,188},
{.355,.514,409,11,189}},
frostwatertundra_base={
{.219,.456,688,12,66},
{.932,.225,688,13,67},
{.835,.567,688,14,68}},
stonefalls_base={
{.935,.361,397,16,22},
{.718,.393,397,10,16},
{.645,.592,397,11,17},
{.585,.595,397,12,18},
{.359,.449,397,13,19},
{.292,.558,397,14,20},
{.213,.541,397,15,21}},
tigonus_base={
{.400,.397,556,16,242},
{.712,.872,556,13,239},
{.885,.723,556,15,241},
{.259,.296,556,11,237}},
reapersmarch_base={
{.282,.163,685,16,172},
{.542,.301,685,10,166},
{.361,.409,685,11,167},
{.505,.755,685,12,168},
{.239,.607,685,13,169},
{.753,.128,685,14,170},
{.633,.395,685,15,171}},
shornhelm_base={{.036,.077,554,10,220}},
summerset_base={
{.496,.544,1845,16,421},
{.268,.522,1845,17,422},
{.298,.214,1845,11,416},
{.451,.707,1845,12,417},
{.489,.275,1845,13,418},
{.509,.326,1845,14,419},
{.578,.584,1845,15,420}},
eastmarch_base={
{.474,.283,688,16,70},
{.725,.623,688,10,64},
{.624,.264,688,11,65},
{.176,.558,688,12,66},
{.564,.432,688,13,67},
{.511,.618,688,14,68},
{.637,.653,688,15,69}},
hewsbane_base={{.322,.783,1347,6,375},{.468,.423,1347,5,374}},
rivenspire_base={
{.556,.456,554,16,226},
{.357,.490,554,10,220},
{.400,.311,554,11,221},
{.145,.592,554,12,222},
{.699,.184,554,13,223},
{.809,.351,554,14,224},
{.670,.604,554,15,225}},
u34_systreszone_base={
{.480,.486,3270,16,519},
{.816,.203,3270,17,520},
{.599,.353,3270,18,521},
{.865,.405,3270,11,514},
{.620,.689,3270,12,515},
{.330,.913,3270,13,516},
{.212,.448,3270,14,517},
{.276,.706,3270,15,518}},
shadowfen_base={
{.651,.272,687,16,54},
{.850,.596,687,10,48},
{.826,.377,687,11,49},
{.254,.796,687,12,50},
{.448,.621,687,13,51},
{.668,.769,687,14,52},
{.290,.169,687,15,53}},
southruins_base={{.024,.032,695,15,107}},
westwealdoverland_base={
{.765,.208,3949,16,561},
{.718,.729,3949,17,562},
{.141,.613,3949,18,563},
{.868,.687,3949,11,556},
{.355,.490,3949,12,557},
{.680,.377,3949,13,558},
{.535,.728,3949,14,559},
{.514,.520,3949,15,560}},
blackwood_base={
{.370,.260,2982,16,493},
{.641,.178,2982,17,494},
{.840,.694,2982,18,495},
{.577,.644,2982,11,488},
{.458,.313,2982,12,489},
{.548,.772,2982,13,490},
{.207,.501,2982,14,491},
{.741,.516,2982,15,492}},
longcoast_base={
{.567,.355,682,16,124},
{.414,.462,682,10,118},
{.800,.216,682,11,119},
{.291,.114,682,12,120},
{.353,.356,682,15,123}},
stonypass_base={
{.493,.725,689,12,82},
{.835,.619,689,13,83},
{.319,.882,689,10,80},
{.213,.356,689,15,85}},
coldharbour_base={
{.712,.635,686,16,275},
{.413,.534,686,10,269},
{.684,.724,686,11,270},
{.422,.788,686,12,271},
{.454,.510,686,13,272},
{.670,.575,686,14,273},
{.660,.376,686,15,274}},
abandonedmine_base={{.858,.059,695,15,107}},
u30_leyawiincity_base={{.193,.004,2982,14,491}},
deshaan_base={
{.732,.390,547,16,38},
{.203,.450,547,10,32},
{.915,.440,547,11,33},
{.239,.463,547,12,34},
{.307,.570,547,13,35},
{.581,.459,547,14,36},
{.627,.613,547,15,37}},
clockwork_base={{.268,.576,1844,6,405},{.841,.652,1844,5,404}},
u48_overland_base={
{.514,.429,4405,1,569},
{.476,.711,4405,2,570},
{.272,.454,4405,3,571},
{.309,.595,4405,4,572},
{.724,.686,4461,3,587},
{.733,.572,4461,4,578},
{.659,.366,4461,1,579},
{.619,.505,4461,2,580}},
greenshade_base={
{.388,.449,683,16,140},
{.741,.611,683,10,134},
{.579,.895,683,11,135},
{.369,.684,683,12,136},
{.308,.399,683,13,137},
{.630,.450,683,14,138},
{.294,.152,683,15,139}},
eldenrootgroundfloor_base={
{.131,.255,682,12,120},
{.927,.950,682,16,124},
{.310,.954,682,15,123}},
therift_base={
{.059,.427,689,16,86},
{.385,.574,689,10,80},
{.828,.588,689,11,81},
{.498,.472,689,12,82},
{.718,.404,689,13,83},
{.134,.294,689,14,84},
{.317,.234,689,15,85}},
westernskryim_base={
{.486,.302,2687,17,470},
{.740,.659,2687,11,464},
{.369,.611,2687,13,466},
{.118,.437,2687,14,467},
{.745,.323,2687,15,468}},
zabamat_base={
{.956,.423,397,10,16},
{.850,.708,397,11,17},
{.764,.712,397,12,18},
{.440,.503,397,13,19},
{.343,.660,397,14,20},
{.229,.635,397,15,21}},
windhelm_base={{.334,.454,688,16,70}},
malabaltor_base={
{.385,.406,684,16,156},
{.788,.298,684,10,150},
{.349,.412,684,11,151},
{.473,.563,684,12,152},
{.708,.492,684,13,153},
{.623,.829,684,14,154},
{.380,.623,684,15,155}},
courtofwilderking_base={
{.152,.018,683,16,140},
{.739,.288,683,10,134},
{.469,.758,683,11,135},
{.121,.409,683,12,136},
{.554,.020,683,14,138}},
southernelsweyr_base={
{.517,.290,2562,6,453},
{.165,.623,2562,5,452}},
vulkwasten_base={{.032,.969,684,12,152}},
goldcoast_base={{.579,.453,1342,6,381},{.392,.452,1342,5,380}},
drownedcoast_base={
{.577,.311,683,16,140},
{.867,.987,683,11,135},
{.549,.668,683,12,136},
{.456,.234,683,13,137},
{.944,.313,683,14,138}},
stridriverbasin_base={
{.231,.231,684,16,156},
{.805,.077,684,10,150},
{.179,.240,684,11,151},
{.357,.455,684,12,152},
{.691,.355,684,13,153},
{.571,.833,684,14,154},
{.224,.541,684,15,155}},
auridon_base={
{.420,.676,695,16,108},
{.435,.402,695,10,102},
{.581,.855,695,11,103},
{.561,.558,695,12,104},
{.196,.211,695,13,105},
{.543,.698,695,14,106},
{.577,.321,695,15,107}},
daenseeth_base={
{.290,.641,397,12,18},
{.882,.245,397,16,22},
{.516,.300,397,10,16},
{.392,.636,397,11,17}},
daggerfall_base={
{.156,.388,409,16,194},
{.843,.312,409,10,188},
{.468,.080,409,11,189}},
brokencoast_base={
{.892,.574,684,12,152},
{.726,.278,684,16,156},
{.716,.687,684,15,155},
{.657,.290,684,11,151}},
kingscrest_base={{.010,.508,692,11,286}},
grahtwood_base={
{.658,.597,682,16,124},
{.562,.665,682,10,118},
{.806,.509,682,11,119},
{.484,.445,682,12,120},
{.722,.362,682,13,121},
{.185,.145,682,14,122},
{.523,.598,682,15,123}},
wrothgar_base={
{.569,.697,1320,16,368},
{.198,.845,1320,17,369},
{.172,.660,1320,10,362},
{.895,.472,1320,11,363},
{.541,.583,1320,12,364},
{.812,.596,1320,13,365},
{.296,.739,1320,14,366},
{.711,.378,1320,15,367}},
icewindpeaks_base={
{.146,.609,688,14,68},
{.243,.268,688,13,67},
{.540,.618,688,10,64},
{.378,.673,688,15,69}},
davonswatch_base={{.876,.583,397,16,22}},
elsweyr_base={
{.153,.609,2461,16,445},
{.627,.586,2461,17,446},
{.615,.235,2461,18,447},
{.480,.488,2461,11,440},
{.704,.382,2461,12,441},
{.397,.431,2461,13,442},
{.266,.425,2461,14,443},
{.405,.225,2461,15,444}},
u38_apocrypha_base={
{.390,.191,3672,16,543},
{.334,.387,3672,18,545},
{.404,.499,3672,11,538},
{.579,.734,3672,14,541},
{.904,.666,3672,15,542}},
u36_galenisland_base={{.557,.447,3499,6,527},{.215,.471,3499,5,526}},
craglorn_base={
{.748,.725,727,1,322},
{.685,.600,727,2,323},
{.285,.460,727,3,324},
{.442,.468,727,4,325},
{.667,.673,727,5,326},
{.720,.439,727,6,327},
{.147,.459,727,7,328},
{.215,.575,727,8,329},
{.813,.576,727,9,330},
{.469,.663,727,10,331},
{.322,.654,727,11,332},
{.538,.541,727,12,333},
{.282,.264,912,1,334},
{.583,.427,912,2,335},
{.400,.309,912,3,336},
{.662,.332,912,4,337},
{.087,.306,912,5,338},
{.548,.251,912,6,339}},
venomousfens_base={{.387,.774,687,12,50},{.712,.483,687,13,51}},
u32deadlandszone_base={{.893,.269,3140,6,501},{.145,.536,3140,5,500}},
raggedhills_base={
{.094,.495,689,16,86},
{.617,.731,689,10,80},
{.797,.568,689,12,82},
{.215,.283,689,14,84},
{.508,.188,689,15,85}},
hallinsstand_base={{.418,.073,557,13,255}},
stormhaven_base={
{.317,.496,515,16,210},
{.786,.433,515,10,204},
{.389,.653,515,11,205},
{.237,.494,515,12,206},
{.605,.367,515,13,207},
{.458,.430,515,14,208},
{.308,.323,515,15,209}},
ava_whole={
{.538,.810,694,10,315},
{.289,.485,694,11,316},
{.673,.596,692,10,285},
{.807,.251,692,11,286},
{.710,.490,692,12,287},
{.721,.695,692,13,288},
{.759,.347,692,14,289},
{.807,.461,692,15,290},
{.206,.507,694,15,320},
{.455,.725,694,14,319},
{.363,.698,694,13,318},
{.422,.147,693,10,300},
{.355,.135,693,11,301},
{.154,.241,693,12,302},
{.583,.195,693,13,303},
{.503,.215,693,14,304},
{.361,.221,693,15,305},
{.316,.563,694,12,317}},
reach_base={{.730,.700,2857,6,477},{.336,.664,2857,5,476}},
baandaritradingpost_base={{.196,.259,684,10,150}},
kingsguard_base={{.281,.431,409,14,192},{.587,.341,409,15,193}},
vvardenfell_base={
{.798,.690,1843,16,397},
{.672,.420,1843,17,398},
{.612,.329,1843,18,399},
{.669,.657,1843,11,392},
{.522,.256,1843,12,393},
{.245,.499,1843,13,394},
{.232,.271,1843,14,395},
{.359,.751,1843,15,396}},
glenumbra_base={
{.208,.743,409,16,194},
{.350,.727,409,10,188},
{.272,.678,409,11,189},
{.698,.530,409,12,190},
{.343,.333,409,13,191},
{.608,.185,409,14,192},
{.766,.138,409,15,193}},
crosswych_base={{.254,.461,409,15,193}},
vulkhelguard_base={{.301,.191,695,11,103}},
murkmire_base={{.467,.371,2291,6,429},{.203,.515,2291,5,428}},
leafwater_base={
{.534,.752,687,14,52},
{.184,.518,687,13,51},
{.823,.476,687,10,48},
{.786,.129,687,11,49}},
bangkorai_base={
{.234,.899,557,16,258},
{.454,.504,557,10,252},
{.557,.752,557,11,253},
{.332,.270,557,12,254},
{.246,.660,557,13,255},
{.712,.198,557,14,256},
{.644,.421,557,15,257}},
tarlainheights_base={
{.791,.664,682,12,120},
{.309,.182,682,14,122},
{.854,.911,682,15,123}},
varanis_base={
{.977,.451,397,12,18},
{.587,.199,397,13,19},
{.470,.388,397,14,20},
{.334,.358,397,15,21}},
alikr_base={
{.705,.389,556,16,242},
{.641,.644,556,10,236},
{.648,.348,556,11,237},
{.405,.589,556,12,238},
{.831,.581,556,13,239},
{.222,.568,556,14,240},
{.901,.521,556,15,241}},
}
end
local SkyShardsAchievements={[4461]=true,[4405]=true,[3949]=true,[3672]=true,[3499]=true,[3270]=true,[3140]=true,[2982]=true,[2857]=true,[2687]=true,[2562]=true,[2521]=true,[2461]=true,[2291]=true,[556]=true,[695]=true,[405]=true,[557]=true,[408]=true,[398]=true,[686]=true,[727]=true,[912]=true,[694]=true,[693]=true,[692]=true,[547]=true,[688]=true,[409]=true,[682]=true,[683]=true,[431]=true,[684]=true,[748]=true,[685]=true,[554]=true,[687]=true,[397]=true,[515]=true,[407]=true,[689]=true,[1160]=true,[1320]=true,[1347]=true,[1342]=true,[1843]=true,[1844]=true,[1845]=true}
local SkyshardZoneAchievements={[3]={409},[19]={515},[20]={554},[41]={397},[57]={547},[58]={684},[92]={557},[101]={688},[103]={689},[104]={556},[108]={683},[117]={687},[181]={692,693,694,748},[280]={398},[281]={405},[347]={686},[381]={695},[382]={685},[383]={682},[534]={407},[535]={408},[537]={431},[584]={1160},[684]={1320},[726]={2291},[809]={2521},[816]={1347},[823]={1342},[849]={1843},[888]={727,912},[980]={1844},[1011]={1845},[1086]={2461},[1133]={2562},[1160]={2687},[1207]={2857},[1261]={2982},[1286]={3140},[1318]={3270},[1383]={3499},[1413]={3672},[1443]={3949},[1502]={4405,4461},}
local dumbSkyshardFix={[1161]=1160,[1208]=1207,[1414]=1413,[1027]=1011,[1282]=1286,}
local Lorebooks
local function Load_Lorebooks()
Lorebooks={
u48_overland_base={--Solstice. Provided by art1ink
{.759,.302,16,9},--Sithis
{.506,.613,25,3},--The Lay of Firsthold
{.434,.43,8,3},--The Dreamstride
{.552,.616,29,1},--Exegesis of Merid-Nunda
{.361,.729,19,8},--The Order of the Black Worm
{.383,.614,8,5}},-- Invocation of Azura
--Gold Road Provided by art1ink
u42_skingrad_base={{.543,.860,13,4}},--The Cleansing of the Fane
u42_base_towerbelli={{.477,.595,15,3}},--Magic from the Sky (Delve Fort Colovia)
ui_maps_u42_varenswall_ext={{.373,.5,19,6}},--Eulogy for Emperor Varen
westwealdoverland_base={
{.593,.464,26,2},--Varieties of Faith: The Wood Elves
{.712,.646,13,4},--The Cleansing of the Fane
{.707,.412,13,4},--The Cleansing of the Fane
{.141,.615,19,6},--Eulogy for Emperor Varen
{.627,.632,21,7},--The Wedding Feast: A Memoir
{.575,.697,26,7},--Ayleid Survivals in Valenwood
{.54,.796,10,8},--Nine Commands of the Eight Divines
{.469,.761,21,5},--The Humor of Wood Elves
{.592,.302,5,6},--Varieties of Faith, The Forebears
{.762,.208,15,3},--Magic from the Sky
},
--Necrom Provided by art1ink
u38_telvannipeninsula_base={
{.787,.355,8,1},-- Aedra and Daedra
{.840,.343,8,4},--The House of Troubles
{.449,.556,11,8},-- Where Magical Paths Meet
{.588,.681,20,1},-- Ancestors and the Dunmer (Abridged)
{.276,.493,20,3},--The Great Houses and Their Uses
{.210,.499,20,6},--Mottos of the Dunmeri Great Houses
{.814,.321,23,9},--Sanctioned Murder
},
u38_apocrypha_base={
{.714,.854,17,1},--The Book of Daedra
{.578,.742,8,6},--Modern Heretics
{.577,.548,8,9}},--Fragmentae Abyssum Hermaeus Morus
u38_disquiet_study_base={{.491,.364,8,6}},--Modern Heretics
u38_necromoutlawsrefuge_base={{.476,.535,23,9}},--Sanctioned Murder
u38_necromoutlawsrefuge02_base={{.476,.535,23,9}},--Sanctioned Murder
u38_ciphersmidden_city_base={{.447,.46,8,9}},--Fragmentae Abyssum Hermaeus Morus
u38_teldreloth_ext_base={{.418,.687,20,1}},--Ancestors and the Dunmer (Abridged)
tlv_aldisra_base={
{.747,.609,20,3},--The Great Houses and Their Uses
{.162,.657,20,6},--Mottos of the Dunmeri Great Houses
},
u38_necrom_base={
{.593,.581,8,4},--The House of Troubles
{.36,.573,8,1},--Aedra and Daedra
{.486,.490,23,9},--Sanctioned Murder
},
--Firesong Provided by art1ink.
u36_galenisland_base={
{.523,.481,2,4},--The Bretons: Mongrels or Paragons?
{.281,.738,1,5},--Guide to the Daggerfall Covenant
{.117,.275,9,6},--Triumphs of a Monarch, Ch. 6
{.574,.174,9,7},--Triumphs of a Monarch, Ch. 10
{.536,.571,18,5},--Flesh to Cut from Bone
{.22,.582,2,10},--Wayrest, Jewel of the Bay
{.268,.244,1,9},--Wyresses: The Name-Daughters
{.214,.658,1,7},--Varieties of Faith: The Bretons
{.200,.659,9,5},--Triumphs of a Monarch, Ch. 3
{.31,.401,2,3},--The Knightly Orders of High Rock
},
u36_vastyrcity_base={
{.766,.664,1,5},--Guide to the Daggerfall Covenant
{.464,.372,9,5},--Triumphs of a Monarch, Ch. 3
{.517,.366,1,7}},--Varieties of Faith: The Bretons
u36_vastyrcitycastle2ndfl_base={{.563,.669,1,7}},--Varieties of Faith: The Bretons
--High Isle. Provided by art1ink.
u34_systreszone_base={
{.508,.842,1,5},--Guide to the Daggerfall Covenant
{.528,.699,9,7},--Triumphs of a Monarch, Ch. 10
{.539,.53,2,4},--The Bretons: Mongrels or Paragons?
{.314,.472,2,10},--Wayrest, Jewel of the Bay
{.601,.866,1,7},--Varieties of Faith: The Bretons
{.196,.616,1,9},--Wyresses: The Name-Daughters
{.162,.755,2,3},--The Knightly Orders of High Rock
{.664,.23,9,5},--Triumphs of a Monarch, Ch. 3
{.853,.267,9,6},--Triumphs of a Monarch, Ch. 6
{.855,.337,18,5}},--Flesh to Cut from Bone
u34_navirecommander_base={{.405,.537,2,3}},--The Knightly Orders of High Rock
u34_stoneloregrove_base={{.657,.501,1,9}},--Wyresses: The Name-Daughters
u34_gonfalonbaycity_base={
{.919,.614,1,7},--Varieties of Faith: The Bretons
{.265,.443,1,5},--Guide to the Daggerfall Covenant
},
--The Deadlands Provided by art1ink
u32_fargravezone_base={
{.527,.239,14,5},-- Myths of Sheogorath, Volume 1
{.345,.616,2,8}},--To Dream Beyond Dreams
u32_theshambles_base={{.366,.32,14,5}},-- Myths of Sheogorath, Volume 1
u32_fargrave_base={{.406,.176,2,8}},--To Dream Beyond Dreams
u32deadlandszone_base={
{.719,.369,17,1},--The Book of Daedra
{.179,.588,17,5},--On Oblivion
{.351,.7,17,7},--Varieties of Daedra, Part 1
{.268,.598,17,8},--Varieties of Daedra, Part 2
{.696,.507,8,4},--The House of Troubles
{.707,.453,29,9},--Oath of a Dishonored Clan
{.432,.484,29,4},--I was Summoned by a Mortal
{.438,.653,23,10}},--Dark Ruins
--Blackwood Provided by art1ink
u30_leyawiincity_base={{.253,.455,10,8}},--Nine Commands of the Eight Divines
blackwood_base={--Provided by art1ink
{.381,.388,9,8},--Trials of Saint Alessia
{.477,.56,13,7},--The Order of the Ancestor Moth
{.482,.633,15,7},--Reality and Other Falsehoods
{.533,.187,19,1},--Ayleid Inscriptions Translated
{.23,.63,19,6},--Eulogy for Emperor Varen
{.16,.376,19,7},--House Tharn of Nibenay
{.736,.525,6,7},--Freedom's Price
{.627,.737,20,7},--Varieties of Faith: The Argonians
{.701,.245,26,1},--Varieties of Faith: The Khajiit
{.679,.252,21,6}},--Pirates of the Abecean
markunderstonekeep_base={--Provided by art1ink
{.63,.172,20,5},--Nords of Skyrim
{.238,.162,20,8}},--Varieties of Faith: The Nords
reach_base={--Provided by art1ink
{.415,.599,1,4},--The Werewolf's Hide
{.346,.487,3,3},--Bloodfiends of Rivenspire
{.573,.491,4,2},--Living with Lycanthropy
{.439,.685,4,9},--A Life Barbaric and Brutal
{.583,.44,22,5},--The Crown of Freydis
{.54,.288,22,7},--All About Giants
{.504,.626,24,10},--Clans of the Reach: A Guide
{.39,.674,24,4}},--Thenephan's Mysteries of Mead
--Northern Elsweyr	provided by art1ink
rimmen_base={{.439,.503,28,8}},--Master Zoaraym's Tale, Part 1
riverholdcity_base={{.543,.606,26,1}},--Varieties of Faith: The Khajiit
stitches_base={{.575,.505,28,9}},--Master Zoaraym's Tale, Part 2
elsweyr_base={
{.500,.166,26,1},--Varieties of Faith: The Khajiit
{.714,.265,28,7},--Moon-Sugar for Glossy Fur? Yes!
{.785,.287,28,8},--Master Zoaraym's Tale, Part 1
{.387,.521,28,9},--Master Zoaraym's Tale, Part 2
{.363,.304,5,1},--The Legend of Vastarie
{.235,.57,6,10},--On the Knahaten Flu
{.138,.75,1,2},--A Warning to the Aldmeri Dominion
{.412,.6,25,7},--The Rise of Queen Ayrenn
{.579,.69,28,1},--The Moon Cats and their Dance
{.727,.398,28,2}},--Litter-Mates of Darkness
--Southern Elsweyr	provided by art1ink
senchalpalace01_base={{.145,.425,21,8}},--A Nereid Stole My Husband
els_dg_sanctuary_base={{.278,.438,28,9}},--Master Zoaraym's Tale, Part 2
els_dragonguard_island01_base={{.645,.261,28,9}},--Master Zoaraym's Tale, Part 2
southernelsweyr_base={
{.183,.651,6,8},--A Mother's Nursery Rhyme
{.399,.615,6,10},--On The Knahaten Flu
{.664,.696,21,6},--Pirates of Abecean
{.298,.459,26,1},--Varieties of Faith: The Khajiit
{.184,.313,28,1},--The Moon Cats and Their Dance
{.385,.383,28,5},--The Eagle and the Cat
{.371,.25,28,6},--Elven Eyes, Elven Spies
{.448,.356,28,8},--Master Zoaraym's Tale, Part 1
{.918,.712,28,9},--Master Zoaraym's Tale, Part 2
},
--Western Skyrim provided by art1ink
morthalburialcave_base={{.368,.713,22,5}},--The Crown of Freydis
solitudecity_base={{.774,.77,22,1}},--The Brothers' War
frozencoast_base={{.23,.742,22,7}},--All About Giants
lightlesshollow_mines01_base={{.705,.809,20,9}},--Varieties of Faith: The Nords
knightfall3_base={{.123,.767,3,10}},--House Ravenwatch Proclamation
blackreach_base={
{.947,.468,20,9},--Varieties of Faith: The Nords
{.342,.805,24,6},--The Road to Sovngarde
{.102,.515,24,3},--The Wandering Skald
{.453,.135,3,10},--House Ravenwatch Proclamation
},
westernskryim_base={
{.604,.425,22,1},--The Brothers' War
{.264,.667,20,5},--Nords of Skyrim
{.147,.507,22,4},--Orcs of Skyrim
{.705,.614,22,5},--The Crown of Freydis
{.744,.323,22,7},--All About Giants
},
belarata_base={{.668,.795,18,1}},
abahslanding_base={{.183,.781,18,5}},
garlasagea_base={{.581,.75,19,1}},
goldcoast_base={{.858,.505,19,6},{.828,.615,18,7}},
kvatchcity_base={{.287,.514,9,8}},
clockwork_base={{.786,.531,8,4},{.442,.505,15,5},{.877,.606,17,4},{.689,.631,20,8},{.687,.429,23,1},{.413,.575,26,6}},
shimmerene_base={{.302,.435,25,6}},
summerset_base={{.268,.532,25,6},{.65,.597,25,10},{.72,.728,16,1},{.664,.788,16,1},{.564,.683,16,1},{.507,.66,16,1},{.607,.277,9,10},{.298,.259,9,10},{.469,.131,16,2},{.512,.544,15,5},{.439,.434,25,4}},
alikr_base={
{.62,.433,18,4},
{.558,.345,18,5},
{.39,.52,18,6},
{.162,.493,5,1},{.124,.516,5,1},{.086,.505,5,1},{.118,.470,5,1},
{.578,.493,5,2},{.594,.483,5,2},{.634,.497,5,2},{.617,.485,5,2},
{.791,.329,5,3},{.854,.358,5,3},{.804,.336,5,3},{.847,.330,5,3},
{.428,.517,5,4},{.404,.534,5,4},{.469,.541,5,4},{.504,.485,5,4},
{.556,.656,5,5},{.500,.640,5,5},{.500,.663,5,5},{.541,.629,5,5},
{.189,.452,5,6},{.247,.439,5,6},{.222,.395,5,6},{.205,.475,5,6},
{.755,.273,5,7},{.753,.325,5,7},{.785,.256,5,7},{.755,.245,5,7},
{.250,.661,5,8},{.264,.661,5,8},{.234,.703,5,8},{.239,.682,5,8},
{.257,.457,5,9},{.248,.432,5,9},{.300,.447,5,9},{.297,.504,5,9},
{.302,.648,5,10},{.293,.694,5,10},{.326,.685,5,10},{.355,.700,5,10},
{.302,.456,8,7},{.268,.412,8,7},{.290,.409,8,7},
{.563,.407,8,8},{.604,.391,8,8},{.563,.398,8,8},
{.222,.567,12,10},{.186,.513,12,10},{.217,.538,12,10},{.213,.524,12,10},
{.608,.625,12,11},{.591,.580,12,11},{.620,.594,12,11},
{.901,.520,12,12},{.873,.495,12,12},{.875,.567,12,12},{.884,.530,12,12},
{.779,.573,13,1},{.710,.534,13,1},{.779,.586,13,1},
{.498,.413,13,2},{.471,.445,13,2},{.478,.381,13,2},
{.746,.456,13,3},{.766,.459,13,3},{.772,.440,13,3},
{.433,.691,13,4},{.401,.689,13,4},{.405,.689,13,4},{.383,.697,13,4},
{.261,.566,13,5},{.309,.603,13,5},{.272,.624,13,5},{.229,.574,13,5},
{.661,.583,13,6},{.675,.628,13,6},{.655,.549,13,6},
{.843,.497,13,7},
{.449,.614,13,8},{.417,.628,13,8},{.440,.567,13,8},
{.831,.580,13,9},{.843,.567,13,9},{.803,.503,13,9},
{.496,.548,13,10},{.530,.546,13,10},{.502,.538,13,10},
{.290,.441,14,4},
{.673,.381,18,2}},
sentinel_base={{.103,.459,5,6},{.387,.398,5,6},{.264,.187,5,6},{.179,.572,5,6},{.436,.483,5,9},{.391,.577,5,9},{.630,.715,5,9},{.640,.437,5,9},{.646,.472,8,7},{.439,.148,8,7},{.598,.413,14,4},{.828,.542,18,3},{.819,.747,18,6}},
bergama_base={{.259,.607,5,5},{.679,.558,5,5},{.262,.434,5,5},{.569,.351,5,5}},
kozanset_base={{.412,.481,13,3},{.637,.376,13,3},{.586,.696,13,3}},
smugglerkingtunnel_base={{.433,.455,5,3}},
aldunz_base={{.194,.743,12,11}},
santaki_base={{.710,.792,12,10}},
yldzuun_base={{.627,.291,12,12}},
sandblownmine_base={{.669,.446,13,9}},
coldrockdiggings_base={{.808,.438,18,2}},
divadschagrinmine_base={{.418,.698,13,8}},
volenfell_base={{.141,.441,11,2}},
auridon_base={{.349,.115,25,1},{.341,.152,25,1},{.295,.098,25,1},{.324,.062,25,1},{.381,.244,25,2},{.354,.268,25,2},{.364,.306,25,2},{.369,.203,25,2},{.420,.312,25,3},{.451,.323,25,3},{.407,.366,25,3},{.448,.359,25,3},{.525,.303,25,4},{.590,.249,25,4},{.497,.278,25,4},{.601,.456,25,5},{.535,.451,25,5},{.563,.432,25,5},{.562,.476,25,5},{.246,.287,25,6},{.232,.239,25,6},{.216,.286,25,6},{.187,.234,25,6},{.526,.178,25,7},{.520,.213,25,7},{.539,.243,25,7},{.553,.183,25,7},{.28,.16,25,8},{.469,.16,25,9},{.423,.205,25,9},{.387,.148,25,9},{.440,.125,25,9},{.280,.380,25,10},{.329,.330,25,10},{.242,.358,25,10},{.327,.374,25,10},{.497,.436,8,1},{.511,.398,8,1},{.472,.372,8,1},{.502,.337,8,1},{.401,.646,8,2},{.396,.682,8,2},{.429,.700,8,2},{.451,.683,8,2},{.627,.330,9,1},{.620,.312,9,1},{.671,.304,9,1},{.578,.327,9,1},{.636,.395,9,2},{.588,.379,9,2},{.615,.428,9,2},{.642,.432,9,2},{.802,.514,9,3},{.800,.486,9,3},{.831,.498,9,3},{.710,.550,9,4},{.682,.522,9,4},{.579,.532,9,5},{.626,.561,9,5},{.561,.504,9,5},{.599,.489,9,5},{.552,.530,9,6},{.559,.592,9,6},{.565,.558,9,6},{.521,.547,9,6},{.499,.547,9,7},{.457,.518,9,7},{.447,.554,9,7},{.518,.499,9,7},{.499,.575,9,8},{.545,.640,9,8},{.522,.602,9,8},{.491,.610,9,8},{.599,.590,10,1},{.663,.636,10,1},{.569,.638,10,1},{.631,.601,10,1},{.504,.647,10,2},{.460,.655,10,2},{.446,.624,10,2},{.492,.671,10,2},{.494,.764,10,3},{.400,.739,10,3},{.479,.709,10,3},{.467,.764,10,3},{.554,.716,12,1},{.533,.661,12,1},{.522,.693,12,1},{.548,.696,12,1},{.593,.710,12,2},{.622,.719,12,2},{.595,.765,12,2},{.564,.738,12,2},{.682,.711,12,3},{.644,.754,12,3},{.680,.782,12,3},{.673,.745,12,3},{.682,.859,19,1},{.713,.825,19,1},{.635,.850,19,1},{.625,.892,19,1},{.689,.912,19,2},{.578,.949,19,2},{.629,.939,19,2},{.610,.905,19,2},{.511,.906,19,3},{.545,.855,19,3},{.564,.874,19,3},{.566,.902,19,3},{.595,.847,19,4},{.622,.822,19,4},{.601,.794,19,4},{.570,.825,19,4},{.533,.817,19,5},{.488,.826,19,5},{.563,.790,19,5},{.546,.774,19,5},{.322,.113,11,7}},
firsthold_base={{.487,.314,25,8},{.648,.834,25,8},{.734,.558,25,8}},
skywatch_base={{.27,.051,9,2},{.27,.46,9,4},{.50,.58,9,4},{.54,.21,9,4},{.66,.73,9,4},{.014,.388,9,5}},
vulkhelguard_base={{.508,.387,19,1},{.830,.490,19,2},{.529,.626,19,2},{.271,.675,19,2},{.436,.455,19,2},{.206,.437,19,3}},
thebanishedcells_base={{.481,.838,11,7}},
bangkorai_base={{.306,.871,14,5},{.398,.301,4,1},{.414,.417,4,1},{.386,.368,4,1},{.390,.393,4,1},{.501,.355,4,2},{.504,.391,4,2},{.555,.407,4,2},{.627,.358,4,3},{.557,.367,4,3},{.612,.321,4,3},{.592,.402,4,3},{.562,.215,4,4},{.548,.259,4,4},{.586,.291,4,4},{.613,.265,4,4},{.472,.336,4,5},{.472,.226,4,5},{.452,.282,4,5},{.528,.322,4,5},{.359,.216,4,6},{.431,.201,4,6},{.395,.202,4,6},{.583,.077,4,7},{.467,.169,4,7},{.532,.165,4,7},{.511,.117,4,7},{.690,.135,4,8},{.603,.140,4,8},{.625,.099,4,8},{.639,.130,4,8},{.627,.180,4,9},{.614,.152,4,9},{.661,.183,4,9},{.579,.177,4,9},{.625,.208,4,10},{.653,.249,4,10},{.704,.207,4,10},{.658,.208,4,10},{.678,.285,12,13},{.701,.288,12,13},{.630,.434,12,14},{.700,.495,12,14},{.655,.459,12,14},{.664,.442,12,14},{.627,.477,12,15},{.595,.532,12,15},{.573,.473,12,16},{.490,.511,12,16},{.440,.503,14,1},{.353,.468,14,1},{.475,.458,14,1},{.327,.540,14,2},{.343,.593,14,2},{.450,.562,14,2},{.329,.570,14,2},{.25,.64,14,3},{.296,.609,14,3},{.341,.606,14,3},{.304,.659,14,3},{.271,.726,14,4},{.258,.701,14,4},{.273,.845,14,5},{.313,.814,14,5},{.248,.879,14,5},{.326,.935,14,6},{.351,.866,14,6},{.376,.900,14,6},{.394,.834,14,6},{.44,.88,14,7},{.481,.923,14,7},{.476,.872,14,7},{.357,.747,14,8},{.442,.736,14,8},{.394,.782,14,8},{.39,.35,14,9},{.372,.681,14,9},{.337,.691,14,9},{.487,.659,14,10},{.521,.709,14,10},{.523,.673,14,10},{.471,.615,14,10},{.58,.63,18,7},{.559,.682,18,7},{.633,.723,18,8},{.593,.726,18,8},{.595,.696,18,8},{.606,.626,18,9},{.647,.675,18,9},{.690,.682,18,9},{.668,.647,18,9},{.495,.569,18,10},{.490,.560,18,10},{.372,.277,11,13}},
evermore_base={{.423,.165,4,1},{.354,.551,4,1},{.512,.839,4,1},{.374,.697,4,1},{.686,.858,14,1},{.38,.43,14,9}},
onsisbreathmine_base={{.207,.640,14,6}},
blackhearthavenarea1_base={{.708,.486,11,13}},
hallinsstand_base={{.540,.376,14,4},{.477,.259,14,4},{.292,.574,14,4}},
coldharbour_base={{.285,.598,29,1},{.378,.639,29,1},{.328,.643,29,2},{.215,.612,29,2},{.261,.697,29,2},{.317,.822,29,3},{.422,.739,29,3},{.365,.753,29,3},{.387,.670,29,3},{.513,.690,29,4},{.470,.692,29,4},{.534,.657,29,4},{.607,.717,29,5},{.573,.758,29,5},{.582,.692,29,5},{.759,.819,29,6},{.680,.643,29,6},{.710,.761,29,6},{.676,.700,29,6},{.718,.534,29,7},{.594,.535,29,7},{.676,.572,29,7},{.718,.485,29,7},{.639,.462,29,8},{.592,.407,29,8},{.608,.451,29,8},{.447,.416,29,9},{.470,.390,29,9},{.539,.385,29,9},{.54,.39,29,9},{.454,.510,29,10},{.569,.507,29,10},{.684,.806,7,1},{.579,.484,11,16}},
hollowcity_base={{.646,.569,29,4},{.301,.611,29,4},{.839,.289,29,4}},
vaultsofmadness1_base={{.16,.85,11,16}},
ava_whole={{.526,.577,8,1},{.734,.483,8,3},{.271,.228,8,4},{.721,.695,18,5},{.128,.385,8,6},{.267,.228,8,9},{.339,.637,8,10},{.338,.285,9,2},{.422,.147,9,4},{.220,.244,9,5},{.624,.582,9,7},{.275,.704,9,8},{.293,.170,9,9},{.583,.195,9,10},{.754,.285,10,2},{.323,.152,10,4},{.759,.347,10,5},{.274,.669,10,7},{.213,.398,10,8},{.321,.373,10,9},{.365,.611,10,10},{.203,.257,11,1},{.754,.149,11,2},{.538,.810,11,3},{.381,.723,11,4},{.710,.490,11,5},{.608,.451,11,6},{.355,.135,11,7},{.592,.388,11,8},{.779,.216,11,9},{.714,.536,11,10},{.241,.397,12,5},{.316,.563,12,8},{.750,.474,12,9},{.395,.688,12,10},{.260,.530,12,12},{.719,.435,12,14},{.316,.172,12,15},{.184,.459,12,16},{.122,.272,13,1},{.568,.841,13,1},{.483,.611,13,1},{.815,.180,13,1},{.629,.684,13,2},{.702,.376,13,3},{.222,.489,13,4},{.807,.279,13,5},{.501,.761,13,6},{.778,.204,13,7},{.569,.835,13,7},{.117,.271,13,7},{.810,.180,13,7},{.361,.221,13,8},{.363,.698,13,9},{.363,.415,13,10},{.408,.166,14,1},{.462,.615,14,2},{.309,.734,14,3},{.807,.461,14,5},{.391,.556,14,6},{.305,.663,14,8},{.790,.274,14,9},{.586,.660,15,1},{.901,.346,15,2},{.673,.596,15,5},{.455,.725,15,6},{.670,.664,15,7},{.278,.711,15,8},{.720,.425,15,9},{.249,.550,15,10},{.720,.583,16,5},{.716,.669,16,6},{.809,.297,16,7},{.587,.693,16,8},{.289,.485,16,9},{.715,.533,16,10},{.316,.247,17,2},{.661,.611,17,3},{.807,.251,17,4},{.154,.241,17,5},{.375,.330,17,6},{.188,.263,17,7},{.613,.565,17,8},{.206,.507,17,9},{.707,.414,17,10},{.647,.776,18,1},{.167,.373,18,2},{.709,.229,18,3},{.305,.715,18,4},{.503,.215,18,5},{.508,.822,18,6},{.719,.390,18,7},{.177,.273,18,8},{.525,.288,18,9},{.630,.692,18,10},{.537,.809,19,2},{.765,.386,19,5},{.389,.404,19,6},{.837,.258,19,7},{.685,.690,19,8},{.471,.208,19,9},{.306,.663,19,10}},
bloodmaynecave_base={{.451,.532,11,3}},
breakneckcave_base={{.537,.594,16,9}},
capstonecave_base={{.635,.218,9,4}},
crackedwoodcave_base={{.345,.257,15,5}},
echocave_base={{.664,.655,11,7}},
haynotecave_base={{.30,.43,12,8}},
kingscrest_base={{.687,.753,17,4}},
lipsandtarn_base={{.541,.394,17,5}},
muckvalleycavern_base={{.226,.750,11,5}},
newtcave_base={{.320,.465,8,5}},
nisincave_base={{.490,.425,13,9}},
potholecavern_base={{.615,.460,15,6}},
quickwatercave_base={{.473,.817,10,5}},
redrubycave_base={{.300,.360,9,10}},
serpenthollowcave_base={{.276,.572,17,9}},
toadstoolhollowlower_base={{.908,.368,18,5}},
underpallcave_base={{.311,.181,13,8}},
vahtacen_base={{.571,.642,14,5}},
imperialcity_base={{.366,.242,13,1},{.669,.145,17,8},{.703,.502,19,8}},
imperialsewer_daggerfall1_base={{.547,.265,17,1},{.864,.699,8,10},{.085,.642,17,2}},
imperialsewer_daggerfall2_base={{.547,.265,17,1},{.864,.699,8,10},{.085,.642,17,2}},
imperialsewer_daggerfall3_base={{.547,.265,17,1},{.864,.699,8,10},{.085,.642,17,2}},
imperialsewers_ebon1_base={{.547,.265,17,1},{.864,.699,8,10},{.085,.642,17,2}},
imperialsewers_ebon2_base={{.547,.265,17,1},{.864,.699,8,10},{.085,.642,17,2}},
imperialsewer_ebonheart3_base={{.547,.265,17,1},{.864,.699,8,10},{.085,.642,17,2}},
imperialsewers_aldmeri1_base={{.547,.265,17,1},{.864,.699,8,10},{.085,.642,17,2}},
imperialsewers_aldmeri2_base={{.547,.265,17,1},{.864,.699,8,10},{.085,.642,17,2}},
imperialsewers_aldmeri3_base={{.547,.265,17,1},{.864,.699,8,10},{.085,.642,17,2}},
imperialsewershub_base={{.547,.265,17,1},{.864,.699,8,10},{.085,.642,17,2}},
deshaan_base={{.281,.494,23,1},{.152,.447,23,1},{.121,.404,23,1},{.202,.455,23,2},{.185,.413,23,2},{.138,.454,23,2},{.436,.649,23,3},{.338,.634,23,3},{.367,.641,23,3},{.152,.494,23,4},{.19,.56,23,4},{.16,.55,23,4},{.118,.565,23,5},{.138,.619,23,5},{.126,.618,23,5},{.226,.587,23,6},{.200,.619,23,6},{.188,.597,23,6},{.302,.570,23,7},{.307,.621,23,7},{.288,.597,23,7},{.256,.610,23,7},{.240,.547,23,8},{.240,.524,23,8},{.274,.524,23,8},{.314,.453,23,9},{.395,.428,23,9},{.350,.445,23,9},{.244,.466,23,10},{.237,.491,23,10},{.223,.503,23,10},{.387,.620,8,3},{.359,.582,8,3},{.383,.562,8,3},{.344,.551,8,3},{.442,.376,8,4},{.427,.417,8,4},{.392,.382,8,4},{.572,.419,10,4},{.588,.467,10,4},{.538,.468,10,4},{.609,.506,10,4},{.558,.562,10,5},{.506,.564,10,5},{.888,.518,10,6},{.909,.546,10,6},{.870,.565,10,6},{.845,.541,10,6},{.775,.475,12,4},{.728,.467,12,4},{.753,.462,12,4},{.779,.441,12,4},{.867,.410,12,5},{.894,.364,12,5},{.835,.402,12,5},{.853,.380,12,5},{.611,.443,12,6},{.650,.477,12,6},{.673,.451,12,6},{.714,.434,12,6},{.405,.450,15,1},{.404,.485,15,1},{.751,.572,15,2},{.731,.512,15,2},{.687,.508,15,2},{.674,.425,15,3},{.646,.425,15,3},{.876,.481,15,4},{.865,.480,15,4},{.835,.449,15,4},{.846,.427,15,4},{.646,.546,15,5},{.673,.590,15,5},{.656,.525,15,5},{.454,.532,15,6},{.494,.532,15,6},{.407,.536,15,6},{.815,.560,15,7},{.799,.508,15,7},{.788,.561,15,7},{.562,.391,15,8},{.593,.326,15,8},{.900,.416,16,1},{.908,.437,16,1},{.767,.361,16,2},{.765,.394,16,2},{.755,.387,16,2},{.630,.609,16,3},{.674,.654,16,3},{.100,.487,16,4},{.125,.497,16,4},{.137,.539,16,4},{.110,.516,16,4},{.516,.565,16,5},{.460,.614,16,5},{.435,.588,16,5},{.790,.585,11,6}},
mournhold_base={{.204,.733,8,3},{.422,.030,8,4},{.957,.279,10,4},{.801,.742,10,5},{.309,.362,15,1},{.309,.194,15,1},{.743,.587,15,6},{.551,.589,15,6},{.324,.605,15,6},{.408,.392,15,6},{.853,.748,16,5},{.460,.860,16,5}},
narsis_base={{.606,.703,23,4},{.370,.680,23,4},{.855,.269,23,10},{.132,.568,16,4}},
darkshadecaverns_base={{.309,.222,11,6}},
eastmarch_base={{.50,.28,22,1},{.428,.622,22,1},{.253,.621,22,1},{.547,.507,22,2},{.559,.544,22,2},{.579,.532,22,2},{.666,.530,22,3},{.727,.577,22,3},{.626,.517,22,3},{.691,.535,22,3},{.582,.604,22,4},{.545,.617,22,4},{.557,.581,22,4},{.555,.638,22,4},{.613,.601,22,5},{.681,.586,22,5},{.656,.598,22,5},{.640,.578,22,5},{.616,.568,22,6},{.661,.561,22,6},{.652,.551,22,6},{.594,.577,22,6},{.638,.629,22,7},{.606,.621,22,7},{.680,.623,22,7},{.662,.664,22,7},{.716,.637,22,8},{.687,.646,22,8},{.710,.603,22,8},{.707,.566,22,8},{.784,.487,22,9},{.819,.515,22,9},{.837,.552,22,9},{.854,.490,22,9},{.714,.678,22,10},{.738,.692,22,10},{.684,.689,22,10},{.754,.659,22,10},{.558,.414,8,7},{.506,.415,8,7},{.494,.464,8,7},{.518,.431,8,7},{.157,.559,8,8},{.164,.580,8,8},{.143,.561,8,8},{.564,.432,10,8},{.373,.277,12,10},{.390,.248,12,10},{.393,.320,12,10},{.551,.263,12,11},{.463,.259,12,11},{.583,.268,12,12},{.584,.241,12,12},{.600,.311,12,12},{.592,.344,12,12},{.475,.363,13,1},{.437,.407,13,1},{.445,.355,13,1},{.413,.378,13,1},{.350,.360,13,2},{.384,.384,13,2},{.365,.411,13,2},{.471,.332,13,3},{.556,.293,13,3},{.525,.326,13,3},{.520,.360,13,4},{.494,.400,13,4},{.552,.355,13,4},{.464,.414,13,4},{.417,.430,13,5},{.446,.429,13,5},{.453,.422,13,5},{.459,.454,13,5},{.306,.429,13,6},{.344,.421,13,6},{.321,.414,13,6},{.256,.494,13,7},{.249,.462,13,7},{.226,.518,13,7},{.331,.494,13,8},{.334,.464,13,8},{.376,.444,13,8},{.288,.495,13,8},{.226,.628,13,9},{.177,.611,13,9},{.219,.680,13,9},{.250,.625,13,10},{.433,.503,18,1},{.262,.555,18,1},{.343,.657,18,2},{.389,.680,18,2},{.325,.679,18,2},{.397,.648,18,2},{.363,.589,18,3},{.368,.613,18,3},{.381,.599,18,3},{.411,.604,18,3},{.394,.542,18,4},{.416,.544,18,4},{.358,.557,18,4},{.443,.556,18,4},{.414,.491,18,5},{.419,.471,18,5},{.370,.505,18,5},{.482,.513,18,6},{.274,.565,18,6},{.737,.703,11,10}},
fortamol_base={{.302,.441,22,1},{.069,.481,13,9},{.274,.473,13,10},{.252,.220,13,10}},
windhelm_base={{.511,.573,22,1},{.509,.483,22,1},{.475,.571,12,11},{.201,.773,12,11},{.256,.378,12,11}},
icehammersvault_base={{.086,.328,10,8}},
direfrostkeep_base={{.541,.653,11,10}},
glenumbra_base={{.27,.74,1,1},{.22,.68,1,2},{.360,.715,1,3},{.373,.632,1,3},{.407,.673,1,3},{.316,.660,1,3},{.209,.590,1,4},{.251,.588,1,4},{.242,.600,1,4},{.235,.565,1,4},{.316,.514,1,5},{.259,.528,1,5},{.351,.540,1,5},{.359,.512,1,5},{.300,.574,1,6},{.343,.614,1,6},{.294,.632,1,6},{.352,.592,1,6},{.452,.526,1,7},{.400,.427,1,7},{.412,.536,1,7},{.477,.548,1,7},{.426,.576,1,7},{.423,.797,1,8},{.506,.650,1,8},{.434,.745,1,8},{.448,.714,1,8},{.499,.778,1,8},{.564,.724,1,9},{.540,.711,1,9},{.512,.693,1,9},{.484,.748,1,9},{.457,.640,1,10},{.502,.641,1,10},{.491,.623,1,10},{.494,.673,1,10},{.651,.374,8,1},{.693,.358,8,1},{.634,.418,8,1},{.692,.414,8,1},{.608,.450,8,2},{.590,.469,8,2},{.550,.507,8,2},{.294,.417,9,1},{.196,.443,9,1},{.234,.486,9,1},{.554,.609,9,2},{.588,.607,9,2},{.56,.58,9,2},{.642,.513,9,3},{.689,.538,9,3},{.641,.458,9,3},{.710,.475,9,3},{.744,.348,9,4},{.755,.406,9,4},{.721,.318,9,4},{.520,.400,9,5},{.494,.394,9,5},{.515,.450,9,5},{.515,.433,9,5},{.576,.372,9,6},{.615,.351,9,6},{.615,.371,9,6},{.553,.398,9,6},{.535,.385,9,6},{.518,.353,9,7},{.509,.344,9,7},{.534,.341,9,7},{.439,.349,9,8},{.424,.407,9,8},{.448,.379,9,8},{.324,.382,10,1},{.322,.342,10,1},{.347,.362,10,1},{.377,.307,10,1},{.806,.341,10,2},{.548,.234,10,2},{.817,.299,10,2},{.755,.269,10,3},{.792,.312,10,3},{.786,.232,10,3},{.82,.16,12,1},{.773,.156,12,2},{.686,.131,12,2},{.734,.149,12,2},{.754,.176,12,2},{.740,.197,12,3},{.723,.243,12,3},{.690,.174,19,1},{.605,.185,19,1},{.603,.233,19,2},{.637,.250,19,2},{.653,.234,19,2},{.684,.253,19,2},{.640,.273,19,3},{.644,.318,19,3},{.664,.339,19,3},{.605,.324,19,4},{.577,.301,19,4},{.590,.289,19,4},{.611,.282,19,4},{.573,.225,19,5},{.571,.263,19,5},{.557,.228,19,5},{.522,.234,19,5},{.714,.336,11,8}},
aldcroft_base={{.387,.648,9,2},{.381,.878,9,2}},
crosswych_base={{.554,.822,12,1},{.568,.621,12,1},{.397,.654,12,1},{.683,.648,12,1}},
daggerfall_base={{.749,.699,1,1},{.517,.636,1,1},{.311,.566,1,1},{.216,.089,1,2},{.431,.143,1,2},{.511,.290,1,2},{.606,.325,1,2},{.892,.254,1,3}},
desolationsend_base={{.856,.376,9,8}},
spindleclutch_base={{.677,.475,11,8}},
strosmkai_base={{.403,.509,12,11}},
grahtwood_base={{.743,.566,26,7},{.430,.749,26,1},{.406,.758,26,1},{.383,.780,26,1},{.417,.766,26,1},{.384,.676,26,2},{.485,.617,26,2},{.491,.560,26,2},{.415,.656,26,2},{.537,.682,26,3},{.533,.640,26,3},{.501,.703,26,3},{.646,.743,26,4},{.564,.714,26,4},{.588,.745,26,4},{.650,.712,26,4},{.549,.791,26,5},{.512,.752,26,5},{.456,.780,26,5},{.491,.810,26,5},{.664,.665,26,6},{.648,.589,26,6},{.615,.639,26,6},{.660,.645,26,6},{.852,.568,26,7},{.772,.521,26,7},{.778,.504,26,8},{.767,.602,26,8},{.840,.632,26,8},{.728,.602,26,8},{.739,.671,26,9},{.720,.728,26,9},{.694,.748,26,9},{.835,.765,26,10},{.829,.715,26,10},{.562,.171,8,3},{.596,.207,8,3},{.565,.261,8,4},{.519,.271,8,4},{.536,.233,8,4},{.460,.530,10,4},{.426,.580,10,4},{.418,.517,10,4},{.323,.608,10,5},{.318,.626,10,5},{.246,.598,10,5},{.295,.560,10,5},{.349,.549,10,6},{.303,.525,10,6},{.300,.433,10,6},{.301,.448,10,6},{.407,.466,12,4},{.377,.512,12,4},{.368,.433,12,4},{.390,.425,12,4},{.447,.428,12,5},{.456,.488,12,5},{.478,.462,12,5},{.445,.366,12,5},{.354,.370,12,6},{.373,.344,12,6},{.431,.327,12,6},{.619,.550,15,1},{.510,.548,15,2},{.579,.532,15,2},{.550,.566,15,2},{.777,.485,15,3},{.701,.438,15,3},{.757,.424,15,3},{.698,.490,15,3},{.680,.412,15,4},{.723,.372,15,4},{.647,.387,15,4},{.543,.381,15,5},{.585,.411,15,5},{.577,.354,15,5},{.507,.379,15,6},{.428,.294,15,6},{.499,.299,15,6},{.483,.358,15,6},{.642,.334,15,7},{.654,.309,15,7},{.608,.321,15,7},{.474,.187,15,8},{.459,.268,15,8},{.494,.234,15,8},{.429,.230,15,8},{.380,.393,16,1},{.322,.404,16,1},{.287,.334,16,1},{.268,.311,16,2},{.280,.226,16,2},{.288,.257,16,2},{.238,.130,16,3},{.335,.156,16,3},{.278,.161,16,3},{.284,.159,16,3},{.340,.267,16,4},{.395,.269,16,4},{.349,.230,16,4},{.327,.234,16,4},{.195,.157,16,5},{.194,.205,16,5},{.224,.225,16,5},{.256,.203,16,5},{.526,.484,11,5}},
eldenhollow_base={{.786,.624,11,5}},
eldenrootgroundfloor_base={{.745,.733,15,1},{.730,.484,15,1},{.566,.655,15,2},{.440,.808,15,2}},
haven_base={{.398,.252,26,9},{.235,.205,26,9},{.294,.496,26,9},{.170,.600,26,9},{.829,.425,26,10},{.857,.675,26,10},{.453,.586,26,10},{.514,.355,26,10}},
redfurtradingpost_base={{.778,.392,16,3},{.229,.439,16,3},{.279,.419,16,3}},
sacredleapgrotto_base={{.698,.528,26,7}},
greenshade_base={{.459,.299,27,1},{.432,.345,27,1},{.403,.298,27,1},{.553,.711,27,2},{.576,.653,27,2},{.591,.635,27,2},{.527,.717,27,2},{.444,.727,27,3},{.479,.760,27,3},{.510,.688,27,3},{.505,.782,27,4},{.492,.864,27,4},{.457,.783,27,4},{.448,.851,27,4},{.625,.790,27,5},{.611,.754,27,5},{.363,.525,27,6},{.313,.547,27,6},{.295,.495,27,6},{.338,.474,27,6},{.384,.565,27,7},{.359,.460,27,7},{.413,.460,27,7},{.251,.383,27,8},{.228,.298,27,8},{.313,.381,27,8},{.302,.356,27,8},{.549,.446,27,9},{.481,.482,27,9},{.569,.327,27,10},{.605,.313,27,10},{.535,.300,27,10},{.589,.349,27,10},{.317,.803,8,5},{.258,.856,8,5},{.376,.775,8,5},{.353,.843,8,5},{.485,.355,8,6},{.471,.402,8,6},{.526,.374,8,6},{.556,.364,8,6},{.665,.510,10,7},{.665,.546,10,7},{.714,.555,10,7},{.740,.508,10,7},{.367,.297,10,8},{.332,.326,10,8},{.293,.273,10,8},{.377,.372,10,8},{.705,.767,10,9},{.770,.814,10,9},{.752,.723,10,9},{.766,.779,10,9},{.717,.381,10,10},{.644,.374,10,10},{.637,.415,10,10},{.682,.322,10,10},{.786,.675,12,7},{.748,.627,12,7},{.692,.677,12,7},{.727,.698,12,7},{.343,.189,12,8},{.308,.148,12,8},{.260,.144,12,8},{.361,.143,12,8},{.656,.723,12,9},{.605,.703,12,9},{.648,.767,12,9},{.618,.672,12,9},{.360,.568,16,6},{.299,.571,16,6},{.336,.675,16,6},{.257,.669,16,7},{.240,.593,16,7},{.253,.635,16,7},{.119,.524,16,8},{.232,.549,16,8},{.197,.585,16,8},{.150,.548,16,8},{.092,.618,16,9},{.158,.598,16,9},{.167,.698,16,9},{.261,.774,17,1},{.198,.755,17,1},{.230,.776,17,1},{.21,.72,17,1},{.283,.747,17,2},{.294,.721,17,2},{.349,.703,17,2},{.451,.285,17,3},{.502,.254,17,3},{.451,.227,17,3},{.609,.879,17,4},{.618,.912,17,4},{.650,.890,17,4},{.523,.903,17,4},{.750,.846,17,5},{.728,.843,17,5},{.686,.880,17,5},{.348,.262,17,6},{.378,.273,17,6},{.274,.272,17,6},{.416,.216,17,6},{.402,.737,17,7},{.405,.628,17,7},{.378,.708,17,7},{.397,.607,17,7},{.335,.237,17,8},{.309,.241,17,8},{.301,.195,17,8},{.658,.300,11,12}},
falinesticave_base={{.398,.759,27,9}},
marbruk_base={{.245,.368,10,7},{.245,.607,10,7},{.565,.660,10,7},{.734,.355,10,7}},
woodhearth_base={{.795,.336,16,7},{.841,.498,16,7},{.860,.624,16,7},{.629,.305,16,8},{.229,.431,16,9},{.477,.357,16,9},{.514,.737,16,9},{.692,.815,17,1}},
cityofashmain_base={{.275,.444,11,12}},
malabaltor_base={{.728,.494,21,1},{.748,.411,21,1},{.708,.492,21,1},{.758,.450,21,1},{.200,.466,21,2},{.208,.535,21,2},{.783,.524,21,3},{.828,.493,21,3},{.80,.35,21,3},{.843,.477,21,3},{.231,.489,21,4},{.216,.461,21,4},{.236,.472,21,4},{.57,.50,21,5},{.602,.528,21,5},{.231,.401,21,6},{.349,.412,21,6},{.395,.397,21,6},{.808,.233,21,7},{.804,.170,21,7},{.471,.706,21,8},{.422,.657,21,8},{.473,.563,21,8},{.597,.650,21,9},{.602,.727,21,9},{.573,.703,21,9},{.614,.767,21,9},{.493,.420,21,10},{.481,.435,21,10},{.501,.398,21,10},{.513,.430,21,10},{.335,.599,8,7},{.367,.596,8,7},{.376,.595,8,7},{.435,.588,8,7},{.642,.234,8,8},{.616,.242,8,8},{.661,.225,8,8},{.680,.176,8,8},{.381,.623,12,10},{.424,.644,12,10},{.413,.656,12,10},{.644,.312,12,11},{.669,.328,12,11},{.477,.368,12,12},{.479,.326,12,12},{.186,.573,13,1},{.192,.589,13,1},{.218,.587,13,1},{.197,.605,13,1},{.722,.303,13,2},{.773,.326,13,2},{.751,.274,13,2},{.788,.298,13,2},{.54,.43,13,3},{.581,.465,13,3},{.611,.367,13,3},{.600,.395,13,3},{.283,.622,13,4},{.313,.602,13,4},{.292,.545,13,4},{.712,.657,13,5},{.658,.619,13,5},{.686,.595,13,5},{.679,.648,13,5},{.674,.833,13,6},{.667,.821,13,6},{.627,.870,13,6},{.625,.827,13,6},{.236,.543,13,7},{.578,.734,13,8},{.502,.736,13,8},{.580,.793,13,8},{.643,.386,13,9},{.643,.444,13,9},{.646,.455,13,9},{.667,.414,13,9},{.84,.30,13,10},{.847,.257,13,10},{.708,.492,13,10},{.639,.719,18,1},{.651,.714,18,1},{.647,.766,18,1},{.664,.789,18,1},{.579,.564,18,2},{.638,.505,18,2},{.563,.605,18,2},{.582,.624,18,2},{.375,.508,18,3},{.358,.555,18,3},{.428,.520,18,3},{.381,.458,18,3},{.643,.335,18,4},{.648,.280,18,4},{.601,.293,18,4},{.18,.49,18,5},{.15,.42,18,5},{.775,.576,18,6},{.728,.752,18,6},{.794,.571,18,6},{.755,.748,18,6},{.460,.330,11,14}},
baandaritradingpost_base={{.300,.613,21,3},{.097,.451,13,2},{.532,.242,13,10},{.565,.470,18,5}},
hoarvorpit_base={{.454,.434,21,8}},
deadmansdrop_base={{.517,.399,21,6}},
vulkwasten_base={{.607,.587,21,5},{.409,.669,21,5},{.437,.212,13,3},{.694,.378,13,3}},
ouze_base={{.274,.471,21,3}},
tempestisland_base={{.445,.367,11,4},{.365,.812,11,14}},
rootsofsilvenar_base={{.260,.447,21,1},{.249,.644,13,10}},
velynharbor_base={{.880,.603,21,2},{.843,.309,21,2},{.760,.395,18,5},{.637,.106,18,5},{.373,.150,18,5}},
blackvineruins_base={{.154,.484,13,2}},
reapersmarch_base={{.460,.107,28,1},{.562,.738,28,1},{.550,.685,28,1},{.512,.648,28,1},{.737,.151,28,2},{.710,.202,28,2},{.768,.187,28,2},{.690,.237,28,3},{.723,.251,28,3},{.769,.216,28,3},{.760,.303,28,3},{.79,.33,28,4},{.778,.405,28,4},{.639,.286,28,5},{.601,.234,28,5},{.590,.357,28,5},{.73,.33,28,6},{.69,.35,28,6},{.725,.283,28,6},{.691,.313,28,6},{.569,.408,28,7},{.520,.444,28,7},{.572,.382,28,8},{.624,.397,28,8},{.651,.388,28,8},{.49,.48,28,9},{.537,.452,28,9},{.546,.506,28,9},{.472,.457,28,9},{.590,.499,28,10},{.610,.543,28,10},{.577,.605,28,10},{.584,.548,28,10},{.412,.247,12,13},{.407,.191,12,13},{.373,.276,12,13},{.463,.274,12,14},{.539,.274,12,14},{.509,.307,12,14},{.443,.388,12,15},{.410,.422,12,15},{.391,.371,12,15},{.460,.335,12,15},{.217,.422,12,16},{.220,.400,12,16},{.152,.426,12,16},{.285,.449,14,1},{.369,.445,14,1},{.324,.427,14,1},{.283,.353,14,1},{.276,.482,14,2},{.300,.546,14,2},{.349,.493,14,2},{.281,.522,14,2},{.282,.623,14,3},{.252,.558,14,3},{.314,.592,14,3},{.267,.653,14,4},{.240,.660,14,4},{.241,.743,14,4},{.266,.713,14,4},{.305,.807,14,5},{.230,.793,14,5},{.306,.874,14,5},{.262,.850,14,5},{.329,.725,14,6},{.373,.800,14,6},{.295,.736,14,6},{.356,.762,14,6},{.468,.564,14,7},{.462,.494,14,7},{.446,.618,14,8},{.464,.655,14,8},{.415,.645,14,8},{.390,.664,14,9},{.331,.689,14,9},{.343,.607,14,9},{.316,.660,14,9},{.426,.789,14,10},{.385,.734,14,10},{.485,.771,14,10},{.442,.725,14,10},{.320,.128,18,7},{.336,.206,18,7},{.284,.261,18,7},{.466,.129,18,8},{.481,.210,18,8},{.51,.17,18,8},{.55,.19,18,9},{.56,.16,18,9},{.278,.343,18,10},{.331,.330,18,10},{.235,.341,18,10},{.206,.795,11,15}},
arenthia_base={{.157,.700,18,8},{.459,.643,18,9},{.429,.782,18,9}},
dune_base={{.480,.104,28,3},{.645,.229,28,4},{.312,.554,28,4},{.605,.559,28,4},{.327,.228,28,6},{.126,.350,28,6}},
rawlkha_base={{.551,.611,14,7},{.555,.323,14,7}},
selenesweb_base={{.706,.916,11,15}},
rivenspire_base={{.184,.664,3,1},{.183,.624,3,1},{.147,.593,3,1},{.707,.413,3,2},{.678,.411,3,2},{.718,.375,3,2},{.751,.382,3,2},{.726,.327,3,3},{.667,.332,3,3},{.682,.301,3,3},{.670,.381,3,3},{.853,.308,3,4},{.787,.328,3,4},{.824,.355,3,4},{.826,.332,3,4},{.423,.399,3,5},{.387,.359,3,5},{.397,.408,3,5},{.388,.442,3,5},{.472,.318,3,6},{.349,.317,3,6},{.400,.304,3,6},{.399,.331,3,6},{.687,.258,3,7},{.656,.229,3,7},{.730,.229,3,7},{.700,.215,3,7},{.727,.168,3,8},{.687,.136,3,8},{.708,.116,3,8},{.680,.175,3,8},{.826,.169,3,9},{.760,.221,3,9},{.797,.194,3,9},{.735,.258,3,10},{.724,.201,3,10},{.750,.152,3,10},{.810,.168,3,10},{.617,.686,8,5},{.650,.646,8,5},{.644,.679,8,5},{.600,.632,8,5},{.648,.589,8,6},{.699,.646,8,6},{.639,.629,8,6},{.695,.621,8,6},{.298,.634,10,7},{.358,.690,10,7},{.367,.654,10,7},{.306,.678,10,7},{.475,.676,10,8},{.482,.713,10,8},{.434,.689,10,8},{.418,.694,10,8},{.491,.605,10,9},{.480,.658,10,9},{.422,.635,10,9},{.40,.53,12,7},{.572,.688,12,8},{.526,.670,12,8},{.511,.638,12,8},{.258,.507,12,9},{.235,.564,12,9},{.201,.538,12,9},{.273,.521,12,9},{.331,.557,16,6},{.310,.516,16,6},{.333,.492,16,6},{.800,.303,16,7},{.748,.310,16,7},{.754,.261,16,7},{.827,.262,16,7},{.300,.575,16,8},{.360,.625,16,8},{.339,.592,16,8},{.307,.601,16,8},{.534,.584,16,9},{.539,.615,16,9},{.584,.616,16,9},{.504,.561,17,1},{.557,.553,17,1},{.506,.510,17,1},{.366,.426,17,2},{.299,.363,17,2},{.263,.651,17,3},{.252,.642,17,3},{.271,.614,17,3},{.216,.611,17,3},{.579,.542,17,4},{.630,.555,17,4},{.578,.570,17,4},{.626,.514,17,5},{.600,.510,17,5},{.581,.479,17,5},{.575,.494,17,5},{.687,.670,17,6},{.689,.703,17,6},{.706,.729,17,6},{.711,.698,17,6},{.633,.716,17,7},{.587,.740,17,7},{.599,.705,17,7},{.616,.753,17,7},{.65,.423,17,8},{.598,.452,17,8},{.611,.439,17,8},{.635,.474,17,8},{.677,.466,19,2},{.700,.450,19,2},{.725,.450,19,2},{.721,.736,11,3}},
hoarfrost_base={{.386,.385,17,4},{.400,.094,17,4},{.776,.694,17,4}},
shornhelm_base={{.259,.668,7,4},{.681,.633,10,10},{.339,.736,10,10},{.642,.648,10,10},{.307,.453,12,7},{.418,.271,12,7},{.627,.309,12,7},{.979,.533,17,1}},
northpoint_base={{.087,.604,3,7},{.072,.213,3,8},{.708,.226,3,9},{.277,.560,3,9},{.519,.390,3,9},{.598,.602,3,9},{.597,.214,3,10},{.213,.115,3,10},{.243,.811,16,7}},
shroudedpass_base={{.183,.263,17,2}},
cryptofhearts_base={{.457,.240,11,3},{.678,.181,11,3}},
shadowfen_base={{.187,.748,6,1},{.177,.805,6,1},{.149,.820,6,1},{.093,.811,6,1},{.605,.385,6,2},{.367,.638,6,2},{.185,.826,6,2},{.457,.836,6,3},{.491,.744,6,3},{.467,.775,6,3},{.521,.837,6,3},{.452,.650,6,4},{.445,.623,6,4},{.480,.705,6,4},{.419,.687,6,4},{.302,.574,6,5},{.270,.609,6,5},{.166,.586,6,5},{.274,.519,6,5},{.307,.497,6,6},{.372,.450,6,6},{.329,.523,6,6},{.185,.658,6,7},{.257,.695,6,7},{.193,.693,6,7},{.236,.654,6,7},{.425,.562,6,8},{.380,.597,6,8},{.409,.494,6,8},{.285,.676,6,9},{.384,.758,6,9},{.385,.669,6,9},{.330,.676,6,9},{.529,.724,6,10},{.553,.705,6,10},{.571,.654,6,10},{.505,.659,6,10},{.44,.29,7,4},{.679,.375,8,5},{.665,.407,8,5},{.630,.378,8,5},{.636,.429,8,5},{.605,.226,8,6},{.527,.233,8,6},{.622,.288,8,6},{.572,.265,8,6},{.450,.430,10,7},{.409,.412,10,7},{.456,.377,10,7},{.560,.327,10,8},{.585,.359,10,8},{.519,.394,10,8},{.208,.356,10,9},{.284,.294,10,9},{.288,.341,10,9},{.272,.384,10,9},{.49,.27,10,10},{.444,.258,10,10},{.455,.303,10,10},{.352,.362,12,7},{.353,.305,12,7},{.335,.404,12,7},{.312,.317,12,7},{.451,.157,12,8},{.517,.185,12,8},{.488,.208,12,8},{.362,.182,12,9},{.404,.201,12,9},{.367,.225,12,9},{.305,.154,12,9},{.271,.244,16,6},{.327,.255,16,6},{.247,.212,16,6},{.553,.298,16,7},{.733,.445,16,8},{.814,.421,16,8},{.836,.447,16,8},{.769,.501,16,8},{.848,.512,16,9},{.851,.595,16,9},{.786,.605,16,9},{.766,.563,16,9},{.504,.519,17,1},{.532,.568,17,1},{.475,.543,17,1},{.609,.506,17,2},{.691,.502,17,2},{.625,.529,17,2},{.665,.647,17,3},{.543,.607,17,3},{.615,.623,17,3},{.581,.815,17,4},{.672,.861,17,4},{.656,.812,17,4},{.703,.691,17,5},{.624,.721,17,5},{.590,.705,17,5},{.760,.775,17,6},{.770,.671,17,6},{.793,.714,17,6},{.827,.694,17,6},{.855,.777,17,7},{.894,.763,17,7},{.823,.783,17,7},{.780,.811,17,8},{.720,.817,17,8},{.807,.828,17,8},{.727,.847,17,8},{.165,.584,11,11}},
stormhold_base={{.420,.655,7,4},{.768,.490,10,10},{.441,.407,10,10},{.509,.691,10,10},{.710,.084,12,8},{.525,.138,12,8},{.860,.678,16,7}},
altencorimont_base={{.405,.821,17,3},{.570,.592,17,3},{.153,.680,17,3}},
arxcorinium_base={{.143,.315,11,11}},
stonefalls_base={{.589,.678,20,8},{.755,.647,20,1},{.706,.622,20,1},{.776,.584,20,1},{.795,.620,20,1},{.777,.555,20,2},{.770,.514,20,2},{.820,.512,20,2},{.348,.338,20,3},{.325,.361,20,3},{.315,.406,20,3},{.229,.357,20,4},{.226,.378,20,4},{.168,.407,20,4},{.57,.51,20,5},{.354,.512,20,6},{.393,.468,20,6},{.282,.492,20,6},{.284,.290,20,7},{.283,.262,20,7},{.245,.233,20,7},{.225,.207,20,7},{.547,.699,20,8},{.632,.693,20,8},{.651,.687,20,8},{.166,.365,20,9},{.192,.363,20,9},{.200,.319,20,9},{.202,.293,20,9},{.146,.569,20,10},{.135,.605,20,10},{.181,.583,20,10},{.186,.593,20,10},{.859,.430,8,1},{.808,.380,8,1},{.820,.404,8,1},{.788,.431,8,1},{.575,.572,8,2},{.585,.605,8,2},{.580,.588,8,2},{.583,.594,8,2},{.470,.601,9,1},{.446,.593,9,1},{.499,.614,9,1},{.498,.583,9,1},{.269,.671,9,2},{.305,.677,9,2},{.288,.621,9,2},{.297,.635,9,2},{.251,.503,9,3},{.275,.578,9,3},{.219,.554,9,3},{.290,.558,9,3},{.930,.410,9,4},{.896,.436,9,4},{.947,.467,9,4},{.90,.38,9,4},{.412,.543,9,5},{.414,.440,9,5},{.429,.475,9,5},{.434,.445,9,5},{.779,.349,9,6},{.698,.357,9,6},{.769,.389,9,6},{.78,.31,9,6},{.180,.210,9,7},{.205,.204,9,7},{.173,.226,9,7},{.153,.199,9,7},{.228,.497,9,8},{.202,.458,9,8},{.200,.482,9,8},{.379,.593,10,1},{.326,.584,10,1},{.337,.578,10,1},{.345,.559,10,1},{.168,.486,10,2},{.122,.453,10,2},{.390,.370,10,3},{.376,.376,10,3},{.361,.408,10,3},{.358,.449,10,3},{.094,.447,11,1},{.656,.373,12,1},{.688,.367,12,1},{.606,.407,12,1},{.717,.393,12,1},{.720,.530,12,2},{.755,.505,12,2},{.680,.530,12,2},{.339,.718,12,3},{.338,.675,12,3},{.651,.559,19,1},{.609,.496,19,1},{.595,.463,19,1},{.474,.637,19,2},{.484,.720,19,2},{.383,.745,19,2},{.495,.670,19,2},{.526,.362,19,3},{.552,.339,19,3},{.544,.371,19,3},{.24,.65,19,4},{.85,.32,19,5}},
davonswatch_base={{.708,.665,9,4},{.687,.962,9,4},{.859,.830,9,4},{.117,.332,9,6},{.256,.679,8,1},{.504,.931,8,1},{.799,.395,19,5},{.464,.409,19,5},{.634,.592,19,5},{.706,.237,19,5}},
ebonheart_base={{.632,.579,20,5},{.455,.755,20,5},{.535,.535,20,5},{.272,.396,20,5}},
kragenmoor_base={{.515,.367,19,4},{.597,.623,19,4},{.702,.497,19,4},{.257,.524,19,4}},
hightidehollow_base={{.140,.328,9,3}},
innerseaarmature_base={{.539,.229,12,1}},
mephalasnest_base={{.564,.292,8,2}},
softloamcavern_base={{.428,.435,10,3}},
fungalgrotto_base={{.331,.785,11,1}},
stormhaven_base={{.480,.602,10,6},{.245,.198,2,1},{.179,.232,2,1},{.212,.225,2,1},{.180,.472,2,2},{.202,.441,2,2},{.166,.510,2,3},{.200,.594,2,3},{.181,.620,2,3},{.135,.580,2,3},{.262,.299,2,4},{.310,.350,2,4},{.320,.316,2,4},{.299,.286,2,4},{.382,.390,2,5},{.556,.417,2,5},{.329,.374,2,5},{.349,.349,2,5},{.369,.352,2,5},{.272,.434,2,6},{.360,.423,2,6},{.323,.471,2,6},{.279,.493,2,7},{.251,.489,2,7},{.214,.536,2,7},{.281,.529,2,7},{.303,.588,2,8},{.273,.656,2,8},{.333,.663,2,8},{.302,.635,2,8},{.376,.651,2,9},{.395,.594,2,9},{.354,.565,2,9},{.341,.608,2,9},{.236,.275,2,10},{.208,.298,2,10},{.17,.28,2,10},{.261,.413,8,3},{.256,.362,8,3},{.236,.328,8,3},{.256,.391,8,3},{.147,.335,8,4},{.161,.303,8,4},{.149,.348,8,4},{.50,.58,10,4},{.476,.633,10,6},{.446,.607,10,6},{.562,.577,11,9},{.461,.491,12,4},{.408,.510,12,4},{.486,.511,12,4},{.417,.414,12,5},{.416,.458,12,5},{.449,.415,12,5},{.538,.347,12,6},{.422,.352,12,6},{.485,.358,12,6},{.418,.547,15,1},{.435,.582,15,1},{.461,.553,15,1},{.667,.366,15,2},{.654,.347,15,2},{.641,.391,15,2},{.672,.395,15,2},{.736,.437,15,3},{.716,.450,15,3},{.775,.412,15,4},{.773,.447,15,4},{.805,.428,15,4},{.812,.459,15,5},{.738,.472,15,5},{.785,.495,15,5},{.654,.592,15,6},{.659,.539,15,6},{.683,.599,15,6},{.692,.558,15,6},{.744,.507,15,7},{.703,.514,15,7},{.746,.541,15,7},{.781,.539,15,7},{.839,.464,15,8},{.884,.449,15,8},{.878,.442,15,8},{.885,.498,15,8},{.527,.384,16,1},{.495,.403,16,1},{.532,.460,16,2},{.574,.501,16,2},{.587,.463,16,2},{.553,.376,16,3},{.571,.368,16,3},{.605,.422,16,3},{.618,.363,16,3},{.695,.425,16,4},{.686,.464,16,4},{.629,.514,16,5},{.647,.484,16,5},{.700,.493,16,5},{.655,.510,16,5},{.443,.545,12,4}},
alcairecastle_base={{.603,.351,2,1},{.863,.293,2,1},{.770,.593,2,10},{.496,.753,2,10}},
koeglinvillage_base={{.245,.672,2,2},{.525,.303,2,2}},
wayrest_base={{.226,.410,10,4},{.610,.298,10,4},{.308,.212,10,4},{.465,.564,10,5},{.827,.374,10,5},{.075,.660,10,6},{.215,.096,15,1},{.970,.454,15,6},{.361,.080,16,2},{.486,.115,9,9}},
wayrestsewers_base={{.830,.100,11,9}},
therift_base={{.497,.291,24,1},{.482,.280,24,1},{.510,.333,24,1},{.589,.344,24,2},{.582,.268,24,2},
--{.617,.285,24,2},{.646,.275,24,2},
{.619,.522,24,3},{.543,.532,24,3},{.558,.502,24,3},{.586,.488,24,3},{.834,.534,24,4},{.836,.571,24,4},{.851,.524,24,4},{.849,.521,24,4},{.412,.530,24,5},{.390,.438,24,5},{.365,.474,24,5},{.433,.478,24,5},{.512,.550,24,6},{.510,.601,24,6},{.476,.603,24,6},{.475,.557,24,6},{.183,.407,24,7},{.197,.421,24,7},{.201,.392,24,7},{.212,.403,24,7},{.376,.316,24,8},{.488,.401,24,8},{.444,.353,24,8},{.470,.432,24,8},{.685,.515,24,9},{.721,.509,24,9},{.655,.311,24,10},{.670,.289,24,10},{.734,.401,12,13},{.718,.404,12,13},{.773,.397,12,13},{.393,.562,12,14},{.398,.577,12,14},{.419,.567,12,14},{.385,.574,12,14},{.716,.665,12,15},{.736,.635,12,15},{.361,.524,12,15},{.654,.618,12,15},{.370,.263,12,16},{.294,.270,12,16},{.07,.483,13,9},{.923,.623,14,1},{.898,.587,14,1},{.859,.592,14,1},{.110,.451,14,2},{.130,.411,14,2},{.789,.502,14,3},{.821,.489,14,3},{.777,.450,14,3},{.685,.375,14,4},{.645,.369,14,4},{.647,.404,14,4},{.80,.62,14,5},{.836,.613,14,5},{.783,.602,14,5},{.157,.448,14,6},{.164,.475,14,6},{.180,.479,14,6},{.209,.463,14,6},{.191,.335,14,7},{.251,.273,14,7},{.198,.310,14,7},{.157,.262,14,7},{.658,.574,14,8},{.719,.559,14,8},{.082,.237,14,9},{.083,.273,14,9},{.120,.322,14,9},{.092,.296,14,9},{.317,.423,14,10},{.371,.388,14,10},{.329,.435,14,10},{.259,.413,18,7},{.233,.392,18,7},{.504,.443,18,8},{.498,.471,18,8},{.519,.470,18,8},{.531,.403,18,9},{.498,.367,18,9},{.862,.630,18,10},{.806,.680,18,10},{.806,.684,18,10},{.891,.646,11,17}},
riften_base={{.552,.677,24,9},{.813,.634,24,9},{.298,.551,24,9}},
shorsstone_base={{.354,.586,24,10},{.451,.434,24,10},{.566,.540,24,10}},
nimalten_base={{.494,.523,18,7},{.606,.619,18,7},{.582,.380,18,7},{.443,.489,18,7}},
avancheznel_base={{.770,.526,12,14}},
brokenhelm_base={{.305,.582,14,5}},
ebonmeretower_base={{.342,.378,18,8}},
fallowstonevault_base={{.101,.448,24,2}},
forelhost_base={{.281,.613,14,5}},
fortgreenwall_base={{.454,.672,12,13}},
snaplegcave_base={{.74,.59,12,16}},
trolhettacave_base={{.502,.261,18,10}},
blessedcrucible2_base={{.240,.443,11,17}},
blessedcrucible4_base={{.240,.443,11,17}},
blessedcrucible5_base={{.240,.443,11,17}},
blessedcrucible6_base={{.240,.443,11,17}},
blessedcrucible7_base={{.240,.443,11,17}},
wrothgar_base={{.634,.309,11,5},{.649,.329,11,5},{.476,.545,16,7},{.462,.511,16,7},{.460,.457,16,7},{.510,.694,14,2},{.806,.325,8,3},{.730,.257,8,3},{.283,.707,19,9},{.286,.694,19,9}},
abagarlas_base={{.247,.548,29,1}},
mzendeldt_base={{.39,.92,29,2}},
chateaumasterbedroom_base={{.422,.482,7,2}},
circusofcheerfulslaughter_base={{.279,.699,7,3}},
gladeofthedivineshivering_base={{.516,.561,7,4}},
cheesemongershollow_base={{.790,.253,7,1}},
dbsanctuary_base={{.802,.532,16,9}},
--vvardenfell={{.648,.571,8,5},{.403,.808,20,3},{.319,.627,8,4},{.441,.747,10,10},{.557,.754,8,5},{.595,.756,8,5},{.627,.813,20,8},{.720,.828,22,9},{.778,.715,23,1},{.879,.705,11,6},{.901,.533,23,1},{.713,.456,23,9},{.750,.259,23,1},{.447,.206,20,8},{.423,.195,20,8},{.405,.267,8,4},{.288,.220,10,10},{.242,.23,11,6},{.288,.289,23,1},{.169,.289,8,4},{.329,.474,23,9}},
vvardenfell_base={{.404,.809,20,3},{.882,.612,20,3},{.34,.528,20,3},{.502,.244,8,4},{.405,.269,8,4},{.32,.627,8,4},{.169,.291,8,4},{.648,.57,8,5},{.557,.756,8,5},{.74,.53,8,5},{.597,.76,8,5},{.29,.22,10,10},{.78,.62,10,10},{.441,.747,10,10},{.878,.706,11,6},{.741,.834,11,6},{.243,.231,11,6},{.652,.28,11,6},{.627,.813,20,8},{.444,.206,20,8},{.67,.849,20,8},{.423,.198,20,8},{.485,.65,22,9},{.165,.374,22,9},{.72,.828,22,9},{.286,.29,23,1},{.778,.715,23,1},{.751,.26,23,1},{.9,.534,23,1},{.607,.911,23,3},{.311,.338,23,3},{.389,.722,23,3},{.579,.7,23,3},{.193,.427,23,9},{.33,.475,23,9},{.686,.622,23,9},{.712,.456,23,9}},
--Need to confirm:
--["coldharbour"]={{.683,.806}},
hewsbane_base={{.382,.595,11,3},{.446,.592,18,5}},
}
end
local TreasureMaps
local function Load_TreasureMaps()
TreasureMaps={
u48_overland_base={--Provided by Gamer1986PAN
{.330,.572,217926},--Solstice Treasure Map I
{.396,.767,217927},--Solstice Treasure Map II
{.402,.377,217928},--Solstice Treasure Map III
{.774,.55,223773},--Solstice Treasure Map IV
{.81,.323,223774},--Solstice Treasure Map V
{.725,.678,223772},--Solstice Treasure Map VI
{.462,.595,217930,1},--Solstice Blacksmith Survey
{.375,.474,217934,1},--Solstice Woodworker Survey
{.435,.672,217933,1},--Solstice Jewelry Crafting Survey
{.417,.708,217931,1},-- SolsticeClothier Survey
{.461,.734,217932,1},--Solstice Enchanter Survey
{.496,.526,217929,1}},--Solstice Alchemist Survey
westwealdoverland_base={--Provided by Gamer1986PAN
{.742,.164,206535},--West Weald Pre-Purchase Treasure Map I
{.410,.573,206536},--West Weald Pre-Purchase Treasure Map II
{.455,.693,206537},--West Weald Pre-Purchase Treasure Map III
{.673,.203,207964},--West Weald Treasure Map I
{.873,.609,207965},--West Weald Treasure Map II
{.531,.668,207966},--West Weald Treasure Map III
{.631,.582,207967},--West Weald Treasure Map IV
{.201,.537,207968},--West Weald Treasure Map V
{.587,.371,207969},--West Weald Treasure Map VI
{.566,.328,207990,1},--Blacksmith Survey: West Weald
{.592,.645,166456,1},--Woodworker Survey: West Weald
{.927,.674,207993,1},--Jewelry Crafting Survey: West Weald
{.272,.579,207991,1},--Clothier Survey: West Weald
{.482,.786,207992,1},--Enchanter Survey: West Weald
{.539,.483,207989,1},--Alchemist Survey: West Weald
{.769,.506,207971},-- Whitestrake Ascendant Clue
{.662,.146,207972}},-- Morihaus, Sacred Bull Clue
u38_telvannipeninsula_base={--Provided by Gamer1986PAN
{.374,.621,196201},--Telvanni Peninsula CE Treasure Map I
{.662,.664,196202},--Telvanni Peninsula CE Treasure Map II
{.626,.584,198097},--Telvanni Peninsula Treasure Map I
{.769,.540,198098},--Telvanni Peninsula Treasure Map II
{.637,.498,198099},--Telvanni Peninsula Treasure Map III
{.289,.385,198100},--Telvanni Peninsula Treasure Map IV
{.732,.551,198291,1},--Blacksmith Survey: Telvanni Peninsula
{.597,.504,198297,1},--Woodworker Survey: Telvanni Peninsula
{.488,.756,198294,1},--Jewelry Crafting Survey: Telvanni Peninsula
{.214,.456,197842}}, -- Hand of Almalexia Clue
u38_apocrypha_base={--Provided by Gamer1986PAN
{.384,.465,196203},--Apocrypha CE Treasure Map
{.754,.400,198101},--Apocrypha Treasure Map I
{.454,.338,198102},--Apocrypha Treasure Map II
{.798,.7089,198290,1},--Clothier Survey: Apocrypha
{.696,.4008,198289,1},--Enchanter Survey: Apocrypha
{.400,.388,198288,1}},--Alchemist Survey: Apocrypha
u36_galenisland_base={--Provided by art1ink
{.44,.247,192370},--Galen Treasure Map I
{.402,.414,192371},--Galen Treasure Map II
{.593,.355,191158}},--Druid King Vestments Clue (Galen and Y'ffelon)
u34_gonfalonbaycity_base={--Provided by art1ink
{.92,.63,187668}},--High Isle CE Treasure Map I
u34_systreszone_base={--Provided by art1ink
{.156,.779,187906},--Knight Commander Clue (High Isle and Amenos)
{.538,.629,188191,1},--Alchemy Survey (Provided by ApoAlaia)
{.671,.343,188193,1},--Blacksmith Survey
{.897,.373,188194,1},--Clothier Survey
{.292,.405,188195,1},--Enchanter Survey
{.415,.806,188196,1},--Jewelry Survey
{.242,.530,188197,1},--Woodworker Survey
{.601,.868,187668},--High Isle CE Treasure Map I
{.243,.832,187669},--High Isle CE Treasure Map II
{.319,.825,187670},--High Isle CE Treasure Map III
{.168,.537,187671},--High Isle Treasure Map I
{.934,.321,187672},--High Isle Treasure Map II
{.74,.316,187673},--High Isle Treasure Map III
{.674,.245,187674},--High Isle Treasure Map IV
{.61,.749,187675},--High Isle Treasure Map V
{.459,.606,187676}},--High Isle Treasure Map VI
u32deadlandszone_base={--Provided by art1ink
{.245,.806,183005},--The Deadlands Treasure Map I
{.763,.385,183006}},--The Deadlands Treasure Map II
blackwood_base={--Provided by Shantoo
{.366,.19,178465,1},--Woodworker Survey
{.564,.146,178468,1},--Enchanter Survey
{.732,.558,178466,1},--Jewellery Survey
{.519,.651,178464,1},--Blacksmith Survey
{.463,.449,178467,1},--Clothier Survey
{.746,.803,178469,1},--Alchemy Survey
--Provided by art1ink:
{.311,.647,175547},--Treasure Map I
{.149,.441,175548},--Treasure Map II
{.822,.766,175549},--Treasure Map III
{.554,.149,175550},--Treasure Map IV
{.527,.7,175551},--Treasure Map V
{.389,.102,175552},--Treasure Map VI
{.765,.854,175544},--CE Treasure Map I
{.651,.427,175545},--CE Treasure Map II
{.317,.354,175546}},--CE Treasure Map III
reach_base={{.386,.681,171474}},u28_blackreach_base={{.156,.725,171475}},--Provided by SuppeFuss165
westernskryim_base={{.33,.297,166460,1},{.573,.68,166461,1},{.194,.430,166462,1},{.755,.571,166465,1},{.562,.488,166459,1},{.44,.58,166464,4},{.407,.51,166035},{.54,.4627,166040},{.537,.591,166041},{.289,.62,166042},{.264,.554,166043}},
blackreach_base={{.824,.482,166036},{.894,.554,166037},{.21,.674,166038},{.224,.587,166039}},
southernelsweyr_base={{.468,.636,156716},{.293,.256,156715}},
elsweyr_base={{.319,.725,147922},{.699,.251,147923},{.811,.361,147924},{.6116,.4083,151613},{.4213,.2241,151614},{.4007,.5826,151615},{.2691,.7504,151616},{.4872,.6790,151617},{.6343,.4535,151618},{.4410,.3880,151602,1},{.3157,.5561,151599,1},{.4283,.4209,151601,1},{.2685,.4400,151598,1},{.4918,.6791,151600,1},{.6120,.6430,151603,4}},
murkmire_base={{.546,.378,145510},{.45,.408,145512}},
summerset_base={{.335,.324,139008},{.204,.626,139009},{.598,.56,139007},{.486,.197,43748},{.367,.4,43750},{.356,.568,43751},{.169,.32,43752},{.672,.782,43753},{.701,.678,43749}},
khenarthisroost_base={{.611,.757,43695},{.225,.314,43696},{.410,.584,43697},{.773,.337,43698},{.616,.832,44939},{.399,.366,45010}},
auridon_base={
{.512,.906,187892},--Summerset (Raid) Sacking Clue (Auridon)
{.577,.328,187894},--Psijic Relicmaster Clue (Auridon, Wansalen)
{.2,.217,153640,"staff"},{.493,.888,43625},{.485,.641,43626},{.441,.507,43627},{.664,.411,43628},{.5,.253,43629},{.335,.127,43630},{.685,.963,44927},{.545,.302,57744,1},{.447,.285,57733,1},{.548,.465,57741,1},{.635,.695,57687,1},{.408,.700,57738,1},{.399,.61,139422,4}},
grahtwood_base={
{.428,.569,188203},--Grand Larceny Clue (Grahtwood)
{.395,.675,43631},{.649,.477,43632},{.629,.381,43633},{.473,.340,43634},{.355,.356,43635},{.469,.471,43636},{.312,.600,44937},{.767,.469,57747,1},{.314,.582,57750,1},{.457,.787,57754,1},{.612,.380,57771,1},{.425,.264,57816,1},{.389,.393,139425,4}},
eldenrootgroundfloor_base={{.882,.410,43632}},
greenshade_base={
{.264,.144,187902},--Serpentguard Rider Clue (Greenshade)
{.654,.834,43637},{.722,.741,43638},{.363,.505,43639},{.340,.323,43640},{.250,.149,43641},{.597,.383,43642},{.593,.811,44938},{.556,.395,57757,1},{.764,.826,57774,1},{.599,.627,57788,1},{.502,.289,57802,1},{.299,.813,57819,1},{.231,.401,139427,4}},
malabaltor_base={{.825,.446,153644,"2hsword"},{.202,.499,43643},{.054,.477,43644},{.501,.681,43645},{.653,.703,43646},{.800,.286,43647},{.662,.230,43648},{.123,.525,44940},{.802,.161,57777,1},{.277,.627,57760,1},{.832,.494,57791,1},{.584,.797,57805,1},{.585,.586,57822,1},{.413,.658,139430,4}},
velynharbor_base={{.208,.358,43644},{.513,.564,44940}},
reapersmarch_base={
{.279,.158,3943},--Lantern of the Endless" Clue
{.324,.521,188204},--Ring's Guile Clue (Reaper's March)
{.298,.153,153645,"bow"},{.378,.431,43649},{.334,.127,43650},{.270,.651,43651},{.441,.692,43652},{.551,.416,43653},{.668,.240,43654},{.408,.543,44941},{.329,.736,57808,1},{.592,.518,57763,1},{.300,.361,57780,1},{.645,.220,57793,1},{.428,.848,57825,1},{.247,.531,139432,4}},
rawlkha_base={{.075,.450,44941},{-1.209,.357,139432,4}},
bleakrock_base={{.438,.406,43699},{.426,.220,43700},{.463,.649,44931}},
bleakrockvillage_base={{.554,.671,44931}},
balmora_base={{.256,.526,187888}},--House Embassy Clue (Vvardenfell)
balfoyen_base={{.600,.709,43701},{.24,.53,43702},{.52,.42,44928}},
stonefalls_base={
{.940,.373,187726},--Blackfeather Knave Clue (Stonefalls, Crow's Wood)
{.823,.401,153648,"1haxe"},{.793,.575,43655},{.603,.489,43656},{.471,.592,43657},{.177,.451,43658},{.193,.550,43659},{.362,.702,43660},{.520,.612,44944},{.671,.574,57737,1},{.311,.435,57740,1},{.159,.559,57743,1},{.559,.390,57746,1},{.747,.582,57735,1},{.683,.639,139424,4}},
ebonheart_base={{.540,.091,57746,1}},
deshaan_base={
{.18,.48,187890},--Hlaalu Councilor Clue (Deshaan)
{.528,.571,197843},--Mercymother Elite Clue
{.261,.552,43661},{.186,.474,43662},{.465,.407,43663},{.758,.561,43664},{.901,.551,43665},{.792,.509,43666},{.352,.640,44934},{.476,.420,57748,1},{.787,.408,57751,1},{.238,.481,57755,1},{.148,.496,57772,1},{.637,.550,57817,1},{.485,.615,139426,4}},
shadowfen_base={{.483,.701,153647,"shield"},{.369,.150,43667},{.708,.392,43668},{.704,.701,43669},{.609,.611,43670},{.406,.469,43671},{.238,.564,43672},{.642,.455,44943},{.751,.430,57758,1},{.358,.265,57775,1},{.795,.852,57789,1},{.400,.695,57803,1},{.580,.679,57820,1},{.888,.686,139428,4}},
eastmarch_base={{.431,.587,153643,"2haxe"},{.441,.374,43673},{.313,.458,43674},{.430,.591,43675},{.366,.598,43676},{.736,.660,43677},{.605,.539,43678},{.713,.583,44935},{.680,.612,57761,1},{.379,.604,57778,1},{.353,.288,57801,1},{.530,.414,57807,1},{.452,.497,57823,1},{.392,.686,139440,4}},
therift_base={
{.541,.391,187898},--Blood Sacrifice Clue (The Rift)
{.516,.599,3347},--Unfathomable Secrets" Clue
{.354,.336,194360},--Rift Treasure Map, Scrivener's Treasure
{.741,.378,43679},{.471,.433,43680},{.227,.362,43681},{.479,.556,43682},{.838,.571,43683},{.751,.639,43684},{.581,.609,44947},{.629,.357,57765,1},{.417,.422,57782,1},{.714,.558,57794,1},{.151,.296,57809,1},{.497,.336,57826,1},{.803,.42,139433,4}},
nimalten_base={{.415,.323,43681}},
strosmkai_base={
{.085,.599,188205},--Grand Oratory Clue (Stros M'Kai)
{.545,.640,43691},{.098,.612,43692},{.70,.33,44946}},
betnihk_base={{.173,.313,43693},{.568,.875,43694},{.455,.436,44930}},
glenumbra_base={
{.672,.364,187886},--Murder of Crows Clue (Glenumbra)
{.607,.204,153642,"dagger"},{.526,.761,43507},{.492,.454,43525},{.659,.261,43527},{.733,.528,43600},{.275,.528,43509},{.515,.254,43526},{.703,.466,44936},{.715,.303,57734,1},{.414,.596,57739,1},{.646,.503,57742,1},{.343,.493,57745,1},{.365,.840,57736,1},{.222,.514,139423,4}},
stormhaven_base={{.231,.522,43601},{.256,.346,43602},{.402,.473,43603},{.419,.592,43604},{.690,.501,43605},{.798,.519,43606},{.475,.447,44945},{.340,.565,57749,1},{.344,.344,57752,1},{.268,.316,57756,1},{.794,.500,57773,1},{.571,.446,57818,1},{.261,.456,139408,4}},
rivenspire_base={
{.713,.73,191157},--Wispheart Totem Clue (Rivenspire)
{.706,.696,153646,"1hhammer"},{.328,.509,43607},{.177,.628,43608},{.717,.436,43609},{.720,.719,43610},{.758,.319,43611},{.409,.299,43612},{.759,.162,44942},{.297,.641,57759,1},{.806,.329,57776,1},{.692,.624,57790,1},{.618,.431,57804,1},{.544,.643,57821,1},{.674,.117,139429,4}},
northpoint_base={{.276,.177,44942}},
alikr_base={
{.713,.57,188206},-- Ansei's Victory Clue (Alik'r Desert)
{.854,.557,153639,"1hsword"},{.380,.699,43613},{.113,.521,43614},{.626,.630,43615},{.586,.256,43616},{.786,.525,43617},{.717,.469,43618},{.324,.367,44926},{.613,.610,57762,1},{.415,.632,57779,1},{.150,.482,57792,1},{.782,.362,57806,1},{.587,.379,57824,1},{.9,.532,139431,4}},
sentinel_base={{.774,.050,44926}},
kozanset_base={{.226,.596,43618}},
evermore_base={{.191,.648,57781,1}},
bangkorai_base={
{.407,.484,190927},--Legion's Arrival Clue (Bangkorai)
{.522,.544,187904},--Knights of Saint Pelin Clue (Bangkorai)
{.59,.4,153641,"2hhammer"},{.433,.270,43619},{.614,.208,43620},{.718,.383,43621},{.325,.455,43622},{.329,.693,43623},{.644,.692,43624},{.609,.759,44929},{.527,.162,57810,1},{.580,.376,57764,1},{.358,.384,57781,1},{.473,.615,57795,1},{.670,.702,57827,1},{.467,.693,139434,4}},
coldharbour_base={
{.657,.376,187896},--Ceporah's Insight Clue (Coldharbour, The Wailing Maw)
{.406,.832,43685},{.409,.568,43686},{.603,.692,43687},{.755,.776,43688},{.432,.454,43689},{.497,.399,43690},{.552,.414,44932},{.745,.664,57796,1},{.731,.703,57797,1},{.672,.760,57766,1},{.630,.699,57767,1},{.248,.618,57811,1},{.261,.676,57812,1},{.413,.775,57783,1},{.426,.700,57784,1},{.454,.505,57828,1},{.550,.447,57829,1},{.546,.74,139435,4},{.413,.813,139436,4}},
crowswood_base={{.272,.752,187726}},--Blackfeather Knave Clue (Stonefalls, Crow's Wood)
ava_whole={{.407,.490,43703},{.511,.820,43704},{.273,.699,43705},{.637,.752,43706},{.486,.535,43707},{.239,.555,43708},{.537,.144,43709},{.185,.383,43710},{.314,.373,43711},{.305,.167,43712},{.379,.153,43713},{.474,.176,43714},{.807,.269,43715},{.690,.510,43716},{.674,.470,43717},{.679,.632,43718},{.772,.467,43719},{.736,.514,43720}},
craglorn_base={{.286,.621,43721},{.418,.475,43722},{.705,.559,43723},{.655,.671,43724},{.596,.368,43725},{.360,.448,43726},{.680,.375,57798,1},{.464,.328,57799,1},{.435,.448,57800,1},{.461,.535,57768,1},{.398,.480,57769,1},{.310,.458,57770,1},{.089,.338,57830,1},{.653,.368,57831,1},{.424,.506,57832,1},{.342,.563,57785,1},{.539,.490,57786,1},{.201,.409,57787,1},{.582,.524,57813,1},{.169,.377,57814,1},{.676,.429,57815,1},{.75,.463,139437,4},{.352,.54,139439,4},{.441,.673,139438,4}},
wansalen_base={{.311,.864,187894}},--Psijic Relicmaster Clue (Auridon, Wansalen)
wailingmaw_base={{.394,.692,187896}},--Ceporah's Insight Clue (Coldharbour, The Wailing Maw)
wrothgar_base={
{.384,.809,187900},--Hagraven Matron Clue (Wrothgar)
{.479,.786,43727},{.764,.565,43728},{.272,.678,43729},{.444,.485,43730},{.730,.318,43731},{.185,.760,43732},{.461,.589,71065,1},{.506,.648,71066,1},{.624,.263,71067,1},{.133,.758,71068,1},{.478,.552,71069,1},{.808,.395,71070,1},{.606,.325,71080,1},{.545,.520,71081,1},{.820,.308,71082,1},{.235,.706,71083,1},{.787,.273,71084,1},{.188,.805,71085,1},{.205,.819,71086,1},{.437,.668,71087,1},{.689,.443,71088,1},{.823,.588,139441,4},{.444,.589,139442,4},{.193,.681,139443,4}},
morkul_base={{-.067,.687,43730}},
hewsbane_base={{.414,.844,43733},{.386,.580,43734}},
goldcoast_base={{.644,.329,43735},{.488,.321,43736}},
vvardenfell_base={
{.367,.654,187888},--House Embassy Clue (Vvardenfell)
{.44,.243,126122,1},{.841,.731,126111,1},{.672,.627,126110,1},{.291,.323,126113,1},{.337,.774,126112,1},{.662,.528,43743},{.634,.700,43744},{.283,.571,43745},{.666,.872,43737},{.755,.315,43738},{.197,.430,43739},{.448,.693,43740},{.564,.256,43741},{.668,.719,43742},{.441,.244,12612,1},{.841,.731,12611,1},{.290,.325,12611,1},{.671,.626,12611,1},{.336,.773,12611,1},{.174,.409,139444,4}},
clockwork_base={{.181,.597,43746},{.803,.424,43747}},
}
end
local UnknownPOI
local function Load_UnknownPOI()
UnknownPOI={
[1502]={--Seasons of the Worm Cult
[51]={215492,5},
[74]={215112,3},
[75]={215872,7},
},
[1443]={--Gold Road
[3]={205786,5},
[4]={205406,3},
[5]={206166,7},
},
[1413]={--Apocrypha
[18]={195335,7},
[19]={194575,5},
},
[1414]={--Telvanni Peninsula
[15]={194955,3},
},
[1383]={--Galen and Y'ffelon
[8]={191625,3},
[9]={191245,3},
[10]={192005,3},
},
[1318]={ --High Isle
[36]={185164,5},
[37]={184784,3},
[38]={185544,7},
},
[1286]={ --The Deadlands
[19]={178819,3},
[20]={179193,7},
},
[1283]={ --The Shambles
[1]={179567,5},
},
[1261]={ --Blackwood
[50]={173216,5},
[51]={172842,7},
[52]={172468,3},
},
[1208]={
[11]={168760,9},
},
[1207]={--The Reach
[4]={168386,6},
[17]={168012,3},
},
[1161]={--Greymoor caverns
[22]={163070,3},
},
[1160]={--Western Skryim
[48]={161234,5},
[49]={161608,7},
},
[726]={--Murkmire
[17]={143544,4},
[18]={143174,2},
[19]={142804,7},
},
[1027]={--Artaeum
[1]={136080,6},
},
[1011]={--Summerset
[33]={135730,3},
[34]={136430,9},
},
[3]={--Glenumbra
[37]=13981, -- The Lover
[38]=13976, -- The Lady
[56]={43815,2},
[60]={43803,2},
[61]={43871,2},
},
[101]={--Eastmarch
[2]=13975, -- The Thief
[3]=13940, -- The Warrior
[4]=13980, -- The Ritual
[52]={44019,5},
[54]={44013,5},
[55]={43831,5},
},
[103]={--The Rift
[20]=13977, -- The Steed
[43]=13979, -- The Apprentice
[53]={44001,6},
[57]={43859,6},
[59]={44007,6},
},
[104]={--Alik'r Desert
[39]=13940, -- The Warrior
[40]=13980, -- The Ritual
[41]=13975, -- The Thief
[54]={44013,5},
[55]={44019,5},
[59]={43831,5},
},
[41]={--Stonefalls
[32]=13976, -- The Lady
[33]=13981, -- The Lover
[54]={43803,2},
[56]={43815,2},
[59]={43871,2},
},
[684]={--Wrothgar
[51]={69949,3},
[52]={69606,6},
[53]={70642,9},
},
[888]={--Craglorn
[12]={58153,9},
[43]={54787,8},
},
[108]={--Greenshade
[26]=13982, -- The Atronach
[27]=13974, -- The Serpent
[28]=13984, -- The Shadow
[50]={43819,4},
[52]={43847,4},
[55]={43995,4},
},
[117]={--Shadowfen
[17]=13982, -- The Atronach
[18]=13984, -- The Shadow
[19]=13974, -- The Serpent
[50]={43847,4},
[57]={43995,4},
[59]={43819,4},
},
[584]={--Imperial City
[22]={60618,7},
[23]={60280,5},
[24]={60973,9},
},
[816]={--Hew's Bane
[19]={72502,9},
[21]={71795,5},
[24]={72145,7},
},
[823]={--Goald Coast
[18]={75397,5},
[19]={75747,7},
[20]={76120,9},
},
[19]={--Stormhaven
[36]=13985, -- The Tower
[37]=13943, -- The Mage
[38]=13978, -- The Lord
[56]={43977,3},
[57]={43827,3},
[59]={43807,3},
},
[20]={--Rivenspire
[28]=13982, -- The Atronach
[29]=13984, -- The Shadow
[30]=13974, -- The Serpent
[52]={43847,4},
[53]={43819,4},
[57]={43995,4},
},
[181]={--Cyrodiil
[67]=13979, -- The Apprentice
[68]=13982, -- The Atronach
[69]=13976, -- The Lady
[70]=13940, -- The Warrior
[71]=13943, -- The Mage
[72]=13975, -- The Thief
[73]=13981, -- The Lover
[74]=13974, -- The Serpent
[75]=13980, -- The Ritual
[76]=13985, -- The Tower
[77]=13977, -- The Steed
[78]=13984, -- The Shadow
[107]={159174,3}, -- Dauntless Combatant
[108]={158431,3}, -- Critical Riposte
[109]={158800,3}, -- Unchained Aggressor
},
[57]={--Deshaan
[14]=13985, -- The Tower
[15]=13943, -- The Mage
[16]=13978, -- The Lord
[51]={43807,3},
[52]={43977,3},
[53]={43827,3},
},
[58]={--Malabal Tor
[11]=13975, -- The Thief
[12]=13980, -- The Ritual
[13]=13940, -- The Warrior
[53]={44013,5},
[56]={44019,5},
[58]={43831,5},
},
[347]={--Coldharbour
[47]={43971,8},
[56]={43965,8},
},
[92]={--Bangkorai
[17]=13977, -- The Steed
[18]=13979, -- The Apprentice
[49]={43859,6},
[55]={44001,6},
[57]={44007,6},
},
[381]={--Auridon
[12]=13976, -- The Lady
[22]=13981, -- The Lover
[50]={43815,2},
[55]={43871,2},
[56]={43803,2},
},
[382]={--Reaper's March
[27]=13977, -- The Steed
[28]=13979, -- The Apprentice
[48]={43859,6},
[51]={44007,6},
[52]={44001,6},
},
[383]={-- Grahtwood
[12]=13985,	-- The Tower
[13]=13943,	-- The Mage
[14]=13978, -- The Lord
[49]={43807,3},
[52]={43827,3},
[55]={43977,3},
},
[849]={-- Vvardenfell
[44]={121551,3},
[45]={121921,8},
[46]={122251,6},
},
[980]={-- Clockwork City
[19]={130460,2}, -- Innate Axiom
[20]={131168,6}, -- Mechanical Acuity
},
[981]={-- Brass Fortress
[3]={130803,4},	-- Fortified Brass
},
[1086]={-- Northern Elsweyr
[26]={148331,5},
[27]={147961,8},
[28]={148701,3},
},
[1133]={-- Southern Elsweyr
[11]={156165,9},
[12]={155417,3},
},
[1146]={--Dragonguard Sanctum
[2]={155888,6},
},
}
end
--function ShowPoiIcons()for i,icon in pairs(UnknownPOItexture) do d("["..i.."]|t26:26:"..icon.."|t")end end
local MundusDescription={
[13940]="Increases Weapon Damage",
[13943]="Increases Maximum Magicka",
[13974]="Increases Stamina recovery",
[13975]="Increases Critical Strike chance",
[13976]="Increases Physical and Spell Resistance",
[13977]="Increases run speed by 5% & increases Health recovery",
[13978]="Increases Maximum Health",
[13979]="Increases Spell Damage",
[13980]="Increases healing effectiveness",
[13981]="Increases Physical and Spell Penetration",
[13982]="Increases Magicka recovery",
[13984]="Increases Critical Strike damage",
[13985]="Increases Maximum Stamina",
}
local ChestData
local function Load_ChestData()
ChestData={
--anvilcity={[1]={{.906,.060}},[2]={{.399,.413},{.463,.197},{.834,.371},{.464,.330},{.208,.237},{.580,.559},{.468,.365},{.531,.194},{.324,.162},{.363,.503},{.327,.489}}},
["aba-loria_base"]={
[1]={{.339,.543},{.149,.472},{.602,.205},{.248,.588},{.438,.297},{.880,.542},{.445,.302},{.782,.630},{.674,.720},{.785,.637},{.160,.471},{.495,.447},{.096,.305},{.125,.398},{.780,.586},{.237,.755},{.256,.579},{.234,.835},{.674,.558},{.419,.865},{.682,.557},{.601,.213},{.348,.226},{.775,.642},{.162,.461},{.346,.545},{.592,.387},{.118,.396},{.232,.760},{.888,.544},{.397,.160},{.346,.550},{.102,.314},{.400,.153},{.749,.568},{.888,.537},{.478,.446},{.104,.300},{.775,.576},{.438,.313},{.757,.573}}},
abahslanding_base={
[1]={{.097,.726},{.153,.954},{.115,.891},{.538,.935},{.118,.868},{.166,.682},{.242,.849}},
[2]={{.506,.266},{.301,.453},{.368,.278},{.364,.845},{.345,.423},{.595,.249},{.595,.443}}},
aetherianarchiveend_base={
[1]={{.037,.747},{.356,.752},{.334,.720},{.354,.723},{.347,.730},{.350,.743},{.357,.740},{.325,.752},{.333,.730},{.322,.729},{.337,.744},{.311,.737},{.345,.758},{.367,.738},{.365,.758},{.313,.721},{.354,.784},{.324,.737},{.301,.737},{.342,.738},{.313,.729},{.298,.750},{.360,.767},{.331,.766},{.347,.750},{.305,.778},{.311,.744},{.341,.778}}},
aetherianarchiveislanda_base={
[1]={{.618,.833},{.626,.422},{.600,.900},{.622,.417},{.631,.414},{.730,.898},{.717,.886},{.413,.438},{.602,.495},{.613,.839},{.525,.318},{.701,.579},{.066,.419},{.600,.829},{.590,.827}}},
aetherianarchiveislandb_base={
[1]={{.255,.424},{.267,.427},{.024,.419},{.240,.409},{.238,.399},{.091,.195},{.620,.335},{.221,.399},{.226,.421},{.399,.835},{.104,.190},{.606,.332},{.406,.830},{.230,.396}}},
aetherianarchiveislandc_base={
[1]={{.294,.822},{.583,.395},{.577,.402},{.303,.824},{.298,.817},{.587,.403},{.583,.516},{.656,.191},{.494,.441},{.548,.219},{.248,.887},{.570,.437},{.641,.143},{.509,.108},{.612,.421},{.238,.848},{.794,.240},{.078,.351},{.555,.216},{.643,.151}}},
alcairecastle_base={
[1]={{.644,.993},{.971,.776},{.721,.198},{.086,.348},{.849,.358},{.854,.352}}},
aldcroft_base={
[1]={{.329,.172},{.756,.757},{.264,.784},{.264,.777},{.337,.178}},
[2]={{.494,.491},{.502,.049}}},
aldunz_base={
[1]={{.585,.446},{.100,.484},{.415,.490},{.847,.577},{.407,.250},{.389,.678},{.690,.288},{.564,.275},{.581,.454},{.421,.498},{.511,.789},{.204,.754},{.196,.470},{.378,.684},{.419,.691},{.431,.638},{.802,.518},{.107,.483},{.715,.533},{.577,.510},{.223,.552},{.797,.426},{.476,.366},{.534,.301},{.200,.470},{.573,.275},{.102,.477},{.710,.527},{.423,.491},{.468,.369},{.207,.465},{.802,.506},{.572,.455},{.419,.629},{.414,.498},{.431,.630},{.425,.635},{.585,.511}}},
alikr_base={
[1]={{.578,.600},{.497,.400},{.832,.458},{.445,.602},{.366,.524},{.505,.411},{.671,.553},{.506,.533},{.572,.326},{.756,.246},{.468,.394},{.489,.305},{.245,.624},{.493,.534},{.747,.239},{.444,.498},{.473,.555},{.766,.271},{.068,.499},{.581,.568},{.456,.354},{.769,.395},{.075,.041},{.313,.705},{.476,.549},{.492,.551},{.490,.608},{.478,.639},{.525,.549},{.578,.006},{.618,.635},{.475,.406},{.509,.402},{.589,.394},{.572,.412},{.562,.402},{.587,.269},{.582,.257},{.677,.630},{.710,.578},{.721,.580},{.725,.590},{.665,.448},{.712,.515},{.765,.576},{.781,.584},{.837,.462},{.871,.568},{.802,.544},{.124,.518},{.549,.318},{.414,.538},{.242,.565},{.246,.658},{.473,.512},{.406,.682},{.681,.006},{.602,.283},{.763,.559},{.835,.556},{.250,.519},{.789,.291},{.680,.610},{.553,.291},{.354,.562},{.317,.571},{.248,.603},{.226,.551},{.281,.603},{.270,.624},{.304,.648},{.221,.680},{.673,.381},{.679,.562},{.612,.609},{.561,.346},{.880,.547},{.842,.498},{.779,.573},{.548,.406},{.592,.360},{.611,.291},{.406,.582},{.595,.632},{.617,.601},{.221,.544},{.263,.567},{.605,.579},{.675,.589},{.306,.689},{.531,.592},{.852,.332},{.499,.507},{.468,.445},{.326,.641},{.334,.644},{.620,.340},{.773,.347},{.439,.689},{.619,.433},{.447,.466},{.313,.550},{.691,.543},{.440,.569},{.540,.340},{.561,.282},{.376,.539},{.127,.472},{.454,.413},{.573,.434},{.626,.490},{.725,.552},{.657,.282},{.832,.581},{.783,.527},{.740,.545},{.712,.532},{.679,.618},{.624,.427},{.621,.407},{.831,.434},{.843,.337},{.832,.354},{.493,.675},{.756,.283},{.367,.585},{.631,.308},{.348,.705},{.275,.346},{.307,.383},{.811,.440},{.535,.553},{.821,.494},{.504,.444},{.326,.689},{.533,.547},{.475,.394},{.360,.419},{.872,.496},{.327,.458},{.757,.412},{.755,.496},{.797,.568}},
[2]={{.086,.505},{.263,.535},{.352,.683},{.280,.666},{.260,.667},{.467,.542},{.384,.527},{.686,.593},{.599,.541},{.586,.512},{.573,.273},{.474,.362},{.481,.325},{.531,.400},{.528,.441},{.517,.498},{.769,.401},{.895,.522},{.838,.425},{.787,.336},{.779,.307},{.762,.306},{.780,.266},{.786,.285},{.235,.703},{.377,.608},{.449,.615},{.402,.641},{.399,.687},{.619,.532},{.035,.586},{.442,.475},{.444,.585},{.618,.485},{.634,.592},{.903,.545},{.502,.539},{.868,.516},{.469,.404},{.542,.331},{.837,.457},{.436,.691},{.746,.295},{.766,.315},{.875,.566},{.797,.335},{.795,.362},{.293,.548},{.128,.447},{.118,.469},{.672,.553},{.336,.510},{.351,.401}}},
altencorimont_base={
[1]={{.243,.706},{.211,.334},{.647,.416},{.506,.235},{.688,.867},{.212,.829},{.639,.419}},
[2]={{.407,.526},{.462,.577},{.388,.531},{.682,.550},{.612,.637}}},
archonsgrove_base={
[1]={{.418,.649},{.673,.500},{.709,.336}}},
arcwindpoint_base={
[1]={{.543,.467},{.177,.573},{.537,.471},{.328,.332},{.792,.811},{.538,.478},{.173,.579},{.338,.328}}},
arenthia_base={
[1]={{.925,.358},{.258,.601},{.605,.479},{.308,.692},{.053,.807},{.598,.382},{.416,.757}},
[2]={{.446,.272}}},
argentmine2_base={
[1]={{.462,.258},{.458,.245},{.386,.904},{.714,.218},{.463,.251},{.388,.679},{.452,.253},{.811,.587},{.395,.673},{.706,.289},{.252,.895},{.428,.551},{.396,.505},{.674,.516},{.743,.213},{.771,.501},{.210,.808},{.802,.603},{.329,.904},{.468,.644},{.694,.538},{.232,.869},{.606,.847},{.596,.743},{.384,.894},{.796,.607},{.399,.684},{.724,.225},{.766,.507},{.436,.555},{.723,.218},{.743,.206}}},
artaeum_base={
[1]={{.59,.436},{.340,.393},{.729,.457},{.517,.321},{.430,.357},{.640,.357},{.428,.357},{.670,.248},{.678,.398},{.691,.510},{.728,.457},{.739,.374},{.580,.292},{.517,.321}}},
arxcorinium_base={
[1]={{.182,.743},{.576,.343},{.110,.348},{.295,.309},{.566,.544},{.491,.836},{.391,.751},{.606,.485},{.732,.660},{.248,.804},{.600,.638},{.216,.798},{.512,.824},{.063,.375},{.572,.351},{.599,.522},{.287,.515},{.777,.572},{.612,.774},{.482,.678},{.291,.302},{.272,.169},{.600,.715},{.209,.305},{.510,.716},{.363,.517},{.117,.346},{.280,.192},{.609,.593},{.500,.713},{.063,.367},{.594,.521},{.178,.737},{.115,.358},{.579,.352},{.269,.195},{.504,.721}}},
ashalmawia02_base={
[1]={{.446,.599},{.533,.349},{.327,.275},{.628,.291},{.315,.272},{.298,.679},{.634,.003},{.569,.272},{.373,.918},{.288,.760},{.438,.598},{.447,.463},{.704,.244},{.708,.234},{.411,.188},{.713,.241},{.290,.677},{.462,.465},{.581,.270},{.340,.350},{.344,.344},{.357,.351},{.454,.459},{.377,.908},{.540,.361},{.295,.770},{.705,.408},{.419,.192},{.352,.342},{.325,.286},{.569,.259}}},
ashalmawia03_base={
[1]={{.682,.468},{.688,.461},{.609,.152},{.484,.143},{.513,.512},{.602,.142},{.504,.510},{.684,.471},{.794,.311},{.506,.519},{.790,.318},{.596,.153}}},
ashalmawia_base={
[1]={{.801,.245},{.066,.371},{.795,.241},{.058,.367},{.051,.373},{.059,.376}}},
atanazruins_base={
[1]={{.865,.687},{.341,.760},{.536,.423},{.867,.679},{.404,.358},{.350,.727},{.646,.447},{.467,.644},{.532,.429},{.859,.682},{.337,.738},{.423,.272},{.333,.632},{.558,.506},{.554,.500},{.636,.442},{.410,.272},{.638,.445},{.357,.728},{.340,.731},{.544,.425},{.878,.691},{.326,.634}}},
auridon_base={
[1]={{.242,.319},{.718,.81},{.375,.68},{.533,.498},{.533,.498},{.532,.448},{.647,.422},{.61,.422},{.613,.431},{.654,.339},{.602,.298},{.674,.31},{.336,.276},{.41,.119},{.661,.697},{.308,.325},{.258,.335},{.591,.847},{.492,.592},{.656,.395},{.435,.692},{.535,.468},{.330,.105},{.413,.124},{.505,.235},{.712,.827},{.421,.405},{.412,.135},{.435,.544},{.536,.506},{.534,.683},{.604,.753},{.712,.855},{.800,.485},{.659,.425},{.643,.321},{.538,.236},{.416,.244},{.414,.127},{.395,.265},{.593,.851},{.469,.778},{.396,.624},{.828,.477},{.463,.812},{.437,.152},{.688,.744},{.514,.497},{.666,.688},{.415,.719},{.515,.865},{.628,.747},{.561,.695},{.456,.197},{.327,.261},{.545,.486},{.486,.156},{.469,.486},{.437,.507},{.614,.391},{.409,.263},{.708,.746},{.559,.736},{.393,.634},{.671,.830},{.695,.707},{.718,.634},{.614,.435},{.368,.138},{.581,.334},{.655,.344},{.377,.192},{.675,.316},{.576,.403},{.587,.369},{.534,.452},{.505,.453},{.619,.849},{.664,.701},{.578,.699},{.681,.711},{.651,.297},{.605,.302},{.576,.232},{.659,.399},{.441,.569},{.217,.236},{.632,.458},{.456,.522},{.393,.154},{.613,.774},{.612,.562},{.482,.182},{.452,.540},{.719,.814},{.679,.815},{.843,.517},{.811,.515},{.806,.543},{.380,.680},{.595,.344},{.664,.381},{.612,.262},{.509,.092},{.705,.628},{.701,.610},{.702,.771},{.693,.780},{.500,.213},{.463,.180},{.508,.242},{.444,.336},{.494,.272},{.558,.301},{.550,.190},{.492,.259},{.431,.195},{.711,.947},{.424,.723},{.612,.697},{.596,.287},{.598,.232},{.487,.872},{.410,.233},{.479,.176},{.459,.132},{.481,.132},{.467,.187},{.437,.169},{.432,.215},{.182,.244},{.232,.256},{.549,.183},{.389,.147},{.528,.498},{.278,.070},{.439,.245},{.230,.306},{.439,.114},{.424,.078},{.459,.174},{.365,.157},{.396,.173},{.334,.130},{.473,.130},{.197,.265},{.365,.132},{.237,.277},{.260,.050},{.709,.544},{.539,.794},{.557,.774},{.526,.745},{.525,.789},{.490,.776},{.467,.533},{.464,.857},{.412,.606},{.596,.783},{.538,.752},{.512,.755},{.536,.718},{.557,.796},{.688,.849},{.650,.696},{.554,.823},{.401,.249}},
[2]={{.525,.176},{.471,.163},{.519,.210},{.051,.913},{.496,.545},{.346,.112},{.533,.823},{.257,.045},{.507,.256},{.715,.864},{.506,.082},{.398,.749},{.619,.311},{.493,.434},{.527,.301},{.473,.624},{.358,.301},{.703,.802},{.678,.071},{.674,.671},{.713,.606},{.663,.640},{.568,.642},{.559,.593},{.576,.322},{.546,.307},{.335,.144},{.352,.265},{.471,.829},{.390,.681},{.433,.466},{.404,.366},{.354,.355},{.237,.355},{.183,.232},{.421,.203},{.566,.435},{.560,.479},{.468,.541},{.491,.629},{.545,.642},{.417,.615},{.601,.700},{.652,.838},{.459,.856},{.595,.866},{.677,.314},{.438,.543},{.441,.077},{.432,.286},{.475,.566},{.657,.381},{.472,.824},{.708,.547},{.660,.541}}},
ava_whole={
[1]={{.709,.618},{.449,.525},{.409,.469},{.340,.636},{.197,.212},{.830,.388},{.270,.135},{.250,.299},{.571,.441},{.677,.187},{.596,.678},{.259,.662},{.219,.500},{.823,.225},{.476,.706},{.599,.123},{.274,.700},{.671,.468},{.266,.229},{.422,.221},{.199,.358},{.353,.701},{.549,.752},{.852,.445},{.809,.544},{.658,.254},{.308,.194},{.282,.399},{.351,.795},{.663,.563},{.147,.279},{.325,.247},{.715,.668},{.321,.524},{.464,.611},{.280,.433},{.538,.641},{.549,.701},{.515,.825},{.730,.240},{.216,.314},{.379,.366},{.648,.773},{.774,.468},{.367,.549},{.458,.799},{.412,.657},{.454,.107},{.604,.309},{.528,.238},{.500,.312},{.169,.232},{.204,.258},{.114,.366},{.752,.296},{.323,.337},{.614,.563},{.683,.665},{.351,.105},{.748,.575},{.383,.169},{.662,.534},{.536,.617},{.742,.435},{.422,.327},{.656,.336},{.552,.308},{.591,.388},{.553,.149},{.637,.310},{.709,.409},{.313,.738},{.742,.512},{.045,.210},{.363,.654},{.749,.604},{.742,.365},{.198,.416},{.256,.602},{.810,.250},{.497,.209},{.758,.357},{.504,.205}}},
avancheznel_base={
[1]={{.257,.481},{.442,.876},{.464,.375},{.537,.807},{.514,.315},{.594,.417},{.817,.544},{.140,.557},{.319,.233},{.927,.613},{.470,.373},{.224,.118},{.178,.532},{.554,.819},{.795,.410},{.137,.579},{.588,.401},{.810,.544},{.460,.172},{.545,.291},{.049,.605},{.541,.819},{.611,.223},{.433,.860},{.241,.709},{.453,.609},{.252,.480},{.450,.379},{.593,.581},{.559,.297},{.560,.286},{.622,.222},{.510,.322},{.471,.359},{.577,.569},{.827,.554},{.451,.176},{.527,.316},{.592,.223},{.428,.865},{.461,.603},{.931,.604},{.185,.541},{.060,.609},{.444,.175},{.327,.234},{.794,.397},{.825,.544},{.572,.402},{.587,.565},{.526,.325},{.233,.708},{.130,.585},{.546,.305},{.438,.876}}},
baandaritradingpost_base={
[1]={{.106,.522},{.387,.827},{.635,.321},{.015,.382},{.724,.011},{.642,.326}},
[2]={{.537,.236},{.434,.583},{.540,.229},{.351,.528}}},
badmanscave_base={
[1]={{.525,.672},{.463,.864},{.453,.624},{.186,.458},{.617,.404},{.587,.784},{.624,.406},{.651,.519},{.261,.642},{.684,.547},{.744,.729},{.558,.895},{.591,.584},{.168,.403},{.454,.486},{.575,.365},{.411,.568},{.268,.672},{.424,.518},{.734,.673},{.549,.602},{.457,.630},{.572,.446},{.585,.389},{.470,.867},{.335,.515},{.489,.613},{.563,.798},{.305,.489},{.517,.673},{.502,.924},{.222,.629},{.292,.486},{.215,.626},{.159,.407},{.568,.367},{.577,.452},{.577,.390}}},
bahrahasgloom_base={
[1]={{.644,.791},{.662,.682},{.667,.686},{.484,.555},{.634,.786},{.207,.532},{.444,.466},{.450,.600},{.093,.505},{.591,.607},{.670,.679},{.543,.467},{.760,.426},{.095,.494},{.545,.557},{.492,.553},{.537,.461},{.660,.674}}},
balamath_base={
[1]={{.120,.559},{.128,.560},{.415,.785},{.526,.588},{.609,.763},{.391,.188},{.247,.621},{.341,.329},{.647,.406},{.734,.783},{.338,.743},{.212,.253},{.265,.445},{.120,.551},{.390,.195},{.916,.570},{.648,.414},{.419,.794}}},
balamathlibrary_base={
[1]={{.894,.684},{.887,.690}}},
balfoyen_base={
[1]={{.365,.584},{.657,.396},{.555,.387},{.586,.434},{.469,.405},{.384,.262},{.402,.415},{.428,.473},{.485,.643},{.623,.668},{.429,.564},{.355,.542},{.542,.382},{.723,.524},{.346,.622},{.367,.311},{.314,.424},{.289,.441},{.479,.320},{.594,.359},{.659,.671},{.663,.410},{.743,.624},{.343,.421},{.562,.390},{.398,.201},{.394,.332},{.644,.298},{.274,.289},{.329,.233},{.367,.284},{.386,.301},{.290,.460},{.319,.584},{.386,.368},{.519,.659},{.240,.678},{.526,.415},{.599,.737},{.362,.621},{.450,.385},{.457,.366},{.584,.644},{.478,.727},{.526,.663}},
[2]={{.385,.281},{.656,.329},{.337,.708},{.703,.565},{.221,.604},{.766,.565},{.793,.550},{.293,.795},{.246,.766},{.486,.699},{.353,.853},{.517,.478},{.658,.691},{.268,.521},{.377,.263},{.371,.415},{.397,.201},{.490,.466},{.359,.422}}},
balmora_base={
[1]={{.196,.516},{.351,.254}},
[2]={{.530,.166}}},
balsunn_b1_map={
[1]={{.556,.680},{.320,.236}}},
balsunn_caves_map={
[1]={{.853,.717},{.400,.286},{.341,.725},{.739,.650},{.409,.274},{.309,.499},{.164,.571},{.300,.666}}},
balsunn_deidric_map={
[1]={{.504,.767},{.407,.746},{.728,.530},{.503,.154},{.520,.608},{.603,.739},{.525,.418},{.465,.138}}},
balsunn_futuretown01_map={
[1]={{.450,.648},{.447,.480},{.417,.440},{.720,.613}}},
balsunn_pasttown01_map={
[1]={{.417,.466}}},
balsunn_presenttown01={
[1]={{.375,.779}}},
bangkorai_base={
[1]={{.600,.706},{.652,.732},{.659,.66},{.651,.576},{.644,.419},{.426,.160},{.557,.122},{.543,.744},{.589,.447},{.629,.681},{.718,.383},{.472,.435},{.473,.181},{.470,.223},{.507,.343},{.634,.344},{.349,.450},{.581,.475},{.526,.446},{.369,.584},{.720,.665},{.421,.765},{.338,.810},{.264,.886},{.321,.818},{.459,.271},{.519,.234},{.501,.170},{.640,.086},{.670,.237},{.571,.279},{.451,.523},{.530,.502},{.702,.492},{.281,.600},{.265,.593},{.298,.879},{.669,.668},{.590,.263},{.538,.282},{.606,.505},{.497,.410},{.677,.340},{.561,.506},{.607,.092},{.476,.539},{.525,.185},{.678,.491},{.273,.681},{.558,.555},{.359,.710},{.411,.637},{.509,.574},{.495,.560},{.321,.889},{.398,.444},{.371,.762},{.606,.262},{.495,.525},{.571,.230},{.478,.149},{.599,.237},{.327,.813},{.332,.836},{.361,.945},{.514,.109},{.499,.376},{.564,.527},{.463,.828},{.463,.845},{.478,.891},{.460,.882},{.685,.692},{.408,.561},{.359,.587},{.382,.514},{.412,.518},{.565,.106},{.350,.213},{.648,.441},{.610,.220},{.586,.721},{.492,.511},{.447,.858},{.664,.127},{.703,.205},{.700,.156},{.471,.924},{.684,.170},{.664,.714},{.387,.433},{.363,.604},{.353,.743},{.229,.662},{.473,.615},{.495,.624},{.257,.841},{.691,.679},{.591,.615},{.647,.675},{.392,.782},{.066,.661},{.688,.118},{.498,.446},{.652,.247},{.459,.441},{.351,.469},{.484,.513},{.446,.440},{.006,.707},{.427,.016},{.641,.354},{.492,.474},{.493,.463},{.551,.406},{.662,.509},{.643,.305},{.037,.771},{.645,.509},{.605,.759},{.569,.759},{.483,.659},{.608,.482},{.613,.343},{.673,.223},{.420,.481},{.622,.329},{.631,.563},{.574,.452},{.594,.675},{.607,.469},{.408,.492},{.401,.871},{.585,.386},{.500,.095},{.590,.520},{.644,.042},{.628,.515},{.628,.475},{.467,.493},{.479,.464},{.363,.451},{.418,.500},{.389,.186},{.407,.676},{.587,.077},{.673,.169},{.595,.533},{.622,.533},{.341,.615},{.375,.544},{.334,.761},{.608,.542},{.667,.498},{.475,.532},{.295,.748},{.319,.938},{.248,.810},{.371,.398},{.233,.692},{.314,.782},{.256,.810},{.346,.442}},
[2]={{.583,.078},{.367,.271},{.661,.581},{.446,.484},{.345,.816},{.676,.136},{.273,.844},{.325,.658},{.595,.725},{.355,.472},{.480,.906},{.390,.541},{.508,.417},{.489,.228},{.570,.741},{.571,.665},{.356,.434},{.617,.529},{.348,.745},{.439,.502},{.319,.538},{.266,.879},{.393,.828},{.349,.452},{.323,.455},{.342,.592},{.385,.509},{.631,.433},{.272,.598},{.633,.710},{.438,.644},{.392,.776},{.286,.843},{.661,.182},{.653,.025},{.467,.170},{.629,.355},{.585,.168},{.395,.200},{.560,.499},{.554,.221},{.531,.164},{.704,.206},{.696,.295},{.418,.237},{.616,.301},{.506,.302},{.525,.322},{.559,.184},{.525,.300},{.353,.881},{.363,.697},{.495,.149},{.451,.301},{.649,.571},{.308,.787}}},
barkbitecave_base={
[2]={{.676,.811},{.677,.819}}},
barkbitemine_base={
[1]={{.165,.622}}},
barrowtrench_base={
[1]={{.302,.549},{.383,.491},{.092,.631},{.247,.568},{.214,.447},{.319,.514},{.456,.232},{.239,.574},{.325,.521},{.214,.044},{.671,.477},{.419,.528},{.465,.315},{.291,.554},{.411,.537}}},
bdvillamap1ext1={
[1]={{.797,.378},{.743,.579}}},
bdvilla_map2ext2={
[1]={{.550,.800},{.473,.351},{.573,.427}}},
bdvilla_map3int1={
[1]={{.679,.529},{.412,.713},{.898,.464},{.241,.605},{.656,.495},{.851,.48}}},
bdvilla_mapsecret3={
[1]={{.288,.159}}},
bearclawmine_base={
[1]={{.158,.607},{.214,.571},{.049,.529},{.312,.460},{.485,.236},{.246,.335},{.479,.230},{.231,.569},{.491,.245},{.285,.647},{.165,.605},{.311,.468},{.269,.636},{.229,.588},{.242,.639},{.402,.281},{.058,.530},{.392,.270},{.437,.192},{.443,.176},{.469,.243},{.289,.657},{.396,.278}}},
belkarth_base={
[1]={{.542,.046},{.781,.112}},
[2]={{.682,.830},{.470,.792},{.526,.655},{.518,.166},{.317,.075}}},
bergama_base={
[1]={{.380,.394},{.213,.703},{.187,.188},{.385,.358},{.425,.474},{.098,.420},{.975,.369}},
[2]={{.515,.310}}},
betnihk_base={
[1]={{.684,.594},{.431,.314},{.338,.534},{.257,.512},{.325,.497},{.146,.489},{.403,.515},{.642,.650},{.605,.853},{.544,.301},{.189,.598},{.499,.670},{.398,.463},{.343,.507},{.625,.359},{.599,.568},{.306,.302},{.568,.642},{.238,.318},{.370,.438},{.541,.311},{.388,.479},{.383,.580},{.349,.252},{.325,.361},{.369,.650},{.326,.624},{.448,.254},{.304,.469},{.421,.748},{.425,.783},{.565,.755},{.649,.637},{.581,.330},{.601,.284},{.412,.604},{.447,.863},{.712,.781},{.726,.642},{.543,.807},{.383,.360},{.217,.702},{.581,.353},{.293,.749},{.388,.833},{.451,.644},{.457,.399},{.557,.353}},
[2]={{.167,.304},{.268,.517},{.606,.608},{.628,.828},{.696,.765},{.188,.591},{.259,.623},{.299,.464},{.323,.496},{.302,.542},{.338,.364},{.439,.771},{.622,.742},{.268,.697},{.193,.533},{.412,.283},{.207,.432},{.345,.292},{.514,.414}}},
blackgemfound_map03={
[1]={{.633,.500},{.586,.170}}},
blackgemfound_map04={
[1]={{.840,.847},{.560,.622}}},
blackgemfound_map05={
[1]={{.502,.345}}},
blackhearthavenarea1_base={
[1]={{.707,.480},{.661,.492},{.711,.620},{.632,.484},{.798,.559},{.572,.519},{.666,.589},{.752,.544}}},
blackhearthavenarea2_base={
[1]={{.399,.700},{.817,.273},{.738,.263},{.782,.239},{.560,.320},{.779,.231},{.520,.372},{.411,.695},{.727,.257},{.737,.296},{.405,.691},{.558,.327},{.740,.289},{.826,.271},{.830,.280},{.730,.264}}},
blackhearthavenarea3_base={
[1]={{.479,.703},{.523,.642},{.500,.906},{.514,.385},{.583,.571},{.568,.575},{.516,.061},{.530,.403},{.535,.535}}},
blackhearthavenarea4_base={
[1]={{.848,.702},{.828,.677},{.854,.696},{.819,.707},{.840,.666},{.822,.691},{.835,.683}}},
blackreach_base={
[1]={{.095,.551},{.130,.540}}},
blackvineruins_base={
[1]={{.827,.733},{.232,.591},{.568,.736},{.613,.536},{.276,.714},{.424,.927},{.664,.268},{.636,.711},{.502,.143},{.455,.339},{.402,.683},{.634,.132},{.416,.480},{.400,.742},{.815,.732},{.555,.743},{.503,.259},{.217,.592},{.507,.619},{.694,.485},{.342,.623},{.839,.481},{.832,.657},{.499,.132},{.471,.333},{.511,.141},{.407,.751},{.547,.743},{.500,.253},{.225,.593},{.680,.481},{.837,.473},{.492,.124},{.343,.630},{.612,.543},{.463,.329},{.563,.744}}},
bleakrock_base={
[1]={{.433,.749},{.476,.785},{.476,.125},{.445,.207},{.845,.330},{.683,.614},{.647,.645},{.280,.321},{.251,.521},{.776,.500},{.795,.477},{.429,.748},{.245,.675},{.248,.554},{.661,.338},{.781,.638},{.703,.503},{.554,.085},{.305,.424},{.397,.811},{.475,.782},{.412,.832},{.719,.689},{.205,.689},{.648,.273},{.499,.195},{.313,.427},{.551,.207},{.563,.356},{.791,.279},{.861,.326},{.743,.450},{.047,.081},{.818,.387},{.234,.497},{.580,.614},{.601,.187},{.295,.468},{.092,.374},{.249,.631},{.698,.283},{.321,.653},{.157,.704},{.266,.154},{.330,.231},{.664,.701},{.741,.397},{.267,.261},{.282,.356},{.401,.600},{.562,.604}},
[2]={{.386,.196},{.438,.206},{.354,.241},{.314,.424},{.688,.678},{.068,.299},{.261,.418},{.339,.456},{.324,.315},{.439,.439},{.740,.504},{.769,.593},{.641,.283},{.667,.253},{.284,.165},{.484,.721},{.441,.403},{.344,.616},{.352,.588},{.413,.626}}},
blackwood_base={
[1]={{.158,.552},{.298,.636},{.535,.484},{.6,.211},{.205,.318},{.595,.672},{.688,.702},{.401,.202},{.399,.373},{.296,.473},{.373,.602},{.387,.632},{.397,.077},{.534,.276},{.454,.362},{.475,.721},{.151,.441},{.675,.401},{.637,.889},{.456,.183},{.534,.223},{.576,.278},{.625,.265},{.645,.540},{.747,.498},{.800,.886},{.352,.190},{.444,.149},{.138,.594},{.149,.410},{.176,.576},{.183,.461},{.201,.434},{.217,.326},{.238,.326},{.242,.354},{.259,.380},{.270,.494},{.276,.342},{.286,.590},{.287,.542},{.309,.357},{.324,.274},{.335,.423},{.338,.505},{.341,.555},{.344,.232},{.371,.273},{.377,.590},{.378,.124},{.378,.537},{.381,.220},{.406,.593},{.429,.502},{.436,.451},{.444,.613},{.456,.666},{.479,.463},{.481,.545},{.481,.686},{.487,.572},{.522,.428},{.530,.141},{.543,.786},{.551,.825},{.581,.341},{.589,.407},{.597,.788},{.605,.713},{.616,.345},{.620,.158},{.620,.486},{.630,.394},{.645,.448},{.664,.344},{.667,.519},{.670,.827},{.671,.282},{.673,.772},{.680,.571},{.693,.880},{.707,.799},{.725,.823},{.741,.869},{.745,.842},{.750,.734},{.754,.763},{.761,.409},{.784,.841},{.794,.723},{.814,.787},{.835,.838}},
[2]={{.195,.337},{.517,.275},{.678,.706},{.674,.420},{.356,.266},{.269,.500},{.542,.463},{.442,.321},{.220,.357},{.621,.707}}},
bleakrockvillage_base={
[1]={{.438,.998},{.278,.688},{.937,.546},{.881,.525},{.345,.512},{.087,.689},{.091,.680},{.934,.556},{.268,.696},{.335,.513},{.883,.536},{.276,.694}},
[2]={{.146,.036},{.392,.597},{.161,.565},{.184,.474},{.148,.029},{.625,.912},{.162,.559}}},
blessedcrucible1_base={
[1]={{.535,.273}}},
blessedcrucible2_base={
[1]={{.513,.422},{.569,.574},{.639,.618},{.525,.386}}},
blessedcrucible3_base={
[1]={{.476,.709},{.570,.669},{.458,.784},{.523,.778},{.512,.673},{.557,.692}}},
blessedcrucible5_base={
[1]={{.414,.469},{.409,.502},{.251,.443},{.356,.465},{.210,.425},{.384,.412},{.271,.387}}},
blessedcrucible6_base={
[1]={{.452,.592}}},
bloodmaynecave_base={
[1]={{.265,.540},{.457,.425},{.510,.675},{.342,.490},{.398,.602},{.504,.680},{.173,.365},{.405,.451},{.108,.371},{.481,.390},{.400,.593},{.571,.435},{.468,.411},{.452,.426},{.114,.454},{.023,.429},{.168,.558},{.110,.553},{.109,.449},{.457,.416},{.119,.434},{.093,.557},{.099,.543},{.164,.544},{.514,.669},{.218,.405},{.411,.456},{.474,.386},{.332,.494},{.103,.550},{.238,.430},{.124,.441},{.157,.560},{.411,.442},{.096,.372},{.112,.441}}},
ui_map_bloodrootext1_base={
[1]={{.437,.231}}},
ui_map_bloodrootint1_base={
[1]={{.138,.533},{.114,.584},{.141,.599},{.536,.419},{.778,.479},{.537,.418}}},
ui_map_bloodrootint2_base={
[1]={{.573,.647},{.512,.585},{.493,.553},{.511,.583},{.571,.647}}},
boneorchard_base={
[1]={{.706,.193},{.716,.196}}},
bonesnapruinssecret_base={
[1]={{.500,.728},{.543,.643},{.346,.628},{.529,.698},{.652,.540},{.353,.545},{.519,.322},{.478,.632},{.235,.539},{.615,.872},{.548,.464},{.361,.450},{.328,.501},{.426,.181},{.434,.511},{.397,.477},{.337,.764},{.441,.593},{.568,.737},{.544,.380},{.425,.636},{.731,.840},{.564,.772},{.556,.461},{.635,.420},{.604,.605},{.494,.727},{.297,.472},{.032,.498},{.246,.590},{.495,.383},{.350,.639},{.593,.649},{.431,.178},{.587,.494},{.728,.847},{.066,.542},{.420,.183},{.542,.650},{.524,.329},{.501,.737},{.485,.629},{.438,.504},{.394,.471}}},
brassfortress_base={
[1]={{.332,.561},{.128,.371},{.699,.053},{.795,.641},{.346,.711},{.740,.649},{.638,.638},{.508,.641},{.525,.618}}},
breakneckcave_base={
[1]={{.653,.226},{.700,.640},{.467,.172},{.558,.655},{.659,.236},{.668,.232},{.678,.302},{.445,.227},{.456,.234},{.473,.217},{.472,.177},{.651,.236},{.285,.214},{.486,.248},{.288,.277},{.657,.227},{.676,.317},{.510,.313},{.271,.624},{.597,.262},{.460,.172},{.261,.292},{.407,.164},{.590,.275},{.271,.304},{.476,.204},{.694,.636},{.562,.648},{.293,.210},{.483,.214},{.261,.299},{.295,.272},{.502,.311},{.695,.645},{.587,.267}}},
brokenhelm_base={
[1]={{.713,.446},{.159,.335},{.203,.356},{.508,.648},{.226,.254},{.233,.251},{.167,.521},{.134,.570},{.174,.607},{.614,.649},{.403,.474},{.202,.170},{.215,.349},{.453,.764},{.219,.258},{.605,.878},{.693,.878},{.291,.443},{.165,.353},{.711,.614},{.241,.572},{.710,.453},{.260,.517},{.874,.659},{.318,.595},{.516,.651},{.169,.340},{.403,.466},{.469,.767},{.231,.242},{.277,.437},{.184,.527},{.125,.571},{.267,.520},{.463,.755},{.179,.518},{.245,.579},{.160,.608},{.222,.249},{.199,.342},{.252,.572},{.157,.348},{.698,.445},{.608,.641},{.601,.898},{.260,.574}}},
brokentuskcave_base={
[1]={{.259,.199},{.488,.308},{.341,.208},{.318,.212},{.480,.319},{.683,.618},{.131,.400},{.634,.428},{.324,.217},{.105,.549},{.354,.574},{.552,.695},{.249,.202},{.474,.720},{.139,.410},{.629,.435},{.470,.729},{.064,.433},{.317,.202},{.472,.707}}},
burriedsands_base={
[1]={{.528,.355},{.459,.422},{.564,.363},{.344,.298},{.299,.469},{.535,.352},{.886,.308},{.805,.563},{.603,.655}}},
burrootkwamamine_base={
[1]={{.765,.423},{.389,.722},{.306,.078},{.804,.494},{.683,.353},{.730,.454},{.762,.434},{.507,.764},{.675,.629},{.382,.713},{.792,.495},{.905,.429},{.277,.682},{.682,.626},{.297,.769},{.507,.752},{.374,.720}}},
campgushnukbur_base={
[1]={{.650,.389},{.596,.686},{.577,.724},{.642,.362},{.560,.707}},
[2]={{.586,.721},{.567,.729},{.807,.716}}},
capstonecave_base={
[1]={{.482,.214},{.290,.566},{.591,.167},{.456,.621},{.507,.397},{.492,.220},{.312,.671},{.438,.671},{.546,.127},{.672,.168},{.349,.568},{.636,.120},{.739,.138},{.551,.238},{.346,.626},{.498,.387},{.477,.214},{.586,.172},{.631,.114},{.736,.122},{.601,.168},{.466,.618},{.503,.041},{.743,.130},{.552,.117},{.543,.244},{.494,.399},{.342,.647},{.671,.179}}},
caracdena_base={
[1]={{.449,.398},{.317,.808},{.606,.640},{.741,.717},{.620,.627},{.375,.135},{.457,.403},{.738,.709},{.131,.234},{.453,.739},{.202,.202},{.609,.633},{.390,.130},{.477,.528},{.310,.812},{.212,.199},{.478,.535},{.390,.141}}},
castlethornmap_001={
[1]={{.586,.344},{.621,.406}}},
castlethorn_int_01={
[1]={{.665,.501}}},
castlethorn_int_02={
[1]={{.386,.421}}},
castleanvil01_base={
[1]={{.607,.787},{.599,.785}}},
cauldronmapboss4={
[1]={{.971,.460}}},
cauldronmapboss5={
[1]={{.240,.496},{.201,.535},{.213,.542},{.248,.457},{.252,.484},{.263,.468},{.265,.557},{.276,.538},{.396,.378},{.399,.253},{.501,.222},{.524,.339},{.559,.302},{.669,.510},{.669,.530},{.700,.534},{.720,.538},{.733,.611},{.755,.554},{.771,.539},{.777,.476},{.943,.515},{.961,.422},{.971,.459},{.976,.460}}},
cauldronmaplava={
[1]={{.526,.337}}},
cauldronmapslav2={
[1]={{.212,.544},{.200,.537},{.240,.496}}},
cauldronmaptempl={
[1]={{.773,.541},{.696,.618},{.757,.559},{.696,.534}}},
caveofbrokensails_base={
[1]={{.297,.365},{.292,.360}}},
caveoftrophies_base={
[1]={{.552,.385},{.176,.394},{.474,.643},{.154,.432},{.610,.292},{.344,.173},{.180,.385},{.442,.785},{.268,.200},{.638,.523},{.471,.379},{.278,.207},{.600,.886},{.453,.891},{.358,.295},{.561,.381},{.356,.418},{.347,.180},{.528,.272},{.526,.871},{.822,.518},{.444,.793},{.567,.566},{.698,.263},{.482,.651},{.067,.039},{.267,.210},{.594,.882},{.355,.283},{.517,.875},{.449,.782},{.553,.561},{.359,.426},{.461,.894},{.180,.378},{.705,.259},{.560,.566},{.527,.265},{.616,.289}}},
cavernsofkogoruhnfw03_base={
[1]={{.062,.274}}},
ccunderground02_base={
[1]={{.656,.727},{.587,.687},{.734,.420},{.888,.748},{.632,.413},{.589,.680},{.535,.088},{.677,.121},{.894,.751},{.649,.731},{.624,.415},{.271,.729},{.365,.857},{.648,.453}}},
ccunderground_base={
[1]={{.792,.407},{.876,.737},{.277,.581},{.731,.272},{.597,.589},{.268,.729},{.350,.454},{.531,.269},{.344,.457},{.362,.855},{.651,.456},{.098,.746},{.658,.456},{.528,.276},{.360,.862},{.799,.412},{.882,.734},{.882,.741},{.092,.752},{.591,.593}}},
chidmoskaruins_base={
[1]={{.436,.710},{.380,.692},{.775,.535},{.715,.715},{.896,.343},{.379,.716},{.676,.340},{.621,.499},{.429,.713},{.819,.461},{.250,.705},{.693,.472},{.705,.709},{.371,.703},{.630,.506}}},
chiselshriek_base={
[1]={{.505,.564},{.887,.794},{.531,.087},{.364,.403},{.883,.714},{.880,.707},{.878,.801},{.354,.409},{.239,.417},{.524,.880},{.534,.884},{.247,.415}}},
cityofashboss_base={
[1]={{.618,.657},{.605,.722},{.781,.798},{.661,.637}}},
cityofashmain_base={
[1]={{.385,.335},{.221,.627},{.370,.573},{.154,.637},{.466,.197},{.448,.183},{.302,.552},{.382,.284},{.349,.632},{.347,.480},{.285,.378},{.285,.436},{.294,.629},{.246,.347},{.229,.597},{.398,.514},{.294,.497},{.394,.483},{.304,.406},{.260,.642},{.273,.465},{.285,.606},{.340,.560},{.350,.606},{.386,.291},{.309,.558},{.306,.544},{.278,.607}}},
clawsstrike_base={
[1]={{.365,.805},{.810,.352},{.340,.489},{.123,.289},{.358,.550},{.130,.300},{.177,.687},{.123,.403},{.875,.685},{.811,.341},{.720,.421},{.824,.299},{.262,.579},{.874,.588},{.412,.654},{.389,.796},{.347,.475},{.181,.297},{.875,.773},{.762,.735},{.459,.534},{.350,.552},{.136,.292},{.463,.524},{.567,.690},{.816,.348},{.265,.571},{.343,.481},{.763,.745},{.559,.692},{.877,.692},{.372,.802},{.466,.531},{.351,.466},{.455,.525},{.753,.744}}},
clockwork_base={
[1]={{.645,.687},{.413,.464},{.718,.732},{.661,.774},{.803,.458},{.581,.532},{.692,.439},{.564,.516},{.894,.632},{.498,.053},{.037,.617},{.243,.562},{.342,.640},{.336,.414},{.719,.455},{.640,.686},{.476,.701},{.746,.553},{.204,.562},{.839,.674},{.159,.507},{.598,.488},{.568,.509},{.796,.666},{.687,.489},{.703,.620},{.699,.442},{.165,.556},{.212,.626},{.233,.529},{.816,.611},{.192,.639},{.381,.649},{.202,.498},{.571,.747},{.766,.606},{.188,.647},{.368,.710},{.662,.509},{.477,.682},{.482,.570},{.834,.647},{.496,.395},{.264,.579},{.833,.655},{.493,.387}},
[2]={{.263,.403},{.265,.553},{.825,.481},{.422,.567},{.427,.532},{.574,.601},{.330,.612},{.546,.665},{.815,.542},{.183,.575},{.403,.649},{.620,.528},{.227,.507},{.754,.465},{.591,.673},{.233,.447},{.709,.501},{.876,.607},{.562,.581},{.353,.526},{.338,.419},{.293,.569},{.463,.634},{.377,.615},{.652,.592},{.686,.440},{.404,.501},{.453,.545},{.599,.628},{.639,.676}}},
coldharbour_base={
[1]={{.404,.536},{.634,.667},{.480,.436},{.621,.384},{.551,.727},{.691,.842},{.710,.759},{.644,.648},{.629,.601},{.223,.583},{.315,.707},{.226,.630},{.614,.590},{.396,.838},{.430,.465},{.455,.406},{.436,.405},{.596,.731},{.274,.812},{.417,.807},{.334,.652},{.707,.684},{.571,.464},{.639,.627},{.706,.645},{.603,.700},{.577,.652},{.565,.660},{.198,.623},{.623,.683},{.585,.566},{.493,.446},{.654,.548},{.571,.051},{.613,.755},{.223,.657},{.310,.571},{.469,.642},{.555,.699},{.634,.406},{.569,.577},{.395,.725},{.551,.409},{.625,.440},{.505,.433},{.391,.538},{.367,.573},{.406,.676},{.312,.633},{.260,.682},{.670,.799},{.441,.746},{.390,.826},{.375,.662},{.294,.843},{.293,.787},{.280,.725},{.316,.589},{.556,.673},{.604,.595},{.428,.501},{.439,.517},{.478,.419},{.475,.406},{.468,.409},{.427,.446},{.525,.496},{.642,.383},{.635,.466},{.313,.780},{.424,.774},{.540,.494},{.474,.510},{.471,.474},{.359,.726},{.295,.801},{.331,.550},{.514,.474},{.443,.557},{.627,.714},{.231,.696},{.261,.711},{.708,.536},{.452,.045},{.587,.390},{.245,.579},{.296,.859},{.676,.482},{.323,.521},{.674,.656},{.312,.858},{.571,.563},{.708,.696},{.348,.763},{.332,.702},{.526,.528},{.559,.574},{.263,.581},{.399,.767},{.622,.425},{.609,.603},{.428,.633},{.693,.683},{.705,.665},{.563,.425},{.654,.367},{.598,.666},{.581,.637},{.573,.682},{.675,.708},{.627,.463},{.452,.422},{.540,.459},{.547,.713},{.630,.541},{.756,.778},{.586,.042},{.519,.436},{.557,.439},{.305,.547},{.539,.441},{.409,.565},{.441,.544},{.558,.741},{.662,.572},{.461,.437},{.445,.481},{.473,.462},{.556,.480},{.576,.497},{.579,.551},{.462,.424},{.601,.530},{.587,.537},{.620,.562},{.540,.521},{.422,.438},{.488,.463},{.614,.447},{.600,.623},{.676,.572},{.516,.525},{.561,.653}},
[2]={{.609,.774},{.574,.758},{.563,.493},{.068,.726},{.670,.572},{.560,.396},{.435,.418},{.425,.422},{.402,.748},{.454,.510},{.427,.511},{.592,.407},{.477,.528},{.580,.412},{.505,.756},{.581,.769},{.641,.672},{.277,.611},{.485,.507},{.762,.831},{.432,.654},{.330,.661},{.675,.783},{.286,.609},{.309,.530},{.393,.615},{.617,.435},{.637,.448},{.540,.494},{.738,.696},{.637,.643},{.610,.597},{.515,.393},{.635,.628},{.710,.760},{.307,.789},{.316,.826},{.313,.843},{.276,.718},{.432,.694},{.517,.588},{.293,.722},{.699,.797},{.526,.717},{.510,.557},{.312,.709},{.382,.707},{.260,.695},{.214,.612},{.525,.490},{.474,.597},{.564,.571},{.369,.710},{.518,.409},{.433,.469},{.392,.827}}},
coldperchcavern_base={
[1]={{.412,.166},{.479,.284},{.286,.685},{.228,.692},{.619,.682},{.542,.628},{.481,.275},{.146,.692},{.512,.749},{.231,.581},{.711,.641},{.562,.892},{.240,.409},{.708,.842},{.419,.168},{.784,.291},{.285,.673},{.719,.487},{.185,.537},{.576,.820},{.526,.676},{.290,.679},{.778,.297},{.273,.557},{.774,.460},{.140,.701},{.702,.647},{.584,.818},{.773,.470},{.716,.841}}},
coldrockdiggings_base={
[1]={{.192,.872},{.911,.270},{.726,.579},{.734,.364},{.331,.217},{.767,.408},{.265,.899},{.685,.274},{.226,.858},{.661,.405},{.747,.357},{.607,.621},{.049,.329},{.064,.318},{.335,.692},{.553,.344},{.714,.451},{.630,.316},{.193,.856},{.412,.291},{.710,.461},{.720,.569},{.723,.585},{.734,.582},{.740,.357},{.703,.281},{.403,.289},{.600,.629},{.604,.556},{.259,.681},{.268,.669},{.714,.473},{.256,.668},{.319,.214},{.707,.293},{.719,.461},{.728,.572}}},
coralaerieaerie_001={
[1]={{.415,.385},{.132,.517},{.742,.459},{.488,.444},{.536,.460}}},
coromount_base={
[1]={{.184,.992},{.182,.970}}},
corpsegarden_base={
[1]={{.482,.669},{.521,.800},{.158,.637},{.386,.562},{.177,.636},{.667,.662},{.480,.444},{.287,.816},{.644,.352},{.526,.782},{.490,.661},{.666,.654},{.129,.542},{.671,.472},{.532,.792},{.164,.631},{.398,.557},{.131,.533},{.530,.801},{.117,.530},{.393,.564},{.170,.639},{.684,.475},{.487,.446},{.389,.570}}},
crackedwoodcave_base={
[1]={{.717,.364},{.524,.162},{.682,.236},{.222,.372},{.789,.428},{.537,.527},{.432,.284},{.389,.209},{.625,.262},{.694,.468},{.279,.369},{.409,.114},{.344,.310},{.661,.368},{.759,.253},{.734,.359},{.791,.424},{.435,.275},{.623,.269},{.534,.512},{.414,.106},{.341,.322},{.381,.223},{.700,.460},{.274,.375},{.381,.209},{.699,.453},{.667,.362},{.752,.250},{.691,.247},{.540,.520},{.347,.318},{.384,.216},{.769,.252},{.230,.370}}},
craglorn_base={
[1]={{.439,.457},{.457,.457},{.621,.449},{.444,.326},{.416,.313},{.236,.378},{.304,.039},{.401,.415},{.357,.446},{.385,.467},{.508,.331},{.471,.323},{.525,.263},{.569,.269},{.583,.290},{.587,.374},{.704,.416},{.617,.389},{.717,.470},{.711,.481},{.661,.483},{.701,.533},{.747,.450},{.734,.518},{.744,.532},{.764,.486},{.793,.502},{.081,.512},{.786,.491},{.833,.600},{.768,.551},{.802,.529},{.690,.435},{.706,.558},{.704,.579},{.728,.586},{.810,.596},{.667,.566},{.678,.688},{.680,.660},{.715,.656},{.761,.732},{.870,.629},{.719,.637},{.639,.601},{.518,.593},{.511,.582},{.467,.480},{.431,.498},{.408,.488},{.503,.531},{.564,.492},{.532,.434},{.563,.472},{.528,.511},{.556,.447},{.490,.483},{.363,.564},{.451,.603},{.448,.639},{.388,.722},{.367,.711},{.362,.705},{.390,.671},{.389,.647},{.353,.585},{.262,.639},{.231,.592},{.285,.615},{.223,.561},{.249,.553},{.326,.620},{.180,.369},{.222,.524},{.142,.426},{.237,.493},{.225,.474},{.191,.460},{.431,.608},{.307,.508},{.333,.479},{.299,.534},{.102,.362},{.063,.316},{.082,.329},{.692,.601},{.373,.414},{.645,.614},{.221,.382},{.271,.421},{.712,.425},{.754,.600},{.552,.540},{.194,.330},{.412,.348},{.393,.464},{.431,.443},{.300,.427},{.783,.612},{.336,.471},{.285,.437},{.196,.222},{.238,.300},{.565,.625},{.399,.526},{.445,.669},{.381,.700},{.756,.515},{.289,.359},{.589,.444},{.152,.337},{.176,.550},{.434,.329},{.296,.464},{.820,.610},{.262,.472},{.322,.427},{.359,.645},{.289,.448},{.323,.547},{.527,.492},{.560,.579},{.500,.473},{.136,.446},{.234,.407},{.154,.505},{.607,.404},{.657,.345},{.081,.351},{.356,.568},{.485,.634},{.387,.311},{.663,.606},{.472,.542},{.391,.445},{.535,.257},{.365,.509},{.039,.397},{.577,.356},{.547,.288},{.177,.487},{.577,.308},{.461,.383},{.449,.438},{.090,.389},{.599,.635},{.537,.250},{.282,.429},{.896,.608},{.387,.206},{.896,.619},{.403,.173},{.452,.416},{.394,.172},{.904,.607},{.302,.439},{.891,.629},{.580,.420},{.397,.206},{.396,.182},{.460,.406},{.410,.172},{.407,.180},{.399,.019},{.436,.398},{.474,.376},{.581,.411},{.144,.306}},
[2]={{.339,.481},{.736,.658},{.623,.434},{.377,.463},{.271,.309},{.536,.312},{.684,.386},{.576,.371},{.718,.434},{.742,.621},{.897,.660},{.730,.619},{.442,.460},{.337,.503},{.384,.705},{.150,.391},{.340,.493},{.283,.492},{.664,.671},{.114,.334},{.294,.428},{.315,.416},{.206,.573},{.068,.336},{.450,.652},{.025,.317},{.283,.270},{.186,.469},{.640,.636},{.759,.484},{.677,.665},{.737,.500},{.533,.629},{.645,.614},{.423,.460},{.208,.514},{.340,.560},{.615,.458},{.197,.403},{.741,.459},{.705,.611},{.400,.432},{.312,.370},{.382,.271},{.388,.285},{.498,.314},{.273,.580},{.860,.704},{.322,.615},{.577,.468},{.514,.371},{.339,.425},{.654,.618},{.794,.698},{.666,.458},{.563,.711}}},
craglorn_dragonstar_base={
[1]={{.310,.968},{.511,.176},{.225,.650},{.251,.274},{.745,.897}}},
crestshademine_base={
[1]={{.526,.331},{.676,.512},{.526,.323},{.715,.462},{.632,.365},{.526,.715},{.456,.379},{.494,.186},{.425,.301},{.511,.426},{.551,.272},{.679,.526},{.708,.473},{.516,.433}}},
crgwamasucave_base={
[1]={{.650,.658},{.632,.662}}},
crimsoncove02_base={
[1]={{.796,.515},{.885,.504},{.663,.506},{.804,.507},{.662,.498},{.611,.176},{.595,.379},{.536,.191},{.895,.497},{.897,.049},{.531,.304},{.593,.376},{.625,.269},{.532,.312}}},
crimsoncove_base={
[1]={{.532,.499},{.521,.472},{.321,.426},{.539,.714},{.373,.433},{.341,.559},{.628,.616},{.534,.495},{.479,.348},{.508,.351},{.430,.550},{.430,.484},{.634,.546},{.552,.303},{.341,.485},{.404,.461},{.399,.536},{.441,.486},{.568,.509},{.410,.353},{.620,.616},{.531,.509},{.381,.443},{.475,.342},{.628,.505},{.406,.472},{.627,.758},{.587,.542},{.312,.422},{.437,.550},{.400,.467},{.628,.749},{.578,.537},{.399,.550},{.625,.624},{.638,.510},{.618,.547},{.399,.544},{.335,.493},{.620,.762},{.623,.605},{.345,.491}}},
crosswych_base={
[1]={{.185,.833},{.348,.078},{.043,.842},{.224,.422},{.273,.612},{.269,.621},{.232,.424}},
[2]={{.448,.337},{.684,.649},{.320,.382},{.708,.530}}},
crowswood_base={
[1]={{.362,.223},{.430,.290},{.242,.339},{.246,.244},{.522,.905},{.428,.303},{.693,.325},{.359,.386},{.291,.581},{.358,.528},{.754,.479},{.658,.406},{.468,.428},{.185,.068},{.358,.234},{.643,.605},{.518,.375},{.586,.409},{.260,.818},{.848,.629},{.772,.281},{.405,.282},{.663,.178},{.580,.382},{.401,.311},{.307,.763},{.607,.366},{.677,.693},{.646,.391},{.352,.459},{.337,.364},{.535,.124},{.255,.234},{.528,.908},{.372,.384},{.654,.175},{.675,.679},{.264,.810},{.756,.487},{.840,.628},{.410,.288},{.299,.762},{.542,.125}}},
cryptofhearts_base={
[1]={{.191,.634},{.766,.616},{.195,.321},{.748,.270},{.701,.574},{.678,.189},{.683,.291},{.547,.177},{.447,.205},{.438,.383},{.546,.271},{.881,.371},{.468,.041},{.461,.793},{.289,.320},{.510,.759},{.717,.343},{.552,.808},{.747,.576},{.514,.144},{.459,.275},{.729,.295},{.646,.430},{.361,.142},{.472,.356}}},
cryptofheartsheroic_base={
[1]={{.894,.127},{.887,.200},{.886,.128}}},
cryptoftarishzizone_base={
[1]={{.127,.623},{.248,.597},{.431,.434},{.186,.518},{.755,.242},{.798,.527},{.243,.592},{.602,.341}}},
cryptoftheexiles_base={
[1]={{.634,.734},{.504,.471},{.558,.282},{.458,.066},{.629,.720},{.431,.397},{.637,.720},{.773,.257},{.815,.324},{.462,.651},{.644,.475},{.702,.766},{.246,.679},{.890,.418},{.693,.767},{.286,.621},{.784,.668},{.437,.405},{.131,.676},{.560,.271},{.902,.631},{.632,.714},{.408,.438},{.503,.388},{.579,.675},{.791,.612},{.499,.462},{.836,.674},{.448,.401},{.057,.677},{.807,.324},{.460,.641},{.416,.442},{.584,.664},{.438,.395}}},
cryptwatchfort_base={
[1]={{.677,.399},{.450,.316},{.512,.303},{.383,.296},{.460,.242},{.320,.169},{.449,.527},{.283,.424},{.586,.228},{.562,.823},{.311,.170},{.443,.319},{.318,.298},{.738,.258},{.626,.569},{.519,.163},{.498,.835},{.443,.535},{.673,.392},{.407,.454},{.279,.454},{.336,.382},{.687,.245},{.314,.247},{.703,.576},{.454,.235},{.511,.311},{.579,.221},{.273,.460},{.311,.238},{.508,.324},{.684,.401},{.329,.379},{.506,.317},{.325,.301},{.564,.816}}},
daggerfall_base={
[1]={{.752,.125},{.805,.709},{.492,.720},{.682,.200},{.754,.498},{.714,.398},{.714,.274},{.897,.791},{.551,.128},{.499,.718}},
[2]={{.843,.657},{.192,.228},{.198,.171},{.420,.667},{.778,.293}}},
darkshadecaverns_base={
[1]={{.293,.282},{.507,.60},{.725,.268},{.515,.628},{.715,.270},{.516,.891},{.517,.865},{.594,.854},{.498,.875},{.485,.853},{.556,.891},{.510,.679},{.417,.744},{.650,.180},{.629,.677},{.433,.797},{.496,.640},{.606,.451},{.642,.563},{.667,.620},{.310,.201},{.724,.716},{.507,.732},{.661,.272},{.426,.530},{.579,.897},{.509,.147},{.647,.206},{.457,.831},{.590,.578}}},
davonswatch_base={
[1]={{.884,.470},{.060,.540},{.047,.374},{.098,.343},{.141,.440},{.383,.851},{.452,.304},{.051,.381},{.712,.229},{.107,.339}},
[2]={{.778,.232},{.940,.399}}},
deadmansdrop_base={
[1]={{.529,.035},{.214,.626},{.400,.176},{.223,.143},{.394,.403},{.412,.172},{.268,.112},{.705,.154},{.676,.285},{.297,.576},{.161,.136},{.254,.251},{.536,.414},{.437,.602},{.369,.151},{.526,.346},{.418,.703},{.115,.249},{.628,.156},{.192,.746},{.374,.679},{.223,.150},{.303,.676},{.417,.711},{.164,.143},{.249,.255},{.222,.631},{.433,.702},{.310,.685},{.372,.144},{.121,.254}}},
delsclaim_base={
[1]={{.374,.098},{.708,.274},{.627,.400},{.717,.411},{.596,.511},{.333,.697},{.422,.400},{.727,.144},{.536,.223},{.913,.173},{.416,.681},{.406,.472},{.447,.288},{.557,.555},{.391,.101},{.489,.457},{.779,.401},{.506,.077},{.709,.265},{.337,.221},{.655,.555},{.440,.477},{.721,.142},{.601,.519},{.482,.454},{.701,.266},{.384,.097},{.438,.467},{.649,.564},{.401,.476},{.530,.229},{.493,.465},{.925,.172},{.427,.407},{.328,.219},{.528,.218},{.509,.085},{.780,.409}}},
deepmire01_base={
[1]={{.362,.446}}},
depravedgrotto_base={
[1]={{.625,.502},{.787,.593},{.254,.483},{.765,.556},{.615,.503},{.661,.206},{.414,.117},{.552,.919},{.724,.370},{.561,.735},{.779,.586},{.555,.472},{.273,.838},{.257,.254},{.167,.412},{.428,.557},{.749,.827},{.405,.112},{.555,.932},{.570,.733},{.263,.480},{.400,.229},{.531,.360},{.440,.500},{.426,.590},{.664,.196},{.397,.112},{.280,.842},{.393,.235},{.164,.405},{.748,.081},{.548,.925},{.741,.817},{.783,.592},{.415,.124},{.619,.497}}},
deshaan_base={
[1]={{.227,.474},{.623,.460},{.853,.566},{.452,.602},{.223,.490},{.793,.540},{.108,.500},{.569,.531},{.273,.521},{.207,.612},{.607,.417},{.588,.397},{.628,.417},{.871,.422},{.244,.495},{.794,.359},{.915,.428},{.704,.633},{.670,.634},{.823,.454},{.323,.577},{.681,.395},{.846,.426},{.844,.398},{.330,.575},{.585,.563},{.388,.442},{.830,.428},{.896,.359},{.334,.426},{.790,.539},{.292,.501},{.395,.507},{.766,.593},{.764,.535},{.711,.451},{.746,.539},{.333,.651},{.797,.512},{.904,.506},{.939,.456},{.814,.462},{.439,.681},{.646,.405},{.892,.489},{.197,.495},{.178,.607},{.259,.456},{.885,.367},{.537,.037},{.793,.571},{.864,.422},{.497,.595},{.205,.600},{.341,.622},{.563,.451},{.762,.517},{.739,.604},{.450,.599},{.898,.406},{.243,.544},{.909,.365},{.809,.562},{.753,.601},{.371,.575},{.341,.433},{.384,.067},{.645,.438},{.247,.592},{.617,.495},{.899,.382},{.934,.520},{.629,.537},{.890,.560},{.388,.526},{.835,.521},{.812,.523},{.733,.590},{.725,.469},{.341,.589},{.474,.596},{.255,.516},{.635,.484},{.811,.514},{.388,.634},{.386,.463},{.513,.428},{.524,.391},{.902,.439},{.664,.616},{.834,.559},{.149,.609},{.518,.568},{.779,.587},{.235,.526},{.286,.506},{.903,.429},{.856,.449},{.891,.472},{.290,.527},{.361,.616},{.351,.640},{.341,.647},{.291,.585},{.227,.548},{.607,.592},{.643,.482},{.182,.480},{.315,.574},{.684,.647},{.355,.586},{.645,.608},{.218,.584},{.259,.511},{.437,.624},{.382,.584},{.058,.497},{.667,.523},{.635,.392},{.567,.501},{.139,.377},{.758,.563},{.474,.376},{.116,.543},{.193,.464},{.176,.378},{.552,.482},{.342,.580},{.352,.650},{.642,.367},{.551,.449},{.104,.536},{.474,.357},{.593,.311},{.629,.332},{.642,.388},{.928,.411},{.845,.356},{.018,.403},{.687,.635},{.428,.648},{.593,.495},{.510,.419},{.919,.547},{.791,.558},{.659,.382},{.513,.585},{.338,.616},{.220,.488},{.329,.615},{.574,.571},{.381,.406},{.557,.556},{.443,.366},{.649,.527},{.205,.589},{.154,.515},{.895,.483}},
[2]={{.877,.482},{.595,.524},{.823,.466},{.732,.536},{.574,.355},{.909,.548},{.768,.441},{.869,.489},{.317,.461},{.182,.486},{.136,.455},{.781,.384},{.798,.368},{.877,.429},{.873,.513},{.242,.524},{.366,.641},{.237,.492},{.261,.536},{.309,.457},{.119,.562},{.398,.454},{.526,.570},{.600,.477},{.395,.392},{.568,.409},{.221,.482},{.445,.635},{.128,.388},{.374,.585},{.287,.523},{.438,.383},{.605,.445},{.626,.579},{.731,.614},{.684,.471},{.693,.508},{.780,.563},{.656,.398},{.854,.518},{.910,.485},{.774,.473},{.474,.583},{.196,.571},{.286,.630},{.297,.598},{.094,.509},{.115,.410},{.613,.467},{.648,.005},{.093,.006},{.493,.494},{.480,.456},{.151,.491}}},
desolatecave_base={
[1]={{.800,.392},{.320,.334},{.530,.382},{.464,.147},{.355,.556},{.327,.338},{.643,.164},{.805,.397},{.369,.493},{.732,.246},{.720,.154},{.459,.152},{.797,.502},{.652,.160},{.327,.346},{.792,.398},{.358,.500},{.794,.407},{.749,.248}}},
dessicatedcave_base={
[1]={{.470,.885},{.476,.550},{.340,.625},{.624,.511},{.480,.398},{.055,.849},{.646,.393},{.466,.878},{.485,.458},{.580,.127},{.612,.651},{.477,.458},{.475,.542},{.329,.625},{.633,.513},{.473,.393},{.563,.852},{.471,.401},{.062,.650}}},
dhalmora_base={
[1]={{.059,.814},{.205,.878},{.205,.885},{.650,.905},{.634,.901},{.783,.924},{.645,.898},{.856,.664},{.742,.334},{.795,.453},{.199,.872},{.479,.809},{.865,.661},{.441,.505},{.431,.504},{.734,.329},{.491,.805},{.746,.342},{.796,.446},{.748,.339},{.424,.507},{.626,.903},{.207,.871},{.055,.807},{.477,.802}},
[2]={{.741,.619},{.722,.647}}},
direfrostkeep_base={
[1]={{.739,.087},{.528,.836},{.280,.394},{.621,.893},{.671,.272},{.733,.510},{.207,.382},{.279,.384},{.054,.167},{.285,.415},{.670,.665},{.678,.137},{.675,.611},{.535,.839},{.555,.833},{.524,.722},{.657,.481},{.700,.257},{.622,.884},{.649,.476},{.654,.472},{.541,.159},{.286,.384}}},
direfrostkeepsummit_base={
[1]={{.430,.814},{.194,.382},{.173,.522},{.422,.812},{.761,.369},{.172,.529},{.424,.805},{.202,.383},{.432,.821},{.188,.532}}},
divadschagrinmine_base={
[1]={{.727,.795},{.327,.545},{.806,.404},{.698,.568},{.266,.314},{.507,.875},{.698,.056},{.424,.696},{.189,.498},{.858,.576},{.719,.793},{.750,.696},{.329,.557},{.405,.663},{.460,.633},{.356,.079},{.411,.372},{.301,.709},{.659,.325},{.808,.410},{.450,.300},{.765,.708},{.310,.706},{.747,.538},{.723,.457},{.274,.316},{.329,.067},{.755,.701},{.416,.366},{.746,.546},{.456,.305},{.752,.714},{.391,.659},{.318,.671},{.732,.450},{.753,.543}}},
drinithtombfw01_base={
[1]={{.365,.497},{.705,.877},{.694,.876},{.705,.865},{.422,.145},{.408,.147},{.372,.494},{.712,.884},{.410,.134},{.414,.117},{.416,.142},{.697,.866},{.372,.504}}},
drinithtombfw01b_base={
[1]={{.424,.147},{.409,.148},{.415,.145}}},
dsr_doors_map={
[1]={{.593,.345},{.606,.487},{.623,.479},{.531,.369},{.582,.337},{.621,.489}}},
dsr_e_map={
[1]={{.520,.494},{.370,.735},{.447,.580},{.228,.664},{.340,.727},{.437,.644},{.535,.508},{.220,.566},{.564,.504}}},
dsr_v_map={
[1]={{.697,.557},{.710,.453},{.198,.435},{.246,.355},{.468,.392},{.474,.598},{.443,.575},{.793,.469},{.497,.300},{.370,.406},{.552,.555},{.368,.346}}},
dsr_w_map={
[1]={{.150,.550},{.672,.570}}},
dune_base={
[1]={{.623,.436},{.485,.159},{.378,.484},{.595,.776},{.685,.620},{.547,.130},{.657,.555},{.461,.781},{.119,.293}},
[2]={{.117,.349},{.319,.430},{.423,.611},{.484,.533},{.427,.042}}},
eastmarch_base={
[1]={{.509,.024},{.225,.064},{.316,.319},{.337,.546},{.316,.469},{.230,.445},{.399,.255},{.517,.427},{.371,.684},{.413,.663},{.369,.520},{.369,.502},{.572,.615},{.577,.508},{.711,.552},{.709,.590},{.676,.618},{.414,.482},{.238,.427},{.652,.510},{.456,.324},{.709,.604},{.369,.489},{.196,.570},{.430,.287},{.694,.646},{.327,.427},{.304,.426},{.272,.430},{.754,.661},{.688,.541},{.597,.353},{.595,.499},{.721,.583},{.720,.641},{.758,.672},{.527,.591},{.487,.601},{.700,.563},{.403,.683},{.547,.228},{.323,.413},{.454,.372},{.664,.531},{.714,.678},{.532,.368},{.383,.579},{.736,.683},{.744,.693},{.448,.565},{.435,.613},{.660,.664},{.504,.371},{.405,.393},{.206,.665},{.222,.676},{.458,.458},{.386,.504},{.604,.328},{.608,.293},{.596,.538},{.588,.585},{.680,.641},{.427,.395},{.451,.553},{.320,.551},{.033,.362},{.697,.693},{.737,.704},{.424,.318},{.428,.423},{.642,.525},{.444,.355},{.330,.481},{.557,.649},{.633,.585},{.430,.644},{.346,.337},{.414,.378},{.175,.585},{.537,.596},{.376,.442},{.350,.294},{.196,.617},{.341,.406},{.728,.634},{.390,.564},{.605,.624},{.625,.607},{.618,.555},{.392,.238},{.165,.579},{.293,.448},{.156,.559},{.399,.486},{.448,.429},{.603,.269},{.426,.586},{.148,.578},{.634,.606},{.740,.659},{.602,.248},{.311,.334},{.445,.624},{.633,.646},{.578,.580},{.469,.600},{.623,.517},{.571,.625},{.566,.355},{.563,.551},{.393,.416},{.323,.683},{.690,.533},{.153,.595},{.330,.385},{.357,.498},{.580,.484},{.475,.508},{.549,.619},{.381,.499},{.356,.349},{.334,.352},{.574,.501},{.535,.649},{.684,.599},{.479,.542},{.370,.590},{.642,.608},{.614,.510},{.391,.527},{.728,.572},{.606,.587},{.404,.314},{.600,.618},{.450,.496},{.485,.376},{.387,.553},{.685,.552},{.342,.674},{.442,.593},{.445,.484},{.427,.464},{.489,.590},{.562,.604},{.359,.522},{.228,.602},{.243,.668},{.360,.270}},
[2]={{.408,.517},{.461,.589},{.593,.615},{.366,.281},{.310,.327},{.426,.334},{.495,.349},{.389,.369},{.570,.312},{.231,.456},{.282,.445},{.535,.499},{.530,.408},{.600,.606},{.627,.513},{.463,.544},{.536,.476},{.400,.585},{.418,.431},{.346,.503},{.714,.658},{.390,.680},{.346,.575},{.736,.674},{.437,.407},{.341,.455},{.474,.620},{.291,.537},{.726,.636},{.411,.649},{.411,.602},{.579,.530},{.343,.420},{.526,.582},{.341,.404},{.734,.067},{.587,.284},{.222,.554},{.540,.642},{.448,.574},{.342,.656},{.569,.505},{.322,.434},{.425,.478},{.536,.605},{.513,.417},{.503,.574},{.688,.678},{.475,.431},{.359,.638},{.640,.592},{.269,.525},{.394,.628},{.178,.621},{.478,.490}}},
eboncrypt_base={
[1]={{.491,.067},{.745,.370},{.503,.141},{.742,.392},{.296,.290},{.504,.151},{.529,.907},{.580,.287},{.197,.310},{.409,.756},{.484,.080},{.640,.105},{.486,.142},{.554,.133},{.886,.674},{.768,.441},{.740,.385},{.086,.592},{.598,.737},{.863,.789},{.299,.146},{.300,.152},{.614,.512},{.543,.113},{.209,.159},{.738,.590},{.539,.898},{.620,.743},{.371,.176},{.888,.656},{.409,.745},{.759,.442},{.862,.584},{.086,.805},{.732,.606},{.372,.167}}},
ebonheart_base={
[1]={{.734,.450},{.383,.766},{.342,.651},{.342,.574},{.273,.636},{.281,.300},{.694,.683},{.552,.915}},
[2]={{.731,.753},{.270,.804},{.474,.219},{.270,.311}}},
ebonmeretower_base={
[1]={{.565,.899},{.666,.454},{.546,.474},{.445,.207},{.567,.906},{.640,.627},{.283,.341},{.409,.292},{.705,.389},{.579,.201},{.405,.236},{.671,.468},{.521,.400},{.359,.267},{.037,.160},{.319,.548},{.524,.252},{.363,.472},{.406,.383},{.645,.623},{.537,.465},{.317,.674},{.560,.295},{.575,.303},{.409,.243},{.537,.457},{.368,.153},{.319,.557},{.568,.294},{.310,.544},{.419,.301}}},
echocave_base={
[1]={{.394,.081},{.452,.296},{.250,.169},{.507,.284},{.541,.233},{.454,.694},{.603,.737},{.734,.658},{.455,.246},{.688,.489},{.386,.084},{.629,.662},{.340,.249},{.437,.426},{.467,.087},{.636,.631},{.623,.654},{.506,.303},{.649,.639},{.443,.307},{.340,.233},{.422,.422},{.633,.652},{.652,.624},{.390,.067},{.747,.664},{.509,.292},{.331,.240},{.329,.248},{.728,.657},{.239,.168},{.447,.686},{.691,.497},{.392,.090},{.647,.632},{.456,.091}}},
eldenhollow_base={
[1]={{.447,.269},{.783,.635},{.452,.274},{.684,.706},{.774,.663},{.729,.512},{.341,.437},{.515,.292},{.566,.588},{.675,.621},{.887,.489},{.762,.644},{.542,.661},{.744,.602},{.788,.701},{.758,.360},{.733,.505},{.659,.387},{.692,.704},{.577,.532},{.786,.437},{.784,.638},{.875,.549},{.731,.499},{.536,.236},{.646,.369},{.566,.555},{.915,.550},{.254,.449},{.750,.364},{.342,.447},{.562,.554},{.737,.596},{.776,.698},{.771,.438},{.755,.647},{.934,.552},{.425,.506},{.665,.383},{.544,.236},{.747,.594},{.742,.586},{.882,.496},{.572,.596},{.680,.614}}},
eldenrootgroundfloor_base={
[1]={{.351,.241},{.330,.337},{.736,.521},{.456,.257},{.506,.159},{.610,.920},{.255,.720},{.418,.051},{.371,.002},{.347,.239},{.451,.260},{.514,.156},{.733,.532},{.638,.372}},
[2]={{.279,.944}}},
eldenrootservices_base={
[1]={{.437,.070},{.429,.077},{.002,.330},{.009,.324}}},
elsweyr_base={
[1]={{.372,.288},{.383,.570},{.324,.409},{.403,.301},{.417,.277}}},
emberflintmine_base={
[1]={{.139,.611},{.189,.622},{.860,.299},{.762,.634},{.457,.701},{.690,.632},{.329,.644},{.537,.380},{.146,.611},{.736,.254},{.748,.625},{.789,.561},{.865,.305},{.784,.508},{.437,.832},{.449,.700},{.801,.521},{.517,.760},{.897,.488},{.173,.614},{.542,.416},{.424,.648},{.180,.635},{.145,.567},{.335,.648},{.753,.632},{.805,.560},{.138,.568},{.795,.565},{.701,.635}}},
enduum_base={
[1]={{.424,.293},{.507,.307},{.420,.301},{.401,.692},{.710,.855},{.689,.293},{.348,.389},{.445,.346},{.642,.204},{.627,.465},{.511,.386},{.439,.416},{.483,.299},{.717,.075},{.553,.600},{.568,.462},{.688,.079},{.350,.523},{.323,.437},{.324,.281},{.682,.661},{.641,.192},{.430,.418}}},
entilasfolly_base={
[1]={{.604,.397},{.303,.645},{.475,.435},{.482,.428},{.364,.353},{.813,.648},{.333,.362},{.144,.437},{.310,.649},{.820,.867},{.378,.600},{.462,.307},{.365,.645},{.669,.432},{.623,.584},{.926,.744},{.202,.396},{.131,.481},{.133,.440},{.620,.381},{.087,.458},{.608,.428},{.596,.403},{.587,.489},{.374,.357},{.821,.875},{.134,.489},{.384,.597},{.191,.393},{.932,.751},{.578,.498},{.367,.346}}},
erokii_base={
[1]={{.745,.627},{.485,.691},{.688,.808},{.137,.534},{.631,.717},{.262,.515},{.286,.859},{.535,.619},{.478,.693},{.121,.278},{.718,.696},{.685,.794},{.738,.630},{.625,.706},{.279,.516},{.471,.680}}},
etonnir_01_base={
[1]={{.220,.276},{.675,.784},{.793,.410},{.334,.298},{.971,.752}}},
ere_insidemap01={
[1]={{.312,.388},{.550,.486}}},
ere_outsidemap02={
[1]={{.734,.339},{.405,.532}}},
evergloam_base={
[1]={{.440,.625},{.329,.654},{.383,.236},{.389,.321},{.479,.246},{.384,.305},{.468,.423},{.429,.552},{.377,.395}}},
evermore_base={
[1]={{.265,.730},{.203,.356},{.361,.930},{.993,.804},{.372,.938},{.703,.972}},
[2]={{.730,.171},{.232,.621},{.223,.617}}},
exarchsstronghold_base={
[1]={{.359,.675},{.402,.236},{.538,.196},{.589,.581},{.529,.193},{.594,.574}}},
ui_map_falkreathsdemise_base={
[1]={{.323,.718},{.263,.461},{.304,.601},{.289,.645},{.186,.604},{.365,.591},{.533,.475},{.250,.534},{.391,.554},{.279,.557},{.219,.567},{.382,.461}}},
ui_map_falkreathsdemise_i_base={
[1]={{.270,.400},{.416,.882},{.416,.297},{.591,.089},{.415,.874},{.264,.395},{.411,.889}}},
ui_map_fanglairext_base={
[1]={{.414,.223},{.219,.492},{.692,.396},{.508,.163},{.594,.440},{.574,.295},{.209,.426},{.230,.559},{.519,.576},{.254,.255}}},
farangelsdelve_base={
[1]={{.435,.550},{.350,.388},{.134,.520},{.702,.182},{.785,.350},{.438,.688},{.422,.689},{.156,.513},{.251,.531},{.434,.568},{.776,.349},{.270,.538},{.618,.400},{.705,.201},{.422,.551},{.769,.322},{.629,.403},{.470,.324},{.449,.316},{.351,.381},{.370,.389},{.444,.694},{.143,.495},{.786,.330},{.716,.019},{.144,.515},{.616,.386},{.150,.509},{.423,.559},{.715,.200}}},
fardirsfolly_base={
[1]={{.064,.883},{.741,.762},{.195,.845},{.433,.757},{.057,.623},{.776,.167},{.649,.251},{.562,.630},{.437,.741},{.842,.320},{.566,.515},{.648,.682},{.643,.436},{.298,.530},{.734,.759},{.361,.442},{.287,.641},{.912,.560},{.563,.594},{.759,.548},{.575,.715},{.324,.761},{.070,.887},{.464,.398},{.768,.163},{.440,.757},{.650,.435},{.368,.448},{.907,.567}}},
fearfang_base={
[1]={{.573,.341},{.184,.351},{.809,.597},{.864,.304},{.151,.645},{.575,.334},{.178,.355},{.801,.596},{.871,.304}}},
firemothisland_base={
[1]={{.268,.616},{.378,.634}}},
flyleafcatacombs_base={
[1]={{.730,.676},{.520,.857},{.745,.669},{.232,.187},{.221,.185},{.330,.296},{.746,.264},{.326,.307},{.525,.848},{.630,.421},{.322,.287},{.517,.849},{.721,.674},{.321,.193},{.611,.168},{.544,.496},{.579,.309},{.731,.265},{.327,.187},{.541,.503},{.617,.436},{.738,.669},{.585,.317},{.592,.154},{.239,.189},{.726,.663},{.609,.156}}},
forgottencrypts_base={
[1]={{.493,.363},{.273,.164},{.487,.889},{.677,.419},{.681,.587},{.525,.494},{.274,.218},{.254,.457},{.706,.594},{.715,.230},{.756,.518},{.488,.170},{.282,.213},{.398,.579},{.505,.660},{.577,.209},{.504,.650},{.603,.616},{.680,.429},{.488,.356},{.675,.382},{.540,.429},{.068,.216},{.702,.283},{.526,.502},{.544,.386},{.689,.747},{.671,.585},{.509,.255},{.550,.160},{.709,.235},{.611,.875},{.254,.473},{.515,.662},{.674,.881},{.279,.173},{.319,.351},{.700,.836},{.707,.268},{.704,.585},{.407,.574},{.556,.661},{.752,.525},{.495,.884},{.556,.168},{.579,.797},{.615,.886},{.254,.464},{.602,.613},{.676,.224},{.557,.651},{.692,.593},{.704,.276},{.619,.873},{.275,.182},{.563,.662},{.626,.879},{.675,.893},{.678,.594},{.545,.414},{.569,.655},{.705,.830}}},
forgottendepthsfw04_base={
[1]={{.210,.453},{.204,.447},{.200,.457}}},
forgottenwastesext_base={
[1]={{.574,.517},{.446,.624},{.186,.704},{.788,.532},{.676,.432},{.169,.749},{.294,.544},{.597,.601},{.443,.617},{.605,.591},{.473,.449},{.183,.711},{.157,.546},{.395,.398},{.174,.740},{.153,.689},{.471,.441}}},
fortamol_base={
[1]={{.224,.816},{.863,.930},{.786,.605},{.216,.816},{.691,.737},{.037,.877},{.067,.587},{.094,.275},{.641,.510},{.676,.728},{.062,.583},{.215,.806},{.682,.736},{.629,.504},{.101,.283},{.781,.615}},
[2]={{.295,.139},{.195,.514}}},
fortgreenwall_base={
[1]={{.433,.461},{.748,.824},{.752,.813},{.305,.859},{.784,.650},{.458,.468},{.837,.454},{.527,.754},{.703,.596},{.843,.466},{.717,.596},{.223,.256},{.543,.751},{.242,.497},{.557,.483},{.577,.442},{.734,.817},{.454,.735},{.464,.263},{.581,.432},{.246,.504},{.343,.623},{.382,.163},{.704,.605},{.830,.459},{.741,.828},{.465,.758},{.781,.665},{.764,.650},{.757,.808},{.295,.841},{.520,.392},{.477,.869},{.650,.784},{.479,.248},{.558,.476},{.585,.188},{.210,.258},{.721,.427},{.527,.762},{.246,.490},{.337,.628},{.381,.150},{.472,.755},{.765,.657},{.292,.848},{.503,.390},{.471,.251},{.576,.185},{.207,.268},{.641,.769},{.510,.393},{.764,.665},{.593,.437},{.645,.792},{.343,.641}}},
fungalgrotto_base={
[1]={{.339,.483},{.315,.465},{.467,.239},{.861,.602},{.504,.377},{.389,.363},{.460,.373},{.557,.218},{.379,.280},{.457,.366},{.413,.188},{.859,.714},{.484,.177},{.584,.806},{.633,.305},{.566,.329},{.795,.005},{.620,.413},{.460,.297},{.470,.223},{.609,.303},{.685,.781},{.565,.214},{.595,.375},{.402,.331},{.501,.364},{.781,.595},{.494,.372},{.403,.318},{.773,.596},{.388,.296},{.801,.717},{.843,.859},{.465,.433},{.395,.369},{.856,.709},{.692,.779},{.792,.492},{.629,.419},{.468,.293},{.310,.470},{.511,.372},{.386,.280},{.559,.325},{.600,.291},{.607,.294},{.468,.181},{.397,.313},{.483,.168},{.596,.382}}},
gandranen_base={
[1]={{.521,.520},{.819,.589},{.368,.332},{.160,.325},{.090,.398},{.474,.356},{.806,.719},{.151,.557},{.722,.385},{.497,.831},{.824,.595},{.374,.337},{.486,.340},{.730,.395},{.502,.837}}},
garlasagea_base={
[1]={{.419,.581},{.551,.610},{.541,.663},{.808,.711},{.612,.445},{.668,.789},{.803,.724},{.813,.577},{.626,.654},{.805,.536},{.559,.604},{.517,.060},{.526,.310},{.543,.095},{.691,.532},{.433,.585},{.618,.400},{.384,.658},{.549,.665},{.678,.343},{.397,.114},{.716,.687},{.574,.738},{.479,.517},{.324,.621},{.811,.719},{.796,.547},{.694,.539},{.581,.740},{.673,.348}}},
glenumbra_base={
[1]={{.713,.139},{.570,.452},{.483,.610},{.568,.220},{.622,.198},{.631,.163},{.725,.336},{.388,.798},{.283,.531},{.401,.296},{.596,.263},{.491,.577},{.608,.174},{.699,.128},{.754,.390},{.593,.636},{.597,.403},{.354,.592},{.506,.268},{.352,.712},{.416,.371},{.423,.295},{.421,.798},{.563,.164},{.658,.134},{.592,.228},{.751,.136},{.700,.478},{.049,.394},{.437,.412},{.261,.547},{.601,.232},{.791,.231},{.811,.223},{.795,.220},{.415,.280},{.785,.362},{.749,.216},{.729,.148},{.455,.387},{.765,.328},{.067,.125},{.325,.558},{.695,.497},{.514,.426},{.746,.262},{.523,.230},{.487,.423},{.516,.682},{.557,.286},{.335,.564},{.297,.539},{.571,.139},{.760,.132},{.560,.227},{.463,.784},{.429,.595},{.523,.247},{.686,.237},{.625,.229},{.548,.231},{.600,.129},{.794,.202},{.781,.191},{.675,.134},{.710,.308},{.560,.234},{.466,.284},{.392,.757},{.391,.553},{.776,.341},{.289,.687},{.829,.297},{.368,.847},{.695,.325},{.242,.547},{.420,.303},{.614,.235},{.382,.566},{.396,.513},{.629,.371},{.775,.254},{.769,.165},{.758,.360},{.613,.278},{.518,.395},{.720,.134},{.434,.349},{.345,.489},{.664,.250},{.355,.729},{.755,.201},{.617,.387},{.276,.863},{.350,.704},{.786,.313},{.727,.533},{.275,.827},{.462,.445},{.437,.453},{.496,.257},{.753,.310},{.404,.723},{.714,.014},{.573,.186},{.596,.137},{.547,.514},{.360,.744},{.331,.688},{.538,.597},{.354,.817},{.339,.842},{.487,.684},{.468,.369},{.540,.431},{.605,.593},{.446,.269},{.271,.679},{.704,.426},{.633,.322},{.503,.736},{.515,.450},{.506,.395},{.475,.401},{.587,.240},{.655,.325},{.532,.250},{.557,.257},{.517,.264},{.558,.623},{.570,.261},{.581,.256},{.563,.422},{.541,.655},{.534,.219},{.741,.414},{.505,.645},{.418,.443},{.450,.531},{.360,.826},{.341,.081},{.428,.523},{.609,.202},{.596,.349},{.491,.532},{.408,.320},{.772,.156},{.239,.629},{.209,.591},{.236,.585},{.516,.534},{.443,.684},{.375,.770},{.495,.452},{.643,.263}},
[2]={{.428,.659},{.395,.517},{.541,.463},{.349,.799},{.749,.220},{.605,.203},{.382,.756},{.485,.770},{.360,.599},{.314,.657},{.446,.576},{.241,.006},{.220,.517},{.292,.416},{.449,.417},{.380,.419},{.689,.537},{.494,.565},{.492,.511},{.516,.355},{.423,.333},{.573,.323},{.576,.251},{.754,.265},{.687,.131},{.657,.152},{.588,.468},{.692,.154},{.493,.266},{.527,.295},{.502,.588},{.694,.286},{.199,.584},{.488,.621},{.638,.462},{.658,.403},{.463,.426},{.429,.271},{.315,.366},{.553,.742},{.709,.474},{.852,.287},{.494,.441},{.632,.547},{.786,.231},{.671,.297},{.455,.499},{.805,.341}}},
goldcoast_base={
[1]={{.288,.543},{.291,.201},{.209,.272},{.419,.323},{.456,.323},{.834,.655},{.591,.334},{.616,.317},{.216,.200},{.508,.475},{.632,.647},{.273,.495},{.151,.438},{.206,.319},{.674,.270},{.932,.602},{.779,.700},{.866,.595},{.683,.705},{.702,.580},{.681,.623},{.545,.449},{.664,.415},{.610,.367},{.226,.145},{.252,.402},{.636,.556},{.605,.521},{.572,.550},{.556,.563},{.206,.365},{.632,.408},{.735,.449},{.868,.501},{.287,.326},{.260,.186},{.335,.248},{.576,.451},{.254,.602},{.516,.354},{.671,.589},{.524,.312},{.379,.370},{.625,.349},{.827,.604},{.756,.662},{.464,.316},{.623,.729},{.294,.562},{.729,.628},{.248,.367},{.571,.647},{.638,.377},{.471,.325},{.489,.389},{.265,.302},{.775,.339},{.759,.359},{.389,.443}},
[2]={{.737,.488},{.641,.553},{.744,.288},{.568,.552},{.811,.628},{.662,.419},{.626,.645},{.857,.507},{.602,.520},{.751,.435},{.374,.499}}},
grahtwood_base={
[1]={{.407,.291},{.803,.539},{.752,.531},{.331,.361},{.466,.256},{.494,.194},{.240,.091},{.214,.137},{.192,.131},{.640,.330},{.654,.306},{.674,.312},{.640,.317},{.225,.286},{.249,.250},{.235,.149},{.188,.192},{.601,.655},{.646,.644},{.757,.581},{.687,.624},{.560,.175},{.269,.287},{.289,.258},{.299,.319},{.531,.205},{.566,.779},{.319,.310},{.310,.306},{.532,.332},{.339,.340},{.204,.287},{.202,.276},{.193,.207},{.238,.182},{.250,.189},{.265,.310},{.249,.232},{.367,.316},{.235,.159},{.377,.327},{.777,.581},{.733,.554},{.195,.158},{.563,.318},{.615,.247},{.479,.227},{.507,.324},{.628,.254},{.268,.183},{.441,.690},{.269,.148},{.660,.784},{.320,.338},{.599,.180},{.663,.614},{.654,.656},{.625,.660},{.651,.569},{.498,.561},{.227,.184},{.051,.201},{.417,.328},{.641,.609},{.477,.819},{.380,.374},{.555,.385},{.621,.708},{.751,.572},{.391,.730},{.506,.633},{.817,.766},{.662,.401},{.845,.754},{.240,.123},{.796,.762},{.826,.724},{.286,.230},{.603,.226},{.203,.206},{.371,.536},{.385,.746},{.843,.651},{.273,.207},{.556,.349},{.603,.327},{.483,.187},{.580,.163},{.473,.214},{.568,.810},{.567,.172},{.646,.387},{.428,.752},{.501,.772},{.212,.223},{.642,.737},{.278,.193},{.559,.362},{.458,.229},{.226,.222},{.202,.239},{.211,.195},{.772,.522},{.664,.362},{.537,.389},{.670,.343},{.517,.272},{.236,.251},{.223,.250},{.361,.333},{.258,.150},{.840,.634},{.418,.076},{.840,.581},{.459,.310},{.546,.399},{.446,.624},{.530,.639},{.486,.615},{.229,.263},{.238,.219},{.051,.343},{.647,.318},{.462,.326},{.560,.764},{.450,.305},{.516,.782},{.603,.216},{.649,.280},{.720,.625},{.597,.347},{.608,.381},{.431,.326},{.330,.308},{.274,.326},{.462,.341},{.371,.332},{.511,.546},{.665,.710},{.387,.753},{.676,.763},{.682,.715},{.595,.470},{.528,.462},{.698,.699},{.484,.630},{.567,.423}},
[2]={{.830,.714},{.381,.782},{.593,.015},{.607,.320},{.587,.746},{.335,.554},{.234,.145},{.373,.556},{.366,.525},{.323,.607},{.321,.567},{.755,.470},{.542,.381},{.488,.425},{.296,.559},{.233,.557},{.257,.528},{.453,.307},{.683,.352},{.447,.287},{.563,.017},{.290,.367},{.399,.661},{.823,.590},{.484,.798},{.343,.467},{.656,.304},{.474,.186},{.713,.558},{.386,.072},{.680,.412},{.516,.793},{.475,.657},{.451,.662},{.304,.370},{.364,.333},{.734,.429},{.516,.595},{.697,.347},{.550,.372},{.380,.390},{.245,.087},{.228,.023},{.217,.242},{.287,.333},{.411,.460},{.301,.447},{.378,.512},{.610,.374},{.823,.567},{.825,.792},{.420,.492},{.802,.675},{.411,.291},{.446,.767},{.466,.767},{.222,.336},{.701,.625}}},
gravendeep_dropbott_map={
[1]={{.771,.330}}},
gravendeep_section2_map={
[1]={{.685,.622},{.292,.557},{.742,.358},{.907,.281},{.869,.162}}},
gravendeep_section3_map={
[1]={{.870,.453},{.635,.904},{.689,.270}}},
greenshade_base={
[1]={{.497,.797},{.393,.450},{.526,.718},{.698,.867},{.604,.700},{.286,.705},{.524,.817},{.117,.490},{.315,.343},{.330,.272},{.257,.256},{.276,.153},{.622,.928},{.536,.904},{.465,.904},{.386,.517},{.232,.397},{.232,.381},{.266,.275},{.501,.793},{.508,.791},{.501,.784},{.479,.759},{.571,.644},{.300,.162},{.693,.661},{.341,.798},{.400,.187},{.365,.014},{.724,.674},{.747,.851},{.568,.678},{.358,.543},{.296,.406},{.799,.694},{.792,.686},{.735,.692},{.275,.013},{.245,.138},{.580,.328},{.593,.281},{.263,.192},{.366,.211},{.257,.286},{.254,.219},{.410,.457},{.261,.322},{.383,.708},{.598,.670},{.504,.746},{.565,.784},{.377,.278},{.264,.615},{.391,.447},{.401,.449},{.368,.624},{.261,.865},{.231,.155},{.268,.415},{.309,.744},{.795,.672},{.121,.453},{.115,.527},{.211,.291},{.423,.716},{.626,.609},{.314,.113},{.554,.662},{.522,.350},{.702,.874},{.542,.855},{.249,.838},{.317,.230},{.292,.348},{.583,.341},{.634,.407},{.626,.596},{.212,.357},{.150,.549},{.264,.853},{.729,.745},{.504,.335},{.286,.695},{.537,.803},{.304,.343},{.258,.592},{.218,.303},{.221,.321},{.726,.624},{.509,.687},{.498,.350},{.605,.748},{.533,.652},{.359,.523},{.302,.808},{.441,.727},{.018,.424},{.555,.748},{.495,.285},{.448,.224},{.479,.212},{.466,.267},{.472,.235},{.216,.315},{.432,.365},{.220,.344},{.442,.218},{.371,.228},{.508,.267},{.345,.724},{.331,.327},{.481,.704},{.745,.641},{.337,.276},{.622,.870},{.688,.436},{.378,.543},{.752,.724},{.388,.333},{.303,.073},{.688,.719},{.724,.844},{.686,.874},{.458,.889},{.309,.786},{.280,.122},{.478,.373},{.424,.226},{.410,.209},{.412,.271},{.443,.394},{.451,.423},{.325,.521},{.523,.905},{.566,.855},{.768,.775},{.650,.089},{.451,.904},{.356,.460},{.330,.062},{.533,.311},{.611,.348},{.593,.300},{.631,.887},{.644,.374},{.596,.641},{.395,.148},{.180,.404},{.153,.423},{.590,.369},{.688,.315},{.680,.316},{.684,.308},{.690,.294},{.684,.300},{.716,.317},{.695,.287},{.712,.323}},
[2]={{.259,.142},{.765,.779},{.245,.214},{.484,.353},{.683,.320},{.464,.309},{.704,.418},{.692,.617},{.748,.634},{.534,.431},{.237,.338},{.574,.334},{.173,.743},{.291,.329},{.592,.636},{.685,.821},{.125,.480},{.648,.388},{.312,.379},{.467,.403},{.295,.276},{.346,.263},{.402,.272},{.497,.301},{.595,.305},{.564,.310},{.627,.343},{.336,.184},{.361,.142},{.481,.482},{.276,.233},{.313,.548},{.473,.488},{.498,.484},{.308,.301},{.315,.803},{.401,.736},{.398,.611},{.751,.849},{.415,.290},{.499,.787},{.437,.680},{.219,.382},{.566,.772},{.643,.833},{.607,.880},{.616,.670},{.726,.697},{.357,.567},{.726,.854},{.690,.852},{.414,.214},{.476,.822},{.378,.708},{.254,.055},{.312,.075},{.620,.914},{.453,.356},{.792,.689},{.803,.689}}},
greymire_base={
[2]={{.146,.417},{.159,.420},{.450,.414}}},
gurzagsmine_base={
[1]={{.387,.725},{.392,.071},{.249,.759},{.596,.766},{.644,.383},{.318,.522},{.780,.593},{.259,.773},{.382,.714},{.624,.458},{.584,.769},{.897,.460},{.313,.775},{.791,.479},{.617,.457},{.899,.470},{.656,.386},{.304,.776},{.782,.477},{.266,.763},{.320,.514}}},
haddock_base={
[1]={{.563,.732},{.288,.469},{.407,.622},{.501,.798},{.719,.197},{.771,.604},{.605,.166},{.346,.374},{.508,.202},{.346,.387},{.616,.163},{.558,.724},{.730,.193}}},
hallinsstand_base={
[1]={{.738,.638},{.471,.765},{.825,.547},{.474,.202},{.846,.770},{.356,.221},{.428,.764},{.548,.180},{.645,.479},{.469,.911},{.795,.781},{.912,.454},{.339,.087},{.822,.537},{.732,.634}},
[2]={{.708,.660},{.618,.483},{.603,.917}}},
hallofthedead_base={
[1]={{.789,.563},{.346,.136},{.402,.227},{.319,.287},{.683,.613},{.564,.325},{.734,.048},{.425,.858},{.730,.604},{.312,.742},{.364,.845},{.790,.575},{.351,.766},{.250,.753},{.540,.504},{.447,.315},{.773,.801},{.563,.563},{.765,.668},{.337,.715},{.757,.761},{.416,.190},{.559,.585},{.291,.753},{.792,.497},{.354,.873},{.427,.278},{.500,.901},{.337,.577},{.660,.919},{.636,.913},{.416,.232},{.723,.615},{.352,.775},{.243,.755},{.335,.723},{.541,.497},{.320,.740},{.286,.750},{.628,.905}}},
hallsofregulation_base={
[1]={{.534,.438},{.366,.164},{.361,.620},{.388,.394},{.311,.267},{.034,.423},{.359,.472},{.400,.319},{.493,.259},{.530,.437},{.334,.321},{.491,.278},{.362,.242},{.358,.627},{.342,.670},{.491,.265},{.535,.430},{.329,.326},{.487,.278},{.339,.429},{.326,.574},{.336,.326},{.650,.355},{.354,.242},{.490,.287}}},
hallsofregulation_2_base={
[1]={{.341,.670},{.324,.570},{.812,.482},{.648,.356},{.373,.484},{.830,.447},{.742,.351},{.783,.476},{.803,.327},{.788,.483},{.736,.346},{.318,.574},{.391,.394}}},
harridanslair_base={
[1]={{.643,.852},{.590,.720},{.629,.678},{.385,.706},{.643,.837},{.632,.833},{.726,.415},{.262,.824},{.393,.709},{.635,.683},{.724,.051},{.479,.778},{.252,.071},{.641,.679},{.732,.513},{.709,.412},{.602,.727},{.635,.849},{.385,.713},{.272,.818},{.299,.610},{.459,.776},{.719,.408}}},
haven_base={
[1]={{.772,.688},{.106,.430},{.297,.492},{.669,.657},{.717,.441},{.650,.583},{.025,.411},{.187,.358},{.077,.669}},
[2]={{.633,.671},{.229,.687},{.695,.239}}},
haynotecave_base={
[1]={{.615,.089},{.592,.451},{.506,.171},{.644,.510},{.647,.525},{.556,.182},{.625,.083},{.465,.405},{.464,.183},{.533,.249},{.456,.409},{.567,.241},{.545,.193},{.700,.232},{.224,.504},{.593,.444},{.524,.253},{.217,.505},{.542,.180},{.694,.227}}},
hazikslair_base={
[2]={{.751,.569},{.772,.556},{.761,.558},{.521,.506},{.523,.513},{.510,.502}}},
helracitadel_base={
[1]={{.625,.761},{.411,.737},{.409,.731},{.453,.646},{.422,.724},{.053,.591},{.535,.611},{.466,.614},{.564,.678},{.494,.543},{.562,.733},{.520,.526},{.454,.766},{.495,.668},{.508,.749},{.527,.627}}},
helracitadelhallofwarrior_base={
[1]={{.759,.464},{.912,.547},{.125,.508},{.108,.435},{.915,.554},{.126,.512},{.103,.439},{.216,.573},{.160,.378},{.211,.566}}},
hewsbane_base={
[1]={{.543,.796},{.410,.547},{.062,.703},{.297,.626},{.450,.461},{.275,.681},{.421,.854},{.407,.832},{.501,.742},{.490,.794},{.410,.688},{.445,.398},{.662,.656},{.373,.673},{.477,.777},{.470,.747},{.426,.054},{.458,.538},{.041,.548},{.425,.495},{.398,.661},{.494,.394},{.298,.658},{.447,.627},{.283,.588},{.421,.386},{.387,.422},{.401,.465},{.350,.638},{.382,.544},{.553,.807},{.320,.672},{.478,.502},{.516,.414},{.652,.695},{.687,.676},{.552,.718},{.464,.605},{.336,.705},{.324,.581},{.487,.604},{.488,.453},{.580,.668},{.416,.723},{.320,.506},{.264,.538},{.347,.572},{.751,.734},{.392,.512},{.411,.770},{.330,.556},{.514,.516},{.265,.726},{.260,.743},{.286,.710},{.281,.735},{.256,.717},{.688,.688}},
[2]={{.365,.712},{.411,.444},{.390,.512},{.354,.758},{.729,.677},{.511,.403},{.475,.802},{.514,.673},{.504,.447},{.506,.722},{.372,.551},{.475,.556},{.281,.573},{.267,.538},{.324,.704},{.656,.702},{.411,.416},{.440,.584},{.596,.646},{.251,.685}}},
hightidehollow_base={
[1]={{.741,.549},{.703,.369},{.323,.401},{.375,.410},{.057,.321},{.741,.684},{.447,.756},{.445,.300},{.446,.743},{.739,.561},{.460,.369},{.698,.386},{.385,.374},{.413,.434},{.428,.293},{.455,.668},{.320,.355},{.225,.274},{.447,.438},{.514,.332},{.735,.697},{.156,.328},{.327,.392},{.432,.517},{.575,.326},{.391,.355},{.448,.283},{.462,.672},{.460,.356},{.375,.419},{.693,.378},{.380,.401},{.383,.363},{.440,.307},{.166,.328},{.427,.511},{.690,.370},{.436,.290},{.566,.328},{.708,.388},{.383,.354},{.231,.279},{.521,.337}}},
hildunessecretrefuge_base={
[1]={{.463,.782},{.795,.304},{.633,.413},{.695,.307},{.794,.294},{.646,.428},{.584,.753},{.694,.291},{.575,.759},{.869,.455},{.475,.671},{.851,.319},{.804,.292},{.707,.469},{.395,.661},{.475,.781},{.867,.459},{.854,.310},{.387,.658},{.576,.751},{.707,.456}}},
hircineshaunt_base={
[1]={{.570,.411},{.428,.367},{.473,.596},{.600,.452},{.702,.408},{.396,.136},{.314,.785},{.421,.367},{.470,.131},{.757,.483},{.190,.659},{.319,.791},{.425,.226},{.401,.805}}},
hoarfrost_base={
[1]={{.624,.764},{.989,.984},{.075,.364},{.852,.481},{.244,.969},{.657,.438},{.720,.903},{.442,.835}},
[2]={{.976,.615}}},
hoarvorpit_base={
[1]={{.460,.769},{.597,.453},{.726,.619},{.613,.080},{.774,.739},{.516,.163},{.707,.130},{.055,.697},{.629,.442},{.655,.344},{.716,.237},{.465,.780},{.264,.432},{.686,.914},{.615,.065},{.578,.684},{.744,.402},{.256,.255},{.432,.185},{.751,.365},{.593,.346},{.605,.535},{.256,.263},{.584,.034},{.707,.241},{.457,.781},{.257,.426},{.737,.405},{.642,.440},{.758,.372},{.253,.432},{.420,.184},{.605,.526},{.709,.234},{.471,.784},{.768,.744},{.742,.411},{.619,.076},{.249,.026}}},
hollowcity_base={
[1]={{.177,.903},{.097,.714},{.294,.173},{.119,.896},{.112,.896}},
[2]={{.775,.816},{.703,.256},{.789,.692},{.432,.868},{.789,.683}}},
hollowlair_base={
[2]={{.122,.774}}},
howlingsepulcherscave_base={
[1]={{.322,.297},{.330,.296},{.322,.308},{.330,.312}}},
howlingsepulchersoverland_base={
[1]={{.527,.203},{.517,.202},{.422,.579},{.467,.271},{.583,.202},{.390,.388},{.380,.738},{.523,.550},{.144,.393},{.527,.557}}},
hrotacave02_base={
[1]={{.423,.643},{.655,.241},{.496,.147},{.527,.188},{.652,.221},{.439,.619},{.505,.160},{.648,.238},{.521,.180},{.437,.648}}},
hrotacave_base={
[1]={{.881,.685},{.051,.341},{.180,.344},{.859,.899},{.236,.528},{.055,.334},{.333,.772},{.650,.657},{.858,.889},{.307,.816},{.433,.737},{.487,.626},{.895,.694},{.361,.497},{.745,.830},{.524,.455},{.179,.334},{.380,.351},{.305,.150},{.266,.562},{.554,.580},{.562,.576},{.356,.502},{.237,.521},{.050,.329}}},
icehammersvault_base={
[1]={{.476,.302},{.575,.814},{.322,.224},{.729,.769},{.170,.228},{.108,.340},{.573,.806},{.483,.300},{.186,.550},{.694,.616},{.243,.432},{.457,.486},{.254,.424},{.537,.482},{.308,.649},{.476,.563},{.891,.587},{.452,.496},{.308,.640},{.223,.336},{.404,.282},{.186,.418},{.575,.799},{.530,.478},{.484,.801},{.303,.654},{.895,.595},{.404,.289},{.482,.555},{.478,.797},{.444,.492},{.250,.432}}},
icereachpart1={
[1]={{.672,.243},{.438,.429},{.562,.314},{.615,.352},{.613,.084},{.513,.479},{.563,.391},{.576,.269},{.640,.110}}},
icereachpart2={
[1]={{.400,.286},{.820,.458},{.514,.586},{.630,.415},{.409,.440}}},
ilessantower_base={
[1]={{.205,.790},{.399,.769},{.751,.351},{.404,.717},{.556,.835},{.205,.782},{.390,.716},{.483,.805},{.273,.565},{.693,.340},{.409,.776},{.649,.334},{.735,.241},{.386,.371},{.207,.590},{.645,.481},{.445,.478},{.564,.832},{.837,.419},{.447,.554},{.814,.283},{.814,.493},{.301,.377},{.006,.340},{.753,.341},{.803,.441},{.816,.501},{.454,.476},{.395,.381},{.801,.430},{.396,.713},{.199,.796},{.809,.276},{.446,.568},{.680,.329},{.205,.576},{.648,.487},{.460,.482},{.299,.370},{.695,.330},{.274,.576},{.376,.370},{.562,.840},{.193,.792},{.447,.577}}},
ilthagsundertower02_base={
[1]={{.045,.373},{.445,.355},{.495,.165},{.461,.437},{.429,.911},{.677,.605},{.402,.561},{.425,.905},{.452,.365},{.488,.159},{.464,.446},{.469,.455},{.689,.590},{.400,.554},{.462,.368},{.696,.594},{.395,.545},{.498,.156},{.442,.364}}},
ilthagsundertower_base={
[1]={{.435,.238},{.430,.224},{.335,.651},{.411,.236},{.422,.225}}},
imperialcity_base={
[1]={{.604,.381},{.807,.484},{.383,.289},{.613,.221},{.178,.692},{.236,.579},{.694,.213},{.797,.369},{.441,.323},{.347,.377},{.213,.346},{.632,.355},{.351,.210},{.319,.579},{.261,.554},{.459,.714},{.568,.745},{.646,.671},{.560,.821},{.417,.775},{.614,.817},{.390,.363},{.230,.476},{.615,.390},{.815,.546},{.213,.555},{.601,.655},{.339,.688},{.151,.431},{.642,.314},{.360,.662},{.380,.264},{.854,.435},{.811,.584},{.720,.519},{.666,.556},{.282,.701},{.694,.567},{.414,.705},{.552,.176},{.711,.275},{.262,.728},{.658,.454},{.572,.665},{.765,.558},{.782,.368},{.391,.801},{.630,.258},{.617,.200},{.662,.478},{.796,.637},{.684,.759},{.138,.534},{.676,.730},{.072,.331},{.357,.246},{.344,.321},{.647,.184},{.177,.555},{.845,.404},{.339,.181},{.220,.267},{.439,.809},{.074,.058},{.766,.339},{.711,.417},{.687,.349},{.281,.261},{.145,.594},{.212,.383},{.165,.354},{.770,.281},{.611,.778},{.529,.311},{.390,.302},{.542,.145},{.613,.281},{.178,.386},{.385,.826},{.417,.323},{.329,.754},{.792,.517},{.598,.309},{.234,.293},{.659,.629},{.461,.334},{.505,.319},{.446,.150},{.635,.711},{.264,.335},{.517,.158},{.569,.328},{.324,.483},{.570,.284},{.534,.341},{.587,.153},{.297,.325},{.483,.165},{.330,.535},{.410,.277},{.194,.588},{.271,.519},{.180,.450},{.583,.699},{.820,.668},{.304,.353},{.766,.415},{.679,.803},{.727,.235},{.429,.746},{.483,.771}}},
imperialprisondistrictdun_base={
[1]={{.308,.407},{.300,.404},{.299,.416}}},
imperialprisondunint01_base={
[1]={{.236,.665},{.431,.856},{.212,.183},{.205,.433},{.229,.670},{.057,.589},{.198,.425},{.213,.176},{.024,.673},{.198,.432}}},
imperialprisondunint02_base={
[1]={{.537,.755},{.682,.056},{.537,.758},{.536,.762}}},
imperialprisondunint03_base={
[1]={{.556,.528},{.102,.587},{.131,.851},{.367,.598},{.765,.354},{.561,.534},{.756,.355}}},
imperialprisondunint04_base={
[1]={{.581,.890},{.360,.277}}},
imperialsewer_dagfall3b_base={
[1]={{.419,.579}}},
imperialsewer_daggerfall1_base={
[1]={{.200,.629},{.226,.639},{.142,.632},{.211,.610},{.137,.619},{.096,.586},{.226,.671},{.106,.594},{.186,.596},{.162,.656},{.142,.605},{.140,.586},{.190,.657},{.017,.606},{.111,.624}}},
imperialsewer_daggerfall2_base={
[1]={{.335,.569},{.283,.520},{.304,.574},{.266,.538},{.278,.559},{.324,.553},{.313,.563},{.335,.523}}},
imperialsewer_daggerfall3_base={
[1]={{.411,.568},{.419,.578},{.384,.569},{.400,.543},{.399,.558}}},
imperialsewer_ebonheart3_base={
[1]={{.427,.455},{.419,.447},{.410,.499},{.404,.483}}},
imperialsewer_ebonheart3b_base={
[1]={{.431,.481},{.446,.473},{.404,.483}}},
imperialsewers_aldmeri1_base={
[1]={{.849,.643},{.897,.655},{.869,.627},{.866,.647},{.871,.657},{.826,.655},{.834,.618},{.898,.624}}},
imperialsewers_aldmeri2_base={
[1]={{.734,.601},{.737,.520},{.754,.557},{.731,.587},{.745,.537},{.748,.578},{.706,.539},{.717,.560},{.775,.588},{.733,.505},{.731,.558},{.763,.561},{.705,.514},{.780,.570},{.738,.555},{.757,.593}}},
imperialsewers_aldmeri3_base={
[1]={{.641,.578},{.645,.566},{.644,.548},{.637,.517},{.664,.550}}},
imperialsewers_ebon1_base={
[1]={{.482,.332},{.479,.282},{.450,.286},{.439,.289},{.495,.310},{.450,.298},{.487,.266},{.459,.244}}},
imperialsewers_ebon2_base={
[1]={{.380,.380},{.451,.353},{.436,.386},{.400,.387},{.412,.388},{.457,.388},{.402,.360},{.437,.418},{.411,.405},{.426,.414},{.383,.369},{.464,.423},{.439,.371},{.468,.409},{.385,.407}}},
innerseaarmature_base={
[1]={{.227,.921},{.838,.427},{.178,.917},{.609,.143},{.191,.577},{.521,.535},{.835,.435},{.379,.568},{.222,.734},{.261,.587},{.355,.349},{.614,.236},{.347,.826},{.328,.744},{.612,.528},{.550,.081},{.479,.129},{.465,.249},{.233,.916},{.481,.138},{.457,.245},{.717,.378},{.535,.542},{.610,.152},{.551,.453},{.184,.912},{.622,.229},{.601,.538},{.270,.584},{.596,.531},{.832,.423},{.473,.247},{.224,.915},{.603,.148},{.214,.736},{.596,.150},{.613,.223}}},
jaggerjaw_base={
[1]={{.486,.270},{.495,.662},{.353,.734},{.384,.749},{.588,.807},{.542,.448},{.710,.593},{.701,.750},{.359,.205},{.520,.518},{.529,.148},{.799,.624},{.575,.209},{.511,.058},{.812,.591},{.493,.260},{.805,.592},{.437,.529},{.512,.823},{.541,.752},{.453,.265},{.517,.508},{.356,.718},{.497,.580},{.523,.819},{.391,.741},{.708,.748},{.459,.104},{.505,.574},{.527,.747},{.518,.500},{.573,.225},{.399,.742},{.430,.530},{.594,.811},{.500,.657},{.711,.600}}},
jodeslight_base={
[1]={{.458,.436},{.574,.620},{.475,.623},{.483,.198},{.483,.250},{.178,.536},{.628,.851},{.205,.048},{.411,.520},{.841,.448},{.470,.437},{.405,.333},{.467,.634},{.165,.170},{.788,.319},{.612,.334},{.569,.571},{.857,.675},{.147,.706},{.571,.611},{.113,.481},{.171,.541},{.637,.845},{.195,.481},{.397,.515},{.793,.312},{.577,.572},{.567,.642},{.863,.680},{.198,.473},{.465,.431},{.467,.621},{.786,.309},{.575,.639}}},
kardala_base={
[1]={{.455,.518}}},
karthdar_base={
[2]={{.337,.867},{.329,.862}}},
kennelrun_base={
[1]={{.463,.562},{.543,.362},{.462,.323},{.115,.383},{.246,.288},{.566,.453},{.507,.381},{.455,.566},{.256,.478},{.706,.484},{.850,.662},{.788,.535},{.803,.443},{.307,.564},{.875,.695},{.511,.492},{.780,.531},{.449,.312},{.403,.325},{.524,.430},{.772,.467},{.305,.465}}},
khartagpoint_base={
[1]={{.522,.143},{.415,.354},{.755,.455},{.461,.092},{.814,.361},{.703,.734},{.423,.307},{.491,.412},{.745,.464},{.514,.143},{.420,.298},{.469,.086},{.758,.606},{.493,.315},{.462,.085},{.747,.456},{.295,.765},{.431,.295},{.806,.618},{.476,.618},{.558,.669},{.550,.445},{.777,.167},{.482,.623},{.765,.611},{.220,.272},{.303,.763},{.498,.415},{.821,.359},{.430,.302},{.810,.611},{.494,.306},{.917,.304},{.468,.094},{.616,.465},{.774,.057},{.707,.743},{.411,.349}}},
khenarthisroost_base={
[1]={{.056,.833},{.630,.789},{.671,.753},{.743,.688},{.767,.664},{.682,.509},{.771,.512},{.779,.529},{.827,.522},{.799,.408},{.631,.486},{.331,.301},{.275,.284},{.230,.288},{.187,.333},{.737,.655},{.706,.587},{.827,.471},{.217,.404},{.092,.487},{.105,.497},{.254,.647},{.257,.631},{.387,.772},{.517,.716},{.403,.815},{.407,.747},{.640,.632},{.660,.514},{.566,.586},{.249,.348},{.103,.510},{.175,.429},{.744,.424},{.581,.543},{.619,.747},{.509,.816},{.496,.794},{.213,.628},{.061,.502},{.347,.545},{.110,.532},{.411,.084},{.502,.058},{.513,.633},{.414,.558},{.326,.378},{.169,.617},{.109,.565},{.630,.625},{.688,.533},{.407,.655},{.700,.727},{.385,.593},{.579,.189},{.168,.535},{.509,.505},{.351,.356},{.523,.732},{.408,.444},{.459,.589},{.615,.267},{.322,.595},{.423,.760},{.185,.462},{.290,.318},{.310,.554},{.399,.391},{.775,.303},{.424,.322},{.605,.366},{.067,.680},{.263,.653},{.379,.747},{.214,.424},{.343,.781},{.322,.752},{.787,.599},{.192,.611},{.347,.816},{.310,.680},{.824,.553},{.305,.750},{.680,.647},{.636,.306},{.564,.675},{.420,.589},{.244,.406},{.406,.367},{.256,.512},{.233,.461},{.417,.756},{.633,.727},{.252,.338},{.207,.357},{.608,.832},{.494,.732}},
[2]={{.424,.055},{.115,.497},{.824,.488},{.368,.431},{.675,.548},{.700,.608},{.767,.345},{.606,.647},{.635,.683},{.549,.664},{.660,.420},{.612,.515},{.404,.715},{.210,.478},{.244,.515},{.284,.442},{.298,.404},{.241,.338},{.235,.562},{.740,.474},{.779,.316},{.740,.498},{.461,.648},{.344,.405},{.376,.064},{.405,.391},{.359,.735},{.761,.432},{.739,.428},{.331,.569}}},
kingscrest_base={
[1]={{.857,.522},{.582,.508},{.867,.485},{.578,.476},{.613,.205},{.603,.181},{.587,.499},{.777,.251},{.755,.753},{.872,.466},{.715,.421},{.755,.763},{.772,.769},{.777,.596},{.628,.190},{.623,.738},{.309,.474},{.850,.524},{.699,.409},{.773,.604},{.554,.276},{.563,.484},{.759,.747},{.366,.445},{.456,.278},{.674,.503},{.746,.271},{.543,.750},{.302,.472},{.765,.268},{.833,.521},{.627,.732},{.573,.276},{.765,.744},{.771,.259},{.855,.477},{.638,.515},{.533,.742},{.617,.764},{.579,.263},{.569,.478},{.374,.442},{.862,.481},{.782,.748},{.549,.746},{.452,.270},{.659,.726},{.781,.768},{.575,.254},{.436,.256},{.630,.177},{.707,.422},{.448,.281},{.380,.438},{.571,.510},{.854,.484},{.615,.748},{.840,.519}}},
kingshavenext_base={
[1]={{.633,.555},{.528,.580},{.364,.630},{.245,.470},{.362,.634},{.461,.629}}},
koeglinmine_base={
[1]={{.522,.342},{.600,.390},{.596,.377},{.303,.192},{.450,.124},{.693,.344},{.668,.515},{.297,.199},{.759,.422},{.388,.288},{.515,.350},{.784,.530},{.501,.267},{.677,.505},{.305,.201},{.740,.429},{.524,.353},{.783,.538}}},
koeglinvillage_base={
[1]={{.144,.054},{.150,.050},{.471,.249},{.455,.644},{.463,.637}},
[2]={{.403,.607},{.538,.614},{.268,.738},{.398,.613},{.136,.105},{.282,.742}}},
koradurfw02_base={
[1]={{.201,.715},{.525,.807},{.689,.696},{.700,.697},{.512,.816},{.196,.709},{.195,.719},{.684,.705}}},
kozanset_base={
[1]={{.615,.011},{.379,.415},{.482,.304},{.781,.333},{.523,.132},{.458,.127},{.406,.321},{.493,.308},{.396,.330},{.488,.299}},
[2]={{.509,.658},{.612,.808},{.586,.689},{.404,.072}}},
kragenmoor_base={
[1]={{.538,.357},{.410,.648},{.717,.459},{.276,.312},{.614,.607},{.705,.684},{.329,.278},{.297,.183},{.323,.519},{.357,.262},{.209,.307},{.536,.702},{.787,.745},{.962,.545},{.918,.441},{.356,.269},{.788,.737},{.283,.314}},
[2]={{.515,.674},{.473,.575},{.370,.509},{.315,.578},{.234,.190},{.316,.571}}},
kunasdelve_base={
[1]={{.618,.668},{.568,.340},{.390,.294},{.572,.483},{.555,.294},{.521,.134},{.616,.661},{.768,.521},{.397,.296},{.450,.301},{.490,.332},{.790,.425},{.471,.014},{.557,.624},{.562,.347},{.631,.368},{.136,.301},{.315,.204},{.162,.308},{.766,.350},{.602,.214},{.561,.654},{.791,.315},{.794,.418},{.782,.530},{.445,.306},{.498,.338},{.787,.435},{.554,.614},{.628,.384},{.162,.319},{.480,.145},{.777,.524},{.557,.339},{.153,.322},{.311,.210},{.798,.316},{.130,.295},{.395,.289},{.569,.477},{.552,.287},{.798,.323},{.638,.367}}},
kwamacolony_base={
[1]={{.140,.558},{.154,.314},{.295,.362},{.241,.662},{.392,.424,},{.366,.743},{.458,.792},{.508,.646},{.554,.793},{.621,.82}}},
lillandrill_base={
[1]={{.639,.322}}},
lilmothcity_base={
[1]={{.450,.765}}},
lionsden_hiddentunnel_base={
[1]={{.711,.409},{.682,.387},{.691,.396}}},
lipsandtarn_base={
[1]={{.369,.086},{.601,.522},{.375,.401},{.519,.155},{.671,.259},{.661,.613},{.169,.503},{.637,.736},{.594,.515},{.374,.097},{.523,.663},{.749,.294},{.518,.498},{.665,.390},{.530,.095},{.176,.068},{.387,.656},{.509,.156},{.736,.286},{.598,.525},{.657,.389},{.375,.090},{.517,.096},{.528,.158},{.742,.280},{.732,.294},{.168,.674},{.741,.298},{.664,.383},{.664,.268},{.531,.662},{.522,.088}}},
lostcity_base={
[1]={{.421,.461},{.453,.640},{.601,.719},{.425,.467},{.485,.492},{.473,.565},{.705,.725},{.481,.486},{.463,.383},{.324,.641},{.560,.230},{.472,.416},{.440,.596},{.396,.605},{.618,.488},{.370,.656},{.435,.858},{.559,.163},{.361,.005},{.556,.627},{.405,.668},{.444,.544},{.491,.692},{.431,.623},{.349,.446},{.411,.898},{.420,.051},{.571,.699},{.477,.597},{.606,.724},{.405,.558},{.453,.650},{.350,.474},{.551,.257},{.426,.457},{.624,.484},{.357,.447},{.499,.694}}},
lostshipyard_map001={
[1]={{.620,.625},{.763,.584},{.270,.424},{.288,.452},{.397,.606},{.748,.665},{.804,.626},{.804,.607},{.789,.639},{.369,.498},{.776,.634},{.386,.390},{.524,.617},{.374,.538},{.301,.555},{.363,.575},{.414,.370},{.757,.646},{.523,.634},{.502,.573},{.799,.679},{.311,.592}}},
lothna_base={
[1]={{.307,.448},{.388,.364},{.739,.586},{.466,.214},{.486,.506},{.425,.777},{.310,.458},{.389,.354},{.458,.206},{.494,.500}}},
lowerbthanuel_base={
[1]={{.737,.826},{.423,.281},{.769,.607},{.493,.220},{.635,.258},{.644,.678},{.761,.821},{.779,.610},{.411,.450},{.412,.276},{.500,.662},{.781,.438},{.412,.267},{.625,.256},{.675,.442},{.645,.685},{.746,.821},{.415,.439},{.653,.685},{.631,.678},{.776,.603},{.785,.429},{.406,.282},{.510,.657},{.629,.248},{.421,.264},{.774,.614},{.667,.442},{.419,.272}}},
marchodsacrifices_base={
[1]={{.326,.337},{.402,.263},{.302,.366},{.737,.628}}},
maarsoutsidemap003_base={
[1]={{.426,.363},{.268,.815},{.667,.391},{.576,.527},{.498,.228},{.682,.338},{.268,.816},{.427,.363},{.325,.775},{.616,.505}}},
maarsmap04_base={
[1]={{.925,.233},{.857,.314},{.500,.589},{.856,.308},{.502,.592},{.917,.230},{.466,.238},{.140,.530}}},
maarsmap05_base={
[1]={{.745,.250},{.524,.595},{.374,.472},{.695,.409},{.383,.600},{.750,.245},{.221,.515},{.527,.595},{.138,.353},{.809,.455},{.716,.473},{.568,.494}}},
maarsmap06_base={
[1]={{.269,.384},{.638,.472},{.635,.503},{.492,.247},{.634,.507},{.390,.316},{.224,.626}}},
malabaltor_base={
[1]={{.241,.47},{.276,.631},{.216,.585},{.591,.453},{.767,.536},{.634,.462},{.812,.203},{.814,.191},{.852,.207},{.841,.246},{.211,.539},{.835,.207},{.852,.251},{.203,.426},{.677,.829},{.356,.599},{.602,.872},{.721,.271},{.579,.617},{.192,.590},{.554,.320},{.282,.418},{.425,.531},{.405,.505},{.564,.440},{.600,.424},{.562,.421},{.655,.847},{.753,.754},{.542,.648},{.671,.651},{.760,.497},{.866,.261},{.864,.192},{.871,.166},{.838,.146},{.794,.182},{.782,.171},{.766,.225},{.791,.217},{.595,.530},{.238,.572},{.500,.690},{.660,.654},{.733,.214},{.785,.232},{.373,.597},{.813,.219},{.465,.562},{.756,.183},{.508,.719},{.266,.531},{.441,.653},{.571,.774},{.781,.394},{.765,.409},{.331,.414},{.284,.556},{.311,.418},{.411,.477},{.514,.641},{.509,.320},{.812,.211},{.742,.200},{.811,.153},{.728,.746},{.403,.572},{.250,.503},{.242,.440},{.740,.801},{.362,.617},{.309,.479},{.218,.563},{.466,.626},{.201,.606},{.614,.858},{.264,.057},{.203,.509},{.342,.597},{.258,.565},{.539,.552},{.743,.649},{.572,.582},{.205,.596},{.515,.560},{.577,.712},{.802,.269},{.761,.316},{.212,.515},{.287,.549},{.423,.644},{.673,.394},{.415,.627},{.422,.522},{.562,.603},{.701,.288},{.464,.352},{.162,.606},{.788,.440},{.237,.464},{.372,.605},{.612,.567},{.634,.807},{.781,.214},{.794,.481},{.722,.669},{.479,.318},{.612,.542},{.578,.638},{.626,.534},{.514,.659},{.616,.461},{.625,.447},{.612,.493},{.515,.422},{.655,.625},{.423,.592},{.225,.465},{.495,.445},{.798,.231},{.745,.417},{.716,.406},{.653,.418},{.773,.337},{.645,.680},{.626,.417},{.474,.711},{.548,.410},{.218,.410},{.725,.763},{.221,.486},{.357,.400},{.743,.488},{.399,.417},{.611,.301},{.586,.685},{.275,.610},{.569,.712},{.560,.698},{.439,.677},{.669,.283},{.493,.418},{.305,.613},{.203,.527},{.816,.381},{.576,.527},{.852,.307},{.613,.514},{.152,.430}},
[2]={{.376,.594},{.412,.655},{.389,.405},{.454,.631},{.639,.330},{.605,.294},{.678,.648},{.722,.520},{.846,.256},{.423,.440},{.433,.586},{.172,.627},{.231,.401},{.282,.621},{.207,.534},{.590,.527},{.696,.757},{.715,.405},{.650,.768},{.294,.399},{.235,.636},{.377,.617},{.449,.651},{.416,.566},{.367,.394},{.480,.435},{.494,.565},{.639,.508},{.577,.386},{.579,.318},{.571,.315},{.617,.578},{.516,.332},{.572,.703},{.186,.572},{.794,.432},{.769,.440},{.714,.288},{.690,.250},{.728,.224},{.820,.421},{.532,.759},{.867,.156},{.536,.767},{.816,.271},{.633,.881},{.768,.195},{.266,.628},{.229,.505},{.123,.538}}},
malsorrastomb_base={
[1]={{.398,.489},{.546,.672},{.384,.730},{.468,.004},{.751,.388},{.693,.691},{.532,.548},{.434,.350},{.361,.423},{.511,.764},{.799,.360},{.211,.405},{.254,.641},{.659,.612},{.153,.361},{.666,.489},{.839,.448},{.696,.307},{.345,.509},{.744,.390},{.388,.488},{.247,.630},{.248,.646},{.457,.382},{.740,.397},{.162,.357},{.352,.509},{.386,.496},{.240,.634},{.499,.755},{.748,.397},{.351,.517},{.695,.316}}},
marbruk_base={
[1]={{.387,.805},{.390,.796},{.395,.802}}},
matusakin_base={
[1]={{.811,.444},{.258,.372},{.474,.845},{.428,.475},{.800,.404},{.081,.844},{.425,.819},{.374,.094},{.428,.607},{.625,.679},{.471,.852},{.419,.826},{.088,.855},{.620,.672},{.757,.747},{.490,.252},{.368,.460},{.461,.498},{.702,.815},{.411,.311},{.410,.709},{.302,.438},{.500,.849},{.373,.086}}},
maw_of_lorkaj_base={
[1]={{.588,.362},{.163,.731},{.162,.724},{.596,.361}}},
mawlorkajsevenriddles_base={
[1]={{.698,.524},{.707,.480},{.745,.515}}},
mawlorkajsuthaysanctuary_base={
[1]={{.464,.829},{.462,.819},{.471,.832},{.515,.830},{.479,.829},{.515,.821}}},
ui_map_mazzatunext_base={
[1]={{.749,.729},{.369,.274},{.686,.253},{.397,.265},{.329,.707}}},
mehrunesspite_base={
[1]={{.541,.199},{.301,.712},{.436,.714},{.577,.878},{.591,.591},{.791,.172},{.299,.515},{.112,.522},{.488,.406},{.546,.204},{.460,.783},{.231,.647},{.290,.387},{.637,.402},{.180,.401},{.788,.236},{.534,.332},{.186,.509},{.288,.520},{.802,.189},{.103,.525},{.785,.243},{.578,.885},{.583,.591},{.405,.805},{.446,.724},{.787,.302},{.762,.587},{.805,.172},{.481,.407},{.295,.716},{.219,.649},{.401,.794},{.443,.714},{.778,.306},{.789,.258},{.538,.338},{.028,.383},{.453,.778},{.786,.313},{.104,.516},{.795,.253},{.439,.708}}},
mephalasnest_base={
[1]={{.764,.462},{.352,.397},{.527,.494},{.053,.469},{.131,.384},{.123,.590},{.176,.497},{.385,.445},{.354,.404},{.560,.294},{.054,.460},{.558,.404},{.057,.422},{.735,.594},{.653,.624},{.534,.499},{.695,.657},{.648,.402},{.135,.583},{.615,.487},{.399,.582},{.468,.394},{.480,.298},{.734,.604},{.658,.613},{.771,.460},{.205,.535},{.139,.383},{.399,.573},{.061,.474},{.549,.409},{.472,.297},{.385,.437},{.759,.459},{.164,.496},{.548,.497},{.743,.606},{.126,.584},{.561,.413},{.539,.494},{.145,.378},{.128,.377},{.616,.478},{.569,.408},{.210,.527}}},
mhkmoonhunterkeep_base={
[1]={{.674,.516},{.640,.619}}},
mhkmoonhunterkeep2_base={
[1]={{.391,.703},{.344,.715},{.634,.368},{.520,.523},{.524,.520}}},
mhkmoonhunterkeep3_base={
[1]={{.100,.525},{.237,.877},{.099,.309},{.256,.512},{.254,.353},{.260,.406}}},
minesofkhuras_base={
[1]={{.254,.383},{.362,.284},{.375,.752},{.420,.340},{.368,.356},{.395,.452},{.245,.391},{.330,.133},{.671,.506},{.286,.100},{.242,.678},{.697,.817},{.360,.350},{.127,.392},{.399,.461},{.305,.369},{.376,.757},{.335,.143},{.384,.719},{.319,.393},{.282,.473},{.373,.579},{.714,.616},{.235,.413},{.296,.619},{.700,.809},{.389,.703},{.291,.469},{.412,.336},{.376,.572},{.367,.275},{.252,.677},{.419,.348}}},
mistral_base={
[1]={{.814,.695},{.168,.488},{.069,.481},{.157,.495},{.040,.289},{.346,.407},{.435,.700},{.131,.025},{.875,.646},{.054,.200},{.806,.697},{.092,.906},{.416,.985},{.339,.413},{.447,.697},{.885,.650},{.127,.032},{.063,.476},{.884,.641},{.808,.690},{.352,.412},{.033,.285},{.056,.209}},
[2]={{.051,.293},{.817,.750},{.059,.289}}},
mobarmine_base={
[1]={{.256,.580},{.098,.632},{.411,.576},{.477,.232},{.413,.568},{.465,.233},{.378,.479},{.278,.474},{.318,.571},{.467,.245},{.404,.574},{.223,.558},{.671,.478},{.385,.475},{.332,.589},{.237,.573},{.383,.484},{.673,.486},{.455,.232},{.256,.572},{.301,.557}}},
molavar_base={
[1]={{.713,.614},{.721,.623},{.644,.575},{.229,.630},{.857,.696},{.236,.638},{.495,.617},{.367,.391},{.636,.578},{.714,.621},{.483,.616}}},
moongravesection2_base={
[1]={{.630,.201},{.260,.548},{.525,.773}}},
moongravesection3_base={
[1]={{.769,.691},{.630,.217}}},
moongravesection4_base={
[1]={{.408,.558},{.399,.673},{.481,.326},{.449,.360},{.490,.180},{.387,.867}}},
morkul_base={
[1]={{.563,.827},{.383,.880},{.141,.468},{.720,.187},{.203,.954},{.908,.065},{.193,.951},{.135,.464},{.381,.886}},
[2]={{.416,.419},{.239,.187},{.231,.192}}},
mournhold_base={
[1]={{.358,.347},{.682,.125},{.721,.212},{.511,.778},{.792,.602},{.858,.765},{.326,.895},{.233,.155},{.008,.864},{.203,.841},{.012,.820},{.429,.937},{.645,.897},{.509,.115}},
[2]={{.326,.386},{.359,.572},{.586,.539},{.047,.843},{.742,.411},{.479,.896},{.678,.223}}},
mtharnaz_base={
[1]={{.510,.375},{.506,.383},{.173,.663},{.860,.663},{.376,.518},{.860,.651},{.866,.655},{.163,.667}}},
muckvalleycavern_base={
[1]={{.698,.213},{.134,.783},{.708,.383},{.411,.714},{.007,.198},{.232,.764},{.849,.286},{.224,.761},{.387,.784},{.123,.767},{.629,.370},{.415,.696},{.353,.440},{.516,.611},{.401,.699},{.164,.656},{.717,.368},{.378,.831},{.350,.717},{.365,.641},{.327,.452},{.135,.761},{.358,.724},{.398,.782},{.510,.614},{.703,.206},{.364,.657},{.220,.768},{.384,.798},{.620,.361},{.359,.710},{.422,.700},{.691,.209},{.378,.847},{.706,.366},{.623,.379},{.328,.436},{.408,.692},{.857,.292},{.169,.648},{.342,.720}}},
mudtreemine_base={
[1]={{.779,.580},{.592,.434},{.781,.596}}},
murciensclaim_base={
[1]={{.654,.208},{.231,.359},{.662,.204},{.588,.408},{.223,.188},{.814,.296},{.520,.638},{.340,.092},{.448,.091},{.687,.310},{.520,.307},{.160,.459},{.647,.206},{.776,.445},{.222,.349},{.337,.353},{.515,.234},{.574,.415},{.621,.258},{.771,.452},{.120,.312},{.326,.354},{.218,.202},{.514,.629},{.337,.596},{.303,.661},{.570,.320},{.689,.318},{.291,.362},{.515,.298},{.155,.465},{.282,.354},{.466,.093},{.332,.585},{.338,.100},{.575,.315}}},
murkmire_base={
[1]={{.41,.405},{.383,.729},{.661,.674},{.168,.432},{.203,.284},{.239,.511},{.276,.628},{.293,.319},{.293,.654},{.317,.675},{.327,.374},{.337,.405},{.339,.503},{.341,.267},{.364,.604},{.375,.336},{.382,.526},{.384,.715},{.388,.484},{.398,.535},{.041,.405},{.443,.644},{.452,.739},{.479,.647},{.488,.492},{.500,.654},{.510,.734},{.541,.561},{.543,.772},{.564,.637},{.577,.599},{.581,.495},{.616,.578},{.643,.642},{.645,.752},{.647,.425},{.654,.293},{.675,.317},{.675,.366},{.678,.281},{.684,.847},{.721,.273},{.734,.335},{.074,.637},{.751,.646},{.778,.425},{.819,.672},{.847,.633},{.091,.973},{.094,.352},{.945,.781}}},
narilnagaia_base={
[1]={{.490,.353},{.791,.722},{.521,.597},{.168,.565},{.320,.495},{.208,.369},{.051,.835},{.463,.475},{.194,.366},{.540,.221},{.702,.677},{.492,.350},{.700,.668},{.526,.214},{.526,.227},{.453,.476},{.307,.499},{.781,.727},{.505,.367},{.460,.485},{.205,.362},{.531,.222}}},
narsis_base={
[1]={{.298,.388},{.331,.205},{.282,.373},{.821,.959},{.965,.465},{.898,.652},{.339,.203}},
[2]={{.427,.431},{.433,.437}}},
nchuandzel_base={
[1]={{.627,.715},{.861,.164},{.786,.341},{.524,.781},{.749,.518},{.582,.518},{.714,.083}}},
nchuandzelv2_base={
[1]={{.719,.189}}},
nchuleft_base={
[1]={{.354,.206},{.584,.769},{.579,.759},{.354,.199},{.577,.767},{.345,.194},{.592,.755},{.589,.775}}},
nchuleft2_base={
[1]={{.637,.507},{.659,.513},{.065,.502},{.640,.497},{.645,.515}}},
nchuleftdepths_base={
[1]={{.394,.335},{.266,.193},{.387,.327},{.258,.415},{.659,.713},{.730,.336},{.730,.344},{.222,.174},{.274,.204},{.272,.187},{.258,.198},{.459,.656},{.408,.327},{.538,.457},{.740,.345},{.451,.656},{.559,.324},{.545,.459},{.677,.500},{.495,.055},{.655,.721},{.679,.507},{.645,.725},{.397,.114},{.400,.324},{.488,.552},{.747,.451},{.223,.167},{.404,.123},{.460,.430},{.578,.502},{.723,.339},{.577,.158},{.537,.448},{.556,.318},{.454,.663}}},
nchuleftingth1_base={
[1]={{.697,.357},{.705,.366},{.697,.369},{.713,.367},{.711,.360}}},
nchuleftingth3_base={
[1]={{.439,.449},{.453,.369},{.832,.720},{.593,.481},{.378,.509},{.469,.382},{.857,.548},{.350,.302},{.419,.489},{.240,.612},{.116,.584},{.350,.310},{.079,.512},{.449,.376},{.445,.453}}},
nchuleftingth4_base={
[1]={{.748,.538},{.418,.441},{.409,.617}}},
nchuleftingth5_base={
[1]={{.616,.191},{.464,.397},{.732,.682},{.457,.402},{.461,.391},{.784,.549},{.731,.691},{.787,.559},{.361,.217},{.758,.340},{.739,.685},{.780,.543},{.778,.553},{.365,.210}}},
nchuleftingth6_base={
[1]={{.785,.449}}},
nesalas_base={
[1]={{.504,.438},{.423,.394},{.167,.225},{.496,.432},{.585,.848},{.636,.774},{.311,.854},{.500,.263},{.155,.229},{.311,.146},{.431,.398},{.121,.624},{.695,.591},{.589,.864},{.635,.765},{.303,.844},{.129,.619},{.592,.853},{.119,.615},{.318,.145}}},
newtcave_base={
[1]={{.234,.309},{.608,.614},{.520,.681},{.513,.684},{.434,.314},{.448,.731},{.637,.717},{.596,.750},{.315,.487},{.131,.308},{.330,.371},{.137,.278},{.530,.615},{.549,.740},{.358,.253},{.615,.617},{.079,.344},{.564,.744},{.627,.713},{.600,.753},{.140,.316},{.147,.270},{.144,.307},{.617,.716},{.346,.257},{.323,.384},{.443,.314},{.526,.680},{.625,.725},{.528,.624},{.606,.606},{.145,.261},{.522,.693},{.235,.317},{.226,.310},{.594,.759},{.220,.317}}},
nighthollowkeep1_base={
[1]={{.226,.597},{.284,.502},{.335,.294},{.497,.623},{.353,.186},{.577,.806}}},
nimalten_base={
[1]={{.445,.801},{.547,.308},{.379,.198},{.661,.538},{.408,.752},{.618,.056},{.205,.378},{.158,.829},{.753,.799},{.661,.548},{.441,.794}}},
nisincave_base={
[1]={{.078,.064},{.232,.517},{.664,.448},{.079,.647},{.595,.607},{.616,.044},{.687,.296},{.231,.748},{.489,.416},{.626,.430},{.670,.436},{.126,.662},{.292,.554},{.169,.552},{.330,.525},{.222,.588},{.185,.554},{.622,.579},{.140,.680},{.310,.723},{.482,.421},{.134,.688},{.237,.509},{.126,.669},{.130,.678},{.208,.594},{.211,.585}}},
northpoint_base={
[1]={{.234,.680},{.528,.065},{.490,.239},{.272,.433},{.747,.154},{.329,.120},{.834,.413},{.421,.402},{.248,.529},{.648,.290},{.519,.400},{.252,.597},{.100,.583},{.852,.795},{.558,.655},{.726,.270},{.222,.879},{.000,.122},{.778,.964},{.217,.100},{.077,.453},{.106,.767},{.774,.958},{.230,.674},{.214,.091},{.098,.763},{.724,.278},{.078,.446},{.336,.125},{.235,.687},{.533,.077},{.248,.522},{.238,.674},{.526,.079},{.850,.802},{.489,.232},{.747,.164},{.328,.131},{.823,.412},{.717,.269},{.093,.579},{.637,.290},{.280,.438},{.064,.286},{.487,.246},{.273,.441},{.250,.607},{.856,.789},{.831,.424},{.843,.795},{.565,.652},{.857,.801},{.336,.134},{.643,.276}},
[2]={{.310,.916},{.051,.554},{.747,.953}}},
norvulkruins_base={
[1]={{.252,.254},{.246,.457},{.821,.649},{.445,.374},{.239,.247},{.460,.381},{.246,.444},{.347,.830},{.816,.659},{.537,.590},{.673,.545},{.737,.791},{.576,.055},{.244,.256},{.464,.666},{.446,.382},{.820,.665},{.526,.591},{.756,.773},{.596,.555},{.345,.843},{.538,.579},{.075,.785},{.454,.384}}},
obsidianscar_base={
[1]={{.754,.269},{.699,.760},{.507,.753},{.691,.760},{.445,.739},{.874,.220},{.530,.242},{.706,.744},{.901,.381},{.362,.310},{.507,.742},{.445,.746},{.523,.234},{.702,.750},{.329,.683},{.871,.367},{.891,.223},{.113,.607},{.758,.320},{.403,.117},{.125,.441},{.807,.200},{.833,.661},{.812,.391},{.629,.323},{.604,.870},{.676,.427},{.573,.173},{.672,.230},{.530,.651},{.890,.384},{.545,.873},{.756,.257},{.665,.595},{.452,.744},{.529,.230},{.211,.306},{.115,.446},{.354,.597},{.194,.533},{.601,.751},{.690,.752},{.359,.405},{.827,.665},{.809,.384},{.668,.222},{.524,.648},{.763,.263},{.220,.308},{.208,.522},{.351,.417},{.666,.425},{.120,.435},{.216,.532},{.117,.601},{.514,.745},{.840,.666},{.604,.878},{.541,.654},{.637,.323},{.374,.309}}},
oldcreepycave_base={
[2]={{.374,.629},{.372,.623}}},
oldsordscave_base={
[1]={{.434,.570},{.925,.214},{.716,.303},{.658,.706},{.705,.416},{.912,.219},{.497,.616},{.438,.275},{.623,.459},{.436,.562},{.874,.140},{.687,.515},{.463,.199},{.706,.307},{.730,.433},{.646,.384},{.495,.763},{.333,.265},{.663,.836},{.698,.419},{.908,.211},{.758,.168},{.664,.713},{.417,.864},{.605,.505},{.304,.622},{.698,.518},{.721,.429},{.342,.265},{.423,.873},{.307,.632},{.645,.376},{.425,.863},{.664,.843},{.675,.843}}},
ondil_base={
[1]={{.397,.330},{.303,.159},{.402,.728},{.294,.155},{.376,.514},{.403,.253},{.306,.165},{.692,.706},{.210,.577},{.562,.097},{.138,.390},{.304,.298},{.448,.372},{.208,.210},{.369,.518},{.826,.635},{.401,.719},{.624,.361},{.078,.475},{.206,.339},{.519,.277},{.943,.648},{.833,.635},{.139,.677},{.518,.433},{.303,.151},{.405,.329},{.392,.721},{.134,.688},{.517,.443},{.147,.391},{.296,.163},{.138,.405},{.936,.654},{.301,.308},{.525,.263},{.453,.367},{.816,.629},{.614,.360},{.289,.160},{.197,.211},{.625,.368},{.511,.450}}},
onkobrakwamamine_base={
[1]={{.623,.444},{.728,.560},{.664,.708},{.258,.783},{.632,.450},{.311,.687},{.380,.725},{.782,.476},{.634,.589},{.885,.401},{.269,.721},{.386,.720},{.660,.719},{.257,.768},{.620,.460},{.786,.488},{.723,.566},{.274,.733},{.668,.723},{.301,.673},{.620,.451},{.304,.679},{.872,.384}}},
onsisbreathmine_base={
[1]={{.534,.727},{.527,.726},{.127,.651}},
[2]={{.411,.667}}},
orcsfingerruins_base={
[1]={{.406,.514},{.272,.443},{.418,.510},{.523,.587},{.655,.827},{.514,.593},{.665,.820},{.287,.447},{.507,.585},{.775,.762},{.603,.814},{.210,.396},{.352,.838},{.205,.275},{.287,.435},{.672,.816},{.819,.069},{.352,.829},{.272,.454},{.410,.504},{.512,.577},{.346,.822}}},
orsinium_base={
[2]={{.590,.002},{.585,.201},{.449,.146}}},
pariahcatacombs_base={
[1]={{.739,.247},{.840,.759},{.411,.686},{.731,.273},{.711,.751},{.603,.347},{.635,.740},{.564,.482},{.833,.448},{.524,.834},{.607,.156},{.841,.449},{.606,.163},{.716,.758},{.831,.764}}},
portdunwatch_base={
[1]={{.161,.730},{.133,.820},{.835,.408},{.141,.717},{.278,.744},{.539,.269},{.479,.551},{.548,.260},{.311,.544},{.133,.812},{.825,.413},{.503,.336},{.157,.704},{.364,.825},{.182,.441},{.166,.464},{.281,.753}}},
porthunding_base={
[1]={{.112,.464},{.021,.851},{.042,.286},{.858,.630},{.790,.326},{.699,.454},{.766,.814},{.373,.263},{.811,.003},{.714,.125},{.903,.104},{.102,.805},{.327,.071},{.857,.461},{.631,.013},{.771,.871},{.099,.797},{.027,.847},{.788,.315},{.860,.448},{.868,.636},{.767,.806}},
[2]={{.527,.453},{.293,.479},{.646,.268},{.560,.200},{.728,.221},{.743,.598},{.231,.694},{.348,.875},{.148,.982}}},
potholecavern_base={
[1]={{.717,.614},{.598,.451},{.711,.622},{.414,.412},{.406,.416},{.710,.389},{.770,.545},{.494,.223},{.651,.163},{.807,.219},{.365,.588},{.589,.698},{.718,.607},{.747,.426},{.601,.450},{.777,.532},{.715,.394},{.593,.466},{.689,.393},{.504,.209},{.528,.122},{.812,.021},{.580,.479},{.672,.508},{.637,.159},{.523,.128},{.357,.587},{.491,.228},{.641,.154},{.718,.619},{.582,.700},{.740,.432},{.756,.436},{.682,.513},{.595,.482},{.574,.701},{.712,.380},{.587,.470},{.608,.445},{.680,.393}}},
predatorrise_base={
[1]={{.709,.704}}},
pulklower_base={
[1]={{.161,.406},{.446,.541},{.354,.415},{.230,.695},{.506,.554},{.828,.466},{.835,.469},{.510,.701},{.242,.694},{.437,.537},{.183,.618},{.375,.524},{.517,.551},{.573,.571},{.567,.567},{.236,.699},{.509,.547},{.476,.374},{.164,.414},{.432,.543},{.476,.366},{.386,.525},{.385,.581}}},
pulkupper_base={
[1]={{.635,.517},{.618,.465},{.473,.393},{.161,.406},{.480,.399},{.501,.529},{.365,.267},{.493,.423},{.510,.701},{.629,.524},{.375,.270},{.485,.416},{.507,.705},{.618,.472},{.502,.540},{.380,.432},{.472,.403},{.385,.425},{.564,.680},{.559,.686}}},
quickwatercave_base={
[1]={{.492,.529},{.508,.931},{.562,.546},{.550,.552},{.425,.631},{.601,.825},{.329,.438},{.559,.864},{.428,.795},{.485,.585},{.508,.923},{.437,.851},{.525,.827},{.462,.625},{.563,.550},{.570,.766},{.337,.546},{.483,.533},{.482,.479},{.415,.622},{.579,.773},{.422,.791},{.543,.875},{.484,.470},{.445,.620},{.477,.527},{.498,.480},{.549,.871},{.488,.575},{.049,.474},{.409,.619},{.521,.818},{.470,.623}}},
rawlkha_base={
[1]={{.513,.785},{.175,.476},{.461,.130},{.759,.332},{.843,.502},{.277,.464}},
[2]={{.071,.410}}},
razakswheel_base={
[1]={{.763,.776},{.316,.506},{.915,.176},{.787,.623},{.897,.268},{.785,.530},{.899,.211},{.877,.509},{.852,.617},{.532,.534},{.063,.301},{.699,.534},{.489,.479},{.259,.464},{.537,.542},{.523,.466},{.869,.509},{.467,.487},{.856,.176},{.523,.645},{.748,.008},{.617,.660},{.616,.776},{.528,.488},{.643,.736},{.548,.711},{.497,.705},{.766,.198},{.712,.259},{.476,.553},{.755,.769},{.806,.353},{.838,.290},{.692,.527},{.897,.219},{.527,.540},{.739,.803},{.623,.785},{.655,.735},{.918,.168},{.629,.309},{.620,.672},{.552,.722},{.078,.526},{.686,.523},{.730,.797},{.267,.463},{.519,.473},{.613,.669},{.620,.769},{.758,.785}}},
reach_base={
[1]={{.508,.254},{.269,.281},{.320,.162},{.341,.690},{.350,.152},{.358,.226},{.370,.643},{.375,.539},{.385,.271},{.388,.681},{.402,.434},{.404,.388},{.417,.230},{.433,.569},{.454,.272},{.459,.430},{.475,.214},{.481,.309},{.492,.598},{.519,.486},{.535,.382},{.538,.289},{.542,.702},{.555,.739},{.591,.384},{.620,.732},{.629,.504},{.712,.776},{.754,.721},{.788,.637},{.819,.686},{.876,.764}}},
reapersmarch_base={
[1]={{.715,.180},{.359,.103},{.488,.124},{.358,.765},{.416,.666},{.222,.721},{.237,.692},{.437,.745},{.574,.706},{.479,.793},{.419,.442},{.473,.497},{.440,.150},{.311,.674},{.516,.734},{.473,.383},{.437,.684},{.271,.842},{.429,.671},{.432,.096},{.560,.276},{.289,.225},{.244,.161},{.515,.304},{.249,.539},{.466,.655},{.412,.689},{.265,.713},{.213,.781},{.263,.881},{.522,.656},{.579,.672},{.571,.600},{.494,.490},{.641,.266},{.760,.314},{.761,.178},{.238,.250},{.026,.137},{.426,.473},{.659,.230},{.510,.590},{.722,.194},{.239,.514},{.226,.497},{.193,.444},{.506,.548},{.606,.219},{.631,.327},{.555,.306},{.426,.655},{.689,.238},{.343,.142},{.486,.193},{.772,.308},{.560,.326},{.239,.600},{.385,.585},{.554,.613},{.386,.277},{.441,.386},{.252,.831},{.302,.874},{.427,.832},{.463,.700},{.688,.340},{.284,.260},{.324,.007},{.183,.437},{.221,.347},{.411,.763},{.405,.725},{.150,.423},{.343,.300},{.342,.275},{.406,.205},{.372,.334},{.584,.290},{.753,.229},{.262,.274},{.651,.216},{.700,.304},{.328,.533},{.409,.888},{.439,.216},{.255,.286},{.240,.346},{.457,.503},{.597,.499},{.247,.441},{.445,.617},{.524,.618},{.255,.649},{.496,.066},{.259,.792},{.449,.432},{.576,.249},{.597,.594},{.511,.650},{.258,.746},{.322,.620},{.471,.708},{.369,.725},{.600,.287},{.511,.670},{.411,.247},{.676,.212},{.481,.334},{.388,.599},{.470,.401},{.200,.390},{.509,.195},{.674,.195},{.403,.755},{.357,.623},{.168,.423},{.421,.741},{.557,.553},{.574,.265},{.719,.164},{.537,.420},{.767,.266},{.629,.223},{.585,.232},{.375,.424},{.499,.355},{.557,.361},{.350,.501},{.601,.228},{.308,.834},{.563,.250},{.451,.829},{.301,.552},{.701,.199},{.761,.133},{.779,.200},{.399,.618},{.379,.679},{.421,.649},{.524,.498},{.388,.820},{.463,.585},{.423,.545},{.494,.528},{.434,.544},{.193,.781},{.277,.171},{.233,.735},{.268,.169}},
[2]={{.295,.445},{.239,.744},{.385,.583},{.442,.724},{.482,.727},{.243,.491},{.350,.426},{.375,.403},{.441,.389},{.464,.335},{.449,.126},{.409,.423},{.537,.337},{.567,.425},{.583,.462},{.748,.290},{.328,.358},{.236,.346},{.511,.690},{.511,.563},{.363,.523},{.379,.824},{.559,.726},{.571,.694},{.567,.682},{.433,.600},{.515,.731},{.231,.772},{.152,.426},{.301,.143},{.657,.381},{.581,.602},{.276,.570},{.327,.636},{.331,.689},{.707,.189},{.364,.534},{.748,.255},{.709,.201},{.620,.386},{.269,.543},{.683,.330},{.599,.235},{.746,.131},{.348,.315},{.481,.211},{.565,.581},{.687,.351},{.485,.259},{.413,.385},{.309,.535},{.381,.224},{.390,.874},{.396,.080},{.488,.478},{.759,.388},{.560,.094},{.408,.538}}},
redfurtradingpost_base={
[1]={{.230,.763},{.137,.310},{.808,.570},{.750,.807},{.150,.311},{.238,.762},{.138,.664},{.168,.872},{.139,.317},{.132,.657},{.758,.814},{.813,.565},{.761,.806},{.814,.573},{.224,.758},{.799,.566}}},
redrubycave_base={
[1]={{.415,.176},{.803,.324},{.486,.325},{.782,.033},{.858,.280},{.750,.180},{.262,.372},{.362,.283},{.224,.268},{.370,.086},{.491,.114},{.746,.297},{.797,.164},{.847,.186},{.297,.158},{.779,.148},{.409,.162},{.270,.367},{.358,.290},{.831,.186},{.824,.182},{.364,.090},{.794,.321},{.257,.381},{.781,.319},{.760,.296},{.743,.176},{.487,.344},{.782,.170},{.288,.153},{.749,.191},{.798,.313},{.372,.069},{.251,.367},{.851,.192},{.767,.303},{.786,.164},{.402,.169},{.797,.177},{.789,.334},{.378,.073}}},
riften_base={
[1]={{.781,.509},{.778,.501},{.718,.040},{.710,.043}},
[2]={{.124,.008},{.607,.497},{.563,.677}}},
rivenspire_base={
[1]={{.167,.589},{.605,.727},{.047,.606},{.547,.568},{.180,.581},{.207,.619},{.162,.569},{.147,.595},{.153,.564},{.188,.601},{.653,.228},{.819,.314},{.645,.678},{.162,.634},{.599,.489},{.856,.316},{.584,.477},{.657,.641},{.586,.679},{.526,.588},{.566,.687},{.854,.305},{.795,.116},{.750,.150},{.622,.455},{.823,.357},{.250,.505},{.242,.570},{.179,.665},{.738,.385},{.680,.605},{.695,.622},{.460,.621},{.594,.661},{.733,.429},{.207,.673},{.732,.254},{.687,.139},{.557,.668},{.255,.552},{.564,.483},{.381,.301},{.707,.225},{.309,.628},{.282,.539},{.520,.654},{.684,.131},{.544,.518},{.683,.297},{.258,.580},{.618,.677},{.212,.526},{.643,.498},{.375,.401},{.500,.541},{.244,.603},{.502,.512},{.387,.440},{.085,.258},{.203,.696},{.770,.154},{.760,.203},{.306,.387},{.610,.619},{.396,.408},{.393,.357},{.690,.662},{.655,.424},{.701,.215},{.428,.310},{.402,.296},{.747,.309},{.686,.324},{.233,.597},{.753,.239},{.836,.283},{.615,.685},{.526,.668},{.497,.632},{.624,.672},{.317,.567},{.787,.343},{.310,.474},{.701,.122},{.546,.637},{.255,.496},{.732,.225},{.684,.648},{.716,.153},{.761,.333},{.631,.718},{.700,.644},{.689,.642},{.689,.629},{.698,.726},{.752,.272},{.675,.697},{.703,.266},{.500,.673},{.454,.631},{.347,.316},{.658,.369},{.690,.353},{.689,.608},{.728,.206},{.751,.383},{.588,.740},{.207,.682},{.265,.569},{.274,.590},{.565,.627},{.528,.531},{.692,.702},{.535,.639},{.563,.643},{.583,.614},{.625,.579},{.506,.621},{.725,.699},{.723,.721},{.515,.648},{.805,.116},{.840,.329},{.490,.605},{.539,.623},{.635,.628},{.803,.301},{.512,.636},{.599,.632},{.398,.377},{.755,.228},{.788,.118},{.817,.179},{.782,.197},{.799,.146},{.833,.158},{.829,.176},{.845,.199},{.792,.170},{.451,.513},{.440,.551},{.350,.521},{.619,.752},{.362,.555},{.604,.575}},
[2]={{.574,.660},{.341,.678},{.268,.514},{.305,.679},{.394,.686},{.671,.609},{.649,.611},{.636,.592},{.619,.518},{.625,.513},{.586,.495},{.591,.431},{.593,.465},{.573,.481},{.073,.454},{.666,.325},{.678,.466},{.691,.500},{.764,.276},{.724,.221},{.331,.492},{.292,.495},{.278,.547},{.270,.590},{.296,.633},{.785,.327},{.811,.351},{.833,.283},{.602,.456},{.503,.607},{.534,.528},{.551,.591},{.248,.511},{.433,.688},{.687,.636},{.555,.555},{.647,.499},{.638,.645},{.715,.712},{.705,.731},{.148,.590},{.524,.214},{.396,.407},{.231,.612},{.219,.610},{.218,.700},{.607,.418},{.441,.319},{.273,.673},{.415,.695},{.666,.410},{.594,.667},{.259,.503},{.691,.198},{.211,.532},{.476,.657},{.358,.556}}},
rkhardahrk={
[1]={{.229,.592},{.232,.599},{.545,.251},{.512,.643},{.373,.459}}},
rkindaleftint01_base={
[1]={{.957,.468}}},
rkundzelft_base={
[1]={{.172,.063},{.721,.341},{.821,.591},{.164,.629},{.566,.714},{.266,.470},{.708,.351},{.810,.839},{.621,.246},{.365,.388},{.418,.251},{.167,.622},{.429,.256},{.718,.352},{.615,.499},{.357,.383},{.178,.623},{.569,.704},{.814,.584}}},
rootsofsilvenar_base={
[1]={{.603,.374},{.214,.664},{.593,.372},{.716,.413},{.540,.569},{.415,.401},{.541,.409},{.737,.601},{.727,.422},{.716,.344},{.221,.660},{.853,.633},{.695,.435},{.264,.509},{.702,.752},{.759,.436},{.310,.597},{.804,.451},{.656,.444},{.566,.750},{.546,.490},{.709,.384},{.536,.419},{.706,.345},{.214,.655},{.857,.641},{.687,.436},{.271,.493},{.740,.436},{.306,.592},{.801,.444},{.648,.439},{.552,.479},{.707,.373},{.669,.438}}},
rootsoftreehenge_base={
[1]={{.315,.192}}},
rootsunder_base={
[1]={{.469,.264},{.700,.549},{.587,.704},{.479,.423},{.705,.558},{.879,.450},{.359,.365},{.755,.164},{.362,.291},{.683,.042},{.473,.430},{.753,.304},{.460,.270},{.395,.428},{.290,.670},{.523,.730},{.580,.590},{.791,.541},{.459,.316},{.726,.404},{.517,.359},{.773,.215},{.584,.697},{.213,.630},{.747,.611},{.422,.437},{.249,.701},{.809,.363},{.708,.552},{.654,.153},{.815,.412},{.425,.363},{.751,.498},{.850,.380},{.780,.212},{.257,.697},{.530,.729},{.252,.686},{.816,.361},{.825,.421},{.418,.354},{.871,.456},{.732,.005},{.522,.352},{.429,.440},{.536,.733},{.433,.447},{.758,.310},{.284,.675},{.843,.038},{.474,.321},{.783,.538},{.294,.661}}},
rpb_map_int001={
[1]={{.820,.598},{.712,.512},{.707,.44},{.260,.455},{.812,.476},{.187,.405},{.765,.446},{.234,.357},{.513,.448}}},
rpb_map_int002={
[1]={{.645,.771},{.180,.511}}},
rpb_map_int003={
[1]={{.64,.285}}},
rubblebutte_base={
[1]={{.683,.344},{.200,.610},{.211,.674},{.279,.411},{.547,.124},{.361,.122},{.283,.421},{.272,.333},{.664,.885},{.243,.503},{.423,.059},{.219,.671},{.420,.839},{.202,.598},{.347,.130},{.575,.822},{.239,.424},{.669,.465},{.315,.605},{.043,.329},{.286,.414},{.500,.269},{.709,.274},{.343,.677},{.317,.121},{.420,.068},{.271,.322},{.210,.602},{.351,.673},{.688,.355},{.555,.122},{.662,.895},{.243,.433},{.323,.602}}},
rulanyilsfall_base={
[1]={{.377,.327},{.446,.694},{.393,.385},{.418,.647},{.438,.686},{.466,.081},{.374,.319},{.458,.588},{.773,.377},{.829,.587},{.477,.812},{.832,.721},{.546,.341},{.476,.207},{.258,.511},{.416,.639},{.263,.583},{.197,.024},{.330,.268},{.823,.594},{.418,.587},{.241,.239},{.370,.184},{.491,.586},{.537,.495},{.673,.345},{.159,.415},{.551,.635},{.461,.596},{.439,.695},{.517,.373},{.829,.714},{.553,.491},{.678,.351},{.311,.323},{.153,.427},{.408,.641},{.459,.511},{.280,.410},{.551,.623},{.397,.668},{.795,.350},{.366,.327},{.566,.535},{.303,.317},{.833,.593},{.471,.816},{.305,.330},{.295,.414},{.377,.185},{.766,.372},{.545,.493},{.148,.413},{.322,.269}}},
sacredleapgrotto_base={
[2]={{.172,.453}}},
sadrithmora_base={
[1]={{.873,.544},{.074,.974}}},
sandblownmine_base={
[1]={{.357,.589},{.471,.425},{.600,.503},{.286,.477},{.768,.725},{.509,.663},{.694,.862},{.845,.365},{.610,.632},{.918,.690},{.622,.356},{.743,.757},{.600,.710},{.612,.785},{.355,.596},{.538,.482},{.607,.626},{.470,.415},{.603,.521},{.777,.713},{.752,.618},{.188,.277},{.421,.668},{.269,.337},{.607,.507},{.745,.611},{.197,.283},{.606,.716},{.349,.585}}},
sanitysedgesection3={
[1]={{.477,.713},{.516,.860},{.433,.539},{.365,.613}}},
sanguinesdemesne_base={
[1]={{.44,.496},{.191,.593},{.569,.665},{.575,.659},{.381,.606},{.445,.457},{.390,.692},{.202,.420},{.235,.461},{.457,.387},{.249,.665},{.384,.402},{.497,.287},{.294,.441},{.776,.512},{.296,.241},{.568,.651},{.640,.671},{.493,.410},{.126,.478},{.188,.225},{.605,.629},{.067,.529},{.084,.491},{.190,.557},{.805,.589},{.019,.598},{.443,.517},{.821,.700},{.462,.683},{.826,.543},{.862,.561},{.256,.530},{.566,.658},{.600,.616},{.091,.480},{.430,.496},{.817,.547},{.448,.465},{.492,.293},{.438,.458},{.235,.452},{.647,.676},{.439,.525},{.817,.539},{.768,.510},{.177,.223},{.458,.677},{.824,.551},{.857,.568}}},
santaki_base={
[1]={{.369,.182},{.724,.691},{.085,.416},{.203,.515},{.712,.478},{.900,.617},{.238,.375},{.457,.251},{.529,.502},{.203,.507},{.741,.441},{.655,.401},{.432,.233},{.727,.699},{.617,.663},{.265,.268},{.614,.793},{.597,.404},{.092,.424},{.051,.451},{.617,.285},{.820,.626},{.635,.462},{.511,.442},{.639,.473},{.702,.482},{.628,.291},{.520,.005},{.625,.282}}},
ui_map_scalecaller001_base={
[1]={{.608,.482},{.439,.353},{.439,.350},{.605,.484}}},
ui_map_scalecaller002_base={
[1]={{.523,.705},{.291,.531},{.109,.734},{.650,.256},{.300,.521},{.643,.254}}},
ui_map_scalecaller003_base={
[1]={{.305,.382},{.699,.399},{.055,.396},{.486,.643},{.299,.378},{.539,.513},{.515,.337}}},
ui_map_scalecaller004_base={
[1]={{.221,.502}}},
se_orsinium={
[1]={{.518,.734},{.478,.477},{.588,.624},{.546,.579},{.260,.441},{.455,.538},{.681,.599},{.309,.393},{.379,.415}}},
secret_tunnel_base={
[1]={{.542,.195},{.546,.179},{.544,.203},{.545,.187},{.555,.172}}},
selenesweb_base={
[1]={{.473,.332},{.392,.470},{.539,.596},{.755,.332},{.324,.448},{.614,.533},{.315,.259},{.251,.326},{.388,.476},{.456,.391},{.748,.322},{.262,.328},{.318,.442}}},
seleneswebfinalbossarea_base={
[1]={{.334,.134},{.158,.133},{.344,.197},{.313,.154},{.221,.147},{.194,.143},{.274,.122},{.023,.071},{.355,.154}}},
sentinel_base={
[1]={{.777,.490},{.715,.826},{.360,.448},{.042,.455},{.690,.374},{.399,.175},{.383,.635}},
[2]={{.820,.744},{.255,.176}}},
serpenthollowcave_base={
[1]={{.511,.448},{.346,.526},{.258,.535},{.177,.493},{.163,.543},{.301,.512},{.407,.457},{.667,.328},{.554,.297},{.212,.462},{.290,.658},{.404,.273},{.332,.598},{.246,.537},{.165,.489},{.466,.596},{.150,.539},{.218,.458},{.554,.321},{.321,.595},{.294,.672},{.510,.440},{.311,.511},{.171,.474},{.302,.521},{.549,.287},{.561,.331},{.520,.433},{.141,.531},{.416,.451},{.176,.482},{.405,.258},{.266,.522},{.476,.599},{.341,.508},{.329,.583}}},
serpentsnest_base={
[1]={{.407,.331},{.820,.653},{.412,.325},{.290,.257},{.439,.170},{.516,.508},{.812,.652},{.695,.534},{.695,.524},{.434,.169}}},
shadowcleft_base={
[1]={{.685,.597},{.438,.706},{.157,.484},{.645,.671},{.831,.543},{.637,.793},{.548,.797},{.526,.681},{.133,.685},{.305,.330},{.376,.479},{.258,.495},{.755,.775},{.481,.194},{.507,.461},{.266,.470},{.076,.433},{.572,.547},{.796,.657},{.271,.466},{.048,.186},{.547,.789},{.135,.694},{.350,.534},{.266,.498},{.824,.539},{.163,.488},{.748,.778},{.300,.324},{.834,.536},{.473,.019},{.357,.535},{.499,.462},{.129,.690},{.166,.480},{.383,.481},{.159,.476}}},
shadowfen_base={
[1]={{.721,.804},{.301,.789},{.047,.653},{.849,.725},{.564,.323},{.348,.208},{.394,.397},{.256,.741},{.156,.809},{.241,.143},{.863,.752},{.595,.213},{.575,.283},{.550,.373},{.306,.302},{.658,.427},{.806,.389},{.665,.731},{.492,.794},{.268,.837},{.036,.674},{.177,.593},{.440,.587},{.705,.692},{.711,.386},{.533,.395},{.301,.531},{.743,.451},{.803,.478},{.532,.612},{.306,.709},{.201,.675},{.741,.682},{.553,.244},{.392,.454},{.318,.167},{.350,.261},{.380,.780},{.546,.281},{.721,.448},{.182,.627},{.323,.334},{.457,.849},{.845,.529},{.805,.590},{.881,.699},{.243,.320},{.227,.768},{.186,.724},{.548,.743},{.553,.779},{.702,.775},{.341,.557},{.626,.279},{.359,.823},{.345,.408},{.342,.322},{.703,.478},{.396,.361},{.632,.500},{.848,.651},{.838,.578},{.800,.579},{.415,.560},{.315,.591},{.213,.579},{.626,.653},{.243,.830},{.314,.801},{.136,.712},{.361,.493},{.107,.766},{.142,.688},{.645,.762},{.300,.737},{.298,.662},{.414,.751},{.481,.790},{.130,.813},{.242,.714},{.269,.661},{.477,.499},{.467,.495},{.442,.188},{.397,.178},{.261,.799},{.362,.282},{.291,.769},{.280,.751},{.489,.423},{.492,.214},{.276,.681},{.265,.228},{.304,.211},{.520,.322},{.459,.749},{.687,.532},{.318,.788},{.651,.355},{.570,.653},{.486,.538},{.502,.344},{.697,.072},{.723,.660},{.276,.373},{.836,.782},{.621,.330},{.330,.737},{.490,.618},{.364,.148},{.491,.772},{.727,.419},{.841,.468},{.447,.365},{.792,.628},{.322,.370},{.246,.614},{.124,.727},{.229,.172},{.511,.699},{.806,.434},{.796,.779},{.426,.655},{.613,.841},{.625,.818},{.721,.497},{.370,.633},{.632,.675},{.596,.578},{.525,.831},{.671,.045},{.466,.814},{.583,.618},{.256,.347},{.652,.689},{.678,.867},{.783,.673},{.287,.242},{.160,.696},{.294,.615},{.678,.799},{.438,.697},{.526,.662},{.253,.302},{.598,.459},{.841,.684},{.596,.866},{.663,.821},{.373,.368},{.316,.534},{.398,.212},{.626,.551},{.467,.286},{.436,.292},{.633,.628},{.356,.716},{.282,.393},{.231,.232},{.224,.229},{.466,.445},{.452,.434}},
[2]={{.359,.412},{.605,.224},{.034,.279},{.250,.371},{.301,.185},{.685,.376},{.383,.712},{.555,.525},{.515,.582},{.741,.470},{.771,.533},{.800,.448},{.573,.766},{.777,.809},{.478,.704},{.456,.796},{.758,.724},{.655,.720},{.284,.680},{.185,.647},{.349,.785},{.457,.839},{.176,.822},{.012,.764},{.299,.503},{.444,.633},{.247,.583},{.368,.527},{.353,.573},{.294,.540},{.297,.207},{.650,.404},{.279,.231},{.568,.373},{.845,.808},{.812,.576},{.612,.265},{.790,.601},{.164,.779},{.428,.836},{.804,.578},{.240,.791},{.806,.427},{.257,.296},{.527,.239},{.462,.372},{.580,.791},{.283,.837}}},
shaelruins_base={
[1]={{.309,.417},{.301,.407},{.699,.177},{.411,.505},{.813,.768},{.623,.658},{.472,.552},{.129,.626},{.310,.630},{.560,.099},{.519,.261},{.453,.892},{.329,.905},{.131,.706},{.785,.606},{.696,.825},{.415,.264},{.316,.626},{.353,.307},{.796,.763},{.703,.185},{.118,.852},{.408,.511},{.777,.597},{.409,.255},{.069,.828},{.567,.103},{.805,.757},{.402,.507},{.566,.111},{.341,.303},{.342,.907},{.379,.311},{.525,.249},{.686,.836}}},
sharktoothgrotto1_base={
[1]={{.758,.414},{.610,.401},{.630,.364},{.660,.375},{.749,.413},{.055,.587},{.471,.272},{.598,.176},{.593,.658},{.606,.395},{.702,.532},{.600,.169},{.666,.374},{.479,.274}}},
sharktoothgrotto2_base={
[1]={{.724,.176},{.656,.474},{.576,.443},{.222,.470},{.213,.298},{.720,.183},{.641,.102},{.226,.200},{.542,.309},{.293,.554},{.363,.316},{.229,.468},{.210,.291},{.221,.477}}},
shatteredshoals_base={
[1]={{.009,.306},{.001,.349}},
[2]={{.371,.632},{.370,.657}}},
sheogorathstongue_base={
[1]={{.208,.423},{.562,.426},{.664,.552},{.682,.647},{.471,.234},{.684,.586},{.691,.521},{.675,.036},{.529,.385},{.635,.494},{.189,.616},{.554,.675},{.349,.644},{.617,.227},{.464,.562},{.584,.370},{.442,.580},{.618,.504},{.520,.309},{.490,.624},{.478,.234},{.345,.655},{.594,.373},{.614,.511},{.501,.622},{.516,.315},{.652,.551}}},
shimmerene_base={
[1]={{.5025,.7351},{.5030,.7339}}},
shornhelm_base={
[1]={{.531,.198},{.807,.751},{.239,.527},{.765,.830},{.710,.930},{.671,.989},{.643,.229},{.945,.997},{.999,.927},{.892,.794},{.068,.493},{.899,.821},{.938,.973},{.002,.272},{.667,.995},{.635,.230}},
[2]={{.430,.203},{.425,.209},{.352,.501},{.443,.448}}},
shorsstone_base={
[1]={{.962,.937},{.462,.933},{.791,.283},{.893,.568},{.792,.271}},
[2]={{.528,.769},{.899,.758},{.441,.636},{.893,.764},{.262,.317}}},
shrineofblackworm_base={
[1]={{.341,.172},{.628,.863},{.365,.374},{.723,.363},{.447,.682},{.174,.214},{.339,.842},{.724,.352},{.120,.552},{.438,.295},{.324,.164},{.439,.688},{.364,.388},{.816,.791},{.636,.862},{.346,.833},{.124,.542},{.621,.867},{.333,.172}}},
shroudhearth_base={
[1]={{.239,.506},{.793,.290},{.828,.405},{.252,.469},{.773,.290},{.130,.185},{.558,.648},{.787,.282},{.066,.468},{.756,.700},{.676,.261},{.136,.196},{.558,.659},{.626,.566},{.657,.729},{.358,.213},{.463,.381},{.169,.590},{.185,.526},{.856,.718},{.836,.414},{.528,.623},{.094,.503},{.902,.411},{.334,.672},{.679,.253},{.908,.425},{.259,.473},{.651,.736},{.170,.581},{.835,.407},{.230,.503},{.476,.378},{.626,.556},{.859,.708},{.234,.494},{.064,.475},{.757,.688},{.469,.387},{.823,.041},{.914,.416},{.204,.523},{.333,.679}}},
silumm_base={
[1]={{.669,.247},{.150,.355},{.298,.730},{.583,.735},{.297,.802},{.150,.345},{.818,.470},{.654,.568},{.509,.508},{.349,.896},{.814,.383},{.288,.728},{.736,.898},{.433,.211},{.887,.738},{.602,.273},{.673,.240},{.859,.489},{.707,.302},{.216,.349},{.857,.497},{.576,.785},{.456,.444},{.854,.463},{.644,.566},{.717,.302},{.292,.737},{.213,.358},{.852,.505}}},
skyreachcatacombs1_base={
[1]={{.686,.521},{.444,.827},{.592,.319},{.677,.519},{.399,.610},{.446,.284}}},
skyreachcatacombs2_base={
[1]={{.314,.772}}},
skyreachcatacombs3_base={
[1]={{.677,.765}}},
skyreachcatacombs4_base={
[1]={{.649,.603}}},
skyreachhold1_base={
[1]={{.585,.883},{.587,.887}}},
skyreachhold2_base={
[1]={{.405,.145},{.797,.584},{.790,.583}}},
skyreachhold3_base={
[1]={{.645,.845},{.627,.592},{.909,.499},{.653,.845}}},
skyreachhold4_base={
[1]={{.263,.760},{.556,.147},{.409,.586},{.266,.753},{.330,.218},{.390,.279}}},
skywatch_base={
[1]={{.657,.725},{.379,.502},{.394,.674},{.378,.127},{.316,.180},{.328,.324},{.535,.386},{.664,.727}},
[2]={{.785,.460},{.658,.737},{.378,.704}}},
snaplegcave_base={
[1]={{.220,.262},{.400,.336},{.592,.499},{.299,.600},{.300,.591},{.388,.687},{.317,.549},{.718,.564},{.530,.447},{.860,.711},{.656,.415},{.342,.570},{.798,.753},{.568,.478},{.523,.446},{.354,.571},{.509,.338},{.445,.314},{.508,.353},{.701,.399},{.543,.344},{.571,.463},{.401,.348},{.215,.256},{.206,.381},{.585,.494},{.377,.696},{.590,.507},{.323,.542},{.786,.747},{.603,.381},{.303,.607},{.639,.416},{.599,.496},{.346,.583},{.782,.768},{.518,.044},{.859,.705},{.768,.751},{.606,.370},{.547,.351},{.541,.446},{.791,.757},{.347,.576}}},
softloamcavern_base={
[1]={{.404,.415},{.532,.190},{.451,.282},{.349,.137},{.812,.714},{.769,.817},{.419,.483},{.596,.361},{.304,.335},{.704,.817},{.466,.687},{.315,.334},{.384,.627},{.580,.690},{.477,.682},{.544,.257},{.705,.704},{.803,.705},{.649,.552},{.294,.247},{.466,.570},{.424,.492},{.675,.762},{.380,.566},{.441,.280},{.525,.183},{.678,.774},{.553,.258},{.520,.193},{.684,.767},{.697,.704},{.386,.637},{.804,.714},{.656,.552}}},
solitudecity_base={
[1]={{.537,.37}}},
southernelsweyr_base={
[1]={{.648,.639},{.241,.469},{.254,.413},{.312,.414},{.296,.521},{.539,.637},{.233,.309},{.216,.38},{.289,.466},{.367,.467},{.421,.453},{.372,.535},{.403,.586}},
[2]={{.298,.462}}},
spindleclutch_base={
[1]={{.853,.459},{.401,.420},{.653,.323},{.286,.350},{.410,.834},{.505,.635},{.441,.612},{.424,.703},{.348,.647},{.772,.259},{.812,.506},{.635,.439},{.579,.266},{.347,.812},{.409,.866},{.341,.650},{.582,.164},{.404,.591},{.641,.434},{.277,.329},{.366,.867},{.627,.466},{.269,.331},{.067,.500},{.342,.688},{.641,.615},{.681,.547},{.369,.874},{.643,.606},{.634,.459},{.649,.316},{.466,.615},{.807,.509},{.288,.340},{.836,.406},{.502,.647},{.403,.582},{.293,.346},{.688,.553},{.422,.696},{.338,.681},{.624,.459},{.374,.860},{.408,.418},{.689,.544},{.780,.251},{.404,.871}}},
stitches_base={
[1]={{.406,.769},{.414,.360}}},
stonefalls_base={
[1]={{.461,.737},{.274,.269},{.769,.032},{.778,.384},{.774,.361},{.934,.470},{.764,.547},{.430,.749},{.791,.537},{.623,.678},{.536,.645},{.414,.439},{.308,.682},{.436,.444},{.741,.401},{.469,.601},{.733,.547},{.294,.423},{.664,.566},{.626,.694},{.305,.671},{.342,.408},{.214,.282},{.291,.395},{.364,.419},{.257,.387},{.867,.425},{.835,.414},{.674,.511},{.125,.443},{.498,.583},{.199,.223},{.152,.490},{.191,.595},{.401,.553},{.331,.566},{.200,.281},{.271,.673},{.381,.743},{.166,.226},{.186,.579},{.797,.620},{.173,.600},{.544,.704},{.772,.351},{.709,.538},{.123,.452},{.855,.433},{.609,.618},{.408,.479},{.785,.586},{.684,.382},{.414,.727},{.228,.666},{.389,.442},{.376,.406},{.808,.608},{.184,.194},{.132,.560},{.220,.388},{.800,.448},{.313,.595},{.367,.573},{.121,.600},{.148,.174},{.216,.376},{.251,.372},{.347,.337},{.519,.625},{.178,.272},{.708,.623},{.753,.444},{.656,.375},{.760,.486},{.342,.570},{.431,.485},{.128,.597},{.142,.592},{.198,.592},{.484,.722},{.379,.375},{.475,.729},{.362,.409},{.442,.469},{.157,.206},{.473,.650},{.626,.581},{.461,.686},{.297,.675},{.114,.507},{.108,.501},{.347,.376},{.164,.369},{.177,.334},{.404,.517},{.500,.532},{.718,.519},{.360,.361},{.209,.359},{.818,.406},{.394,.425},{.577,.571},{.498,.614},{.147,.457},{.103,.475},{.316,.329},{.597,.467},{.297,.639},{.340,.655},{.342,.579},{.643,.549},{.293,.622},{.301,.660},{.301,.633},{.524,.682},{.466,.749},{.567,.668},{.349,.570},{.358,.615},{.338,.718},{.088,.455},{.458,.721},{.435,.552},{.473,.638},{.930,.412},{.735,.524},{.652,.653},{.839,.482},{.796,.483},{.828,.485},{.640,.593},{.638,.380},{.606,.408},{.804,.533},{.745,.626},{.604,.614},{.193,.635},{.526,.533},{.503,.505},{.374,.744},{.207,.657},{.242,.651},{.689,.366},{.939,.357}},
[2]={{.502,.541},{.445,.471},{.399,.424},{.329,.346},{.151,.178},{.181,.350},{.285,.582},{.291,.667},{.336,.661},{.517,.603},{.583,.585},{.247,.377},{.553,.357},{.784,.587},{.300,.455},{.135,.588},{.296,.427},{.627,.698},{.662,.675},{.654,.693},{.599,.531},{.700,.364},{.691,.376},{.630,.392},{.722,.352},{.496,.690},{.152,.476},{.485,.690},{.478,.717},{.159,.162},{.177,.581},{.929,.418},{.203,.364},{.778,.553},{.255,.543},{.721,.575},{.249,.233},{.830,.484},{.751,.648},{.819,.411},{.149,.592},{.803,.439},{.350,.507},{.170,.476},{.317,.493},{.824,.476},{.221,.439},{.364,.393},{.247,.456},{.559,.694},{.634,.404},{.502,.437},{.200,.634},{.191,.645}}},
stonegarden02_base={
[1]={{.45,.185},{.316,.225},{.439,.805},{.662,.844}}},
stonegarden03_base={
[1]={{.605,.704},{.475,.751},{.472,.844},{.641,.349},{.551,.192},{.696,.504},{.527,.348},{.278,.171},{.395,.192}}},
stonetoothfortress_base={
[1]={{.488,.216},{.343,.252},{.545,.074},{.822,.922},{.044,.451},{.112,.826},{.619,.002},{.619,.070},{.679,.714},{.028,.753},{.076,.403},{.089,.561}},
[2]={{.824,.669},{.419,.255}}},
stormcragcrypt_base={
[1]={{.676,.582},{.684,.564},{.412,.392},{.383,.086},{.797,.411},{.709,.206},{.788,.404},{.832,.152},{.562,.135},{.454,.673},{.711,.075},{.380,.097},{.295,.317},{.639,.469},{.638,.455},{.674,.574},{.195,.401},{.402,.389},{.568,.132},{.548,.381},{.459,.667},{.409,.302},{.763,.483},{.684,.173},{.553,.254},{.295,.307},{.481,.238},{.056,.171},{.567,.170},{.707,.081},{.840,.142},{.751,.474},{.551,.262}}},
stormhaven_base={
[1]={{.771,.540},{.134,.570},{.185,.576},{.384,.660},{.788,.439},{.158,.540},{.163,.623},{.077,.303},{.180,.484},{.027,.414},{.254,.307},{.484,.349},{.136,.561},{.313,.622},{.298,.577},{.747,.430},{.434,.486},{.457,.541},{.711,.492},{.243,.481},{.442,.368},{.652,.362},{.740,.418},{.188,.329},{.270,.364},{.262,.446},{.415,.548},{.434,.533},{.350,.308},{.441,.613},{.672,.500},{.692,.583},{.755,.383},{.822,.473},{.264,.513},{.656,.529},{.224,.285},{.261,.421},{.471,.479},{.865,.503},{.884,.497},{.750,.498},{.277,.299},{.602,.480},{.640,.501},{.249,.368},{.263,.651},{.679,.564},{.832,.540},{.444,.573},{.468,.427},{.615,.402},{.649,.511},{.692,.601},{.146,.532},{.244,.400},{.545,.407},{.546,.463},{.652,.546},{.666,.367},{.686,.402},{.512,.654},{.719,.403},{.726,.380},{.619,.498},{.848,.507},{.141,.522},{.643,.532},{.473,.385},{.380,.388},{.662,.578},{.566,.427},{.876,.468},{.775,.508},{.669,.469},{.282,.650},{.611,.441},{.125,.350},{.670,.416},{.439,.629},{.571,.466},{.194,.213},{.303,.331},{.273,.432},{.025,.502},{.251,.488},{.213,.317},{.675,.585},{.744,.509},{.802,.524},{.221,.453},{.322,.469},{.391,.640},{.343,.344},{.349,.361},{.310,.505},{.704,.590},{.249,.348},{.424,.600},{.084,.356},{.125,.322},{.363,.432},{.636,.529},{.414,.484},{.451,.465},{.585,.450},{.703,.336},{.314,.498},{.777,.551},{.492,.434},{.675,.422},{.303,.498},{.549,.360},{.869,.427},{.643,.345},{.828,.401},{.339,.371},{.479,.476},{.477,.647},{.541,.447},{.258,.523},{.185,.311},{.472,.438},{.808,.408},{.535,.421},{.701,.544},{.309,.586},{.138,.578},{.838,.461},{.276,.531},{.292,.497},{.455,.521},{.422,.520},{.404,.593},{.473,.422},{.652,.393},{.507,.595},{.547,.620},{.162,.420}},
[2]={{.391,.064},{.235,.327},{.049,.641},{.279,.555},{.685,.464},{.476,.443},{.776,.502},{.805,.475},{.837,.432},{.094,.307},{.214,.197},{.330,.339},{.136,.581},{.308,.432},{.308,.325},{.552,.377},{.559,.497},{.634,.369},{.672,.429},{.274,.537},{.275,.474},{.755,.390},{.416,.413},{.462,.489},{.476,.646},{.682,.599},{.466,.525},{.124,.357},{.653,.347},{.395,.379},{.489,.476},{.532,.459},{.640,.389},{.659,.538},{.843,.411},{.863,.437},{.772,.446},{.318,.463},{.181,.620},{.455,.434},{.237,.275},{.375,.651},{.852,.501},{.486,.511},{.168,.517},{.447,.420},{.851,.397},{.340,.606},{.085,.353},{.617,.648},{.227,.449},{.830,.398},{.345,.373},{.578,.651},{.604,.365}}},
stormhold_base={
[1]={{.577,.582},{.395,.619},{.928,.812},{.059,.584},{.585,.577},{.587,.584}},
[2]={{.340,.250},{.392,.456},{.322,.702},{.525,.544},{.699,.073},{.328,.707}}},
stormholdguildhall_map={
[1]={{.221,.527}}},
strosmkai_base={
[1]={{.560,.773},{.367,.295},{.543,.652},{.610,.785},{.602,.319},{.337,.288},{.777,.346},{.439,.024},{.496,.403},{.891,.235},{.769,.550},{.414,.338},{.809,.472},{.771,.574},{.454,.568},{.382,.860},{.513,.875},{.596,.785},{.347,.674},{.278,.538},{.768,.166},{.461,.633},{.438,.919},{.789,.211},{.515,.767},{.912,.195},{.230,.439},{.276,.652},{.174,.563},{.145,.649},{.278,.364},{.830,.255},{.782,.085},{.713,.217},{.312,.587},{.674,.086},{.798,.160},{.389,.781},{.336,.441},{.743,.260},{.869,.248},{.450,.171},{.309,.375},{.587,.241},{.460,.106},{.466,.330},{.582,.644}},
[2]={{.358,.495},{.322,.394},{.421,.401},{.689,.168},{.349,.735},{.444,.913},{.551,.824},{.602,.827},{.599,.759},{.669,.802},{.510,.621},{.082,.613},{.547,.498},{.753,.301}}},
sum_karnwasten_base={
[1]={{.5217,.5104}}},
sunhold_base={
[1]={{.413,.759},{.662,.472}}},
sunspireoverworld_base={
[1]={{.627,.666},{.603,.709},{.569,.719},{.469,.758},{.475,.682},{.453,.715},{.396,.698}}},
summerset_base={
[1]={{.256,.489},{.558,.345},{.664,.572},{.702,.641},{.5940,.3580},{.6963,.7736},{.6714,.7940},{.2313,.6253},{.1910,.6366},{.2451,.5789},{.2481,.6164},{.6421,.3628},{.3659,.5265},{.5577,.2544},{.4846,.1889},{.4962,.1723},{.2240,.4214},{.2679,.4283},{.4837,.7502},{.7461,.6808},{.6342,.6185},{.6648,.6875},{.2874,.5632},{.3622,.5539},{.3056,.3127},{.1712,.3165},{.5971,.3145},{.6002,.5555},{.3356,.5120},{.4208,.4555},{.5233,.2650},{.5092,.2861},{.5449,.6842},{.5873,.6518},{.5343,.3815},{.2562,.2578},{.2555,.4530},{.7362,.6723},{.5074,.3134},{.2789,.5188},{.5353,.2191},{.6024,.2465},{.5757,.6817},{.6847,.7819},{.7281,.7313},{.3840,.4631},{.6031,.6198},{.4939,.2082},{.3511,.5131},{.5265,.2286},{.2281,.6065},{.5688,.6475},{.5616,.6828},{.2138,.4088},{.2886,.2222},{.2992,.1925},{.3370,.5066},{.3912,.5148},{.2329,.5723},{.2036,.3158},{.7286,.7313},{.7156,.7662},{.5186,.2450},{.3537,.5391},{.6126,.5020},{.5572,.4262},{.5643,.2262},{.6581,.2895},{.5357,.2194},{.2435,.3971},{.5673,.2888},{.3746,.3985},{.3395,.4891},{.1812,.4126},{.5343,.3811},{.2085,.2707},{.6671,.5306},{.6841,.7821},{.2573,.5582},{.2709,.5143},{.2684,.5320},{.5610,.6549},{.4978,.6620},{.6199,.2744}},
[2]={{.496,.693},{.520,.659},{.271,.550},{.291,.496},{.300,.351},{.671,.795},{.349,.472},{.447,.454},{.278,.379},{.364,.372},{.514,.762},{.270,.257}}},
tdc_map_inside_001={
[1]={{.731,.142},{.481,.644},{.695,.123},{.540,.204},{.873,.170},{.639,.160},{.830,.134},{.245,.854},{.343,.817},{.349,.850},{.372,.798},{.391,.779},{.395,.821},{.400,.768},{.407,.568},{.428,.618},{.463,.757},{.479,.305},{.491,.480},{.553,.140},{.557,.188},{.564,.287},{.606,.253},{.763,.140},{.801,.131},{.804,.176}}},
tdc_map_secrethall_003={
[1]={{.430,.194}}},
teethofsithis02a_base={
[1]={{.689,.367},{.804,.594},{.342,.571},{.174,.401},{.529,.223},{.302,.601},{.628,.229}}},
teethofsithis02b_base={
[1]={{.275,.604}}},
tempestisland_base={
[1]={{.628,.466},{.369,.662},{.729,.462},{.840,.323},{.516,.318},{.453,.815},{.442,.355},{.401,.394},{.772,.339},{.378,.651},{.416,.432},{.467,.726},{.468,.359},{.749,.283},{.421,.813},{.357,.738},{.446,.743},{.368,.582}}},
tempestislandncave_base={
[1]={{.843,.628},{.772,.594},{.731,.663},{.779,.592}}},
tempestislandsecave_base={
[1]={{.195,.435},{.204,.431},{.233,.636},{.744,.298},{.446,.525},{.449,.642},{.738,.291},{.459,.640},{.224,.625}}},
tempestislandswcave_base={
[1]={{.585,.168},{.542,.465},{.571,.298},{.558,.293},{.563,.300},{.534,.465}}},
thaliasretreat_base={
[1]={{.466,.802},{.452,.597},{.464,.793},{.218,.232},{.547,.185},{.567,.724},{.455,.584}}},
the_guardians_skull_base={
[1]={{.342,.571}}},
the_portal_chamber_map_base={
[1]={{.626,.516},{.062,.525}}},
thebanishedcells_base={
[1]={{.408,.692},{.674,.635},{.068,.458},{.678,.466},{.270,.154},{.678,.642},{.815,.716},{.489,.095},{.272,.105},{.479,.169},{.734,.662},{.571,.444},{.477,.327},{.346,.361},{.432,.192},{.442,.658},{.434,.551},{.615,.810},{.342,.131},{.234,.309},{.280,.515},{.299,.195},{.427,.147},{.482,.577},{.823,.709},{.691,.515},{.417,.454},{.239,.243},{.355,.367},{.226,.306},{.389,.450},{.672,.461},{.438,.295},{.232,.241},{.484,.567},{.396,.454},{.269,.117},{.338,.139},{.473,.316},{.243,.249},{.227,.314},{.276,.113},{.671,.641},{.482,.097},{.292,.199},{.235,.300},{.385,.457},{.731,.656}}},
thebastardstomb_base={
[1]={{.599,.641},{.442,.379},{.451,.012},{.756,.732},{.775,.843},{.513,.819},{.396,.277},{.399,.793},{.479,.615},{.582,.810},{.328,.177},{.452,.123},{.401,.410},{.429,.221},{.440,.373},{.656,.611},{.643,.409},{.601,.474},{.038,.564},{.549,.207},{.519,.106},{.538,.376},{.791,.849},{.783,.845},{.326,.170},{.409,.405},{.427,.211},{.554,.215},{.538,.384},{.483,.626},{.590,.810}}},
thechillhollow_base={
[1]={{.235,.723},{.585,.582},{.616,.649},{.737,.396},{.685,.622},{.624,.647},{.781,.476},{.731,.753},{.616,.734},{.378,.748},{.369,.319},{.521,.428},{.502,.159},{.282,.396},{.582,.593},{.347,.388},{.409,.768},{.898,.699},{.596,.806},{.840,.779},{.726,.401},{.694,.618},{.562,.532},{.224,.716},{.375,.322},{.278,.391},{.575,.589},{.290,.385},{.721,.742},{.509,.152},{.355,.388},{.605,.740},{.906,.712},{.508,.163},{.905,.698}}},
thefrigidgrotto_base={
[1]={{.706,.325},{.314,.382},{.639,.422},{.773,.235},{.572,.414},{.361,.123},{.808,.620},{.589,.775},{.351,.119},{.774,.844},{.660,.588},{.563,.414},{.801,.616},{.539,.285},{.574,.777},{.470,.761},{.623,.089},{.702,.505},{.383,.250},{.551,.192},{.766,.223},{.870,.519},{.710,.610},{.355,.130},{.759,.170},{.640,.430},{.561,.873},{.703,.332},{.580,.781},{.763,.231},{.868,.511},{.546,.879},{.555,.180},{.349,.013},{.541,.277},{.755,.177},{.780,.840}}},
thelionsden_base={
[1]={{.832,.186},{.762,.515},{.346,.648},{.701,.566},{.248,.342},{.708,.469},{.147,.185},{.740,.473},{.643,.222},{.688,.505},{.102,.866},{.121,.282},{.624,.435},{.714,.540},{.149,.244},{.655,.262},{.137,.901},{.263,.272},{.381,.121},{.781,.533},{.656,.304},{.135,.864},{.322,.219},{.692,.259},{.698,.573},{.752,.426},{.723,.514},{.722,.765},{.703,.476},{.708,.046}}},
themangroves_base={
[1]={{.823,.486},{.168,.076}}},
therift_base={
[1]={{.708,.424},{.738,.398},{.580,.609},{.494,.579},{.717,.602},{.664,.612},{.420,.430},{.403,.362},{.251,.271},{.801,.644},{.559,.323},{.546,.359},{.155,.263},{.109,.401},{.507,.431},{.286,.446},{.619,.399},{.123,.243},{.128,.346},{.148,.445},{.339,.476},{.781,.395},{.833,.513},{.798,.570},{.540,.337},{.364,.372},{.379,.355},{.316,.228},{.086,.320},{.151,.477},{.400,.405},{.375,.561},{.349,.439},{.299,.356},{.345,.328},{.582,.282},{.648,.405},{.128,.378},{.481,.470},{.770,.676},{.736,.637},{.672,.377},{.471,.406},{.619,.590},{.738,.681},{.372,.273},{.373,.281},{.263,.315},{.162,.341},{.463,.395},{.743,.691},{.834,.536},{.828,.595},{.809,.632},{.595,.589},{.461,.503},{.608,.387},{.421,.455},{.619,.302},{.279,.340},{.770,.327},{.680,.377},{.012,.276},{.459,.577},{.335,.261},{.698,.567},{.178,.260},{.512,.549},{.048,.536},{.835,.629},{.221,.286},{.618,.521},{.771,.501},{.482,.552},{.231,.243},{.334,.317},{.156,.419},{.537,.536},{.815,.552},{.270,.279},{.785,.407},{.568,.621},{.741,.359},{.112,.337},{.153,.379},{.426,.569},{.166,.359},{.547,.405},{.296,.282},{.191,.372},{.136,.258},{.357,.420},{.467,.355},{.467,.435},{.436,.390},{.439,.398},{.516,.405},{.556,.499},{.343,.358},{.746,.602},{.097,.419},{.216,.246},{.741,.617},{.169,.417},{.200,.424},{.767,.648},{.671,.359},{.183,.451},{.739,.378},{.741,.328},{.691,.587},{.723,.646},{.764,.538},{.751,.665},{.660,.253},{.826,.589},{.477,.491},{.457,.329},{.367,.554},{.399,.549},{.394,.562},{.553,.517},{.789,.685},{.830,.577},{.678,.634},{.805,.464},{.691,.619},{.256,.297},{.114,.465},{.098,.364},{.540,.618},{.712,.635},{.528,.399},{.009,.437},{.542,.530},{.641,.620},{.496,.386},{.716,.572},{.750,.636},{.333,.444},{.838,.523},{.229,.301},{.696,.577},{.555,.397},{.118,.507},{.731,.308},{.221,.340},{.231,.446},{.746,.660},{.103,.530},{.138,.521},{.162,.552}},
[2]={{.862,.630},{.595,.544},{.671,.571},{.858,.579},{.558,.613},{.510,.602},{.619,.572},{.474,.557},{.458,.538},{.518,.500},{.364,.474},{.230,.247},{.195,.281},{.835,.635},{.108,.351},{.337,.266},{.431,.546},{.709,.371},{.306,.433},{.403,.435},{.797,.584},{.652,.615},{.522,.327},{.135,.295},{.092,.296},{.105,.318},{.118,.389},{.105,.437},{.181,.479},{.049,.410},{.642,.575},{.812,.498},{.627,.610},{.773,.396},{.706,.665},{.341,.293},{.452,.343},{.593,.301},{.623,.420},{.366,.383},{.646,.368},{.560,.378},{.803,.685},{.458,.289},{.600,.264},{.485,.270},{.561,.303},{.540,.297},{.582,.395},{.417,.408},{.413,.356},{.499,.471},{.082,.273},{.642,.272},{.907,.624},{.685,.515},{.732,.335}}},
theunderroot_base={
[1]={{.496,.400},{.375,.223},{.633,.209},{.384,.234},{.483,.401},{.287,.284},{.576,.118},{.481,.448},{.349,.269},{.488,.396},{.513,.498},{.600,.315},{.408,.589},{.358,.270},{.376,.235},{.643,.213},{.515,.509},{.607,.031},{.631,.218},{.407,.598}}},
thevilemansefirstfloor_base={
[1]={{.524,.340},{.429,.688},{.335,.428},{.525,.510},{.492,.917},{.576,.456},{.531,.505},{.473,.381},{.447,.376},{.582,.462},{.561,.166},{.368,.287},{.498,.912},{.546,.041},{.619,.535},{.520,.560},{.342,.423},{.359,.455},{.552,.225},{.516,.338},{.424,.696},{.671,.295},{.434,.692},{.417,.843},{.678,.296},{.499,.919}}},
thevilemansesecondfloor_base={
[1]={{.731,.386},{.051,.744},{.442,.861},{.296,.551},{.840,.274},{.689,.456},{.329,.593},{.806,.375},{.733,.389},{.352,.365},{.657,.377},{.525,.903},{.294,.558},{.299,.301},{.810,.388},{.220,.573},{.436,.868},{.527,.894}}},
thibautscairn_base={
[1]={{.464,.802},{.401,.585},{.906,.605},{.820,.826},{.083,.575},{.265,.493},{.290,.701},{.585,.839},{.399,.849},{.722,.515},{.460,.794},{.548,.706},{.789,.403},{.854,.512},{.762,.663},{.826,.583},{.897,.598},{.890,.769},{.810,.823},{.407,.576},{.595,.835},{.409,.831},{.045,.836},{.265,.486},{.413,.708},{.749,.762},{.728,.520},{.789,.715},{.205,.554},{.297,.714},{.779,.671},{.415,.836},{.407,.700},{.754,.745},{.794,.721},{.455,.842},{.882,.767},{.442,.853},{.450,.790},{.255,.495},{.850,.494}}},
thukozods_base={
[1]={{.831,.427},{.275,.815},{.190,.358},{.331,.711},{.786,.883},{.885,.819},{.699,.557},{.194,.366},{.647,.445},{.323,.707},{.380,.662},{.283,.811},{.530,.768},{.516,.388},{.838,.427},{.355,.639},{.387,.667},{.414,.463},{.601,.306},{.162,.523},{.135,.495},{.187,.366},{.780,.877},{.778,.665},{.838,.417},{.290,.868},{.361,.327},{.300,.603},{.764,.510},{.701,.566},{.887,.826},{.163,.515}}},
tlv_aldisra_base={
[1]={{.726,.894},{.382,.870},{.188,.382},{.736,.879},{.431,.331}}},
toadstoolhollow_base={
[1]={{.215,.533}}},
toadstoolhollowlower_base={
[1]={{.589,.347},{.418,.623},{.539,.286},{.308,.342},{.311,.761},{.318,.336},{.241,.626},{.596,.335},{.718,.209},{.468,.309},{.459,.470},{.630,.244},{.295,.519},{.328,.568},{.122,.545},{.315,.701},{.083,.524},{.315,.754},{.711,.215},{.471,.313},{.632,.235},{.290,.511},{.242,.641},{.245,.633},{.321,.711},{.586,.334},{.601,.343},{.306,.335},{.584,.341},{.116,.533}}},
tomboftheapostates_base={
[1]={{.678,.425},{.755,.689},{.647,.907},{.483,.115},{.743,.803},{.288,.857},{.617,.644},{.669,.219},{.330,.836},{.635,.905},{.495,.219},{.687,.414},{.615,.346},{.684,.481},{.483,.128},{.292,.844},{.437,.573},{.421,.805},{.572,.267},{.503,.346},{.744,.692},{.740,.812},{.686,.427},{.680,.495},{.474,.127},{.733,.811},{.561,.269},{.293,.852},{.504,.217},{.634,.914},{.435,.580}}},
toothmaulgully_base={
[1]={{.369,.855},{.420,.586},{.434,.855},{.759,.260},{.247,.393},{.387,.210},{.712,.448},{.311,.262},{.775,.471},{.226,.443},{.416,.650},{.350,.527},{.295,.882},{.337,.844},{.479,.266},{.292,.903},{.486,.698},{.729,.505},{.787,.498},{.609,.692},{.474,.415},{.526,.575},{.444,.262},{.712,.459},{.479,.667},{.417,.315},{.595,.490},{.434,.220},{.422,.513},{.303,.376},{.222,.439},{.421,.645},{.608,.700},{.250,.232},{.730,.500},{.528,.566},{.536,.569},{.436,.262},{.412,.594},{.425,.320},{.596,.484},{.480,.660},{.424,.226}}},
torhamekhard_01_base={
[1]={{.491,.471},{.523,.294}}},
torhamekhard_02_base={
[1]={{.584,.231},{.687,.426}}},
torinaan1_base={
[1]={{.254,.261}}},
traitorsvault01_base={
[1]={{.245,.387}}},
traitorsvault02_base={
[1]={{.785,.356}}},
traitorsvault03_base={
[1]={{.842,.476}}},
tribulationcrypt_base={
[1]={{.585,.309},{.536,.868},{.539,.088},{.688,.176},{.232,.195},{.550,.499},{.246,.192},{.598,.891},{.309,.282},{.324,.194},{.592,.324},{.689,.190},{.552,.869},{.565,.401},{.753,.279},{.531,.880},{.568,.420},{.740,.276},{.745,.281},{.315,.190}}},
triplecirclemine_base={
[1]={{.650,.569},{.583,.355},{.720,.384},{.642,.497},{.713,.382},{.659,.576},{.433,.332},{.785,.332},{.722,.392},{.665,.294},{.653,.490},{.452,.606},{.767,.236},{.787,.473},{.574,.352},{.066,.287},{.650,.498},{.451,.615},{.800,.473},{.661,.568},{.791,.336},{.451,.603},{.669,.286},{.726,.382}}},
trl_so_map02_base={
[1]={{.385,.527},{.544,.508},{.499,.275},{.270,.537},{.293,.506},{.453,.533}}},
trl_so_map03_base={
[1]={{.467,.419},{.255,.114},{.268,.847},{.482,.428},{.291,.111},{.525,.632},{.620,.417},{.260,.888},{.595,.454},{.310,.932},{.208,.729},{.303,.585},{.373,.639},{.506,.382},{.340,.520},{.226,.587},{.290,.676},{.417,.466},{.528,.651},{.149,.431}}},
trollstoothpick_base={
[1]={{.423,.388},{.581,.431},{.261,.327},{.477,.251},{.579,.423},{.372,.377},{.276,.191},{.483,.866},{.779,.387},{.275,.205},{.344,.664},{.657,.734},{.486,.395},{.338,.654},{.361,.370},{.571,.370},{.285,.506},{.671,.735},{.601,.258},{.364,.381},{.384,.523},{.267,.321},{.465,.211},{.232,.502},{.580,.366},{.327,.553},{.279,.501},{.529,.338},{.405,.256},{.590,.259},{.431,.395},{.585,.417},{.533,.346},{.401,.245},{.595,.265}}},
u28_blackreach_base={
[1]={{.309,.61},{.282,.293},{.461,.469},{.370,.390},{.249,.410},{.899,.697}},
[2]={{.253,.691}}},
u30_leyawiincity_base={
[1]={{.877,.709},{.518,.73}}},
u30_oblivion_portal_base={
[1]={{.855,.25},{.838,.317},{.853,.301},{.868,.286},{.200,.156}}},
u30_oblivion_portal_boss_base={
[1]={{.427,.405},{.812,.475},{.313,.629}}},
u32deadlandszone_base={
[1]={{.275,.832},{.419,.547},{.683,.452},{.486,.581},{.616,.522},{.565,.544},{.599,.496},{.597,.419},{.600,.351},{.883,.256},{.791,.248},{.772,.298},{.677,.290},{.648,.241},{.556,.332},{.535,.368},{.481,.395},{.377,.565},{.366,.498},{.503,.679},{.573,.661},{.598,.461},{.715,.423},{.825,.402},{.725,.519},{.433,.482},{.472,.690},{.356,.728},{.307,.736},{.245,.695},{.339,.833},{.169,.646},{.118,.579},{.155,.609},{.401,.688},{.321,.835},{.372,.585}},
[2]={{.187,.564},{.217,.582},{.542,.582},{.372,.552},{.852,.394}}},
u32_dreaded_refuge_ext_base={
[1]={{.485,.169}}},
u32_dreaded_refuge_int_base={
[1]={{.264,.630},{.554,.331},{.518,.681}}},
u32_folly_delve_base={
[1]={{.652,.338},{.739,.518},{.479,.385}}},
u36_galenisland_base={
[1]={{.283,.188},{.186,.188},{.314,.279},{.320,.303},{.257,.407},{.373,.53},{.417,.454},{.545,.231},{.54,.173},{.607,.224},{.647,.281},{.477,.488},{.398,.303},{.346,.231},{.348,.161},{.402,.151},{.488,.320},{.530,.315},{.525,.251},{.458,.234}},
[2]={{.346,.177}}},
u34_coralcliffsint_base={
[1]={{.780,.434}}},
u34_firepotcave_base={
[1]={{.809,.444}}},
u34_gonfalonbaycity_base={
[1]={{.156,.836},{.938,.612},{.14,.369},{.394,.270}}},
u34_systreszone_base={
[1]={{.391,.751},{.225,.567},{.331,.477},{.352,.447},{.397,.515},{.418,.560},{.441,.628},{.423,.652},{.413,.641},{.373,.651},{.353,.661},{.341,.666},{.355,.622},{.465,.890},{.176,.780},{.152,.782},{.109,.699},{.174,.705},{.202,.679},{.227,.670},{.145,.734},{.391,.751},{.435,.862},{.396,.878},{.323,.837},{.183,.745},{.276,.803},{.311,.78},{.364,.80},{.807,.46},{.808,.495},{.775,.482},{.776,.446},{.77,.382},{.716,.388},{.678,.386},{.773,.264},{.768,.294},{.817,.199},{.841,.195},{.924,.293},{.901,.319},{.928,.323},{.879,.292},{.901,.271},{.633,.18},{.69,.17},{.692,.209},{.655,.257},{.29,.729},{.27,.678},{.234,.815},{.726,.420},{.751,.410},{.665,.229},{.675,.243},{.658,.366},{.622,.298},{.598,.429},{.574,.758},{.549,.738},{.838,.406},{.797,.412},{.782,.420},{.708,.288},{.541,.550},{.534,.590},{.769,.329},{.624,.352},{.401,.530},{.378,.517},{.903,.356},{.939,.319},{.490,.608},{.876,.383}}},
u36_embervine_base={
[1]={{.835,.777},{.665,.687}}},
u36_embervine_int1_base={
[1]={{.507,.531}}},
u36_embervine_int2_base={
[1]={{.219,.476}}},
u37_scrivenershall_sect1_map={
[1]={{.062,.684},{.096,.711},{.081,.719},{.116,.649},{.117,.700},{.082,.643},{.133,.655},{.071,.668}}},
u37_scrivenershall_sect2a_map={
[1]={{.235,.774},{.857,.204}}},
u37_scrivenershall_sect2b_map={
[1]={{.524,.492}}},
u37_scrivenershall_sect3a_map={
[1]={{.527,.287},{.404,.862},{.515,.281},{.346,.951},{.304,.897},{.538,.128},{.359,.799},{.466,.747}}},
u37_scrivenershall_sect3b_map={
[1]={{.627,.785},{.897,.637},{.317,.283},{.363,.661},{.166,.307}}},
u38_apocrypha_base={
[1]={{.687,.612},{.303,.40},{.676,.763},{.811,.544},{.884,.732},{.626,.339},{.42,.519},{.192,.391},{.734,.398},{.364,.393},{.85,.764},{.623,.727},{.121,.273},{.132,.396},{.160,.206},{.164,.191},{.191,.288},{.202,.204},{.217,.225},{.239,.418},{.254,.395},{.338,.466},{.372,.521},{.387,.195},{.398,.534},{.436,.249},{.497,.682},{.546,.651},{.554,.682},{.589,.725},{.646,.399},{.652,.580},{.688,.540},{.721,.554},{.734,.741},{.765,.461},{.779,.670}},
[2]={{.833,.583},{.27,.40},{.505,.372}}},
u38_corpusclebight_01_base={
[1]={{.332,.278}}},
u38_eggmine_base={
[1]={{.685,.742},{.609,.649}}},
u38_telvannipeninsula_base={
[1]={{.586,.689},{.454,.689},{.512,.556},{.531,.650},{.340,.474},{.239,.680},{.374,.649},{.516,.365},{.121,.273},{.132,.396},{.160,.206},{.164,.191},{.192,.391},{.202,.204},{.217,.225},{.232,.552},{.239,.418},{.254,.395},{.278,.406},{.306,.668},{.322,.376},{.338,.466},{.360,.595},{.364,.821},{.371,.334},{.376,.523},{.387,.195},{.398,.534},{.411,.748},{.417,.808},{.427,.340},{.428,.770},{.436,.249},{.440,.780},{.446,.303},{.450,.514},{.460,.617},{.467,.378},{.471,.314},{.479,.770},{.481,.512},{.497,.682},{.509,.577},{.512,.422},{.529,.355},{.536,.787},{.546,.651},{.554,.682},{.564,.705},{.570,.471},{.580,.413},{.589,.725},{.593,.557},{.627,.361},{.644,.479},{.652,.580},{.656,.630},{.684,.583},{.688,.540},{.690,.504},{.700,.328},{.721,.554},{.727,.557},{.734,.741},{.739,.481},{.746,.530},{.765,.461},{.779,.670},{.789,.412},{.798,.480},{.819,.492},{.867,.388},{.878,.447},{.887,.599}}},
u38_tunnel1_base={
[1]={{.527,.718}}},
u41_bv_sc2_map={
[1]={{.391,.442},{.472,.685},{.399,.388},{.602,.143},{.389,.729},{.256,.478},{.401,.378}}},
u41_bv_sc3_map={
[1]={{.153,.441},{.129,.439},{.869,.521},{.457,.783},{.202,.400},{.422,.749},{.897,.495},{.526,.129}}},
u41_osp_map_section2={
[1]={{.275,.589},{.827,.417},{.459,.569}}},
u41_osp_map_section3={
[1]={{.746,.884},{.686,.252},{.721,.801},{.695,.568},{.632,.491},{.760,.868},{.744,.811},{.695,.699},{.706,.863}}},
u41_osp_map_starterarea={
[1]={{.579,.405}}},
u42_fyrelightcave_base={
[1]={{.540,.442},{.419,.360},{.562,.800}}},
u42_ontus_city_base={
[1]={{.373,.646},{.74,.686}}},
u42_silorn_base={
[1]={{.511,.154}}},
u42_skingrad_base={
[1]={{.416,.301},{.635,.169},{.526,.425}}},
u42_varenswatch_int_base={
[1]={{.345,.811}}},
u42_windcave_base={
[1]={{.697,.308},{.450,.864},{.063,.351},{.513,.766},{.576,.496},{.615,.442},{.553,.563},{.653,.266}}},
ui_maps_u42_varenswall_ext={
[1]={{.349,.828}}},
u42tri_lucentcitmap001={
[1]={{.542,.513},{.377,.652},{.303,.642},{.218,.561},{.257,.420},{.306,.368},{.793,.080},{.658,.339},{.728,.336},{.765,.255}}},
u45_exiledredoubtmap001={
[1]={{.331,.579},{.544,.60},{.356,.554},{.455,.555},{.253,.530},{.441,.574}}},
u45_lepseclusa_map02={
[1]={{.381,.568},{.583,.595},{.296,.453},{.577,.496},{.355,.517}}},
u46_carapacecaverns_base={
[1]={{.829,.838},{.657,.789},{.538,.751},{.130,.277},{.535,.993}}},
u46_base_cotp={
[1]={{.721,.388},{.529,.587},{.512,.733}}},
u46_base_lotwc={
[1]={{.378,.519},{.684,.317}}},
u46_sunport_base={
[1]={{.673,.844}}},
u46_base_sanguinehdlv={
[1]={{.774,.560},{.325,.531}}},
u46_base_shoresstand={
[1]={{.588,.828},{.877,.399},{.772,.569},{.916,.589},{.125,.563}}},
u47_writhingfortress_base={
[1]={{.651,.582},{.358,.565},{.492,.199}}},
u47hajxulsection2map={
[1]={{.622,.323}}},
u47hajxulsection3map={
[1]={{.644,.311},{.234,.606},{.468,.512}}},
u48_overland_base={
[1]={{.353,.684},{.773,.448},{.377,.566},{.753,.309},{.801,.322},{.392,.583},{.409,.573},{.46,.737},{.57,.746},{.526,.758},{.473,.77},{.479,.596},{.345,.588},{.379,.538},{.821,.298},{.642,.562},{.661,.365},{.82,.528},{.774,.548},{.657,.709},{.633,.429},{.654,.65},{.806,.533},{.801,.637},{.752,.672},{.728,.666},{.704,.643},{.701,.613},{.493,.455},{.569,.352},{.788,.401},{.802,.286},{.789,.529},{.762,.500},{.733,.406},{.798,.405},{.833,.384},{.851,.365},{.867,.34},{.255,.453},{.259,.457},{.270,.472},{.271,.652},{.275,.651},{.284,.448},{.289,.566},{.296,.466},{.298,.437},{.301,.441},{.317,.457},{.321,.726},{.323,.723},{.325,.443},{.328,.646},{.330,.572},{.349,.626},{.352,.453},{.362,.399},{.370,.418},{.376,.704},{.378,.497},{.380,.525},{.386,.721},{.392,.456},{.394,.749},{.399,.763},{.407,.664},{.411,.437},{.420,.504},{.427,.366},{.428,.371},{.430,.424},{.443,.572},{.447,.692},{.450,.520},{.458,.663},{.462,.625},{.472,.766},{.475,.711},{.478,.558},{.492,.417},{.499,.627},{.504,.596},{.506,.661},{.516,.685},{.519,.718},{.524,.754},{.527,.554},{.534,.560},{.539,.399},{.542,.712},{.552,.562},{.555,.558},{.575,.624},{.581,.376},{.585,.691},{.598,.720},{.61,.433},{.611,.492},{.617,.472},{.625,.605},{.635,.451},{.641,.528},{.644,.377},{.645,.537},{.646,.663},{.654,.513},{.657,.697},{.671,.599},{.679,.631},{.682,.632},{.688,.466},{.69,.338},{.701,.631},{.704,.376},{.716,.460},{.719,.442},{.725,.689},{.727,.673},{.730,.339},{.732,.364},{.748,.502},{.752,.627},{.755,.284},{.756,.284},{.760,.651},{.763,.228},{.774,.637},{.777,.26},{.788,.316},{.794,.327},{.795,.409},{.801,.244},{.808,.257},{.810,.325},{.817,.260},{.824,.643},{.826,.624},{.831,.403},{.835,.303},{.839,.612}},
[2]={{.71,.658},{.797,.621},{.579,.348},{.814,.541},{.634,.45},{.496,.515},{.793,.484},{.758,.323},{.309,.682},{.442,.762},{.397,.711},{.381,.576}}},
u48_delve_sithis_crest_01={
[1]={{.693,.465},{.70,.107}}},
u48_base_calindvalegardenspd={
[1]={{.436,.806}}},
u49_avz_parch_001={
[1]={{.710,.491},{.283,.511},{.116,.435},{.271,.548},{.903,.357},{.555,.699},{.258,.578},{.535,.501},{.453,.405}}},
u49_avz_skitter_001={
[1]={{.423,.536},{.496,.282},{.694,.687},{.400,.439},{.561,.768}}},
u49_avz_sorrow_001={
[1]={{.466,.413},{.314,.082}}},
ui_cradleofshadowsint={
[1]={{.194,.491},{.347,.487},{.318,.521},{.457,.212},{.477,.475},{.417,.494},{.735,.400},{.469,.660},{.482,.477},{.555,.635},{.392,.385},{.195,.740},{.801,.819},{.622,.835},{.456,.208},{.537,.397},{.145,.191},{.321,.522},{.421,.284}}},
ui_cradleofshadowsint_001_base={
[1]={{.737,.403},{.171,.455},{.415,.492}}},
ui_cradleofshadowsint_002_base={
[1]={{.422,.283},{.794,.818}}},
ui_cradleofshadowsint_003_base={
[1]={{.545,.641},{.672,.465},{.533,.390},{.386,.387},{.452,.214}}},
ui_cradleofshadowsint_004_base={
[1]={{.357,.517},{.134,.191},{.726,.445},{.452,.659},{.480,.476},{.629,.841},{.621,.843},{.460,.671},{.189,.744},{.343,.524},{.143,.191},{.732,.455},{.144,.175},{.723,.455},{.337,.518},{.618,.836},{.456,.666},{.474,.480},{.146,.183}}},
ui_cradleofshadowsint_005_base={
[1]={{.195,.486},{.347,.485},{.478,.475}}},
ui_map_bloodrootext1_base={
[1]={{.440,.228}}},
ui_map_bloodrootint2_base={
[1]={{.494,.553},{.576,.648}}},
ui_map_domdepthsofmal_base={
[1]={{.644,.915},{.569,.746},{.550,.430},{.611,.671},{.628,.802}}},
ui_map_domdepthsofmal2_base={
[1]={{.491,.587},{.739,.517},{.439,.623}}},
ui_map_domdepthsofmal3_base={
[1]={{.201,.347},{.606,.679},{.441,.513},{.387,.512},{.414,.664},{.236,.522},{.400,.458}}},
ui_map_domdepthsofmal4_base={
[1]={{.514,.802},{.457,.655},{.496,.761},{.624,.715}}},
ui_map_hofabriccaves_base={
[1]={{.721,.655}}},
ui_map_falkreathsdemise_b_base={
[1]={{.384,.248}}},
ui_map_falkreathsdemise_base={
[1]={{.279,.557},{.304,.601},{.534,.476},{.365,.591},{.220,.564},{.312,.467},{.185,.604},{.250,.534}}},
ui_map_falkreathsdemise_i_base={
[1]={{.594,.088},{.413,.298},{.416,.88}}},
ui_map_fanglairext_base={
[1]={{.509,.163},{.231,.560},{.218,.492},{.210,.425},{.692,.396},{.592,.439},{.252,.255},{.416,.224},{.517,.575}}},
ui_map_frvfrstvlt02_base={
[1]={{.172,.616},{.561,.385},{.411,.355},{.468,.810},{.251,.184},{.671,.458},{.780,.582}}},
ui_map_frvfrstvlt03_base={
[1]={{.621,.693},{.491,.321},{.615,.270},{.398,.812}}},
ui_map_frvfrstvlt04_base={
[1]={{.314,.492},{.637,.349},{.725,.575},{.372,.603}}},
ui_map_hofabricboss3_base={
[1]={{.378,.279},{.501,.279},{.371,.266},{.497,.264},{.378,.272}}},
ui_map_hofabricext1_base={
[1]={{.735,.669},{.769,.693}}},
ui_map_hofabrichall1_base={
[1]={{.216,.220}}},
ui_map_hofabrichall2_base={
[1]={{.869,.692},{.848,.718},{.425,.731},{.844,.717},{.210,.546},{.874,.697},{.435,.730},{.212,.554}}},
ui_map_mazzatunext_base={
[1]={{.375,.272},{.400,.269},{.743,.800},{.368,.273},{.750,.800},{.794,.229},{.328,.707},{.302,.553},{.748,.728},{.397,.262},{.410,.763},{.599,.176},{.303,.518},{.523,.849},{.687,.253}}},
ui_map_mazzatunint001_base={
[1]={{.225,.369},{.687,.538},{.225,.379},{.677,.547},{.678,.538}}},
ui_map_mazzatunint002_base={
[1]={{.494,.638},{.290,.777},{.490,.058},{.547,.845},{.482,.058}}},
ui_map_mazzatunint003_base={
[1]={{.468,.934},{.463,.928}}},
ui_map_scalecaller001_base={
[1]={{.475,.543},{.606,.488},{.438,.352}}},
ui_map_scalecaller002_base={
[1]={{.522,.703},{.646,.254}}},
ui_map_scalecaller003_base={
[1]={{.539,.513},{.297,.379},{.055,.400},{.699,.399}}},
ui_map_scalecaller004_base={
[1]={{.222,.504}}},
ui_map_tsofeercavern01={
[1]={{.166,.260},{.773,.298},{.651,.463},{.518,.721}}},
underpallcave_base={
[1]={{.433,.242},{.569,.370},{.153,.598},{.282,.125},{.714,.478},{.575,.373},{.777,.520},{.296,.118},{.791,.505},{.411,.251},{.368,.495},{.286,.109},{.779,.385},{.157,.590},{.583,.499},{.777,.339},{.433,.380},{.725,.489},{.734,.109},{.399,.614},{.365,.484},{.570,.516},{.721,.495},{.723,.098},{.397,.627},{.156,.604},{.427,.250},{.374,.500},{.577,.504},{.432,.389},{.740,.468},{.148,.604}}},
unhallowedgravemap001={
[1]={{.806,.421},{.531,.268}}},
unhallowedgravemap001b={
[1]={{.443,.337},{.544,.417},{.452,.205},{.500,.693},{.550,.792},{.499,.618},{.418,.126},{.448,.072}}},
unhallowedgravemap001c={
[1]={{.489,.763},{.626,.928},{.322,.214},{.446,.622},{.472,.794},{.514,.951}}},
unexploredcrag_base={
[1]={{.774,.464},{.536,.341},{.468,.238},{.731,.597},{.351,.452},{.673,.704},{.458,.230},{.402,.354},{.534,.351},{.768,.470},{.742,.598},{.198,.338},{.675,.714},{.358,.461},{.209,.343},{.729,.604}}},
vahtacen_base={
[1]={{.063,.518},{.637,.333},{.114,.802},{.051,.772},{.653,.181},{.213,.505},{.611,.247},{.639,.180},{.250,.720},{.061,.255},{.513,.544},{.242,.599},{.053,.783},{.655,.654},{.182,.793},{.213,.513},{.243,.714},{.649,.186},{.657,.338},{.234,.726},{.127,.515},{.111,.507},{.067,.634},{.615,.261},{.070,.512},{.808,.183},{.012,.512},{.815,.176},{.115,.788},{.647,.333},{.642,.652},{.649,.341},{.243,.722},{.111,.795},{.120,.794},{.221,.505},{.249,.603},{.059,.774},{.622,.256}}},
vaultofhamanforgefire_base={
[1]={{.178,.568},{.304,.569},{.310,.200},{.465,.097},{.736,.196},{.393,.533},{.284,.540},{.587,.568},{.360,.758},{.545,.288},{.072,.256},{.750,.493},{.187,.563},{.314,.578},{.488,.349},{.684,.680},{.801,.712},{.578,.445},{.266,.349},{.770,.579},{.317,.204},{.512,.208},{.409,.519},{.287,.533},{.596,.556},{.745,.487},{.666,.682},{.796,.719},{.777,.578},{.476,.104},{.006,.558},{.526,.287},{.184,.578},{.497,.347},{.682,.689},{.793,.710},{.317,.211},{.692,.683},{.573,.451},{.538,.281},{.400,.530},{.472,.097},{.729,.184},{.672,.686},{.744,.497}}},
vaultsofmadness1_base={
[1]={{.617,.178},{.736,.513},{.586,.174},{.728,.533},{.068,.217},{.453,.208},{.653,.135},{.664,.549},{.696,.310},{.744,.503},{.709,.434},{.645,.536},{.692,.452},{.591,.098},{.470,.152},{.710,.546},{.196,.332},{.257,.233},{.678,.355},{.752,.460},{.799,.417},{.721,.362},{.678,.461}}},
vaultsofmadness2_base={
[1]={{.832,.817},{.713,.821},{.791,.833},{.702,.582},{.844,.812},{.793,.796}}},
velynharbor_base={
[1]={{.689,.306},{.531,.628},{.185,.372},{.458,.425},{.839,.663},{.637,.154},{.347,.268},{.859,.575},{.759,.477},{.890,.621},{.809,.845},{.526,.616},{.922,.731},{.340,.270}},
[2]={{.270,.612},{.255,.414},{.509,.622},{.604,.360},{.716,.221},{.647,.557},{.405,.269},{.878,.604},{.306,.628}}},
vetcirtyash02_base={
[1]={{.182,.777},{.298,.806},{.246,.708},{.232,.783},{.168,.657},{.262,.729},{.550,.446},{.441,.376},{.465,.363},{.523,.361},{.277,.785}}},
vetcirtyash03_base={
[1]={{.787,.824},{.717,.837},{.870,.832},{.603,.505},{.709,.835}}},
vetcirtyash04_base={
[1]={{.350,.750}}},
villageofthelost_base={
[1]={{.295,.591},{.817,.353},{.728,.345},{.222,.662},{.485,.319},{.849,.427},{.851,.358},{.403,.451},{.211,.685},{.402,.653},{.774,.339},{.488,.461},{.355,.684},{.721,.363},{.837,.321},{.806,.322},{.847,.345},{.464,.616},{.363,.504},{.485,.434},{.220,.579},{.079,.570},{.325,.275},{.449,.423},{.808,.354}}},
vindeathcave_base={
[1]={{.765,.558},{.722,.442},{.638,.711},{.504,.044},{.783,.573},{.211,.769},{.644,.722},{.731,.492},{.755,.753},{.707,.434},{.199,.776},{.235,.755},{.765,.573},{.505,.432},{.571,.443},{.741,.504},{.648,.084},{.197,.766},{.249,.763},{.632,.715},{.565,.453},{.741,.484},{.738,.748},{.712,.443},{.257,.754},{.578,.449},{.635,.846}}},
viridianhideaway_base={
[1]={{.118,.803},{.103,.794},{.111,.813}}},
viridianwatch_base={
[1]={{.507,.863},{.737,.387},{.503,.849},{.629,.504},{.193,.158},{.464,.612},{.467,.626},{.735,.377},{.624,.492},{.189,.171},{.194,.165},{.189,.305},{.208,.307},{.200,.322},{.275,.491},{.721,.636},{.096,.461},{.913,.508},{.313,.860},{.437,.775},{.636,.500},{.187,.431},{.446,.773},{.407,.590},{.432,.789},{.324,.842},{.405,.674},{.417,.592},{.728,.648},{.631,.485},{.361,.200},{.728,.390},{.202,.302},{.508,.843},{.285,.491},{.505,.052},{.824,.458},{.125,.448},{.189,.179},{.384,.453},{.311,.415},{.476,.623},{.183,.310},{.641,.487},{.466,.635},{.109,.461},{.850,.441},{.517,.536},{.193,.292},{.322,.849},{.286,.484},{.920,.517},{.502,.533},{.857,.450},{.121,.441},{.193,.446},{.108,.442}}},
viviccity_base={
[1]={{.497,.015},{.801,.290},{.834,.718},{.855,.596},{.924,.065}},
[2]={{.258,.493},{.348,.295},{.850,.644},{.730,.205}}},
volenfell_base={
[1]={{.026,.277},{.912,.575},{.217,.645},{.207,.578},{.667,.409},{.332,.359},{.768,.423},{.262,.285},{.438,.853},{.633,.249},{.631,.365},{.782,.491},{.914,.586},{.763,.264},{.341,.281},{.409,.789},{.291,.494},{.641,.256},{.209,.571},{.782,.483}}},
volenfell_pledge_base={
[1]={{.216,.343},{.649,.351},{.208,.337},{.220,.321},{.663,.348},{.662,.366},{.668,.348},{.228,.327},{.636,.348},{.644,.345},{.656,.344}}},
vulkhelguard_base={
[1]={{.574,.682},{.739,.606},{.827,.321},{.934,.177},{.745,.432},{.249,.374},{.628,.336},{.161,.678},{.831,.168},{.188,.096},{.932,.630}},
[2]={{.207,.437},{.953,.218},{.789,.221},{.339,.328}}},
vulkwasten_base={
[1]={{.575,.233},{.773,.769},{.355,.288},{.896,.350},{.641,.749},{.163,.260},{.956,.090},{.487,.044},{.151,.093},{.075,.304},{.432,.905},{.573,.114}},
[2]={{.744,.755},{.655,.703}}},
vunalk2_base={
[1]={{.625,.422},{.551,.821}}},
vvardenfell_base={
[1]={{.679,.373},{.875,.813},{.641,.846},{.499,.638},{.264,.346},{.400,.813},{.675,.510},{.297,.211},{.704,.243},{.642,.562},{.597,.253},{.345,.476},{.639,.399},{.387,.242},{.531,.239},{.345,.782},{.532,.743},{.633,.874},{.735,.856},{.627,.614},{.373,.492},{.528,.664},{.427,.263},{.783,.914},{.722,.834},{.277,.475},{.250,.518},{.584,.905},{.581,.926},{.574,.851},{.108,.295},{.185,.285},{.736,.841},{.896,.764},{.865,.726},{.807,.558},{.779,.339},{.149,.354},{.632,.647},{.695,.686},{.421,.861},{.227,.468},{.340,.639},{.449,.601},{.291,.059},{.390,.565},{.666,.742},{.718,.682},{.303,.479},{.191,.436},{.255,.391},{.301,.509},{.755,.317},{.676,.420},{.802,.664},{.683,.707},{.674,.725},{.521,.802},{.285,.426},{.485,.738},{.603,.308},{.619,.341},{.711,.391},{.271,.405},{.881,.618},{.848,.672},{.799,.617},{.325,.738},{.873,.445},{.852,.451},{.876,.595},{.603,.645},{.452,.743},{.306,.618},{.541,.244},{.683,.237},{.809,.619},{.553,.280},{.130,.325},{.536,.269},{.667,.285},{.875,.686},{.580,.615},{.793,.747},{.622,.634},{.794,.399},{.228,.335},{.305,.389},{.648,.239},{.647,.392},{.429,.578},{.405,.235},{.417,.193},{.348,.208},{.654,.386},{.698,.438},{.729,.891},{.887,.565},{.730,.445},{.305,.726},{.648,.357},{.637,.256},{.596,.625},{.819,.429},{.786,.736},{.649,.857},{.346,.541},{.225,.367},{.537,.676},{.547,.608},{.699,.342},{.667,.301},{.766,.662},{.388,.447},{.757,.056},{.727,.344},{.784,.753},{.460,.218},{.797,.445},{.229,.268},{.826,.738},{.744,.352},{.786,.716},{.251,.487},{.375,.723},{.152,.291},{.826,.785},{.638,.332},{.740,.815},{.785,.857},{.662,.439},{.694,.755},{.270,.693},{.876,.764},{.241,.470},{.753,.400},{.867,.760},{.293,.296},{.713,.510},{.408,.528},{.319,.561},{.225,.409},{.860,.791},{.690,.876},{.596,.811},{.797,.824},{.218,.314},{.823,.705},{.659,.547},{.618,.284},{.607,.591},{.335,.802},{.687,.849},{.634,.294},{.776,.273},{.889,.514},{.375,.628},{.360,.652},{.674,.656},{.231,.275},{.684,.661},{.664,.656},{.668,.668},{.674,.677},{.768,.583},{.442,.313},{.465,.341},{.475,.341},{.484,.336},{.479,.325},{.444,.339},{.774,.580}},
[2]={{.401,.842},{.615,.357},{.673,.695},{.652,.430},{.644,.764},{.323,.314},{.562,.835},{.270,.411},{.914,.508},{.583,.913},{.446,.720},{.795,.790},{.771,.356},{.829,.423},{.297,.721},{.410,.769},{.254,.460},{.705,.347},{.558,.282},{.333,.563},{.770,.558},{.410,.452},{.743,.306},{.750,.896},{.511,.789},{.755,.645},{.519,.714},{.100,.295},{.272,.242},{.390,.071},{.743,.492},{.495,.751},{.714,.818},{.251,.631},{.585,.643},{.753,.257},{.667,.288},{.829,.710},{.339,.487},{.313,.652},{.425,.561},{.223,.309},{.657,.555},{.726,.690},{.569,.710},{.629,.295},{.393,.619},{.354,.191},{.762,.406},{.392,.273},{.632,.825},{.841,.790},{.650,.497},{.853,.621},{.470,.220},{.247,.366},{.361,.768},{.560,.774},{.495,.852},{.479,.886}}},
wailingmaw_base={
[1]={{.611,.719},{.678,.329},{.579,.341},{.703,.580},{.682,.858},{.595,.320},{.825,.787},{.204,.648},{.617,.730},{.275,.601},{.502,.378},{.346,.310},{.494,.441},{.441,.731},{.698,.432},{.462,.354},{.579,.537},{.420,.583},{.477,.874},{.634,.376},{.717,.920},{.829,.776},{.571,.532},{.270,.598},{.481,.442},{.706,.426},{.438,.721},{.481,.882},{.718,.928},{.597,.312},{.268,.608},{.605,.310}}},
wailingprison4_base={
[1]={{.524,.890}}},
wansalen_base={
[1]={{.718,.528},{.535,.317},{.201,.792},{.610,.226},{.609,.218},{.544,.477},{.408,.119},{.550,.482},{.603,.229},{.391,.118},{.335,.888},{.764,.431},{.283,.157},{.539,.323},{.456,.762},{.282,.556},{.687,.408},{.316,.298},{.406,.241},{.523,.179},{.357,.208},{.223,.664},{.443,.231},{.731,.537},{.677,.463},{.285,.549},{.547,.470},{.341,.881},{.201,.783},{.527,.321},{.452,.776},{.352,.216},{.072,.527}}},
wastencoraldale_base={
[1]={{.7321,.4322},{.5218,.3764},{.6283,.3765},{.4280,.6005},{.4559,.5571},{.5584,.4516},{.6965,.4004},{.6924,.2593}}},
watchershold_base={
[1]={{.670,.685},{.539,.654},{.272,.675},{.554,.652},{.563,.477},{.392,.646},{.696,.661},{.631,.211},{.527,.796},{.680,.317},{.625,.556},{.456,.488},{.176,.655},{.671,.765},{.722,.759},{.719,.319},{.604,.327},{.651,.711},{.703,.393},{.763,.356},{.695,.653}}},
wayrest_base={
[1]={{.396,.729},{.201,.089},{.742,.360},{.258,.777},{.152,.307},{.124,.278},{.683,.829},{.513,.094},{.436,.601},{.578,.094},{.231,.472}},
[2]={{.996,.187},{.789,.736},{.604,.685},{.587,.758}}},
wayrestsewers_base={
[1]={{.61,.319},{.381,.734},{.585,.381},{.361,.721},{.406,.296},{.201,.059},{.228,.115},{.778,.420},{.781,.720},{.628,.696},{.411,.772},{.740,.550},{.528,.293},{.732,.319},{.675,.671},{.502,.625},{.288,.178},{.734,.724},{.730,.179},{.705,.483},{.832,.124},{.606,.647},{.354,.413},{.683,.586},{.359,.575},{.291,.665},{.787,.110},{.730,.367},{.394,.740}}},
weepingwindcave_base={
[1]={{.202,.905},{.430,.929},{.377,.904},{.434,.920},{.500,.832},{.590,.684},{.499,.825},{.227,.663},{.215,.622},{.335,.378},{.369,.898},{.540,.562},{.532,.902},{.577,.675},{.197,.812},{.686,.118},{.494,.486},{.450,.678},{.393,.526},{.439,.925},{.462,.586},{.700,.197},{.418,.188},{.203,.898},{.647,.308},{.432,.249},{.368,.905},{.551,.563},{.691,.184},{.633,.304},{.341,.384},{.542,.903},{.444,.682},{.437,.931},{.691,.193},{.424,.179},{.435,.240},{.354,.380},{.201,.625},{.400,.525}}},
westernskryim_base={
[1]={{.399,.592},{.482,.526},{.50,.573},{.399,.552},{.752,.563},{.643,.515},{.701,.443},{.744,.461},{.692,.32},{.441,.30},{.464,.292},{.437,.209},{.233,.359},{.244,.451},{.30,.702},{.334,.713},{.415,.707},{.558,.60},{.473,.584},{.325,.616},{.293,.623},{.54,.41},{.639,.325},{.705,.349},{.757,.641},{.674,.377},{.637,.418},{.607,.435},{.624,.459},{.67,.479},{.58,.563},{.507,.633},{.492,.615},{.434,.705},{.513,.687},{.539,.645},{.289,.287},{.353,.518},{.362,.549},{.438,.514},{.139,.593},{.190,.588},{.426,.515},{.564,.518},{.568,.541},{.290,.413},{.316,.441},{.362,.422},{.603,.619},{.448,.744},{.378,.630},{.2644,.6644},{.4641,.3239},{.2146,.4735},{.4338,.6760},{.4078,.6363},{.5820,.6717},{.1710,.4084},{.5455,.4895},{.6012,.4460},{.6045,.5280},{.5152,.2191},{.1836,.4344},{.3266,.2529},{.7636,.4919},{.4007,.4316},{.4473,.6486}},
[2]={{.36,.712},{.266,.443}}},
westwealdoverland_base={
[1]={{.564,.528},{.765,.433},{.480,.604},{.712,.448},{.415,.775},{.339,.503},{.614,.525},{.601,.505},{.627,.652},{.593,.466},{.714,.485},{.668,.509},{.691,.445},{.673,.390},{.488,.572},{.490,.444},{.317,.544},{.394,.506},{.750,.317},{.821,.694},{.137,.632},{.765,.208},{.569,.677},{.460,.557},{.404,.645},{.630,.706},{.598,.708},{.572,.715},{.538,.647},{.499,.652},{.473,.679},{.460,.757},{.516,.804},{.519,.752},{.515,.712},{.479,.707},{.819,.620},{.805,.661},{.892,.696},{.886,.656},{.902,.627},{.867,.589},{.797,.575},{.766,.632},{.837,.699},{.776,.534},{.426,.537},{.463,.544},{.504,.519},{.638,.536},{.602,.565},{.598,.594},{.220,.622},{.253,.597},{.294,.599},{.359,.562},{.375,.479},{.433,.492},{.510,.471},{.204,.566},{.181,.564},{.338,.580},{.354,.530},{.539,.492},{.718,.384},{.700,.695},{.723,.701},{.453,.516},{.816,.551},{.845,.654},{.578,.630},{.669,.296},{.702,.334},{.733,.328},{.624,.597},{.626,.633},{.638,.667},{.660,.675},{.637,.730},{.641,.183},{.625,.295},{.595,.319},{.585,.314},{.153,.657},{.108,.625},{.680,.225},{.737,.183},{.177,.633},{.173,.668},{.129,.679},{.718,.510},{.757,.430},{.566,.774},{.485,.798},{.407,.843},{.389,.738},{.374,.725},{.730,.281},{.745,.272},{.721,.231},{.754,.156},{.727,.103},{.667,.145},{.666,.188},{.688,.265},{.661,.273},{.648,.345},{.632,.382},{.623,.417},{.654,.469},{.632,.467},{.662,.588},{.240,.572},{.242,.532},{.432,.669},{.458,.620},{.461,.716},{.553,.746},{.576,.478},{.583,.359},{.609,.757},{.617,.426},{.708,.646},{.711,.719},{.749,.687},{.753,.356},{.782,.688},{.917,.667}},
[2]={{.411,.491},{.378,.513},{.704,.676},{.405,.768},{.544,.667},{.200,.567},{.479,.481},{.498,.499},{.653,.638},{.720,.511},{.657,.227},{.685,.360}}},
wgtbattlemage_base={
[1]={{.638,.803},{.227,.291},{.655,.801},{.336,.291}}},
wgtimperialguardquarters_base={
[1]={{.423,.542},{.798,.746},{.817,.530},{.803,.754},{.726,.300},{.810,.535}}},
wgtimperialthroneroom_base={
[1]={{.400,.818},{.403,.245},{.675,.553},{.250,.363},{.251,.705}}},
wgtlibraryhall_base={
[1]={{.165,.533},{.198,.735},{.818,.498},{.510,.230},{.775,.755},{.779,.771},{.162,.531},{.202,.736},{.835,.495},{.516,.224}}},
wgtpinnacle_base={
[1]={{.304,.397},{.311,.388}}},
wgtregentsquarters_base={
[1]={{.332,.595},{.325,.625},{.678,.799},{.342,.601}}},
wgtvoid1_base={
[1]={{.349,.782},{.269,.737},{.733,.715},{.731,.707},{.330,.787},{.278,.739}}},
wgtvoid2_base={
[1]={{.451,.706}}},
windhelm_base={
[1]={{.523,.783},{.216,.681},{.190,.061},{.597,.138},{.788,.123},{.754,.100},{.892,.005},{.216,.768},{.121,.999},{.745,.093},{.745,.101},{.522,.792}},
[2]={{.364,.196},{.734,.383},{.882,.171},{.360,.195}}},
woodhearth_base={
[1]={{.385,.637},{.698,.490},{.795,.330},{.593,.237},{.449,.666},{.587,.696},{.555,.242},{.517,.284},{.708,.310},{.322,.086},{.448,.168},{.967,.757},{.694,.478},{.437,.666},{.548,.237},{.444,.661},{.701,.482},{.376,.628},{.584,.236},{.592,.691}}},
wormrootdepths_base={
[1]={{.317,.529},{.311,.515},{.311,.722},{.774,.188},{.247,.774},{.173,.618},{.827,.281},{.301,.718},{.186,.545},{.867,.623},{.820,.282},{.603,.438},{.171,.633},{.432,.469},{.184,.626},{.308,.535},{.419,.468},{.247,.782},{.874,.617},{.176,.545},{.309,.528},{.593,.437},{.301,.538},{.430,.458}}},
wrothgar_base={
[1]={{.339,.776},{.226,.849},{.205,.833},{.136,.749},{.085,.789},{.211,.740},{.200,.698},{.215,.690},{.583,.692},{.365,.812},{.103,.778},{.302,.705},{.340,.640},{.463,.648},{.507,.684},{.680,.291},{.766,.288},{.422,.641},{.795,.284},{.561,.610},{.462,.698},{.156,.773},{.514,.587},{.178,.725},{.371,.734},{.487,.534},{.462,.604},{.360,.586},{.364,.714},{.749,.297},{.297,.756},{.500,.654},{.424,.621},{.699,.436},{.532,.352},{.593,.548},{.201,.802},{.798,.557},{.449,.582},{.434,.521},{.521,.543},{.458,.709},{.269,.832},{.586,.464},{.711,.336},{.415,.484},{.329,.660},{.248,.745},{.356,.742},{.525,.294},{.529,.262},{.635,.486},{.572,.505},{.373,.579},{.507,.605},{.390,.567},{.609,.451},{.575,.423},{.171,.669},{.394,.650},{.514,.781},{.817,.441},{.567,.442},{.823,.324},{.246,.685},{.542,.649},{.586,.645},{.279,.715},{.535,.577},{.544,.569},{.550,.693},{.304,.728},{.564,.363},{.777,.203},{.724,.396},{.417,.617},{.525,.689},{.456,.621},{.513,.570},{.243,.667},{.380,.687},{.328,.602},{.376,.599},{.246,.729},{.215,.672},{.629,.361},{.740,.540},{.402,.684},{.267,.758},{.515,.747},{.564,.315},{.655,.235},{.704,.322},{.213,.757},{.311,.810},{.703,.369},{.766,.387},{.459,.743},{.517,.764},{.621,.284},{.647,.404},{.870,.385},{.384,.627},{.774,.380},{.626,.554},{.614,.519},{.854,.505},{.870,.483},{.536,.759},{.545,.421},{.485,.797},{.494,.589},{.281,.698},{.241,.859},{.593,.586},{.613,.495},{.482,.733},{.644,.291},{.854,.407},{.799,.247},{.510,.499},{.465,.549},{.260,.744},{.567,.650},{.584,.306},{.628,.428},{.027,.703},{.422,.735},{.472,.513},{.541,.603},{.087,.760},{.091,.754},{.357,.784},{.365,.694},{.221,.734},{.197,.781},{.481,.606},{.437,.627},{.433,.595},{.412,.533},{.718,.315},{.526,.433},{.392,.613},{.491,.505},{.297,.743}},
[2]={{.360,.846},{.346,.713},{.337,.691},{.451,.495},{.484,.640},{.170,.661},{.344,.747},{.819,.312},{.283,.692},{.134,.800},{.513,.601},{.211,.695},{.440,.685},{.554,.542},{.394,.649},{.294,.802},{.279,.827},{.840,.461},{.813,.262},{.436,.601},{.677,.329},{.404,.836},{.171,.737},{.088,.761},{.197,.797},{.402,.684},{.405,.554},{.588,.675},{.610,.468},{.668,.487},{.384,.566},{.424,.630},{.476,.714},{.351,.609},{.763,.238},{.521,.614},{.196,.846},{.527,.403},{.791,.514},{.604,.254},{.546,.619},{.051,.695},{.495,.457},{.528,.768},{.843,.314},{.618,.245},{.672,.374},{.239,.859},{.575,.673},{.321,.627},{.833,.351},{.559,.355},{.547,.306},{.476,.433},{.665,.522},{.595,.289},{.578,.564},{.367,.843},{.552,.590},{.269,.790}}},
yldzuun_base={
[1]={{.635,.743},{.390,.506},{.618,.300},{.552,.745},{.682,.831},{.420,.294},{.428,.371},{.693,.588},{.814,.778},{.639,.737},{.392,.435},{.686,.358},{.580,.676},{.849,.619},{.651,.087},{.743,.406},{.636,.728},{.414,.399},{.404,.648},{.384,.253},{.698,.594},{.412,.597}}},
zainsipilu_base={
[1]={{.483,.598},{.768,.292},{.194,.869},{.187,.869},{.423,.334},{.693,.816},{.436,.815},{.488,.603},{.294,.562},{.139,.826},{.547,.433},{.276,.648},{.697,.809},{.833,.271},{.355,.784},{.705,.692},{.144,.820},{.325,.628},{.269,.734},{.353,.695},{.547,.428},{.321,.813},{.653,.533},{.099,.793},{.150,.747},{.301,.556},{.415,.332},{.429,.816},{.190,.876}}},
zthenganaz_base={
[1]={{.749,.683},{.152,.169},{.511,.547},{.753,.675},{.629,.848},{.746,.683},{.571,.489},{.335,.396},{.195,.732},{.604,.523},{.770,.425},{.327,.396},{.467,.745},{.159,.165},{.629,.320},{.778,.255},{.506,.549},{.857,.430},{.257,.650},{.444,.851},{.283,.343},{.637,.346},{.520,.850},{.635,.696},{.204,.187},{.452,.853},{.782,.246},{.570,.499},{.531,.849},{.631,.689}}},
}
end
local CustomChestData,CustomThievesTrove={},{}
local PoiData={}
local Achievements
local function Load_Achievements()
Achievements={
imperialsewers_aldmeri1_base={--Cunning Scamp Exterminator and Trove Scamp Exterminator	Provided by art1ink.
[1270]={{.846,.653},{.895,.659},{.894,.626},{.815,.655},{.882,.67},{.871,.636},{.701,.513},{.73,.504},{.706,.543},{.718,.554},{.735,.567},{.761,.572},{.774,.568},{.784,.588},{.774,.597},{.756,.59},{.732,.589}},
[1272]={{.846,.653},{.895,.659},{.894,.626},{.815,.655},{.882,.67},{.871,.636},{.701,.513},{.73,.504},{.706,.543},{.718,.554},{.735,.567},{.761,.572},{.774,.568},{.784,.588},{.774,.597},{.756,.59},{.732,.589}}},
imperialsewers_aldmeri2_base={
[1270]={{.846,.653},{.895,.659},{.894,.626},{.815,.655},{.882,.67},{.871,.636},{.701,.513},{.73,.504},{.706,.543},{.718,.554},{.735,.567},{.761,.572},{.774,.568},{.784,.588},{.774,.597},{.756,.59},{.732,.589}},
[1272]={{.846,.653},{.895,.659},{.894,.626},{.815,.655},{.882,.67},{.871,.636},{.701,.513},{.73,.504},{.706,.543},{.718,.554},{.735,.567},{.761,.572},{.774,.568},{.784,.588},{.774,.597},{.756,.59},{.732,.589}}},
imperialsewers_aldmeri3_base={
[1270]={{.846,.653},{.895,.659},{.894,.626},{.815,.655},{.882,.67},{.871,.636},{.701,.513},{.73,.504},{.706,.543},{.718,.554},{.735,.567},{.761,.572},{.774,.568},{.784,.588},{.774,.597},{.756,.59},{.732,.589}},
[1272]={{.846,.653},{.895,.659},{.894,.626},{.815,.655},{.882,.67},{.871,.636},{.701,.513},{.73,.504},{.706,.543},{.718,.554},{.735,.567},{.761,.572},{.774,.568},{.784,.588},{.774,.597},{.756,.59},{.732,.589}}},
imperialsewers_ebon1_base={
[1270]={{.492,.252},{.444,.323},{.489,.316},{.443,.35},{.466,.421},{.44,.413},{.413,.377},{.385,.376}},
[1272]={{.492,.252},{.444,.323},{.489,.316},{.443,.35},{.466,.421},{.44,.413},{.413,.377},{.385,.376}}},
imperialsewers_ebon2_base={
[1270]={{.492,.252},{.444,.323},{.489,.316},{.443,.35},{.466,.421},{.44,.413},{.413,.377},{.385,.376}},
[1272]={{.492,.252},{.444,.323},{.489,.316},{.443,.35},{.466,.421},{.44,.413},{.413,.377},{.385,.376}}},
imperialsewer_ebonheart3_base={
[1270]={{.492,.252},{.444,.323},{.489,.316},{.443,.35},{.466,.421},{.44,.413},{.413,.377},{.385,.376}},
[1272]={{.492,.252},{.444,.323},{.489,.316},{.443,.35},{.466,.421},{.44,.413},{.413,.377},{.385,.376}}},
imperialsewer_daggerfall1_base={
[1270]={{.111,.623},{.147,.598},{.142,.617},{.167,.595},{.193,.595},{.221,.678},{.186,.653},{.284,.52},{.275,.556},{.335,.564},{.328,.532},{.332,.51}},
[1272]={{.111,.623},{.147,.598},{.142,.617},{.167,.595},{.193,.595},{.221,.678},{.186,.653},{.284,.52},{.275,.556},{.335,.564},{.328,.532},{.332,.51}}},
imperialsewer_daggerfall2_base={
[1270]={{.111,.623},{.147,.598},{.142,.617},{.167,.595},{.193,.595},{.221,.678},{.186,.653},{.284,.52},{.275,.556},{.335,.564},{.328,.532},{.332,.51}},
[1272]={{.111,.623},{.147,.598},{.142,.617},{.167,.595},{.193,.595},{.221,.678},{.186,.653},{.284,.52},{.275,.556},{.335,.564},{.328,.532},{.332,.51}}},
imperialsewer_daggerfall3_base={
[1270]={{.111,.623},{.147,.598},{.142,.617},{.167,.595},{.193,.595},{.221,.678},{.186,.653},{.284,.52},{.275,.556},{.335,.564},{.328,.532},{.332,.51}},
[1272]={{.111,.623},{.147,.598},{.142,.617},{.167,.595},{.193,.595},{.221,.678},{.186,.653},{.284,.52},{.275,.556},{.335,.564},{.328,.532},{.332,.51}}},
craglorn_base={
[27]={{.398,.516,3},{.24,.503,3},{.753,.615,3},{.727,.588,3},{.497,.487,3},{.688,.58,3},{.669,.57,3},{.74,.453,3},{.227,.59,3},{.259,.59,3},{.308,.62,3},{.906,.724,3},{.877,.699,3},{.474,.627,3},{.328,.549,3},{.76,.503,3},{.569,.444,3},{.482,.55,3},{.309,.361,3},{.38,.667,3},{.402,.442,3},{.274,.29,3},{.518,.393,3},{.556,.461,3}},--Celestial Rift
},
u32deadlandszone_base={
[27]={{.874,.464,1},{.498,.666,1},{.545,.571,1},{.68,.417,1},{.771,.41,1},{.773,.339,1},{.681,.304,1},{.457,.556,1},{.326,.527,1},{.394,.515,1},{.29,.576,1},{.249,.725,1},{.35,.687,1},{.492,.593,1},{.568,.328,1},{.55,.444,1},{.193,.561,1},{.78,.254,1}},--Oblivon portals. Provided by art1ink
[70]={{.812,.422,436}},--Ironclad Sarcoshroud
},
u48_overland_base={
[27]={{.347,.440,6},{.428,.452,6},{.3,.52,6},{.34,.621,6},{.34,.709,6},{.322,.479,6},{.33,.681,6},{.364,.67,6},{.387,.715,6},{.385,.621,6},{.409,.428,6},{.417,.626,6},{.334,.455,6},{.417,.756,6},{.458,.536,6},{.478,.548,6},{.489,.571,6},{.509,.536,6},{.557,.666,6}},
[4432]={{.293,.511},{.353,.713},{.361,.544},{.366,.473},{.367,.619},{.481,.435},{.484,.543},{.507,.575},{.510,.646}},--Wanderers of Western Solstice
[4435]={--Sanguine's Delights
{.327,.645,1},--Drink at Sanguine's Shrine
{.331,.523,2},--Drink at Shor's Stand
{.31,.684,5}},--Drink at the Everlasting Fair
[4434]={{.341,.437,1}},--Solstice Climbing Club
[4455]={{.815,.529,1},{.723,.442,2},{.551,.584,3},{.634,.452,4},{.673,.6,5}},--Soul Shriven on Solstice
[4456]={{.651,.495,1},{.756,.5,2},{.759,.302,3},{.71,.635,4},{.737,.413,5}},--We Were Undaunted
[4457]={{.791,.481}},--The Legend of Atlorn the Lost
},
u46_sunport_base={
[4433]={--So Clean in Sunport
{.377,.511,1},--Western Sunport Pond
{.55,.647,2},--Guildtrader's Pond
{.628,.658,3},--Pack Merchant Pond
{.842,.785,4},--Guild Plaza Pool
{.874,.77,5},--Corner Plaza Pool
{.766,.541,6}},--The Palace Fountain
},
u46_base_shoresstand={--Sanguine's Delights
[4435]={{.64,.655,2}}},--Drink at Shor's Stand
u46_base_sanguinehdlv={--Sanguine's Delights
[4435]={{.617,.405,3}}},--Drink within the Vale of Revelry (PTS dont work) - (Vale of Revelry Delve )
u46_base_corelanyacy={
[4435]={{.689,.591,4}}},-- Drink within Corelanya Manor (PTS dont work) - (Inside Corelanya Manor in Wailing Garden during "Ghosthunters" Side Ques)
westwealdoverland_base={--Gold Road
[3968]={--Gold Road Partaker
{.173,.662,1},--Sutch Miner's Coin Toss
{.429,.696,2},--Water the Greenspeaking Sapling
{.569,.654,3},--Meridia's Shrine Ritual
{.647,.504,4}},--Sanguine's Shrine Ritual
[4040]={--Wine and Warriors
{.212,.59},{.412,.543},{.692,.318},{.631,.696},{.453,.787},{.719,.553},{.423,.690,5},{.553,.423,3}},
[4041]={--Minotaur Tracker
{.489,.56},
{.611,.306}}},
u42_vashabar_base={--Gold Road Partaker
[3968]={{.856,.434,2}},--Water the Greenspeaking Sapling
[4040]={{.741,.331,5}},--Talk to the Reachfolk Ambassador
},
u42_ontus_city_base={--Wine and Warriors
[4040]={{.497,.533,3}}},--Dance with a Marionette
u42_skingrad_base={--Wine and Warriors
[4040]={{.591,.244}}},--Smash Grapes with a Vitner
u38_telvannipeninsula_base={
[70]={--Telvanni Alchemy Station
{.464,.677,615,1},--Volcan Sand Bath
{.364,.341,616,2},--Enchanted Mixing Stone
{.273,.452,617,3},--Reagent Drying Rack
{.444,.473,618,4},--Lustrous Metal Funnel
{.419,.306,619,5},--Sturdy Crucible
{.528,.66,620,6},--Igneous Mortar and Pestle
{.413,.81,621,7},--Glass Desiccator
{.225,.549,622,8},--Tempered Brass Report
{.436,.501,623,9},--Malachite Burette and Stand
{.539,.542,624,10}},--Vacuum Filtration Apparatus
[3675]={--Grave Discoveries
{.223,.551,1},--Sunvys Golsathyn Gravestone
{.459,.692,2},--Savienie Mavlyn Gravestone
{.487,.501,3},--Elovus Alarndil Gravestone
{.438,.339,4},--Favami Seravel Gravestone
{.712,.519,5},--Triys RehAlo Gravestone
{.382,.439,6},--Dayldela Gilrom Gravestone
{.347,.816,7}},--Aralos Sarvrothi Gravestone
},
tlv_aldisra_base={
[70]={{.72,.24,617,3}}},--Reagent Drying Rack (Telvanni Alchemy Station)
u38_apocrypha_base={--Necrom
[3678]={--Syzygy
{.888,.596,1},--Aberrant Hushed 1
{.737,.637,2},--Aberrant Hushed 2
{.764,.766,3},--Aberrant Hushed 3
{.49,.699,4},--Aberrant Hushed 4
{.588,.662,5}},--Final Rite (Carry out a ritual Syzygial Rostrum)
[3677]={--Tomes of Uknown Color
{.417,.385,1},--Find Spectral Book 1
{.276,.405,2},--Find Spectral Book 2
{.264,.468,3},--Find Spectral Book 3
{.158,.228,4},--Find Spectral Book 4
{.372,.246,5}},--Find Spectral Book 5
[3749]={{.479,.301}},--Slaughtered by Tentacles
},
u36_galenisland_base={
[3502]={--The Best of Friends
{.183,.666,1},--Dog Fighter
{.591,.198,2},--Cat Pirate
{.175,.663,3},--Cow City
{.231,.644,4},-- Horse
{.247,.215,5},--Dog Under
{.418,.359,6},--Cat Forge
},
[3503]={--Ferret the Hunters
{.307,.181,1},--Urredhel
{.526,.472,2},--Elissa Marcellinus
{.449,.68,3},--Sabashur
},
[3504]={--Firestarter
{.499,.417,3504},--Urredhel
}},
u36_lkh_base={
[3505]={--A Joyous Dance
{.255,.303}}},
u36_vastyrcity_base={
[3502]={--The Best of Friends
{.401,.396,1},--Dog Fighter
{.373,.385,3},--Cow City
{.582,.315,4},-- Horse
}},
u34_systreszone_base={--High Isle & Amenos
[27]={{.129,.629,5},{.233,.759,5},{.249,.596,5},{.256,.485,5},{.269,.865,5},{.308,.439,5},{.424,.788,5},{.426,.437,5},{.434,.851,5},{.452,.657,5},{.493,.517,5},{.560,.629,5},{.580,.739,5},{.619,.339,5},{.745,.422,5},{.746,.336,5},{.789,.265,5},{.835,.304,5},{.835,.385,5},},--Lava Lasher
[70]={--Antiquity leads provided by Kelinmiriel for remosito
{.394,.399,507},--Ancient Cleaning Tools (Blending Broomstick)
{.549,.606,505},--Blazing Stones (Woodfire Chamber)
{.767,.412,499},--Clay Pot (Painted Elk Clay Pot)
{.228,.781,504},--Damaged Woven Strainer (Woven Straining Bowl)
{.712,.282,509},--Druidic Arrows (Nighthunter's Cowl)
{.483,.632,506},--Druidic Butcher Knife (Preparation Surface)
{.214,.509,503},--Olden Breton Teapot (Druidic Kettle Spout)
{.663,.229,501},--Rusty Food Handling Tongs (Cracked Stone Grill Tray)
{.288,.887,508},--Stained Water Jug (Clay Cooling Pitcher)
{.678,.390,500},--Textured Bowl (Druidic Pestle)
{.356,.628,502}},--Time-Worn Stone (Smoothed Stone Grinder)
[3298]={--Seeker of the Green
{.18,.529,1},--Druid Shrine near Jheury's Cove
{.409,.56,2},--Druid Shrine near Albatross Leap
{.422,.764,3},--Druid Shrine near Y'ffre's Cauldron
{.539,.588,4},--Druid Shrine near Duford Shipyards
{.704,.368,5}},--Druid Shrine near Banished Refuge
[3424]={{.448,.593}},--No Regrets
[3299]={--Inventor of Adventur
{.566,.653},
{.211,.734},
{.433,.606},
{.846,.247}},
[3295]={{.504,.838,3295}},--Gonfalon Bay's Master Burglar
},
u34_gonfalonbaycity_base={
[3295]={{.233,.42,3295}},--Gonfalon Bay's Master Burglar
},
blackwood_base={
[27]={{.373,.179,1},{.418,.317,1},{.144,.592,1},{.267,.314,1},{.385,.507,1},{.448,.617,1},{.184,.428,1},{.737,.369,1},{.644,.36,1},{.313,.616,1},{.252,.355,1},{.654,.54,1},{.747,.83,1},{.612,.442,1},{.605,.23,1},{.636,.71,1},{.533,.79,1},{.515,.26,1},{.47,.528,1},{.26,.516,1}},--Oblivon portals. Provided by art1ink
[70]={--Provided by remosito
{.7,.9,	374},--Bog Blight Funerary Mask
{.6,.79,	401},--Soiled Tapestry
{.64,.8,	403},--Stained Tapestry
{.583,.855,	404},--Torn Tapestry
{.307,.576,	405},--Tattered Tapestry
{.664,.675,	406},--Threadbare Tapestry
{.317,.7,	407},--Ragged Tapestry
{.812,.634,	408},--Ripped Tapestry
{.58,.63,	409},--Grimy Tapestry
{.816,.793,	410},--Dusty Tapestry
{.374,.677,	411},--Filthy Tapestry
{.566,.453, 412},--Holey Tapestry
{.49,.755,	413},--Niss'wo Sacramental Wraps
{.171,.474,	414},--Moth-Eaten Tapestry
{.207,.457,	415}},--Ratty Tapestry
[3083]={{.378,.536},--Lost in the Wilds
	{.15,.581,2},{.172,.539,2},{.182,.518,2},--Fialdar the Vicious
	{.526,.465,3},{.569,.487,3},{.598,.489,3},--Vasha the Wicked
	{.683,.832,4},{.709,.818,4},{.738,.808,4},--Bingham the Quick
	},
[3081]={{.617,.905,3},{.763,.773,4}},--Bane of the Sul-Xan
[3082]={{.24,.614},{.21,.441},{.361,.207},{.362,.344},{.391,.552},{.532,.688},{.643,.749},{.603,.579},{.683,.514},{.638,.308}},--Most Admired	Provided by art1ink
[74]={{.442,.293},{.614,.24}},--Random encounters. Provided by Lerozain
},
u30_oblivion_portal_boss_base={
[3083]={{.351,.381,5}}},--Precious Treasure
u30_xanmeeroverlook_int_base={
[3081]={{.841,.648,1}}},--Delve Name: Xi-Tsei (Bane of the Sul-Xan)
u30_silenthalls_int02_base={
[3081]={{.285,.48,2}}},--Totem in the Silent Halls (Bane of the Sul-Xan)
bw_easterntunnel_base={
[70]={{.305,.36,402}}},--Frayed Tapestry
rkulftzel_base={
[70]={{.481,.652,60}}},--Dwarven Spine-Coupling
theearthforgepublic_base={
[70]={{.256,.384,72}}},--Dwarven Breastguard
solitudecity_base={
[70]={--Provided by remosito
{.796,.675,104},--Companion's Coronet
{.649,.536,310},--Al-Esh Ascension Coin
}},
morthalburialcave_base={
[70]={{.383,.258,105}}},--Ysgramor's Chosen Body Marking
nighthollowkeep1_base={
[70]={{.409,.381,335}}},--Pale Order's Golden Band
u28_blackreach_base={
[70]={{.251,.695,352}}},--Arkthzand Insight Vertex Shroud
u30_leyawiincity_base={
[3080]={{.711,.503}}},--Leyawiin's Master Burglar
--[[
reach_base={--Provided by Aquifolius
[2330]={{.817,.76}},	--Red Eagle's Flight	|H1:achievement:2927:1:1631279175|h|h
[2358]={	--Подношения древним духам
{.556,.571},	--Ритуальный камень в лагере Пепельных Сердец
{.665,.701},	--Ритуальный камень в лагере Тёмных Перьев
{.462,.432},	--Ритуальный камень в лагере Дикого Копья
{.384,.277},	--Ритуальный камень в лагере Чёрной Луны
}},
--]]

reach_base={--Provided by Aquifolius, updated by gamer_sa22
[2927]={{.817,.76}},	--Red Eagle's Flight
[2851]={	--Offerings to the Old Spirits
{.384,.277,1},	--Black-Moon Ritual Stone
{.462,.432,2},	--Wildspear Ritual Stone
{.556,.571,3},	--Cinder-Heart Ritual Stone
{.665,.701,4}},--Shadowfeather Ritual Stone
[2964]={ --A friend in deed -
{.380,.690},{.669,.639},{.803,.657},{.437,.617},{.382,.522},{.387,.248},{.373,.439},{.600,.463},{.370,.648},
}},

--Instrumental Triumph
nchuthnkarst_base={
[2669]={{.859,.555,2}}},--Lute 156666
shadowgreen_upper_base={
[2669]={{.863,.495,4}}},--Tenderclaw 156798
dragonhome_base={
[2669]={{.663,.706,5}}},--Shadow of Rahjin 156799
chillwinddepths_base={
[2669]={{.953,.497,6}}},--Lilytongue 156800
labyrinthian_base={
[2669]={{.602,.558,7}}},--Sky talker 156801
thescraps_base={
[2669]={{.602,.307,9}}},--Hightmourn Dizi 156803
blackreach_base={
[2669]={
{.586,.243,3},	--Chime of the Endless 156797
{.919,.455,13},	--Pan Flute of Morachellis 156807
{.502,.358,14},	--Reman War Drum 156808
{.275,.674,15}},	--Ateian Fife 160510
[2759]={--Mining Sample Collector
{.482,.781,1},--Kelbarn's Mining Samples	7373
{.073,.413,2},--Inguya's Mining Samples	7375
{.622,.303,3},--Reeh-La's Mining Samples	7377
{.896,.338,4},--Adanzda's Mining Samples	7385
{.418,.666,5}},--Ghamborz's Mining Samples	7379
},
westernskryim_base={
[2669]={	--Provided by Aquifolius
{.379,.505,8},	--Long Fire 156802
{.528,.225,10},	--Jarlsbane 156804
{.148,.496,11},	--King Thunder 156805
{.354,.285,12},	--Jahar Fuso'ja 156806
{.657,.591,16},	--Shiek-of-Silk 160511
{.674,.411,17},	--Kothringi Leviathan Bugle 160512
{.354,.664,18},	--Lodestone 160514
{.603,.667,19}},	--Dozzen Talharpa 160515
[70]={{.377,.513,106}},--Ysgramor's Chosen Face Marking
},
senchal_base={
[2534]={{.512,.83,9},{.549,.807,12}},
[2619]={{.529,.187,1}},
},
senchaloutlawrefuge_base={
[2534]={{.559,.668,9}}},
houseofembersoutside_base={
[2534]={{.502,.16,7}},
[2619]={{.783,.393,8}},
},
moonlitcove01_base={
[2534]={{.423,.847,3}},
[2619]={{.685,.613,2}}},
moonlitcove02_base={
[2534]={{.423,.847,3}},
[2619]={{.685,.613,2}}},
moonlitcove05_base={
[2534]={{.423,.847,3}},
[2619]={{.685,.613,2}}},
southernelsweyr_base={
[2534]={{.445,.359,1},{.187,.377,2},{.698,.744,4},{.375,.256,5},{.525,.216,6},{.514,.271,7},{.546,.594,8},{.5,.578,9},{.301,.684,10},{.419,.463,11},{.507,.575,12}},
[2619]={{.504,.452,1},{.152,.609,2},{.214,.482,3},{.544,.189,4},{.216,.302,5},{.731,.733,6},{.473,.727,7},{.536,.285,8},{.296,.691,9},{.42,.225,10}},
[2621]={{.342,.296,1},{.183,.651,2},{.573,.527,3},{.544,.249,4}},
[2620]={{.319,.46}},
},
--elsweyr={[872]={{.572,.262,0},{.28,.738,0},}},	--M'aiq
orcrest_base={
[2463]={{.326,.408,11}}},
orcrest2_base={
[2463]={{.323,.412,11}}},
rimmennecropolis_base={
[2463]={{.084,.715,3}}},
elsweyr_base={
[2463]={{.384,.216,2},{.703,.378,3},{.8,.343,4},{.444,.252,5},{.288,.4,6},{.332,.344,7},{.297,.72,8},{.642,.375,9},{.487,.395,10},{.483,.484,11},{.605,.486,12},{.337,.567,13},{.63,.592,14},{.59,.692,15},{.2,.6,16}}},
abodeofignominy_base={
[2463]={{.689,.28,2}}},
orcrest_base={
[2463]={{.327,.409,11}}},
thetangle_base={
[2463]={{.442,.521,14}}},
rimmennecropolis_base={
[2463]={{.085,.716,3}}},
predatorrise_base={
[2463]={{.592,.38,6}}},
murkmire_base={
[2320]={
{.391,.557,1},--Vakka Tablet (Swallows-the-Sun)
{.753,.347,2},--Xeech Tablet
{.544,.271,3},--Sisei Tablet
{.541,.787,4},--Hist-Deek Tablet
{.349,.256,5},--Hist-Dooka Tablet
{.266,.583,6},--Hist-Tsoko Tablet
{.878,.802,7},--Thtithil-Gah Tablet
{.66,.67,8},--Thtithil Tablet
{.704,.34,9},--Nushmeeko Tablet
{.147,.303,10},--Shaja-Nushmeeko Tablet
{.461,.419,11},--Saxhleel Tablet (Roots-That-Stumble)
{.722,.279,12}},--Xulomaht Tablet (Break-Like-Decat)
[2341]={{.745,.291,1},{.395,.304,2},{.77,.726,3},{.755,.554,4},{.191,.436,5},},
[2355]={{.855,.605},{.703,.603,2},{.275,.438,3}},
[2330]={{.318,.514},{.426,.597},{.4,.428},{.518,.424},{.65,.629},{.631,.717},{.499,.633},{.352,.382},{.704,.458},{.418,.404}},
[2358]={{.327,.373},{.75,.646},{.92,.802},{.741,.45},{.578,.598},{.382,.527},{.442,.464}},
[2357]={{.864,.635,1},{.556,.306,2},{.444,.501,3},{.219,.631,4}},
},
deadwatervillage_base={
[2341]={{.289,.811,5}}},
echoinghollow_base={
[2320]={{.772,.742,5}}},--Hist-Dooka Tablet
withervault_base={
[2320]={{.291,.299,9}}},--Nushmeeko Tablet
lilmothcity_base={
[2320]={{.793,.556,7}},--Thtithil-Gah Tablet
[2341]={{.39,.272,3}},
[2358]={{.951,.558,3}}},
brightthroatvillage_base={
[2341]={{.749,.497,4}}},
teethofsithis02b_base={
[2357]={{.603,.327,6}}},
ui_map_tsofeercavern01={
[2357]={{.624,.394,5}}},
vivecstolms03_base={
[1824]={{.748,.351,35}}},
viviccity_base={
[1824]={{.215,.447,10},{.570,.444,35}},
[1827]={{.481,.579,2},{.522,.538,3},{.501,.679,4}},
},
balmora_base={
[1824]={{.613,.510,36},{.232,.190,25}},
},
sadrithmora_base={
[1824]={{.696,.477,7}}},
vvardenfell_base={
[1824]={{.303,.360,31},{.254,.506,13},{.556,.754,22},{.484,.735,32},{.562,.772,6},{.376,.716,33},{.516,.785,11},{.600,.773,4},{.777,.908,5},{.766,.764,28},{.641,.468,14},{.436,.724,21},{.321,.712,12},{.792,.760,18},{.832,.712,20},{.863,.699,29},{.890,.578,27},{.768,.475,19},{.686,.417,34},{.405,.828,1},{.689,.293,8},{.727,.278,17},{.361,.237,15},{.232,.293,3},{.197,.361,2},{.267,.545,30},{.409,.536,16},{.472,.879,10},{.737,.378,9},{.565,.816,24},{.511,.652,23},{.657,.617,26},{.871,.507,7},{.364,.621,25},{.534,.878,35},{.400,.652,36}},
[1712]={{.245,.251,1},{.163,.313,2},{.246,.322,3},{.291,.441,4},{.292,.501,5},{.363,.593,6},{.328,.612,7},{.362,.665,8},{.297,.739,9},{.387,.753,10},{.363,.808,11},{.478,.687,12},{.483,.805,13},{.605,.638,14},{.634,.773,15},{.650,.809,16},{.697,.773,17},{.737,.806,18},{.773,.925,19},{.863,.742,20},{.709,.628,21},{.842,.652,22},{.617,.576,23},{.726,.581,24},{.858,.610,25},{.674,.453,26},{.826,.478,27},{.647,.354,28},{.630,.295,29},{.611,.259,30}},
[1827]={{.473,.704,1},{.198,.363,5},{.198,.398,6},{.686,.713,7}},
},
abahslanding_base={
[1349]={{.338,.884,5},{.338,.549,2},{.369,.369,3},{.463,.742,7},{.518,.288,6},{.531,.582,1},{.570,.312,4}},
[1383]={{.538,.410,1382,1}}
},
alikr_base={
[27]={{.513,.394,2},{.105,.517,2},{.323,.557,2},{.377,.627,2},{.391,.693,2},{.433,.692,2},{.475,.594,2},{.514,.419,2},{.528,.470,2},{.533,.529,2},{.569,.613,2},{.59,.343,2},{.701,.398,2},{.709,.515,2},{.757,.486,2},{.426,.631,2}},
[873]={{.148,.482},{.289,.546},{.660,.520},{.783,.428},{.550,.580}},
[704]={{.246,.460,10}},
[1383]={{.251,.458,1380,4}},
[872]={{.442,.473,17},{.478,.381,17},{.833,.581,17}},
},
arenthia_base={
[873]={{.152,.535}}},
argentmine2_base={
[1250]={{.802,.604,14}}},
auridon_base={
[27]={{.538,.598,2},{.318,.398,2},{.566,.84,2},{.212,.260,2},{.358,.271,2},{.410,.681,2},{.417,.184,2},{.522,.418,2},{.525,.801,2},{.575,.333,2},{.583,.433,2},{.615,.843,2},{.559,.464,2}},
[873]={{.330,.392},{.363,.228},{.412,.213},{.522,.674},{.565,.447},{.569,.764},{.585,.538}},
[872]={{.421,.333,2},{.434,.510,2},{.550,.790,2},{.706,.767,2}},
[704]={{.601,.944,3}},
[1383]={{.707,.509,1379,1}},
[33]={{.648,.834,4621}},-- Farm Aflame
},
balfoyen_base={
[872]={{.242,.673,7},{.382,.641,7}}},
bangkorai_base={
[27]={{.203,.348,2},{.279,.874,2},{.292,.712,2},{.328,.552,2},{.329,.650,2},{.345,.759,2},{.353,.85,2},{.364,.404,2},{.375,.255,2},{.450,.211,2},{.461,.828,2},{.488,.154,2},{.490,.498,2},{.494,.4,2},{.518,.526,2},{.588,.118,2},{.667,.202,2}},
[1383]={{.391,.347,1380,5}},
[872]={{.310,.712,18},{.573,.218,18},{.604,.531,18},{.671,.680,18}},
[873]={{.343,.747},{.672,.220},{.478,.517},{.656,.685}},
[704]={{.399,.340,13}},
},
betnihk_base={
[872]={{.286,.277,13},{.537,.647,13}}},
coldharbour_base={
[872]={{.439,.751,19},{.468,.407,19},{.554,.408,19},{.682,.644,19}},
[704]={{.507,.700,16}}
},
coldperchcavern_base={
[1250]={{.159,.701,15}}},
daggerfall_base={
[1383]={{.302,.514,1380,1}},
[704]={{.508,.293,1}},
},
davonswatch_base={
[873]={{.655,.782}},
[704]={{.798,.480,2}},
},
deshaan_base={
[27]={{.227,.609,2},{.131,.466,2},{.626,.547,2},{.233,.499,2},{.228,.609,2},{.551,.463,2},{.449,.405,2},{.823,.391,2},{.118,.517,2},{.259,.544,2},{.132,.504,2},{.79,.545,2},{.634,.532,2},{.602,.49,2},{.164,.381,2},{.517,.464,2},{.674,.635,2},{.829,.447,2},{.776,.582,2},{.749,.612,2}},--Dark Fissures	Provided by art1ink
[1383]={{.454,.524,1381,2}},
[872]={{.570,.502,9},{.679,.544,9},{.908,.547,9},{.413,.398,9}},
[873]={{.158,.391},{.227,.511},{.384,.604},{.720,.406},{.803,.530}},
[704]={{.410,.556,5}},
},
eastmarch_base={
[27]={{.625,.596,2},{.358,.3136,2},{.309,.573,2},{.524,.316,2},{.52,.364,2},{.555,.24,2},{.387,.38,2},{.358,.313,2},{.424,.316,2},{.725,.649,2},{.644,.643,2},{.21,.599,2},{.228,.633,2},{.536,.616,2},{.588,.579,2}},
[872]={{.417,.655,11},{.553,.229,11},{.575,.513,11}},
[873]={{.492,.348},{.512,.496},{.613,.618},{.333,.570},{.416,.331}},
[1383]={{.497,.285,1381,4}},
[704]={{.508,.293,11}},
},
eldenrootgroundfloor_base={
[873]={{.222,.870}},
[1383]={{.374,.809,1379,2}},
[704]={{.558,.681,6}},
[716]={{.725,.772,1}},
},
evermore_base={
[1383]={{.383,.434,1380,5}},
[704]={{.428,.393,13}},
},
fortamol_base={
[27]={{.748,.039,2},{.088,.528,2}},
[873]={{.947,-.004}},
},
glenumbra_base={
[27]={{.638,.385,2},{.738,.293,2},{.717,.145,2},{.404,.558,2},{.224,.522,2},{.310,.653,2},{.327,.335,2},{.358,.708,2},{.376,.793,2},{.406,.521,2},{.421,.370,2},{.506,.727,2},{.539,.646,2},{.550,.216,2},{.619,.222,2},{.782,.334,2}},
[1383]={{.238,.769,1380,1}},
[872]={{.256,.466,14},{.780,.394,14},{.364,.847,14},{.573,.322,14}},
[704]={{.280,.723,1}},
[873]={{.361,.368},{.362,.744},{.460,.618},{.576,.374},{.635,.487},{.761,.245}},
[33]={{.663,.301,4620}}, -- Vampire Hunt
},
grahtwood_base={
[27]={{.242,.183,2},{.331,.533,2},{.367,.256,2},{.403,.685,2},{.352,.523,2},{.425,.255,2},{.454,.792,2},{.501,.361,2},{.576,.748,2},{.591,.334,2},{.595,.284,2},{.661,.682,2},{.711,.543,2},{.466,.399,2}},--Dark Fissures
[1383]={{.537,.566,1379,2}},
[873]={{.253,.167},{.329,.392},{.504,.580},{.597,.261},{.653,.619}},
[872]={{.278,.334,3},{.411,.252,3},{.451,.251,3},{.657,.696,3}},
[716]={{.316,.229,1},{.686,.644,1},{.531,.718,1},{.614,.558,1},{.650,.723,1},{.581,.325,1},{.589,.402,1}},
[704]={{.577,.538,6}},
},
greenshade_base={
[27]={{.267,.165,2},{.355,.671,2},{.358,.178,2},{.435,.275,2},{.444,.71,2},{.451,.419,2},{.472,.295,2},{.584,.653,2},{.621,.901,2},{.633,.658,2},{.665,.750,2}},
[872]={{.124,.527,4},{.628,.885,4},{.632,.344,4}},
[873]={{.203,.645},{.289,.671},{.382,.496},{.412,.248},{.625,.346},{.652,.810}},
[1383]={{.669,.503,1379,3}},
[704]={{.704,.508,9}},
},
hallinsstand_base={
[872]={{.715,.317,1}},[873]={{.869,.475}}},
hewsbane_base={
[1349]={{.598,.572,5},{.599,.453,2},{.610,.389,3},{.643,.522,7},{.663,.361,6},{.667,.465,1},{.681,.369,4}},
[1383]={{.669,.404,1382,1}},
},
hollowcity_base={
[704]={{.612,.673,16}}},
honorsrestleft_base={
[1250]={{.100,.475,9}}},
khenarthisroost_base={
[872]={{.332,.306,1},{.814,.483,1}}},
kozanset_base={
[873]={{.726,.268}}},
kragenmoor_base={
[1383]={{.688,.465,1381,1}}},
malabaltor_base={
[27]={{.385,.616,2},{.277,.610,2},{.278,.476,2},{.351,.574,2},{.358,.389,2},{.519,.671,2},{.587,.710,2},{.623,.864,2},{.637,.684,2},{.727,.357,2},{.792,.235,2},{.804,.282,2},{.811,.253,2}},
[704]={{.083,.582,12}},
[1383]={{.094,.486,1379,4}},
[872]={{.192,.587,5},{.436,.586,5},{.617,.242,5},{.802,.506,5}},
[873]={{.568,.660},{.582,.407},{.845,.260},{.657,.805},{.306,.569}},
},
marbruk_base={
[1383]={{.273,.324,1379,3}},
[704]={{.505,.356,9}}},
mournhold_base={
[704]={{.328,.695,5}},
[1383]={{.550,.549,1381,2}}},
nimalten_base={
[873]={{.304,.702}}},
northpoint_base={
[872]={{.856,.877,1}}},
orsinium_base={
[1316]={{.015,.398,1}},
[1250]={{.369,.626,11},{.369,.626,12},{.825,.345,19}}
},
rawlkha_base={
[704]={{.620,.289,15}},
[1383]={{.698,.364,1379,5}}},
reapersmarch_base={
[27]={{.259,.326,2},{.774,.299,2},{.727,.149,2},{.419,.64,2},{.461,.793,2},{.320,.756,2},{.377,.634,2},{.411,.573,2},{.39,.491,2},{.317,.343,2},{.474,.279,2},{.374,.230,2},{.652,.433,2},{.718,.286,2},{.729,.234,2}},--Dark Fissures
[873]={{.333,.748},{.507,.157},{.518,.601},{.741,.291},{.770,.216}},
[872]={{.369,.731,6},{.372,.244,6},{.509,.341,6},{.484,.467,6}},
[704]={{.477,.523,7}},
[1383]={{.487,.532,1379,5}},
},
riften_base={
[704]={{.541,.477,14}},
[1383]={{.548,.853,1381,5}}},
rivenspire_base={
[27]={{.496,.621,2},{.196,.634,2},{.331,.634,2},{.348,.533,2},{.423,.628,2},{.439,.697,2},{.527,.246,2},{.577,.502,2},{.609,.2,2},{.615,.591,2},{.625,.491,2},{.645,.471,2},{.647,.660,2},{.670,.672,2},{.718,.198,2},{.718,.331,2},{.750,.298,2},{.832,.32,2}},
[704]={{.421,.578,15}},
[1383]={{.467,.589,1380,3}},
[872]={{.480,.709,16},{.503,.242,16},{.601,.631,16},{.850,.272,16}},
[873]={{.616,.620},{.617,.187},{.714,.181},{.427,.600},{.502,.680}},
},
sentinel_base={
[704]={{.383,.499,10}},
[1383]={{.405,.492,1380,4}},
[873]={{.589,.919}}},
shadowfen_base={
[27]={{.196,.623,2},{.129,.699,2},{.58,.304,2},{.261,.810,2},{.382,.226,2},{.395,.827,2},{.602,.256,2},{.607,.485,2},{.700,.811,2}},
[872]={{.127,.722,10},{.333,.166,10},{.618,.703,10},{.803,.640,10}},
[873]={{.346,.594},{.382,.363},{.626,.461},{.683,.724},{.570,.634}},
[704]={{.428,.239,8}},
[1383]={{.459,.266,1381,3}},
},
shornhelm_base={
[704]={{.454,.648,7}},
[1383]={{.750,.717,1380,3}}},
skywatch_base={
[1383]={{.639,.495,1379,1}}},
stonefalls_base={
[27]={{.121,.442,2},{.163,.560,2},{.211,.190,2},{.301,.651,2},{.341,.682,2},{.352,.548,2},{.377,.729,2},{.428,.561,2},{.439,.746,2},{.475,.605,2},{.482,.712,2},{.719,.613,2},{.761,.369,2},{.795,.427,2},{.812,.380,2}},
[873]={{.119,.452},{.325,.639},{.447,.559},{.581,.576},{.661,.613},{.891,.400}},
[1383]={{.254,.626,1381,1}},
[872]={{.394,.462,8},{.484,.723,8},{.491,.620,8},{.946,.432,8}},
[704]={{.918,.339,2}},
[33]={{.367,.439,4622}}, -- Safely Delivered
},
stormhaven_base={
[27]={{.803,.496,2},{.719,.53,2},{.408,.499,2},{.252,.283,2},{.475,.594,2},{.722,.426,2},{.579,.45,2},{.481,.397,2},{.705,.477,2},{.856,.486,2},{.353,.575,2},{.364,.384,2},{.376,.562,2},{.220,.522,2},{.272,.441,2},{.226,.283,2}},
[873]={{.221,.252},{.718,.470},{.851,.495},{.372,.573},{.422,.427}},
[872]={{.327,.674,15},{.412,.378,15},{.636,.606,15},{.880,.469,15}},
[704]={{.486,.600,4}},
[1383]={{.577,.598,1380,2}},
},
stormhold_base={
[704]={{.340,.284,8}},
[1383]={{.539,.455,1381,3}}},
therift_base={
[27]={{.49,.583,2},{.698,.601,2},{.36,.436,2},{.617,.59,2},{.571,.292,2},{.085,.309,2},{.161,.272,2},{.345,.357,2},{.542,.307,2},{.657,.369,2},{.532,.613,2},{.740,.630,2},{.768,.686,2},{.158,.401,2},{.138,.469,2},{.502,.538,2}},
[873]={{.145,.366},{.207,.429},{.350,.474},{.508,.566},{.595,.332}},
[872]={{.478,.465,12},{.493,.360,12},{.712,.671,12},{.740,.632,12}},
[704]={{.682,.486,14}},
[1383]={{.683,.539,1381,5}},
},
thukozods_base={
[1250]={{.262,.511,13}},
},
velynharbor_base={
[704]={{.336,.813,12}},
[1383]={{.383,.395,1379,4}}},
vulkhelguard_base={
[704]={{.390,.651,3}}},
wayrest_base={
[704]={{.128,.496,4}},
[1383]={{.586,.489,1380,2}}},
windhelm_base={
[27]={{.709,.702,2},{.829,.096,2}},
[1383]={{.515,.476,1381,4}},
[704]={{.595,.538,11}},
},
woodhearth_base={
[873]={{.648,.534}}},
oldorsiniummap07_base={
[1250]={{.718,.585,17}},
},
wrothgar_base={
[1247]={{.713,.307,1},{.722,.325,1},{.161,.748,1},{.207,.694,1},{.250,.833,1},{.305,.821,1},{.326,.674,1},{.381,.574,1},{.401,.531,1},{.451,.646,1},{.487,.738,1},{.521,.531,1},{.523,.409,1},{.638,.319,1}},
[1316]={{.543,.663,1},{.611,.605,1},{.476,.660,1},{.351,.787,1},{.378,.653,1},{.245,.783,1},{.142,.775,1},{.701,.532,1},{.704,.361,1}},
[1250]={{.605,.646,10},{.424,.630,1},{.436,.838,5},{.168,.659,17},{.193,.682,2},{.633,.430,7},{.541,.585,14},{.337,.839,18},{.282,.840,9},{.295,.739,13},{.083,.775,6},{.105,.779,4},{.724,.241,3},{.733,.281,20},{.766,.594,19},{.804,.603,15},{.849,.427,8},{.883,.479,16}},
},
summerset_base={
[2099]={{.204,.626,1},{.357,.567,2},{.344,.463,3},{.397,.476,4},{.425,.452,5},{.441,.427,6},{.472,.401,7},{.394,.359,8},{.301,.358,9},{.254,.283,10},{.186,.334,11},{.497,.216,12},{.567,.259,13},{.649,.395,14},{.617,.468,15},{.656,.559,16},{.738,.678,17},{.565,.648,18},{.44,.731,19},{.555,.556,20}},
--Message in Bottle
[2211]={{.366,.4,1},{.689,.539,1},{.247,.547,1},{.346,.445,1},{.273,.427,1},{.272,.508,1},{.732,.74,1},{.454,.73,1}},
--A Book and its Cover
[2171]={{.328,.487,5},{.513,.217,5},{.561,.288,5},{.22,.389,5},{.544,.235,5},{.652,.604,5},{.446,.468,5},{.549,.364,5},{.297,.3,5},{.626,.532,5}},
[70]={{.397,.504,102,3}},--Alinor Allemande--Provided by remosito
},
shimmerene_base={
[2099]={{.578,.676,15}}},
--Undaunted Rescuer
vetcirtyash02_base={[1082]={{.455,.456,9},{.289,.805,11}}},
vetcirtyash03_base={[1082]={{.369,.47,2},{.741,.814,4},{.08,.5,7},{.08,.5,8},{.392,.344,10},{.506,.316,12}}},
vetcirtyash04_base={[1082]={{.576,.402,3},{.427,.321,5},{.427,.321,6}}},
--Precursor
yldzuun_base={
[1958]={{.806,.815,1}}},	--Left arm
jaggerjaw_base={
[1958]={{.393,.173,2}}},	--Right arm
avancheznel_base={
[1958]={{.55,.77,3}}},	--Left leg
santaki_base={
[1958]={{.724,.689,4}}},	--Right leg
lowerbthanuel_base={
[1958]={{.416,.444,5}}},	--Pelvis
aldunz_base={
[1958]={{.748,.779,6}}},	--Chestpiece
mzulft_base={
[1958]={{.124,.49,7}}},	--Spine
innerseaarmature_base={
[1958]={{.242,.626,8}}},	--Left hand
mzithumz_base={
[1958]={{.575,.48,9}}},	--Right hand
bthzark_base={
[1958]={{.204,.328,10}}},	--Dynamo
ccunderground_base={
[1958]={{.496,.191,11}}},	--Calculus
clockwork_base={
[27]={{.201,.534,4},{.366,.695,4},{.843,.682,4},{.536,.694,4},{.739,.557,4},{.731,.506,4},{.725,.464,4},{.746,.49,4},{.766,.501,4},{.78,.48,4},{.749,.678,4},{.156,.547,4}},--Shadow Fissures
[1958]={{.177,.596,12}},--Introspection
},
brassfortress_base={
[1958]={{.646,.649,13}}},	--Reason
bthanual_base={
[1958]={{.518,.464,14}}},	--Staff
}
end
--[[	Unwanted achievements
marchodsacrifices_base={{.76,.554},{.737,.5},{.759,.554}},	--Behemoth Sigil
southernelsweyr_base={	--Topal Corsair
{.278,.295,7212},	--[7212] Shoes
{.173,.623,7213},	--[7213] Gloves
},
--]]
--[[--Unwanted world events
elsweyr_base={{.484,.221},{.442,.671},{.23,.632},{.443,.671},{.669,.491},{.293,.623},{.421,.462},{.635,.265},{.445,.527}},
clockwork_base={{.634,.604,2047}},
--]]
local ZoneAchievement={
auridon=1,
grahtwood=2,
greenshade=3,
malabaltor=4,
reapersmarch=5,
stonefalls=6,
deshaan=7,
shadowfen=8,
eastmarch=9,
therift=10,
glenumbra=11,
stormhaven=12,
rivenspire=13,
alikr=14,
bangkorai=15,
}
local ZoneAchievementAll={
khenarthisroost=1,
auridon=2,
grahtwood=3,
greenshade=4,
malabaltor=5,
reapersmarch=6,
balfoyen=7,
stonefalls=8,
deshaan=9,
shadowfen=10,
eastmarch=11,
therift=12,
betnihk=13,
glenumbra=14,
stormhaven=15,
rivenspire=16,
alikr=17,
bangkorai=18,
coldharbour=19,
}
local AchievementItems={[1712]={},[1250]={},[2099]={},[1958]={},[2320]={},[2463]={},[2534]={},[2669]={},[2759]={}}
local PinManager,CompassPinManager
local UpdatingMapPin,UpdatingCompassPin,PinId={},{},{}
local SavedVars,DefaultVars={},{[1]=true,[2]=true,[3]=true,[4]=false,[5]=true,[6]=false,[7]=true,[8]=true,[9]=false,[10]=false,[11]=false,[12]=false,[13]=false,[14]=false,[15]=false,[16]=false,[17]=false,[18]=false,[19]=false,[21]=true,TimeBreachClosed={},Show={},ColorLore=false,AllFish=false}
local SavedGlobal,DefaultGlobal={},{pinsize=20}
local ChestsRange,ChestsLooted,LastZone,LastAchivement,PsijicSkillLine=.08,0,0,0,4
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
local IsChest={["Chest"]=true,["Truhe^f"]=true,["coffre^m"]=true,["Сундук"]=true,["宝箱"]=true}
local IsTimeBreach={["Time Breach"]=true,["Zeitriss^m"]=true,["Rupture temporelle^f"]=true,["Временная брешь"]=true,["時の裂け目"]=true}
local IsThievesTrove={["Thieves Trove"]=true,["Diebesgut^ns"]=true,["trésor des voleurs^m"]=true,["Воровской клад"]=true,["盗賊の宝"]=true}
local PsijicMap={[6551]=1,[6581]=2,[6584]=3,[6622]=4,[6598]=5,[6588]=6,[6620]=7,[6601]=8,[6604]=9,[6638]=10}

local FishIcon={
	[1]="/esoui/art/icons/crafting_slaughterfish.dds",	--Foul
	[2]="/esoui/art/icons/crafting_fishing_river_betty.dds",	--River
	[3]="/esoui/art/icons/crafting_fishing_merringar.dds",	--Salt
	[4]="/esoui/art/icons/crafting_fishing_perch.dds"	--Lake
	}
local FishingNodes
local function Load_FishingNodes()
FishingNodes={
alcairecastle_base={{.552,.523,4},{.675,.656,2},{.74,.725,2},{.836,.796,2}},
aldcroft_base={{.368,.229,2},{.432,.544,4},{.622,.114,2},{.722,.792,3},{.723,.609,3},{.805,.475,3}},
alikr_base={{.098,.519,3},{.112,.469,3},{.112,.476,3},{.125,.469,3},{.126,.493,3},{.137,.48,3},{.174,.455,3},{.176,.445,3},{.184,.437,3},{.191,.434,3},{.197,.434,3},{.198,.442,3},{.213,.445,3},{.216,.407,3},{.22,.444,3},{.229,.442,3},{.231,.404,3},{.249,.389,3},{.263,.388,3},{.274,.361,3},{.282,.393,3},{.302,.409,3},{.319,.421,3},{.328,.387,3},{.329,.415,3},{.33,.387,3},{.334,.377,3},{.338,.445,4},{.343,.401,3},{.364,.394,3},{.404,.637,4},{.404,.629,4},{.408,.631,4},{.42,.622,4},{.424,.618,4},{.429,.533,1},{.43,.577,4},{.445,.515,1},{.445,.544,1},{.497,.346,3},{.529,.345,3},{.572,.28,3},{.597,.272,3},{.61,.604,1},{.622,.615,1},{.744,.571,1},{.856,.557,1},{.865,.547,1}},
anvilcity_base={{.688,.281,4},{.717,.262,4},{.762,.29,4},{.745,.294,4},{.711,.265,4}},
arenthia_base={{.23,.593,1},{.22,.676,2},{.332,.234,1},{.44,.217,2},{.488,.205,2},{.519,.219,2},{.583,.256,2},{.68,.272,2},{.904,.264,2}},
artaeum_base={{.520,.481,3},{.498,.321,3},{.735,.467,3},{.726,.309,3},{.469,.339,3},{.373,.406,3},{.383,.399,3},{.448,.348,3},{.482,.327,3},{.73,.337,3},{.746,.42,3},{.746,.353,3},{.728,.527,3},{.735,.443,3},{.713,.508,3}},
auridon_base={{.455,.36,2},{.42,.357,2},{.441,.321,4},{.612,.247,3},{.529,.297,4},{.527,.289,4},{.502,.22,2},{.184,.243,3},{.196,.271,3},{.214,.28,3},{.248,.245,2},{.262,.085,3},{.266,.124,3},{.273,.183,2},{.29,.238,2},{.299,.359,3},{.343,.215,4},{.359,.385,3},{.363,.307,2},{.363,.702,3},{.379,.31,2},{.394,.678,3},{.397,.643,3},{.411,.602,3},{.422,.761,3},{.422,.408,3},{.428,.566,3},{.435,.209,2},{.45,.346,2},{.453,.518,3},{.455,.184,2},{.455,.784,3},{.453,.34,4},{.458,.378,2},{.469,.15,2},{.472,.163,2},{.482,.644,4},{.489,.646,4},{.49,.809,3},{.494,.409,2},{.494,.202,2},{.5,.875,3},{.505,.226,2},{.521,.923,3},{.538,.836,4},{.554,.292,4},{.555,.177,3},{.555,.301,4},{.576,.563,3},{.588,.813,4},{.588,.822,4},{.592,.772,2},{.594,.956,3},{.595,.823,4},{.596,.954,3},{.596,.779,2},{.622,.955,3},{.628,.776,4},{.637,.943,3},{.639,.77,4},{.651,.771,4},{.655,.339,3},{.656,.323,3},{.657,.938,3},{.674,.566,3},{.679,.968,3},{.679,.702,3},{.69,.96,3},{.787,.481,3},{.823,.472,3},{.84,.552,3}},
ava_whole={
{.166,.399,1},{.319,.529,1},{.319,.526,1},{.321,.530,1},{.321,.528,1},{.323,.526,1},{.395,.377,1},{.396,.380,1},{.397,.391,1},{.397,.362,1},{.398,.388,1},{.400,.359,1},{.402,.397,1},{.403,.401,1},{.408,.440,1},{.409,.448,1},{.409,.476,1},{.409,.436,1},{.410,.482,1},{.410,.352,1},{.411,.443,1},{.411,.408,1},{.411,.487,1},{.412,.474,1},{.413,.352,1},{.414,.494,1},{.415,.424,1},{.417,.430,1},{.417,.498,1},{.423,.346,1},{.427,.506,1},{.433,.519,1},{.435,.348,1},{.447,.348,1},{.456,.521,1},{.460,.341,1},{.463,.341,1},{.477,.337,1},{.478,.519,1},{.483,.338,1},{.490,.581,1},{.497,.344,1},{.500,.341,1},{.501,.537,1},{.501,.339,1},{.503,.551,1},{.504,.559,1},{.507,.338,1},{.508,.547,1},{.510,.562,1},{.518,.338,1},{.519,.539,1},{.530,.334,1},{.532,.535,1},{.537,.534,1},{.539,.615,1},{.567,.434,1},{.568,.410,1},{.569,.418,1},{.569,.473,1},{.572,.531,1},{.573,.531,1},{.584,.379,1},{.724,.496,1},{.797,.532,1},
{.126,.383,2},{.132,.383,2},{.139,.330,2},{.140,.389,2},{.142,.405,2},{.144,.397,2},{.152,.401,2},{.169,.401,2},{.176,.405,2},{.177,.411,2},{.250,.304,2},{.374,.721,2},{.457,.766,2},{.495,.568,2},{.495,.575,2},{.505,.828,2},{.509,.827,2},{.513,.826,2},{.544,.814,2},{.545,.809,2},{.545,.807,2},{.552,.803,2},{.559,.800,2},{.564,.798,2},{.575,.796,2},{.589,.794,2},{.598,.795,2},{.732,.502,2},{.734,.507,2},{.739,.512,2},{.743,.516,2},{.755,.522,2},{.765,.528,2},{.772,.528,2},{.774,.530,2},{.787,.533,2},{.802,.526,2},{.806,.508,2},{.806,.496,2},{.808,.540,2},{.817,.487,2},{.820,.471,2},
{.607,.797,3},{.613,.796,3},{.675,.764,3},{.675,.759,3},{.688,.710,3},{.691,.710,3},
{.217,.507,4},{.249,.309,4},{.256,.285,4},{.271,.699,4},{.274,.698,4},{.276,.703,4},{.276,.701,4},{.299,.180,4},{.300,.182,4},{.305,.194,4},{.308,.169,4},{.311,.174,4},{.314,.781,4},{.314,.183,4},{.316,.189,4},{.321,.191,4},{.321,.178,4},{.322,.528,4},{.324,.782,4},{.333,.796,4},{.335,.791,4},{.362,.738,4},{.364,.735,4},{.367,.723,4},{.369,.718,4},{.369,.740,4},{.370,.719,4},{.371,.731,4},{.371,.739,4},{.382,.713,4},{.389,.705,4},{.390,.705,4},{.416,.728,4},{.417,.731,4},{.439,.768,4},{.442,.770,4},{.444,.762,4},{.459,.760,4},{.461,.763,4},{.505,.542,4},{.515,.540,4},{.536,.639,4},{.541,.642,4},{.542,.817,4},{.543,.532,4},{.551,.531,4},{.577,.493,4},{.579,.498,4},{.609,.473,4},{.613,.481,4},{.614,.801,4},{.626,.651,4},{.629,.679,4},{.630,.652,4},{.631,.683,4},{.632,.798,4},{.634,.684,4},{.644,.800,4},{.654,.795,4},{.716,.483,4},{.717,.485,4},{.718,.499,4},{.718,.492,4},{.719,.478,4},{.721,.479,4},{.726,.497,4},{.727,.489,4},{.728,.492,4},{.742,.409,4},{.745,.413,4},{.746,.409,4},{.767,.648,4},{.771,.645,4},{.773,.635,4},{.775,.628,4},{.775,.379,4},{.778,.624,4},{.780,.416,4},{.783,.617,4},{.789,.608,4},{.791,.615,4},{.798,.597,4},{.799,.529,4},{.800,.539,4},{.802,.601,4},{.803,.517,4},{.806,.581,4},{.807,.595,4},{.808,.579,4},{.810,.464,4},{.811,.456,4},{.811,.595,4},{.815,.585,4},{.816,.545,4},{.816,.568,4},{.816,.573,4},{.818,.552,4},{.820,.561,4},{.822,.543,4},{.822,.587,4},{.824,.555,4},{.829,.591,4},{.830,.588,4},{.834,.591,4}},
baandaritradingpost_base={{.478,.107,2}},
balfoyen_base={{.765,.57,3},{.777,.585,3}},
bangkorai_base={{.238,.535,3},{.252,.676,4},{.256,.665,4},{.268,.503,3},{.269,.652,4},{.28,.483,3},{.281,.661,1},{.288,.77,4},{.292,.664,4},{.294,.741,4},{.296,.763,4},{.299,.818,4},{.3,.773,4},{.312,.698,4},{.317,.657,4},{.323,.464,3},{.324,.681,4},{.335,.418,3},{.336,.619,4},{.337,.716,4},{.34,.664,4},{.34,.637,4},{.351,.707,4},{.352,.368,3},{.353,.727,4},{.357,.582,2},{.358,.632,4},{.359,.745,4},{.363,.412,3},{.364,.6,2},{.37,.564,2},{.371,.555,2},{.371,.393,3},{.372,.354,3},{.375,.278,3},{.377,.321,3},{.38,.521,2},{.386,.534,2},{.389,.549,2},{.417,.263,3},{.444,.222,3},{.447,.279,3},{.468,.184,3},{.478,.223,3},{.538,.18,3},{.552,.352,4},{.559,.209,3},{.562,.385,4},{.567,.354,4},{.568,.175,3},{.571,.075,3},{.576,.437,4},{.583,.413,4},{.605,.232,2},{.605,.468,4},{.61,.215,3},{.612,.399,4},{.619,.253,2},{.622,.269,2},{.624,.293,2},{.626,.473,1},{.628,.435,4},{.636,.322,2},{.639,.389,4},{.639,.36,4},{.642,.46,4},{.644,.403,4},{.645,.482,4},{.653,.494,1},{.659,.203,3},{.664,.484,2},{.666,.343,4},{.674,.486,2},{.683,.359,2},{.695,.488,2}},
belkarth_base={{.33,.82,4},{.331,.101,2},{.34,.196,2},{.356,.049,2},{.396,.255,2},{.401,.347,2},{.403,.43,2},{.425,.214,2},{.446,.801,4},{.474,.856,4},{.478,.169,2},{.49,.52,2},{.523,.135,2},{.529,.74,2},{.53,.776,4},{.531,.592,2},{.536,.69,2},{.623,.936,4},{.645,1.0396,4},{.689,.995,4},{.714,.876,4},{.835,.897,4}},
betnihk_base={{.2,.42,3},{.7,.754,3},{.717,.737,3},{.798,.398,3},{.562,.587,3},{.565,.865,3},{.722,.662,3},{.718,.618,3},{.542,.607,3},{.393,.823,3},{.601,.366,3},{.604,.566,3},{.693,.397,3},{.724,.408,3},{.623,.377,3},{.177,.532,3},{.18,.631,3},{.181,.591,3},{.226,.356,3},{.226,.716,3},{.26,.752,3},{.263,.299,3},{.307,.774,3},{.333,.789,3},{.497,.861,3},{.541,.607,4},{.543,.738,4},{.548,.303,2},{.562,.587,4},{.57,.313,2},{.609,.501,3},{.619,.479,3},{.623,.375,4},{.722,.58,3}},
blackreach_base={{.876,.304,1},{.87,.261,1},{.903,.263,1},{.853,.29,1},{.831,.352,1},{.84,.381,2},{.598,.385,2},{.758,.371,2},{.729,.402,2},{.602,.341,2},{.798,.528,2},{.794,.53,2},{.779,.569,2},{.76,.601,2},{.748,.662,2},{.76,.718,4},{.634,.789,4},{.614,.776,4},{.48,.734,4},{.46,.74,4},{.433,.755,4},{.344,.759,4},{.327,.749,4},{.495,.777,1},{.151,.709,1},{.246,.575,1},{.211,.557,1},{.197,.553,1},{.185,.511,1},{.305,.423,1},{.205,.386,1},{.194,.387,1},{.094,.388,1},{.081,.451,1},{.09,.5,1}},
blackwood_base={
{.508,.686,1},{.575,.803,1},{.558,.818,1},{.653,.76,1},{.664,.756,1},{.653,.729,1},{.633,.786,1},{.693,.85,1},{.688,.869,1},{.794,.85,1},{.795,.865,1},{.763,.861,1},{.689,.904,1},{.673,.907,1},{.749,.861,1},{.738,.846,1},{.731,.828,1},{.759,.821,1},{.77,.826,1},{.787,.831,1},{.785,.811,1},{.727,.782,1},{.694,.782,1},{.688,.808,1},{.704,.817,1},{.667,.843,1},{.694,.836,1},{.712,.846,1},{.683,.827,1},{.686,.487,1},{.697,.509,1},{.704,.494,1},{.693,.485,1},{.713,.509,1},{.729,.497,1},{.75,.507,1},{.721,.522,1},{.721,.555,1},{.735,.511,1},
{.5,.247,2},{.408,.068,2},{.396,.081,2},{.395,.091,2},{.35,.126,2},{.324,.16,2},{.323,.175,2},{.249,.308,2},{.239,.316,2},{.422,.120,2},{.427,.166,2},{.421,.142,2},{.452,.176,2},{.463,.183,2},{.47,.212,2},{.524,.269,2},{.515,.265,2},{.455,.380,2},{.464,.443,2},{.515,.488,2},{.544,.139,2},{.719,.322,2},{.533,.138,2},{.509,.145,2},{.498,.183,2},{.523,.211,2},{.501,.196,2},{.558,.255,2},{.53,.231,2},{.576,.348,2},{.558,.257,2},{.611,.312,2},{.6,.296,2},{.572,.278,2},{.605,.338,2},{.537,.401,2},{.557,.353,2},{.536,.367,2},{.529,.423,2},{.827,.847,2},{.82,.685,2},{.83,.709,2},{.818,.838,2},{.258,.290,2},{.305,.209,2},{.311,.229,2},{.339,.134,2},{.376,.12,2},{.381,.111,2},{.681,.197,2},{.7,.190,2},{.701,.219,2},{.704,.241,2},{.735,.321,2},{.767,.327,2},{.772,.346,2},{.785,.365,2},{.771,.365,2},{.718,.351,2},{.749,.337,2},{.747,.365,2},{.765,.419,2},
{.250,.530,3},{.294,.528,3},{.295,.515,3},{.285,.495,3},{.287,.483,3},{.234,.337,3},{.275,.51,3},{.223,.335,3},{.219,.373,3},{.217,.387,3},{.216,.425,3},{.243,.46,3},{.251,.481,3},{.237,.640,3},{.245,.614,3},{.243,.597,3},{.274,.585,3},{.287,.559,3},{.275,.498,3},{.27,.487,3},{.224,.437,3},{.626,.295,3},{.212,.399,3},{.22,.372,3},{.224,.349,3},{.282,.415,3},{.269,.386,3},{.261,.384,3},{.244,.378,3},{.235,.368,3},{.236,.345,3},{.282,.425,3},{.273,.637,3},{.287,.484,3},{.28,.619,3},{.474,.725,3},{.452,.711,3},{.434,.721,3},{.421,.743,3},{.416,.753,3},{.376,.751,3},{.375,.738,3},{.382,.730,3},{.288,.676,3},{.493,.765,3},{.484,.751,3},{.478,.737,3},{.501,.773,3},
{.642,.298,4},{.691,.351,4},{.665,.351,4},{.61,.271,4},{.607,.26,4},{.602,.512,4},{.618,.526,4},{.613,.544,4},{.602,.546,4},{.615,.568,4},{.579,.499,4},{.6,.482,4},{.174,.358,4},{.176,.360,4},{.498,.505,4},{.535,.475,4},{.523,.468,4},{.373,.522,4},{.366,.523,4},{.387,.449,4},{.373,.435,4},{.386,.431,4},{.386,.421,4},{.503,.447,4},{.515,.442,4},{.455,.549,4},{.453,.563,4},{.464,.584,4},{.477,.569,4},{.469,.538,4},{.454,.549,4},{.692,.413,4},{.687,.376,4},{.664,.398,4},{.659,.414,4},{.635,.446,4}},
bleakrock_base={{.31,.613,3},{.38,.826,3},{.41,.259,3},{.41,.259,3},{.74,.67,3},{.115,.525,3},{.143,.697,3},{.188,.594,3},{.194,.641,3},{.297,.152,3},{.299,.804,3},{.309,.672,3},{.333,.175,3},{.344,.758,3},{.384,.184,3},{.386,.688,3},{.394,.553,3},{.398,.849,3},{.400,.210,3},{.439,.632,3},{.444,.275,3},{.448,.911,3},{.449,.1,3},{.455,.23,3},{.472,.899,3},{.494,.887,3},{.498,.306,3},{.511,.584,3},{.515,.274,3},{.564,.074,3},{.565,.29,3},{.596,.232,3},{.614,.196,3},{.635,.218,3},{.697,.195,3},{.740,.670,3},{.766,.595,3},{.785,.614,3},{.792,.649,3},{.806,.251,3},{.812,.268,3},{.826,.277,3},{.837,.328,3},{.837,.328,3},{.924,.369,3}},
bleakrockvillage_base={{.314,.610,3},{.471,.614,3},{.299,.801,3},{.394,.552,3},{.509,.580,3}},
brightthroatvillage_base={{.206,.787,2},{.342,.81,2}},
clockwork_base={{.226,.470,1},{.475,.513,1},{.502,.514,1},{.557,.488,1},{.596,.502,1},{.841,.575,1},{.744,.612,1},{.788,.592,1},{.847,.636,1},{.796,.669,1},{.174,.494,1},{.344,.488,1},{.367,.487,1},{.489,.490,1},{.614,.508,1},{.784,.639,1},{.815,.721,1},{.840,.715,1},{.881,.710,1},{.900,.643,1},{.837,.664,1},{.429,.497,1},{.401,.495,1},{.301,.426,1},{.457,.499,1},{.641,.511,1}},
coldharbour_base={{.217,.621,1},{.224,.631,1},{.257,.674,1},{.262,.605,1},{.264,.672,1},{.265,.643,1},{.268,.686,1},{.281,.654,1},{.289,.63,1},{.292,.851,1},{.293,.701,1},{.298,.842,1},{.3,.613,1},{.302,.715,1},{.305,.815,1},{.307,.613,1},{.316,.813,1},{.344,.829,1},{.361,.78,1},{.369,.575,1},{.38,.784,1},{.381,.836,1},{.406,.808,1},{.407,.621,1},{.412,.783,1},{.56,.737,1},{.568,.659,1},{.569,.73,1},{.571,.414,1},{.581,.653,1},{.582,.672,1},{.59,.552,1},{.6,.545,1},{.602,.702,1},{.61,.7,1},{.619,.546,1},{.623,.427,1},{.623,.454,1},{.624,.389,1},{.638,.375,1},{.661,.525,1},{.673,.514,1},{.674,.492,1},{.697,.674,1},{.7,.85,1},{.709,.689,1},{.711,.635,1},{.717,.507,1},{.729,.822,1}},
craglorn_base={{.51,.4,2},{.188,.396,4},{.191,.412,4},{.197,.375,4},{.205,.418,4},{.207,.404,4},{.211,.472,2},{.212,.394,4},{.217,.41,4},{.218,.403,4},{.225,.393,2},{.307,.544,4},{.315,.55,4},{.322,.538,4},{.326,.381,2},{.326,.556,4},{.335,.563,4},{.339,.432,2},{.343,.495,2},{.344,.547,4},{.345,.556,4},{.345,.526,2},{.345,.484,2},{.346,.456,2},{.347,.52,2},{.392,.421,2},{.395,.406,2},{.399,.371,2},{.4,.334,2},{.4,.261,2},{.402,.384,2},{.402,.395,2},{.404,.438,2},{.404,.32,2},{.429,.477,4},{.444,.489,4},{.447,.468,4},{.447,.48,4},{.453,.473,4},{.456,.485,4},{.466,.502,2},{.529,.374,2},{.534,.363,2},{.536,.734,4},{.536,.633,2},{.537,.647,2},{.539,.626,2},{.54,.354,2},{.543,.616,2},{.545,.655,2},{.546,.668,2},{.546,.679,2},{.546,.539,2},{.547,.455,4},{.548,.606,2},{.549,.472,4},{.549,.649,2},{.552,.732,4},{.554,.594,2},{.556,.739,4},{.556,.643,2},{.558,.692,2},{.564,.723,2},{.564,.728,4},{.564,.64,2},{.564,.702,2},{.565,.716,2},{.577,.751,4},{.58,.765,4},{.586,.759,4},{.59,.742,4},{.607,.745,4},{.691,.544,4},{.722,.552,4},{.735,.574,3},{.736,.567,3},{.753,.688,4},{.755,.708,4},{.78,.725,2},{.816,.727,2},{.817,.572,2},{.817,.579,2},{.826,.677,1},{.826,.602,2},{.836,.728,2},{.837,.629,2},{.838,.673,2},{.858,.635,2},{.87,.662,2}},
crosswych_base={{.667,.488,2},{.766,.597,2}},
daggerfall_base={{.083,.379,3},{.096,.341,3},{.133,.281,3},{.215,.14,3},{.419,.612,4},{.44,.669,4},{.453,.509,2},{.471,.012,3},{.517,.843,3},{.68,.519,1},{.691,.912,3},{.757,.2,2},{.765,.88,3},{.766,.382,2}},
deshaan_base={{.129,.496,4},{.139,.511,4},{.143,.485,4},{.146,.491,4},{.154,.475,4},{.158,.511,4},{.169,.497,4},{.205,.457,2},{.242,.493,2},{.259,.529,4},{.26,.521,2},{.268,.521,4},{.268,.529,4},{.278,.525,4},{.285,.528,4},{.286,.549,4},{.304,.574,2},{.304,.64,1},{.341,.596,2},{.343,.634,2},{.356,.618,2},{.363,.62,2},{.37,.6,2},{.374,.558,4},{.377,.579,2},{.381,.394,2},{.384,.551,4},{.402,.568,4},{.415,.467,2},{.416,.486,2},{.457,.506,4},{.466,.418,2},{.493,.441,2},{.503,.455,2},{.509,.436,2},{.563,.407,2},{.585,.56,4},{.642,.568,2},{.647,.506,4},{.656,.525,4},{.662,.585,2},{.662,.547,2},{.67,.577,1},{.731,.574,2},{.738,.41,2},{.747,.541,4},{.769,.572,2},{.776,.558,2},{.778,.422,2},{.789,.517,4},{.8,.505,4},{.817,.419,3},{.834,.489,4},{.839,.435,3},{.86,.421,3},{.878,.557,3},{.895,.478,3},{.895,.527,3},{.904,.539,4},{.91,.442,3},{.935,.457,3}},
dune_base={{.656,.359,4},{.69,.229,4}},
eastmarch_base={{.459,.513,1},{.447,.528,1},{.51,.439,4},{.342,.629,4},{.36,.63,4},{.376,.636,4},{.211,.644,2},{.217,.679,2},{.228,.652,2},{.241,.625,2},{.273,.533,2},{.296,.525,2},{.303,.631,4},{.31,.33,2},{.318,.48,2},{.33,.665,2},{.331,.687,2},{.35,.505,2},{.355,.327,2},{.359,.502,2},{.364,.322,2},{.38,.611,4},{.386,.627,4},{.388,.354,2},{.389,.59,4},{.395,.632,4},{.42,.476,1},{.425,.484,1},{.435,.463,1},{.455,.48,1},{.457,.583,1},{.46,.549,1},{.46,.571,1},{.466,.331,2},{.469,.58,1},{.474,.551,1},{.493,.443,4},{.497,.535,1},{.498,.429,4},{.5,.509,1},{.509,.545,1},{.513,.431,4},{.523,.6,1},{.534,.281,3},{.534,.281,3},{.54,.284,3},{.541,.591,1},{.544,.277,3},{.544,.277,3},{.553,.263,3},{.553,.232,3},{.556,.226,3},{.56,.24,3},{.564,.634,4},{.578,.236,3},{.595,.236,3},{.603,.242,3},{.62,.551,4},{.793,.525,4},{.793,.476,4},{.797,.507,4}},
ebonheart_base={{.168,.656,3},{.28,.415,3},{.3,.366,3},{.331,.796,3},{.348,.838,3},{.357,.501,3},{.38,.97,2},{.387,.375,3},{.539,.063,3},{.547,.275,3},{.586,.913,3},{.479,.509,3},{.627,.409,3},{.704,.431,3},{.713,.763,3},{.756,.159,3},{.764,.232,1},{.768,.589,3},{.903,.039,3},{.949,.665,1}},
eldenrootgroundfloor_base={{.129,.185,4},{.158,.235,4},{.28,.642,4},{.34,.228,4},{.39,.122,4},{.491,.14,4},{.583,.622,4},{.624,.76,4},{.697,.042,4},{.702,.62,4},{.706,.152,2},{.735,.472,4},{.77,.035,4},{.814,.716,4},{.908,.626,4},{.939,.514,4}},
elsweyr_base={{.423,.157,2},{.659,.496,2},{.663,.499,2},{.39,.669,2},{.385,.669,2},{.344,.723,2},{.338,.72,2},{.289,.739,2},{.277,.746,2},{.244,.745,2},{.186,.747,2},{.174,.746,2},{.134,.752,2},{.39,.66,2},{.437,.161,2},{.123,.750,2},{.173,.757,2},{.232,.747,2},{.249,.743,2},{.282,.751,2},{.304,.733,2},{.328,.727,2},{.317,.720,2},{.343,.723,2},{.336,.710,2},{.664,.495,2},{.716,.488,2},{.498,.196,2},{.429,.656,2},{.387,.664,2},{.373,.660,2},{.363,.650,2},{.460,.174,2},{.559,.278,2},{.729,.449,2},{.436,.651,2},{.429,.644,2},{.541,.224,2},{.669,.469,2},{.147,.754,2},{.451,.168,2},{.436,.220,2},{.521,.223,2},{.481,.195,2},{.509,.191,2},{.440,.642,2}},
evermore_base={{.203,.703,3},{.057,.845,3},{.159,.554,3},{.223,.814,3},{.269,.699,3},{.27,.473,3},{.302,.285,3},{.403,.179,3},{.706,.041,3}},
firsthold_base={{.238,.818,2},{.346,.085,3},{.389,.445,2},{.492,.78,2},{.818,.637,4}},
fortamol_base={{.926,.543,4},{.573,.375,4},{.27,.35,4},{.09,.686,2},{.195,.466,2},{.704,.512,4},{.916,.789,2},{.927,.967,2}},
glenumbra_base={{.193,.741,3},{.194,.439,3},{.195,.733,3},{.197,.588,3},{.201,.598,3},{.203,.72,3},{.21,.515,3},{.22,.691,3},{.237,.6,3},{.237,.499,3},{.243,.462,3},{.262,.789,4},{.264,.65,3},{.266,.388,3},{.266,.801,4},{.269,.768,2},{.273,.664,3},{.282,.838,3},{.314,.506,1},{.316,.77,1},{.318,.34,3},{.318,.852,3},{.331,.703,2},{.333,.845,3},{.333,.741,2},{.334,.533,1},{.34,.53,1},{.344,.512,1},{.372,.304,3},{.397,.521,2},{.402,.527,2},{.407,.54,2},{.409,.696,4},{.412,.682,4},{.422,.399,1},{.431,.456,1},{.437,.436,1},{.441,.567,2},{.441,.591,4},{.442,.587,4},{.442,.421,1},{.446,.623,4},{.447,.591,4},{.452,.454,1},{.454,.572,2},{.454,.782,3},{.455,.419,1},{.455,.609,4},{.464,.788,3},{.473,.266,3},{.481,.779,3},{.481,.424,1},{.482,.439,1},{.488,.496,1},{.494,.443,2},{.5,.773,3},{.513,.683,3},{.541,.515,2},{.544,.44,2},{.547,.751,3},{.552,.521,2},{.555,.495,2},{.556,.664,3},{.559,.184,3},{.561,.564,4},{.574,.317,1},{.576,.322,1},{.583,.465,2},{.585,.122,3},{.587,.506,2},{.593,.428,2},{.6,.572,3},{.6,.597,3},{.611,.554,3},{.618,.389,4},{.625,.206,4},{.634,.425,1},{.645,.515,3},{.649,.449,1},{.658,.349,4},{.658,.485,2},{.66,.459,1},{.667,.42,1},{.673,.444,4},{.678,.382,4},{.684,.539,3},{.692,.54,3},{.697,.484,3},{.704,.456,3},{.717,.361,4},{.733,.42,3},{.74,.276,4},{.741,.396,4},{.742,.158,4},{.742,.158,4},{.751,.295,4},{.76,.305,4},{.762,.315,4},{.764,.358,4},{.802,.337,3},{.803,.4,3},{.815,.302,3},{.835,.143,2},{.847,.281,3},{.851,.161,2}},
goldcoast_base={{.176,.38,3},{.188,.358,3},{.188,.437,3},{.189,.358,3},{.191,.403,3},{.192,.246,3},{.197,.309,3},{.203,.276,3},{.209,.21,3},{.223,.204,1},{.233,.223,1},{.235,.218,1},{.235,.232,1},{.235,.242,1},{.248,.136,2},{.249,.485,3},{.255,.557,3},{.262,.134,2},{.269,.141,2},{.278,.122,2},{.286,.125,2},{.291,.104,2},{.308,.088,2},{.31,.098,2},{.458,.526,4},{.459,.729,3},{.463,.522,4},{.465,.522,4},{.471,.529,4},{.474,.527,4},{.475,.528,4},{.482,.757,3},{.546,.765,3},{.587,.754,3},{.691,.347,4},{.691,.737,3},{.694,.354,4},{.756,.377,4},{.766,.387,4},{.774,.73,3},{.783,.388,4},{.794,.382,4},{.795,.709,3},{.801,.373,4},{.841,.677,3},{.884,.658,3},{.911,.629,2},{.922,.619,2}},
grahtwood_base={{.468,.44,2},{.668,.315,2},{.218,.144,1},{.22,.555,3},{.238,.134,1},{.24,.56,3},{.251,.145,1},{.255,.591,3},{.27,.187,4},{.273,.162,2},{.275,.173,4},{.279,.25,1},{.285,.562,3},{.31,.197,4},{.314,.564,3},{.323,.199,2},{.33,.61,3},{.339,.552,3},{.339,.552,3},{.346,.593,3},{.35,.56,3},{.35,.56,3},{.358,.629,3},{.361,.718,3},{.361,.498,2},{.368,.467,4},{.373,.487,2},{.375,.549,4},{.381,.68,3},{.385,.469,4},{.4,.716,3},{.404,.464,2},{.407,.694,3},{.433,.25,4},{.44,.808,3},{.441,.437,4},{.452,.427,4},{.456,.448,2},{.476,.815,3},{.483,.429,4},{.49,.44,4},{.51,.804,3},{.516,.529,4},{.53,.438,4},{.539,.802,3},{.54,.415,4},{.549,.796,3},{.563,.419,4},{.567,.791,3},{.583,.525,4},{.589,.246,1},{.592,.555,4},{.608,.398,4},{.609,.525,4},{.61,.422,2},{.616,.492,4},{.624,.396,4},{.631,.358,2},{.633,.545,4},{.644,.668,4},{.651,.342,2},{.654,.526,4},{.657,.672,4},{.661,.501,4},{.665,.62,4},{.679,.288,4},{.684,.638,4},{.704,.531,4},{.733,.64,4},{.737,.559,4},{.759,.575,1},{.772,.56,1},{.786,.584,1},{.794,.547,4},{.804,.771,3},{.805,.597,4},{.822,.624,3},{.831,.774,3},{.831,.711,3},{.843,.643,3},{.852,.772,3},{.27,.152,2}},
greenshade_base={{.405,.361,2},{.372,.324,2},{.685,.387,1},{.594,.328,1},{.058,.625,3},{.09,.65,3},{.113,.522,1},{.122,.679,3},{.127,.504,3},{.13,.644,3},{.138,.711,3},{.147,.643,3},{.167,.396,3},{.168,.663,4},{.171,.75,3},{.188,.716,3},{.202,.392,3},{.214,.732,3},{.228,.357,3},{.233,.762,3},{.245,.23,3},{.25,.391,3},{.253,.143,3},{.257,.254,3},{.277,.294,3},{.278,.294,3},{.285,.829,3},{.293,.39,3},{.296,.062,3},{.297,.831,3},{.306,.74,2},{.321,.363,2},{.33,.784,4},{.333,.325,2},{.336,.155,2},{.338,.521,4},{.339,.675,1},{.34,.369,4},{.343,.653,2},{.347,.59,4},{.361,.677,2},{.361,.661,4},{.379,.296,2},{.397,.62,4},{.411,.338,2},{.417,.271,4},{.498,.905,3},{.504,.825,2},{.505,.253,4},{.51,.895,3},{.521,.907,3},{.537,.818,2},{.55,.841,2},{.55,.404,4},{.557,.424,4},{.561,.334,1},{.563,.861,4},{.581,.351,1},{.588,.367,2},{.607,.417,2},{.616,.919,3},{.619,.412,2},{.622,.83,4},{.637,.835,4},{.639,.36,4},{.652,.828,4},{.666,.592,4},{.669,.396,1},{.672,.537,4},{.679,.648,4},{.68,.606,4},{.69,.544,4},{.7,.374,2}},
hallinsstand_base={{.464,.099,4},{.582,.08,1},{.615,.583,4},{.631,.096,4},{.642,.448,4},{.651,.55,4},{.666,.343,4},{.67,.594,4},{.726,.252,4},{.745,.06,4},{.78,.174,4},{.841,.332,4},{.853,.093,4},{.911,.386,4},{.941,.469,4}},
haven_base={{.704,.707,3},{.838,.724,3},{.84,.412,3},{.94,.712,3}},
hewsbane_base={{.259,.679,3},{.26,.54,3},{.268,.578,3},{.274,.635,1},{.281,.564,3},{.285,.466,3},{.304,.466,3},{.326,.809,3},{.358,.836,3},{.364,.555,4},{.369,.82,3},{.373,.846,3},{.389,.564,4},{.4,.855,3},{.406,.51,4},{.409,.746,4},{.417,.634,4},{.422,.624,4},{.429,.719,4},{.432,.598,4},{.432,.786,4},{.434,.507,4},{.434,.85,3},{.44,.589,4},{.443,.825,3},{.446,.532,4},{.448,.71,4},{.451,.427,2},{.454,.745,4},{.461,.787,1},{.463,.813,1},{.467,.792,1},{.476,.456,2},{.479,.601,2},{.487,.416,2},{.494,.822,3},{.495,.493,2},{.508,.728,2},{.517,.708,2},{.52,.837,3},{.523,.67,2},{.53,.815,3},{.536,.717,2},{.55,.828,3},{.571,.767,2},{.576,.789,1},{.588,.783,1}},
imperialcity_base={{.322,.531,1},{.323,.462,1},{.336,.437,1},{.345,.594,1},{.348,.599,1},{.351,.407,1},{.389,.379,1},{.432,.670,1},{.437,.342,1},{.494,.679,1},{.501,.679,1},{.534,.333,1},{.542,.335,1},{.549,.342,1},{.555,.668,1},{.606,.635,1},{.611,.641,1},{.642,.409,1},{.647,.424,1},{.648,.419,1},{.653,.427,1},{.671,.534,1},{.677,.536,1}},
khenarthisroost_base={{.117,.568,3},{.138,.479,3},{.159,.54,3},{.164,.503,3},{.166,.569,3},{.179,.341,3},{.195,.648,3},{.205,.514,3},{.206,.41,3},{.219,.583,3},{.22,.337,3},{.226,.301,3},{.231,.621,3},{.264,.324,1},{.272,.583,3},{.299,.671,3},{.315,.31,3},{.32,.758,3},{.342,.364,3},{.349,.37,3},{.349,.736,3},{.351,.356,1},{.367,.797,3},{.381,.367,3},{.395,.364,3},{.418,.451,3},{.428,.335,3},{.428,.827,1},{.49,.81,1},{.545,.506,3},{.56,.839,3},{.57,.488,3},{.593,.46,3},{.596,.276,3},{.598,.291,3},{.603,.506,3},{.627,.385,3},{.632,.428,3},{.633,.364,3},{.638,.3,3},{.649,.327,3},{.65,.656,3},{.696,.646,3},{.714,.737,3},{.716,.393,3},{.723,.357,1},{.733,.657,1},{.737,.345,3},{.783,.662,3},{.793,.34,3},{.807,.654,3},{.815,.595,3},{.822,.62,3},{.829,.47,1},{.83,.547,3},{.833,.525,1}},
koeglinvillage_base={{.274,.72,3},{.348,.565,3}},
kvatchcity_base={{.196,.353,4},{.249,.413,4},{.346,.423,4},{.406,.384,4},{.45,.336,4}},
lillandrill_base={{.313,.837,3},{.670,.360,3},{.697,.123,3},{.396,.766,3}},
lilmothcity_base={{.51,.91,3},{.71,.82,3},{.36,.58,3},{.4,.56,3},{.525,.53,3}},
lionsden_hiddentunnel_base={{.61,.502,4}},
malabaltor_base={{.8,.4,2},{.77,.454,2},{.414,.632,4},{.057,.537,3},{.062,.553,3},{.067,.482,3},{.071,.576,3},{.104,.449,3},{.118,.427,1},{.122,.52,3},{.123,.479,3},{.133,.461,1},{.155,.418,1},{.174,.45,3},{.19,.439,3},{.226,.423,3},{.265,.433,1},{.266,.396,3},{.315,.403,3},{.344,.392,3},{.398,.399,3},{.413,.46,3},{.435,.429,3},{.436,.645,4},{.448,.676,4},{.456,.624,4},{.462,.351,3},{.462,.613,1},{.463,.317,3},{.476,.648,1},{.476,.404,3},{.487,.669,4},{.493,.709,2},{.502,.658,1},{.505,.724,2},{.512,.591,4},{.524,.648,4},{.525,.419,3},{.529,.578,1},{.53,.395,3},{.532,.619,1},{.54,.717,2},{.541,.592,4},{.549,.604,2},{.555,.33,3},{.557,.313,3},{.559,.363,3},{.56,.717,2},{.56,.586,2},{.569,.605,2},{.576,.297,1},{.597,.313,1},{.599,.723,2},{.62,.317,1},{.622,.585,4},{.631,.598,1},{.642,.738,4},{.647,.762,2},{.651,.598,4},{.657,.685,4},{.658,.232,3},{.66,.656,2},{.66,.713,4},{.66,.643,1},{.662,.6,2},{.667,.211,3},{.669,.756,2},{.676,.178,3},{.706,.601,2},{.716,.572,2},{.716,.539,2},{.775,.361,2},{.776,.422,1},{.811,.232,4},{.812,.249,2},{.813,.285,2},{.827,.23,4},{.829,.217,2},{.829,.275,2},{.846,.21,1}},
marbruk_base={{.292,.548,4},{.411,.594,4}},
mistral_base={{.106,.511,3},{.143,.082,3},{.575,.713,3},{.665,.645,3},{.751,.542,3},{.789,.712,3},{.875,.269,3},{.898,.191,3},{.957,.055,3}},
mournhold_base={{.216,.681,4},{.362,.275,2},{.367,.37,2},{.567,.463,4},{.609,.039,2},{.742,.151,2},{.79,.218,2},{.818,.123,2}},
murkmire_base={
{.109,.422,1},{.110,.449,1},{.112,.470,1},{.147,.407,1},{.197,.484,1},{.319,.642,1},{.529,.233,1},{.551,.236,1},{.561,.236,1},{.580,.242,1},{.584,.253,1},{.597,.251,1},{.699,.278,1},{.702,.287,1},{.716,.613,1},{.735,.343,1},{.775,.662,1},{.884,.794,1},
{.315,.589,2},{.340,.559,2},{.353,.527,2},{.380,.519,2},{.404,.691,2},{.409,.700,2},{.417,.491,2},{.417,.676,2},{.422,.659,2},{.429,.648,2},{.431,.607,2},{.431,.639,2},{.432,.627,2},{.440,.593,2},{.442,.572,2},{.443,.535,2},{.459,.656,2},{.461,.643,2},{.462,.628,2},{.462,.600,2},{.465,.614,2},{.469,.669,2},{.486,.688,2},{.497,.713,2},{.500,.445,2},{.501,.427,2},{.502,.706,2},{.502,.742,2},{.506,.729,2},{.520,.386,2},{.531,.413,2},{.534,.382,2},{.536,.432,2},{.577,.476,2},{.599,.467,2},{.621,.455,2},{.637,.517,2},{.647,.463,2},{.659,.545,2},{.675,.467,2},{.693,.474,2},{.698,.586,2},{.699,.211,2},{.712,.476,2},{.712,.588,2},{.718,.482,2},{.732,.487,2},{.733,.478,2},{.760,.229,2},{.775,.239,2},
{.217,.640,3},{.229,.633,3},{.245,.614,3},{.253,.653,3},{.259,.643,3},{.273,.668,3},{.288,.671,3},{.298,.671,3},{.314,.680,3},{.324,.698,3},{.334,.703,3},{.352,.744,3},{.366,.719,3},{.385,.738,3},{.399,.725,3},{.411,.740,3},{.444,.738,3},{.470,.757,3},{.470,.765,3},{.497,.772,3},{.517,.790,3},{.564,.826,3},{.628,.838,3},{.671,.837,3},{.689,.881,3},{.693,.880,3},{.748,.815,3},{.760,.502,3},{.762,.809,3},{.768,.466,3},{.771,.523,3},{.771,.594,3},{.773,.804,3},{.774,.448,3},{.783,.543,3},{.784,.578,3},{.787,.426,3},{.789,.598,3},{.790,.803,3},{.791,.571,3},{.802,.896,3},{.803,.605,3},{.806,.796,3},{.836,.598,3},{.855,.872,3},{.887,.595,3},{.927,.677,3},{.941,.737,3},{.946,.830,3},{.955,.806,3},
{.110,.347,4},{.111,.383,4},{.136,.334,4},{.141,.415,4},{.141,.406,4},{.283,.420,4},{.291,.435,4},{.310,.422,4},{.344,.615,4},{.350,.666,4},{.367,.618,4},{.369,.675,4},{.395,.598,4},{.475,.389,4},{.482,.392,4},{.492,.282,4},{.508,.303,4},{.517,.502,4},{.521,.508,4},{.522,.282,4},{.527,.509,4},{.533,.328,4},{.535,.501,4},{.536,.343,4},{.539,.714,4},{.546,.490,4},{.552,.488,4},{.562,.736,4},{.567,.600,4},{.576,.544,4},{.579,.411,4},{.585,.648,4},{.594,.370,4},{.596,.663,4},{.601,.595,4},{.610,.410,4},{.614,.384,4},{.624,.797,4},{.633,.392,4},{.652,.790,4},{.661,.327,4},{.683,.672,4},{.693,.351,4},{.703,.362,4},{.726,.676,4},{.739,.622,4},{.740,.383,4},{.769,.618,4},{.862,.695,4},{.884,.723,4},{.891,.639,4},{.914,.788,4}},
narsis_base={{.07,.21,4},{.163,.342,4},{.193,.117,4},{.217,.169,4},{.281,.04,4},{.316,.336,4},{.411,.223,4}},
nimalten_base={{.331,.262,4},{.338,.174,4},{.455,.141,4},{.46,.282,4},{.72,.771,4}},
northpoint_base={{.066,.118,3},{.493,.043,3},{.622,.138,3},{.753,.107,3},{.8,.968,3},{.821,.195,3},{.878,.561,3},{.891,.833,3},{.9,.301,3},{.92,.707,3},{.924,.36,3},{.937,.455,3}},
orsinium_base={{.145,.696,2},{.19,.214,4},{.216,.099,4},{.224,.18,4},{.461,.817,2},{.551,.804,2},{.371,.95,2}},
porthunding_base={{.032,.728,3},{.051,.806,3},{.067,.87,3},{.242,.822,3},{.303,.456,4},{.396,.072,3},{.597,.046,3},{.767,.062,1},{.843,.168,3}},
rawlkha_base={{.032,.634,2},{.13,.175,2},{.201,.178,2},{.303,.438,2}},
reach_base={{.342,.176,2},{.361,.177,2},{.374,.174,2},{.397,.172,2},{.437,.222,4},{.439,.225,4},{.442,.225,4},{.441,.22,4},{.396,.346,4},{.391,.353,4},{.385,.36,4},{.384,.368,4},{.584,.38,2},{.562,.4,2},{.54,.424,2},{.516,.448,2},{.508,.457,2},{.504,.584,2},{.481,.611,2},{.397,.636,2},{.354,.648,2},{.348,.676,2},{.546,.513,2},{.544,.502,2},{.537,.488,2},{.753,.684,2},{.820,.805,2},{.548,.594,2},{.486,.531,2},{.472,.521,2},{.478,.489,2},{.373,.513,4},{.444,.628,2},{.794,.688,2},{.823,.687,2},{.46,.483,2},{.431,.478,2},{.41,.479,2},{.379,.49,2},{.372,.512,4},{.372,.522,4},{.372,.528,4},{.355,.533,4},{.364,.52,4},{.358,.52,4},{.363,.539,4},{.37,.533,4},{.319,.521,2},{.571,.604,2},{.601,.625,2},{.647,.644,2},{.672,.647,2},{.736,.669,2},{.849,.676,2},{.817,.755,2},{.828,.784,2},{.809,.783,2}},
reapersmarch_base={{.588,.616,1},{.221,.161,2},{.23,.343,2},{.235,.662,4},{.241,.16,2},{.246,.665,4},{.25,.65,4},{.251,.349,2},{.257,.129,2},{.262,.643,2},{.263,.719,2},{.264,.72,2},{.266,.768,2},{.266,.702,2},{.272,.81,2},{.275,.798,4},{.277,.655,2},{.289,.622,2},{.29,.105,2},{.314,.365,2},{.317,.114,2},{.325,.604,2},{.343,.345,2},{.345,.603,2},{.358,.31,4},{.36,.618,2},{.365,.346,4},{.366,.346,4},{.366,.641,2},{.368,.328,4},{.37,.654,2},{.386,.594,2},{.386,.69,2},{.391,.724,4},{.397,.093,2},{.403,.566,2},{.406,.395,2},{.407,.784,4},{.411,.702,4},{.412,.472,2},{.413,.485,2},{.414,.715,4},{.415,.508,2},{.417,.458,2},{.419,.437,2},{.419,.438,2},{.421,.357,2},{.421,.093,2},{.424,.509,2},{.429,.788,4},{.432,.458,2},{.434,.798,4},{.437,.541,2},{.446,.473,2},{.456,.336,2},{.49,.267,2},{.495,.252,4},{.496,.24,4},{.498,.223,2},{.504,.205,2},{.51,.193,2},{.515,.311,2},{.518,.169,2},{.539,.682,4},{.539,.086,1},{.544,.532,4},{.547,.531,4},{.548,.668,4},{.549,.553,4},{.552,.517,4},{.556,.517,4},{.558,.611,1},{.558,.676,2},{.559,.083,2},{.568,.676,4},{.568,.081,2},{.572,.597,1},{.572,.597,1},{.574,.084,2},{.577,.676,2},{.586,.091,2},{.593,.509,4},{.604,.094,2},{.608,.33,4},{.615,.346,4},{.627,.326,4},{.646,.092,2},{.794,.353,4},{.801,.327,4}},
redfurtradingpost_base={{.773,.771,2},{.147,.697,4},{.158,.345,2},{.18,.455,2},{.199,.558,4},{.539,.797,4},{.67,.816,2}},
riften_base={{.148,.281,1},{.55,.5,4},{.197,.531,4},{.231,.402,1},{.273,.436,1},{.412,.585,4},{.549,.696,4},{.643,.541,4}},
rivenspire_base={{.21,.653,2},{.236,.635,2},{.244,.628,2},{.277,.609,2},{.277,.589,2},{.282,.577,2},{.283,.542,2},{.288,.637,2},{.297,.573,2},{.312,.517,2},{.324,.686,4},{.325,.506,2},{.328,.693,4},{.373,.303,3},{.388,.312,3},{.41,.292,3},{.421,.306,3},{.439,.3,3},{.459,.308,3},{.471,.297,3},{.588,.46,4},{.616,.505,4},{.625,.51,4},{.637,.506,4},{.651,.42,4},{.66,.408,4},{.677,.169,3},{.678,.393,2},{.683,.381,2},{.686,.165,3},{.69,.37,2},{.698,.138,3},{.704,.375,2},{.704,.107,3},{.708,.149,3},{.714,.141,3},{.724,.364,2},{.727,.152,3},{.729,.435,2},{.729,.335,2},{.731,.364,2},{.737,.43,2},{.739,.415,2},{.741,.383,2},{.752,.338,2},{.766,.32,2},{.779,.125,3},{.779,.307,2},{.79,.111,3},{.793,.141,3},{.8,.309,3},{.801,.32,3},{.814,.156,3},{.817,.324,3},{.817,.302,3},{.834,.151,3},{.836,.346,3},{.842,.285,3},{.843,.336,3},{.845,.164,3},{.85,.294,3},{.851,.327,3},{.854,.222,3},{.856,.264,3},{.857,.181,3},{.86,.245,3},{.861,.19,3},{.862,.303,3},{.863,.205,3}},
rootwhisper_base={{.24,.4,2},{.712,.573,2}},
sadrithmora_base={{.185,.368,3},{.187,.372,3}},
sadrithmora_base={{.187,.372,3}},
sentinel_base={{.033,.474,3},{.041,.429,3},{.082,.39,3},{.115,.375,3},{.145,.372,3},{.151,.413,3},{.222,.425,3},{.239,.242,3},{.256,.423,3},{.302,.414,3},{.311,.229,3},{.398,.155,3},{.468,.148,3},{.518,.017,3},{.556,.172,3},{.655,.25,3},{.738,.308,3},{.782,.145,3},{.785,.283,3},{.792,.143,3},{.81,.097,3},{.831,.427,4},{.851,.215,3},{.956,.18,3}},
shadowfen_base={{.107,.813,1},{.153,.794,1},{.153,.821,1},{.155,.771,1},{.169,.587,1},{.322,.273,1},{.362,.269,1},{.403,.253,1},{.486,.241,1},{.525,.526,1},{.543,.512,1},{.571,.729,1},{.602,.811,1},{.604,.735,1},{.606,.760,1},{.757,.515,1},{.776,.489,1},{.184,.579,4},{.211,.806,4},{.218,.614,4},{.240,.732,4},{.262,.817,4},{.279,.723,4},{.289,.628,4},{.304,.323,4},{.306,.812,4},{.317,.710,4},{.321,.563,4},{.329,.760,4},{.337,.637,4},{.379,.820,4},{.382,.383,4},{.396,.641,4},{.400,.474,4},{.418,.388,4},{.433,.307,4},{.435,.210,4},{.439,.828,4},{.450,.690,4},{.457,.211,4},{.458,.826,4},{.459,.582,4},{.488,.671,4},{.496,.371,4},{.500,.836,4},{.517,.339,4},{.523,.863,4},{.580,.420,4},{.628,.560,4},{.638,.826,4},{.644,.489,4},{.649,.711,4},{.690,.812,4},{.765,.830,4},{.782,.793,4},{.831,.764,4},{.176,.580,2},{.228,.289,2},{.274,.154,2},{.299,.493,2},{.305,.150,2},{.403,.178,2},{.436,.260,2},{.445,.247,2},{.465,.282,2},{.473,.185,2},{.487,.205,2},{.518,.219,2},{.546,.527,2},{.556,.257,2},{.561,.275,2},{.564,.305,2},{.577,.332,2},{.647,.363,2},{.692,.416,2},{.711,.622,2},{.711,.593,2},{.730,.431,2},{.736,.578,2},{.765,.613,2},{.775,.455,2},{.800,.642,2},{.819,.383,2},{.825,.826,2},{.834,.459,2},{.838,.512,2},{.856,.697,2},{.879,.740,2}},
skywatch_base={{.458,.842,3}},
southernelsweyr_base={{.153,.643,3},{.167,.641,3},{.173,.351,2},{.174,.340,2},{.177,.346,2},{.177,.614,3},{.178,.653,3},{.18,.628,3},{.194,.341,2},{.22,.667,3},{.223,.646,3},{.234,.446,2},{.238,.405,2},{.247,.479,2},{.248,.397,2},{.251,.686,3},{.264,.607,1},{.266,.625,1},{.268,.506,2},{.269,.476,2},{.271,.609,1},{.272,.64,1},{.274,.488,2},{.277,.517,2},{.281,.259,2},{.283,.504,2},{.284,.6,1},{.284,.643,1},{.286,.349,2},{.286,.533,2},{.286,.587,1},{.287,.611,1},{.288,.676,3},{.289,.660,1},{.29,.707,3},{.292,.615,1},{.295,.232,2},{.295,.6,1},{.296,.293,2},{.297,.421,2},{.298,.575,1},{.299,.402,2},{.3,.343,2},{.3,.625,1},{.306,.314,2},{.307,.437,2},{.308,.333,2},{.31,.56,1},{.31,.574,1},{.312,.642,1},{.318,.612,1},{.32,.225,2},{.32,.703,3},{.321,.56,1},{.322,.584,1},{.324,.614,1},{.328,.67,3},{.33,.445,2},{.336,.218,2},{.341,.302,1},{.345,.443,2},{.346,.303,1},{.353,.294,1},{.353,.301,1},{.353,.577,1},{.355,.697,3},{.356,.585,1},{.358,.58,1},{.36,.69,1},{.365,.553,2},{.366,.444,2},{.366,.444,2},{.388,.443,2},{.392,.193,2},{.394,.236,2},{.395,.231,2},{.399,.211,2},{.402,.216,2},{.404,.461,2},{.415,.454,2},{.418,.488,2},{.419,.221,2},{.42,.187,2},{.422,.515,2},{.429,.483,2},{.431,.188,2},{.432,.206,2},{.432,.470,2},{.433,.501,2},{.471,.38,3},{.471,.421,3},{.473,.349,3},{.473,.403,3},{.478,.257,2},{.479,.284,2},{.48,.274,2},{.482,.295,2},{.485,.266,2},{.495,.448,3},{.499,.34,3},{.5,.264,2},{.515,.265,2},{.515,.621,1},{.519,.624,1},{.521,.326,3},{.541,.313,3},{.546,.309,3},{.548,.304,3},{.600,.719,3},{.633,.556,3},{.678,.591,3},{.707,.655,3}},
stonefalls_base={{.151,.19,4},{.153,.195,4},{.161,.174,4},{.166,.183,4},{.173,.362,1},{.189,.352,1},{.191,.181,4},{.195,.339,1},{.212,.369,4},{.214,.359,4},{.215,.413,2},{.22,.36,4},{.263,.477,1},{.281,.481,1},{.284,.619,4},{.292,.455,1},{.294,.616,4},{.311,.491,1},{.312,.417,2},{.337,.498,1},{.353,.385,1},{.361,.426,3},{.364,.407,3},{.366,.449,3},{.385,.386,3},{.388,.363,3},{.423,.458,3},{.475,.727,4},{.479,.509,3},{.503,.459,3},{.507,.448,3},{.513,.602,1},{.515,.539,3},{.516,.588,2},{.517,.617,2},{.519,.477,3},{.519,.548,3},{.521,.622,2},{.522,.637,2},{.524,.669,2},{.525,.45,3},{.526,.576,2},{.533,.352,3},{.557,.384,3},{.559,.429,3},{.567,.564,3},{.576,.457,3},{.592,.462,3},{.594,.532,3},{.603,.404,3},{.605,.42,1},{.606,.495,3},{.634,.379,3},{.644,.511,1},{.74,.33,3},{.756,.317,3}},
stonetoothfortress_base={{.702,.626,3},{.565,.772,3},{.502,.834,4},{.562,.772,4},{.705,.515,3},{.734,.449,3},{.687,.708,3},{.727,.494,3},{.816,.289,3}},
stormhaven_base={{.136,.524,3},{.14,.429,3},{.149,.411,3},{.173,.253,4},{.179,.557,3},{.188,.269,2},{.192,.316,1},{.196,.278,2},{.202,.577,3},{.202,.313,1},{.204,.499,3},{.207,.383,1},{.208,.287,2},{.217,.322,2},{.241,.327,2},{.244,.531,2},{.254,.512,2},{.259,.371,2},{.267,.392,2},{.268,.499,2},{.269,.467,2},{.27,.415,2},{.27,.641,3},{.279,.443,2},{.281,.656,3},{.33,.648,3},{.405,.541,1},{.416,.532,1},{.42,.548,4},{.428,.572,2},{.43,.585,2},{.433,.651,3},{.434,.668,3},{.438,.626,2},{.441,.578,2},{.442,.604,2},{.448,.51,1},{.453,.565,4},{.459,.573,4},{.475,.657,3},{.493,.654,3},{.524,.358,1},{.532,.357,1},{.537,.652,3},{.55,.653,3},{.557,.597,1},{.562,.501,4},{.566,.609,2},{.566,.58,2},{.571,.626,1},{.571,.634,1},{.573,.544,1},{.577,.622,1},{.577,.496,4},{.579,.635,1},{.6,.485,2},{.6,.492,4},{.609,.52,2},{.613,.674,3},{.618,.665,3},{.624,.646,3},{.627,.387,4},{.63,.591,3},{.634,.535,2},{.635,.389,4},{.64,.56,4},{.654,.384,4},{.656,.578,3},{.663,.391,2},{.683,.468,2},{.685,.505,2},{.683,.6,3},{.69,.459,2},{.69,.526,4},{.697,.52,4},{.697,.565,1},{.701,.509,2},{.703,.484,2},{.709,.569,1},{.718,.573,3},{.72,.537,1},{.729,.535,1},{.73,.569,3},{.743,.537,3},{.761,.511,3},{.82,.411,2},{.82,.435,2},{.831,.45,4},{.838,.399,4},{.842,.465,2},{.845,.51,3},{.862,.426,4},{.866,.487,4},{.867,.486,3}},
stormhold_base={{.378,.709,4},{.451,.34,2},{.566,.553,2},{.714,.067,2}},
strosmkai_base={{.055,.628,3},{.071,.576,3},{.106,.544,3},{.107,.561,3},{.13,.621,3},{.309,.332,3},{.315,.285,3},{.37,.868,3},{.381,.796,4},{.402,.292,3},{.408,.265,3},{.414,.892,3},{.43,.617,3},{.437,.513,3},{.443,.505,1},{.462,.514,3},{.464,.97,3},{.469,.547,3},{.476,.574,3},{.478,.951,3},{.511,.915,3},{.533,.08,3},{.537,.899,3},{.549,.554,3},{.567,.875,3},{.575,.401,4},{.588,.878,3},{.614,.24,3},{.614,.861,3},{.618,.881,3},{.627,.827,3},{.632,.693,3},{.64,.76,3},{.643,.803,3},{.698,.229,3},{.744,.598,3},{.769,.236,1},{.783,.583,3},{.801,.28,3},{.814,.552,3},{.818,.5,3},{.85,.147,3},{.861,.205,3},{.899,.311,3},{.901,.372,3},{.906,.205,3}},
summerset_base={{.146,.426,3},{.154,.420,3},{.171,.362,3},{.179,.384,3},{.181,.363,3},{.181,.631,3},{.189,.365,3},{.197,.615,3},{.205,.466,3},{.211,.268,3},{.214,.596,3},{.215,.393,3},{.216,.272,3},{.217,.293,3},{.223,.302,3},{.230,.305,3},{.234,.274,3},{.234,.556,1},{.237,.288,3},{.240,.266,3},{.241,.296,3},{.242,.553,3},{.244,.268,1},{.249,.442,1},{.250,.539,3},{.252,.257,1},{.255,.264,3},{.265,.449,3},{.265,.518,3},{.268,.510,3},{.269,.241,3},{.271,.232,3},{.274,.222,3},{.288,.384,3},{.293,.464,3},{.297,.469,3},{.314,.466,3},{.322,.46,3},{.334,.462,1},{.338,.46,1},{.345,.424,3},{.348,.465,3},{.354,.561,4},{.355,.557,4},{.355,.568,4},{.358,.551,4},{.359,.465,3},{.365,.557,4},{.371,.399,1},{.372,.459,3},{.374,.550,2},{.389,.527,2},{.425,.456,1},{.440,.427,1},{.456,.684,2},{.458,.114,3},{.458,.689,2},{.462,.500,2},{.463,.699,2},{.465,.109,3},{.469,.144,4},{.470,.498,4},{.471,.5,4},{.474,.113,3},{.478,.120,3},{.478,.745,3},{.481,.692,2},{.481,.752,3},{.482,.752,3},{.485,.128,3},{.488,.194,3},{.489,.683,2},{.490,.167,3},{.492,.199,3},{.493,.185,3},{.494,.688,2},{.495,.726,2},{.496,.726,2},{.497,.204,3},{.499,.159,3},{.501,.752,3},{.502,.750,3},{.503,.697,2},{.508,.67,2},{.511,.144,3},{.511,.760,3},{.512,.133,3},{.516,.213,3},{.517,.401,4},{.517,.545,2},{.517,.663,2},{.519,.408,4},{.522,.406,4},{.525,.245,2},{.527,.241,2},{.530,.695,2},{.532,.358,2},{.533,.696,2},{.535,.695,2},{.537,.222,3},{.537,.468,2},{.537,.523,2},{.538,.508,2},{.542,.457,2},{.543,.226,3},{.545,.451,2},{.557,.225,3},{.557,.440,3},{.563,.437,3},{.583,.569,4},{.586,.228,3},{.589,.559,4},{.589,.584,4},{.59,.574,4},{.595,.228,3},{.607,.379,3},{.612,.494,3},{.613,.473,3},{.624,.505,3},{.625,.363,3},{.636,.514,3},{.642,.249,3},{.646,.378,3},{.654,.524,3},{.655,.266,3},{.659,.287,3},{.662,.313,3},{.673,.622,1},{.695,.750,3},{.706,.695,3},{.708,.716,3},{.719,.766,3},{.720,.631,3},{.727,.751,3},{.744,.673,3}},
thelionsden_base={{.126,.198,4},{.14,.244,4},{.16,.824,2},{.164,.209,4},{.193,.149,4}},
therift_base={{.31,.25,4},{.59,.465,4},{.824,.501,1},{.816,.5,1},{.099,.307,2},{.107,.294,2},{.114,.325,4},{.125,.318,4},{.136,.26,2},{.139,.333,4},{.146,.302,4},{.152,.33,4},{.161,.298,4},{.188,.292,4},{.189,.337,4},{.191,.282,4},{.204,.275,4},{.208,.261,4},{.212,.352,4},{.212,.304,4},{.213,.336,4},{.215,.249,4},{.22,.286,4},{.234,.331,4},{.235,.355,4},{.28,.441,4},{.292,.288,4},{.369,.419,4},{.388,.463,4},{.389,.496,4},{.391,.427,4},{.401,.413,1},{.411,.437,4},{.431,.486,4},{.437,.437,4},{.464,.539,4},{.464,.472,4},{.469,.436,1},{.469,.464,4},{.474,.509,4},{.493,.509,4},{.496,.434,4},{.512,.548,4},{.538,.539,4},{.542,.496,1},{.557,.567,4},{.564,.48,1},{.566,.511,4},{.683,.517,4},{.689,.465,4},{.597,.541,4},{.634,.494,4},{.638,.476,1},{.644,.48,1},{.664,.501,4},{.697,.495,4},{.799,.496,1},{.838,.57,2},{.846,.556,4},{.854,.552,4}},
tlv_aldisra_base={{.167,.85,3},{.102,.277,3},{.218,.192,3},{.471,.112,3}},
u28_blackreach_base={
{.94,.571,1},{.1,.596,1},{.134,.658,1},{.156,.714,1},{.196,.685,1},{.210,.699,1},{.377,.431,1},{.381,.404,1},{.425,.436,1},{.432,.446,1},{.681,.365,1},{.701,.363,1},{.713,.669,1},{.759,.668,1},{.797,.721,1},{.798,.69,1},{.83,.769,1},{.844,.682,1},{.849,.724,1},{.853,.655,1},{.877,.615,1},{.882,.703,1},{.885,.645,1},{.898,.631,1},
{.234,.68,2},{.248,.688,2},{.27,.668,2},{.295,.262,2},{.334,.326,2},{.335,.298,2},{.346,.606,2},{.351,.571,2},{.359,.525,2},{.366,.564,2},{.375,.453,2},{.379,.381,2},{.381,.497,2},{.401,.407,2}},
u30_gideoncity_base={{.467,.178,4},{.206,.478,4},{.173,.355,4}},
u30_leyawiincity_base={{.965,.343,3},{.625,.295,3},{.63,.293,3}},
u32deadlandszone_base={{.581,.485,1},{.694,.363,1},{.669,.382,1},{.647,.377,1},{.607,.381,1},{.619,.398,1},{.504,.368,1},{.504,.366,1},{.5,.362,1},{.615,.384,1},{.701,.377,1},{.693,.395,1},{.706,.396,1},{.778,.415,1},{.838,.281,1},{.821,.338,1},{.753,.367,1},{.828,.294,1},{.889,.462,1}},
u34_amenosstation_city_base={{.704,.099,2},{.575,.235,2},{.485,.292,2},{.212,.609,3},{.395,.766,3},{.522,.867,3}},
u34_gonfalonbaycity_base={{.062,.807,3}},
u34_stoneloregrove_base={{.497,.878,4}},
u34_systreszone_base={
{.76,.304,1},{.756,.284,1},{.732,.31,1},{.764,.323,1},{.743,.3,1},{.738,.306,1},{.196,.497,1},{.204,.497,1},{.359,.409,1},{.364,.413,1},{.531,.675,1},{.515,.691,1},{.533,.707,1},{.354,.485,1},{.351,.488,1},{.167,.647,1},{.391,.924,1},{.33,.923,1},{.33,.917,1},{.284,.88,1},{.183,.487,1},{.188,.508,1},{.201,.503,1},{.21,.505,1},{.218,.507,1},{.214,.502,1},{.196,.497,1},
{.766,.275,2},{.788,.438,2},{.776,.442,2},{.767,.275,2},{.671,.452,2},{.680,.447,2},{.691,.435,2},{.788,.447,2},{.783,.438,2},{.781,.447,2},{.786,.457,2},{.786,.468,2},{.782,.474,2},{.792,.475,2},{.785,.48,2},{.789,.482,2},{.517,.657,2},{.259,.539,2},{.276,.538,2},{.385,.489,2},{.386,.491,2},{.381,.51,2},{.384,.529,2},{.387,.56,2},{.381,.568,2},{.374,.55,2},{.287,.846,2},{.282,.836,2},{.337,.794,2},{.31,.734,2},
{.93,.314,3},{.785,.491,3},{.675,.505,3},{.663,.495,3},{.647,.481,3},{.114,.632,3},{.123,.777,3},{.185,.5,3},{.203,.381,3},{.391,.925,3},{.401,.922,3},{.417,.925,3},{.432,.926,3},{.442,.928,3},{.453,.928,3},{.461,.928,3},{.473,.921,3},{.477,.914,3},{.604,.352,3},{.613,.308,3},{.791,.493,3},{.835,.188,3},{.846,.198,3},{.857,.251,3},{.911,.269,3},{.922,.29,3},{.661,.21,3},{.662,.238,3},{.667,.123,3},{.652,.12,3},{.758,.295,1},{.772,.486,3},{.791,.493,3},{.804,.498,3},{.509,.509,3},{.515,.523,3},{.576,.537,3},{.569,.544,3},{.595,.555,3},{.601,.56,3},{.617,.572,3},{.619,.661,3},{.626,.674,3},{.609,.668,3},{.606,.682,3},{.609,.688,3},{.625,.691,3},{.480,.893,3},{.38,.92,3},{.365,.893,3},{.357,.916,3},{.346,.925,3},{.305,.916,3},{.291,.923,3},{.275,.916,3},{.278,.895,3},{.256,.876,3},{.243,.838,3},{.259,.816,3},{.246,.801,3},{.221,.806,3},{.198,.826,3},{.17,.822,3},{.159,.807,3},{.131,.806,3},{.104,.74,3},{.092,.716,3},{.096,.686,3},{.105,.66,3},{.122,.652,3},{.126,.588,3},{.13,.556,3},{.152,.545,3},{.188,.402,3},{.212,.368,3},{.25,.352,3},{.288,.336,3},
{.286,.734,4},{.788,.372,4},{.783,.367,4},{.255,.776,4},{.269,.751,4},{.282,.7,4},{.37,.716,4},{.404,.742,4},{.774,.382,4},{.774,.407,4},{.771,.415,4},{.78,.418,4},{.774,.436,4},{.765,.427,4},{.773,.423,4},{.766,.418,4},{.76,.405,4},{.783,.375,4},{.452,.579,4},{.459,.593,4},{.339,.458,4},{.355,.54,4},{.349,.555,4},{.301,.573,4},{.297,.56,4},{.258,.521,4},{.187,.637,4},{.173,.668,4},{.409,.674,4},{.409,.652,4},{.435,.725,4},{.435,.744,4},{.418,.74,4},{.394,.749,4},{.267,.783,4},{.285,.75,4},{.306,.711,4},{.282,.7,4},{.281,.723,4}},
u36_galenisland_base={{.069,.37,3},{.075,.382,3},{.092,.273,3},{.104,.267,3},{.138,.533,3},{.162,.556,3},{.192,.599,3},{.209,.117,3},{.234,.320,1},{.235,.294,1},{.236,.304,1},{.237,.312,1},{.242,.120,3},{.242,.288,1},{.250,.291,1},{.254,.313,1},{.257,.363,1},{.260,.285,1},{.270,.291,1},{.272,.299,1},{.273,.359,1},{.281,.357,1},{.287,.308,1},{.289,.345,1},{.293,.138,3},{.293,.316,1},{.295,.300,1},{.296,.335,1},{.33,.667,3},{.303,.131,3},{.313,.156,3},{.313,.727,3},{.316,.598,4},{.317,.588,4},{.321,.604,4},{.322,.589,4},{.322,.609,4},{.325,.396,1},{.327,.619,4},{.327,.679,3},{.327,.686,3},{.328,.387,1},{.328,.643,4},{.331,.148,3},{.331,.654,4},{.331,.704,3},{.535,.391,1},{.342,.142,3},{.343,.614,4},{.343,.658,4},{.346,.375,1},{.346,.648,4},{.348,.606,4},{.350,.379,1},{.350,.560,4},{.352,.449,4},{.354,.558,4},{.354,.594,4},{.357,.456,4},{.358,.445,4},{.358,.570,4},{.358,.578,4},{.369,.700,3},{.380,.137,3},{.388,.699,3},{.397,.705,3},{.398,.145,3},{.418,.169,3},{.432,.171,3},{.435,.709,3},{.438,.174,3},{.441,.155,3},{.443,.700,3},{.448,.175,3},{.453,.500,4},{.454,.494,4},{.457,.176,3},{.457,.500,4},{.461,.496,4},{.468,.171,3},{.473,.186,3},{.479,.168,3},{.489,.179,3},{.497,.669,3},{.498,.696,3},{.503,.518,3},{.509,.166,3},{.518,.652,3},{.521,.627,3},{.534,.530,3},{.539,.589,3},{.552,.567,3},{.616,.232,3},{.624,.250,3},{.625,.255,3},{.637,.275,3},{.665,.290,3},{.673,.368,3},{.685,.319,3}},
u38_necrom_base={{.274,.673,4},{.274,.661,4},{.425,.721,4},{.532,.725,4},{.034,.427,2},{.047,.461,2},{.054,.509,2},{.095,.436,2},{.167,.536,2},{.705,.779,3},{.725,.944,3},{.736,.779,3},{.759,.885,3}},
u38_apocrypha_base={{.143,.277,1},{.165,.256,1},{.177,.268,1},{.207,.286,1},{.208,.310,1},{.230,.291,1},{.249,.310,1},{.258,.328,1},{.259,.317,1},{.287,.332,1},{.288,.310,1},{.306,.285,1},{.382,.279,1},{.394,.379,1},{.395,.383,1},{.397,.296,1},{.400,.385,1},{.451,.238,1},{.452,.428,1},{.455,.241,1},{.458,.403,1},{.458,.254,1},{.459,.447,1},{.461,.263,1},{.463,.432,1},{.463,.422,1},{.482,.376,1},{.487,.330,1},{.492,.345,1},{.498,.329,1},{.525,.600,1},{.541,.553,1},{.545,.536,1},{.555,.526,1},{.556,.583,1},{.582,.475,1},{.594,.629,1},{.606,.638,1},{.607,.593,1},{.609,.391,1},{.612,.513,1},{.613,.715,1},{.615,.605,1},{.620,.658,1},{.621,.516,1},{.624,.324,1},{.630,.528,1},{.632,.647,1},{.633,.658,1},{.634,.321,1},{.646,.317,1},{.646,.689,1},{.647,.514,1},{.650,.319,1},{.650,.538,1},{.656,.321,1},{.657,.623,1},{.667,.491,1},{.671,.457,1},{.674,.477,1},{.675,.428,1},{.686,.530,1},{.693,.348,1},{.697,.350,1},{.701,.428,1},{.711,.354,1},{.719,.490,1},{.719,.357,1},{.721,.464,1},{.722,.363,1},{.730,.375,1},{.734,.381,1},{.738,.798,1},{.739,.857,1},{.750,.726,1},{.750,.813,1},{.753,.839,1},{.760,.404,1},{.761,.701,1},{.763,.811,1},{.765,.712,1},{.766,.853,1},{.766,.408,1},{.775,.694,1},{.779,.822,1},{.783,.878,1},{.783,.647,1},{.785,.675,1},{.788,.453,1},{.790,.831,1},{.792,.674,1},{.794,.742,1},{.798,.873,1},{.801,.821,1},{.815,.596,1},{.815,.868,1},{.818,.508,1},{.823,.607,1},{.827,.528,1},{.830,.557,1}},
u38_telvannipeninsula_base={{.204,.455,3},{.226,.441,3},{.234,.541,3},{.241,.589,3},{.247,.437,3},{.249,.584,3},{.250,.582,3},{.251,.578,3},{.261,.403,3},{.264,.407,3},{.266,.392,3},{.273,.387,3},{.276,.390,3},{.288,.576,2},{.291,.582,2},{.295,.585,2},{.301,.473,2},{.322,.593,2},{.327,.597,2},{.341,.425,4},{.349,.355,4},{.351,.406,4},{.352,.381,2},{.353,.362,4},{.356,.388,2},{.362,.355,4},{.362,.383,4},{.362,.589,2},{.364,.405,4},{.366,.371,4},{.374,.403,4},{.384,.708,2},{.390,.331,2},{.392,.367,4},{.409,.712,2},{.416,.486,4},{.423,.479,4},{.425,.657,2},{.443,.477,4},{.444,.302,3},{.444,.732,2},{.465,.474,4},{.510,.511,2},{.530,.748,3},{.533,.360,2},{.533,.780,3},{.534,.781,3},{.542,.740,3},{.549,.733,3},{.566,.718,3},{.585,.719,3},{.603,.462,2},{.636,.685,3},{.641,.415,2},{.645,.425,2},{.657,.419,2},{.665,.609,3},{.672,.388,2},{.672,.637,3},{.673,.401,2},{.675,.374,2},{.677,.364,2},{.684,.599,3},{.697,.354,2},{.709,.320,2},{.712,.328,2},{.714,.340,2},{.723,.322,2},{.739,.553,3},{.741,.346,2},{.765,.53,3},{.766,.376,4},{.766,.379,4},{.768,.557,3},{.77,.513,3},{.775,.514,3},{.783,.514,3},{.787,.515,3},{.802,.390,4},{.805,.502,3},{.817,.495,3},{.828,.391,4},{.849,.481,3},{.851,.470,3},{.869,.404,3},{.874,.443,3},{.876,.404,3},{.882,.429,3}},
u42_skingrad_base={{.104,.688,1},{.120,.665,1},{.794,.353,2},{.859,.539,2},{.966,.712,2},{.55,.647,1},{.628,.658,1}},
u46_base_shoresstand={{.21,.167,1},{.218,.232,1},{.134,.524,3}},
u46_sunport_base={{.55,.647,4},{.269,.469,4},{.829,.869,4},{.628,.658,4},{.623,.754,4},{.816,.896,4}},
u48_overland_base_east={
{.571,.359,1},{.58,.371,1},{.653,.417,1},{.66,.445,1},{.662,.392,1},{.663,.443,1},{.664,.478,1},{.676,.391,1},{.676,.469,1},{.696,.457,1},{.698,.45,1},{.702,.371,1},{.707,.451,1},{.727,.436,1},{.731,.429,1},{.745,.416,1},{.749,.42,1},{.75,.31,1},{.756,.316,1},{.78,.512,1},{.781,.517,1},{.788,.532,1},{.802,.289,1},{.803,.549,1},
{.62,.446,2},{.737,.352,2},{.747,.36,2},{.769,.456,2},{.77,.447,2},{.772,.449,2},{.802,.372,2},{.804,.308,2},{.805,.324,2},{.806,.322,2},{.806,.61,2},{.811,.335,2},{.812,.344,2},{.812,.353,2},
{.575,.342,3},{.577,.361,3},{.583,.382,3},{.612,.362,3},{.615,.399,4},{.655,.715,3},{.658,.693,3},{.664,.68,3},{.664,.669,3},{.672,.659,3},{.672,.659,3},{.679,.655,3},{.68,.357,3},{.687,.341,3},{.693,.662,3},{.71,.666,3},{.712,.371,3},{.72,.67,3},{.724,.382,3},{.725,.673,3},{.729,.352,3},{.73,.335,3},{.745,.308,3},{.747,.282,3},{.754,.686,3},{.759,.236,3},{.763,.47,3},{.769,.234,3},{.778,.501,3},{.782,.245,3},{.784,.468,3},{.794,.497,3},{.804,.243,3},{.816,.249,3},{.82,.237,3},
{.529,.394,4},{.542,.387,4},{.55,.416,4},{.554,.408,4},{.563,.419,4},{.581,.425,4},{.6,.397,4},{.602,.442,4},{.611,.47,4},{.617,.456,4},{.63,.445,4},{.638,.621,4},{.641,.616,4},{.642,.437,4},{.643,.625,4},{.646,.445,4},{.646,.619,4},{.697,.586,4},{.698,.573,4},{.7,.504,4},{.701,.548,4},{.701,.592,4},{.702,.559,4},{.705,.566,4},{.705,.577,4},{.706,.54,4},{.706,.605,4},{.709,.511,4},{.719,.619,4},{.72,.495,4},{.728,.495,4},{.728,.52,4},{.73,.487,4},{.734,.48,4},{.808,.289,4},{.811,.298,4},{.816,.275,4},{.87,.321,4}},
u48_overland_base_west={
{.285,.48,1},{.289,.484,1},{.295,.48,1},{.385,.453,1},{.444,.713,1},{.451,.522,1},{.452,.694,1},{.456,.692,1},{.456,.7,1},{.456,.524,1},{.475,.531,1},{.476,.53,1},{.501,.527,1},
{.256,.676,3},{.26,.46,3},{.265,.465,3},{.268,.529,3},{.27,.656,3},{.272,.707,3},{.273,.446,3},{.276,.489,3},{.281,.505,3},{.282,.554,3},{.284,.512,3},{.286,.62,3},{.291,.713,3},{.292,.644,3},{.298,.439,3},{.298,.574,3},{.309,.732,3},{.311,.598,3},{.322,.637,3},{.324,.443,3},{.331,.66,3},{.337,.389,3},{.344,.761,3},{.347,.632,3},{.351,.658,3},{.375,.626,3},{.378,.654,3},{.379,.415,3},{.383,.639,3},{.384,.764,3},{.394,.384,3},{.403,.416,3},{.414,.771,3},{.42,.367,3},{.432,.746,3},{.433,.432,3},{.435,.385,3},{.436,.491,3},{.437,.773,3},{.462,.766,3},{.473,.41,3},{.48,.468,3},{.502,.766,3},{.528,.759,3},{.544,.762,3},{.552,.727,3},{.57,.76,3},{.58,.721,3},{.599,.733,3},
{.393,.617,4},{.397,.598,4},{.398,.714,4},{.401,.561,4},{.406,.573,4},{.407,.619,4},{.408,.586,4},{.418,.614,4},{.43,.582,4},{.436,.565,4},{.436,.558,4},{.438,.545,4},{.438,.575,4},{.442,.535,4},{.444,.563,4},{.448,.568,4},{.454,.54,4},{.456,.594,4},{.464,.545,4},{.477,.594,4},{.479,.571,4},{.491,.592,4},{.506,.556,4},{.507,.567,4},{.509,.634,4},{.512,.599,4},{.517,.603,4},{.522,.622,4},{.545,.532,4},{.579,.615,4}},
velynharbor_base={{.226,.616,3},{.247,.687,3},{.266,.38,3},{.284,.789,3},{.429,.237,3},{.482,.145,1},{.505,.543,3},{.511,.366,3},{.555,.288,1},{.646,.097,1},{.733,.238,3},{.804,.191,3}},
villageofthelost_base={{.199,.467,1},{.213,.528,1},{.355,.275,1},{.388,.764,1},{.42,.635,1},{.453,.472,1},{.771,.396,1}},
vulkhelguard_base={{.356,.714,3},{.363,.704,3},{.497,.705,3},{.572,.646,3},{.671,.623,3},{.784,.771,3},{.838,.732,3}},
vvardenfell_base={
{.264,.560,1},{.278,.517,1},{.278,.507,1},{.283,.526,1},{.288,.518,1},{.290,.694,1},{.291,.532,1},{.292,.554,1},{.294,.683,1},{.295,.524,1},{.297,.732,1},{.297,.542,1},{.300,.712,1},{.300,.583,1},{.300,.598,1},{.301,.640,1},{.303,.645,1},{.303,.561,1},{.304,.693,1},{.305,.731,1},{.305,.530,1},{.305,.720,1},{.306,.591,1},{.306,.677,1},{.309,.605,1},{.309,.757,1},{.309,.658,1},{.309,.570,1},{.311,.540,1},{.312,.600,1},{.312,.688,1},{.313,.583,1},{.313,.552,1},{.313,.751,1},{.313,.669,1},{.314,.680,1},{.315,.733,1},{.318,.644,1},{.319,.598,1},{.319,.704,1},{.320,.650,1},{.321,.541,1},{.321,.573,1},{.322,.549,1},{.324,.686,1},{.324,.559,1},{.326,.603,1},{.326,.652,1},{.328,.644,1},{.328,.665,1},{.330,.586,1},{.330,.698,1},{.330,.565,1},{.331,.579,1},{.331,.596,1},{.334,.680,1},{.338,.606,1},{.338,.644,1},{.339,.656,1},{.339,.629,1},{.339,.668,1},{.347,.627,1},{.378,.784,1},{.381,.805,1},{.383,.791,1},{.390,.781,1},{.391,.802,1},{.392,.814,1},{.396,.830,1},{.401,.787,1},{.402,.777,1},{.407,.807,1},{.425,.785,1},{.440,.830,1},{.447,.821,1},{.449,.806,1},{.451,.831,1},{.537,.767,1},{.601,.610,1},{.644,.649,1},{.680,.569,1},{.688,.547,1},{.712,.797,1},{.738,.761,1},{.775,.764,1},
{.195,.302,2},{.208,.288,2},{.214,.378,2},{.220,.300,2},{.225,.378,2},{.304,.745,2},{.318,.741,2},{.324,.752,2},{.328,.745,2},{.331,.739,2},{.339,.730,2},{.347,.720,2},{.350,.709,2},{.353,.701,2},{.356,.695,2},{.367,.690,2},{.371,.681,2},{.382,.678,2},{.386,.664,2},{.390,.645,2},{.390,.640,2},{.391,.653,2},{.451,.784,2},{.465,.775,2},{.470,.788,2},{.479,.794,2},{.486,.775,2},{.489,.792,2},{.501,.774,2},{.507,.759,2},{.509,.729,2},{.514,.752,2},{.517,.731,2},{.518,.745,2},{.525,.741,2},{.526,.731,2},{.540,.745,2},{.547,.751,2},{.552,.762,2},{.559,.758,2},{.563,.697,2},{.564,.707,2},{.564,.683,2},{.565,.716,2},{.568,.730,2},{.569,.753,2},{.569,.739,2},{.573,.773,2},{.578,.779,2},{.579,.738,2},{.701,.279,2},{.703,.289,2},{.704,.261,2},{.704,.303,2},{.712,.299,2},{.712,.309,2},{.722,.299,2},{.724,.304,2},{.728,.324,2},{.730,.340,2},{.733,.352,2},{.735,.369,2},{.736,.320,2},{.736,.332,2},{.736,.338,2},{.737,.376,2},{.737,.357,2},{.743,.316,2},{.743,.378,2},{.751,.322,2},{.752,.382,2},{.758,.384,2},{.767,.379,2},{.773,.386,2},
{.103,.307,3},{.121,.312,3},{.130,.285,3},{.139,.345,3},{.146,.279,3},{.156,.367,3},{.167,.376,3},{.169,.396,3},{.170,.416,3},{.174,.275,3},{.191,.274,3},{.194,.430,3},{.206,.405,3},{.219,.432,3},{.222,.248,3},{.225,.476,3},{.231,.453,3},{.232,.508,3},{.237,.234,3},{.249,.554,3},{.252,.530,3},{.258,.226,3},{.261,.616,3},{.267,.689,3},{.268,.586,3},{.269,.646,3},{.275,.566,3},{.279,.211,3},{.280,.712,3},{.286,.668,3},{.289,.609,3},{.291,.726,3},{.291,.649,3},{.301,.762,3},{.325,.773,3},{.327,.194,3},{.330,.817,3},{.341,.785,3},{.348,.190,3},{.357,.189,3},{.365,.794,3},{.377,.194,3},{.385,.826,3},{.388,.189,3},{.397,.851,3},{.413,.180,3},{.418,.870,3},{.436,.837,3},{.437,.856,3},{.459,.832,3},{.459,.209,3},{.466,.883,3},{.470,.860,3},{.478,.229,3},{.479,.902,3},{.485,.827,3},{.495,.879,3},{.497,.230,3},{.514,.226,3},{.520,.823,3},{.532,.225,3},{.545,.816,3},{.549,.890,3},{.556,.250,3},{.558,.854,3},{.562,.830,3},{.570,.905,3},{.574,.93,3},{.577,.872,3},{.597,.824,3},{.597,.913,3},{.602,.883,3},{.615,.865,3},{.624,.235,3},{.625,.800,3},{.642,.824,3},{.645,.228,3},{.646,.891,3},{.663,.795,3},{.669,.235,3},{.678,.856,3},{.679,.776,3},{.691,.229,3},{.698,.809,3},{.704,.854,3},{.709,.253,3},{.717,.459,3},{.727,.520,3},{.738,.569,3},{.742,.264,3},{.749,.514,3},{.751,.461,3},{.752,.883,3},{.757,.291,3},{.758,.323,3},{.762,.603,3},{.763,.843,3},{.768,.927,3},{.768,.430,3},{.774,.501,3},{.780,.541,3},{.784,.376,3},{.786,.343,3},{.789,.787,3},{.794,.828,3},{.794,.864,3},{.798,.471,3},{.804,.595,3},{.811,.428,3},{.812,.566,3},{.819,.497,3},{.824,.783,3},{.827,.529,3},{.828,.629,3},{.830,.467,3},{.842,.567,3},{.846,.806,3},{.861,.600,3},{.865,.791,3},{.870,.677,3},{.872,.648,3},{.875,.568,3},{.876,.453,3},{.881,.493,3},{.883,.533,3},{.885,.708,3},{.885,.754,3},{.886,.597,3},{.887,.616,3},{.909,.518,3},
{.228,.322,4},{.230,.339,4},{.231,.310,4},{.232,.295,4},{.239,.293,4},{.242,.334,4},{.245,.371,4},{.247,.347,4},{.251,.295,4},{.253,.325,4},{.253,.243,4},{.257,.360,4},{.259,.304,4},{.261,.294,4},{.267,.308,4},{.274,.316,4},{.277,.310,4},{.397,.619,4},{.406,.608,4},{.409,.595,4},{.409,.623,4},{.414,.717,4},{.414,.615,4},{.418,.607,4},{.422,.737,4},{.424,.709,4},{.431,.717,4},{.433,.741,4},{.435,.732,4},{.439,.703,4},{.444,.746,4},{.444,.716,4},{.448,.706,4},{.450,.739,4},{.450,.726,4},{.460,.754,4},{.462,.709,4},{.471,.738,4},{.473,.757,4},{.477,.709,4},{.485,.734,4},{.490,.708,4},{.494,.720,4},{.502,.712,4},{.511,.718,4},{.518,.714,4},{.519,.653,4},{.528,.644,4},{.528,.655,4},{.541,.661,4},{.545,.634,4},{.546,.662,4},{.556,.624,4},{.561,.634,4},{.561,.671,4},{.563,.628,4},{.564,.644,4},{.566,.650,4},{.569,.659,4},{.724,.783,4},{.726,.788,4},{.734,.771,4},{.743,.788,4},{.745,.781,4},{.749,.772,4},{.752,.783,4},{.755,.786,4},{.756,.792,4},{.760,.770,4},{.763,.763,4},{.814,.659,4},{.818,.673,4},{.819,.658,4},{.823,.680,4},{.825,.668,4}},
viviccity_base={{.204,.34,3},{.253,.579,3},{.348,.45,3},{.654,.509,3},{.706,.31,3},{.728,.176,3}},
wayrest_base={{.069,.786,3},{.16,.768,3},{.393,.76,3},{.451,.763,3},{.486,.485,1},{.53,.396,2},{.538,.557,2},{.554,.671,1},{.586,.609,1},{.596,.676,1},{.747,.093,2},{.765,.874,3},{.79,.825,3},{.82,.73,3},{.854,.455,3},{.871,.17,2},{.982,.389,3}},
westernskryim_base={
{.518,.688,2},{.585,.652,2},{.4,.62,2},{.426,.528,2},{.238,.61,2},{.18,.584,2},{.388,.242,3},{.456,.686,2},{.505,.463,2},{.541,.452,2},{.457,.474,2},{.47,.485,2},{.415,.637,2},{.475,.736,2},{.473,.759,2},{.471,.709,2},{.517,.688,2},{.561,.679,2},{.596,.604,2},{.605,.574,2},{.399,.498,2},{.361,.535,2},{.346,.54,2},{.336,.546,2},{.3,.563,2},{.156,.592,2},{.265,.669,2},{.279,.679,2},{.377,.522,2},{.4,.62,2},
{.727,.339,3},{.646,.375,3},{.687,.334,3},{.458,.208,3},{.607,.323,3},{.742,.316,3},{.088,.38,3},{.135,.342,3},{.114,.359,3},{.129,.355,3},{.142,.327,3},{.174,.293,3},{.267,.273,3},{.534,.225,3},{.606,.266,3},{.323,.242,3},{.354,.248,3},{.48,.238,3},{.191,.312,3},{.205,.294,3},{.245,.277,3},{.238,.267,3},{.285,.262,3},{.709,.37,3},{.689,.355,3},{.307,.262,3},{.304,.244,3},{.313,.227,3},{.334,.247,3},{.343,.237,3},{.375,.265,3},{.377,.247,3},{.4,.253,3},{.424,.273,3},{.425,.24,3},{.443,.245,3},{.572,.208,3},{.57,.236,3},{.587,.215,3},{.612,.219,3},{.617,.249,3},{.612,.337,3},
{.676,.577,4},{.674,.583,4},{.667,.592,4},{.724,.592,4},{.726,.58,4},{.381,.628,4},{.373,.628,4},{.372,.616,4},{.665,.564,4},{.675,.563,4},{.685,.552,4},{.692,.56,4},{.705,.572,4},{.715,.576,4},{.717,.585,4},{.705,.584,4},{.695,.574,4},{.674,.563,4},{.678,.574,4},{.785,.527,4},{.767,.517,4},{.765,.506,4},{.747,.5,4},{.741,.495,4},{.342,.441,4},{.334,.421,4},{.332,.431,4}},
westwealdoverland_base={{.561,.807,1},{.562,.801,1},{.574,.477,1},{.577,.483,1},{.578,.477,1},{.625,.554,1},{.631,.568,1},{.646,.620,1},{.648,.617,1},{.703,.717,1},{.717,.708,1},{.735,.709,1},{.373,.674,4},{.380,.674,4},{.385,.678,4},{.431,.724,4},{.446,.731,4},{.447,.735,4},{.451,.713,4},{.457,.714,4},{.459,.651,4},{.538,.619,4},{.538,.624,4},{.541,.630,4},{.543,.618,4},{.548,.623,4},{.581,.389,4},{.585,.391,4},{.590,.390,4},{.596,.489,4},{.600,.376,4},{.601,.496,4},{.634,.248,4},{.638,.471,4},{.643,.475,4},{.648,.232,4},{.379,.512,2},{.388,.505,2},{.392,.490,2},{.407,.472,2},{.407,.464,2},{.411,.467,2},{.509,.658,2},{.574,.805,2},{.593,.797,2},{.614,.411,2},{.643,.412,2},{.656,.747,2},{.657,.747,2},{.657,.755,2},{.741,.712,2},{.744,.702,2},{.745,.703,2},{.747,.704,2},{.748,.712,2},{.750,.569,2},{.750,.697,2},{.754,.712,2},{.760,.598,2},{.768,.708,2},{.776,.624,2},{.783,.699,2},{.791,.701,2},{.803,.703,2},{.807,.700,2},{.807,.632,2},{.813,.633,2},{.824,.684,2},{.828,.660,2},{.842,.656,2},{.870,.673,2}},
windhelm_base={{.787,.54,3},{.79,.447,3},{.833,.558,3},{.861,.504,3},{.866,.416,3},{.951,.124,3},{.984,.231,3}},
woodhearth_base={{.1,.46,3},{.224,.556,3},{.309,.067,1},{.345,.666,3},{.376,.532,3},{.405,.787,3},{.441,.527,3},{.518,.604,4},{.531,.935,3},{.595,.806,3},{.696,.866,3},{.767,.98,3}},
wrothgar_base={{.194,.673,3},{.195,.772,4},{.198,.678,3},{.203,.789,2},{.203,.785,4},{.224,.798,4},{.225,.674,3},{.237,.779,4},{.238,.674,3},{.239,.667,3},{.244,.765,2},{.244,.818,4},{.249,.75,2},{.255,.826,4},{.262,.694,3},{.271,.669,3},{.28,.657,3},{.292,.686,3},{.306,.693,3},{.307,.67,3},{.318,.626,3},{.32,.654,3},{.321,.665,3},{.322,.6,3},{.322,.678,3},{.324,.641,3},{.326,.618,3},{.336,.679,2},{.337,.578,3},{.339,.644,2},{.339,.599,2},{.34,.734,4},{.341,.721,4},{.345,.747,4},{.346,.614,2},{.355,.568,3},{.356,.723,4},{.358,.631,2},{.361,.654,2},{.361,.849,1},{.367,.555,3},{.369,.652,2},{.373,.71,4},{.38,.559,3},{.384,.672,4},{.385,.547,3},{.386,.693,4},{.387,.515,3},{.39,.705,4},{.393,.522,3},{.394,.685,4},{.395,.542,3},{.403,.5,3},{.404,.549,2},{.407,.489,3},{.407,.552,2},{.407,.518,2},{.408,.729,1},{.414,.728,1},{.415,.498,3},{.418,.482,3},{.426,.75,1},{.428,.5,2},{.43,.523,2},{.431,.763,1},{.433,.752,1},{.442,.495,2},{.443,.771,1},{.444,.482,3},{.456,.791,1},{.457,.785,1},{.458,.781,1},{.46,.521,2},{.462,.787,1},{.464,.786,1},{.477,.443,3},{.482,.437,3},{.49,.436,3},{.49,.512,2},{.499,.424,3},{.499,.512,4},{.509,.407,3},{.522,.419,3},{.522,.391,3},{.526,.522,4},{.533,.43,4},{.533,.462,2},{.534,.419,3},{.535,.332,4},{.535,.364,4},{.536,.514,2},{.544,.373,4},{.545,.542,2},{.545,.555,2},{.547,.512,2},{.549,.4,3},{.551,.493,2},{.553,.412,4},{.556,.581,2},{.56,.391,4},{.563,.402,4},{.563,.417,4},{.564,.383,4},{.564,.383,4},{.568,.393,4},{.569,.424,4},{.572,.373,4},{.576,.638,2},{.584,.677,2},{.592,.655,2},{.598,.658,2},{.615,.656,2},{.618,.66,2},{.636,.662,2},{.644,.569,4},{.649,.547,4},{.651,.563,4},{.696,.685,2},{.714,.682,2},{.741,.355,2},{.754,.366,2},{.758,.306,2},{.76,.473,2},{.765,.487,2},{.765,.461,2},{.769,.415,2},{.77,.431,2},{.773,.393,2},{.781,.497,2},{.785,.499,2},{.79,.539,2},{.791,.504,2},{.791,.519,2},{.8,.565,2},{.804,.56,2},{.809,.555,2},{.819,.337,2},{.822,.342,2},{.827,.409,2},{.83,.559,2},{.834,.563,2},{.834,.411,2},{.835,.488,2},{.84,.564,2},{.849,.479,2},{.867,.539,2},{.869,.548,2},{.874,.47,2}}
}
end
local FishingZones={
	[2]=471,--Glenumbra
	[4]=472,--Stormhaven
	[5]=473,--Rivenspire
	[9]=477,--Stonefalls
	[10]=478,--Deshaan
	[11]=486,--Malabal Tor
	[14]=475,--Bangkorai
	[15]=480,--Eastmarch
	[16]=481,--Rift
	[17]=474,--Alik'r Desert
	[18]=485,--Greenshade
	[19]=479,--Shadowfen
	[38]=489,--Cyrodiil
	[154]=490,--Coldhabour
	[178]=483,--Auridon
	[179]=487,--Reaper's March
	[180]=484,--Grahtwood
	[501]=916,--Carglorn
	[109]=493,--Bleakrock
	[305]=491,--Stros M'Kai
	[306]=491,--Betnikh
	[307]=492,--Khenarthi's Roost
	--DLC
	[347]=1186,--Imperial City
	[380]=1340,--Wrothgar
	[443]=1351,--Hew's Bane
	[449]=1431,--Gold Coast
	[468]=1882,--Vvardenfell
	[590]=2027,--Clockwork City
	[591]=2027,--Clockwork City Brass Fortress
	[617]=2191,--Summerset
	[633]=2240,--Arteum
	[408]=2295,--Murkmire
	[682]=2412,--Northern Elsweyr
	[721]=2566,--Southern Elsweyr
	[744]=2655,--Greymoor: Western Skyrim
	[745]=2655,--Greymoor: Blackreach: Greymoor Caverns
	[784]=2861,--Markarth: The Reach
	[785]=2861,--Markarth: Blackreach: Arkthzand Cavern
	[835]=2981,--Blackwood
	[858]=3144,--Deadlands
	[884]=3269,--High Isle
	[931]=3500,--Firesong
	[960]=3636,--Necrom
	[959]=3636,--Apocrypha
	[983]=3948,--Gold Road
	[1034]=4404,--West/East Solstice
	bleakrockvillage_base=493,
	murkmire_base=2295,rootwhisper_base=2295,brightthroatvillage_base=2295,lilmothcity_base=2295,
	imperialcity_base=1186,
	wrothgar_base=1340,
	hewsbane_base=1351,
	goldcoast_base=1431,anvilcity_base=1431,kvatchcity_base=1431,
	vvardenfell_base=1882,
	clockwork_base=2027,brassfortress_base=2027,
	summerset_base=2191,lillandrill_base=2191,
	artaeum_base=2240,
	blackreach_base=2655,
	u28_blackreach_base=2861,
	u38_apocrypha_base=3636,
	u48_overland_base_west=4404,
	u48_overland_base_east=4460,
}
local FishingAchievements={[471]=true,[472]=true,[473]=true,[474]=true,[475]=true,[477]=true,[478]=true,[479]=true,[480]=true,[481]=true,[483]=true,[484]=true,[485]=true,[486]=true,[487]=true,[489]=true,[490]=true,[491]=true,[492]=true,[493]=true,[916]=true,[1186]=true,[1339]=true,[1340]=true,[1351]=true,[1431]=true,[1882]=true,[2191]=true,[2240]=true,[2295]=true,[2412]=true,[2566]=true,[2655]=true,[2861]=true,[2981]=true,[3144]=true,[3269]=true,[3500]=true,[3636]=true,[3948]=true,[4404]=true,[4460]=true}
local FishingBugFix={[473]={[3]="River"},[2027]={[8]="Oily"},[472]={[1]="Foul"}}

local ImperialCity={--Provided by remosito
imperialcity_base={
[76]={--Bosses
{.658,.383,"Glorgoloch the Destroyer / King Khrogo"},--ARENA
{.682,.615,"Lady Malygda / Ysenda Resplendent"},--Arboretum
{.505,.833,"Immolator Charr / Mazaluhad"},--TEMPLE
{.206,.679,"Amoncrul"},--NOBLES
{.182,.634,"Baron Thirsk"},--NOBLES
{.236,.359,"Zoal the Ever-Wakeful / The Screeching Matron"},--ELVEN GARDENS
{.496,.295,"Nunatak / Volghass"}},--MEMORIAL
[77]={--Respawn
--ALLIANCE_ALDMERI_DOMINION
{.647,.313,1},--ARENA
{.847,.607,1},--Arboretum
{.637,.809,1},--TEMPLE
{.295,.538,1},--NOBLE
{.345,.363,1},--ELVEN GARDENS
{.565,.195,1},--MEMORIAL
--ALLIANCE_DAGGERFALL_COVENANT
{.734,.472,3},--ARENA
{.797,.718,3},--Arboretum
{.381,.785,3},--TEMPLE
{.275,.759,3},--NOBLE
{.314,.288,3},--ELVEN GARDENS
{.541,.298,3},--MEMORIAL
--ALLIANCE_EBONHEART_PACT
{.851,.452,2},--ARENA
{.863,.533,2},--Arboretum
{.55,.72,2},--TEMPLE
{.35,.712,2},--NOBLE
{.308,.455,2},--ELVEN GARDENS
{.409,.234,2}},--MEMORIAL
}}
local AllianceColors={
[ALLIANCE_ALDMERI_DOMINION]={1,1,0,.8},
[ALLIANCE_EBONHEART_PACT]={1,.2,.2,.8},
[ALLIANCE_DAGGERFALL_COVENANT]={.2,.2,1,.8}
}
local PrecursorItems={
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
local PrecursorTooltip={
	{v=1,desc="  Alik'r Desert: Yldzuun"},
	{v=4,desc="  Alik'r Desert: Santaki"},
	{v=6,desc="  Alik'r Desert: Aldunz"},
	{v=2,desc="  Bangkorai: Klathzgar"},
	{v=3,desc="  Rift: Avancheznel"},
	{v=7,desc="  Eastmarch: Mzulft"},
	{v=8,desc="  Stonefalls: Inner Sea Armature"},
	{v=9,desc="  Deshaan: Mzithumz"},
	{v=5,desc="  Deshaan: Lower Bthanual"},
	{v=14,desc="Deshaan: Bthanual"},
	{v=10,desc="Stros M'Kai: Bthzark"},
	{v=11,desc="Brass Bortress: Mechanical Fundament"},
	{v=12,desc="Clockwork Base"},
	{v=13,desc="Brass Bortress: Machine District"}
	}
local Instruments={
[156666]=2,	--Lute of Blue Longing
[156797]=3,	--Chime of the Endless
[156798]=4,	--Tenderclaw
[156799]=5,	--Shadow of Rahjin
[156800]=6,	--Lilytongue
[156801]=7,--Sky talker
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
local InstrumentsTooltip={
	{v=2,desc="  Nchuthnkarst: Lute of Blue Longing"},
	{v=3,desc="  Blackreach: Chime of the Endless"},
	{v=4,desc="  Shadowgreen: Tenderclaw "},
	{v=5,desc="  Dragonhome: Shadow of Rahjin"},
	{v=6,desc="  Chill Wind Depths: Lilytongue"},
	{v=7,desc="  Labyrinthian: Sky talker"},
	{v=8,desc="  Western Skryim: Long Fire"},
	{v=9,desc="  Scraps: Hightmourn Dizi"},
	{v=10,desc="Western Skryim: Jarlsbane"},
	{v=11,desc="Western Skryim: King Thunder"},
	{v=12,desc="Western Skryim: Jahar Fuso'ja"},
	{v=13,desc="Blackreach: Pan Flute of Morachellis"},
	{v=14,desc="Blackreach: Reman War Drum"},
	{v=15,desc="Blackreach: Ateian Fife"},
	{v=16,desc="Western Skryim: Shiek-of-Silk"},
	{v=17,desc="Western Skryim: Kothringi Leviathan Bugle"},
	{v=18,desc="Western Skryim: Lodestone"},
	{v=19,desc="Western Skryim: Dozzen Talharpa"},
	}
local MiningSampleCollector={[7373]=1,[7375]=2,[7377]=3,[7385]=4,[7379]=5}
local MiningSampleTooltip={
	{v=1,desc="Kelbarn's Mining Samples"},
	{v=2,desc="Inguya's Mining Samples"},
	{v=3,desc="Reeh-La's Mining Samples"},
	{v=4,desc="Adanzda's Mining Samples"},
	{v=5,desc="Ghamborz's Mining Samples"},
}
local TrophyTable={--AcheventID = Trophy Table
[1712]=AncestralTombRubbing,
[1250]=WrothgarRelics,
[2099]=RelicsOfSummerset,
[1958]=PrecursorItems,
[2320]=ChronoglerTablet,
[2463]=MuralMenderFragments,
[2534]=PiecesOfHistory,
[2669]=Instruments,
[2759]=MiningSampleCollector,
}
local PortalsNames={
[1]=Loc("Oblivion_Portals"),
[2]=Loc("Dark_Fissures"),
[3]=Loc("Celestial_Rifts"),
[4]=Loc("Shadow_Fissures"),
[5]=Loc("Lava_Lashers"),
[6]=Loc("Soul_Reaper")
}
local FILTER_COUNT=33 --Amount of filters
local CustomPins={	--Types
	[1]={name="pinType_Delve_bosses",done=false,id={},pin={},maxDistance=0.05,level=30,texture="/esoui/art/icons/poi/poi_groupboss_incomplete.dds",k=1.25},--tint=ZO_ColorDef:New(1,1,1,1),
	[2]={name="pinType_Delve_bosses_done",done=true,id={},pin={},maxDistance=0.05,level=30,texture="/esoui/art/icons/poi/poi_groupboss_complete.dds",k=1.25},
	[3]={name="pinType_Skyshards",done=false,id={},pin={},maxDistance=0.05,level=100,texture="/"..AddonName.."/textures/Skyshard_1.dds",k=1.40},
--	[4]={name="pinType_Skyshards_done",done=true,id={},pin={},maxDistance=0.05,level=100,texture="/esoui/art/tutorial/gamepad/achievement_categoryicon_skyshards.dds",k=1.38},
	[5]={name="pinType_Lore_books",done=false,id={},pin={},maxDistance=0.05,level=100,texture="/"..AddonName.."/textures/Lorebook_1.dds",k=1,tint=ZO_ColorDef:New(.6,.6,1,.8)},
--	[5]={name="pinType_Lore_books_done",done=true,id={},pin={},maxDistance=0.05,level=30,texture="/"..AddonName.."/textures/Lorebook_2.dds",k=1,tint=ZO_ColorDef:New(.6,.6,1,.8)},
	[6]={name="pinType_Treasure_Maps",done=false,id={},pin={},maxDistance=0.05,level=101,texture=function(self) return self.m_PinTag.texture end,def_texture="/"..AddonName.."/textures/Treasure_1.dds",k=1.4},
	[7]={name="pinType_Treasure_Chests",done=false,id={},pin={},maxDistance=0.05,level=100,texture="/"..AddonName.."/textures/Chest_1.dds",k=1.1,tint=ZO_ColorDef:New(1,1,1,.8)},	--,tint=ZO_ColorDef:New(.8,.8,.5,.9)
	[8]={name="pinType_Unknown_POI",done=false,id={},pin={},maxDistance=0.05,level=10,texture=function(self) return self.m_PinTag.texture end,def_texture="/esoui/art/icons/poi/poi_areaofinterest_incomplete.dds",size=40,tint=ZO_ColorDef:New(.7,.7,.7,.6)},
	[9]={section=true,name="Undaunted",id={},pin={},texture="/esoui/art/icons/crafting_beer_003.dds",
		[704]={name="pinType_This_One's_On_Me",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/crafting_beer_003.dds",k=1},
		[1082]={name="pinType_Undaunted_Rescuer",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/ability_warrior_007.dds",k=1}
		},
	[10]={section=true,name="World_achievements",id={},pin={},texture="/esoui/art/progression/progression_indexicon_world_up.dds",
		[872]={name="pinType_I_like_M'aiq",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_066.dds",k=1},
		[873]={name="pinType_Lightbringer",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/miscellaneous/help_icon.dds",k=1.25},
		[716]={name="pinType_Peacemaker",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/ability_healer_017.dds",k=1},
		},
	[11]={section=true,name="Orsinium",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_wrothgar_up.dds",	--"/esoui/art/icons/store_orsiniumdlc_collectable.dds",
		[1247]={name="pinType_One_Last_Brawl",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_wrothgar_010.dds",k=1},
		[1316]={name="pinType_Orsinium_Patron",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_wrothgar_024.dds",k=1,},
		[1250]={name="pinType_Wrothgar_Relic_Hunter",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_wrothgar_008.dds",k=1},
		},
	[12]={section=true,name="Thieves_guild",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_thievesguild_up.dds",	--"/esoui/art/icons/store_thievesguilddlc_collectable.dds",
		[1383]={name="pinType_A_Cutpurse_Above",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_thievesguild_044.dds",k=1},
		[1349]={name="pinType_Breaking_And_Entering",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/perks_theives_guild_004.dds",k=1},
		},
	[13]={section=true,name="Morrowind",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_morrowind_up.dds",	--"/esoui/art/icons/store_morrowind_collectable.dds",
		[1824]={name="pinType_Vivec_Lessons",done=false,ach=true,maxDistance=0.05,level=100,texture="/"..AddonName.."/textures/Scroll_1.dds",k=1,tint=ZO_ColorDef:New(.8,.8,.8,.8)},
		[1712]={name="pinType_Ancestral_Tombs",done=false,ach=true,maxDistance=0.05,level=30,texture="/esoui/art/icons/poi/poi_crypt_incomplete.dds",k=1},
		[1827]={name="pinType_Pilgrim's_Path",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_vvardenfel_032.dds",k=1},
		},
	[14]={section=true,name="Summerset",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_summerset_up.dds",	--"/esoui/art/icons/store_summerset_collectable.dds",
		[2099]={name="pinType_Summerset_Relics",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/quest_strosmkai_open_treasure_chest.dds",k=1},
		[2211]={name="pinType_Message_in_Bottle",done=false,ach=true,maxDistance=0.05,level=100,texture="/esoui/art/icons/crafting_stoneware_bottle_003.dds",k=1},
		[2171]={name="pinType_Summerset_world_event",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/miscellaneous/help_icon.dds",k=1.25,def_texture="/esoui/art/icons/achievement_su_rds_01.dds"},
		},
	[15]={name="pinType_Time_Rifts",done=false,id={},pin={},maxDistance=0.05,level=101,texture="/"..AddonName.."/textures/Treasure_1-2.dds",k=1.8},
	[16]={name="pinType_Shrines",done=false,id={},pin={},maxDistance=0.05,level=101,texture="/esoui/art/icons/poi/poi_daedricruin_incomplete.dds",k=1.25},
	[17]={name="pinType_Fishing_Nodes",done=false,id={},pin={},maxDistance=0.05,level=101,texture="/esoui/art/icons/achievements_indexicon_fishing_up.dds",k=1.25},
-- 	[17]={name="pinType_Fishing_Nodes_done",done=true,id={},pin={},maxDistance=0.05,level=101,texture="/esoui/art/icons/achievements_indexicon_fishing_up.dds",k=1.25},
	[18]={section=true,name="pinType_Clockwork_City",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_cwc_up.dds",	--"/art/fx/texture/clockworksigil.dds",
		[1958]={name="pinType_Precursor_Maker",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/menubar/gamepad/gp_playermenu_icon_settings.dds",k=1,def_texture="/esoui/art/icons/achievement_update16_001.dds"},
		},
	[19]={section=true,name="pinType_Murkmire",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_murkmire_up.dds",	--"/esoui/art/icons/store_murkmiredlc_collectable.dds",
		[2320]={name="pinType_Chronic_Chronogler",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/inventory/gamepad/gp_inventory_icon_craftbag_stylematerial.dds",k=1,def_texture="/esoui/art/icons/achievement_murkmire_museum.dds"},
		[2341]={name="pinType_Poems_of_Nothing",done=false,ach=true,maxDistance=0.05,level=101,texture="/"..AddonName.."/textures/Scroll_1.dds",k=1},
		[2355]={name="pinType_Achievement_quests",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/tutorial/gamepad/gp_icon_new.dds",k=1},	--esoui/art/floatingmarkers/quest_icon.dds
		[2330]={name="pinType_Surreptitiously_Shadowed",done=false,ach=true,maxDistance=0.05,level=111,texture="/esoui/art/miscellaneous/help_icon.dds",k=1,def_texture="/esoui/art/icons/achievement_murkmire_shadowscale_wisdom.dds"},
		[2358]={name="pinType_Swamp_Rescuer",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/death/death_soulreservoir_icon.dds",k=1,def_texture="/esoui/art/icons/achievement_murkmire_rescue_villagers.dds"},
		[2357]={name="pinType_Vine-Tongue_Traveler",done=false,ach=true,maxDistance=0.05,level=101,texture="/"..AddonName.."/textures/Lorebook_1-2.dds",k=1,def_texture="/esoui/art/icons/mh_hedgeguardian_strang.dds"},
		},
	[20]={section=true,name="pinType_Elsweyr",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_elsweyr_up.dds",
		[2463]={name="pinType_Mural_Mender",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_els_museum_mural.dds",k=1},
		[2534]={name="pinType_Pieces_of_History",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u24_museum_tapestry.dds",k=1},
		[2619]={name="pinType_Theater_Critic",done=false,ach=true,maxDistance=0.05,level=101,texture="/"..AddonName.."/textures/Scroll_1.dds",k=1,def_texture="/esoui/art/icons/quest_book_003.dds"},
		[2621]={name="pinType_Legacy_Slayer",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u24_familyofpirates.dds",k=1},
		[2620]={name="pinType_Grappling_Bow_Pathfinder",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u24_grappletreasures.dds",k=1},
		},
	[21]={name="pinType_Volendrung",id={},pin={},maxDistance=0.05,level=30,texture="/esoui/art/miscellaneous/help_icon.dds",k=1.25},
	[22]={section=true,name="pinType_Markarth",id={},pin={},texture="/esoui/art/treeicons/tutorial_indexicon_markarth_up.dds",
		[2927]={name="pinType_Red_Eagle's_Flight",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u28_jump_flavor.dds",k=1},
		[2851]={name="pinType_Offerings_to_the_Old_Spirits",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u28_reach_flavor.dds",k=1},
		[2964]={name="pinType_A_friend_in_deed",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/ability_u26_vampire_infection_stage4.dds",k=1},
		},
	[23]={section=true,name="pinType_Greymoor",id={},pin={},texture="/esoui/art/treeicons/tutorial_indexicon_greymoor_up.dds",
		[2669]={name="pinType_Instrumental_Triumph",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/miscellaneous/help_icon.dds",k=1,def_texture="/esoui/art/icons/achievement_u26_skyrim_sounds_of_success.dds"},
		[2759]={name="Mining_Sample_Collector",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/poi/poi_mine_compete.dds",k=1,def_texture="/esoui/art/icons/achievement_u26_skyrim_minerquest.dds"},
		},
	[24]={section=true,name="pinType_Antiquities",id={},pin={},texture="/esoui/art/icons/servicetooltipicons/servicetooltipicon_antiquities.dds", k=1.40,
		[70]={name="pinType_Antiquity_Leads",done=false,maxDistance=0.05,level=101,texture="/esoui/art/icons/servicetooltipicons/servicetooltipicon_antiquities.dds", k=1.40},
		},-- this doesn't need to be 70 but it's used to dispolay hidden Leads
	[25]={section=true,name="pinType_Blackwood",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_blackwood_up.dds",
		[3083]={name="pinType_Lost_in_Wilds",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u30_flavor4.dds",k=1},
		[3081]={name="pinType_Bane_of_Sul-Xan",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u30_flavor2.dds",k=1},
		[3082]={name="pinType_Most_Admired",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u30_rds.dds",k=1},
		[74]={name="pinType_Random_Encounters",done=false,maxDistance=0.05,level=101,texture="/esoui/art/miscellaneous/help_icon.dds",k=1},
		[3080]={name="pinType_Leyawiin_Master_Burglar",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u30_flavor1.dds",k=1},
		},
	[26]={section=true,name="pinType_Imperial_City",id={},pin={},texture="/esoui/art/compass/ava_imperialcity_neutral.dds",
		[76]={name="pinType_IC_Bosses",done=false,maxDistance=0.05,level=101,texture="/esoui/art/icons/poi/poi_groupboss_incomplete.dds",k=1.25},
		[77]={name="pinType_IC_Respawns",done=false,maxDistance=0.05,level=101,texture="/esoui/art/death/death_soulreservoir_icon.dds",k=1},
		[1270]={name="pinType_Cunning_Scamp",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_ic_telvarscamp.dds",k=1},
		[1272]={name="pinType_Trove_Scamp",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_ic_treasurescamp.dds",k=1},
		},
	[27]={name="pinType_Portals",id={},pin={},maxDistance=0.05,level=30,texture="/esoui/art/icons/poi/poi_portal_complete.dds",k=1.26},
	[28]={section=true,name="pinType_High_Isle",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_highisle_up.dds",
		[3298]={name="pinType_Seeker_of_the_Green",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u34_flavor4_druid.dds",k=1},
		[3424]={name="pinType_No_Regrets",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/tutorial/gamepad/gp_icon_new.dds",k=1,def_texture="/esoui/art/icons/u34_flavor5_drunkedleap.dds"},
		[3299]={name="pinType_Inventor_of_Adventure",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/miscellaneous/help_icon.dds",k=1,def_texture="/esoui/art/icons/achievement_u34_rds.dds"},
		[3295]={name="pinType_Gonfalon_Bays_Master_Burglar",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/servicetooltipicons/servicetooltipicon_bagvendor.dds",k=1,def_texture="/esoui/art/icons/achievement_u34_flavor1_lockbox.dds"},
		},
	[29]={section=true,name="pinType_Firesong",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_firesong_up.dds",
		[3502]={name="pinType_The_Best_of_Friends",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u36_zone_flavor1.dds",k=1},
		[3503]={name="pinType_Ferret_the_Hunters",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u36_zone_flavor2.dds",k=1},
		[3504]={name="pinType_Firestarter",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u36_zone_flavor3.dds",k=1},
		[3505]={name="pinType_A_Joyous_Dance",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u36_zone_flavor4.dds",k=1},
		},
	[30]={section=true,name="pinType_Necrom",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_necrom_up.dds",
		[3678]={name="pinType_Syzygy",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u38_flavor4.dds",k=1},
		[3677]={name="pinType_Tomes_of_Uknown_Color",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u38_flavor3.dds",k=1},
		[3675]={name="pinType_Grave_Discoveries",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u38_flavor1.dds",k=1},
		[3749]={name="pinType_Slaughtered_by_Tentacles",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/u38_slaughtered_apocrypha.dds",k=1},
		},
	[31]={section=true,name="pinType_Gold_Road",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_goldroad_up.dds",
		[3968]={name="pinType_Gold_Road_Partaker",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u42_zone_flavor1.dds",k=1},
		[4040]={name="pinType_Wine_and_Warriors",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u42_rds.dds",k=1},
		[4041]={name="pinType_Minotaur_Tracker",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/u42_wandering_world_boss.dds",k=1},
		},
	[32]={section=true,name="pinType_Seasons_of_the_Worm_Cult",id={},pin={},texture="/esoui/art/treeicons/tutorial_idexicon_goldroad_up.dds",
		[4432]={name="pinType_Wanderers_of_Western_Solstice",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u46_zone_flavor1.dds",k=1},
		[4433]={name="pinType_So_Clean_in_Sunport",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u46_zone_flavor2.dds",k=1},
		[4434]={name="pinType_Solstice_Climbing_Club",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u46_zone_flavor3.dds",k=1},
		[4435]={name="pinType_Sanguine_s_Delights",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/achievement_u46_zone_flavor4.dds",k=1},
		[4455]={name="pinType_Soul Shriven_on_Solstice",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/u48_zone_flavor1.dds",k=1},
		[4456]={name="pinType_We_Were_Undaunted",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/u48_zone_flavor2.dds",k=1},
		[4457]={name="pinType_The_Legend_of_Atlorn_the_Lost",done=false,ach=true,maxDistance=0.05,level=101,texture="/esoui/art/icons/u48_zone_flavor3.dds",k=1},
		},
	[33]={name="pinType_Dynamic_Encounters",id={},pin={},maxDistance=0.05,level=100,texture="/esoui/art/icons/mapkey/mapkey_dynamic_world_event.dds",k=1.2},
	}
local PinsAva={[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true,[17]=true,[21]=true}
local PinsNirn={[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true,[9]=true,[10]=true,[11]=true,[12]=true,[13]=true,[14]=true,[15]=true,[16]=true,[17]=true,[18]=true,[19]=true,[20]=true,[22]=true,[23]=true,[24]=true,[25]=true,[27]=true,[28]=true,[29]=true,[30]=true,[31]=true,[32]=true,[33]=true}
local PinsImperial={[3]=true,[5]=true,[7]=true,[8]=true,[17]=true,[26]=true}
--	/script local name,_,_,icon=GetAchievementInfo(3295) CHAT_ROUTER:AddSystemMessage(icon)
--	/script CHAT_ROUTER:AddSystemMessage(ZO_AchievementsContentsCategoriesScrollChildZO_IconHeader12Icon:GetTextureFileName())
--	/script CHAT_ROUTER:AddSystemMessage(GetCollectibleIcon(912))
--	/script d("|t26:26:/esoui/art/icons/achievement_u46_zone_flavor3.dds|t")

local function GetSetDescription(setData)
	if setData then
		local itemLink=("|H1:item:%d:370:50:0:0:0:0:0:0:0:0:0:0:0:0:1:0:0:0:10000:0|h|h"):format(setData[1])
		local _, setName, numBonuses=GetItemLinkSetInfo(itemLink)
		local setBonuses=zo_strformat("|cEEEEEE<<1>> traits required|r\n", setData[2])
		local numRequired, Description
		for i=1, numBonuses do
			numRequired, Description=GetItemLinkSetBonusInfo(itemLink, false, i)
			Description=string.gsub(Description,"%d+ %w+ Health","|cFF2222%1|r")
			Description=string.gsub(Description,"%d+ %w+ Stamina","|c22FF22%1|r")
			Description=string.gsub(Description,"%d+ %w+ Magicka","|c5555EE%1|r")
			Description=string.gsub(Description,"%d+ Health %w+","|cFF2222%1|r")
			Description=string.gsub(Description,"%d+ Stamina %w+","|c22FF22%1|r")
			Description=string.gsub(Description,"%d+ Magicka %w+","|c5555EE%1|r")
			Description=string.gsub(Description,"%d+ Spell Damage","|c5555EE%1|r")
			Description=string.gsub(Description,"%d+ Weapon Damage","|cBBBBBB%1|r")
			Description=string.gsub(Description,"%d+ %w+ Critical","|cBB33BB%1|r")
			setBonuses=setBonuses..Description..(i<numBonuses and "\n" or "")
		end
		return zo_strformat("<<1>> set (<<2>> items)", setName, numRequired), setBonuses
	else
		return "", ""
	end
end

local function GetFishingAchievement(subzone)
--	/script local AchName=GetAchievementCriterion(2295,7) StartChatInput(AchName)
	if SavedVars.AllFish then return {[1]=true,[2]=true,[3]=true,[4]=true} end
	local id=FishingZones[subzone] or FishingZones[GetCurrentMapZoneIndex()]
	if id then
		local total={Lake=0,Foul=0,River=0,Salt=0,Oily=0,Mystic=0,Running=0}
		for i=1,GetAchievementNumCriteria(id) do
			local AchName,a,b=GetAchievementCriterion(id,i)
			if FishingBugFix[id] and FishingBugFix[id][i] then
				total[ FishingBugFix[id][i] ]=total[ FishingBugFix[id][i] ]+b-a
			else
				for water in pairs(total) do
					if string.match(AchName,"("..Loc(water)..")")~=nil then
						total[water]=total[water]+b-a
					end
				end
			end
		end
		total.Salt=total.Salt+total.Mystic total.Foul=total.Foul+total.Oily total.River=total.River+total.Running
		return {[1]=total.Foul>0,[2]=total.River>0,[3]=total.Salt>0,[4]=total.Lake>0}
	end
	return false
end

local function IsAbilityUnlocked(skillId)
    local skillType, skillLineIndex, skillIndex = GetSpecificSkillAbilityKeysByAbilityId(skillId)
    return IsSkillAbilityPurchased(skillType, skillLineIndex, skillIndex)
end

local currentLoadingCoroutine = nil
local currentLoadingMap = ""

-- Helper to stop any existing loading process
local function AbortPinLoading(i)
    EVENT_MANAGER:UnregisterForUpdate(AddonName.."_PinLoader_"..i)
    currentLoadingCoroutine = nil
end
-- Create Pin that does only whats needed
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
local MapPinCallback={
	[5]=function(i,subzone)
		local mapData=Lorebooks[subzone]
		if mapData then
			for _, pinData in pairs(mapData) do
				local AchName, iconLore, done=GetLoreBookInfo(1, pinData[3], pinData[4])
				if done==CustomPins[i].done then
					if SavedVars.ColorLore then CustomPins[i].texture = iconLore end
					customCreatePin(_G[CustomPins[i].name],{i,pinData[3], pinData[4]},pinData[1],pinData[2])
				end
			end
		end
	end,
	[6]=function(i,subzone)
		local mapData=TreasureMaps[subzone]
		if mapData then
			for _, itemData in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)) do
				if itemData and itemData.itemType==ITEMTYPE_TROPHY then
					for _, pinData in pairs(mapData) do
						if GetItemId(BAG_BACKPACK,itemData.slotIndex)==pinData[3] then
							local pinTag=pinData[4] and
								(
								type(pinData[4])=="string" and {[1]=i,[2]=itemData.slotIndex,texture="esoui/art/icons/gear_reach_"..pinData[4].."_c.dds"}
	--								or pinData[4]==4 and	--Jewelry survey
								or {[1]=i,[2]=itemData.slotIndex,texture="/"..AddonName.."/textures/Treasure_"..(itemData.stackCount>1 and 4 or 3)..".dds"}
								)
							or {[1]=i,[2]=itemData.slotIndex,texture="/"..AddonName.."/textures/Treasure_2.dds"}	--Treasure map
							CustomPins[i].tint=type(pinData[4])=="string" and ZO_ColorDef:New(1,.3,.3,1) or nil
							pinTag.icon=itemData.iconFile
							customCreatePin(_G[CustomPins[i].name],pinTag,pinData[1],pinData[2])
							if LastZone~=subzone then
								LastZone=subzone
								d('You can find "'..itemData.name..'" in this zone')
							end
						end
					end
				end
			end
		end
	end,
	[7]=function(i,subzone)
		local id=_G[CustomPins[i].name]
		local mapData=ChestData[subzone]
		local x,y=GetMapPlayerPosition("player")
		local mult=GetMapContentType()==MAP_CONTENT_DUNGEON and 4 or 1
		if mapData then
			local FindersKeepers=IsAbilityUnlocked(74580)
			for chType, chData in pairs(mapData) do
				for chest, pinData in pairs(chData) do
					if math.abs(pinData[1]-x)<ChestsRange*mult and math.abs(pinData[2]-y)<ChestsRange*mult then
						if chType==2 and FindersKeepers then
							CustomPins[i].tint=ZO_ColorDef:New(.6,.6,1,.8)
							customCreatePin(id,{i,pinData[1], pinData[2]},pinData[1],pinData[2])
						elseif chType==1 then
							CustomPins[i].tint=ZO_ColorDef:New(1,1,1,.8)
							customCreatePin(id,{i,pinData[1], pinData[2]},pinData[1],pinData[2])
						end
					end
				end
			end
			CustomPins[i].tint=ZO_ColorDef:New(1,1,1,.8)
		end
		mapData=CustomChestData[subzone]
		if mapData then
			CustomPins[i].tint=ZO_ColorDef:New(.4,1,.4,.8)
			for chest, pinData in pairs(mapData) do
				if math.abs(pinData[1]-x)<ChestsRange*mult and math.abs(pinData[2]-y)<ChestsRange*mult then
					customCreatePin(id,{i,pinData[1], pinData[2]},pinData[1],pinData[2])
				end
			end
			CustomPins[i].tint=ZO_ColorDef:New(1,1,1,.8)
		end
	end,
	[8]=function(i,subzone)
		local zoneIndex=GetCurrentMapZoneIndex()
		local mapData=UnknownPOI[GetZoneId(zoneIndex)]
		for poiIndex=1,GetNumPOIs(zoneIndex) do
			local poiType=GetPOIType(zoneIndex, poiIndex)
			if poiType~=7 then -- no Houses
				local poiName = GetPOIInfo(zoneIndex, poiIndex)
				if poiName~="" then
					local normalizedX, normalizedY, _, icon, _, _, isDiscovered= GetPOIMapInfo(zoneIndex, poiIndex)
					local extras=0 -- 1= mundus, 2= SetCrafting
					if icon:find("mundus") then extras = 1 end
					if icon:find("crafting") then extras = 2 end
					--check if data is missing
					if extras==1 or extras==2 then if not mapData or not mapData[poiIndex] then extras=0 end end
					local pinTag={[1]=i,name=poiName,texture=icon}
					if extras==1 then	--Mundus
						pinTag.desc=MundusDescription[ mapData[poiIndex] ]
					elseif extras==2 then--Crafting station
						pinTag.name,pinTag.desc=GetSetDescription(mapData[poiIndex])
					end
					--Unknown POI
					if not isDiscovered and (normalizedX>0 or normalizedY>0) then
						local id=_G[CustomPins[i].name] customCreatePin(id,pinTag,normalizedX,normalizedY)
						local size=(BUI and BUI.name=="BanditsUserInterface" and BUI.init.MiniMap) and 40*BUI.Vars.PinScale/100 or 40 ZO_MapPin.PIN_DATA[id].size=size
					elseif extras==1 or extras==2 then	--Mundus, Crafting station known
						local id=_G[CustomPins[i].name] customCreatePin(id,pinTag,normalizedX,normalizedY)
						local size=(BUI and BUI.name=="BanditsUserInterface" and BUI.init.MiniMap) and 40*BUI.Vars.PinScale/100 or 40 ZO_MapPin.PIN_DATA[id].size=size
					end
				end
			end
		end
	end,
	[15]=function(i,subzone)--Psijic portals
		local mapData=TimeBreach[subzone]
		local level=GetSkillLineXPInfo(5,PsijicSkillLine)
		if mapData then
			for i1,pinData in ipairs(mapData) do
				if pinData[3]==level/10+2 and not (SavedVars.TimeBreachClosed[subzone] and SavedVars.TimeBreachClosed[subzone][i1]) then
					customCreatePin(_G[CustomPins[i].name],{i,pinData[3], pinData[4]},pinData[1],pinData[2])
				end
			end
		end
	end,
	[16]=function(i,subzone)
		local mapData=Shrines[subzone]
		if mapData then
			for i1,pinData in pairs(mapData) do
				CustomPins[i].texture=ShrineIcon[ pinData[3] ]
				customCreatePin(_G[CustomPins[i].name],{[1]=i,texture=ShrineIcon[ pinData[3] ]},pinData[1],pinData[2])
			end
		end
	end,
	[17]=function(i,subzone)
		if currentLoadingCoroutine ~= nil then
			if currentLoadingMap == subzone then return end
			AbortPinLoading(i)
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
		-- Add data(pins) to workQueue so we have 1 big table to process
		for _, name in ipairs(subzonesToProcess) do
			local mapData = FishingNodes[name]
			local achStatus = GetFishingAchievement(name)
			if mapData and achStatus then
				for ii = 1, #mapData do
					local pinData = mapData[ii]
					if achStatus[pinData[3]] then
						workQueue[#workQueue+1] = pinData
					end
				end
			end
		end
		local pinIndex = 1
		local frameBudget = 0.1

		currentLoadingCoroutine = function()
			local startTime = GetGameTimeSeconds()
			while pinIndex <= #workQueue do
				local pinData = workQueue[pinIndex]
					CustomPins[i].texture=FishIcon[ pinData[3] ]
					customCreatePin(_G[CustomPins[i].name],{[1]=i,texture=FishIcon[ pinData[3] ]},pinData[1],pinData[2])
					pinIndex = pinIndex + 1
				if pinIndex % 10 == 0 then
					if (GetGameTimeSeconds() - startTime) > frameBudget then
						return
					end
				end
			end
			AbortPinLoading(i)
		end

		-- Start Coroutine
		EVENT_MANAGER:RegisterForUpdate(AddonName.."_PinLoader_"..i, 0, function(i)
			if currentLoadingCoroutine then
				currentLoadingCoroutine()
			else
				AbortPinLoading(i)
			end
		end)
	end,
	[21]=function(i,subzone)
		local mapData=Volendrung[subzone]
		if mapData then
			for i1,pinData in pairs(mapData) do
				customCreatePin(_G[CustomPins[i].name],{[1]=i,name="Volendrung"..i1},pinData[1],pinData[2])
			end
		end
	end,
	[27]=function(i,subzone)--Portals
		local mapData=Achievements[subzone]
		if mapData then
			mapData=mapData[i]
			if mapData then
				for i1,pinData in pairs(mapData) do
					customCreatePin(_G[CustomPins[i].name],{[1]=i,name=PortalsNames[pinData[3]]},pinData[1],pinData[2])
				end
			end
		end
	end,
	[33]=function(i,subzone)--Dynamic Encounters
		local mapData=Achievements[subzone]
		if mapData then
			mapData=mapData[i]
			if mapData then
				for i1,pinData in pairs(mapData) do
					customCreatePin(_G[CustomPins[i].name],{[1]=i,name=Loc("Dynamic_Encounters")},pinData[1],pinData[2])
				end
			end
		end
	end,
	[70]=function(i,subzone)
		local mapData=Achievements[subzone]
		if mapData then
			mapData=mapData[i]
			if mapData then
				for i1,pinData in pairs(mapData) do
					if GetNumAntiquitiesRecovered(pinData[3])<1 then	--and not DoesAntiquityHaveLead(pinData[3]) then
						customCreatePin(_G[CustomPins[i].name],{[1]=i,name=ZO_CachedStrFormat("<<C:1>>",GetAntiquityName(pinData[3]))},pinData[1],pinData[2])
					end
				end
			end
		end
	end,
	[74]=function(i,subzone)--Blackwood random encounters
		local mapData=Achievements[subzone]
		if mapData then
			mapData=mapData[i]
			if mapData then
				for i1,pinData in pairs(mapData) do
					customCreatePin(_G[CustomPins[i].name],{[1]=i,name="Random encounter"},pinData[1],pinData[2])
				end
			end
		end
	end,
	[76]=function(i,subzone)--Imperial City bosses
		local mapData=ImperialCity[subzone]
		if mapData then
			mapData=mapData[i]
			if mapData then
				for i1,pinData in pairs(mapData) do
					customCreatePin(_G[CustomPins[i].name],{[1]=i,name=pinData[3]},pinData[1],pinData[2])
				end
			end
		end
	end,
	[77]=function(i,subzone)--Imperial City player respawns
		local mapData=ImperialCity[subzone]
		if mapData then
			mapData=mapData[i]
			if mapData then
				for i1,pinData in pairs(mapData) do
					CustomPins[i].tint=ZO_ColorDef:New(unpack(AllianceColors[ pinData[3] ]))
					customCreatePin(_G[CustomPins[i].name],{[1]=i,name="ImperialCityRespawn"..i1},pinData[1],pinData[2])
				end
			end
		end
	end,
	[873]=function(i,subzone)--Lightbringer
		local mapData=Achievements[subzone]
		if mapData then
			mapData=mapData[i]
			if mapData then
				for _,pinData in pairs(mapData) do
					local Completed
					local zone=ZoneAchievement[subzone]
					if zone then
						local _,c1,r1=GetAchievementCriterion(873,zone)
						local _,c2,r2=GetAchievementCriterion(871,zone)
						local _,c3,r3=GetAchievementCriterion(869,zone)
						Completed=(c1+c2+c3)>=(r1+r2+r3)
					end
					if not Completed then
						customCreatePin(_G[CustomPins[i].name],{i,pinData[3],pinData[4]},pinData[1],pinData[2])
					end
				end
			end
		end
	end,
	[1383]=function(i,subzone)
		local mapData=Achievements[subzone]
		if mapData then
			mapData=mapData[i]
			if mapData then
				for _,pinData in pairs(mapData) do
					local _,c1,r1=GetAchievementCriterion(pinData[3],pinData[4])
					local Completed=c1>=r1
					if SavedVars.Show[i] then Completed=false end
					if Completed==CustomPins[i].done then
						customCreatePin(_G[CustomPins[i].name],{pinData[3], pinData[4]},pinData[1],pinData[2])
					end
				end
			end
		end
	end,
}

local function MapPinAddCallback(i)
--	d("["..tostring(i).."] id="..tostring(PinId[i]).." enabled:"..tostring(PinManager:IsCustomPinEnabled(PinId[i])))
	if not CustomPins[i] then d("MapPins: "..tostring(i).." is wrong pin type.") return end
	if UpdatingMapPin[i]==true or GetMapType()>MAPTYPE_ZONE or not PinManager:IsCustomPinEnabled(PinId[i]) then return end
	local MapContentType=GetMapContentType()
	if i==5 and MapContentType==MAP_CONTENT_DUNGEON and IsUnitUsingVeteranDifficulty("player") then return end
	if not IsPlayerActivated() then
		UpdatingMapPin[i]=true
		EVENT_MANAGER:RegisterForEvent(AddonName.."_MapPin_"..i,EVENT_PLAYER_ACTIVATED,
			function()
				EVENT_MANAGER:UnregisterForEvent(AddonName.."_MapPin_"..i,EVENT_PLAYER_ACTIVATED)
				UpdatingMapPin[i]=false MapPinAddCallback(i)
			end)
		return
--[[
	elseif UpdatingMapPin[i]~=2 then
		UpdatingMapPin[i]=true
		zo_callLater(function()UpdatingMapPin[i]=2 MapPinAddCallback(i)end,250)
		return
--]]
	end
	UpdatingMapPin[i]=true
--	pl("Map pin "..i.." updating")

	local subzone = GetMapTileTexture():match("[^\\/]+$"):lower():gsub("%.dds$", ""):gsub("_[0-9]+$", "")
	if MapPinCallback[i] then
		MapPinCallback[i](i,subzone)
	elseif i<=4 then
		local mapData
		if i==1 or i==2 then
			mapData=Bosses[subzone]
			if mapData then
				for _,pinData in pairs(mapData) do
					local AchName,Completed,Required=GetAchievementCriterion(pinData[3],pinData[4])
					if (Completed==Required)==CustomPins[i].done then
						PinManager:CreatePin(_G[CustomPins[i].name],{i,pinData[3],pinData[4],pinData[5]},pinData[1],pinData[2])
					end
				end
			end
		elseif i==3 or i==4 then
			local zoneId=GetZoneId(GetCurrentMapZoneIndex())
			if dumbSkyshardFix[zoneId] then zoneId=dumbSkyshardFix[zoneId] end
			-- Table with skyshard achemevements related to zone
			local SkyshardAchievements = SkyshardZoneAchievements[zoneId]
			if not SkyshardAchievements then
				--Incase we are in a delve this grabs the upper zone
				zoneId=GetParentZoneId(zoneId)
				if dumbSkyshardFix[zoneId] then zoneId=dumbSkyshardFix[zoneId] end
				SkyshardAchievements=SkyshardZoneAchievements[zoneId] 
			end
			if SkyshardAchievements then
				local skyshardIndex=0
				for _,AchievementId in pairs(SkyshardAchievements) do
					for criterionIndex=1,GetNumSkyshardsInAchievement(AchievementId) do
						skyshardIndex=skyshardIndex+1
						local skyshardId=GetZoneSkyshardId(zoneId,skyshardIndex)
						local Completed=GetSkyshardDiscoveryStatus(skyshardId)
						if (Completed==2)==CustomPins[i].done then
							local normalizedX,normalizedY,inMap=GetNormalizedPositionForSkyshardId(skyshardId)
							if inMap and normalizedX > 0 and normalizedX < 1 and normalizedY > 0 and normalizedY < 1 then
								PinManager:CreatePin(_G[CustomPins[i].name],{i,AchievementId,criterionIndex,skyshardId},normalizedX,normalizedY)
							end
						end
					end
				end
			end
			--Create pins for those that are on delves
			mapData=SkyShards[subzone]
			if mapData then
				for _,pinData in pairs(mapData) do
					local Completed=GetSkyshardDiscoveryStatus(pinData[5])
					if (Completed==2)==CustomPins[i].done then
						PinManager:CreatePin(_G[CustomPins[i].name],{i,pinData[3],pinData[4],pinData[5]},pinData[1],pinData[2])
					end
				end
			end
		end
	elseif i>FILTER_COUNT then
		local mapData=Achievements[subzone]
		if mapData then
			mapData=mapData[i]
			if mapData then
				for _,pinData in pairs(mapData) do
					local Completed
					if pinData[3] then
						local _,c1,r1=GetAchievementCriterion(i,pinData[3])
						Completed=c1>=r1
					else
						Completed=IsAchievementComplete(i)
					end
					if SavedVars.Show[i] then Completed=false end
					local HaveItem=AchievementItems[i] and AchievementItems[i][ pinData[3] ] and true or false
					if Completed==CustomPins[i].done and HaveItem==CustomPins[i].done then
--						if HaveItem~=CustomPins[i].done then CustomPins[11].tint=ZO_ColorDef:New(1,.1,.4,.8) else CustomPins[11].tint=ZO_ColorDef:New(1,1,1,1) end
						customCreatePin(_G[CustomPins[i].name],{i,pinData[3]},pinData[1],pinData[2])
					end
				end
			end
		end
	end
	UpdatingMapPin[i]=false
end

local function CompassPinAddCallback(i)
	if UpdatingCompassPin[i] or GetMapType()>MAPTYPE_ZONE or not PinManager:IsCustomPinEnabled(PinId[i]) then return end
	local MapContentType=GetMapContentType()
	if i==5 and MapContentType==MAP_CONTENT_DUNGEON and IsUnitUsingVeteranDifficulty("player") then return end
	UpdatingCompassPin[i]=true
	if not IsPlayerActivated() then
		EVENT_MANAGER:RegisterForEvent(AddonName.."_CompassPin_"..i,EVENT_PLAYER_ACTIVATED,
			function()
				EVENT_MANAGER:UnregisterForEvent(AddonName.."_CompassPin_"..i,EVENT_PLAYER_ACTIVATED)
				UpdatingCompassPin[i]=false
				CompassPinAddCallback(i)
			end)
		return
	end
--	pl("Compass pin "..i.." updating")
	local subzone = GetMapTileTexture():match("[^\\/]+$"):lower():gsub("%.dds$", ""):gsub("_[0-9]+$", "")
	if i==5 then
		local mapData=Lorebooks[subzone]
		if mapData then
			for _, pinData in pairs(mapData) do
				local AchName, _, done=GetLoreBookInfo(1, pinData[3], pinData[4])
				if done==CustomPins[i].done and AchName~="" then
					COMPASS_PINS.pinManager:CreatePin(CustomPins[i].name,AchName..tostring(pinData[1]),pinData[1],pinData[2])
				end
			end
		end
	elseif i==6 then
		local mapData=TreasureMaps[subzone]
		if mapData then
			for _, itemData in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)) do
				if itemData and itemData.itemType==ITEMTYPE_TROPHY then
					for _, pinData in pairs(mapData) do
						if GetItemId(BAG_BACKPACK,itemData.slotIndex)==pinData[3] then
							COMPASS_PINS.pinManager:CreatePin(CustomPins[i].name,itemData.name,pinData[1],pinData[2])
						end
					end
				end
			end
		end
	elseif i==7 then
		local mapData=ChestData[subzone]
		if mapData then
			local FindersKeepers=IsAbilityUnlocked(74580)
			for chType, chData in pairs(mapData) do
				for chest, pinData in pairs(chData) do
					if chType==1 or (chType==2 and FindersKeepers) then
						COMPASS_PINS.pinManager:CreatePin(CustomPins[i].name,"Chest_"..subzone.."_"..chType.."_"..chest,pinData[1],pinData[2])
					end
				end
			end
		end
		mapData=CustomChestData[subzone]
		if mapData then
			for chest, pinData in pairs(mapData) do
				COMPASS_PINS.pinManager:CreatePin(CustomPins[i].name,"Chest_"..subzone.."_3_"..chest,pinData[1],pinData[2])
			end
		end
	elseif i==15 then
		local mapData=TimeBreach[subzone]
		local level=GetSkillLineXPInfo(5,PsijicSkillLine)
		local num=1
		if mapData then
			for i1,pinData in ipairs(mapData) do
				if pinData[3]==level/10+2 and not (SavedVars.TimeBreachClosed[subzone] and SavedVars.TimeBreachClosed[subzone][i1]) then
					COMPASS_PINS.pinManager:CreatePin(CustomPins[i].name,"TimeRift"..num,pinData[1],pinData[2])
					num=num+1
				end
			end
		end
	elseif i>FILTER_COUNT then
		local mapData=Achievements[subzone]
		local num=1
		if mapData then
			mapData=mapData[i]
			if mapData then
				for _,pinData in pairs(mapData) do
					local AchName,Completed=pinData[3] or "",nil
					if i==873 then --Lightbringer
						local zone=ZoneAchievement[subzone]
						if zone then
							AchName="Lightbringer"
							local _,c1,r1=GetAchievementCriterion(873,zone)
							local _,c2,r2=GetAchievementCriterion(871,zone)
							local _,c3,r3=GetAchievementCriterion(869,zone)
							Completed=(c1+c2+c3)>=(r1+r2+r3)
						end
					elseif i==1383 then
						local name,c1,r1=GetAchievementCriterion(pinData[3],pinData[4])
						AchName=name
						Completed=c1>=r1
					elseif pinData[3] then
						local name,c1,r1=GetAchievementCriterion(i,pinData[3])
						AchName=name
						Completed=c1>=r1
					else
						Completed=IsAchievementComplete(i)
					end
					if SavedVars.Show[i] then Completed=false end
					local HaveItem=(AchievementItems[i] and AchievementItems[i][pinData[3] ]) and true or false
					if Completed==CustomPins[i].done and HaveItem==CustomPins[i].done then
						COMPASS_PINS.pinManager:CreatePin(CustomPins[i].name,AchName..num,pinData[1],pinData[2])
						num=num+1
					end
				end
			end
		end

	end
	UpdatingCompassPin[i]=false
end

local function AddCompassCustomPin(id,i)
	if COMPASS_PINS and (i==5 or i==6 or i==7 or i==15 or i>FILTER_COUNT) then
		local pin=CustomPins[i].filter or i
		if SavedVars[pin] then
--			pl("["..id.."] Compass pin "..i.." enabled")
			local CompassPinLayout={maxDistance=0.05,level=30,size=40,texture=(type(CustomPins[i].texture)=="string" and CustomPins[i].texture or "/"..AddonName.."/textures/Treasure_1.dds")}
			COMPASS_PINS:AddCustomPin(CustomPins[i].name, function() CompassPinAddCallback(i) end, CompassPinLayout)
			COMPASS_PINS:RefreshPins(CustomPins[i].name)
		else
			COMPASS_PINS.pinManager:RemovePins(CustomPins[i].name)
--			pl("["..id.."] Compass pin "..i.." disabled")
		end
	end
end

local function ScanInventory()
	for _, itemData in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)) do
		if itemData and itemData.itemType==ITEMTYPE_TROPHY then
			local itemId=GetItemId(BAG_BACKPACK,itemData.slotIndex)
			for achId,achTable in ipairs(TrophyTable) do
				if achTable[itemId] then
					AchievementItems[achId][achTable[itemId] ]=true
					break
				end
			end
		end
	end
end

--Events
local function OnBackpackChanged(bagId,_,slotData)
    if bagId ~= BAG_BACKPACK or UpdatingMapPin[6] then return end
    UpdatingMapPin[6] = true
    zo_callLater(function()
        UpdatingMapPin[6] = false
        PinManager:RefreshCustomPins(_G[CustomPins[6].name])
        if COMPASS_PINS then COMPASS_PINS:RefreshPins(CustomPins[6].name) end
    end, 1000)
end

local function OnLootReceived(_, receivedBy, itemName, quantity, itemSound, lootType, self, _, questItemIcon, itemId)
	if lootType~=LOOT_TYPE_ITEM and lootType~=LOOT_TYPE_QUEST_ITEM then return end
	for achId,achTable in ipairs(TrophyTable) do
		if achTable[itemId] then
			AchievementItems[achId][achTable[itemId] ]=true
			PinManager:RefreshCustomPins(_G[CustomPins[achId].name])
			if COMPASS_PINS then COMPASS_PINS:RefreshPins(CustomPins[achId].name) end
			break
		end
	end
end

local function OnAchievementUpdate(achievementId,link)
	LastAchivement=achievementId
	local function RefreshPins(name)
		EVENT_MANAGER:RegisterForUpdate("CallLater_"..name, 1000,
		function()
			EVENT_MANAGER:UnregisterForUpdate("CallLater_"..name)
			PinManager:RefreshCustomPins(name)
			if COMPASS_PINS then COMPASS_PINS:RefreshPins(name) end
		end)
	end
	if BossesAchievements[achievementId] then -- Delve bosses
		if SavedVars[1] then RefreshPins(_G[CustomPins[1].name]) end
		if SavedVars[2] then RefreshPins(_G[CustomPins[2].name]) end
	elseif FishingAchievements[achievementId] and SavedVars[17] then -- Fishing
		RefreshPins(_G[CustomPins[17].name])
	elseif CustomPins[achievementId] and CustomPins[achievementId].ach then -- Achievements
		RefreshPins(_G[CustomPins[achievementId].name])
	elseif achievementId==1379 or achievementId==1380 or achievementId==1381 or achievementId==1382 then -- A Cutpurse Above Achievement
		RefreshPins(_G[CustomPins[1383].name])	
	end
end
local function OnSkyshardsUpdated()
    PinManager:RefreshCustomPins(_G[CustomPins[3].name])
    if COMPASS_PINS then COMPASS_PINS:RefreshPins(CustomPins[3].name) end
end
local function OnBookLearned(_,categoryIndex)
	if categoryIndex==1 then
	PinManager:RefreshCustomPins(_G[CustomPins[5].name])
	if COMPASS_PINS then COMPASS_PINS:RefreshPins(CustomPins[5].name) end
	end
end

local function CheckChestData(x,y,zone,subzone)
	if not zone then return end
	local delta=subzone and .01 or .003
	local mapData=ChestData[zone]
	if mapData then
		for chType, chData in pairs(mapData) do
			for i,data in pairs(chData) do
				if math.abs(data[1]-x)<delta and math.abs(data[2]-y)<delta then
					return true
				end
			end
		end
	end

	mapData=CustomChestData[zone]
	if mapData then
		for i,data in pairs(mapData) do
			if math.abs(data[1]-x)<delta and math.abs(data[2]-y)<delta then
				return true
			end
		end
	end

	return false
end

local function CheckQuestData(x,y,zone)
	if not zone then return end
	local delta=0.03
	mapData=CustomChestData[zone]
	if mapData then
		for i,data in pairs(mapData) do
			if math.abs(data[1]-x)<delta and math.abs(data[2]-y)<delta then
				return true
			end
		end
	end
	return false
end

local function CheckThievesTrove(x,y,zone)
	if not zone then return end
	local delta=0.014
	local mapData=ChestData[zone]
	if mapData then
		for chType, chData in pairs(mapData) do
			for i,data in pairs(chData) do
				if math.abs(data[1]-x)<delta and math.abs(data[2]-y)<delta then
					return true
				end
			end
		end
	end
	mapData=CustomThievesTrove[zone]
	if mapData then
		for i,data in pairs(mapData) do
			if math.abs(data[1]-x)<delta and math.abs(data[2]-y)<delta then
				return true
			end
		end
	end
	return false
end

local function OnQuestAdded(_,_,questName)
	if GetMapType()~=MAPTYPE_ZONE then return end
	local x,y,_=GetMapPlayerPosition("player") x=math.floor(x*10000)/10000 y=math.floor(y*10000)/10000
	local subzone = GetMapTileTexture():match("[^\\/]+$"):lower():gsub("%.dds$", ""):gsub("_[0-9]+$", "")
	local function AddQuest()
		for i=GetNumJournalQuests(),1,-1 do
			local _questName,_,_,_,_,_,_,_,_,_questType=GetJournalQuestInfo(i)
			if questName==_questName then
				if not CustomQuestData[subzone] then CustomQuestData[subzone]={} end
				table.insert(CustomQuestData[subzone], {x,y,_questType,questName})
				d("New quest added at "..("%05.02f"):format(zo_round(x*10000)/100).."x"..("%05.02f"):format(zo_round(y*10000)/100)..": "..questName.." (".._questType..")" )
				break
			end
		end
	end
	if not CheckQuestData(x,y,subzone) then
		zo_callLater(function()AddQuest()end,250)
	end
end

local function OnInteract(_,result,TargetName)
	if result~=CLIENT_INTERACT_RESULT_SUCCESS then return end
	if SavedVars[7] and IsThievesTrove[TargetName] then
		local zone = GetMapTileTexture():match("[^\\/]+$"):lower():gsub("%.dds$", ""):gsub("_[0-9]+$", "")
		if zone then
			local x,y,_=GetMapPlayerPosition("player") x=math.floor(x*10000)/10000 y=math.floor(y*10000)/10000
			if not CheckThievesTrove(x,y,zone) then
				if not CustomThievesTrove[zone] then CustomThievesTrove[zone]={} end
				table.insert(CustomThievesTrove[zone], {x,y})
				d("New thieves trove found at "..("%05.02f"):format(zo_round(x*10000)/100).."x"..("%05.02f"):format(zo_round(y*10000)/100))
			end
		end
	elseif SavedVars[7] and IsChest[TargetName] then
		ChestsLooted=ChestsLooted+1
		local zone = GetMapTileTexture():match("[^\\/]+$"):lower():gsub("%.dds$", ""):gsub("_[0-9]+$", "")
		if zone then
			local x,y,_=GetMapPlayerPosition("player") x=math.floor(x*10000)/10000 y=math.floor(y*10000)/10000
			local subzone=(GetMapType()==MAPTYPE_SUBZONE or GetMapContentType()==MAP_CONTENT_DUNGEON)
			if not CheckChestData(x,y,zone,subzone) then
				if not CustomChestData[zone] then CustomChestData[zone]={} end
				table.insert(CustomChestData[zone], {x,y})
				d("New chest found at "..("%05.02f"):format(zo_round(x*10000)/100).."x"..("%05.02f"):format(zo_round(y*10000)/100) )
			end
		end
	elseif SavedVars[15] and IsTimeBreach[TargetName] then
		local zone = GetMapTileTexture():match("[^\\/]+$"):lower():gsub("%.dds$", ""):gsub("_[0-9]+$", "")
		if zone then
			local x,y,_=GetMapPlayerPosition("player") x=math.floor(x*10000)/10000 y=math.floor(y*10000)/10000
			local delta=0.03
			mapData=TimeBreach[zone]
			if mapData then
				for i,data in ipairs(mapData) do
					if math.abs(data[1]-x)<delta and math.abs(data[2]-y)<delta then
						if not SavedVars.TimeBreachClosed[zone] then SavedVars.TimeBreachClosed[zone]={} end
						SavedVars.TimeBreachClosed[zone][i]=true
						PinManager:RefreshCustomPins(_G[CustomPins[15].name])
						if COMPASS_PINS then COMPASS_PINS:RefreshPins(CustomPins[15].name) end
					end
				end
			end
		end
	end
--	CHAT_ROUTER:AddSystemMessage(TargetName)
end

local function TrackChestsRange()
--	if IsUnitInCombat('player') then return end
	PinManager:RefreshCustomPins(PinId[7])
end
--AutoCalls refresh on chest Pins
local function RegisterChestRefresh() 	
	local lastX ,lastY = 0, 0
	local lastMap = nil
	EVENT_MANAGER:RegisterForUpdate("MapPins_Chest_Refresh",5000, function()
		local x,y=GetMapPlayerPosition("player")
		if not x or not y then return end
		local map = GetMapTileTexture()
		if map ~= lastMap then
			lastMap = map
			lastX,lastY = x,y
			TrackChestsRange()
			return
		end
		local range=.05
		if GetMapContentType() == MAP_CONTENT_DUNGEON then range=.15 end
		local dx=lastX-x
		local dy=lastY-y
		if dx*dx + dy*dy > range*range then
			lastX,lastY = x,y
			TrackChestsRange()
		end
	end)   
end

local function ResizePins(minimap)
	ZO_MapPin.PIN_DATA[_G[CustomPins[8].name]].size=minimap and 40*BUI.Vars.PinScale/100 or 40	--Unknown POI
	ZO_MapPin.PIN_DATA[_G[CustomPins[17].name]].size=minimap and 10 or SavedGlobal.pinsize	--Fishing nodes
--	d("Unknown POIs size are resized to "..(minimap and "minimap" or "world map"))
end

local function RegisterEvents()
	EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_ACHIEVEMENT_UPDATED,function(_,achievementId,link) OnAchievementUpdate(achievementId)end)
	EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_ACHIEVEMENT_AWARDED,function(_,_,_,achievementId,link) OnAchievementUpdate(achievementId)end)
	if SavedVars[3] then
        EVENT_MANAGER:RegisterForEvent(AddonName, EVENT_SKYSHARDS_UPDATED, OnSkyshardsUpdated)
    else
        EVENT_MANAGER:UnregisterForEvent(AddonName, EVENT_SKYSHARDS_UPDATED)
    end
	if SavedVars[5] then
		EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_LORE_BOOK_LEARNED, OnBookLearned)
	else
		EVENT_MANAGER:UnregisterForEvent(AddonName,EVENT_LORE_BOOK_LEARNED)
	end
	if SavedVars[6] then
--		EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_LOOT_RECEIVED, OnLootReceived)
		zo_callLater(function()
			SHARED_INVENTORY:RegisterCallback("SlotAdded", OnBackpackChanged)
			SHARED_INVENTORY:RegisterCallback("SlotRemoved", OnBackpackChanged)
		end, 2500)
	else
		SHARED_INVENTORY:UnregisterCallback("SlotAdded")
		SHARED_INVENTORY:UnregisterCallback("SlotRemoved")
	end
	if SavedVars[11] or SavedVars[13] or SavedVars[14] or SavedVars[18] or SavedVars[19] or SavedVars[20] or SavedVars[22] then
		ScanInventory()
		EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_LOOT_RECEIVED, OnLootReceived)
	else
		EVENT_MANAGER:UnregisterForEvent(AddonName,EVENT_LOOT_RECEIVED)
	end
	if SavedVars[7] or SavedVars[15] then
		EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_CLIENT_INTERACT_RESULT, OnInteract)
	else
		EVENT_MANAGER:UnregisterForEvent(AddonName,EVENT_CLIENT_INTERACT_RESULT)
	end
	if SavedVars[7] then
		if VOTANS_MINIMAP or FyrMM or AUI and AUI.Minimap.DoesShow() or BUI and BUI.Vars.MiniMap then RegisterChestRefresh() end
		WORLD_MAP_SCENE:RegisterCallback("StateChange", function(oldState, newState)
			if newState==SCENE_SHOWING then TrackChestsRange() end
		end)
	else
		WORLD_MAP_SCENE:UnregisterCallback("StateChange")
		EVENT_MANAGER:UnregisterForUpdate("MapPins_Chest_Refresh")
	end
	if SavedVars[8] and (BUI and BUI.name=="BanditsUserInterface") then
		CALLBACK_MANAGER:RegisterCallback("BUI_MiniMap_Shown", ResizePins)
	else
		CALLBACK_MANAGER:UnregisterCallback("BUI_MiniMap_Shown")
	end
	if SavedVars[15] then
		for i=1,GetNumSkillLines(5) do
			if GetSkillAbilityId(5,i,1,false)==103478 then PsijicSkillLine=i break end
		end
	end
--	EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_QUEST_ADDED, OnQuestAdded)
end

--Initialization
local panelToFilter = {}
local function AddPinFilter()
	local function GetCroppedAchievementInfo(id)
		local name,_,_,icon=GetAchievementInfo(id)
		local pos=string.find(name,"<<player")
		return pos and table.concat({string.sub(name,0,pos-1), string.match(string.sub(name,pos), "<<player{([%D]+)/[%D]+}>>([%D]*)")}) or name, icon
	end
	local function SetNameForMapPinGroup(i)
		local mapPinGroup = _G[CustomPins[i].name]
		local icon=zo_iconFormat((CustomPins[i].def_texture or CustomPins[i].texture),24,24)
		local name=CustomPins[i].ach and GetCroppedAchievementInfo(i) or Loc(string.gsub(CustomPins[i].name,"pinType_",""))
		ZO_CreateStringId("SI_MAPFILTER" .. mapPinGroup, icon.." "..name)
		return mapPinGroup
	end
	local function FilterCallback()
		RegisterEvents()
	end
	for i=FILTER_COUNT,1,-1 do --revesed else they apear backwars in filter list
		if CustomPins[i] then
			local mapPinGroup = SetNameForMapPinGroup(i)
			local function AddCheckBox(panel, filter)
				panelToFilter[panel] = filter
				local orgBuild = panel.PostBuildControls
				function panel.PostBuildControls(panel)
					panel:AddPinFilterCheckBox(mapPinGroup, FilterCallback)
					return orgBuild(panel)
				end
			end
			local self = GAMEPAD_WORLD_MAP_FILTERS
			if PinsNirn[i] then	AddCheckBox(self.pvePanel, "pve") end
			if PinsAva[i] then AddCheckBox(self.pvpPanel, "pvp") end
			if PinsImperial[i] then AddCheckBox(self.imperialPvPPanel, "imperialPvP") end
		end
	end
end

local filterIdToFilterIndex ={}
ZO_PostHook(ZO_WorldMapFilterPanel_Shared, "GetPinFilter", function(self, mapPinGroup)
    local i = filterIdToFilterIndex[mapPinGroup]
	if i then return SavedVars[i] end
end)
ZO_PostHook(ZO_WorldMapFilterPanel_Shared, "SetPinFilter", function(self, mapPinGroup, shown)
    local i = filterIdToFilterIndex[mapPinGroup]
	if i then
		SavedVars[i] = shown
		for pin,id in pairs(CustomPins[i].id) do
			PinManager:SetCustomPinEnabled(id, shown)
			AddCompassCustomPin(id,pin)
			PinManager:RefreshCustomPins(id)
		end
	end
end)

--update the Filters
local function OnMapChanged()
	for mapPinGroup,i in pairs(filterIdToFilterIndex) do
		if GAMEPAD_WORLD_MAP_FILTERS then
			GAMEPAD_WORLD_MAP_FILTERS.currentPanel:SetPinFilter(mapPinGroup, SavedVars[i] ~= false)
		end
	end
end

local function SetPinSize(pinSize)
	SavedGlobal.pinsize=pinSize
	for i,id in pairs(PinId) do
		if ZO_MapPin.PIN_DATA[id] and CustomPins[i].k then ZO_MapPin.PIN_DATA[id].size=pinSize*CustomPins[i].k end
	end
	PinManager:RefreshCustomPins()
end
local function CreateSettingMenu()
	local LHAS = LibHarvensAddonSettings
	if not LHAS then return end
	local LHAS_Menu = LHAS:AddAddon("Map Pins Addon")
	LHAS_Menu:AddSetting({
        type = LibHarvensAddonSettings.ST_SLIDER,
        label = "Pin Size \n Small <- -> Large",
		tooltip = "Default: "..DefaultGlobal.pinsize,
		default = DefaultGlobal.pinsize,
        setFunction = function(value)
           SetPinSize(value)
        end,
        getFunction = function()
            return SavedGlobal.pinsize
        end,
        min = 16,
        max = 40,
        step = 1,
    })
	LHAS_Menu:AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Show All Fish", 
		tooltip = "When Off will only show fish you need to collect.",
		default = DefaultVars.AllFish, 
        setFunction = function(value)
           SavedVars.AllFish = value
		   PinManager:RefreshCustomPins(_G["pinType_Fishing_Nodes"])
        end,
        getFunction = function()
            return SavedVars.AllFish
        end,
    })
	LHAS_Menu:AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Color Lorebooks", 
		default = DefaultVars.ColorLore, 
        setFunction = function(value)
           SavedVars.ColorLore = value
		   PinManager:RefreshCustomPins(_G["pinType_Lore_books"])
        end,
        getFunction = function()
            return SavedVars.ColorLore
        end,
    })
end

local PinTooltipSupres={
[7]=true,
[16]=true,
[17]=true,
[77]=true,--Imperial City player respawns
}

local PinTooltipCreator={
	tooltip=1,
	creator=function(pin)
		local _, pinTag=pin:GetPinTypeAndTag()
		local name,desc,desc1,icon
		if pinTag[1]==15 then
			icon=CustomPins[15].texture
			name=Loc("Time_Rifts")
		elseif (pinTag[1]==1 or pinTag[1]==2) and pinTag[4] then
			name,desc,_,icon=GetAchievementInfo(pinTag[2])
			desc1="  Set items:"
			for _,id in pairs(pinTag[4]) do
				desc1=desc1..("\n|H1:item:%d:359:50:0:0:0:0:0:0:0:0:0:0:0:0:1:0:0:0:10000:0|h|h"):format(id)
			end
		elseif pinTag[1]==873 then	--Lightbringer
			icon=CustomPins[873].texture
			name=GetString(SI_JOURNAL_MENU_ACHIEVEMENTS) or "Achievements"
			desc=zo_strformat("|t24:24:<<4>>|t <<1>>\n", GetAchievementInfo(873))--Lightbringer
			..zo_strformat("|t24:24:<<4>>|t <<1>>\n", GetAchievementInfo(871))--Give to Poor
			..zo_strformat("|t24:24:<<4>>|t <<1>>", GetAchievementInfo(869))--Crime Pays
		-- Handles Portals, Dynamic Encounters and Imperial Pins
		elseif pinTag[1]==27 or pinTag[1]==33 or pinTag[1]==70 or pinTag[1]==74 or pinTag[1]==76 then
			icon=CustomPins[ pinTag[1] ].texture
			name=pinTag.name
		elseif pinTag[1]<=4 then	-- Tooltip for Bosses & Skyshards
			name,desc,_,icon=GetAchievementInfo(pinTag[2])
			if pinTag[3] then desc=GetAchievementCriterion(pinTag[2], pinTag[3]) end
		elseif pinTag[1]>FILTER_COUNT then	--Main tooltip for achievements
			name,desc,_,icon=GetAchievementInfo(pinTag[1])
			if pinTag[2] then desc=GetAchievementCriterion(pinTag[1], pinTag[2]) pinTag[3]=pinTag[2] end
		elseif pinTag[1]==5 then
			name, icon, _=GetLoreBookInfo(1, pinTag[2], pinTag[3])
		elseif pinTag[1]==6 then
			icon=pinTag.icon
			local _, iStack, _, _, _, _, _, _, _ = GetItemInfo(BAG_BACKPACK, pinTag[2])
			name=GetItemName(BAG_BACKPACK,pinTag[2]) .. " (" .. tostring(iStack) .. ")"
		elseif pinTag[1]==8 then
			icon=pinTag.texture
			name=pinTag.name
			desc=pinTag.desc
		elseif pinTag[1]==21 then
			icon=CustomPins[21].texture
			name=Loc("Volendrung").." spawn location"
		end
		name=(pinTag[3] and "["..pinTag[3].."] " or "")..name
		ZO_MapLocationTooltip_Gamepad:LayoutIconStringLine(ZO_MapLocationTooltip_Gamepad.tooltip, icon, zo_strformat("<<1>>", name), ZO_MapLocationTooltip_Gamepad.tooltip:GetStyle("mapLocationTooltipWayshrineHeader"))
		if desc then
			ZO_MapLocationTooltip_Gamepad:LayoutIconStringLine(ZO_MapLocationTooltip_Gamepad.tooltip, nil, zo_strformat("<<1>>", desc), ZO_MapLocationTooltip_Gamepad.tooltip:GetStyle("mapRecallCost"))
		end
		if desc1 then
			ZO_MapLocationTooltip_Gamepad:LayoutIconStringLine(ZO_MapLocationTooltip_Gamepad.tooltip, nil, zo_strformat("<<1>>", desc1), ZO_MapLocationTooltip_Gamepad.tooltip:GetStyle("mapRecallCost"))
		end
	end
}

local function CreateFilter()
	local function AddPin(pin,pinLayout)
		local TooltipCreator=(not PinTooltipSupres[pin] and PinTooltipCreator or nil)
		local name=pinLayout.name
		pinLayout.size=pinLayout.size or SavedGlobal.pinsize*pinLayout.k
		PinManager:AddCustomPin(name,function() MapPinAddCallback(pin) end,nil,pinLayout,TooltipCreator)
		local id=_G[name]
		return id
	end

	for i=1,FILTER_COUNT do
		local filter=CustomPins[i]
		if filter then
			if filter.section then
				for i0,pinLayout in pairs(filter) do
					if type(pinLayout)=="table" and pinLayout.name then
						CustomPins[i0]=pinLayout
						pinLayout.filter=i
						local id=AddPin(i0,pinLayout)
						filter.id[i0]=id PinId[i0]=id
						table.insert(filter.pin,i0)
					end
				end
				PinManager:AddCustomPin(filter.name)
				filterIdToFilterIndex[_G[filter.name]] = i
			else
				local id=AddPin(i,filter) filter.id[i]=id PinId[i]=id
				filterIdToFilterIndex[id] = i
			end
			if not SavedVars[i] then SavedVars[i] = false end
		end
	end
end
local function OnLoad(eventCode,addonName)
	if addonName~=AddonName then return end
	EVENT_MANAGER:UnregisterForEvent(AddonName,EVENT_ADD_ON_LOADED)
	SavedVars=ZO_SavedVars:New("MP_SavedVars",2,nil,DefaultVars)
	CustomChestData=ZO_SavedVars:NewAccountWide("MP_ChestData",2,nil,{})
	CustomThievesTrove=ZO_SavedVars:NewAccountWide("MP_ThievesTrove",2,nil,{})
	SavedGlobal=ZO_SavedVars:NewAccountWide("MP_SavedGlobal",1,nil,DefaultGlobal)
	PinManager=ZO_WorldMap_GetPinManager()
	if not SavedVars.Show then SavedVars.Show={} end
	zo_callLater(function()
		local loadIndex=0
		EVENT_MANAGER:RegisterForUpdate(AddonName.."_DelayedVarLoading", 5, function()
			loadIndex=loadIndex+1
			if loadIndex==1 then Load_Bosses() return end
			if loadIndex==2 then Load_SkyShards() return end
			if loadIndex==3 then Load_Lorebooks() return end
			if loadIndex==4 then Load_TreasureMaps() return end
			if loadIndex==5 then Load_UnknownPOI() return end
			if loadIndex==6 then Load_ChestData() return end
			if loadIndex==7 then Load_Achievements() return end
			if loadIndex==8 then Load_FishingNodes() return end
			if loadIndex==9 then
				EVENT_MANAGER:UnregisterForUpdate(AddonName.."_DelayedVarLoading")
				CreateFilter()		-- Setup/Call AddCustomPin for filters
				CreateSettingMenu()	-- Create LHAS Settings Menu
				AddPinFilter()		-- Added out filters to the filter controls
				OnMapChanged()
				CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", OnMapChanged)
				RegisterEvents()	-- setup the events that need fire
				return
			end
		end)

	end,250)
	
	SLASH_COMMANDS["/loc"]=function()
		local x,y=GetMapPlayerPosition("player")
	    local fileName =  GetMapTileTexture():match("[^\\/]+$"):lower():gsub("%.dds$", ""):gsub("_[0-9]+$", "")
		local formattedCoords = string.format("%.3f,%.3f", x, y):gsub("0%.", ".")
		CHAT_ROUTER:AddSystemMessage(fileName .. '={{'..formattedCoords..','..LastAchivement..'}},')
	end
	SLASH_COMMANDS["/loc1"]=function()
		local x,y=GetMapPlayerPosition("player")
		local formattedCoords = string.format("%.3f,%.3f", x, y):gsub("0%.", ".")
		CHAT_ROUTER:AddSystemMessage('{'..formattedCoords..","..LastAchivement..'},')
	end
	SLASH_COMMANDS["/loc2"]=function()
		local x, y = GetMapPlayerWaypoint()
		local fileName =  GetMapTileTexture():match("[^\\/]+$"):lower():gsub("%.dds$", ""):gsub("_[0-9]+$", "")
		local formattedCoords = string.format("%.3f,%.3f", x, y):gsub("0%.", ".")
		CHAT_ROUTER:AddSystemMessage(fileName .. '={' .. formattedCoords .. '},')
end
--	SLASH_COMMANDS["/mpdm"]=function() SavedGlobal.dm=not SavedGlobal.dm d("Map Pins developer mode is now "..(SavedGlobal.dm and "Enabled" or "Disabled")) end
	SLASH_COMMANDS["/pinsize"]=function(n)
		n=tonumber(n)
		if n and n>=16 and n<=40 then
			SetPinSize(n)
		else
			CHAT_ROUTER:AddSystemMessage("Invaild Pin Size, 16 - 40 ")
		end
	end
	SLASH_COMMANDS["/mpshow"]=function(n)
		n=tonumber(n)
		if n then
			if SavedVars.Show[n] then
				SavedVars.Show[n]=nil
			else
				SavedVars.Show[n]=true
			end
		end
	end
	SLASH_COMMANDS["/mpallfish"]=function()
		SavedVars.AllFish = not SavedVars.AllFish 
		d(tostring(SavedVars.AllFish))
		PinManager:RefreshCustomPins(_G["pinType_Fishing_Nodes"])
	end
--[[	Helper scripts POI
	SLASH_COMMANDS["/makebase"]=function()
		PoiData=ZO_SavedVars:NewAccountWide("MP_PoiData",1,nil,{})
		local zone=GetCurrentMapZoneIndex()
		local zoneId=GetZoneId(zone)
		PoiData[zoneId]={}
		for i=1,GetNumPOIs(zone) do
			local id=GetPOIType(zone, i)
			local Name=GetPOIInfo(zone, i)
			local _,_,poiType,_,_,_,known=GetPOIMapInfo(zone, i)
			if id~=7 and Name~="" then
				d('['..i..']={"'..Name..'",'..id..','..poiType..' Known:'..tostring(known)..'},')
				PoiData[zoneId][i]=Name
			end
		end
	end
--]]
end

EVENT_MANAGER:RegisterForEvent(AddonName,EVENT_ADD_ON_LOADED,OnLoad)

--[[	Helper scripts
/script zo_callLater(function()d(GetGameCameraInteractableActionInfo())end,1000)
--	/script MP_MakeBase()
function MP_MakeBase()
	--Chests
	local count=0
	for n=1,6 do
		d("Chests: Working on base "..n)
--		if #AddChestData[n]["data"]>0 then
			for zone in pairs(AddChestData[n]["data"]) do
				for i,data in pairs(AddChestData[n]["data"][zone]) do
					local confirm=true
					local x,y=data[1],data[2]
					if CustomChestData["data"][1][zone]==nil then CustomChestData["data"][1][zone]={} end
					for ii,data in pairs(CustomChestData["data"][1][zone]) do
						if math.abs(data[1]-x)<0.003 and math.abs(data[2]-y)<0.003 then
							confirm=false --break
						end
					end
					if confirm then
						count=count+1
						table.insert(CustomChestData["data"][1][zone],{x,y})
					end
				end
			end
--		end
	end
	d("Chests added: "..count)

	--Thieves troves
	count=0
	for n=1,6 do
		d("Thieves troves: Working on base "..n)
--		if #AddThievesTrove[n]["data"]>0 then
			for zone in pairs(AddThievesTrove[n]["data"]) do
				for i,data in pairs(AddThievesTrove[n]["data"][zone]) do
					local confirm=true
					local x,y=data[1],data[2]
					if CustomChestData["data"][2][zone]==nil then CustomChestData["data"][2][zone]={} end
					for ii,data in pairs(CustomChestData["data"][2][zone]) do
						if math.abs(data[1]-x)<0.003 and math.abs(data[2]-y)<0.003 then
							confirm=false --break
						end
					end
					if confirm then
						count=count+1
						table.insert(CustomChestData["data"][2][zone],{x,y})
					end
				end
			end
--		end
	end
	d("Thieves trove added: "..count)
end

function MP_MakeBase()
--	local mapData=ChestData[subzone]
	local delta=0.003
	local x,y,confirm=0,0,false
	d("Chest scan start")
	for subzone,mapData in pairs(ChestData) do
		if mapData then
			local chData=mapData[2]
			if chData then
				for chest1, data1 in ipairs(chData) do
					x,y=data1[1],data1[2]
					for chest2, data2 in ipairs(chData) do
						if chest1~=chest2 and math.abs(data1[1]-data2[1])<delta and math.abs(data1[2]-data2[2])<delta then
							x=(x+data2[1])/2
							y=(y+data2[2])/2
							d(data2[1]..","..data2[2])
							confirm=true
						end
					end
					if confirm then d(data1[1]..","..data1[2].." ["..subzone.."] Change to {"..x..","..y.."}") end
					confirm=false
				end
			end
		end
	end
end

/script d(GetAchievementCriterion(709,1))
function MP_MakeBase()
	local count=0
	for base=1,4 do
		for zone in pairs(MP_Data[base]) do
			local subzone=string.match(zone, "%w+/%w+/%w+/(%w+_%w+)")
			if not subzone then
				d("Wrong zone: "..zone)
			else
				if not RawChestData[subzone] then RawChestData[subzone]={} end
				for i,data in pairs(MP_Data[base][zone]) do
					count=count+1
					index=#RawChestData[subzone]+1
					RawChestData[subzone][index]={tonumber(string.format("%.04f", data[1])),tonumber(string.format("%.04f", data[2]))}
				end
			end
		end
	end
	d("Added :"..count)
	count=0
	for zone in pairs(RawChestData) do
		for i,data in pairs(RawChestData[zone]) do
			local x,y=data[1],data[2]
			for ii,data in pairs(RawChestData[zone]) do
				if i~=ii then
					if math.abs(data[1]-x)<0.01 and math.abs(data[2]-y)<0.01 then
						count=count+1
						RawChestData[zone][ii]=nil
					end
				end
			end
		end
	end
	d("Removed :"..count)
	count=0
	for zone in pairs(RawChestData) do
		count=count+1
		ChestData[zone]=RawChestData[zone]
	end
	d("Zones added :"..count)
end

/script PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT, MAP_TYPE_LOCATION_CENTERED, .736,.674)
/script local id=_G["pinType_Treasure_Maps"] local en=ZO_WorldMap_GetPinManager():IsCustomPinEnabled(id) d(en)
/script ZO_WorldMap_GetPinManager():SetCustomPinEnabled(POI_TYPE_HOUSE,false)
/script d(string.match(GetMapTileTexture(), "%w+/%w+/%w+/(%w+_%w+)"))
/script d("|t26:26:/MapPins/Chest_1.dds|t")
/script MP_MakeBase()
/script Link=("|H1:item:%d:370:50:0:0:0:0:0:0:0:0:0:0:0:0:1:0:0:0:10000:0|h|h"):format(130803) local _,name=GetItemLinkSetInfo(Link) CHAT_ROUTER:AddSystemMessage(name)
/script d(ZO_WorldMap_GetPinManager():IsCustomPinEnabled(201))
/script PinManager:RefreshCustomPins()
/script for pin,data in pairs(ZO_MapPin.PIN_DATA) do local texture=data.texture d(pin.." ("..tostring(data.size)..") |t18:18:"..tostring(texture).."|t"..tostring(texture)) end
/script ZO_MapPin.PIN_DATA[170].size=16
/script for id=1350,1400 do local AchName=GetAchievementCriterion(id,1) if string.match(AchName,"Explorer")~=nil then d("["..id.."] "..AchName) end end
/script d(GetAchievementCriterion(556,1))
function MP_MakeBase()
	for id=1,2000 do
		local AchName=GetAchievementCriterion(id,1)
		if string.match(AchName,"Group Challenge")~=nil then
			d("["..id.."] "..AchName)
			AchivementBase[id]=AchName
		end
	end
end

/script for i=1,GetNumSkillLines(5) do if GetSkillAbilityId(5,i,1,false)==103478 then PsijicSkillLine=i end end d(GetSkillLineXPInfo(5,PsijicSkillLine))

/script local x,y=GetMapPlayerWaypoint() CHAT_ROUTER:AddSystemMessage('{'..math.floor(x*1000)/1000 ..","..math.floor(y*1000)/1000 ..'},')

/script for _, itemData in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)) do
	if itemData and itemData.itemType==ITEMTYPE_TROPHY then d(itemData.name.." "..itemData.stackCount) end
	end

--	POI
/script local zone=GetCurrentMapZoneIndex()
for i=1,GetNumPOIs(zone) do local id=GetPOIType(zone, i) local Name=GetPOIInfo(zone, i)
local _,_,poiType,_,_,_,known=GetPOIMapInfo(zone, i)
if id~=7 and Name~="" then d('['..i..']={"'..Name..'",'..id..','..poiType..' Known:'..tostring(known)..'},')
end end

/script d(GetPOIMapInfo(GetCurrentMapZoneIndex(), 7))
/script CHAT_ROUTER:AddSystemMessage(GetZoneId(GetCurrentMapZoneIndex()))
/script local i,zone=1,GetCurrentMapZoneIndex() local id=GetPOIType(zone, i) local Name=GetPOIInfo(zone, i) CHAT_ROUTER:AddSystemMessage('['..i..']={"'..Name..'",'..id..'},')

--]]
