KingOfTheKill = KingOfTheKill or {}
local KOTK = KingOfTheKill
local INTERNAL = {}
local takeCount = 0; function KOTK._TakeInternal() takeCount = takeCount + 1; if takeCount >= 3 then KOTK._TakeInternal = nil end; return INTERNAL end
function KOTK.FormatNumber(n)
    n = math.floor(tonumber(n) or 0)
    if n >= 1000000 then
        return string.format("%.2fM", n / 1000000)
    elseif n >= 10000 then
        return string.format("%.1fK", n / 1000)
    end
    return tostring(n)
end
--[[
    King of the Kill (PvP Announcer) - PUBLIC COMPETITIVE EDITION v21.0
    Copyright (c) 2026 @Akalaan. All Rights Reserved.
]]
KingOfTheKill._farmLog = KingOfTheKill._farmLog or {}

local SV
INTERNAL.GetActiveSV = function() return SV end
local RenderKillBanner, ShowMultiPreview, ShowStreakPreview
local multiKillCount, lastKillTime, killStreak = 0, 0, 0
local firstBloodDone, nukeAnnounced, heraldAnnounced, heraldSequenceUntil = false, false, false, 0
local animStartTime, currentAnimStyle, currentBannerDuration = 0, 1, 4200
local selectedSlot, savedUiVol, lastSoundTime, rotResetDone = 1, nil, 0, true

local L_EN = {
    LANG_LABEL = "Language / Langue",
    CREATED_BY = 'Created by |cFFD700@Akalaan|r (PC EU) — Built by a player, for the players. | All Rights Reserved.\n|c00FF88Special thanks to the first beta testers:|r |cFFD700@MrMessire|r & |cFFD700@Azaik|r\n|cFF5555Guild Recruitment:|r Join |cFFD700"Union Pourpre"|r (PvP / Social FR, PC EU) — Discord: |c55CCFFhttps://discord.gg/2YJ8jjT6g7|r',
    DONATE_BTN = "|cFFD700Donate @Akalaan|r",
    DONATE_TIP = "Open in-game mail to @Akalaan to send a gold donation.",
    BUG_BTN = "|c55CCFFReport a bug @Akalaan|r",
    BUG_TIP = "Open in-game mail to @Akalaan to report a bug or suggest a feature.",
    ENABLE_ADDON = "Enable PvP Kill Announcer",
    HIDE_NATIVE = 'Hide native "You killed / helped kill" banners',
    VOL_GENERAL = "Master Announcement Volume (%)",
    VOL_NUKE = "Nuke Volume: Champion of Tamriel (%)",
    POS_Y = "Banner Vertical Position (Y Offset)",
    POS_Y_SUB = "Height preview",
    CSA_Y = "System Announcements Vertical Offset (0 = default, +180 = lower)",
    CSA_PREVIEW = "System announcement vertical offset (Y = ",
    SUB_PROFILES = "|c00FF88Saved Presets (Profiles)|r",
    PROF_SLOT = "Profile Slot",
    PROF_1 = "Profile 1 (Main)", PROF_2 = "Profile 2 (Battlegrounds)", PROF_3 = "Profile 3 (Cyrodiil)",
    PROF_EMPTY = "Profile %d: Empty", PROF_INFO = "Profile %d (%s) — 5x: %s",
    PROF_SAVE = "Save Current Settings to Profile", PROF_LOAD = "Load Saved Profile",
    PROF_RESET = "|cFFAA00Restore Creator Defaults (@Akalaan)|r",
    MSG_SAVED = "|cFFD700[KOTK Studio]|r Profile %d saved!",
    MSG_NO_SAVE = "|cFF5555[KOTK Studio]|r No saved data in Profile %d.",
    MSG_LOADED = "|c00FF00[KOTK Studio]|r Profile %d loaded!",
    MSG_RESET = "|cFFD700[KOTK Studio]|r Creator defaults (@Akalaan) restored!",
    SUB_MULTI = "|cFFD7001. Studio: Rapid Multi-Kills (Customize)|r",
    SUB_STREAK = "|cFF55552. Studio: Unbroken Killstreaks (5 to 70)|r",
    LBL_ICON = "Crest / Emblem: ", LBL_ANIM = "Animation Style: ", LBL_SOUND = "Sound Effect: ",
    PREV_ICON = "Crest preview", PREV_ANIM = "Animation preview", BTN_TEST = "|c00FF88Test This Tier|r",
    FOE = "an enemy", ELIM_MULTI = "Multi-kills x%d%s", ELIM_STREAK = "%d Kills Streak", ELIM_NUKE = "%d Kills Streak (NUKE)",
    FB_SUB_1 = "First blood on %s", SER_TAG = "\nStreak: %s (%d)", UNBROKEN = "\n(%d unbroken)",
    T_SINGLE = "ENEMY SLAIN", T_FB = "FIRST BLOOD!", T_2X = "DOUBLE KILL!", T_3X = "TRIPLE KILL!",
    T_4X = "DAEDRIC FURY!", T_5X = "OBLIVION FRENZY!", T_6X = "SAVAGE ONSLAUGHT!", T_7X = "SCOURGE OF NIRN!", T_8X = "KILL CHAIN!",
    S_5 = "BLOODTHIRSTY!", S_6 = "MERCILESS!", S_7 = "BRUTAL!", S_8 = "RELENTLESS!", S_9 = "INVINCIBLE!", S_10 = "RAMPAGE!",
    S_11 = "CATACLYSM I!", S_12 = "CATACLYSM II!", S_13 = "CATACLYSM III!", S_14 = "CATACLYSM IV!", S_15 = "CHAMPION OF TAMRIEL!",
    S_16 = "UNSTOPPABLE I!", S_17 = "UNSTOPPABLE II!", S_18 = "UNSTOPPABLE III!", S_19 = "UNSTOPPABLE IV!",
    S_20 = "RUTHLESS I!", S_21 = "RUTHLESS II!", S_22 = "RUTHLESS III!", S_23 = "RUTHLESS IV!", S_24 = "RUTHLESS V!",
    S_25 = "LIVING LEGEND I!", S_26 = "LIVING LEGEND II!", S_27 = "LIVING LEGEND III!", S_28 = "LIVING LEGEND IV!", S_29 = "LIVING LEGEND V!",
    S_30 = "THE UNCROWNED CHOSEN!", S_50 = "THE IMPERIAL CORONATION!", S_70 = "HERALD OF THE ELDER SCROLLS!", S_HERALD = "HERALD OF THE ELDER SCROLLS!",
    SUB_TO_50 = "%d kills — %d away from Coronation!", SUB_TO_70 = "%d kills — %d away from Ascension!",
    SUB_70_PLUS = "%d Kills Streak — Absolute Legend!", SUB_70_EXACT = "70 Kills Streak — Tamriel bows before you!",
    HERALD_P2_TITLE = "THE SCROLLS HAVE SPOKEN!", HERALD_P2_SUB = "You have ascended to immortality — A new legend is born",
    HERALD_P3_TITLE = "ULTIMATE REWARD UNLOCKED!", HERALD_P3_SUB = "Herald of the Elder Scrolls — Added to your Hall of Fame",
}
local L_FR = {
    LANG_LABEL = "Language / Langue",
    CREATED_BY = 'Créé par |cFFD700@Akalaan|r (PC EU) — Créé par un joueur, pour les joueurs. | Tous droits réservés.\n|c00FF88Remerciements spéciaux aux 1ers bêta-testeurs :|r |cFFD700@MrMessire|r & |cFFD700@Azaik|r\n|cFF5555Recrutement Guilde :|r Rejoignez la guilde |cFFD700"Union Pourpre"|r (PvP / Social FR, PC EU) — Discord : |c55CCFFhttps://discord.gg/2YJ8jjT6g7|r',
    DONATE_BTN = "|cFFD700Faire un don @Akalaan|r", DONATE_TIP = "Courrier en jeu @Akalaan (don).",
    BUG_BTN = "|c55CCFFSignaler un bug @Akalaan|r", BUG_TIP = "Courrier en jeu @Akalaan (bug).",
    ENABLE_ADDON = "Activer l'annonceur PvP", HIDE_NATIVE = "Masquer annonces natives (anti-superposition)",
    VOL_GENERAL = "Volume général (%)", VOL_NUKE = "Volume Nuke (%)",
    POS_Y = "Hauteur (Position Y)", POS_Y_SUB = "Aperçu hauteur",    CSA_Y = "Position Y annonces du jeu", CSA_PREVIEW = "Aperçu Y = ",
    SUB_PROFILES = "|c00FF88Profils Sauvegardés|r", PROF_SLOT = "Emplacement",
    PROF_1 = "Profil 1 (Principal)", PROF_2 = "Profil 2 (BG)", PROF_3 = "Profil 3 (Cyrodiil)",
    PROF_EMPTY = "Profil %d : Vide", PROF_INFO = "Profil %d (%s) — 5x : %s",
    PROF_SAVE = "Enregistrer ce profil", PROF_LOAD = "Charger ce profil",
    PROF_RESET = "|cFFAA00Restaurer défauts (@Akalaan)|r",
    MSG_SAVED = "|cFFD700[KOTK Studio]|r Profil %d sauvegardé !",
    MSG_NO_SAVE = "|cFF5555[KOTK Studio]|r Profil %d vide.",
    MSG_LOADED = "|c00FF00[KOTK Studio]|r Profil %d chargé !",
    MSG_RESET = "|cFFD700[KOTK Studio]|r Défauts restaurés !",
    SUB_MULTI = "|cFFD7001. Studio : Multi-Kills|r", SUB_STREAK = "|cFF55552. Studio : Séries (5 à 70)|r",
    LBL_ICON = "Blason : ", LBL_ANIM = "Animation : ", LBL_SOUND = "Son : ",
    PREV_ICON = "Aperçu blason", PREV_ANIM = "Aperçu animation", BTN_TEST = "|c00FF88Tester ce palier|r",
    FOE = "un adversaire", ELIM_MULTI = "Multi-kills x%d%s", ELIM_STREAK = "Série de %d kills", ELIM_NUKE = "Série de %d kills (NUKE)",
    FB_SUB_1 = "Exécution initiale sur %s", SER_TAG = "\nSérie : %s (%d)", UNBROKEN = "\n(%d sans mourir)",
    T_SINGLE = "EXÉCUTION", T_FB = "PREMIER SANG !", T_2X = "DOUBLE MASSACRE !", T_3X = "TRIPLE CARNAGE !",
    T_4X = "FURIE DAEDRIQUE !", T_5X = "FRÉNÉSIE DE MOLAG BAL !", T_6X = "COLÈRE D'OBLIVION !", T_7X = "FLÉAU DE NIRN !", T_8X = "CHAÎNE D'APOCALYPSE !",
    S_5 = "SANGUINAIRE !", S_6 = "IMPITOYABLE !", S_7 = "BRUTAL !", S_8 = "IMPLACABLE !", S_9 = "INVINCIBLE !", S_10 = "FLÉAU D'OBLIVION !",
    S_11 = "CATACLYSME I !", S_12 = "CATACLYSME II !", S_13 = "CATACLYSME III !", S_14 = "CATACLYSME IV !", S_15 = "CHAMPION DE TAMRIEL !",
    S_16 = "IMPÉNÉTRABLE I !", S_17 = "IMPÉNÉTRABLE II !", S_18 = "IMPÉNÉTRABLE III !", S_19 = "IMPÉNÉTRABLE IV !",
    S_20 = "IMPITOYABLE I !", S_21 = "IMPITOYABLE II !", S_22 = "IMPITOYABLE III !", S_23 = "IMPITOYABLE IV !", S_24 = "IMPITOYABLE V !",
    S_25 = "LÉGENDE VIVANTE I !", S_26 = "LÉGENDE VIVANTE II !", S_27 = "LÉGENDE VIVANTE III !", S_28 = "LÉGENDE VIVANTE IV !", S_29 = "LÉGENDE VIVANTE V !",
    S_30 = "L'ÉLU SANS COURONNE !", S_50 = "LE SACRE IMPÉRIAL !", S_70 = "HÉRAUT D'ELDER SCROLLS !", S_HERALD = "HÉRAUT D'ELDER SCROLLS !",
    SUB_TO_50 = "%d kills — Plus que %d avant le Sacre !", SUB_TO_70 = "%d kills — Plus que %d avant l'Ascension !",
    SUB_70_PLUS = "Série de %d kills — Légende absolue !", SUB_70_EXACT = "Série de 70 kills — Tamriel s'incline devant vous !",
    HERALD_P2_TITLE = "LES PARCHEMINS ONT PARLÉ !", HERALD_P2_SUB = "Vous avez atteint l'immortalité — Une légende est née",
    HERALD_P3_TITLE = "RÉCOMPENSE ULTIME DÉBLOQUÉE !", HERALD_P3_SUB = "Héraut d'Elder Scrolls — Ajoutée à votre Vitrine des Exploits",
}
local function L(key) local tbl = (SV and SV.language == "fr") and L_FR or L_EN; return tbl[key] or L_EN[key] or key end
local ICON_LIST, seenPaths = {}, {}
local function ExtractTexture(...) for i=1,select("#",...) do local v=select(i,...) if type(v)=="string" and string.find(v,"%.dds") then return v end end end
local function AddSafeIcon(l,p) if type(p)=="string" and string.find(p,"%.dds") then table.insert(ICON_LIST,{name=(#ICON_LIST+1).." - "..l,path=p}) end end
local function AddUniqueIcon(l,p) if type(p)=="string" and string.find(p,"%.dds") and not seenPaths[p] then seenPaths[p]=true AddSafeIcon(l,p) end end
for r=1,50 do AddSafeIcon("PvP Rank "..r,GetLargeAvARankIcon(r)) end
AddSafeIcon("Alliance: Ebonheart Pact",GetAllianceSymbolIcon(ALLIANCE_EBONHEART_PACT))
AddSafeIcon("Alliance: Aldmeri Dominion",GetAllianceSymbolIcon(ALLIANCE_ALDMERI_DOMINION))
AddSafeIcon("Alliance: Daggerfall Covenant",GetAllianceSymbolIcon(ALLIANCE_DAGGERFALL_COVENANT))
for c=1,GetNumClasses() do AddSafeIcon("Class: "..zo_strformat(SI_UNIT_NAME,GetClassName(0,c)),ExtractTexture(GetClassInfo(c))) end
for _,item in ipairs(ICON_LIST) do seenPaths[item.path]=true end
for _,a in ipairs({{935,"Medal: Emperor!"},{936,"Medal: Emperor's Reign"},{1975,"Medal: Battleground Champion"},{1959,"Medal: Deathmatch Execution"},{1966,"Medal: Relentless (BG)"},{1304,"Medal: Maelstrom Conqueror"},{2475,"Medal: Volendrung / Artifact"},{1007,"Medal: Slaying of Lords"},{1305,"Medal: Immortal / Unbroken"},{1808,"Medal: Flawless Conqueror"},{1008,"Medal: Grand Overlord"},{937,"Medal: Cyrodiil Champion"},{1009,"Medal: Alliance War Hero"},{1143,"Medal: Imperial City Victor"},{1962,"Medal: Chaosball Champion"},{1968,"Medal: Crazy King Champion"},{1971,"Medal: Domination Champion"},{1974,"Medal: Relic Hunter Champion"},{2368,"Medal: Blackrose Unchained"},{2912,"Medal: Vateshran Spirit Slayer"},{2139,"Medal: Cloudrest Shadow Breaker"},{2467,"Medal: Sunspire Godslayer"},{2435,"Monster: Daedric Lord (Molag Bal)"},{3252,"Medal: Dreadsail Swashbuckler"}}) do AddUniqueIcon(a[2],ExtractTexture(GetAchievementInfo(a[1]))) end
for _,sType in ipairs({SKILL_TYPE_GUILD,SKILL_TYPE_WORLD,SKILL_TYPE_AVA}) do for lIdx=1,(GetNumSkillLines(sType)) do local lName,_,_,_,_,_,_,lIcon=GetSkillLineInfo(sType,lIdx); local tex=lIcon or ExtractTexture(GetSkillLineInfo(sType,lIdx)); if tex and lName and lName~="" then AddUniqueIcon("Crest: "..zo_strformat(SI_UNIT_NAME,lName),tex) end end end
for catIdx=1,GetNumAchievementCategories() do local catName,numSubCats,numAch=GetAchievementCategoryInfo(catIdx); local lowCat=string.lower(catName or ""); if string.find(lowCat,"alliance",1,true) or string.find(lowCat,"pvp",1,true) or string.find(lowCat,"bataille",1,true) or string.find(lowCat,"battleground",1,true) or string.find(lowCat,"cyrodiil",1,true) then for aIdx=1,(numAch or 0) do local aId=GetAchievementId(catIdx,nil,aIdx); if aId and aId>0 then local aName,_,_,_,_,_,aIcon=GetAchievementInfo(aId); AddUniqueIcon("PvP: "..zo_strformat(SI_UNIT_NAME,aName),aIcon) end end for subIdx=1,(numSubCats or 0) do local _,subNumAch=GetAchievementSubCategoryInfo(catIdx,subIdx); for aIdx=1,(subNumAch or 0) do local aId=GetAchievementId(catIdx,subIdx,aIdx); if aId and aId>0 then local aName,_,_,_,_,_,aIcon=GetAchievementInfo(aId); AddUniqueIcon("PvP: "..zo_strformat(SI_UNIT_NAME,aName),aIcon) end end end end end
for _,m in ipairs({{2428,"Monster: Dragon Slayer"},{2746,"Monster: Vampire Lord"},{1124,"Monster: Daedric Titan"},{1940,"Monster: Minotaur Lord"},{2105,"Monster: Ancient Lich"},{2265,"Monster: Werewolf Behemoth"},{2830,"Monster: Stone Gargoyle"},{2715,"Monster: Harrowstorm Demon"},{692,"Monster: World Boss Skull"},{1068,"Monster: Dungeon Conqueror"},{3560,"Crest: Sanity's Edge"},{3851,"Crest: Lucent Citadel"},{1462,"Crest: Maw of Lorkhaj"},{1704,"Crest: Halls of Fabrication"},{1889,"Crest: Asylum Sanctorium"},{2685,"Crest: Icereach"},{2806,"Crest: Castle Thorn"},{2965,"Crest: Red Petal Bastion"},{3153,"Crest: Coral Aerie"},{3468,"Crest: Bal Sunnar"},{3735,"Crest: Oathsworn Pit"},{3756,"Crest: Bedlam Veil"},{1010,"Tier 6x: Vanguard"},{1011,"Tier 7x: Warlord"},{1012,"Tier 8x+: Apex"},{991,"Dragonstar"},{1140,"Dragonstar Vet"},{1013,"Undaunted Apex"},{1310,"Imperial Shield"},{1500,"Daedric Sigil"},{2136,"Summerset"},{2466,"Elsweyr"},{2745,"Greymoor"},{3559,"Necrom"}}) do AddUniqueIcon(m[2],ExtractTexture(GetAchievementInfo(m[1]))) end
for _,vt in ipairs({{"Tier 6x: Champion Constellation","EsoUI/Art/Champion/champion_icon.dds"},{"Tier 7x: Imperial Dragon Crest","EsoUI/Art/Icons/achievement_u26_skyrim_main_quest_6.dds"},{"Tier 8x+: Daedric Oblivion Gate","EsoUI/Art/Icons/achievement_u30_oblivion_portal.dds"},{"Emblem: Undaunted Skull & Swords","EsoUI/Art/Icons/ability_undaunted_001.dds"},{"Emblem: Dark Brotherhood Hand","EsoUI/Art/Icons/ability_darkbrotherhood_001.dds"},{"Emblem: Mages Guild Eye","EsoUI/Art/Icons/ability_mageguild_001.dds"},{"Emblem: Fighters Guild Crossbow","EsoUI/Art/Icons/ability_fightersguild_001.dds"},{"Emblem: Psijic Order Eye","EsoUI/Art/Icons/ability_psijic_001.dds"},{"Emblem: Werewolf Apex Claw","EsoUI/Art/Icons/ability_werewolf_001.dds"},{"Emblem: Vampire Blood Lord","EsoUI/Art/Icons/ability_vampire_001.dds"},{"Emblem: Emperor Crown Gold","EsoUI/Art/Campaign/campaign_tabIcon_emperor_up.dds"},{"Emblem: AvA War Crossed Swords","EsoUI/Art/Campaign/campaign_tabIcon_browser_up.dds"}}) do AddUniqueIcon(vt[1],vt[2]) end
for _,bgId in ipairs({1957,1958,1960,1961,1963,1964,1965,1967,1969,1970,1972,1973,1976,1977,1978,1979}) do local aName,_,_,_,_,_,aIcon=GetAchievementInfo(bgId); if aIcon then AddUniqueIcon("BG Medal: "..zo_strformat(SI_UNIT_NAME,aName),aIcon) end end
local tex30=ExtractTexture(GetAchievementInfo(2446)) or "EsoUI/Art/Icons/achievement_u26_skyrim_main_quest_6.dds"
local tex50=ExtractTexture(GetAchievementInfo(1120)) or "EsoUI/Art/Campaign/campaign_tabIcon_emperor_up.dds"
AddSafeIcon("Secret 30: The Uncrowned Chosen",tex30); local idxSecret30=#ICON_LIST
AddSafeIcon("Secret 50: The Imperial Coronation",tex50); local idxSecret50=#ICON_LIST
local ICON_CHOICES,ICON_VALUES={},{}; for i,v in ipairs(ICON_LIST) do ICON_CHOICES[i]=v.name ICON_VALUES[i]=i end
local ANIM_CHOICES={"1 - Elastic Impact (Zoom)","2 - Shockwave & Shake","3 - Celestial Drop","4 - Royal Pulse","5 - Imperial Spin (360)","6 - Double Flash & Strike","7 - Heroic Ascension"}; local ANIM_VALUES={1,2,3,4,5,6,7}; local SOUND_LIST={{name="1 - Viking High",id=SOUNDS.VETERANCY_RANK_UP_HIGH},{name="2 - Viking Low",id=SOUNDS.VETERANCY_RANK_UP_LOW},{name="3 - Viking Max",id=SOUNDS.VETERANCY_RANK_UP_MAX},{name="4 - Viking Repeat",id=SOUNDS.VETERANCY_RANK_UP_REPEATABLE},{name="5 - Reward Claim",id=SOUNDS.VETERANCY_RANK_REWARD_MAX_CLAIM},{name="6 - BG Victory",id=SOUNDS.BATTLEGROUND_ROUND_RECAP_SCREEN_FINAL_WIN},{name="7 - CP Gained",id=SOUNDS.CHAMPION_POINT_GAINED},{name="8 - CP Committed",id=SOUNDS.CHAMPION_POINTS_COMMITTED},{name="9 - Level Up",id=SOUNDS.LEVEL_UP},{name="10 - Achievement",id=SOUNDS.ACHIEVEMENT_AWARDED},{name="11 - Duel Won",id=SOUNDS.DUEL_WON},{name="12 - Emperor",id=SOUNDS.EMPEROR_CORONATED_ALDMERI},{name="13 - Elder Scroll",id=SOUNDS.ELDER_SCROLL_CAPTURED_BY_ALDMERI},{name="14 - Warhorn",id=SOUNDS.EMPEROR_DEPOSED_ALDMERI}}; local SOUND_CHOICES,SOUND_VALUES={},{}; for i,v in ipairs(SOUND_LIST) do SOUND_CHOICES[i]=v.name SOUND_VALUES[i]=i end; local defaults = {
    language = "en", enabled = true, hideNativeKillMsg = true, killBorder = true,
    volGeneral = 80, volNuke = 100, posY = -280, posX = 0, nativeCsaOffsetY = 0, multiWindowSec = 18,
    savedProfiles = {}, allTimeStats = { totalKills = 0, bestStreak = 0, medals = {} },
    hudEnabled = true, hudLocked = false, hudScale = 100, hudAlpha = 90,
    soundSingle = 11, iconSingle = 18, animSingle = 3,
    soundFirstBlood = 2, iconFirstBlood = 42, animFirstBlood = 2,
    soundDouble = 4, iconDouble = 44, animDouble = 2,
    soundTriple = 5, iconTriple = 45, animTriple = 2,
    soundQuadra = 1, iconQuadra = 47, animQuadra = 3,
    soundPenta = 3, iconPenta = 50, animPenta = 6,
    soundSuper = 6, iconSuper = 90, animSuper = 6,
    soundMega = 6, iconMega = 105, animMega = 6,
    soundChain = 6, iconChain = 68, animChain = 2,
    soundStreak = 3, iconStreak = 50, animStreak = 4,
    soundStreak5 = 3, iconStreak5 = 61, animStreak5 = 4,
    soundStreak6 = 3, iconStreak6 = 62, animStreak6 = 3,
    soundStreak7 = 3, iconStreak7 = 63, animStreak7 = 3,
    soundStreak8 = 3, iconStreak8 = 64, animStreak8 = 3,
    soundStreak9 = 3, iconStreak9 = 99, animStreak9 = 3,
    soundStreak10 = 3, iconStreak10 = 122, animStreak10 = 5,
    soundStreak11 = 3, iconStreak11 = 67, animStreak11 = 4,
    soundStreak12 = 3, iconStreak12 = 123, animStreak12 = 3,
    soundStreak13 = 3, iconStreak13 = 98, animStreak13 = 3,
    soundStreak14 = 3, iconStreak14 = 111, animStreak14 = 3,
    soundStreak15 = 9, iconStreak15 = 97, animStreak15 = 2,
    soundStreak16 = 3, iconStreak16 = 103, animStreak16 = 4,
    soundStreak17 = 3, iconStreak17 = 95, animStreak17 = 7,
    soundStreak18 = 3, iconStreak18 = 94, animStreak18 = 7,
    soundStreak19 = 3, iconStreak19 = 91, animStreak19 = 7,
    soundStreak20 = 3, iconStreak20 = 93, animStreak20 = 5,
    soundStreak21 = 3, iconStreak21 = 82, animStreak21 = 7,
    soundStreak22 = 3, iconStreak22 = 79, animStreak22 = 7,
    soundStreak23 = 3, iconStreak23 = 109, animStreak23 = 7,
    soundStreak24 = 3, iconStreak24 = 70, animStreak24 = 7,
    soundStreak25 = 6, iconStreak25 = 81, animStreak25 = 2,
    soundStreak26 = 6, iconStreak26 = 73, animStreak26 = 2,
    soundStreak27 = 6, iconStreak27 = 120, animStreak27 = 2,
    soundStreak28 = 6, iconStreak28 = 80, animStreak28 = 2,
    soundStreak29 = 6, iconStreak29 = 87, animStreak29 = 2,
    iconStreak30 = 126, animStreak30 = 3, soundStreak30 = 14,
    iconStreak50 = 127, animStreak50 = 5, soundStreak50 = 12,
    iconStreak70 = 89, animStreak70 = 2, soundStreak70 = 3, soundStreak30Mid = 4, soundStreak50Mid = 2, soundStreak70Mid = 6,
}
local audioBusyUntil=0; local function PlayChosenSound(index,isNuke,forcePlay) if not index then return end; local now=GetGameTimeMilliseconds(); if not forcePlay and not isNuke and now<audioBusyUntil then return end; local entry=SOUND_LIST[index] or SOUND_LIST[1]; if not entry or not entry.id then return end; local targetVol=isNuke and (SV and SV.volNuke or 100) or (SV and SV.volGeneral or 85); if targetVol<=0 then return end; audioBusyUntil=now+(isNuke and 4000 or 2200); local curVol=tonumber(GetSetting(SETTING_TYPE_AUDIO,AUDIO_SETTING_UI_VOLUME)) or 100; local baseVol=savedUiVol or curVol; local targetStr=tostring(math.floor((baseVol*targetVol)/100)); if tostring(curVol)~=targetStr then if savedUiVol==nil then savedUiVol=curVol; if SV then SV._savedUiVol=curVol end end; SetSetting(SETTING_TYPE_AUDIO,AUDIO_SETTING_UI_VOLUME,targetStr); EVENT_MANAGER:UnregisterForUpdate("SmiteRestoreVol"); EVENT_MANAGER:RegisterForUpdate("SmiteRestoreVol",3500,function() EVENT_MANAGER:UnregisterForUpdate("SmiteRestoreVol"); if savedUiVol~=nil then SetSetting(SETTING_TYPE_AUDIO,AUDIO_SETTING_UI_VOLUME,tostring(savedUiVol)); savedUiVol=nil; if SV then SV._savedUiVol=nil end end end) end; zo_callLater(function() PlaySound(entry.id) end,30) end; local function GetChosenIcon(index) local e=ICON_LIST[index] or ICON_LIST[#ICON_LIST]; return e and e.path or "EsoUI/Art/AvA/AvA_rankIcon_50.dds" end; INTERNAL.GetTierTitle = function(k) return L(k) end; INTERNAL.GetTierIcon = function(k) return GetChosenIcon((SV and SV[k]) or (defaults and defaults[k]) or 1) end; local function UpdateBannerAnim() local elapsed=GetGameTimeMilliseconds()-animStartTime; local baseX=SV and SV.posX or 0; local baseY=SV and SV.posY or -280; if elapsed>=currentBannerDuration then EVENT_MANAGER:UnregisterForUpdate("SmiteBannerAnim"); SmiteAnnouncerUI:SetHidden(true); if not rotResetDone then SmiteAnnouncerUIIcon:SetTextureRotation(0); rotResetDone=true end; return end; local style=currentAnimStyle or 1; local fadeStart=currentBannerDuration-700; local fade=(elapsed>fadeStart) and math.max(0,1-((elapsed-fadeStart)/700)) or 1; if style==2 then local sx=(elapsed<380) and (math.sin(elapsed*0.09)*14*(1-elapsed/380)) or 0; SmiteAnnouncerUI:ClearAnchors(); SmiteAnnouncerUI:SetAnchor(CENTER,GuiRoot,CENTER,baseX+sx,baseY); SmiteAnnouncerUIIcon:SetScale(elapsed<200 and (0.5+elapsed/400) or 1.0); SmiteAnnouncerUI:SetAlpha(elapsed<150 and (elapsed/150) or fade) elseif style==3 then local dy=(elapsed<350) and ((baseY-100)+(100*(elapsed/350))) or baseY; SmiteAnnouncerUI:ClearAnchors(); SmiteAnnouncerUI:SetAnchor(CENTER,GuiRoot,CENTER,baseX,dy); SmiteAnnouncerUIIcon:SetScale((elapsed<350) and (1.3-0.3*(elapsed/350)) or 1.0); SmiteAnnouncerUI:SetAlpha(elapsed<200 and (elapsed/200) or fade) elseif style==4 then local p=1.0+math.sin(elapsed*0.008)*0.12; SmiteAnnouncerUIIcon:SetScale(p); SmiteAnnouncerUI:SetAlpha(elapsed<250 and (elapsed/250) or fade) elseif style==5 then if elapsed<420 then local t=elapsed/420; rotResetDone=false; SmiteAnnouncerUIIcon:SetTextureRotation((1-t)*6.28318, 0.5, 0.5); SmiteAnnouncerUIIcon:SetScale(0.3+0.85*t); SmiteAnnouncerUI:SetAlpha(t) else if not rotResetDone then SmiteAnnouncerUIIcon:SetTextureRotation(0); rotResetDone=true end; SmiteAnnouncerUIIcon:SetScale(1.0); SmiteAnnouncerUI:SetAlpha(fade) end elseif style==6 then local f=(elapsed<180) and 1.3 or ((elapsed<360) and (0.85+0.45*((elapsed-180)/180)) or 1.0); SmiteAnnouncerUIIcon:SetScale(f); SmiteAnnouncerUI:SetAlpha(elapsed<120 and (elapsed/120) or fade) elseif style==7 then local ry=(elapsed<350) and ((baseY+80)-(80*(elapsed/350))) or baseY; SmiteAnnouncerUI:ClearAnchors(); SmiteAnnouncerUI:SetAnchor(CENTER,GuiRoot,CENTER,baseX,ry); SmiteAnnouncerUIIcon:SetScale(1.0); SmiteAnnouncerUI:SetAlpha(elapsed<200 and (elapsed/200) or fade) else if elapsed<250 then local t=elapsed/250; SmiteAnnouncerUIIcon:SetScale(0.4+0.9*t); SmiteAnnouncerUI:SetAlpha(t) elseif elapsed<450 then local t=(elapsed-250)/200; SmiteAnnouncerUIIcon:SetScale(1.3-0.3*t); SmiteAnnouncerUI:SetAlpha(1) else SmiteAnnouncerUIIcon:SetScale(1.0); SmiteAnnouncerUI:SetAlpha(fade) end end end; local function ShowBanner(title,subtitle,r,g,b,soundIndex,iconIndex,animIndex,isNuke) if SV and not SV.enabled then return end; currentBannerDuration=isNuke and 6200 or 4200; currentAnimStyle=animIndex or 1; if not rotResetDone then SmiteAnnouncerUIIcon:SetTextureRotation(0); rotResetDone=true end; SmiteAnnouncerUIIcon:SetTexture(GetChosenIcon(iconIndex)); SmiteAnnouncerUIGlow:SetColor(r,g,b,0.8); SmiteAnnouncerUIMainText:SetText(title); SmiteAnnouncerUIMainText:SetColor(r,g,b,1); SmiteAnnouncerUISubText:SetText(subtitle); animStartTime=GetGameTimeMilliseconds(); SmiteAnnouncerUI:ClearAnchors(); SmiteAnnouncerUI:SetAnchor(CENTER,GuiRoot,CENTER,SV and SV.posX or 0,SV and SV.posY or -280); SmiteAnnouncerUI:SetAlpha(0); SmiteAnnouncerUI:SetHidden(false); PlayChosenSound(soundIndex,isNuke,true); EVENT_MANAGER:UnregisterForUpdate("SmiteBannerAnim"); EVENT_MANAGER:RegisterForUpdate("SmiteBannerAnim",40,UpdateBannerAnim) end
local STREAK_CFG={}; for n=5,29 do STREAK_CFG[n]={key="S_"..n,ik="iconStreak"..n,ak="animStreak"..n,sk="soundStreak"..n} end; STREAK_CFG[30]={key="S_30",ik="iconStreak30",ak="animStreak30",sk="soundStreak30"}; STREAK_CFG[50]={key="S_50",ik="iconStreak50",ak="animStreak50",sk="soundStreak50"}; STREAK_CFG[70]={key="S_70",ik="iconStreak70",ak="animStreak70",sk="soundStreak70"}; local MULTI_CFG={[2]={key="T_2X",col={1,0.84,0},ik="iconDouble",ak="animDouble",sk="soundDouble"},[3]={key="T_3X",col={1,0.65,0},ik="iconTriple",ak="animTriple",sk="soundTriple"},[4]={key="T_4X",col={1,0.45,0},ik="iconQuadra",ak="animQuadra",sk="soundQuadra"},[5]={key="T_5X",col={1,0.25,0.1},ik="iconPenta",ak="animPenta",sk="soundPenta"},[6]={key="T_6X",col={0.9,0.15,0.4},ik="iconSuper",ak="animSuper",sk="soundSuper"},[7]={key="T_7X",col={0.85,0.1,0.7},ik="iconMega",ak="animMega",sk="soundMega"}}; local pendingVictim,pendingWasFirstBlood="",false; local borderAnimStart=0; local KOTK_PRISM_STOPS = {
    { 0.20, 0.78, 0.96 }, -- Cyan doux
    { 0.22, 0.88, 0.45 }, -- Emeraude doux
    { 0.98, 0.78, 0.25 }, -- Or doux
    { 0.68, 0.34, 0.94 }, -- Violet doux
    { 0.20, 0.78, 0.96 }, -- Boucle fluide vers Cyan doux
}

local function EnsureOrganicBoostLayer()
    if not KOTKKillBorder or KOTKKillBorder._boost then return KOTKKillBorder and KOTKKillBorder._boost end
    local boost = WINDOW_MANAGER:CreateControl("KOTKKillBorderOverlayBoost", KOTKKillBorder, CT_BACKDROP)
    boost:SetAnchorFill()
    boost:SetCenterTexture("EsoUI/Art/HUD/UITelvarOverlayCenter.dds")
    boost:SetEdgeTexture("EsoUI/Art/HUD/UITelvarOverlayEdge.dds", 2048, 256)
    boost:SetInsets(256, 256, -256, -256)
    KOTKKillBorder._boost = boost
    return boost
end

local function KOTK_ApplyBorderColor(r, g, b)
    if KOTKKillBorder and KOTKKillBorder._rim then
        KOTKKillBorder._rim:SetHidden(true)
    end
    if KOTKKillBorderOverlay then
        KOTKKillBorderOverlay:SetEdgeColor(r, g, b, 1)
    end
    local boost = EnsureOrganicBoostLayer()
    if boost then
        boost:SetEdgeColor(r, g, b, 1)
    end
end

local function SampleSmoothPrism(progress)
    local segs = #KOTK_PRISM_STOPS - 1
    local scaled = math.max(0, math.min(0.9999, progress)) * segs
    local idx = math.floor(scaled) + 1
    local t = scaled - (idx - 1)
    local s = t * t * (3 - 2 * t)
    local a = KOTK_PRISM_STOPS[idx]
    local b = KOTK_PRISM_STOPS[idx + 1]
    return a[1] + (b[1] - a[1]) * s,
           a[2] + (b[2] - a[2]) * s,
           a[3] + (b[3] - a[3]) * s
end

local function TriggerKillBorderAura(mk, cs, forceRgb)
    if not SV or not SV.enabled or SV.killBorder == false or not KOTKKillBorder then return end
    if not forceRgb and GetGameTimeMilliseconds() < (heraldSequenceUntil or 0) then return end
    mk = mk or 0
    cs = cs or 0
    local mode = SV.killBorderMode or "tier"
    local r, g, b = 1.00, 0.24, 0.16
    local prism = false
    local peakAlpha = 1.00
    local durMs = 1750

    if forceRgb then
        prism = true
        peakAlpha, durMs = 0.85, 2600
    elseif mode == "team" then
        if IsActiveWorldBattleground() then
            local a = GetUnitBattlegroundAlliance("player")
            if a == 1 then r, g, b = 1.00, 0.24, 0.16 elseif a == 3 then r, g, b = 0.65, 0.25, 0.95 end
        end
    else
        if cs >= 30 then
            prism = true
            peakAlpha, durMs = (cs >= 50) and 0.85 or 0.78, 2600
        elseif cs >= 15 or mk >= 5 then
            r, g, b = 0.65, 0.25, 0.95
            local prog = math.max(math.max(0, math.min(1, (cs - 15) / 14)), math.max(0, math.min(1, (mk - 5) / 3)))
            peakAlpha = 0.91 + 0.06 * prog
            durMs = math.floor(1900 + 150 * prog)
        elseif cs >= 5 then
            r, g, b = 0.15, 0.78, 1.0
            local prog = math.max(0, math.min(1, (cs - 5) / 9))
            peakAlpha = 0.84 + 0.07 * prog
            durMs = math.floor(1750 + 130 * prog)
        elseif mk >= 2 then
            r, g, b = 0.15, 0.93, 0.12
            local prog = math.max(0, math.min(1, (mk - 2) / 2))
            peakAlpha = 0.78 + 0.06 * prog
            durMs = math.floor(1600 + 120 * prog)
        end
    end

    if prism then
        KOTK_ApplyBorderColor(SampleSmoothPrism(0))
    else
        KOTK_ApplyBorderColor(r, g, b)
    end
    borderAnimStart = GetGameTimeMilliseconds()
    KOTKKillBorder:SetAlpha(0)
    EVENT_MANAGER:UnregisterForUpdate("KOTKBorderAnim")
    EVENT_MANAGER:RegisterForUpdate("KOTKBorderAnim", 30, function()
        local el = GetGameTimeMilliseconds() - borderAnimStart
        if el >= durMs then
            EVENT_MANAGER:UnregisterForUpdate("KOTKBorderAnim")
            KOTKKillBorder:SetAlpha(0)
            return
        end
        if prism then
            KOTK_ApplyBorderColor(SampleSmoothPrism(el / durMs))
        end
        local fadeMs = durMs - 250
        local baseA = (el < 250) and ((el / 250) * peakAlpha) or (peakAlpha * (1 - ((el - 250) / fadeMs)))
        local wantsPulse = (cs >= 20 and cs <= 29) or cs >= 50 or mk >= 5 or forceRgb
        local alphaOut = baseA
        if wantsPulse and el < 840 then
            local u = el / 840
            local env = math.sin(u * math.pi)
            env = env * env
            local wave = 0.5 - 0.5 * math.cos((el / 420) * 6.283185)
            local blend = u * u * (3 - 2 * u)
            local targetEnd = peakAlpha * (1 - ((840 - 250) / fadeMs))
            local center = peakAlpha * (1 - blend) + targetEnd * blend
            local fi = math.min(1, el / 220)
            local fadeIn = fi * fi * (3 - 2 * fi)
            alphaOut = fadeIn * center * (1 - 0.50 * env * (1 - wave))
        end
        KOTKKillBorder:SetAlpha(math.max(0, math.min(1, alphaOut)))
    end)
end
KOTK.TriggerKillBorderAura = TriggerKillBorderAura;
local function GetCurrentPvPTheater()
    if IsActiveWorldBattleground() then
        return "bg"
    end
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    local zLower = string.lower(zo_strformat("<<1>>", GetUnitZone("player")))
    if IsInImperialCity()
        or zoneId == 584 or zoneId == 643
        or string.find(zLower, "imperial city", 1, true)
        or string.find(zLower, "imperial sewers", 1, true)
        or string.find(zLower, "alliance base", 1, true)
        or string.find(zLower, "cit\195\169 imp\195\169riale", 1, true)
        or string.find(zLower, "\195\169gouts imp\195\169riaux", 1, true)
        or string.find(zLower, "base de l'alliance", 1, true)
        or string.find(zLower, "base du pacte", 1, true)
        or string.find(zLower, "base du domaine", 1, true) then
        return "ic"
    end
    if IsPlayerInAvAWorld() then
        return "cyro"
    end
    return "none"
end

local function NewEmptySessionTable()
    return {
        kills = 0, deaths = 0, assists = 0,
        done = 0, heal = 0, taken = 0,
        apGained = 0, telvarGained = 0,
        impactPts = 0
    }
end

local function GetCurrentZoneNumericId()
    return GetZoneId(GetUnitZoneIndex("player"))
end

function KOTK.BindTheaterSession(theater, forceReset)
    if not SV then return end
    SV._activeSessionByChar = SV._activeSessionByChar or {}
    local cid = GetCurrentCharacterId()
    local zId = GetCurrentZoneNumericId()
    if theater == "cyro" or theater == "ic" or theater == "bg" then
        local cur = SV._activeSessionByChar[cid]
        local diffBgMap = (theater == "bg") and cur and (cur.theater == "bg") and ((cur.zoneId or 0) > 0) and (zId > 0) and (cur.zoneId ~= zId)
        if forceReset or not cur or cur.theater ~= theater or diffBgMap or type(cur.data) ~= "table" then
            cur = { theater = theater, zoneId = zId, data = NewEmptySessionTable() }
            SV._activeSessionByChar[cid] = cur
        elseif theater == "bg" and zId > 0 and (cur.zoneId or 0) == 0 then
            cur.zoneId = zId
        end
        KOTK.SessionData = cur.data
    elseif forceReset then
        SV._activeSessionByChar[cid] = nil
        KOTK.SessionData = NewEmptySessionTable()
    else
        local cur = SV._activeSessionByChar[cid]
        KOTK.SessionData = (cur and type(cur.data) == "table") and cur.data or NewEmptySessionTable()
    end
end
KOTK.GetCurrentPvPTheater = GetCurrentPvPTheater
local function SaveActiveTheaterStreak(theater)
    if not SV then return end
    SV._activeStreakByChar = SV._activeStreakByChar or {}
    local cid = GetCurrentCharacterId()
    if theater ~= "none" and killStreak > 0 then
        SV._activeStreakByChar[cid] = {
            theater = theater,
            streak  = killStreak,
            nuke    = nukeAnnounced == true,
            herald  = heraldAnnounced == true,
        }
    else
        SV._activeStreakByChar[cid] = nil
    end
end
local function FlushKillAnnouncement()
    SaveActiveTheaterStreak(GetCurrentPvPTheater()) if KOTK.BroadcastSquadMilestone then KOTK.BroadcastSquadMilestone(multiKillCount, killStreak) end; EVENT_MANAGER:UnregisterForUpdate("SmiteKillBatch"); if not SV or not SV.enabled then return end; TriggerKillBorderAura(multiKillCount, killStreak); if INTERNAL.RecordPersonalKill then local mk=(multiKillCount>=8 and "T_8X") or (multiKillCount==7 and "T_7X") or (multiKillCount==6 and "T_6X") or (multiKillCount==5 and "T_5X") or (multiKillCount==4 and "T_4X") or (multiKillCount==3 and "T_3X") or (multiKillCount==2 and "T_2X") or (not firstBloodDone and "T_FB") or nil; INTERNAL.RecordPersonalKill(mk,killStreak) end; local victim=pendingVictim~="" and pendingVictim or L("FOE"); local isFB=pendingWasFirstBlood; pendingWasFirstBlood=false; local sCfg=STREAK_CFG[killStreak]; local multiTag=(multiKillCount>=2) and ("\nMulti: "..multiKillCount.."x") or ""; local streakTag=sCfg and string.format(L("SER_TAG"),L(sCfg.key),killStreak) or string.format(L("UNBROKEN"),killStreak); if killStreak>=70 then local c70=STREAK_CFG[70]; heraldAnnounced=true; local sub70=(killStreak==70) and L("SUB_70_EXACT") or string.format(L("SUB_70_PLUS"),killStreak); if killStreak==70 then heraldSequenceUntil = GetGameTimeMilliseconds() + 13600; local p2Ic=SV[c70.ik]; zo_callLater(function() if killStreak>=70 then ShowBanner(L("HERALD_P2_TITLE"),L("HERALD_P2_SUB"),1,0.84,0,9,p2Ic,7,false) end end,4500); zo_callLater(function() if killStreak>=70 and KOTKUltimateUnlockUI then KOTKUltimateUnlockUITitle:SetText(L("HERALD_P3_TITLE")); KOTKUltimateUnlockUISub:SetText(L("HERALD_P3_SUB")); KOTKUltimateUnlockUI:SetAlpha(0); KOTKUltimateUnlockUI:SetScale(0.65); KOTKUltimateUnlockUI:SetHidden(false); PlayChosenSound(10,true,true); TriggerKillBorderAura(multiKillCount, 70); local stMs=GetGameTimeMilliseconds(); EVENT_MANAGER:UnregisterForUpdate("KOTKUltimateAnim"); EVENT_MANAGER:RegisterForUpdate("KOTKUltimateAnim",25,function() local el=GetGameTimeMilliseconds()-stMs; if el<350 then local p=el/350; KOTKUltimateUnlockUI:SetAlpha(p); KOTKUltimateUnlockUI:SetScale(0.65+0.42*p) elseif el<550 then local p=(el-350)/200; KOTKUltimateUnlockUI:SetAlpha(1); KOTKUltimateUnlockUI:SetScale(1.07-0.07*p) elseif el<3800 then KOTKUltimateUnlockUI:SetAlpha(1); KOTKUltimateUnlockUI:SetScale(1.0) elseif el<4600 then KOTKUltimateUnlockUI:SetAlpha(1-(el-3800)/800) else EVENT_MANAGER:UnregisterForUpdate("KOTKUltimateAnim"); KOTKUltimateUnlockUI:SetHidden(true) end end) end end,9000) end; if killStreak==70 or GetGameTimeMilliseconds() >= heraldSequenceUntil then ShowBanner(L("S_70"),(sub70..multiTag),1,0.1,0.1,(killStreak==70) and SV[c70.sk] or (SV.soundStreak70Mid or 6),SV[c70.ik],(killStreak==70) and SV[c70.ak] or 4,(killStreak==70)) end; return elseif killStreak>=50 then local c50=STREAK_CFG[50]; local sub50=(killStreak==50) and string.format(L("ELIM_STREAK"),50) or string.format(L("SUB_TO_70"),killStreak,70-killStreak); ShowBanner(L("S_50"),(sub50..multiTag),1,0.1,0.1,(killStreak==50) and SV[c50.sk] or (SV.soundStreak50Mid or 14),SV[c50.ik],(killStreak==50) and SV[c50.ak] or 4,(killStreak==50)); return elseif killStreak>=30 then local c30=STREAK_CFG[30]; local sub30=(killStreak==30) and string.format(L("ELIM_STREAK"),30) or string.format(L("SUB_TO_50"),killStreak,50-killStreak); ShowBanner(L("S_30"),(sub30..multiTag),1,0.1,0.1,(killStreak==30) and SV[c30.sk] or (SV.soundStreak30Mid or 13),SV[c30.ik],(killStreak==30) and SV[c30.ak] or 4,(killStreak==30)); return elseif killStreak>=15 then local titleText=(killStreak==15) and L("S_15") or L("S_"..killStreak); if killStreak==15 then nukeAnnounced=true end; local subKey=(killStreak==15) and "ELIM_NUKE" or "ELIM_STREAK"; ShowBanner(titleText,(string.format(L(subKey),killStreak)..multiTag),1,0.1,0.1,SV[sCfg.sk],SV[sCfg.ik],SV[sCfg.ak],(killStreak==15)); return end; if isFB and multiKillCount < 2 then ShowBanner(L("T_FB"),string.format(L("FB_SUB_1"),victim),0.95,0.15,0.15,SV.soundFirstBlood,SV.iconFirstBlood,SV.animFirstBlood,false); return end; if multiKillCount>=8 then ShowBanner(L("T_8X"),string.format(L("ELIM_MULTI"),multiKillCount,streakTag),1,0.1,0.1,SV.soundChain,SV.iconChain,SV.animChain,false); return elseif multiKillCount>=2 then local mCfg=MULTI_CFG[multiKillCount]; ShowBanner(L(mCfg.key),(multiKillCount<=3) and (sCfg and string.format(L("SER_TAG"),L(sCfg.key),killStreak):gsub("^\n", "") or "") or string.format(L("ELIM_MULTI"),multiKillCount,streakTag),mCfg.col[1],mCfg.col[2],mCfg.col[3],SV[mCfg.sk],SV[mCfg.ik],SV[mCfg.ak],false); return end; if sCfg then ShowBanner(L(sCfg.key),string.format(L("ELIM_STREAK"),killStreak),1,0.84,0,SV[sCfg.sk],SV[sCfg.ik],SV[sCfg.ak],false); return end; ShowBanner(L("T_SINGLE"),"",0.9,0.85,0.75,SV.soundSingle,SV.iconSingle,SV.animSingle,false) end
KOTK.FlushKillAnnouncement = FlushKillAnnouncement; local cachedPlayerNameClean = nil; local function GetCleanPlayerName() if not cachedPlayerNameClean then cachedPlayerNameClean = zo_strformat(SI_UNIT_NAME, GetUnitName("player")) end; return cachedPlayerNameClean end; local lastVictimName,lastVictimTime="",0; local function OnKillingBlow(_,res,isErr,abName,_,_,srcName,srcType,tgtName,tgtType) if not SV or not SV.enabled or isErr or not abName or abName=="" then return end; if not srcName or zo_strformat(SI_UNIT_NAME,srcName)~=GetCleanPlayerName() or tgtType~=COMBAT_UNIT_TYPE_OTHER or not tgtName or tgtName==""  or zo_strformat(SI_UNIT_NAME,tgtName)==GetCleanPlayerName() then return end; if not IsActiveWorldBattleground() and not IsPlayerInAvAWorld() then return end; local now=GetGameTimeMilliseconds(); if tgtName==lastVictimName and (now-lastVictimTime)<50 then return end; lastVictimName=tgtName; lastVictimTime=now; if not IsActiveWorldBattleground() then KingOfTheKill._farmLog=KingOfTheKill._farmLog or {}; local fKey=zo_strformat(SI_UNIT_NAME,tgtName); local rec=KingOfTheKill._farmLog[fKey]; if not rec or (now-rec.first)>45000 then KingOfTheKill._farmLog[fKey]={count=1,first=now} else rec.count=rec.count+1; if rec.count>3 then return end end end; if INTERNAL.RecordNemesisKill then INTERNAL.RecordNemesisKill(tgtName, IsActiveWorldBattleground() and "BG" or (IsInImperialCity() and "IC" or "Cyro")) end; local winMs=(multiKillCount>=5) and 15000 or ((multiKillCount>=3) and 17000 or 20000); multiKillCount=((now-lastKillTime)<=winMs) and (multiKillCount+1) or 1; lastKillTime=now; killStreak=killStreak+1; local fmt=zo_strformat(SI_UNIT_NAME,tgtName); if fmt~="" then pendingVictim=fmt end; if not firstBloodDone and IsActiveWorldBattleground() then firstBloodDone=true; pendingWasFirstBlood=true end; EVENT_MANAGER:UnregisterForUpdate("SmiteKillBatch"); EVENT_MANAGER:RegisterForUpdate("SmiteKillBatch",120,FlushKillAnnouncement) end; 
local function OpenMailTo(recipient, subject)
    SCENE_MANAGER:Show("mailSend")
    zo_callLater(function()
        ZO_MailSendToField:SetText(recipient)
        ZO_MailSendSubjectField:SetText(subject)
        ZO_MailSendBodyField:TakeFocus()
    end, 150)
end

local function BuildPublicMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end
    LAM:RegisterAddonPanel("KingOfTheKillPublicOptions", { type="panel", name="King of the Kill", displayName="|cFFD700King of the Kill (PvP Announcer)|r", author="@Akalaan", version = "21.0", registerForRefresh = true, requiresReload = true, registerForDefaults=true })
    local controls = {
        { type="dropdown", name=function() return L("LANG_LABEL") end, choices={"English","Français"}, choicesValues={"en","fr"}, requiresReload = true, getFunc=function() return SV.language or "en" end, setFunc=function(v) SV.language=v; if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay() end end, default="en" },
        { type="description", text=function() return L("CREATED_BY") end },
        { type="button", name=function() return L("DONATE_BTN") end, tooltip=function() return L("DONATE_TIP") end, func=function() OpenMailTo("@Akalaan","Donation - King of the Kill") end, width="half" },
        { type="button", name=function() return L("BUG_BTN") end, tooltip=function() return L("BUG_TIP") end, func=function() OpenMailTo("@Akalaan","Bug Report / Suggestion - King of the Kill") end, width="half" },
        { type="checkbox", name=function() return L("ENABLE_ADDON") end, getFunc=function() return SV.enabled end, setFunc=function(v) SV.enabled=v end, default=true },
        { type="checkbox", name=function() return L("HIDE_NATIVE") end, getFunc=function() return SV.hideNativeKillMsg~=false end, setFunc=function(v) SV.hideNativeKillMsg=v end, default=true },
        { type="checkbox", name=function() return (SV and SV.language=="fr") and "Flash bordure d'écran (Kill)" or "Screen Border Kill Flash" end, getFunc=function() return SV.killBorder~=false end, setFunc=function(v) SV.killBorder=v end, default=true },
        { type="slider", name=function() return L("VOL_GENERAL") end, min=0, max=100, step=5, getFunc=function() return SV.volGeneral or 80 end, setFunc=function(v) SV.volGeneral=v; PlayChosenSound(SV.soundDouble or 4,false,true) end, default=80 },
        { type="slider", name=function() return L("VOL_NUKE") end, min=0, max=100, step=5, getFunc=function() return SV.volNuke or 100 end, setFunc=function(v) SV.volNuke=v; PlayChosenSound(SV.soundStreak15 or 9,true,true) end, default=100 },
        { type="slider", name=function() return L("POS_Y") end, min=-450, max=250, step=10, getFunc=function() return SV.posY or -280 end, setFunc=function(v) SV.posY=v; ShowBanner("POSITION Y : "..v,L("POS_Y_SUB"),1,0.84,0,nil,SV.iconPenta,1,false) end, default=-280 },
        { type="slider", name=function() return (SV and SV.language=="fr") and "Position horizontale (Position X)" or "Horizontal Position (Position X)" end, min=-600, max=600, step=10, getFunc=function() return SV.posX or 0 end, setFunc=function(v) SV.posX=v; ShowBanner("POSITION X : "..v, (SV and SV.language=="fr") and "Aperçu largeur" or "Width preview",1,0.84,0,nil,SV.iconPenta,1,false) end, default=0 },
                { type="header", name=function() return (SV and SV.language=="fr") and "|c55CCFFAperçu & Test Audio (Sans impact sur les stats)|r" or "|c55CCFFAudio & Visual Preview (Does not affect stats)|r" end },
        { type="button", name="TEST", func=function() ShowBanner(L("T_3X"), L("PREV_ANIM"), 1, 0.65, 0, SV.soundTriple, SV.iconTriple, SV.animTriple, false); TriggerKillBorderAura(3, 3) end, width="third" },
        { type="button", name="TEST", func=function() ShowBanner(L("S_5"), L("PREV_ANIM"), 1, 0.84, 0, SV.soundStreak5, SV.iconStreak5, SV.animStreak5, false); TriggerKillBorderAura(1, 5) end, width="third" },
        { type="button", name="TEST", func=function() ShowBanner(L("S_10"), L("PREV_ANIM"), 1, 0.84, 0, SV.soundStreak10, SV.iconStreak10, SV.animStreak10, false); TriggerKillBorderAura(1, 10) end, width="third" },
{ type="header", name=function() return (SV and SV.language=="fr") and "|c00FF88Compteur Live (HUD) & Tableau de Groupe|r" or "|c00FF88Live Kill HUD & Group Scoreboard|r" end },
        { type="checkbox", name=function() return (SV and SV.language=="fr") and "Afficher le compteur PvP (HUD)" or "Show Live PvP Kill Counter (HUD)" end, getFunc=function() return SV.hudEnabled~=false end, setFunc=function(v) SV.hudEnabled=v; if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay() end end, default=true },
        { type="checkbox", name=function() return (SV and SV.language=="fr") and "Verrouiller position HUD" or "Lock HUD Position" end, getFunc=function() return SV.hudLocked==true end, setFunc=function(v) SV.hudLocked=v; if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay() end end, default=false },
        { type="slider", name=function() return (SV and SV.language=="fr") and "Taille HUD (%)" or "HUD Scale (%)" end, min=70, max=150, step=5, getFunc=function() return SV.hudScale or 100 end, setFunc=function(v) SV.hudScale=v; if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay() end end, default=100 },
        { type="slider", name=function() return (SV and SV.language=="fr") and "Opacité HUD (%)" or "HUD Opacity (%)" end, min=0, max=100, step=5, getFunc=function() return SV.hudAlpha or 90 end, setFunc=function(v) SV.hudAlpha=v; if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay() end end, default=90 },
        { type="button", name=function() return (SV and SV.language=="fr") and "|cFFD700Ouvrir Tableau de Groupe & Stats (/kotk)|r" or "|cFFD700Open Group Scoreboard & Stats (/kotk)|r" end, func=function() SLASH_COMMANDS["/kotk"]() end },
    }
    if KOTK.AppendQueueMenuOptions then KOTK.AppendQueueMenuOptions(controls) end
    LAM:RegisterOptionControls("KingOfTheKillPublicOptions", controls)
end

EVENT_MANAGER:RegisterForEvent("KingOfTheKillLoaded", EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= "KingOfTheKill" then return end
    EVENT_MANAGER:UnregisterForEvent("KingOfTheKillLoaded", EVENT_ADD_ON_LOADED)
    SV = ZO_SavedVars:NewAccountWide("KingOfTheKillPublicSV", 80, nil, defaults); if SV and SV._savedUiVol ~= nil then SetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_UI_VOLUME, tostring(SV._savedUiVol)); SV._savedUiVol = nil end; if KOTK.BindTheaterSession then KOTK.BindTheaterSession(GetCurrentPvPTheater(), false) end
local SV_Backup = ZO_SavedVars:NewAccountWide("KingOfTheKillVars", 80, nil, {})
if SV_Backup and not SV_Backup._migratedAllTimeV2 then
    SV.allTimeStats = SV.allTimeStats or { totalKills=0, bestStreak=0, mvpCount=0, medals={} }
    SV.allTimeStats.medals = SV.allTimeStats.medals or {}
    local bAt = SV_Backup.allTimeStats
    if bAt then
        SV.allTimeStats.totalKills = (SV.allTimeStats.totalKills or 0) + (bAt.totalKills or 0)
        SV.allTimeStats.mvpCount   = (SV.allTimeStats.mvpCount or 0) + (bAt.mvpCount or 0)
        SV.allTimeStats.bestStreak = math.max(SV.allTimeStats.bestStreak or 0, bAt.bestStreak or 0)
        if bAt.medals then
            for k, v in pairs(bAt.medals) do
                SV.allTimeStats.medals[k] = (SV.allTimeStats.medals[k] or 0) + (v or 0)
            end
        end
    end
    if (SV_Backup.totalKills or 0) > 0 and not SV_Backup._migratedToPublicSV then
        SV.allTimeStats.totalKills = (SV.allTimeStats.totalKills or 0) + (SV_Backup.totalKills or 0)
        SV.allTimeStats.mvpCount   = (SV.allTimeStats.mvpCount or 0) + (SV_Backup.mvpCount or 0)
        SV.allTimeStats.bestStreak = math.max(SV.allTimeStats.bestStreak or 0, SV_Backup.maxStreak or 0)
    end
    for _, sk in ipairs({"S_30", "S_50", "S_70"}) do
        if SV_Backup["unlocked_" .. sk] then SV["unlocked_" .. sk] = true end
    end
    SV_Backup._migratedToPublicSV = true
    SV_Backup._migratedAllTimeV2 = true
end
if SV_Backup and not SV_Backup._migratedDuelsV1 and type(SV_Backup.duelsByChar) == "table" then
    SV.duelsByChar = SV.duelsByChar or {}
    for cid, b in pairs(SV_Backup.duelsByChar) do
        if type(b) == "table" then
            local dst = SV.duelsByChar[cid] or { duels1v1 = { wins = 0, losses = 0, winStreak = 0, bestWinStreak = 0, byOpponent = {} }, nemesis = { byOpponent = {} } }
            dst.duels1v1 = dst.duels1v1 or { wins = 0, losses = 0, winStreak = 0, bestWinStreak = 0, byOpponent = {} }
            dst.duels1v1.byOpponent = dst.duels1v1.byOpponent or {}
            dst.nemesis = dst.nemesis or { byOpponent = {} }
            dst.nemesis.byOpponent = dst.nemesis.byOpponent or {}
            if type(b.duels1v1) == "table" then
                dst.duels1v1.wins = (dst.duels1v1.wins or 0) + (b.duels1v1.wins or 0)
                dst.duels1v1.losses = (dst.duels1v1.losses or 0) + (b.duels1v1.losses or 0)
                dst.duels1v1.bestWinStreak = math.max(dst.duels1v1.bestWinStreak or 0, b.duels1v1.bestWinStreak or 0)
                if type(b.duels1v1.byOpponent) == "table" then
                    for opp, rec in pairs(b.duels1v1.byOpponent) do
                        local cur = dst.duels1v1.byOpponent[opp] or { w = 0, l = 0, last = 0 }
                        cur.w = (cur.w or 0) + (rec.w or 0)
                        cur.l = (cur.l or 0) + (rec.l or 0)
                        cur.last = math.max(cur.last or 0, rec.last or 0)
                        cur.cid, cur.cName, cur.cIcon, cur.cp, cur.lvl, cur.acct = cur.cid or rec.cid, cur.cName or rec.cName, cur.cIcon or rec.cIcon, cur.cp or rec.cp, cur.lvl or rec.lvl, cur.acct or rec.acct
                        dst.duels1v1.byOpponent[opp] = cur
                    end
                end
            end
            if type(b.nemesis) == "table" and type(b.nemesis.byOpponent) == "table" then
                for opp, rec in pairs(b.nemesis.byOpponent) do
                    local cur = dst.nemesis.byOpponent[opp] or { k = 0, d = 0, z = rec.z or "Cyro", last = 0 }
                    cur.k = (cur.k or 0) + (rec.k or 0)
                    cur.d = (cur.d or 0) + (rec.d or 0)
                    cur.last = math.max(cur.last or 0, rec.last or 0)
                    cur.cid, cur.cName, cur.cIcon, cur.cp, cur.lvl, cur.acct = cur.cid or rec.cid, cur.cName or rec.cName, cur.cIcon or rec.cIcon, cur.cp or rec.cp, cur.lvl or rec.lvl, cur.acct or rec.acct
                    dst.nemesis.byOpponent[opp] = cur
                end
            end
            SV.duelsByChar[cid] = dst
        end
    end
    SV_Backup._migratedDuelsV1 = true
end
    SV.allTimeStats = SV.allTimeStats or { totalKills=0, bestStreak=0, medals={} }
    SV.allTimeStats.medals = SV.allTimeStats.medals or {}
    SV.iconStreak30 = idxSecret30; SV.iconStreak50 = idxSecret50
    if not SV.iconStreak70 then SV.iconStreak70 = 89 end
    if not SV.soundStreak30Mid then SV.soundStreak30Mid = defaults.soundStreak30Mid end
    if not SV.soundStreak50Mid then SV.soundStreak50Mid = defaults.soundStreak50Mid end
    if not SV.soundStreak70Mid then SV.soundStreak70Mid = defaults.soundStreak70Mid end
    SmiteAnnouncerUI:SetHidden(true)
    local function SetupAntiOverlap()
        local function IsBlockingActive() return SV and SV.enabled and (SV.hideNativeKillMsg ~= false) and (IsActiveWorldBattleground() or IsPlayerInAvAWorld()) end
        local handlers = ZO_CenterScreenAnnounce_GetEventHandlers()
        if handlers[EVENT_BATTLEGROUND_KILL] then local orig = handlers[EVENT_BATTLEGROUND_KILL]; handlers[EVENT_BATTLEGROUND_KILL] = function(...) if IsBlockingActive() then return end return orig(...) end end
        do
            local origP = CENTER_SCREEN_ANNOUNCE.AddMessageWithParams
            CENTER_SCREEN_ANNOUNCE.AddMessageWithParams = function(self, params, ...)
                if IsBlockingActive() and params then
                    local t1, t2 = string.lower(tostring(params.mainText or "")), string.lower(tostring(params.secondaryText or ""))
                    if string.find(t1,"achevé",1,true) or string.find(t1,"aidé à tuer",1,true) or string.find(t1,"killed",1,true) or string.find(t2,"achevé",1,true) or string.find(t2,"killed",1,true) then return end
                end
                return origP(self, params, ...)
            end
        end
    end
    if KOTK.InitCombatSync then KOTK.InitCombatSync() end; if KOTK.InitDashboard then KOTK.InitDashboard() end; if KOTK.InitQueueBar then KOTK.InitQueueBar() end; BuildPublicMenu(); SetupAntiOverlap()
    EVENT_MANAGER:RegisterForEvent("KingOfTheKillDuelFinished", EVENT_DUEL_FINISHED, function(_, duelResult, wasLocalPlayersResult, opponentCharacterName, opponentDisplayName)
        if not INTERNAL.RecordDuelResult then return end
        if duelResult == DUEL_RESULT_WON then
            INTERNAL.RecordDuelResult(wasLocalPlayersResult == true, opponentCharacterName, opponentDisplayName)
        elseif duelResult == DUEL_RESULT_FORFEIT then
            INTERNAL.RecordDuelResult(wasLocalPlayersResult ~= true, opponentCharacterName, opponentDisplayName)
        end
    end)
    EVENT_MANAGER:RegisterForEvent("KingOfTheKillCombat", EVENT_COMBAT_EVENT, OnKillingBlow)
    EVENT_MANAGER:AddFilterForEvent("KingOfTheKillCombat", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_KILLING_BLOW, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    function KOTK.ResetInternalStreaks() killStreak=0; multiKillCount=0; firstBloodDone=false; nukeAnnounced=false; heraldAnnounced=false; heraldSequenceUntil=0; if SV and SV._activeStreakByChar then SV._activeStreakByChar[GetCurrentCharacterId()] = nil end end; EVENT_MANAGER:RegisterForEvent("KingOfTheKillDead", EVENT_PLAYER_DEAD, function() KOTK.ResetInternalStreaks(); if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay(0) end end)
    local lastStreakTheater = "none"
EVENT_MANAGER:RegisterForEvent("KingOfTheKillZone", EVENT_PLAYER_ACTIVATED, function()
    local theater = GetCurrentPvPTheater()
    local cid = GetCurrentCharacterId()
    local saved = (SV and SV._activeStreakByChar) and SV._activeStreakByChar[cid] or nil
    local savedSess = (SV and SV._activeSessionByChar) and SV._activeSessionByChar[cid] or nil
    local zId = GetCurrentZoneNumericId()
    if theater == "none" and savedSess and (savedSess.theater == "bg" or savedSess.theater == "cyro" or savedSess.theater == "ic") and savedSess.zoneId and savedSess.zoneId ~= 0 and zId == savedSess.zoneId then
        theater = savedSess.theater
    end
    local sameTheater = (theater ~= "none") and (theater == lastStreakTheater or (saved and saved.theater == theater) or (savedSess and savedSess.theater == theater))
    if sameTheater and theater == "bg" and savedSess and savedSess.theater == "bg" and savedSess.zoneId and savedSess.zoneId ~= 0 and zId ~= 0 and savedSess.zoneId ~= zId then
        sameTheater = false
    end
    if sameTheater then
        if killStreak == 0 and saved and saved.theater == theater and (saved.streak or 0) > 0 then
            killStreak      = saved.streak
            nukeAnnounced   = (saved.nuke == true)
            heraldAnnounced = (saved.herald == true)
        end
        multiKillCount       = 0
        heraldSequenceUntil  = 0
        pendingVictim        = ""
        pendingWasFirstBlood = false
        if KOTK.BindTheaterSession then KOTK.BindTheaterSession(theater, false) end; SaveActiveTheaterStreak(theater)
        if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay(killStreak) end
    else
        KOTK.ResetInternalStreaks()
        if KOTK.BindTheaterSession then KOTK.BindTheaterSession(theater, true) end; SaveActiveTheaterStreak(theater)
        if KOTK.UpdateHudDisplay then KOTK.UpdateHudDisplay(0) end
    end
    lastStreakTheater = theater
end)
end)
