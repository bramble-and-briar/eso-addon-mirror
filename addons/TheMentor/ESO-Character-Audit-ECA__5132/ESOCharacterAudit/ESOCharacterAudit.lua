-- Read-only export. No inventory, binding, research, combat or trading actions.
ESOCharacterAudit = ESOCharacterAudit or {}
local ECA = ESOCharacterAudit
local AuditFarming = ECA.Farming
local AuditGuide = ECA.Guide
local AuditIntegrations = ECA.Integrations
local AuditLive = ECA.Live
local AuditProgress = ECA.Progress
local AuditQuests = ECA.Quests
local AuditQuickAccess = ECA.QuickAccess
local AuditShopping = ECA.Shopping
local AuditState = ECA.State
local AuditStorage = ECA.Storage
local AuditUI = ECA.UI
local AuditZones = ECA.Zones
local NAME = "ESOCharacterAudit"
local root, world, charId, running, bankOpen, guildOpen = nil, nil, nil, false, false, false
local guildDataReady=false
local report, errors, calls = nil, nil, 0
local stage, sliced = "idle", false
local diagnostic
local liveQueue, liveSettings
local setTargets, fullSetsPending={},false
local housingBag, bankRevision= nil,0
local L=AuditLive
local VERSION=L.VERSION
local syncBags={syncpack="BAG_BACKPACK",syncworn="BAG_WORN",synccraft="BAG_VIRTUAL"}
local function isSync(mode) return mode=="syncwallet" or mode=="syncsets" or mode=="syncrecipes" or mode=="syncmotifs" or mode=="synclearnables" or mode=="synctraits" or mode=="synccollectibles" or syncBags[mode]~=nil end
-- Runtime access check against the client's own documented classifiers.
-- This is classification only, not a call to a protected/private function.
local checked={}
local function publicOnly(name)
    if checked[name] then return true end
    if type(IsPrivateFunction)~="function" or type(IsProtectedFunction)~="function" then return false,"client classification unavailable" end
    local a,private=pcall(IsPrivateFunction,name)
    local b,protected=pcall(IsProtectedFunction,name)
    if not a or not b or private~=false or protected~=false then return false,"not positively classified as public: "..name end
    checked[name]=true; return true
end
local function publicCall(name,resolver,...)
    local allowed,why=publicOnly(name)
    if not allowed then error(why,0) end
    local fn=resolver(); if type(fn)~="function" then error("Public API unavailable: "..name,0) end
    return fn(...)
end
-- Fixed allowlist for live Antiquity reads; no dynamic global traversal.
local antiquityReaders={
    IsUnitInCombat=function() return IsUnitInCombat end,
    GetNextAntiquityId=function() return GetNextAntiquityId end,
    GetAntiquitySetId=function() return GetAntiquitySetId end,
    GetAntiquitySetRewardId=function() return GetAntiquitySetRewardId end,
    GetRewardType=function() return GetRewardType end,
    GetItemRewardItemLink=function() return GetItemRewardItemLink end,
    GetNumAntiquitySetAntiquities=function() return GetNumAntiquitySetAntiquities end,
    GetAntiquitySetAntiquityId=function() return GetAntiquitySetAntiquityId end,
    DoesAntiquityHaveLead=function() return DoesAntiquityHaveLead end,
    DoesAntiquityRequireLead=function() return DoesAntiquityRequireLead end,
    GetAntiquityLeadTimeRemainingSeconds=function() return GetAntiquityLeadTimeRemainingSeconds end,
    GetNumAntiquitiesRecovered=function() return GetNumAntiquitiesRecovered end,
    GetNumAntiquityDigSites=function() return GetNumAntiquityDigSites end,
    GetAntiquityZoneId=function() return GetAntiquityZoneId end,
    GetZoneNameById=function() return GetZoneNameById end,
    GetAntiquityName=function() return GetAntiquityName end,
    GetItemLinkSetInfo=function() return GetItemLinkSetInfo end,
}
function AuditProgress.ReadAntiquity(name,...)
    if running then return nil,false end
    local actual=name=='EquipmentSetId' and 'GetItemLinkSetInfo' or name
    local resolver=antiquityReaders[actual];if not resolver then return nil,false end
    if name=='EquipmentSetId' then
        local link=...;local ok,has,setName,numBonuses,numEquipped,maxEquipped,id=pcall(publicCall,actual,resolver,link,false)
        if ok and has==true then return id,true end
        if not ok and ECA.ReportReadFailure then ECA.ReportReadFailure(actual,has) end
        return nil,false
    end
    local ok,v=pcall(publicCall,actual,resolver,...)
    if ok then return v,true end
    if ECA.ReportReadFailure then ECA.ReportReadFailure(actual,v) end
    return nil,false
end
-- Fixed allowlist for user-opened USPF detail views; no private/protected functions.
local skillReaders={GetCurrentCharacterId=function() return GetCurrentCharacterId end,GetZoneNameById=function() return GetZoneNameById end,GetCompletedQuestInfo=function() return GetCompletedQuestInfo end,GetQuestName=function() return GetQuestName end,GetAvailableSkillPoints=function() return GetAvailableSkillPoints end}
function AuditProgress.ReadSkill(name,...)
    if running or type(IsUnitInCombat)~='function' then return nil end
    local ok,combat=pcall(publicCall,'IsUnitInCombat',function() return IsUnitInCombat end,'player')
    if not ok then if ECA.ReportReadFailure then ECA.ReportReadFailure('IsUnitInCombat',combat) end; return nil end
    if combat~=false then return nil end
    local resolver=skillReaders[name];if not resolver then return nil end
    local a,v=pcall(publicCall,name,resolver,...)
    if a then return v end
    if ECA.ReportReadFailure then ECA.ReportReadFailure(name,v) end
end
local function log(kind, message)
    if not diagnostic then return end
    local entries=diagnostic.entries
    if #entries>=1000 then return end
    entries[#entries+1]={time=GetTimeStamp(),stage=stage,kind=kind,message=tostring(message)}
end
local function say(s) d("[ECA] " .. tostring(s)) end
local function scalar(v)
    local t = type(v)
    if t == "number" then if v == v and v ~= math.huge and v ~= -math.huge then return v end
    elseif t == "string" or t == "boolean" then return v
    elseif t == "userdata" then return tostring(v) end
end
local function note(name, err)
    local e = errors[name] or {count=0, first=tostring(err)}
    if e.count==0 then log("api",name..": "..tostring(err)) end
    e.count=e.count+1; errors[name]=e
end
local readers={
    GetNextZoneStoryZoneId=function() return GetNextZoneStoryZoneId end,
    GetCurrentMapId=function() return GetCurrentMapId end,
    GetMapTileTextureForMapId=function() return GetMapTileTextureForMapId end,
    GetNumMaps=function() return GetNumMaps end,
    GetMapIdByIndex=function() return GetMapIdByIndex end,
    GetMapNameById=function() return GetMapNameById end,
    GetCVar=function() return GetCVar end,
    HasCompletedQuest=function() return HasCompletedQuest end,
    GetQuestName=function() return GetQuestName end,
    GetQuestZoneId=function() return GetQuestZoneId end,
    GetJournalQuestRepeatType=function() return GetJournalQuestRepeatType end,
    GetJournalQuestNumRewards=function() return GetJournalQuestNumRewards end,
    GetJournalQuestRewardInfo=function() return GetJournalQuestRewardInfo end,

    CanItemLinkBeTraitResearched=function() return CanItemLinkBeTraitResearched end,
    CanItemBeDeconstructed=function() return CanItemBeDeconstructed end,
    GetAPIVersion=function() return GetAPIVersion end,
    GetAchievementCategoryInfo=function() return GetAchievementCategoryInfo end,
    GetAchievementId=function() return GetAchievementId end,
    GetAchievementInfo=function() return GetAchievementInfo end,
    GetAchievementSubCategoryInfo=function() return GetAchievementSubCategoryInfo end,
    GetAchievementTimestamp=function() return GetAchievementTimestamp end,
    GetActiveHotbarCategory=function() return GetActiveHotbarCategory end,
    GetActiveWeaponPairInfo=function() return GetActiveWeaponPairInfo end,
    GetAdvancedStatCategoryInfo=function() return GetAdvancedStatCategoryInfo end,
    GetAdvancedStatInfo=function() return GetAdvancedStatInfo end,
    GetAdvancedStatValue=function() return GetAdvancedStatValue end,
    GetAdvancedStatsCategoryId=function() return GetAdvancedStatsCategoryId end,
    GetAttributeSpentPoints=function() return GetAttributeSpentPoints end,
    GetAttributeUnspentPoints=function() return GetAttributeUnspentPoints end,
    GetAvailableSkillPoints=function() return GetAvailableSkillPoints end,
    GetBagSize=function() return GetBagSize end,
    GetChampionDisciplineId=function() return GetChampionDisciplineId end,
    GetChampionDisciplineName=function() return GetChampionDisciplineName end,
    GetChampionSkillId=function() return GetChampionSkillId end,
    GetChampionSkillMaxPoints=function() return GetChampionSkillMaxPoints end,
    GetChampionSkillName=function() return GetChampionSkillName end,
    GetChampionSkillType=function() return GetChampionSkillType end,
    GetCharacterInfo=function() return GetCharacterInfo end,
    GetCollectibleCategoryInfo=function() return GetCollectibleCategoryInfo end,
    GetCollectibleId=function() return GetCollectibleId end,
    GetCollectibleReferenceId=function() return GetCollectibleReferenceId end,
    GetCombinationNumCollectibleComponents=function() return GetCombinationNumCollectibleComponents end,
    GetCombinationNumUnlockedCollectibles=function() return GetCombinationNumUnlockedCollectibles end,
    GetCombinationCollectibleComponentId=function() return GetCombinationCollectibleComponentId end,
    GetCombinationUnlockedCollectibleId=function() return GetCombinationUnlockedCollectibleId end,
    GetCollectibleInfo=function() return GetCollectibleInfo end,
    GetCollectibleSubCategoryInfo=function() return GetCollectibleSubCategoryInfo end,
    GetCraftedAbilityActiveScriptIds=function() return GetCraftedAbilityActiveScriptIds end,
    GetCraftedAbilityDisplayName=function() return GetCraftedAbilityDisplayName end,
    GetCraftedAbilityIdAtIndex=function() return GetCraftedAbilityIdAtIndex end,
    GetCraftedAbilityScriptDisplayName=function() return GetCraftedAbilityScriptDisplayName end,
    GetCurrencyAmount=function() return GetCurrencyAmount end,
    GetCurrencyName=function() return GetCurrencyName end,
    GetCurrencyPlayerStoredLocation=function() return GetCurrencyPlayerStoredLocation end,
    GetEarnedAchievementPoints=function() return GetEarnedAchievementPoints end,
    GetGuildName=function() return GetGuildName end,
    GetItemInfo=function() return GetItemInfo end,
    GetItemLink=function() return GetItemLink end,
    GetItemLinkArmorType=function() return GetItemLinkArmorType end,
    GetZoneNameById=function() return GetZoneNameById end,
    GetItemLinkBindType=function() return GetItemLinkBindType end,
    GetItemLinkCondition=function() return GetItemLinkCondition end,
    GetItemLinkDisplayQuality=function() return GetItemLinkDisplayQuality end,
    GetItemLinkEnchantInfo=function() return GetItemLinkEnchantInfo end,
    GetItemLinkEquipType=function() return GetItemLinkEquipType end,
    GetItemLinkFunctionalQuality=function() return GetItemLinkFunctionalQuality end,
    GetItemLinkItemId=function() return GetItemLinkItemId end,
    GetItemLinkItemSetCollectionSlot=function() return GetItemLinkItemSetCollectionSlot end,
    GetItemLinkItemType=function() return GetItemLinkItemType end,
    GetItemLinkContainerCollectibleId=function() return GetItemLinkContainerCollectibleId end,
    GetItemLinkItemUseType=function() return GetItemLinkItemUseType end,
    GetItemLinkItemUseReferenceId=function() return GetItemLinkItemUseReferenceId end,
    IsCollectibleUnlocked=function() return IsCollectibleUnlocked end,
    GetItemLinkName=function() return GetItemLinkName end,
    GetItemLinkNumEnchantCharges=function() return GetItemLinkNumEnchantCharges end,
    GetItemLinkRequiredChampionPoints=function() return GetItemLinkRequiredChampionPoints end,
    GetItemLinkRequiredLevel=function() return GetItemLinkRequiredLevel end,
    GetItemLinkSetInfo=function() return GetItemLinkSetInfo end,
    GetItemLinkTraitInfo=function() return GetItemLinkTraitInfo end,
    GetItemLinkTraitType=function() return GetItemLinkTraitType end,
    GetItemLinkValue=function() return GetItemLinkValue end,
    GetItemLinkWeaponType=function() return GetItemLinkWeaponType end,
    GetItemReconstructionCurrencyOptionCost=function() return GetItemReconstructionCurrencyOptionCost end,
    GetItemSetCollectionCategoryId=function() return GetItemSetCollectionCategoryId end,
    GetItemSetCollectionCategoryName=function() return GetItemSetCollectionCategoryName end,
    GetItemSetCollectionPieceInfo=function() return GetItemSetCollectionPieceInfo end,
    GetItemSetCollectionPieceItemLink=function() return GetItemSetCollectionPieceItemLink end,
    GetItemSetName=function() return GetItemSetName end,
    GetItemStyleName=function() return GetItemStyleName end,
    GetJournalQuestId=function() return GetJournalQuestId end,
    GetJournalQuestInfo=function() return GetJournalQuestInfo end,
    GetLoreBookInfo=function() return GetLoreBookInfo end,
    GetLoreCategoryInfo=function() return GetLoreCategoryInfo end,
    GetLoreCollectionInfo=function() return GetLoreCollectionInfo end,
    GetMaxSimultaneousSmithingResearch=function() return GetMaxSimultaneousSmithingResearch end,
    GetNextGuildBankSlotId=function() return GetNextGuildBankSlotId end,
    GetNextItemSetCollectionId=function() return GetNextItemSetCollectionId end,
    GetNextVirtualBagSlotId=function() return GetNextVirtualBagSlotId end,
    GetNumAchievementCategories=function() return GetNumAchievementCategories end,
    GetNumAdvancedStatCategories=function() return GetNumAdvancedStatCategories end,
    GetNumBuffs=function() return GetNumBuffs end,
    GetNumChampionDisciplineSkills=function() return GetNumChampionDisciplineSkills end,
    GetNumChampionDisciplines=function() return GetNumChampionDisciplines end,
    GetNumCharacters=function() return GetNumCharacters end,
    GetNumCollectibleCategories=function() return GetNumCollectibleCategories end,
    GetNumCraftedAbilities=function() return GetNumCraftedAbilities end,
    GetNumItemSetCollectionPieces=function() return GetNumItemSetCollectionPieces end,
    GetNumLoreCategories=function() return GetNumLoreCategories end,
    GetNumPointsSpentOnChampionSkill=function() return GetNumPointsSpentOnChampionSkill end,
    GetNumRecipeLists=function() return GetNumRecipeLists end,
    GetNumScriptsInSlotForCraftedAbility=function() return GetNumScriptsInSlotForCraftedAbility end,
    GetNumSkillAbilities=function() return GetNumSkillAbilities end,
    GetNumSkillLines=function() return GetNumSkillLines end,
    GetNumSkyShards=function() return GetNumSkyShards end,
    GetNumSmithingResearchLines=function() return GetNumSmithingResearchLines end,
    GetNumSpentChampionPoints=function() return GetNumSpentChampionPoints end,
    GetNumUnspentChampionPoints=function() return GetNumUnspentChampionPoints end,
    GetPlayerChampionPointsEarned=function() return GetPlayerChampionPointsEarned end,
    GetPlayerStat=function() return GetPlayerStat end,
    GetRecipeInfo=function() return GetRecipeInfo end,
    GetRecipeListInfo=function() return GetRecipeListInfo end,
    GetRidingStats=function() return GetRidingStats end,
    GetScriptIdAtSlotIndexForCraftedAbility=function() return GetScriptIdAtSlotIndexForCraftedAbility end,
    GetSecondsPlayed=function() return GetSecondsPlayed end,
    GetSelectedGuildBankId=function() return GetSelectedGuildBankId end,
    GetSkillAbilityId=function() return GetSkillAbilityId end,
    GetSkillAbilityInfo=function() return GetSkillAbilityInfo end,
    GetSkillAbilityUpgradeInfo=function() return GetSkillAbilityUpgradeInfo end,
    GetSkillLineDynamicInfo=function() return GetSkillLineDynamicInfo end,
    GetSkillLineId=function() return GetSkillLineId end,
    GetSkillLineNameById=function() return GetSkillLineNameById end,
    GetSkillLineXPInfo=function() return GetSkillLineXPInfo end,
    GetSlotBoundId=function() return GetSlotBoundId end,
    GetSlotName=function() return GetSlotName end,
    GetSlotType=function() return GetSlotType end,
    GetSmithingResearchLineInfo=function() return GetSmithingResearchLineInfo end,
    GetSmithingResearchLineTraitInfo=function() return GetSmithingResearchLineTraitInfo end,
    GetSmithingResearchLineTraitTimes=function() return GetSmithingResearchLineTraitTimes end,
    GetString=function() return GetString end,
    GetTotalAchievementPoints=function() return GetTotalAchievementPoints end,
    GetUnitAlliance=function() return GetUnitAlliance end,
    GetUnitBuffInfo=function() return GetUnitBuffInfo end,
    GetUnitClass=function() return GetUnitClass end,
    GetUnitLevel=function() return GetUnitLevel end,
    GetUnitName=function() return GetUnitName end,
    GetUnitPower=function() return GetUnitPower end,
    GetUnitRace=function() return GetUnitRace end,
    GetUnitTitle=function() return GetUnitTitle end,
    GetUnitZone=function() return GetUnitZone end,
    IsCraftedAbilityScribed=function() return IsCraftedAbilityScribed end,
    IsCraftedAbilityScriptUnlocked=function() return IsCraftedAbilityScriptUnlocked end,
    IsCraftedAbilityUnlocked=function() return IsCraftedAbilityUnlocked end,
    IsItemBound=function() return IsItemBound end,
    IsItemJunk=function() return IsItemJunk end,
    IsItemLinkBook=function() return IsItemLinkBook end,
    IsItemLinkBookKnown=function() return IsItemLinkBookKnown end,
    IsItemLinkForcedNotDeconstructable=function() return IsItemLinkForcedNotDeconstructable end,
    IsItemLinkRecipeKnown=function() return IsItemLinkRecipeKnown end,
    IsItemLinkReconstructed=function() return IsItemLinkReconstructed end,
    IsItemLinkSetCollectionPiece=function() return IsItemLinkSetCollectionPiece end,
    IsItemPlayerLocked=function() return IsItemPlayerLocked end,
    IsItemSellableOnTradingHouse=function() return IsItemSellableOnTradingHouse end,
    IsItemSetCollectionPieceUnlocked=function() return IsItemSetCollectionPieceUnlocked end,
    IsItemSetCollectionSlotUnlocked=function() return IsItemSetCollectionSlotUnlocked end,
    IsItemStolen=function() return IsItemStolen end,
    IsScribingEnabled=function() return IsScribingEnabled end,
    IsTraitKnownForItem=function() return IsTraitKnownForItem end,
    IsUnitInCombat=function() return IsUnitInCombat end,
    IsValidQuestIndex=function() return IsValidQuestIndex end,
}
local constants={
    ATTRIBUTE_HEALTH=function() return ATTRIBUTE_HEALTH end,
    ATTRIBUTE_MAGICKA=function() return ATTRIBUTE_MAGICKA end,
    ATTRIBUTE_NONE=function() return ATTRIBUTE_NONE end,
    ATTRIBUTE_STAMINA=function() return ATTRIBUTE_STAMINA end,
    BAG_BACKPACK=function() return BAG_BACKPACK end,
    BAG_BANK=function() return BAG_BANK end,
    BAG_GUILDBANK=function() return BAG_GUILDBANK end,
    BAG_HOUSE_BANK_=function() return BAG_HOUSE_BANK_ end,
    BAG_SUBSCRIBER_BANK=function() return BAG_SUBSCRIBER_BANK end,
    BAG_VIRTUAL=function() return BAG_VIRTUAL end,
    BAG_WORN=function() return BAG_WORN end,
    COMBAT_MECHANIC_FLAGS_HEALTH=function() return COMBAT_MECHANIC_FLAGS_HEALTH end,
    COMBAT_MECHANIC_FLAGS_MAGICKA=function() return COMBAT_MECHANIC_FLAGS_MAGICKA end,
    COMBAT_MECHANIC_FLAGS_STAMINA=function() return COMBAT_MECHANIC_FLAGS_STAMINA end,
    COMBAT_MECHANIC_FLAGS_ULTIMATE=function() return COMBAT_MECHANIC_FLAGS_ULTIMATE end,
    CRAFTING_TYPE_ALCHEMY=function() return CRAFTING_TYPE_ALCHEMY end,
    CRAFTING_TYPE_BLACKSMITHING=function() return CRAFTING_TYPE_BLACKSMITHING end,
    CRAFTING_TYPE_CLOTHIER=function() return CRAFTING_TYPE_CLOTHIER end,
    CRAFTING_TYPE_ENCHANTING=function() return CRAFTING_TYPE_ENCHANTING end,
    CRAFTING_TYPE_JEWELRYCRAFTING=function() return CRAFTING_TYPE_JEWELRYCRAFTING end,
    CRAFTING_TYPE_PROVISIONING=function() return CRAFTING_TYPE_PROVISIONING end,
    CRAFTING_TYPE_WOODWORKING=function() return CRAFTING_TYPE_WOODWORKING end,
    CURT_ALLIANCE_POINTS=function() return CURT_ALLIANCE_POINTS end,
    CURT_ARCHIVAL_FORTUNES=function() return CURT_ARCHIVAL_FORTUNES end,
    CURT_TRANSMUTE_CRYSTALS=function() return CURT_TRANSMUTE_CRYSTALS end,
    CURT_CROWNS=function() return CURT_CROWNS end,
    CURT_CROWN_GEMS=function() return CURT_CROWN_GEMS end,
    CURT_SEALS=function() return CURT_SEALS end,
    CURT_EVENT_TICKETS=function() return CURT_EVENT_TICKETS end,
    CURT_IMPERIAL_FRAGMENTS=function() return CURT_IMPERIAL_FRAGMENTS end,
    CURT_MONEY=function() return CURT_MONEY end,
    CURT_NONE=function() return CURT_NONE end,
    CURT_STYLE_STONES=function() return CURT_STYLE_STONES end,
    CURT_TELVAR_STONES=function() return CURT_TELVAR_STONES end,
    CURT_UNDAUNTED_KEYS=function() return CURT_UNDAUNTED_KEYS end,
    CURT_WRIT_VOUCHERS=function() return CURT_WRIT_VOUCHERS end,
    HOTBAR_CATEGORY_BACKUP=function() return HOTBAR_CATEGORY_BACKUP end,
    HOTBAR_CATEGORY_CHAMPION=function() return HOTBAR_CATEGORY_CHAMPION end,
    HOTBAR_CATEGORY_PRIMARY=function() return HOTBAR_CATEGORY_PRIMARY end,
    HOTBAR_CATEGORY_QUICKSLOT=function() return HOTBAR_CATEGORY_QUICKSLOT end,
    SCRIBING_SLOT_PRIMARY=function() return SCRIBING_SLOT_PRIMARY end,
    SCRIBING_SLOT_SECONDARY=function() return SCRIBING_SLOT_SECONDARY end,
    SCRIBING_SLOT_TERTIARY=function() return SCRIBING_SLOT_TERTIARY end,
    SKILL_TYPE_ARMOR=function() return SKILL_TYPE_ARMOR end,
    SKILL_TYPE_AVA=function() return SKILL_TYPE_AVA end,
    SKILL_TYPE_CHAMPION=function() return SKILL_TYPE_CHAMPION end,
    SKILL_TYPE_CLASS=function() return SKILL_TYPE_CLASS end,
    SKILL_TYPE_GUILD=function() return SKILL_TYPE_GUILD end,
    SKILL_TYPE_RACIAL=function() return SKILL_TYPE_RACIAL end,
    SKILL_TYPE_TRADESKILL=function() return SKILL_TYPE_TRADESKILL end,
    SKILL_TYPE_WEAPON=function() return SKILL_TYPE_WEAPON end,
    SKILL_TYPE_WORLD=function() return SKILL_TYPE_WORLD end,
    STAT_CRITICAL_STRIKE=function() return STAT_CRITICAL_STRIKE end,
    STAT_HEALING_DONE=function() return STAT_HEALING_DONE end,
    STAT_HEALING_TAKEN=function() return STAT_HEALING_TAKEN end,
    STAT_HEALTH_MAX=function() return STAT_HEALTH_MAX end,
    STAT_HEALTH_REGEN_COMBAT=function() return STAT_HEALTH_REGEN_COMBAT end,
    STAT_HEALTH_REGEN_IDLE=function() return STAT_HEALTH_REGEN_IDLE end,
    STAT_MAGICKA_MAX=function() return STAT_MAGICKA_MAX end,
    STAT_MAGICKA_REGEN_COMBAT=function() return STAT_MAGICKA_REGEN_COMBAT end,
    STAT_MAGICKA_REGEN_IDLE=function() return STAT_MAGICKA_REGEN_IDLE end,
    STAT_OFFENSIVE_PENETRATION=function() return STAT_OFFENSIVE_PENETRATION end,
    STAT_PHYSICAL_PENETRATION=function() return STAT_PHYSICAL_PENETRATION end,
    STAT_PHYSICAL_RESIST=function() return STAT_PHYSICAL_RESIST end,
    STAT_POWER=function() return STAT_POWER end,
    STAT_SPELL_CRITICAL=function() return STAT_SPELL_CRITICAL end,
    STAT_SPELL_PENETRATION=function() return STAT_SPELL_PENETRATION end,
    STAT_SPELL_POWER=function() return STAT_SPELL_POWER end,
    STAT_SPELL_RESIST=function() return STAT_SPELL_RESIST end,
    STAT_STAMINA_MAX=function() return STAT_STAMINA_MAX end,
    STAT_STAMINA_REGEN_COMBAT=function() return STAT_STAMINA_REGEN_COMBAT end,
    STAT_STAMINA_REGEN_IDLE=function() return STAT_STAMINA_REGEN_IDLE end,
    STAT_WEAPON_AND_SPELL_DAMAGE=function() return STAT_WEAPON_AND_SPELL_DAMAGE end,
}
local function constant(name) local f=constants[name]; if f then return f() end end
local fatalReason, runToken, slices, apiCalls, startedAt = nil,0,0,0,0
local MAX_CALLS, CALLS_PER_SLICE, MAX_SECONDS, MAX_SLICES = 250000, 75, 300, 12000
local function abort(reason) fatalReason=tostring(reason); error(fatalReason,0) end
local function securityError(e)
    local t=tostring(e):lower()
    return t:find("security stop:",1,true) or t:find("private",1,true) or t:find("protected",1,true) or t:find("insecure",1,true) or t:find("untrusted",1,true) or t:find("forbidden",1,true) or t:find("access denied",1,true)
end
local function budget()
    apiCalls=apiCalls+1
    if apiCalls>MAX_CALLS then abort("API call budget reached") end
    if sliced and apiCalls%CALLS_PER_SLICE==0 then coroutine.yield() end
end
local resolvedReaders, resolvedLCK, resolvedExternal = {}, {}, {}
local function call(name,...)
    budget()
    local resolver=readers[name]
    if not resolver then note(name,"not in read-only allowlist; not called"); return nil end
    local public,why=publicOnly(name)
    if not public then note(name,why); abort("Security stop: "..why) end
    local f=resolvedReaders[name]
    if not f then
        local lookup
        lookup,f=pcall(resolver)
        if not lookup then note(name,f); abort("API access blocked: "..name..": "..tostring(f)) end
        if type(f)~="function" then note(name,"unavailable"); return nil end
        resolvedReaders[name]=f
    end
    local ok,a,b,c,e,f1,g,h,i,j,k,l,m,n,o,p=pcall(f,...)
    if not ok then note(name,a); if securityError(a) then abort("Security stop: "..name..": "..tostring(a)) end; return nil end
    return a,b,c,e,f1,g,h,i,j,k,l,m,n,o,p
end
-- Optional, fixed read-only catalog methods of the already installed library.
local libraryReaders={GetMotifStyles=true,GetMotifChapterNames=true,GetMotifItemsFromStyle=true,GetMotifKnowledgeForCharacter=true,GetItemName=true,GetItemForCraftedAbility=true,GetItemForCraftedAbilityScript=true,GetSmithingResearchFromItemLink=true}
local function libraryCall(name,...)
    budget()
    if not libraryReaders[name] then note("LCK."..name,"blocked by allowlist"); return nil end
    local f=resolvedLCK[name]
    if not f then
        local ok
        ok,f=pcall(function() local l=LibCharacterKnowledge; return type(l)=="table" and l[name] end)
        if not ok then abort("Library access blocked: "..tostring(f)) end
        if type(f)~="function" then note("LCK."..name,"unavailable"); return nil end
        resolvedLCK[name]=f
    end
    local good,a,b,c=pcall(f,...)
    if not good then note("LCK."..name,a); if securityError(a) then abort("Security stop: LCK."..name..": "..tostring(a)) end; return nil end
    return a,b,c
end
-- Explicit external library entry points only; no library scan or write methods.
local externalReaders={
    ["ZoneGuide.Progress"]=function() local m=ZONE_STORIES_MANAGER; if type(m)=="table" and type(m.GetActivityCompletionProgressValues)=="function" then return function(id,kind) return {m.GetActivityCompletionProgressValues(id,kind)} end end end,
    ["LMD.MapIdsByTexture"]=function() local l=LibMapData; if type(l)=="table" and type(l.GetMapIdByTileTexture)=="function" then return function(key) return l:GetMapIdByTileTexture(key) end end end,
    ["LQD.AllZones"]=function() return LibQuestData_GetAllZones end,
    ["LQD.ZoneQuests"]=function() return LibQuestData_GetZoneQuests end,
    ["GPS.Local"]=function()
        local gps=LibGPS3
        if type(gps)~="table" or type(gps.GlobalToLocal)~="function" or type(gps.IsMeasuring)~="function" or type(gps.IsReady)~="function" then return nil end
        return function(gx,gy,id,key)
            local function context()
                local l=LibMapData; local Q=AuditQuests
                return type(l)=="table" and l.mapId==id and not l.isWorld and type(key)=="string" and Q.TextureKey(l.mapTexture)==Q.TextureKey(key) and publicCall("GetCurrentMapId",function() return GetCurrentMapId end)==id
            end
            if not context() or not gps:IsReady() or gps:IsMeasuring() then return nil end
            local x,y=gps:GlobalToLocal(gx,gy)
            if not context() or gps:IsMeasuring() then return nil end
            return {x,y}
        end
    end,
    ["LQD.Name"]=function() local l=LibQuestData; if type(l)=="table" and type(l.get_quest_name)=="function" then return function(id,lang) return l:get_quest_name(id,lang) end end end,
    ["LQD.Giver"]=function() local l=LibQuestData; if type(l)=="table" and type(l.get_quest_giver)=="function" then return function(id,lang) return l:get_quest_giver(id,lang) end end end,
    ["LibSets.Zones"]=function() return LibSets and LibSets.GetZoneIds end,
    ["LibSets.DLCId"]=function() return LibSets and LibSets.GetDLCId end,
    ["LibSets.DLCName"]=function() return LibSets and LibSets.GetDLCName end,
    ["LibSets.Drops"]=function() return LibSets and LibSets.GetDropLocationNamesBySetId end,
    ["TTC.Price"]=function() local l=TamrielTradeCentrePrice; if type(l)=="table" and type(l.GetPriceInfo)=="function" then return function(link) return l:GetPriceInfo(link) end end end,
    ["LCK.Link"]=function() return LibCharacterKnowledge and LibCharacterKnowledge.GetItemLinkFromItemId end,
    ["LCK.RecipeId"]=function() return LibCharacterKnowledge and LibCharacterKnowledge.GetSourceItemIdFromResultItem end,
}
local function externalResolve(name)
    if resolvedExternal[name] then return resolvedExternal[name] end
    local resolver=externalReaders[name]; if not resolver then return nil end
    local ok,f=pcall(resolver)
    if not ok then if securityError(f) then abort("Security stop: "..name..": "..tostring(f)) end; note(name,f); return nil end
    if type(f)=="function" then resolvedExternal[name]=f; return f end
end
local function externalHas(name) return externalResolve(name)~=nil end
local externalDisabled={}
local function externalCall(name,...)
    budget(); if externalDisabled[name] then return nil end
    local f=externalResolve(name); if not f then return nil end
    local ok,a=pcall(f,...)
    if not ok then note(name,a); if securityError(a) then abort("Security stop: "..name..": "..tostring(a)) end; externalDisabled[name]=true; return nil end
    return a
end
local function raw(name, ...)
    local a={call(name,...)}; local out={}
    for k,v in pairs(a) do out[k]=scalar(v) end
    return out
end
local function count(name,...)
    local n=call(name,...); if type(n)=="number" and n>=0 and n<=50000 then return math.floor(n) end; note(name,"count unavailable or out of bounds")
    return 0
end
local function tick()
    calls=calls+1
    if calls>300000 then abort("Iteration budget reached") end
    if sliced and calls%100==0 then coroutine.yield() end
end
-- Never enumerate _G: ESO protects private global entries.
local enumNames={
    ["ATTRIBUTE_"]={"ATTRIBUTE_HEALTH","ATTRIBUTE_MAGICKA","ATTRIBUTE_STAMINA"},
    ["STAT_"]={"STAT_HEALTH_MAX","STAT_MAGICKA_MAX","STAT_STAMINA_MAX","STAT_HEALTH_REGEN_COMBAT","STAT_MAGICKA_REGEN_COMBAT","STAT_STAMINA_REGEN_COMBAT","STAT_HEALTH_REGEN_IDLE","STAT_MAGICKA_REGEN_IDLE","STAT_STAMINA_REGEN_IDLE","STAT_POWER","STAT_SPELL_POWER","STAT_WEAPON_AND_SPELL_DAMAGE","STAT_CRITICAL_STRIKE","STAT_SPELL_CRITICAL","STAT_PHYSICAL_PENETRATION","STAT_SPELL_PENETRATION","STAT_OFFENSIVE_PENETRATION","STAT_PHYSICAL_RESIST","STAT_SPELL_RESIST","STAT_HEALING_DONE","STAT_HEALING_TAKEN"},
    ["CURT_"]={"CURT_MONEY","CURT_ALLIANCE_POINTS","CURT_ARCHIVAL_FORTUNES","CURT_TRANSMUTE_CRYSTALS","CURT_CROWNS","CURT_CROWN_GEMS","CURT_SEALS","CURT_EVENT_TICKETS","CURT_IMPERIAL_FRAGMENTS","CURT_STYLE_STONES","CURT_TELVAR_STONES","CURT_UNDAUNTED_KEYS","CURT_WRIT_VOUCHERS"},
    ["SKILL_TYPE_"]={"SKILL_TYPE_ARMOR","SKILL_TYPE_AVA","SKILL_TYPE_CHAMPION","SKILL_TYPE_CLASS","SKILL_TYPE_GUILD","SKILL_TYPE_RACIAL","SKILL_TYPE_TRADESKILL","SKILL_TYPE_WEAPON","SKILL_TYPE_WORLD"},
    ["SCRIBING_SLOT_"]={"SCRIBING_SLOT_PRIMARY","SCRIBING_SLOT_SECONDARY","SCRIBING_SLOT_TERTIARY"},
}
local function enum(prefix)
    local t={}

    for _,k in ipairs(enumNames[prefix] or {}) do
        local ok,v=pcall(constant,k)
        if ok and type(v)=="number" then t[k]=v elseif not ok then abort("Constant access blocked: "..k..": "..tostring(v)) end
    end
    return t
end
local copyNodes=0
local function copy(v,depth,seen)
    copyNodes=copyNodes+1; if copyNodes>300000 then abort("Cache copy node budget reached") end
    if type(v)~="table" then return scalar(v) end
    if depth>8 or seen[v] then return nil end
    seen[v]=true; local out={}
    local n=0; for k,x in pairs(v) do n=n+1; if n>1000 then break end; if type(k)=="number" or type(k)=="string" then out[k]=copy(x,depth+1,seen) end end
    seen[v]=nil; return out
end
local function item(b,s,kind)
    local link=call("GetItemLink",b,s,LINK_STYLE_DEFAULT)
    if type(link)~="string" or link=="" then return nil end
    local _,stack,vendor,_,slotLocked,equipType,functionalStyle,functionalQuality,displayQuality=call("GetItemInfo",b,s)
    local itemType,specializedType=call("GetItemLinkItemType",link)
    local x={slot=s,bag=b,link=link,name=call("GetItemLinkName",link),id=call("GetItemLinkItemId",link),stack=stack,
        itemType=itemType,specializedType=specializedType,
        quality=displayQuality or call("GetItemLinkDisplayQuality",link),functionalQuality=functionalQuality or call("GetItemLinkFunctionalQuality",link),
        bound=call("IsItemBound",b,s),
        stolen=call("IsItemStolen",b,s),bindType=call("GetItemLinkBindType",link),
        vendorValue=call("GetItemLinkValue",link,true),level=call("GetItemLinkRequiredLevel",link),cp=call("GetItemLinkRequiredChampionPoints",link),
        trait=call("GetItemLinkTraitType",link),equipType=call("GetItemLinkEquipType",link),armorType=call("GetItemLinkArmorType",link),weaponType=call("GetItemLinkWeaponType",link)}
    if kind=="BAG_WORN" or kind=="BAG_BACKPACK" or kind=="BAG_BANK" or kind=="BAG_SUBSCRIBER_BANK" then x.locked=call("IsItemPlayerLocked",b,s); x.junk=call("IsItemJunk",b,s) end
    if kind=="BAG_BACKPACK" or kind=="BAG_BANK" or kind=="BAG_SUBSCRIBER_BANK" then
        x.canTrade=call("IsItemSellableOnTradingHouse",b,s); x.canDeconstruct=call("CanItemBeDeconstructed",b,s,nil)
    end
    x.notDeconstructable=call("IsItemLinkForcedNotDeconstructable",link); x.reconstructed=call("IsItemLinkReconstructed",link)
    if kind=="BAG_BACKPACK" or kind=="BAG_BANK" then x.canResearch=call("CanItemLinkBeTraitResearched",link) end
    if L.Kind(x.name,x.itemType,ITEMTYPE_RECIPE,ITEMTYPE_RACIAL_STYLE_MOTIF)=="book_or_motif" then x.bookKnown=call("IsItemLinkBookKnown",link) end
    if x.itemType==ITEMTYPE_RECIPE then x.recipeKnown=call("IsItemLinkRecipeKnown",link) end
    local hasSet,setName,bonuses,equipped,maxEquipped,setId=call("GetItemLinkSetInfo",link,kind=="BAG_WORN")
    if hasSet then x.set={name=setName,id=setId,bonuses=bonuses,equipped=equipped,maxEquipped=maxEquipped} end
    if call("IsItemLinkSetCollectionPiece",link) then x.collectionPiece=true; if x.set and x.set.id then local slot=call("GetItemLinkItemSetCollectionSlot",link); if slot~=nil then x.collectionUnlocked=call("IsItemSetCollectionSlotUnlocked",x.set.id,slot) end end end
    if kind=="BAG_WORN" or x.set or x.equipType and x.equipType~=EQUIP_TYPE_INVALID then
        if x.id and x.trait and x.trait~=ITEM_TRAIT_TYPE_NONE then x.traitKnown=call("IsTraitKnownForItem",x.id,x.trait) end
        x.enchant=raw("GetItemLinkEnchantInfo",link); x.traitInfo=raw("GetItemLinkTraitInfo",link); x.condition=call("GetItemLinkCondition",link); x.charges=call("GetItemLinkNumEnchantCharges",link)
    end
    return x
end
local function bag(kind,b)
    local result={id=b,kind=kind,items={},time=GetTimeStamp()}
    if b==nil then result.status="unavailable"; return result end
    if kind=="BAG_VIRTUAL" or kind=="BAG_GUILDBANK" then
        local iterator=kind=="BAG_VIRTUAL" and "GetNextVirtualBagSlotId" or "GetNextGuildBankSlotId"
        
        local s=call(iterator,nil); local seen={}
        while type(s)=="number" and not seen[s] do
            seen[s]=true; local x=item(b,s,kind); if x then result.items[#result.items+1]=x end
            s=call(iterator,s); tick()
        end
        if s~=nil then result.status="iterator stopped" else result.status="scanned" end
    else
        local size=call("GetBagSize",b); result.capacity=size
        if type(size)~="number" or size<=0 then result.status="unavailable or empty capacity"; return result end
        for s=0,size-1 do local x=item(b,s,kind); if x then result.items[#result.items+1]=x end; tick() end
        result.status="scanned"
    end
    result.occupied=#result.items; return result
end
local function profile()
    local x={name=call("GetUnitName","player"),class=call("GetUnitClass","player"),race=call("GetUnitRace","player"),level=call("GetUnitLevel","player"),
        champion=call("GetPlayerChampionPointsEarned"),alliance=call("GetUnitAlliance","player"),title=call("GetUnitTitle","player"),zone=call("GetUnitZone","player"),
        availableSkillPoints=call("GetAvailableSkillPoints"),skyshards=call("GetNumSkyShards"),attributePoints=call("GetAttributeUnspentPoints"),
        riding=raw("GetRidingStats"),played=call("GetSecondsPlayed"),gold=call("GetCurrencyAmount",CURT_MONEY,CURRENCY_LOCATION_CHARACTER),bankGold=call("GetCurrencyAmount",CURT_MONEY,CURRENCY_LOCATION_BANK),
        activeBar=call("GetActiveHotbarCategory"),weaponPair=raw("GetActiveWeaponPairInfo")}
    x.attributes={}; for k,v in pairs(enum("ATTRIBUTE_")) do if k~="ATTRIBUTE_NONE" then x.attributes[k]=call("GetAttributeSpentPoints",v) end end
    x.stats={}; local bonus=STAT_BONUS_OPTION_APPLY_BONUS
    if bonus~=nil then for k,v in pairs(enum("STAT_")) do if not k:find("BONUS_OPTION") and not k:find("DISPLAY") and not k:find("TYPE") then x.stats[k]=call("GetPlayerStat",v,bonus) end end end
    x.advancedStats={}; for i=1,count("GetNumAdvancedStatCategories") do
        local id=call("GetAdvancedStatsCategoryId",i); if id then local name,n=call("GetAdvancedStatCategoryInfo",id); local c={name=name,stats={}}
            for j=1,(n or 0) do local st,label=call("GetAdvancedStatInfo",id,j); if st then c.stats[#c.stats+1]={id=st,name=label,value=raw("GetAdvancedStatValue",st)} end end
            x.advancedStats[#x.advancedStats+1]=c
        end
    end
    x.powers={}; for _,k in ipairs({"COMBAT_MECHANIC_FLAGS_HEALTH","COMBAT_MECHANIC_FLAGS_MAGICKA","COMBAT_MECHANIC_FLAGS_STAMINA","COMBAT_MECHANIC_FLAGS_ULTIMATE"}) do if constant(k) then x.powers[k]=raw("GetUnitPower","player",constant(k)) end end
    x.buffs={}; for i=1,count("GetNumBuffs","player") do x.buffs[i]=raw("GetUnitBuffInfo","player",i) end
    x.currencies={}; for k,v in pairs(enum("CURT_")) do if k~="CURT_NONE" then local loc=call("GetCurrencyPlayerStoredLocation",v); if loc~=nil then x.currencies[k]={name=call("GetCurrencyName",v,false,false),location=loc,amount=call("GetCurrencyAmount",v,loc)} end end end
    return x
end
local function skills()
    local out={}
    for k,v in pairs(enum("SKILL_TYPE_")) do if not k:find("MIN") and not k:find("MAX") and not k:find("NONE") then
        local t=v; if t~=nil then local group={}; out[k]=group
            for i=1,count("GetNumSkillLines",t) do
                local id=call("GetSkillLineId",t,i); local rank,advised,active,discovered,account,training=call("GetSkillLineDynamicInfo",t,i)
                local line={id=id,index=i,rank=rank,active=active,discovered=discovered,accountSkill=account,training=training,xp=raw("GetSkillLineXPInfo",t,i),abilities={}}
                if id then line.name=call("GetSkillLineNameById",id) end
                for j=1,count("GetNumSkillAbilities",t,i) do
                    local name,icon,earnedRank,passive,ultimate,purchased,progressionIndex,arank=call("GetSkillAbilityInfo",t,i,j)
                    local abilityId=call("GetSkillAbilityId",t,i,j,false)
                    line.abilities[j]={name=name,id=abilityId,earnedRank=earnedRank,passive=passive,ultimate=ultimate,purchased=purchased,progressionIndex=progressionIndex,rank=arank,upgrade=raw("GetSkillAbilityUpgradeInfo",t,i,j)}; tick()
                end
                group[i]=line
            end
        end
    end
    end
    return out
end
local function bars()
    local out={}
    for _,k in ipairs({"HOTBAR_CATEGORY_PRIMARY","HOTBAR_CATEGORY_BACKUP","HOTBAR_CATEGORY_CHAMPION"}) do
        local cat=constant(k); if cat~=nil then local t={}; out[k]=t
            local lo,hi=3,8; if k=="HOTBAR_CATEGORY_CHAMPION" then lo,hi=1,12 elseif k=="HOTBAR_CATEGORY_QUICKSLOT" then lo,hi=1,8 end
            for slot=lo,hi do local id=call("GetSlotBoundId",slot,cat); local typ=call("GetSlotType",slot,cat); local r={id=id,type=typ,name=call("GetSlotName",slot,cat)}
                if typ==ACTION_TYPE_ABILITY and id and id>0 then r.abilityName=r.name elseif typ==ACTION_TYPE_CHAMPION_SKILL and id and id>0 then r.championName=call("GetChampionSkillName",id) end
                t[slot]=r
            end
        end
    end
    return out
end
local function champion()
    local out={}
    for i=1,count("GetNumChampionDisciplines") do
        local id=call("GetChampionDisciplineId",i); if id then local x={id=id,name=call("GetChampionDisciplineName",id),spent=call("GetNumSpentChampionPoints",id),unspent=call("GetNumUnspentChampionPoints",id),skills={}}
            for j=1,count("GetNumChampionDisciplineSkills",i) do local sid=call("GetChampionSkillId",i,j); if sid then x.skills[#x.skills+1]={id=sid,name=call("GetChampionSkillName",sid),points=call("GetNumPointsSpentOnChampionSkill",sid),max=call("GetChampionSkillMaxPoints",sid),type=call("GetChampionSkillType",sid)} end; tick() end
            out[#out+1]=x
        end
    end
    return out
end
local function crafting()
    local out={}
    for _,k in ipairs({"CRAFTING_TYPE_BLACKSMITHING","CRAFTING_TYPE_CLOTHIER","CRAFTING_TYPE_WOODWORKING","CRAFTING_TYPE_JEWELRYCRAFTING","CRAFTING_TYPE_ALCHEMY","CRAFTING_TYPE_ENCHANTING","CRAFTING_TYPE_PROVISIONING"}) do
        local t=constant(k); if t~=nil then local x={id=t,research={},known=0,total=0,unknown=0,unavailable=0}; out[k]=x
            if k=="CRAFTING_TYPE_BLACKSMITHING" or k=="CRAFTING_TYPE_CLOTHIER" or k=="CRAFTING_TYPE_WOODWORKING" or k=="CRAFTING_TYPE_JEWELRYCRAFTING" then
                x.maxSimultaneous=call("GetMaxSimultaneousSmithingResearch",t)
                for i=1,count("GetNumSmithingResearchLines",t) do local name,icon,n=call("GetSmithingResearchLineInfo",t,i); local line={name=name,traits={}}; x.research[i]=line
                    for j=1,(n or 0) do local typ,description,known=call("GetSmithingResearchLineTraitInfo",t,i,j); local duration,remaining=call("GetSmithingResearchLineTraitTimes",t,i,j); local r={type=typ,description=description,known=known,duration=duration,remaining=remaining}
                        if typ and SI_ITEMTRAITTYPE then r.name=call("GetString",SI_ITEMTRAITTYPE,typ) end
                        line.traits[j]=r; x.total=x.total+1; if known==true then x.known=x.known+1 elseif known==false then x.unknown=x.unknown+1 else x.unavailable=x.unavailable+1 end; tick()
                    end
                end
            end
        end
    end
    return out
end
local function recipes()
    local out={known=0,unknown=0,unavailable=0,lists={}}
    for i=1,count("GetNumRecipeLists") do local name,n=call("GetRecipeListInfo",i); local list={name=name,recipes={}}; out.lists[i]=list
        for j=1,(n or 0) do local known,nm,ingredients,level,quality,special,station,resultId=call("GetRecipeInfo",i,j)
            list.recipes[j]={known=known,name=nm,ingredients=ingredients,level=level,quality=quality,station=station,resultId=resultId}; if known==true then out.known=out.known+1 elseif known==false then out.unknown=out.unknown+1 else out.unavailable=out.unavailable+1 end; tick()
        end
    end
    return out
end
local function sticker()
    local out={sets={},pieces=0,unlocked=0,missing=0,unknown=0,status="scanning"}
    
    local id=call("GetNextItemSetCollectionId",nil); local seen={}
    while type(id)=="number" and id>0 and not seen[id] do
        seen[id]=true; local cat=call("GetItemSetCollectionCategoryId",id); local s={id=id,name=call("GetItemSetName",id),categoryId=cat,pieces={},unlocked=0,missing=0,unknown=0}
        if cat then s.category=call("GetItemSetCollectionCategoryName",cat) end
        s.acquisition=AuditGuide.SetSource(s)
        local transmute=CURT_TRANSMUTE_CRYSTALS or CURT_CHAOTIC_CREATIA; if transmute then s.reconstructionCost=call("GetItemReconstructionCurrencyOptionCost",id,transmute) end
        for i=1,count("GetNumItemSetCollectionPieces",id) do
            local piece,slot=call("GetItemSetCollectionPieceInfo",id,i); local p={id=piece,slot=scalar(slot)}
            if piece then
                if slot~=nil then p.unlocked=call("IsItemSetCollectionSlotUnlocked",id,slot) end
                if p.unlocked==nil then p.unlocked=call("IsItemSetCollectionPieceUnlocked",piece) end
                p.link=call("GetItemSetCollectionPieceItemLink",piece,LINK_STYLE_DEFAULT,ITEM_TRAIT_TYPE_NONE)
                if p.link and p.link~="" then p.name=call("GetItemLinkName",p.link); p.weaponType=call("GetItemLinkWeaponType",p.link); p.armorType=call("GetItemLinkArmorType",p.link); p.equipType=call("GetItemLinkEquipType",p.link) end
            end
            s.pieces[i]=p; out.pieces=out.pieces+1
            if p.unlocked==true then s.unlocked=s.unlocked+1; out.unlocked=out.unlocked+1 elseif p.unlocked==false then s.missing=s.missing+1; out.missing=out.missing+1 else s.unknown=s.unknown+1; out.unknown=out.unknown+1 end; tick()
        end
        s.acquisition=AuditGuide.SetSource(s); for _,p in ipairs(s.pieces) do p.acquisitionHint=AuditGuide.PieceHint(s,p) end
        out.sets[#out.sets+1]=s; id=call("GetNextItemSetCollectionId",id); tick()
    end
    if #out.sets==0 or out.pieces==0 then out.status="No collection data returned; inspect diagnostics"; log("coverage",out.status)
    elseif id~=nil and id~=0 then out.status="iterator stopped"; log("coverage",out.status)
    else out.status="scan ended; see apiErrors" end; return out
end
local function collectibles()
    local out={categories={},unlocked=0,locked=0,unknown=0}
    local seen={}
    local function scan(c,sub,n,target)
        for i=1,n do local id=call("GetCollectibleId",c,sub,i); if id and id>0 and not seen[id] then seen[id]=true
            local name,desc,icon,lockedIcon,unlocked,purchasable,active,typ,hint=call("GetCollectibleInfo",id)
            target[#target+1]={id=id,name=name,unlocked=unlocked,active=active,type=typ,hint=hint}; if unlocked==true then out.unlocked=out.unlocked+1 elseif unlocked==false then out.locked=out.locked+1 else out.unknown=out.unknown+1 end
        end; tick() end
    end
    for c=1,count("GetNumCollectibleCategories") do local name,subs,n,unlocked,total=call("GetCollectibleCategoryInfo",c); local x={name=name,reportedUnlocked=unlocked,reportedTotal=total,items={},subcategories={}}; out.categories[c]=x
        scan(c,nil,n or 0,x.items)
        for s=1,(subs or 0) do local nm,nn,u,tt=call("GetCollectibleSubCategoryInfo",c,s); local y={name=nm,reportedUnlocked=u,reportedTotal=tt,items={}}; x.subcategories[s]=y; scan(c,s,nn or 0,y.items) end
    end
    out.combinations=AuditProgress.Combinations(out,call,tick,COLLECTIBLE_CATEGORY_TYPE_COMBINATION_FRAGMENT)
    return out
end
local function achievements()
    local out={earned=call("GetEarnedAchievementPoints"),total=call("GetTotalAchievementPoints"),categories={}}
    local function scan(c,s,n,t)
        for j=1,n do local id=call("GetAchievementId",c,s,j); if id and id>0 then local name,_,_,_,complete=call("GetAchievementInfo",id); t[#t+1]={id=id,name=name,complete=complete,timestamp=call("GetAchievementTimestamp",id)} end; tick() end
    end
    for c=1,count("GetNumAchievementCategories") do local name,subs,n,earned,total=call("GetAchievementCategoryInfo",c); local x={name=name,earned=earned,total=total,items={},subcategories={}}; out.categories[c]=x; scan(c,nil,n or 0,x.items)
        for s=1,(subs or 0) do local nm,nn,e,t=call("GetAchievementSubCategoryInfo",c,s); local y={name=nm,earned=e,total=t,items={}}; x.subcategories[s]=y; scan(c,s,nn or 0,y.items) end
    end
    return out
end
local function quests()
    local out={}; for i=1,(MAX_JOURNAL_QUESTS or 50) do
        local valid=call("IsValidQuestIndex",i)
        if type(valid)~="boolean" then error("Quest journal validity unavailable",0) end
        if valid then local name,background,step,stepType,override,completed,tracked,level,pushed,typ=call("GetJournalQuestInfo",i);local id=call("GetJournalQuestId",i)
            if type(name)~="string" or name=="" or type(id)~="number" or id<=0 or id%1~=0 or type(completed)~="boolean" then error("Quest journal row unavailable",0) end
            out[#out+1]={index=i,name=name,step=step,completed=completed,tracked=tracked,level=level,type=typ,id=id}
        end
    end; return out
end
local function roster()
    local out={}; for i=1,count("GetNumCharacters") do local name,gender,level,class,race,alliance,id,location=call("GetCharacterInfo",i); out[i]={name=name,level=level,class=class,race=race,alliance=alliance,id=scalar(id),location=location} end; return out
end
local function iifa()
    copyNodes=0
    local a=type(IIFA_DATABASE)=="table" and IIFA_DATABASE[GetDisplayName()]
    local servers=a and a.servers; local r={status="unavailable"}
    local worldName=GetWorldName();local key=worldName=="EU Megaserver" and "EU" or worldName=="NA Megaserver" and "NA" or nil
    if not key then return r end
    local v=type(servers)=="table" and servers[key]
    if type(v)~="table" or type(v.DBv3)~="table" then return r end
    local target={DBv3={},CharIdToName=copy(v.CharIdToName,0,{}),guildBankInfo=copy(v.guildBankInfo,0,{}),houseChestSpace=copy(v.houseChestSpace,0,{})}
    r[key]=target; r.status="cached IIfA data; not a live scan"; local n=0
    for k,e in pairs(v.DBv3) do
        n=n+1; if n>10000 then r.status="cache limited to 10000 records"; break end
        if type(e)=="table" and (type(k)=="string" or type(k)=="number") then
            target.DBv3[k]={itemName=scalar(e.itemName),itemLink=scalar(e.itemLink),locations=copy(e.locations,0,{})}
        end
        tick()
    end
    return r
end
local function lore()
    local out={categories={}}
    for c=1,count("GetNumLoreCategories") do local name,n,id=call("GetLoreCategoryInfo",c); local x={id=id,name=name,collections={}}; out.categories[c]=x
        for j=1,(n or 0) do local nm,desc,known,total,hidden,icon,cid=call("GetLoreCollectionInfo",c,j); local y={id=cid,name=nm,known=known,total=total,hidden=hidden,books={}}; x.collections[j]=y
            for k=1,(total or 0) do local title,texture,isKnown,bid=call("GetLoreBookInfo",c,j,k); y.books[k]={id=bid,title=title,known=isKnown}; tick() end
        end
    end
    return out
end
local function scribingRead(name,id)
    if type(LibCharacterKnowledge)~="table" or type(LibCharacterKnowledge[name])~="function" then return nil end
    return libraryCall(name,id)
end
local function scribing()
    local out={enabled=call("IsScribingEnabled"),abilities={}}
    for i=1,count("GetNumCraftedAbilities") do local id=call("GetCraftedAbilityIdAtIndex",i); if id then
        local x={id=id,name=call("GetCraftedAbilityDisplayName",id),unlocked=call("IsCraftedAbilityUnlocked",id),scribed=call("IsCraftedAbilityScribed",id),activeScripts=raw("GetCraftedAbilityActiveScriptIds",id),scripts={}}
        for k,v in pairs(enum("SCRIBING_SLOT_")) do if not k:find("NONE") and not k:find("MAX") and not k:find("MIN") then local t={}; x.scripts[k]=t
            for j=1,count("GetNumScriptsInSlotForCraftedAbility",id,v) do local sid=call("GetScriptIdAtSlotIndexForCraftedAbility",id,v,j); if sid then t[#t+1]={id=sid,name=call("GetCraftedAbilityScriptDisplayName",sid),unlocked=call("IsCraftedAbilityScriptUnlocked",sid)} end; tick() end
        end end
        out.abilities[#out.abilities+1]=x
    end end
    return L.Scribing(out,call,scribingRead,tick,raw,true)
end
local function cachedLearnables()
    copyNodes=0
    report.cachedLearnables={}; for server,data in pairs(report.iifa) do if type(data)=="table" and data.DBv3 then
        for key,entry in pairs(data.DBv3) do
            local link=entry.itemLink or (type(key)=="string" and key:find("|H",1,true)==1 and key)
            if type(link)=="string" then
                local typ=call("GetItemLinkItemType",link)
                local kind=L.Kind(entry.itemName,typ,ITEMTYPE_RECIPE,ITEMTYPE_RACIAL_STYLE_MOTIF)
                if kind then
                    local row={link=link,name=entry.itemName,locations=copy(entry.locations,0,{})}
                    row.kind=kind; if kind=="recipe" then row.known=call("IsItemLinkRecipeKnown",link) else row.known=call("IsItemLinkBookKnown",link) end
                    report.cachedLearnables[#report.cachedLearnables+1]=row
                end
            end; tick()
        end
    end end
end
local autoMapAttempts={}
local function questNavigator(mode)
    local j=quests()
    for _,q in ipairs(j) do
        local rt=call("GetJournalQuestRepeatType",q.index)
        q.repeatType=rt~=nil and (rt==QUEST_REPEAT_DAILY and "Daily" or rt==QUEST_REPEAT_REPEATABLE and "Repeatable" or rt==QUEST_REPEAT_WEEKLY and "Weekly" or rt==QUEST_REPEAT_MONTHLY and "Monthly" or rt==QUEST_REPEAT_NOT_REPEATABLE and "Not repeatable" or nil) or nil
        local qt=q.type
        if qt~=nil then q.questType=qt==QUEST_TYPE_MAIN_STORY and "Main story" or qt==QUEST_TYPE_DUNGEON and "Dungeon" or qt==QUEST_TYPE_GUILD and "Guild" or qt==QUEST_TYPE_CRAFTING and "Crafting" or qt==QUEST_TYPE_RAID and "Trial" or qt==QUEST_TYPE_UNDAUNTED_PLEDGE and "Pledge" or qt==QUEST_TYPE_PROLOGUE and "Prologue" or qt==QUEST_TYPE_NONE and "Other" or ("Type "..tostring(qt)) end
        q.rewards={}
        local nr=call("GetJournalQuestNumRewards",q.index)
        if type(nr)=="number" and nr>=0 and nr<=100 then for i=1,nr do
            local typ,name,amount=call("GetJournalQuestRewardInfo",q.index,i)
            if type(name)=="string" and name~="" then q.rewards[#q.rewards+1]={type=typ,name=name,amount=amount} end
        end end
        if type(q.id)=="number" and q.id>0 then local zid=call("GetQuestZoneId",q.id); if type(zid)=="number" and zid>0 then q.zone=call("GetZoneNameById",zid) end end
    end
    local zone=call("GetUnitZone","player")
    if mode=="queststatus" then
        local c=world.questNavigator and world.questNavigator[charId] or {}; local overrides={}; local ids={}
        for _,q in ipairs(c.journal or {}) do if type(q.id)=="number" and q.id>0 then ids[q.id]=true end end
        for _,q in ipairs(j) do if type(q.id)=="number" and q.id>0 then ids[q.id]=true end end
        for id in pairs(ids) do local done=call("HasCompletedQuest",id); overrides[tostring(id)]=done==true and "COMPLETED BEFORE" or done==false and "NOT COMPLETED" or "UNKNOWN" end
        local out={journal=j,items={},status="indexed",scope="status",zone=zone,overrides=overrides}
        local lmd=LibMapData; local id=call("GetCurrentMapId")
        -- Cache a newly visited map only when the library already exposes matching pins.
        -- Never request a map change. One attempt per map per session.
        if c.auto and type(zone)=="string" and zone~="" and type(lmd)=="table" and type(id)=="number" and id>0 and lmd.mapId==id and (lmd.zoneName==zone or lmd.mapName==zone) and not autoMapAttempts[id] then
            local found=false; for _,m in pairs(c.maps or {}) do if m.mapId==id and #(m.items or {})>0 then found=true; break end end
            if not found then out.autoMapAttempt=id;out.localMap=AuditQuests.Scan(j,call,tick,externalCall) end
        end
        return out
    end
    local q=mode=="questall" and AuditQuests.ScanAll(j,call,tick,externalCall) or AuditQuests.Scan(j,call,tick,externalCall)
    q.zone=zone; return q
end
local function fullJobs()
    local jobs={}
    local function job(key,fn) jobs[#jobs+1]={name=key,fn=function() report[key]=fn() end} end
    job("profile",profile); job("bars",bars); job("skills",skills); job("champion",champion); job("crafting",crafting); job("recipes",recipes)
    report.bags={}
    for _,k in ipairs({"BAG_WORN","BAG_BACKPACK","BAG_VIRTUAL"}) do
        local key=k; jobs[#jobs+1]={name=key,fn=function() report.bags[key]=bag(key,constant(key)) end}
    end
    job("quests",quests); job("stickerBook",sticker)
    job("motifs",function() return AuditGuide.Motifs(tick,libraryCall,call) end)
    job("collectibles",collectibles); job("achievements",achievements); job("lore",lore); job("scribing",scribing); job("iifa",function() local c=iifa();local S=AuditStorage;local previous=S.SelectCache(world.characters[charId] or {},world.storage);S.TrackCache(c,previous,GetTimeStamp(),tick);S.EnrichCache(c,call,tick,previous);return c end)
    jobs[#jobs+1]={name="cachedLearnables",fn=cachedLearnables}
    job("integrations",function() return AuditIntegrations.Enrich(report,call,externalCall,tick,externalHas) end)
    return jobs
end
local housingBags={}
for _,bagId in pairs({BAG_HOUSE_BANK_ONE,BAG_HOUSE_BANK_TWO,BAG_HOUSE_BANK_THREE,BAG_HOUSE_BANK_FOUR,BAG_HOUSE_BANK_FIVE,BAG_HOUSE_BANK_SIX,BAG_HOUSE_BANK_SEVEN,BAG_HOUSE_BANK_EIGHT,BAG_HOUSE_BANK_NINE,BAG_HOUSE_BANK_TEN}) do
    housingBags[bagId]=true
end
local function isHousing(b) return housingBags[b]==true end
-- Evaluate knowledge once against the reconciled view; cache reads are not bank observations.
local function refreshStorageLearnables(view,cache,stamp,includeScribing)
    local S,D=AuditStorage,AuditState
    view.bags=D.MergeBags(view,world.storage)
    if cache then view.iifa,view.storageCacheTime=cache,stamp else view.iifa,view.storageCacheTime=S.SelectCache(view,world.storage) end
    local ix=S.Build(view)
    report.storageLearnables=L.StorageLearnables(ix,call,tick)
    if type(LibCharacterKnowledge)=="table" and type(LibCharacterKnowledge.GetSmithingResearchFromItemLink)=="function" then
        report.researchLinks=AuditProgress.ScanResearchLinks(ix,libraryCall,tick)
    end
    if includeScribing and view.scribing then report.scribing=L.Scribing(view.scribing,call,scribingRead,tick,raw) end
end
local function storageJob(mode)
    return function()
        if mode=="bank" then report.bags={BAG_BANK=bag("BAG_BANK",BAG_BANK),BAG_SUBSCRIBER_BANK=bag("BAG_SUBSCRIBER_BANK",BAG_SUBSCRIBER_BANK)}; if not bankOpen then report.accessInterrupted=true end
        elseif mode=="guild" then report.guildId=call("GetSelectedGuildBankId"); if report.guildId then report.guildName=call("GetGuildName",report.guildId) end; report.bags={BAG_GUILDBANK=bag("BAG_GUILDBANK",BAG_GUILDBANK)}; if not guildOpen or call("GetSelectedGuildBankId")~=report.guildId then report.accessInterrupted=true end
        elseif mode=="housing" then
            report.housingBag=housingBag;report.bags={housing=bag("BAG_HOUSE_BANK",housingBag)}
            if not housingBag or housingBag~=report.housingBag or report.bags.housing.status~="scanned" then report.accessInterrupted=true end
        elseif mode=="storage" then
            report.iifa=iifa(); report.note="Cache import only; observation times unknown."
            if AuditStorage.HasCache(report.iifa) then
                local S=AuditStorage;local previous=S.SelectCache(world.characters[charId] or {},world.storage)
                S.TrackCache(report.iifa,previous,GetTimeStamp(),tick); S.EnrichCache(report.iifa,call,tick,previous)
                local old=world.characters[charId]
                if AuditState.Valid(old) then refreshStorageLearnables(L.Clone(old),report.iifa,GetTimeStamp(),false) else cachedLearnables() end
            else report.accessInterrupted=true; say("Cache unavailable or incomplete; previous cache retained.") end
        end
    end
end
local function syncJob(mode)
    local old=world.characters[charId]
    local function requireData(v,why) if not v then error(why or "Refresh data unavailable",0) end; return v end
    local function refreshLearnables(view) refreshStorageLearnables(view,nil,nil,true) end
    if mode=="syncwallet" then
        local p=old.profile
        if type(p)~="table" or CURT_MONEY==nil or CURRENCY_LOCATION_CHARACTER==nil or CURRENCY_LOCATION_BANK==nil then error("Wallet unavailable",0) end
        local function amount(id,loc)
            local n=call("GetCurrencyAmount",id,loc)
            if type(n)~="number" or n~=n or n<0 or n==math.huge or n%1~=0 then error("Currency amount unavailable",0) end
            return n
        end
        local gold,bankGold=amount(CURT_MONEY,CURRENCY_LOCATION_CHARACTER),amount(CURT_MONEY,CURRENCY_LOCATION_BANK)
        local out=L.Clone(p);out.gold=gold;out.bankGold=bankGold;out.currencies=L.Clone(p.currencies)
        local ids=enum("CURT_")
        for k,row in pairs(out.currencies) do
            if type(row)~="table" or ids[k]==nil then error("Currency catalogue changed; full scan required",0) end
            local loc=call("GetCurrencyPlayerStoredLocation",ids[k])
            if type(loc)~="number" then error("Currency location unavailable",0) end
            local nextRow=L.Clone(row);nextRow.location=loc
            if ids[k]==CURT_MONEY and loc==CURRENCY_LOCATION_CHARACTER then nextRow.amount=gold
            elseif ids[k]==CURT_MONEY and loc==CURRENCY_LOCATION_BANK then nextRow.amount=bankGold
            else nextRow.amount=amount(ids[k],loc) end
            out.currencies[k]=nextRow;tick()
        end
        report.profile=out
    elseif mode=="synclearnables" then
        refreshLearnables(L.Clone(old))
    elseif mode=="synctraits" then report.crafting=crafting();if not next(report.crafting) then error("Research catalogue unavailable",0) end
    elseif mode=="synccollectibles" then report.collectibles=collectibles();if #report.collectibles.categories==0 then error("Collectibles unavailable",0) end
    elseif mode=="syncsets" then
        local targets=not fullSetsPending and next(setTargets) and setTargets or nil;setTargets={};fullSetsPending=false
        report.stickerBook=requireData(L.Sets(old.stickerBook,call,tick,targets))
    elseif mode=="syncrecipes" then report.recipes=requireData(L.Recipes(old.recipes,call,tick))
    elseif mode=="syncmotifs" then report.motifs=requireData(L.Motifs(old.motifs,libraryCall,LibCharacterKnowledge,tick))
    else
        local key=syncBags[mode];local b=bag(key,constant(key));if b.status~="scanned" then error("Bag read incomplete",0) end
        -- Keep cached quotes only for the exact same item link; no new price query.
        local quotes={};for _,x in ipairs(((old.bags or {})[key] or {}).items or {}) do if x.link and x.ttc then quotes[x.link]=x.ttc end end
        for _,x in ipairs(b.items or {}) do x.ttc=quotes[x.link] end
        report.bags={[key]=b}
        if mode=="syncpack" then
            local view=L.Clone(old);view.bags=L.Clone(old.bags);view.bags[key]=b
            refreshLearnables(view)
        end
    end
    if mode=="syncrecipes" or mode=="syncmotifs" then
        -- Same transaction, including direct bags; no second legacy knowledge pass or queued repeat.
        refreshStorageLearnables(L.Clone(old),nil,nil,false)
    end
end
local function setBusy(v)
    local ok,err=pcall(AuditUI.SetBusy,v)
    if not ok and ECA.ReportReadFailure then ECA.ReportReadFailure("UI.SetBusy",err) end
end
local function fail(err)
    runToken=runToken+1
    if diagnostic and diagnostic.mode=="syncsets" then fullSetsPending=true end
    log("fatal",err); if diagnostic then diagnostic.status="stopped"; diagnostic.retainedPrevious=diagnostic.mode=="full" and world and AuditState.Valid(world.characters[charId]) or nil; diagnostic.finished=GetTimeStamp(); diagnostic.apiCalls=apiCalls; diagnostic.stopReason=tostring(err); diagnostic.apiErrorFunctions=0; for _ in pairs(errors or {}) do diagnostic.apiErrorFunctions=diagnostic.apiErrorFunctions+1 end; diagnostic.sectionErrorCount=0; for _ in pairs(diagnostic.sectionErrors or {}) do diagnostic.sectionErrorCount=diagnostic.sectionErrorCount+1 end end
    if securityError(err) and liveSettings then
        liveSettings.enabled=false; if liveQueue then liveQueue:Clear() end
        local q=world.questNavigator and world.questNavigator[charId];if q then q.auto=false end
    elseif tostring(err)=="Combat started or combat status unavailable" and diagnostic and diagnostic.automatic and liveQueue then
        local q=world.questNavigator and world.questNavigator[charId]
        if (diagnostic.mode=="queststatus" and q and q.auto) or (diagnostic.mode~="queststatus" and liveSettings and liveSettings.enabled) then
            liveQueue:Add(diagnostic.mode,diagnostic.mode=="syncpack" or diagnostic.mode=="synclearnables")
        end
    end
    running=false; sliced=false; stage="error"; if world then world.storageRevision=(world.storageRevision or 0)+1 end; setBusy(false); say("V8 STOPPED: "..tostring(err).."; /reloadui to save diagnostics")
end
local function personalOpen()
    return publicCall("IsBankOpen",function() return IsBankOpen end)==true and publicCall("GetBankingBag",function() return GetBankingBag end)==BAG_BANK
end
local function guildLoaded()
    return publicCall("IsGuildBankOpen",function() return IsGuildBankOpen end)==true and type(publicCall("GetSelectedGuildBankId",function() return GetSelectedGuildBankId end))=="number" and guildOpen and guildDataReady
end
local function isQuestMode(mode) return mode=="quests" or mode=="questall" or mode=="queststatus" end
local function start(mode,automatic)
    if running then say("Scan already running: "..stage); return end
    checked={}
    local allowed,why=publicOnly("GetAPIVersion"); if not allowed then say("Scan refused: "..why); return end
    local version=GetAPIVersion()
    if version~=101050 and version~=101051 then say("Scan refused: unsupported API "..tostring(version)..". Review required."); return end
    local combatOK,inCombat=pcall(publicCall,"IsUnitInCombat",function() return IsUnitInCombat end,"player")
    if not combatOK or inCombat~=false then say("Scan refused: combat or combat status unavailable."); return end
    if type(coroutine)~="table" or type(coroutine.create)~="function" or type(coroutine.resume)~="function" or type(coroutine.status)~="function" or type(coroutine.yield)~="function" then say("Scan refused: safe slicing unavailable."); return end
    if mode=="bank" and not personalOpen() then if not automatic then say("Open personal bank first, then /eca bank") end; return end
    if mode=="guild" and not guildLoaded() then if not automatic then say("Open and load guild bank first, then /eca guild") end; return end
    if mode=="housing" and (not isHousing(housingBag) or publicCall("IsBankOpen",function() return IsBankOpen end)~=true or publicCall("GetBankingBag",function() return GetBankingBag end)~=housingBag) then return end
    local revisionAtStart=bankRevision;local housingAtStart=housingBag
    if not world then say("V8 not initialized; /reloadui"); return end
    if isSync(mode) and not AuditState.Valid(world.characters[charId]) then say("Refresh requires an existing full scan."); return end
    errors={}; externalDisabled={}; resolvedReaders={}; resolvedLCK={}; resolvedExternal={}; calls=0; apiCalls=0; slices=0; fatalReason=nil; startedAt=GetTimeStamp(); runToken=runToken+1; local token=runToken; report={schema=6,mode=mode,time=GetTimeStamp(),api=GetAPIVersion(),characterId=charId,character=GetUnitName("player"),world=GetWorldName(),apiErrors=errors,sectionErrors={},limitations={"TTC cached quotes only; no trading-house queries", "Housing data from IIfA cache only", "Furniture vault and companion bags not scanned live", "LibCharacterKnowledge motif catalog required for complete coverage", "LibSets set-level sources may not identify exact piece/boss"}}
    world.diagnostics=world.diagnostics or {}
    world.diagnostics[charId]=world.diagnostics[charId] or {}
    diagnostic={version=VERSION,automatic=automatic==true,mode=mode,started=GetTimeStamp(),api=GetAPIVersion(),characterId=charId,status="running",entries={},apiErrors=errors,sectionErrors=report.sectionErrors}
    world.diagnostics[charId][mode]=diagnostic
    log("start",mode)
    local jobs=mode=="full" and fullJobs() or isQuestMode(mode) and {{name="questNavigator",fn=function() report.questNavigator=questNavigator(mode) end}} or mode=="zones" and {{name="zoneExplorer",fn=function() report.zoneExplorer=AuditZones.Scan(call,tick,externalCall,externalHas);report.zoneExplorer.availableSkillPoints=call("GetAvailableSkillPoints");report.zoneExplorer.skyshards=call("GetNumSkyShards") end}} or isSync(mode) and {{name=mode,fn=function() syncJob(mode) end}} or {{name=mode,fn=storageJob(mode)}}
    local index,co=1,nil
    local useCo=true
    local function finish()
        if mode=="bank" or mode=="guild" or mode=="housing" or mode=="storage" then
            if bankRevision~=revisionAtStart then report.accessInterrupted=true end
            if mode=="bank" and ((report.bags or {}).BAG_BANK or {}).status~="scanned" then report.accessInterrupted=true end
            if mode=="guild" and (not report.guildId or not report.guildName or ((report.bags or {}).BAG_GUILDBANK or {}).status~="scanned") then report.accessInterrupted=true end
        end
        report.finished=GetTimeStamp(); report.apiErrorFunctions=0; for _ in pairs(errors) do report.apiErrorFunctions=report.apiErrorFunctions+1 end
        report.sectionErrorCount=0; for _ in pairs(report.sectionErrors) do report.sectionErrorCount=report.sectionErrorCount+1 end
        local bagCoverage=true
        if mode=="full" then
            local missingBag;bagCoverage,missingBag=AuditState.FullBagCoverage(report)
            if not bagCoverage then log("coverage","Direct bag observation unavailable: "..missingBag) end
        end
        local coverageMissing=mode=="full" and (not bagCoverage or not report.stickerBook or (report.stickerBook.pieces or 0)==0 or report.stickerBook.status=="iterator stopped" or (report.stickerBook.unknown or 0)>0 or not report.motifs or #(report.motifs.styles or {})==0 or (report.motifs.omittedStyles or 0)>0)
        report.status=(next(report.sectionErrors) or report.accessInterrupted or coverageMissing or (isQuestMode(mode) and (not report.questNavigator or report.questNavigator.status~="indexed")) or (mode=="zones" and (not report.zoneExplorer or report.zoneExplorer.status~="indexed")) or report.apiErrorFunctions>0) and "partial" or "finished"
        diagnostic.status=report.status; diagnostic.finished=report.finished; diagnostic.apiCalls=apiCalls; diagnostic.apiErrorFunctions=report.apiErrorFunctions; diagnostic.sectionErrorCount=report.sectionErrorCount
        log("finish",report.status)
        if report.status=="partial" then report.failure="See diagnostics / sectionErrors / coverage" end
        if isQuestMode(mode) then
            -- Coverage-only partial results may still contain useful pins. API/section
            -- failures are different: the journal itself may be incomplete or falsely empty.
            if report.apiErrorFunctions>0 or report.sectionErrorCount>0 then
                diagnostic.retainedPrevious=world.questNavigator and world.questNavigator[charId]~=nil or false
                world.storageRevision=(world.storageRevision or 0)+1
                say("Quest scan failed; previous quest data retained when available.")
            elseif report.questNavigator then
                world.questNavigator=world.questNavigator or {}; local c=world.questNavigator[charId] or {maps={}}; world.questNavigator[charId]=c
                local q=report.questNavigator; q.time=report.finished; c.maps=c.maps or {}; c.journal=q.journal; c.time=q.time; c.currentZone=q.zone
                c.statusOverrides=c.statusOverrides or {}
                if mode=="queststatus" then
                    if q.autoMapAttempt then autoMapAttempts[q.autoMapAttempt]=true end
                    for id,v in pairs(q.overrides or {}) do c.statusOverrides[id]=v end
                    local m=q.localMap; if m and m.mapId and #m.items>0 then m.time=q.time; c.maps[tostring(m.mapId)]=m; c.latest=m end
                elseif mode=="questall" then
                    c.global={status=q.status,reason=q.reason,coverage=q.coverage,time=q.time,source=q.source}
                    c.auto=true -- user explicitly requested global index; fallback auto updates are opt-out
                    if q.maps and next(q.maps) then
                        if q.status=="indexed" then c.maps={} end
                        for key,m in pairs(q.maps) do m.time=q.time; c.maps[key]=m end
                        c.auto=true; c.statusOverrides={}
                    end
                    say("Global quests: "..q.status.." | "..tostring(q.reason))
                else
                    c.latest=q; if q.mapId and #q.items>0 and (q.status=="indexed" or not c.maps[tostring(q.mapId)]) then c.maps[tostring(q.mapId)]=q end
                    say("Quest index: "..q.status.." | "..#q.items.." quests | "..tostring(q.reason or q.mapName))
                end
                world.storageRevision=(world.storageRevision or 0)+1
            end
        elseif mode=="zones" then
            world.zoneExplorer=world.zoneExplorer or {}; world.zoneExplorerAttempt=world.zoneExplorerAttempt or {}; local z=report.zoneExplorer; if z then z.time=report.finished; world.zoneExplorerAttempt[charId]={status=z.status,time=z.time,reason=z.reason}; if z.status=="indexed" and report.status=="finished" or not world.zoneExplorer[charId] or world.zoneExplorer[charId].status~="indexed" and z.status~="unavailable" then world.zoneExplorer[charId]=z end; if not automatic or report.status~="finished" then say("Zone Explorer: "..z.status.." | "..tostring(z.reason)) end end; world.storageRevision=(world.storageRevision or 0)+1
        elseif isSync(mode) then
            local old=world.characters[charId]
            if report.status=="finished" and AuditState.Valid(old) then
                local updated=L.Clone(old);updated.liveFreshness=L.Clone(old.liveFreshness)
                for _,key in ipairs({"stickerBook","recipes","motifs","scribing","crafting","collectibles","researchLinks","profile"}) do if report[key] then updated[key]=report[key] end end
                if report.bags then updated.bags=L.Clone(old.bags);for key,b in pairs(report.bags) do updated.bags[key]=b end end
                if report.cachedLearnables then updated.liveLearnables={cacheStamp=report.learnableCacheStamp,rows=report.cachedLearnables,time=report.finished} end
                if report.storageLearnables then updated.storageLearnables={rows=report.storageLearnables,time=report.finished} end
                updated.liveFreshness[mode]=report.finished;if report.storageLearnables then updated.liveFreshness.synclearnables=report.finished end;if report.scribing then updated.liveFreshness.scribing=report.finished end;world.characters[charId]=updated
            else diagnostic.retainedPrevious=true;if mode=="syncsets" then fullSetsPending=true end end
            world.storageRevision=(world.storageRevision or 0)+1
        elseif mode=="full" then
            diagnostic.retainedPrevious=AuditState.KeepPrevious(world.characters[charId],report)
            if not diagnostic.retainedPrevious then
                local S=AuditStorage
                if S.HasCache(report.iifa) then
                    report.storageCacheTime=report.finished
                    S.CommitFullCache(world,report)
                else
                    local c,t,l=S.SelectCache(world.characters[charId] or {},world.storage)
                    if S.HasCache(c) then
                        report.storageCacheTime,report.cachedLearnables=t,l
                        local shared=world.storage.storage
                        -- Keep a legacy fallback only if no complete shared cache owns it.
                        if not (shared and shared.status=="finished" and shared.iifa==c) then report.iifa=c else report.iifa=nil end
                        say("Previous storage cache retained; new cache unavailable.")
                    end
                end
                world.characters[charId]=report
                S.Migrate(world)
            else say("Partial full scan: previous complete snapshot retained.") end
            world.storageRevision=(world.storageRevision or 0)+1
        else
            local key=mode; if mode=="guild" then key="guild:"..tostring(report.guildId or "unknown") elseif mode=="housing" then key="housing:"..tostring(report.housingBag or "unknown") end
            diagnostic.retainedPrevious=AuditState.KeepPrevious(world.storage[key],report)
            if report.status=="finished" then
                if mode=="storage" and report.storageLearnables and AuditState.Valid(world.characters[charId]) then
                    local updated=L.Clone(world.characters[charId]);updated.liveFreshness=L.Clone(updated.liveFreshness)
                    updated.storageLearnables={rows=report.storageLearnables,time=report.finished};updated.liveFreshness.synclearnables=report.finished
                    -- Knowledge belongs to the current character, not the shared world cache.
                    if report.researchLinks then updated.researchLinks=report.researchLinks;report.researchLinks=nil end
                    report.storageLearnables=nil;world.characters[charId]=updated
                end
                world.storage[key]=report
            elseif diagnostic.retainedPrevious then say("Partial storage scan: previous complete snapshot retained.") else
                report.storageLearnables=nil;world.storage[key]=report
            end
            world.storageRevision=(world.storageRevision or 0)+1
        end
        if report.status=="finished" and liveSettings and liveSettings.enabled and liveQueue and (mode=="full" or mode=="bank" or mode=="guild" or mode=="housing") then liveQueue:Add("synclearnables",true) end
        running=false; sliced=false; stage="idle"; if report.status=="finished" and AuditUI and AuditUI.InvalidateDetails then AuditUI.InvalidateDetails() end; setBusy(false); if not automatic or report.status~="finished" then say("Export "..report.status.." (API warnings: "..report.apiErrorFunctions..", section errors: "..report.sectionErrorCount.."). /reloadui to save.") end
    end
    local step
    local function schedule() zo_callLater(function() if not running or token~=runToken then return end; local ok,err=pcall(step); if not ok then fail(err) end end,25) end
    step=function()
        if not running or token~=runToken then return end
        slices=slices+1
        if slices>MAX_SLICES or GetTimeStamp()-startedAt>MAX_SECONDS then fail("Scan time/slice budget reached"); return end
        local okCombat,combat=pcall(publicCall,"IsUnitInCombat",function() return IsUnitInCombat end,"player")
        if not okCombat or combat~=false then fail("Combat started or combat status unavailable"); return end
        if (mode=="bank" and not personalOpen()) or (mode=="guild" and not guildLoaded()) or (mode=="housing" and (housingBag~=housingAtStart or publicCall("IsBankOpen",function() return IsBankOpen end)~=true or publicCall("GetBankingBag",function() return GetBankingBag end)~=housingAtStart)) then fail("Bank closed; scan cancelled"); return end
        if mode=="guild" and report.guildId and publicCall("GetSelectedGuildBankId",function() return GetSelectedGuildBankId end)~=report.guildId then fail("Guild bank changed; scan cancelled"); return end
        if index>#jobs then finish(); return end
        local j=jobs[index]; local ok,err
        if not co then stage=j.name; log("section_start",j.name); if not automatic then say("Scan "..index.."/"..#jobs..": "..stage) end end
        if useCo then
            if not co then co=coroutine.create(j.fn) end
            sliced=true; ok,err=coroutine.resume(co); sliced=false
            if fatalReason or (not ok and securityError(err)) then fail(fatalReason or err); return end
            if ok and coroutine.status(co)~="dead" then schedule(); return end
        else sliced=false; ok,err=pcall(j.fn) end
        if not ok then report.sectionErrors[j.name]=tostring(err); log("section_error",err); say("Section failed: "..j.name.."; details saved in diagnostics") else log("section_end",j.name) end
        co=nil; index=index+1; schedule()
    end
    running=true; stage="starting"; setBusy(true); if not automatic then say("V8 starting "..mode.." scan ("..(useCo and "sliced" or "section mode")..").") end; schedule()
end
local function safeStart(mode,automatic) local ok,err=pcall(start,mode,automatic); if not ok then fail(err) end end
local uiSource,uiView,uiStorageRev=nil,nil,nil
local function dashboardSnapshot()
    local r=world and world.characters[charId]; if not r or r.schema~=6 then if not (world and ((world.questNavigator and world.questNavigator[charId]) or (world.shopping and world.shopping[charId]) or (world.zoneExplorer and world.zoneExplorer[charId]))) then return nil end; r={} end
    local revision=world.storageRevision or 0
    if uiSource==r and uiStorageRev==revision then return uiView end
    local v={}; for k,x in pairs(r) do v[k]=x end
    v.characterId=charId
    v.questNavigator=world.questNavigator and world.questNavigator[charId] or nil
    v.shopping=world.shopping and world.shopping[charId] or nil
    v.farming=world.farming and world.farming[charId] or nil
    v.zoneExplorer=world.zoneExplorer and world.zoneExplorer[charId] or nil
    v.zoneExplorerAttempt=world.zoneExplorerAttempt and world.zoneExplorerAttempt[charId] or nil
    if v.zoneExplorer and AuditState.Time(v.zoneExplorer)>=AuditState.Time(r) and type(v.zoneExplorer.availableSkillPoints)=="number" then v.profile=L.Clone(r.profile);v.profile.availableSkillPoints=v.zoneExplorer.availableSkillPoints;v.profile.skyshards=v.zoneExplorer.skyshards end
    local ds=world.diagnostics and world.diagnostics[charId]; v.fullAttempt=ds and ds.full or nil
    v.bags=AuditState.MergeBags(r,world.storage)
    v.iifa,v.storageCacheTime,v.cachedLearnables=AuditStorage.SelectCache(r,world.storage)
    if r.storageLearnables then v.cachedLearnables=r.storageLearnables.rows end
    v.storageAttempt=ds and ds.storage or nil
    v.liveSettings=liveSettings; v.liveDiagnostics=ds; v.livePending=liveQueue and #liveQueue.items or 0
    uiSource,uiView,uiStorageRev=r,v,revision; return v
end
local function showQuestMap(loc)
    if running then say("Stop scan before opening a quest waypoint."); return end
    if type(loc)~="table" or type(loc.mapId)~="number" or loc.mapId<=0 or loc.mapId>=math.huge or loc.mapId%1~=0 or type(loc.x)~="number" or type(loc.y)~="number" or loc.x~=loc.x or loc.y~=loc.y or loc.x<0 or loc.x>1 or loc.y<0 or loc.y>1 or (loc.x==0 and loc.y==0) then say("No valid map coordinates."); return end
    checked={}
    local ok,err=pcall(function()
        local ver=publicCall("GetAPIVersion",function() return GetAPIVersion end)
        if ver~=101050 and ver~=101051 then error("Unsupported API",0) end
        if publicCall("IsUnitInCombat",function() return IsUnitInCombat end,"player")~=false then error("Unavailable in combat",0) end
        for _,name in ipairs({"SetMapToMapId","GetCurrentMapId","PingMap"}) do local allowed,why=publicOnly(name); if not allowed then error(why,0) end end
        if loc.verifyTexture then
            local texture=publicCall("GetMapTileTextureForMapId",function() return GetMapTileTextureForMapId end,loc.mapId,1)
            if AuditQuests.TextureKey(texture)~=AuditQuests.TextureKey(loc.mapKey) or type(loc.mapKey)~="string" then error("Map texture no longer matches; waypoint not set",0) end
        end
        if type(MAP_PIN_TYPE_PLAYER_WAYPOINT)~="number" or type(MAP_TYPE_LOCATION_CENTERED)~="number" then error("Waypoint constants unavailable",0) end
        AuditUI.Close(); SCENE_MANAGER:Show("worldMap")
        publicCall("SetMapToMapId",function() return SetMapToMapId end,loc.mapId)
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
        if publicCall("GetCurrentMapId",function() return GetCurrentMapId end)~=loc.mapId then error("Map did not match; waypoint not set",0) end
        publicCall("PingMap",function() return PingMap end,MAP_PIN_TYPE_PLAYER_WAYPOINT,MAP_TYPE_LOCATION_CENTERED,loc.x,loc.y)
        say("Personal waypoint requested on recorded map.")
    end)
    if not ok then say("Map action stopped: "..tostring(err)); if AuditUI.logger then pcall(AuditUI.logger,"map_error",err) end end
end
-- Read-only map name resolution: reuse the existing public API gate.
function AuditFarming.ReadMapName(id)
    local ok,v=pcall(publicCall,'GetMapNameById',function() return GetMapNameById end,id)
    if ok and type(v)=='string' then return v end
    if not ok and ECA.ReportReadFailure then ECA.ReportReadFailure('GetMapNameById',v) end
end
local function showFarmMap(loc)
    if running then say('Stop scan before opening a map waypoint.');return end
    if type(loc)~='table' then return end
    local fresh=AuditFarming.LookupMap(loc.itemId)
    if not fresh or fresh.mapId~=loc.mapId or fresh.x~=loc.x or fresh.y~=loc.y then say('Map source changed or unavailable; waypoint not set.');return end
    showQuestMap(fresh)
end
-- Explicit user actions only. Native journal navigation revalidates the live quest ID.
local function questNavGate()
    if running then error("Stop scan before map navigation",0) end
    checked={}
    local v=publicCall("GetAPIVersion",function() return GetAPIVersion end)
    if v~=101050 and v~=101051 then error("Unsupported API",0) end
    if publicCall("IsUnitInCombat",function() return IsUnitInCombat end,"player")~=false then error("Unavailable in combat",0) end
end
local function navAction(fn)
    local ok,err=pcall(fn); if not ok then say("Quest navigation stopped: "..tostring(err)); if AuditUI.logger then pcall(AuditUI.logger,"map_error",err) end end
    return ok
end
local function showObjective(q)
    navAction(function()
        questNavGate(); if type(q.id)~="number" or q.id<=0 then error("Quest ID unavailable",0) end
        local idx; for i=1,math.min(MAX_JOURNAL_QUESTS or 50,100) do if publicCall("IsValidQuestIndex",function() return IsValidQuestIndex end,i) and publicCall("GetJournalQuestId",function() return GetJournalQuestId end,i)==q.id then idx=i; break end end
        if not idx then error("Quest no longer in live journal; refresh quests",0) end
        local allowed,why=publicOnly("ZO_WorldMap_ShowQuestOnMap"); if not allowed then error(why,0) end
        if type(ZO_WorldMap_ShowQuestOnMap)~="function" then error("Native quest navigation unavailable",0) end
        AuditUI.Close(); ZO_WorldMap_ShowQuestOnMap(idx); say("Requested native quest objective map.")
    end)
end
local function showZoneActivity(id,kind)
    navAction(function()
        questNavGate()
        local z=world.zoneExplorer and world.zoneExplorer[charId]; local found=false
        for _,r in ipairs(z and z.zones or {}) do if r.id==id then for _,a in ipairs(r.activities or {}) do if a.type==kind and a.done<a.total then found=true;break end end end end
        if not found then error("No recorded unfinished activity for this category; refresh Zones",0) end
        local allowed,why=publicOnly("TrackNextActivityForZoneStory"); if not allowed then error(why,0) end
        local version=publicCall("GetAPIVersion",function() return GetAPIVersion end)
        if type(TrackNextActivityForZoneStory)~="function" then error("Native Zone Guide navigation unavailable",0) end
        -- ESO 101051 added optional completion-type index before the map-navigation flag.
        local ok
        if version==101051 then ok=TrackNextActivityForZoneStory(id,kind,nil,true) else ok=TrackNextActivityForZoneStory(id,kind,true) end
        if ok~=true then say("Zone Guide did not find an available next activity. Check requirements or refresh Zones.");return end
        AuditUI.Close();say("Native Zone Guide navigation requested; may change tracked objective.")
    end)
end
local function saveQuestGoal(q)
    world.questNavigator=world.questNavigator or {}; local c=world.questNavigator[charId] or {maps={}}; world.questNavigator[charId]=c
    local saved=AuditQuests.ToggleGoal(c,q); if saved==nil then say("Cannot save goal (invalid quest or 500-goal limit)."); return end
    world.storageRevision=(world.storageRevision or 0)+1; say(saved and "Quest added to My Goals." or "Quest removed from My Goals.")
end
-- Optional, session-local custom world-map pin layer; only exact indexed map coordinates.
local pinsRegistered,pinsEnabled=false,false
local function pinFunctions()
    for _,name in ipairs({"ZO_WorldMap_AddCustomPin","ZO_WorldMap_SetCustomPinEnabled","ZO_WorldMap_RefreshCustomPinsOfType"}) do local ok,why=publicOnly(name); if not ok then error(why,0) end end
    if type(ZO_WorldMap_AddCustomPin)~="function" or type(ZO_WorldMap_SetCustomPinEnabled)~="function" or type(ZO_WorldMap_RefreshCustomPinsOfType)~="function" then error("Custom map pin API unavailable",0) end
end
local function drawQuestPins(manager)
    if not pinsEnabled or running then return end
    navAction(function()
        questNavGate(); local id=publicCall("GetCurrentMapId",function() return GetCurrentMapId end)
        local Q=AuditQuests; local lmd,lqd=LibMapData,LibQuestData
        if type(ECA_MISSING_QUEST_STARTS)~="number" or type(manager.CreatePin)~="function" then error("Pin registration unavailable",0) end
        local pins
        if type(lmd)=="table" and type(lqd)=="table" then
            -- Do not use a previous map's texture while the game changes maps.
            if lmd.mapId~=id or lmd.isWorld or type(lmd.mapTexture)~="string" or lmd.mapTexture=="" then return end
            local key=lmd.mapTexture
            local reader=externalResolve("LQD.ZoneQuests")
            if reader then
                local active={}
                for i=1,math.min(MAX_JOURNAL_QUESTS or 50,100) do
                    if publicCall("IsValidQuestIndex",function() return IsValidQuestIndex end,i) then
                        local qid=publicCall("GetJournalQuestId",function() return GetJournalQuestId end,i)
                        if type(qid)=="number" and qid>0 then active[qid]=true end
                    end
                end
                local function read(name,arg)
                    if name=="HasCompletedQuest" then if active[arg] then return true end; return publicCall(name,function() return HasCompletedQuest end,arg) end
                    if name=="GetQuestName" then return publicCall(name,function() return GetQuestName end,arg) end
                end
                local function readLibrary(name,...)
                    local f=externalResolve(name); if f then return f(...) end
                end
                pins=Q.CurrentPins(id,key,reader(key),lqd.quest_map_pin_index,read,readLibrary)
                if lmd.mapId~=id or lmd.mapTexture~=key or publicCall("GetCurrentMapId",function() return GetCurrentMapId end)~=id then return end
            end
        end
        if not pins then
            local c=world.questNavigator and world.questNavigator[charId]; if not c then return end
            pins=Q.MissingPins(c,id)
        end
        for _,p in ipairs(pins) do manager:CreatePin(ECA_MISSING_QUEST_STARTS,p,p.x,p.y) end
    end)
end
local function toggleQuestPins(mapId,off,expectedKey)
    navAction(function()
        questNavGate(); pinFunctions()
        if not pinsRegistered then
            if off then return end
            ZO_WorldMap_AddCustomPin("ECA_MISSING_QUEST_STARTS",drawQuestPins,nil,{texture="/esoui/art/compass/quest_available_icon.dds",size=28,level=40})
            if type(ECA_MISSING_QUEST_STARTS)~="number" then error("Pin registration failed",0) end; pinsRegistered=true
        end
        local enable=not off and (mapId~=nil or not pinsEnabled)
        if enable then
            if mapId then
                local allowed,why=publicOnly("SetMapToMapId"); if not allowed then error(why,0) end
                if expectedKey then
                    local tex=publicCall("GetMapTileTextureForMapId",function() return GetMapTileTextureForMapId end,mapId,1)
                    if AuditQuests.TextureKey(tex)~=AuditQuests.TextureKey(expectedKey) then error("Map texture no longer matches; pins not enabled",0) end
                end
            end
            AuditUI.Close(); SCENE_MANAGER:Show("worldMap")
            if mapId then publicCall("SetMapToMapId",function() return SetMapToMapId end,mapId); if publicCall("GetCurrentMapId",function() return GetCurrentMapId end)~=mapId then error("Map did not match; pins not enabled",0) end; CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged") end
        end
        pinsEnabled=enable; ZO_WorldMap_SetCustomPinEnabled(ECA_MISSING_QUEST_STARTS,enable); ZO_WorldMap_RefreshCustomPinsOfType(ECA_MISSING_QUEST_STARTS)
        say(enable and "ECA missing quest start pins ON (current map catalog; availability not verified). /eca quests pins off to hide." or "ECA missing quest pins OFF.")
    end)
end
local function showDashboard(force)
    AuditUI.storageScan=function() safeStart("storage") end
    AuditUI.zoneScan=function() safeStart("zones") end
    AuditUI.zoneTrack=showZoneActivity
    AuditUI.questScan=function() safeStart("questall") end
    AuditUI.questLocal=function() safeStart("quests") end
    AuditUI.questMap=showQuestMap
    AuditUI.farmMap=showFarmMap
    AuditUI.questObjective=showObjective
    AuditUI.questGoal=saveQuestGoal
    AuditUI.questPins=toggleQuestPins
    AuditUI.Show(dashboardSnapshot,function() safeStart("full") end,force,function() if liveQueue then liveQueue:Clear() end;setTargets={};fullSetsPending=true;if liveSettings then liveSettings.enabled=false end;if running then fail("Cancelled by user") else say("No scan running") end end)
end
local function onLoaded(_,name)
    if name~=NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    ESOCharacterAudit_Data=type(ESOCharacterAudit_Data)=="table" and ESOCharacterAudit_Data or {schema=1,accounts={}}
    for _,fn in ipairs({"GetDisplayName","GetWorldName","GetCurrentCharacterId","GetTimeStamp","GetUnitName","GetAPIVersion","IsUnitInCombat"}) do
        local ok,why=publicOnly(fn); if not ok then say("Initialization refused: "..why); return end
    end
    root=ESOCharacterAudit_Data; root.accounts=root.accounts or {}; local account=GetDisplayName(); root.accounts[account]=root.accounts[account] or {}; local worlds=root.accounts[account]; local w=GetWorldName(); worlds[w]=worlds[w] or {characters={},storage={}}; world=worlds[w]; world.characters=world.characters or {}; world.storage=world.storage or {}; charId=tostring(GetCurrentCharacterId())
    AuditStorage.Migrate(world)
    world.shopping=world.shopping or {}; world.shopping[charId]=AuditShopping.Settings(world.shopping[charId])
    world.farming=world.farming or {}; world.farming[charId]=AuditFarming.Settings(world.farming[charId])
    -- Persist bounded UI events separately from scan results; no gameplay API added.
    world.uiDiagnostics=world.uiDiagnostics or {}; local uiLog=world.uiDiagnostics[charId] or {entries={}}; uiLog.version=VERSION; uiLog.entries=uiLog.entries or {}; world.uiDiagnostics[charId]=uiLog
    local function uiDiagnostic(kind,message)
        local entries=uiLog.entries
        if #entries>=200 then table.remove(entries,1) end
        entries[#entries+1]={kind=kind,message=tostring(message):sub(1,1500)}
    end
    AuditUI.SetLogger(uiDiagnostic)
    local reportedReads, reportedCount = {}, 0
    ECA.ReportReadFailure=function(name,err)
        local message=(tostring(name)..": "..tostring(err)):sub(1,1500)
        if reportedReads[message] or reportedCount>=200 then return end
        reportedReads[message]=true; reportedCount=reportedCount+1
        uiDiagnostic("read_error",message)
    end
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_OPEN_BANK,function(_,bagId) bankOpen=bagId==BAG_BANK;housingBag=isHousing(bagId) and bagId or nil;bankRevision=bankRevision+1 end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_CLOSE_BANK,function() bankOpen=false;housingBag=nil;bankRevision=bankRevision+1 end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_OPEN_GUILD_BANK,function() guildOpen=true; guildDataReady=false;bankRevision=bankRevision+1 end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_CLOSE_GUILD_BANK,function() guildOpen=false; guildDataReady=false;bankRevision=bankRevision+1 end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_GUILD_BANK_SELECTED,function() guildDataReady=false;bankRevision=bankRevision+1 end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_GUILD_BANK_DESELECTED,function() guildDataReady=false;bankRevision=bankRevision+1 end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_GUILD_BANK_ITEMS_READY,function() if guildOpen then guildDataReady=true end end)
    -- All automatic scans share one coalesced queue and one start-rate limit.
    -- Quest auto has a separate opt-in; it does not depend on inventory live settings.
    world.liveSettings=world.liveSettings or {};liveSettings=world.liveSettings[charId] or {enabled=true};world.liveSettings[charId]=liveSettings
    liveQueue=L.Queue(zo_callLater,function()
        if running then return false end
        local ok,combat=pcall(publicCall,"IsUnitInCombat",function() return IsUnitInCombat end,"player")
        return ok and combat==false
    end,function(mode)
        if mode=="queststatus" then
            local q=world.questNavigator and world.questNavigator[charId]
            if not q or not q.auto then return end
        end
        safeStart(mode,true)
    end,GetTimeStamp)
    local function queueQuestUpdate()
        local q=world.questNavigator and world.questNavigator[charId]
        if q and q.auto then liveQueue:Add("queststatus") end
    end
    for _,e in pairs({EVENT_PLAYER_ACTIVATED,EVENT_ZONE_CHANGED,EVENT_QUEST_ADDED,EVENT_QUEST_REMOVED,EVENT_QUEST_ADVANCED,EVENT_QUEST_COMPLETE}) do
        if type(e)=="number" then EVENT_MANAGER:RegisterForEvent(NAME.."QuestAuto",e,queueQuestUpdate) end
    end
    local function queue(mode) if liveSettings.enabled and AuditState.Valid(world.characters[charId]) then liveQueue:Add(mode,mode=="bank" or mode=="guild" or mode=="housing" or mode=="syncpack" or mode=="synclearnables") end end
    local function queueCache() if type(IIFA_DATABASE)=="table" then queue("storage") end end
    local function subscribe(event,suffix,fn) if type(event)=="number" then EVENT_MANAGER:RegisterForEvent(NAME.."Live"..suffix,event,fn) end end
    subscribe(EVENT_CURRENCY_UPDATE,"Wallet",function() queue("syncwallet") end)
    subscribe(EVENT_ITEM_SET_COLLECTION_UPDATED,"SetOne",function(_,id) if type(id)=="number" and id>0 then setTargets[id]=true else fullSetsPending=true end;queue("syncsets");queue("syncpack");queue("syncworn") end)
    subscribe(EVENT_ITEM_SET_COLLECTIONS_UPDATED,"Sets",function() if not next(setTargets) then fullSetsPending=true end;queue("syncsets");queue("syncpack");queue("syncworn") end)
    subscribe(EVENT_COLLECTIBLES_UNLOCK_STATE_CHANGED,"LearnableCollectibles",function() queue("syncpack");queue("synccollectibles") end)
    subscribe(EVENT_SMITHING_TRAIT_RESEARCH_STARTED,"TraitStart",function() queue("synctraits") end)
    subscribe(EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED,"TraitEnd",function() queue("synctraits") end)
    subscribe(EVENT_SMITHING_TRAIT_RESEARCH_CANCELED,"TraitCancel",function() queue("synctraits") end)
    subscribe(EVENT_CRAFTED_ABILITY_LOCK_STATE_CHANGED,"GrimoireKnowledge",function() queue("synclearnables") end)
    subscribe(EVENT_CRAFTED_ABILITY_SCRIPT_LOCK_STATE_CHANGED,"ScriptKnowledge",function() queue("synclearnables") end)
    subscribe(EVENT_RECIPE_LEARNED,"Recipes",function() queue("syncrecipes");queue("syncpack") end)
    subscribe(EVENT_STYLE_LEARNED,"Motifs",function() queue("syncmotifs");queue("syncpack") end)
    local function inventoryBank() bankRevision=bankRevision+1;queue("bank");queueCache() end
    local function inventoryHousing() bankRevision=bankRevision+1;queue("housing");queueCache() end
    local function inventoryFallback(_,bagId)
        if bagId==BAG_BACKPACK then queue("syncpack") elseif bagId==BAG_WORN then queue("syncworn") elseif bagId==BAG_VIRTUAL then queue("synccraft")
        elseif bagId==BAG_BANK or bagId==BAG_SUBSCRIBER_BANK then inventoryBank()
        elseif isHousing(bagId) then inventoryHousing() end
    end
    -- A separate registration per bag: multiple bag filters in one registration
    -- would not reliably express OR. Preserve all slot-update reasons (including
    -- quantity, equipment and stack changes), not only new items.
    local event=EVENT_INVENTORY_SINGLE_SLOT_UPDATE
    if type(event)=="number" then
        local registrations={}
        local function filtered()
            local added={}
            local function add(bagId,callback)
                if type(bagId)~="number" or added[bagId] then return end
                local id=NAME.."LiveInventoryBag"..bagId
                registrations[#registrations+1]=id
                if EVENT_MANAGER:RegisterForEvent(id,event,callback)==false then error("inventory registration failed") end
                if EVENT_MANAGER:AddFilterForEvent(id,event,REGISTER_FILTER_BAG_ID,bagId)==false then error("bag filter rejected") end
                added[bagId]=true
            end
            add(BAG_BACKPACK,function() queue("syncpack") end)
            add(BAG_WORN,function() queue("syncworn") end)
            add(BAG_VIRTUAL,function() queue("synccraft") end)
            add(BAG_BANK,inventoryBank)
            add(BAG_SUBSCRIBER_BANK,inventoryBank)
            for bagId in pairs(housingBags) do add(bagId,inventoryHousing) end
        end
        local ok,err=false,"native bag filter unavailable"
        if type(REGISTER_FILTER_BAG_ID)=="number" and type(EVENT_MANAGER.AddFilterForEvent)=="function" then
            ok,err=pcall(filtered)
        end
        if not ok or #registrations==0 then
            for _,id in ipairs(registrations) do EVENT_MANAGER:UnregisterForEvent(id,event) end
            subscribe(event,"Inventory",inventoryFallback)
            ECA.ReportReadFailure("Inventory event filter",err or "no bags registered")
        end
    end
    subscribe(EVENT_INVENTORY_FULL_UPDATE,"InventoryFull",function() queue("syncpack");queue("syncworn");queue("synccraft");if bankOpen then bankRevision=bankRevision+1;queue("bank") elseif housingBag then bankRevision=bankRevision+1;queue("housing") end end)
    subscribe(EVENT_ZONE_CHANGED,"Zone",function() if world.zoneExplorer and world.zoneExplorer[charId] then queue("zones") end end)
    subscribe(EVENT_SKILL_POINTS_CHANGED,"SkillPoints",function() if world.zoneExplorer and world.zoneExplorer[charId] then queue("zones") end end)
    subscribe(EVENT_QUEST_REMOVED,"QuestProgress",function() if world.zoneExplorer and world.zoneExplorer[charId] then queue("zones") end end)
    subscribe(EVENT_DISCOVERY_EXPERIENCE,"Discovery",function() if world.zoneExplorer and world.zoneExplorer[charId] then queue("zones") end end)
    subscribe(EVENT_OPEN_BANK,"BankOpen",function(_,b) if b==BAG_BANK then queue("bank") elseif isHousing(b) then queue("housing") end end)
    subscribe(EVENT_CLOSE_BANK,"BankClose",function() liveQueue:Remove("bank");liveQueue:Remove("housing");queueCache() end)
    subscribe(EVENT_GUILD_BANK_ITEMS_READY,"GuildReady",function() queue("guild");queueCache() end)
    subscribe(EVENT_CLOSE_GUILD_BANK,"GuildClose",function() liveQueue:Remove("guild");queueCache() end)
    local function guildChanged() bankRevision=bankRevision+1;queue("guild");queueCache() end
    subscribe(EVENT_GUILD_BANK_ITEM_ADDED,"GuildAdd",guildChanged)
    subscribe(EVENT_GUILD_BANK_ITEM_REMOVED,"GuildRemove",guildChanged)
    subscribe(EVENT_GUILD_BANK_UPDATED_QUANTITY,"GuildQty",guildChanged)
    local function zoneChanged() if world.zoneExplorer and world.zoneExplorer[charId] then queue("zones") end end
    subscribe(EVENT_SKYSHARDS_UPDATED,"Skyshards",zoneChanged)
    subscribe(EVENT_POI_DISCOVERED,"POIDiscovered",zoneChanged)
    subscribe(EVENT_POI_UPDATED,"POIUpdated",zoneChanged)
    subscribe(EVENT_OBJECTIVE_COMPLETED,"Objective",zoneChanged)
    subscribe(EVENT_QUEST_COMPLETE,"QuestComplete",zoneChanged)
    subscribe(EVENT_ACHIEVEMENT_AWARDED,"Achievement",zoneChanged)
    subscribe(EVENT_LORE_BOOK_LEARNED,"LoreBook",zoneChanged)
    subscribe(EVENT_LORE_BOOK_COLLECTION_LEARNED,"LoreCollection",zoneChanged)
    subscribe(EVENT_FAST_TRAVEL_NETWORK_UPDATED,"Wayshrine",zoneChanged)
    subscribe(EVENT_MULTIPLE_RECIPES_LEARNED,"RecipesMultiple",function() queue("syncrecipes");queue("syncpack") end)
    -- Initial activation: selective reads, no full scan.
    local activationDone=false
    subscribe(EVENT_PLAYER_ACTIVATED,"Activation",function() if activationDone then return end;activationDone=true;fullSetsPending=true;if type(EVENT_CURRENCY_UPDATE)=="number" then queue("syncwallet") end;queue("syncpack");queue("syncsets");queueCache();queue("syncrecipes");queue("syncmotifs");queue("syncworn");queue("synccraft");queue("synctraits");if not ((world.characters[charId] or {}).collectibles or {}).combinations then queue("synccollectibles") end;if world.zoneExplorer and world.zoneExplorer[charId] then queue("zones") end end)
    SLASH_COMMANDS["/eca"]=function(arg)
        local ok,err=pcall(function()
            arg=(arg or ""):lower():match("^%s*(.-)%s*$")
            if arg=="" or arg=="full" or arg=="scan" then safeStart("full")
            elseif arg=="refresh sets" then fullSetsPending=true;safeStart("syncsets")
            elseif arg=="refresh recipes" then safeStart("syncrecipes")
            elseif arg=="refresh motifs" then safeStart("syncmotifs")
            elseif arg=="refresh learnables" then safeStart("synclearnables")
            elseif arg=="refresh wallet" then safeStart("syncwallet")
            elseif arg=="refresh traits" then safeStart("synctraits")
            elseif arg=="refresh collectibles" then safeStart("synccollectibles")
            elseif arg=="refresh inventory" then for _,m in ipairs({"syncpack","syncworn","synccraft"}) do liveQueue:Add(m,m=="syncpack") end; say("Inventory refresh queued.")
            elseif arg=="live on" then liveSettings.enabled=true; if AuditState.Valid(world.characters[charId]) then liveQueue:Add("syncpack",true);if type(EVENT_CURRENCY_UPDATE)=="number" then liveQueue:Add("syncwallet") end end; world.storageRevision=(world.storageRevision or 0)+1; say("Live refresh enabled.")
            elseif arg=="live off" then liveSettings.enabled=false;for i=#liveQueue.items,1,-1 do local m=liveQueue.items[i];if m~="queststatus" then liveQueue:Remove(m) end end;setTargets={};fullSetsPending=true;world.storageRevision=(world.storageRevision or 0)+1;if running and diagnostic and (isSync(diagnostic.mode) or diagnostic.mode=="zones" or diagnostic.automatic and diagnostic.mode~="queststatus") then fail("Cancelled by user") end;say("Live refresh disabled.")
            elseif arg=="zones" then safeStart("zones")
            elseif arg=="quests" or arg=="quests all" then safeStart("questall")
            elseif arg=="quests pins" then toggleQuestPins()
            elseif arg=="quests pins off" then toggleQuestPins(nil,true)
            elseif arg=="quests map" then safeStart("quests")
            elseif arg=="quests refresh" then safeStart("queststatus")
            elseif arg=="quests auto on" or arg=="quests auto off" then
                world.questNavigator=world.questNavigator or {}; local c=world.questNavigator[charId] or {maps={}}; world.questNavigator[charId]=c; c.auto=arg=="quests auto on"; liveQueue:Remove("queststatus");if not c.auto and running and diagnostic and diagnostic.mode=="queststatus" and diagnostic.automatic then fail("Cancelled by user") end; world.storageRevision=(world.storageRevision or 0)+1; say("Quest auto refresh: "..tostring(c.auto)); if c.auto then queueQuestUpdate() end
            elseif arg=="stop" then liveSettings.enabled=false;liveQueue:Clear();setTargets={};fullSetsPending=true; if running then fail("Cancelled by user") else say("No scan running") end
            elseif arg=="launcher on" then AuditQuickAccess.SetEnabled(true)
            elseif arg=="launcher off" then AuditQuickAccess.SetEnabled(false)
            elseif arg=="launcher reset" then AuditQuickAccess.Reset()
            elseif arg=="ui" then showDashboard()
            elseif arg=="hide" then AuditUI.Close()
            elseif arg=="status" or arg=="errors" then
                say("V"..VERSION.." ready; running="..tostring(running).."; stage="..stage);say("Live refresh: "..tostring(liveSettings.enabled).."; queued: "..#liveQueue.items)
                local ds=world and world.diagnostics and world.diagnostics[charId]; local last=diagnostic or (ds and ds.full)
                if last then say("Last scan: "..tostring(last.status).."; section errors: "..tostring(last.sectionErrorCount or "pending")..(last.retainedPrevious and "; previous snapshot retained" or "").."; see SavedVariables/ESOCharacterAudit.lua") end
            elseif arg:match("^tab ") then showDashboard(true); if not AuditUI.Select(arg:sub(5)) then say("Unknown tab") end
            elseif arg=="bank" or arg=="guild" or arg=="storage" or arg=="housing" then safeStart(arg)
            else say("/eca scan | /eca stop | /eca ui | /eca status | /eca tab Goals | /eca quests | /eca quests map | /eca quests refresh | /eca hide | /eca bank | /eca guild | /eca housing | /eca storage | /eca refresh sets | /eca refresh recipes | /eca refresh motifs | /eca refresh inventory | /eca refresh learnables | /eca refresh wallet | /eca refresh traits | /eca refresh collectibles | /eca live on/off") end
        end); if not ok then say("V8 command error: "..tostring(err)) end
    end
    -- Quick Access is optional: a UI initialization failure cannot break the scanner or slash commands.
    world.quickAccess=type(world.quickAccess)=="table" and world.quickAccess or {}
    local quickOK,quickError=pcall(function()
        AuditQuickAccess.Init(world.quickAccess,{
            dashboard=function() showDashboard() end,
            goals=function() showDashboard(true);AuditUI.Select("Goals") end,
            quests=function() showDashboard(true);AuditUI.Select("Quests") end,
            zone=function() showDashboard(true);AuditUI.OpenQuestView("questZone") end,
            saved=function() showDashboard(true);AuditUI.OpenQuestView("questSaved") end,
            scan=function() safeStart("full") end
        },function()
            local ok,value=pcall(publicCall,"IsUnitInCombat",function() return IsUnitInCombat end,"player");return ok and value==false
        end,uiDiagnostic)
    end)
    if not quickOK then say("Quick Access unavailable: "..tostring(quickError));uiDiagnostic("launcher_error",quickError) end
end
EVENT_MANAGER:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,onLoaded)
