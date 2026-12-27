-- 分类依据：PC 插件清单的名称与用途、ESOUI 主分类及作者说明。
-- 按内部名精确匹配，忽略大小写。兼用工具归通用，依赖库由游戏接口识别。
-- 每一项只提供初始建议，实际配置由玩家决定。
local catalog = {}
AddonProfilesCN.catalog = catalog

local function add(group, reason, ...)
    for i = 1, select("#", ...) do
        local name = select(i, ...)
        catalog[string.lower(name)] = { group = group, reason = reason }
    end
end

-- 采集与制造
add("life", "记录和显示资源点", "HarvestMap")
add("life", "分区采集数据", "HarvestMapAD", "HarvestMapDC", "HarvestMapEP",
    "HarvestMapDLC", "HarvestMapNF")
add("life", "规划采集路线", "HarvestRoute")
add("life", "定位调查报告和藏宝图", "LostTreasure")
add("life", "查看采集调查信息", "LFSurveyInfo")
add("life", "标记钓点和鱼获", "VotansFisherman")
add("life", "批量处理鱼获", "VotansFishFillet")
add("life", "追踪研究、样式和配方", "CraftStoreFixedAndImproved")
add("life", "追踪已学配方和样式", "CharacterKnowledge")
add("life", "查找可研究的装备", "ResearchAssistant")
add("life", "查看特性研究进度", "ResearchTimer", "AIResearchGrid", "TraitBuddy",
    "TraitResearchPro", "CraftResearchTimer", "ResearchTracker", "ResearchBuddy")
add("life", "安排特性研究", "AutoResearch", "LeoTrainer")
add("life", "制作每日委托", "DolgubonsLazyWritCreator", "LT_SimpleDailyCraft")
add("life", "日常和大师委托", "SimpleDailyCraft")
add("life", "核算和制作大师委托", "WritWorthy")
add("life", "完成炼金委托", "DailyAlchemy")
add("life", "完成烹饪委托", "DailyProvisioning")
add("life", "查找并制作药剂", "PotionMaker", "ArdysAlchemicalAssistant", "LFAlchemist")
add("life", "学习炼金材料特性", "AlchemyTrainer")
add("life", "烹饪配方和收藏", "VotansImprovedProvisioner", "LFProvisioner", "CookingFavoriteFoods")
add("life", "附魔制作和收藏", "LFRuneCrafter", "EnchantingFavoriteGlyphs")
add("life", "选择制作样式", "ArchCraftingStyle")
add("life", "制作套装装备", "DolgubonsLazySetCrafter")
add("life", "装备制作辅助", "LFGearCrafter")
add("life", "分解装备和精炼材料", "PersonalAssistantWorker")
add("life", "批量分解装备", "MassDeconstructor", "LFDeconstructor")
add("life", "批量精炼材料", "AutoRefine")

-- PVE 副本、试炼与机制
add("pve", "副本匹配和排队", "BetterDungeonFinder", "DungeonQueueMemory", "SortedDungeons")
add("pve", "地下城任务进度", "DungeonQuestReminder", "DungeonQuestTracker")
add("pve", "地下城和试炼成就", "PithkaAchievementTracker")
add("pve", "副本机制预警", "CombatAlerts", "CrutchAlerts", "CrutchAlertsExtensions")
add("pve", "试炼机制提醒", "RaidNotifier", "RaidNotifierZHPatch", "MidTrialMechs")
add("pve", "副本机制攻略", "DungeonMechsCodex", "ESODungeonGuide", "TTDungeon")
add("pve", "试炼攻略和站位", "TextTrialsGuide", "TrialPositions", "KecajTrialIcons")
add("pve", "试炼分段计时", "TamrielSplits")
add("pve", "试炼招募检索", "TrialFinderScanner")
add("pve", "骨笼试炼机制", "AsquartOsseinCageHelper", "OsseinCageHelper")
add("pve", "云栖城试炼机制", "HowToCloudrest", "CloudrestMiniHelper",
    "BSCs-CloudrestFlareHelper", "ZMajaTimer")
add("pve", "LC 试炼机制", "LucentCitadelHelper", "LucentCitadel", "DDSpejl")
add("pve", "恐帆礁石试炼机制", "QcellDreadsailReefHelper", "QcellDreadsailReefHelperLanguageOverride")
add("pve", "石林试炼机制", "QcellRockgroveHelper", "ExoYsRockgroover", "PerfectRockgrove")
add("pve", "理智边缘试炼机制", "SanitysEdgeHelper")
add("pve", "庇护圣所试炼机制", "AsylumNotifier", "AsylumTracker", "AsylumPriorityTarget")
add("pve", "制造大厅试炼机制", "HOFSwapNotifier")
add("pve", "太阳尖顶试炼机制", "HowToSunspire", "LokkestiizAtronachTimer")
add("pve", "凯恩之盾试炼机制", "BSCs-HowToKynesAegis", "HowToKyne")
add("pve", "珊瑚鹫巢副本机制", "PandaloresCoralAerieCompanion")

-- PVP 联盟战争、帝都、战场和决斗
add("pvp", "联盟战争态势", "CyrHUD", "CyrodiilAlert", "Cyrotivity", "sidWarTools")
add("pvp", "攻城和要塞状态", "SiegedKeeps", "KeepStatus", "KeepTracker", "EyeOnKeep",
    "KeepDoor", "PvDoor", "NineResourcez")
add("pvp", "攻城视角切换", "SiegeCameraToggle")
add("pvp", "战役积分和奖励", "CyrodiilScoreViewer", "CampaignRewardTracker")
add("pvp", "战役排队状态", "CyroQueueStatus")
add("pvp", "战役和联盟排名", "BSCs-AllianceRanking", "PvPRanks", "FCOGuildCampaign")
add("pvp", "追踪联盟点数", "APCounter", "APMeter", "AllAP")
add("pvp", "帝都石数量提醒", "TVCounter", "TelvarSaver")
add("pvp", "战区任务管理", "CyrodiilMissionShare", "CyroQuestManager")
add("pvp", "战区地图水井", "CyrodiilAyleidWells")
add("pvp", "战区聊天和队伍", "CyroChat", "CyroGroup", "CyroLeader", "RdKGroupTool")
add("pvp", "战区快捷栏", "CyroQuickslots")
add("pvp", "玩家对战提示", "PvpAlerts", "GankProbability", "PvPSkillTracker", "LethalPVPInsights")
add("pvp", "玩家对战统计", "PvPMeter", "KillCounter", "Killz")
add("pvp", "玩家击杀播报", "CustomKillFeed", "GroupKillFeed", "FunKillFeed",
    "YudosKillFeed", "CustomKillSound")
add("pvp", "玩家对战辅助", "PVPTools", "PvPQoL", "PvPFPS2018", "ExperimentalDummyPvp")
add("pvp", "战场排队和模式", "MiatsBattegroundsQueue", "BattlegroundModeSaver", "RequestDM")
add("pvp", "战场统计和计分板", "BetterScoreboard", "MiraclesBetterScoreboard", "Battleboard", "bgmeter")
add("pvp", "战场提示和奖励", "BattlegroundCoffers", "BGHelper", "BetterBGSounds",
    "SchrodisBattlegroundTools")
add("pvp", "决斗和玩家竞技", "JensenRankedDuels", "Arena", "KingOfTheKill")

-- 通用：界面、地图、战斗统计、换装、交易与日常管理
add("common", "综合界面", "AUI", "BanditsUserInterface", "LuiExtended", "PerfectPixel")
add("common", "界面信息栏", "InfoPanel")
add("common", "插件中文翻译", "Babel")
add("common", "聊天窗口增强", "pChat")
add("common", "小地图", "VotansMiniMap")
add("common", "地图和罗盘标记", "MapPins", "Destinations")
add("common", "标记书籍位置", "LoreBooks")
add("common", "标记天空碎片", "SkyShards")
add("common", "地图任务标记", "QuestMap")
add("common", "任务完成记录", "JournalQuestLog")
add("common", "队友和公会传送", "BeamMeUp")
add("common", "战斗记录和统计", "CombatMetrics", "ArcSimStats")
add("common", "循环和轻击统计", "ArcBarProbe")
add("common", "攻击和施法节奏", "CombatMetronome")
add("common", "协同技能管理", "BSCs-AdvancedSynergy")
add("common", "追踪奥术师魔核", "CruxCounter")
add("common", "动作栏和技能计时", "FancyActionBar+")
add("common", "增益和减益计时", "Srendarr")
add("common", "团队战斗数据共享", "HodorReflexes", "ArtaeumGroupTool")
add("common", "队员和团队图标", "OdySupportIcons")
add("common", "换装和技能切换", "AlphaGear", "WizardsWardrobe")
add("common", "角色属性和配装", "SuperStar")
add("common", "套装和收藏查询", "ItemBrowser")
add("common", "技能点统计", "USPF", "SpentSkillPoints")
add("common", "多角色日常进度", "WPamA")
add("common", "背包物品分类", "AutoCategory")
add("common", "跨角色库存查询", "IIfA")
add("common", "自动拾取规则", "MuchSmarterAutoLoot")
add("common", "公会商店搜索", "AwesomeGuildStore")
add("common", "销售记录和估价", "MasterMerchant")
add("common", "公会市场价格", "TamrielTradeCentre")
add("common", "公会捐款统计", "ITTsDonationBot")
add("common", "公会成员管理", "ITTsRosterBot")
add("common", "个人助手主模块", "PersonalAssistant")
add("common", "银行存取规则", "PersonalAssistantBanking")
add("common", "消耗品和毒药管理", "PersonalAssistantConsume")
add("common", "个人助手插件联动", "PersonalAssistantIntegration")
add("common", "标记和出售杂物", "PersonalAssistantJunk")
add("common", "拾取和空间提醒", "PersonalAssistantLoot")
add("common", "装备修理和武器充能", "PersonalAssistantRepair")

-- 其他 ESOUI 分类中的玩法插件，包含对应功能的扩展和翻译补丁。
add("life", "制作台定位和访问", "CraftingStations", "VotansCraftingQuickAccess")
add("life", "制作配装提醒", "CraftingBuildAlert")
add("life", "制造经验与进度", "CraftingExperience", "CrafterTrackerAddon")
add("life", "材料用量和成本", "TinydogsCraftingCalculator", "CraftCostCalculator")
add("life", "查询能否制作", "CanICraftThis")
add("life", "批量制作辅助", "VotansImprovedMulticraft")
add("life", "家具制作辅助", "QualityFurnitureCrafter")
add("life", "套装重构辅助", "TransmuteSetCrafter")
add("life", "附魔补货队列", "LazyEnchantingRestockQueue")
add("life", "制作资格认证", "LazyCraftingCertification")
add("life", "追踪装备特性研究", "HarvensResearchTimers", "ResearchCraft", "TraitCraft")
add("life", "保留待研究的装备", "KeepOne4Research", "NoResearchDupes")
add("life", "使用研究卷轴", "AutoResearchScrolls")
add("life", "分解物品筛选", "DeconJunkMarker", "DeconstructionAssistant")
add("life", "批量分解物品", "DecraftAll", "DeconSelectAll")
add("life", "分解收益统计", "DeconStats")
add("life", "材料精炼统计", "RefinementTracker")
add("life", "炼金材料和药效", "AlchemyTooltips", "AlchemyUnknown", "BanditsAlchemyHelper",
    "LazyAlchemyLearner")
add("life", "炼金制作数量", "AlchemyQuantityInput")
add("life", "收藏炼金配方", "AlchemyFavoritePotions")
add("life", "烹饪配方查询", "SousChef", "CookeryWiz", "MasterRecipeList", "ProvisioningWatcher")
add("life", "按等级排列食谱", "ProvisioningStationSortByLevel")
add("life", "制作委托辅助", "CraftingWritAssistant", "AutoWrit", "Writcraft", "WritHelper")
add("life", "调整委托任务标记", "HonestWrits")
add("life", "接取和衔接委托", "WritGrabber", "queueNextWrit", "AutoAcceptNextWrit")
add("life", "委托进度和提醒", "PXWritStatus", "BuddysWritStatus", "CraftingDailyNotification")
add("life", "提前制作委托物品", "LazierWritPrecrafter", "CarosPreCrafter")
add("life", "确认大师委托", "ConfirmMasterWrit")
add("life", "大师委托管理", "MasterWritsCompanion", "MasterWritInventoryMarker", "WritFolioInspector")
add("life", "制作委托筛选", "merCraftingWritFilters")
add("life", "委托样式和价格", "WritStylePrice", "Writ2Style", "RecipePriceForWritWorthy")
add("life", "制作委托翻译", "DailyAlchemyKRPatch", "DailyProvisioningKRPatch",
    "DolgubonsLazyWritCreatorZHPatch", "DolgubonsLazyWritCreatorRUPatch")
add("life", "制作助手翻译", "CraftStoreFixedAndImprovedKRPatch")
add("life", "制作助手标记扩展", "CarosCraftStoreMarkerExtension")
add("life", "资源点地图标记", "HarvestPins")
add("life", "采集地图翻译", "GoA_HarvestMapUAPatch")
add("life", "统计采集收获", "UnDeadHarvest", "DolgubonsLazyFarming")
add("life", "拾取制作材料", "CraftAutoLoot", "AutoLootCraftingMaterials")
add("life", "追踪资源调查报告", "SurveyTheWorld", "SurveyZoneList", "SurveySidekick")
add("life", "调查报告和委托计数", "SurveyAndWritCountWarnings")
add("life", "调查报告银行存取", "WinterQueensSurveyBanker")
add("life", "调查点刷新辅助", "QuickMarker", "SurveyResetMarker", "SurveyResetter")
add("life", "查看调查报告", "QuickSurveyOpener")
add("life", "传送到调查区域", "SurveyMapTeleport")
add("life", "钓鱼状态和上钩提示", "FishingVibration", "FishingStateMachine", "FishingSound",
    "ProvisionsChalutier", "FishBreak", "FishAlert")

add("pve", "地下城进度和历史", "DungeonTracker", "DungeonHistory")
add("pve", "地下城攻略和提示", "DungeonHelper", "DungeonStrats")
add("pve", "公共地下城首领", "DungeonChampions")
add("pve", "地下城匹配工具", "NearDualDungeonFinder", "ZaiDFTools", "DungeonFinderPlus")
add("pve", "地下城排序和轮换", "DungeonSorter", "FavoriteDungeonRotation")
add("pve", "随机地下城计时", "RandomDungeonTimer", "RandomDungeonTimerCountdown")
add("pve", "地下城誓约标记", "PledgeHighlights")
add("pve", "地下城传送", "DungeonTravel")
add("pve", "地下城专用换装", "WizardsWardrobeDungeons")
add("pve", "地下城套装进度", "DungeonSetTracker")
add("pve", "地下城评分和记录", "DungeonScores", "DungeonScoresRecords")
add("pve", "云栖城试炼机制", "OpenGlaza", "DontPortalTwice", "CloudrestPortalSafe")
add("pve", "石林试炼机制", "OneMorRockgrove")
add("pve", "试炼完成次数", "TrialCompletionCount")
add("pve", "试炼战斗辅助", "SamisTrialHelper")
add("pve", "试炼传送", "TrialTeleport")
add("pve", "试炼机制图标联动", "OSICrutchBridge")
add("pve", "副本机制预警翻译", "CrutchAlerts-KR-Minion")

add("pvp", "移动战场界面", "BattlegroundHudMover")
add("pvp", "玩家对战界面", "ImprovedPvPUI")
add("pvp", "战区地图标签", "CyrodiilMapLabels")
add("pvp", "决斗表现统计", "PvP-erformance")
add("pvp", "对战银行管理", "ShosPvPBanker")

local A=AddonProfilesCN
A.reasonEnglish = {
    -- 采集与制造
    ["记录和显示资源点"] = "Resource node map",
    ["分区采集数据"] = "Regional node data",
    ["规划采集路线"] = "Harvest routes",
    ["定位调查报告和藏宝图"] = "Surveys & treasure",
    ["查看采集调查信息"] = "Survey details",
    ["标记钓点和鱼获"] = "Fishing map & log",
    ["批量处理鱼获"] = "Fillet fish in bulk",
    ["追踪研究、样式和配方"] = "Crafting knowledge",
    ["追踪已学配方和样式"] = "Recipes & motifs",
    ["查找可研究的装备"] = "Find research gear",
    ["查看特性研究进度"] = "Research progress",
    ["安排特性研究"] = "Plan trait research",
    ["制作每日委托"] = "Craft daily writs",
    ["日常和大师委托"] = "Daily & master writs",
    ["核算和制作大师委托"] = "Master writ costs",
    ["完成炼金委托"] = "Alchemy writs",
    ["完成烹饪委托"] = "Provisioning writs",
    ["查找并制作药剂"] = "Find & brew potions",
    ["学习炼金材料特性"] = "Learn reagent traits",
    ["烹饪配方和收藏"] = "Favorite recipes",
    ["附魔制作和收藏"] = "Favorite glyphs",
    ["选择制作样式"] = "Crafting styles",
    ["制作套装装备"] = "Craft set gear",
    ["装备制作辅助"] = "Gear crafting",
    ["分解装备和精炼材料"] = "Deconstruct & refine",
    ["批量分解装备"] = "Bulk gear decon",
    ["批量精炼材料"] = "Bulk refining",

    -- 地下城与试炼
    ["副本匹配和排队"] = "Dungeon queues",
    ["地下城任务进度"] = "Dungeon quests",
    ["地下城和试炼成就"] = "PvE achievements",
    ["副本机制预警"] = "Mechanic alerts",
    ["试炼机制提醒"] = "Trial alerts",
    ["副本机制攻略"] = "Dungeon guides",
    ["试炼攻略和站位"] = "Trial tactics",
    ["试炼分段计时"] = "Trial split times",
    ["试炼招募检索"] = "Find trial groups",
    ["骨笼试炼机制"] = "Ossein Cage alerts",
    ["云栖城试炼机制"] = "Cloudrest alerts",
    ["LC 试炼机制"] = "Lucent Citadel alerts",
    ["恐帆礁石试炼机制"] = "Dreadsail Reef alerts",
    ["石林试炼机制"] = "Rockgrove alerts",
    ["理智边缘试炼机制"] = "Sanity's Edge alerts",
    ["庇护圣所试炼机制"] = "Asylum alerts",
    ["制造大厅试炼机制"] = "HoF alerts",
    ["太阳尖顶试炼机制"] = "Sunspire alerts",
    ["凯恩之盾试炼机制"] = "Kyne's Aegis alerts",
    ["珊瑚鹫巢副本机制"] = "Coral Aerie alerts",

    -- 玩家对战
    ["联盟战争态势"] = "Alliance War status",
    ["攻城和要塞状态"] = "Keep & siege status",
    ["攻城视角切换"] = "Siege camera",
    ["战役积分和奖励"] = "Scores & rewards",
    ["战役排队状态"] = "Campaign queue",
    ["战役和联盟排名"] = "Campaign rankings",
    ["追踪联盟点数"] = "Alliance Points",
    ["帝都石数量提醒"] = "Tel Var alerts",
    ["战区任务管理"] = "Cyrodiil quests",
    ["战区地图水井"] = "Ayleid well pins",
    ["战区聊天和队伍"] = "Cyrodiil group chat",
    ["战区快捷栏"] = "Cyrodiil quickslots",
    ["玩家对战提示"] = "PvP alerts",
    ["玩家对战统计"] = "PvP stats",
    ["玩家击杀播报"] = "PvP kill feed",
    ["玩家对战辅助"] = "PvP tools",
    ["战场排队和模式"] = "BG modes & queues",
    ["战场统计和计分板"] = "BG scoreboards",
    ["战场提示和奖励"] = "BG alerts & rewards",
    ["决斗和玩家竞技"] = "Duels & arenas",

    -- 通用
    ["综合界面"] = "UI overhaul",
    ["界面信息栏"] = "Info bar",
    ["插件中文翻译"] = "Chinese translation",
    ["聊天窗口增强"] = "Chat tools",
    ["小地图"] = "Minimap",
    ["地图和罗盘标记"] = "Map & compass pins",
    ["标记书籍位置"] = "Lorebook pins",
    ["标记天空碎片"] = "Skyshard pins",
    ["地图任务标记"] = "Quest pins",
    ["任务完成记录"] = "Quest history",
    ["队友和公会传送"] = "Travel to players",
    ["战斗记录和统计"] = "Combat logs & stats",
    ["循环和轻击统计"] = "Weaving stats",
    ["攻击和施法节奏"] = "Attack timing",
    ["协同技能管理"] = "Synergy controls",
    ["追踪奥术师魔核"] = "Crux tracker",
    ["动作栏和技能计时"] = "Action bar timers",
    ["增益和减益计时"] = "Buff & debuff timers",
    ["团队战斗数据共享"] = "Share combat stats",
    ["队员和团队图标"] = "Group icons",
    ["换装和技能切换"] = "Gear & skill swaps",
    ["角色属性和配装"] = "Stats & builds",
    ["套装和收藏查询"] = "Set collections",
    ["技能点统计"] = "Skill point tracker",
    ["多角色日常进度"] = "Dailies across alts",
    ["背包物品分类"] = "Inventory categories",
    ["跨角色库存查询"] = "Account inventory",
    ["自动拾取规则"] = "Auto-loot rules",
    ["公会商店搜索"] = "Guild store search",
    ["销售记录和估价"] = "Sales & prices",
    ["公会市场价格"] = "Guild trader prices",
    ["公会捐款统计"] = "Guild donations",
    ["公会成员管理"] = "Guild roster",
    ["个人助手主模块"] = "Personal Assistant",
    ["银行存取规则"] = "Banking rules",
    ["消耗品和毒药管理"] = "Potions & poisons",
    ["个人助手插件联动"] = "PA integration",
    ["标记和出售杂物"] = "Mark & sell junk",
    ["拾取和空间提醒"] = "Loot & bag alerts",
    ["装备修理和武器充能"] = "Repair & recharge",

    -- 其他采集与制造工具
    ["制作台定位和访问"] = "Crafting stations",
    ["制作配装提醒"] = "Crafting build alerts",
    ["制造经验与进度"] = "Crafting XP",
    ["材料用量和成本"] = "Material costs",
    ["查询能否制作"] = "Check craftability",
    ["批量制作辅助"] = "Bulk crafting",
    ["家具制作辅助"] = "Furniture crafting",
    ["套装重构辅助"] = "Set reconstruction",
    ["附魔补货队列"] = "Glyph restocking",
    ["制作资格认证"] = "Writ certification",
    ["追踪装备特性研究"] = "Trait research",
    ["保留待研究的装备"] = "Save research gear",
    ["使用研究卷轴"] = "Research scrolls",
    ["分解物品筛选"] = "Decon filters",
    ["批量分解物品"] = "Bulk deconstruction",
    ["分解收益统计"] = "Decon yields",
    ["材料精炼统计"] = "Refining stats",
    ["炼金材料和药效"] = "Reagent effects",
    ["炼金制作数量"] = "Potion quantities",
    ["收藏炼金配方"] = "Favorite potions",
    ["烹饪配方查询"] = "Recipe lookup",
    ["按等级排列食谱"] = "Recipes by level",
    ["制作委托辅助"] = "Crafting writs",
    ["调整委托任务标记"] = "Writ quest markers",
    ["接取和衔接委托"] = "Accept writs",
    ["委托进度和提醒"] = "Writ reminders",
    ["提前制作委托物品"] = "Precraft writs",
    ["确认大师委托"] = "Confirm master writs",
    ["大师委托管理"] = "Master writs",
    ["制作委托筛选"] = "Writ filters",
    ["委托样式和价格"] = "Writ styles & costs",
    ["制作委托翻译"] = "Writ translations",
    ["制作助手翻译"] = "CraftStore locale",
    ["制作助手标记扩展"] = "CraftStore markers",
    ["资源点地图标记"] = "Resource pins",
    ["采集地图翻译"] = "HarvestMap locale",
    ["统计采集收获"] = "Harvest stats",
    ["拾取制作材料"] = "Loot crafting mats",
    ["追踪资源调查报告"] = "Survey tracker",
    ["调查报告和委托计数"] = "Survey & writ counts",
    ["调查报告银行存取"] = "Bank surveys",
    ["调查点刷新辅助"] = "Reset survey nodes",
    ["查看调查报告"] = "View surveys",
    ["传送到调查区域"] = "Travel to surveys",
    ["钓鱼状态和上钩提示"] = "Fishing bite alerts",

    -- 其他地下城与试炼工具
    ["地下城进度和历史"] = "Dungeon history",
    ["地下城攻略和提示"] = "Dungeon tips",
    ["公共地下城首领"] = "Dungeon boss pins",
    ["地下城匹配工具"] = "Dungeon finder",
    ["地下城排序和轮换"] = "Dungeon rotation",
    ["随机地下城计时"] = "Random run timer",
    ["地下城誓约标记"] = "Pledge markers",
    ["地下城传送"] = "Dungeon travel",
    ["地下城专用换装"] = "Dungeon loadouts",
    ["地下城套装进度"] = "Dungeon set tracker",
    ["地下城评分和记录"] = "Dungeon scores",
    ["试炼完成次数"] = "Trial clear count",
    ["试炼战斗辅助"] = "Trial combat tips",
    ["试炼传送"] = "Trial travel",
    ["试炼机制图标联动"] = "Trial icon support",
    ["副本机制预警翻译"] = "Alert translations",

    -- 其他玩家对战工具
    ["移动战场界面"] = "Move BG interface",
    ["玩家对战界面"] = "PvP interface",
    ["战区地图标签"] = "Cyrodiil map labels",
    ["决斗表现统计"] = "Duel stats",
    ["对战银行管理"] = "PvP banking",

    -- 在线目录的分类说明
    ["用途不明确或多种玩法共用"] = "Unclear or mixed",
    ["名称指向采集或制作"] = "Likely crafting",
    ["名称指向地下城或试炼"] = "Likely PvE",
    ["同名插件的用途不一致"] = "Ambiguous name",
    ["制作分类与名称相符"] = "Crafting category",
    ["玩家对战分类与名称相符"] = "PvP category",
    ["团队副本分类与名称相符"] = "Group PvE category",
    ["名称指向玩家对战或战场"] = "Likely PvP",
}

-- Explanations belong to the add-on, even if someone files it under a
-- different category. An online category guess is never a description.
local descriptions,overrides={},{}
local function purpose(key,zh,en) descriptions[key]={zh=zh,en=en} end
local function specific(name,zh,en) overrides[name:lower()]={zh=zh,en=en} end
function A.describe(e)
    local known=catalog[e.id]
    local text=overrides[e.id] or (known and descriptions[known.reason])
    if text and text[A.lang] then return text[A.lang],"catalog" end
    local original=e.description
    if original and original~="" and original~=e.name and original~=e.title then return original,"author" end
    return A.T("暂时没有这个插件的用途说明。","No description is available for this add-on yet."),"none"
end

purpose("综合界面", "调整游戏界面的布局和信息显示方式，方便查看常用信息。", "Changes the layout of the game interface to keep frequently used information in view.")
purpose("界面信息栏", "将常用的游戏信息集中显示在屏幕上的一条信息栏里。", "Displays frequently used game information in a single on-screen bar.")
purpose("插件中文翻译", "为支持的插件提供中文翻译，方便阅读界面和设置选项。", "Provides Chinese translations for the menus and settings of supported add-ons.")
purpose("聊天窗口增强", "调整聊天窗口里消息的显示格式，方便阅读对话。", "Changes how messages appear in the chat window to make conversations easier to follow.")
purpose("小地图", "在屏幕上显示附近区域的小地图，赶路时不用反复打开大地图。", "Shows a small map of your surroundings so you can navigate without opening the world map.")
purpose("地图和罗盘标记", "在地图和罗盘上标出值得探索的地点，方便途中辨认方向。", "Marks points of interest on the map and compass to help you find your way.")
purpose("标记书籍位置", "在地图上标出沙利多藏书和其他可收集书籍的位置。", "Marks books from Shalidor's Library and other lore collections on the map.")
purpose("标记天空碎片", "在世界地图、罗盘和地下城中标出天空碎片的位置。", "Marks skyshards on the world map and compass, including those inside delves and dungeons.")
purpose("地图任务标记", "在世界地图上标出任务发布者的位置，方便找到接任务的地方。", "Marks quest givers on the world map so you can see where to start a quest.")
purpose("任务完成记录", "在日志中列出已完成、未完成和可能错过的任务。", "Lists completed, unfinished and missable quests in your journal.")
purpose("队友和公会传送", "通过可传送的好友、公会成员或队友，免费前往他们所在的区域。", "Lets you travel for free to available friends, guildmates or group members.")
purpose("战斗记录和统计", "记录战斗数据，便于战后回顾自己的表现。", "Records combat statistics so you can review your performance after a fight.")
purpose("循环和轻击统计", "记录死灵法师和奥术师的技能循环，统计技能之间穿插的轻击次数。", "Tracks Necromancer and Arcanist rotations so you can check how often you weave light attacks between skills.")
purpose("攻击和施法节奏", "用计时条显示重击、技能冷却和施法进度，帮助把握下次出手的时机。", "Shows heavy attacks, cooldowns and cast times on one bar so you can time your next action.")
purpose("协同技能管理", "可屏蔽或追踪指定的协同技能，并设置多个协同同时出现时的优先顺序。", "Lets you block or track specific synergies and choose which ones take priority.")
purpose("追踪奥术师魔核", "显示奥术师当前的魔核数量，方便判断何时使用消耗魔核的技能。", "Shows your Arcanist's current Crux count so you can decide when to spend it.")
purpose("动作栏和技能计时", "在动作栏上显示技能计时，方便判断何时再次施放。", "Displays timers on the action bar so you can see when to recast a skill.")
purpose("增益和减益计时", "显示自己和其他角色身上增益与减益效果的剩余时间。", "Shows the time remaining on buffs and debuffs affecting you and others.")
purpose("团队战斗数据共享", "在队员之间共享战斗数据，方便了解团队的战斗表现。", "Shares combat statistics with group members so you can review the group's performance.")
purpose("队员和团队图标", "用图标标记队员，方便在战斗中辨认和寻找队友。", "Marks group members with icons so you can spot teammates during a fight.")
purpose("换装和技能切换", "保存多套装备和技能组合，按需要切换整套配装。", "Saves gear and skill combinations so you can switch between builds.")
purpose("角色属性和配装", "把当前配装和角色属性放在一起，方便检查配装效果。", "Shows your build and character stats together so you can check your current setup.")
purpose("套装和收藏查询", "浏览游戏中的装备套装，查看每套装备的收藏进度。", "Lets you browse item sets and check how much of each set you have collected.")
purpose("技能点统计", "汇总角色的技能点信息，方便规划技能分配。", "Summarizes your character's skill points to help you plan where to spend them.")
purpose("多角色日常进度", "汇总多个角色的日常进度，看看今天还有哪些任务没做完。", "Tracks daily activities across characters so you can see who still has tasks left today.")
purpose("背包物品分类", "将背包物品按类别分组，方便查找和整理物品。", "Groups inventory items by category so you can find what you need in your bags.")
purpose("跨角色库存查询", "查询物品存在哪个角色身上，找东西时不用逐个切换角色。", "Shows which character holds an item so you can find it without logging into each character.")
purpose("自动拾取规则", "按你设置的规则决定哪些物品会自动拾取。", "Uses your loot rules to decide which items to pick up automatically.")
purpose("公会商店搜索", "在公会商店中搜索在售物品，方便查找想买的装备或材料。", "Helps you search guild store listings for the gear or materials you want to buy.")
purpose("销售记录和估价", "查看公会的历史成交记录，参考实际成交价给自己的商品定价。", "Shows what items sold for in your guilds to help you set your own asking prices.")
purpose("公会市场价格", "显示公会商人处的物品报价，方便买卖前比较市场价格。", "Shows guild trader listing prices to help you compare offers before buying or selling.")
purpose("公会捐款统计", "记录公会成员的捐款，方便管理者核对捐款情况。", "Tracks member donations so guild officers can review contributions.")
purpose("公会成员管理", "帮助公会管理者查看和整理成员名单。", "Helps guild officers review and manage the member roster.")
purpose("个人助手主模块", "为个人助手的其他模块提供共用功能，使用这些模块时需要一并开启。", "Provides the core functions required by other Personal Assistant modules.")
purpose("银行存取规则", "按预设规则在背包和银行之间自动存取物品及货币。", "Moves items and currency between your bags and the bank according to your rules.")
purpose("消耗品和毒药管理", "自动使用食物和经验加成道具，并为武器装备毒药。", "Automatically uses food and experience boosters and equips poisons on your weapons.")
purpose("个人助手插件联动", "让个人助手与 FCO ItemSaver 等支持的插件配合使用。", "Connects Personal Assistant to supported add-ons such as FCO ItemSaver.")
purpose("标记和出售杂物", "将符合条件的物品标为杂物，并在与商人交易时自动卖出。", "Marks matching items as junk and sells them automatically when you visit a merchant.")
purpose("拾取和空间提醒", "在捡到值得留意的物品或背包空间不足时发出提醒。", "Alerts you to notable loot and warns you when your bags are running out of space.")
purpose("装备修理和武器充能", "在商人处或野外修理身上的装备，并为武器充能。", "Repairs worn gear at merchants or in the field and recharges your weapons.")
specific("AUI", "通过 Advanced UI 调整游戏界面，让常用信息按你的习惯显示。", "Lets you customize how Advanced UI displays information on your game screen.")
specific("BanditsUserInterface", "整合小地图、增益追踪、战斗提醒和统计，并提供多种界面样式。", "Combines a minimap, buff tracking, combat alerts and statistics with a choice of interface styles.")
specific("LuiExtended", "在角色状态框和战斗文字之外，还提供增益与减益追踪、聊天通知和小地图。", "Adds unit frames, combat text, buff and debuff tracking, chat announcements and a minimap.")
specific("PerfectPixel", "调整游戏中多处界面元素的外观与布局。", "Changes the appearance and layout of interface elements across the game.")
specific("MapPins", "在地图上标出宝箱、地下城首领、天空碎片和书籍等位置。", "Marks treasure chests, dungeon bosses, skyshards and books on the map.")
specific("Destinations", "在地图和罗盘上增加兴趣点标记，方便探索附近的地点。", "Adds points of interest to the map and compass so you can find nearby places to explore.")
specific("CombatMetrics", "按场次整理战斗数据，方便逐场复盘自己的表现。", "Breaks down combat statistics by encounter so you can review your performance in each fight.")
specific("ArcSimStats", "手动记录一轮单目标战斗，供之后离线分析。", "Lets you record a single-target fight manually for offline analysis.")
specific("AlphaGear", "保存并切换装备和技能组合，还可自动修理装备和为武器充能。", "Saves and switches gear and skill sets, with optional automatic repairs and weapon recharging.")
specific("WizardsWardrobe", "保存多套配装，需要时切换到对应的装备和技能组合。", "Stores multiple builds and equips the matching gear and skills when you switch setups.")
specific("SpentSkillPoints", "统计角色已花费的技能点，方便核对技能点投入。", "Totals the skill points your character has spent so you can review your investment.")

purpose("记录和显示资源点", "在地图上标出你采过矿石、草药等材料的地点，方便下次再来采集。", "Marks places where you gathered ore, herbs and other materials so you can find them again.")
purpose("分区采集数据", "为 HarvestMap 分区保存采集点的位置。", "Stores gathering locations by region for HarvestMap.")
purpose("规划采集路线", "根据 HarvestMap 记录的资源点安排采集路线。", "Plans a gathering route through resource nodes recorded by HarvestMap.")
purpose("定位调查报告和藏宝图", "在地图上标出资源调查报告对应的采集区和藏宝图对应的挖掘点。", "Marks survey sites and treasure map dig locations on your map.")
purpose("查看采集调查信息", "查看资源调查报告对应的地区和材料种类，方便安排采集行程。", "Shows the area and resource type for a survey so you can plan a gathering trip.")
purpose("标记钓点和鱼获", "在地图上标记钓点，并记录你在那里钓到的鱼。", "Marks fishing holes on the map and records what you catch at each one.")
purpose("批量处理鱼获", "一次处理多条鱼，省去逐条切鱼片的操作。", "Fillets fish in batches so you can process a catch in one go.")
purpose("追踪研究、样式和配方", "查看装备特性的研究进度，以及已经学会的制作样式和配方。", "Tracks equipment trait research and shows which crafting motifs and recipes you know.")
purpose("追踪已学配方和样式", "对比各个角色已学的食谱、家具图纸和样式书，判断新图纸该给谁学。", "Shows which characters know a recipe, furnishing plan or motif so you can choose who learns a new one.")
purpose("查找可研究的装备", "标出带有未研究特性的装备，方便在分解前把它们留出来。", "Flags gear with unresearched traits so you can set it aside before deconstructing items.")
purpose("查看特性研究进度", "查看各类装备的特性研究进度，决定下一项研究什么。", "Shows trait research progress by gear type so you can choose what to research next.")
purpose("安排特性研究", "根据角色尚未学会的装备特性安排后续研究。", "Helps plan research for equipment traits your character still needs to learn.")
purpose("制作每日委托", "在制作台帮你制作每日委托要求的物品。", "Helps craft the items requested by daily writs at crafting stations.")
purpose("日常和大师委托", "按每日委托或大师委托的要求制作交任务所需的物品。", "Helps make the items you need to turn in daily and master crafting writs.")
purpose("核算和制作大师委托", "估算大师委托的材料成本，并在相应制作台自动制作所需物品。", "Estimates the material cost of master writs and automates crafting at the appropriate stations.")
purpose("完成炼金委托", "在炼金台帮你调制每日炼金委托指定的药水或毒药。", "Helps brew the potion or poison requested by your daily writ at an alchemy station.")
purpose("完成烹饪委托", "在烹饪火堆帮你制作每日烹饪委托指定的食物和饮料。", "Helps prepare the food and drink requested by your daily provisioning writ at a cooking fire.")
purpose("查找并制作药剂", "查找符合目标药效的材料组合，在炼金台调制药剂。", "Helps find reagent combinations for the effects you want and brew potions at an alchemy station.")
purpose("学习炼金材料特性", "帮你挑选可搭配的试剂，通过炼金实验发现未知特性。", "Helps choose reagent combinations that reveal unknown traits when you brew a potion.")
purpose("烹饪配方和收藏", "在烹饪时更快找到常用的食物和饮料配方。", "Helps you find the food and drink recipes you use most at a cooking fire.")
purpose("附魔制作和收藏", "在附魔台帮你找到制作常用雕文所需的符文组合。", "Helps you find the rune combinations for frequently crafted glyphs at an enchanting table.")
purpose("选择制作样式", "制作装备时帮你选择物品的外观样式。", "Helps you choose a style for the gear you are crafting.")
purpose("制作套装装备", "在套装制作台帮你制作选定套装的装备部件。", "Helps craft pieces of a chosen set at a set crafting station.")
purpose("装备制作辅助", "在制作台帮你选择要制作的武器或护甲及其特性。", "Helps you choose a weapon or armor piece and its trait at a crafting station.")
purpose("分解装备和精炼材料", "按个人助手的设置自动分解物品并精炼原材料。", "Automatically deconstructs items and refines raw materials using your Personal Assistant settings.")
purpose("批量分解装备", "在制作台一次选取多件装备进行分解，回收制作材料。", "Lets you deconstruct several pieces of gear together to recover crafting materials.")
purpose("批量精炼材料", "在制作台成批精炼矿石、原木等原料，获得可用于制作的材料。", "Refines raw resources such as ore and rough wood in batches for use in crafting.")
purpose("制作台定位和访问", "帮你找到所需的制作台或快速进入相应的制作界面。", "Helps locate a crafting station or open the crafting interface you need.")
purpose("制作配装提醒", "提醒你检查是否还在使用制作配装，以免带着它进入战斗。", "Reminds you to check whether your crafting build is still active before heading into combat.")
purpose("制造经验与进度", "查看制作技能的提升进度，判断还需要练习哪些专业。", "Tracks crafting skill progress so you can see which trades still need work.")
purpose("材料用量和成本", "估算制作物品需要多少材料以及这些材料的成本。", "Estimates how much material you need for a crafting job and what it will cost.")
purpose("查询能否制作", "检查当前角色是否具备制作所选物品的条件。", "Checks whether your current character meets the requirements to craft an item.")
purpose("批量制作辅助", "调整单次制作的数量，方便连续制作多件相同物品。", "Helps set the batch size when crafting several copies of the same item.")
purpose("家具制作辅助", "在制作台帮你从已学的家具图纸中挑选要制作的家具。", "Helps you choose furnishings to craft from the plans you have learned.")
purpose("套装重构辅助", "在转化台帮你重构已收集的套装部件。", "Helps reconstruct collected set pieces at a transmute station.")
purpose("附魔补货队列", "把需要补充的雕文排进制作队列，方便到附魔台集中补货。", "Queues glyphs you need to restock so you can make them together at an enchanting table.")
purpose("制作资格认证", "帮新角色完成制作认证任务，解锁相应专业的每日委托。", "Helps a new character complete crafting certification quests to unlock daily writs.")
purpose("追踪装备特性研究", "跟踪武器和护甲的特性研究，方便安排下一件研究用装备。", "Tracks weapon and armor trait research so you can prepare the next item to study.")
purpose("保留待研究的装备", "帮你为尚未研究的特性留一件装备，避免囤积重复物品。", "Helps you keep one item for each unresearched trait and avoid storing duplicates.")
purpose("使用研究卷轴", "自动使用研究卷轴，缩短正在进行的特性研究时间。", "Uses research scrolls automatically to shorten active trait research timers.")
purpose("分解物品筛选", "帮你筛出准备分解的物品，方便在制作台核对选择。", "Helps you identify items to deconstruct and review them at the crafting station.")
purpose("批量分解物品", "在分解界面一次选中多件物品，省去逐件勾选的操作。", "Selects multiple items for deconstruction so you can skip picking them one by one.")
purpose("分解收益统计", "统计分解物品回收的材料，方便查看每次分解的收获。", "Tracks which materials you recover from deconstructing items and how much you get.")
purpose("材料精炼统计", "记录精炼原材料的产出，方便比较投入量和实际收获。", "Records refining results so you can compare raw materials used with the yields you get.")
purpose("炼金材料和药效", "帮你了解各种炼金试剂的特性，判断哪些材料能调出目标药效。", "Helps you check reagent traits and choose ingredients for the alchemical effects you want.")
purpose("炼金制作数量", "在炼金台直接输入想要制作的数量。", "Lets you type in the quantity you want to craft at an alchemy station.")
purpose("收藏炼金配方", "收藏常用的药剂配方，下次炼金时可以直接找到相同的材料组合。", "Saves favorite potion recipes so you can reuse the same reagent combinations later.")
purpose("烹饪配方查询", "查询食物和饮料的配方，方便准备烹饪所需的食材。", "Helps you look up food and drink recipes when gathering ingredients for cooking.")
purpose("按等级排列食谱", "在烹饪界面按等级排列配方，方便找到适合角色等级的食物。", "Sorts recipes by level at the cooking fire so you can find food suited to your character.")
purpose("制作委托辅助", "帮你核对制作委托的要求，准备交付所需的物品。", "Helps you check crafting writ requirements and prepare the items for delivery.")
purpose("调整委托任务标记", "调整制作委托的任务标记，方便辨认下一步该去的地点。", "Adjusts crafting writ quest markers to help you find your next destination.")
purpose("接取和衔接委托", "帮你接取制作委托，方便连续处理多份任务。", "Helps you pick up crafting writs when working through several in succession.")
purpose("委托进度和提醒", "查看制作委托的完成情况，找出今天还没做完的任务。", "Tracks crafting writ progress so you can see which jobs are still unfinished today.")
purpose("提前制作委托物品", "提前制作委托常用的物品，接到对应任务后就能交付。", "Helps you craft common writ items in advance so they are ready when you get the matching job.")
purpose("确认大师委托", "接取大师委托前请你再次确认，减少误接任务的情况。", "Asks for confirmation before you accept a master writ to help prevent accidental acceptance.")
purpose("大师委托管理", "帮你查看和整理手头的大师委托，挑选接下来要完成的任务。", "Helps you review and organize master writs so you can choose which to complete next.")
purpose("制作委托筛选", "按制作委托的要求筛选相关项目，方便找到当前任务需要的物品。", "Filters crafting options to help you find items relevant to your current writ.")
purpose("委托样式和价格", "帮你核对大师委托所需的制作样式或相关物品的价格。", "Helps you check the crafting style required by a master writ or the cost of related items.")
purpose("制作委托翻译", "为对应的制作委托插件提供本地化界面文字。", "Translates the interface of the associated crafting writ add-on.")
purpose("制作助手翻译", "为 CraftStore 的制作和研究界面提供韩语翻译。", "Adds Korean translations to the crafting and research screens in CraftStore.")
purpose("制作助手标记扩展", "扩展 CraftStore 的物品标记，便于辨认需要留意的制作物品。", "Extends CraftStore item markers to help you spot crafting items of interest.")
purpose("资源点地图标记", "在地图上标出资源点，方便沿途寻找可采集的材料。", "Adds resource pins to the map so you can spot gathering locations along your route.")
purpose("采集地图翻译", "为 HarvestMap 的采集地图界面提供乌克兰语翻译。", "Adds Ukrainian translations to the HarvestMap interface.")
purpose("统计采集收获", "汇总采集到的材料数量，方便查看一趟采集的收获。", "Tallies the materials you collected during a gathering run.")
purpose("拾取制作材料", "自动拾取战利品中的制作材料，省去逐件选取的操作。", "Automatically picks up crafting materials from loot so you can skip selecting each item.")
purpose("追踪资源调查报告", "查看手头的资源调查报告，安排哪些地区可以一次跑完。", "Tracks your crafting surveys so you can plan which sites to visit on the same trip.")
purpose("调查报告和委托计数", "统计积攒的调查报告和委托数量，提醒你及时处理。", "Counts outstanding surveys and writs and alerts you when they start piling up.")
purpose("调查报告银行存取", "帮你在背包和银行之间存取资源调查报告。", "Helps move crafting surveys between your inventory and the bank.")
purpose("调查点刷新辅助", "有多份相同调查报告时，帮你离开采集区再返回，采集下一批资源。", "Helps you leave and revisit a survey site to gather again when you have duplicate reports.")
purpose("查看调查报告", "快速打开资源调查报告，核对要去的采集地点。", "Opens a survey report for a quick look at the gathering location.")
purpose("传送到调查区域", "根据资源调查报告帮你传送到对应的地图区域。", "Helps you travel to the zone shown on a crafting survey.")
purpose("钓鱼状态和上钩提示", "钓鱼时提示当前状态，帮你把握鱼上钩后的收竿时机。", "Helps you follow the fishing state and time your reel-in when a fish bites.")
specific("HarvestMapAD", "为 HarvestMap 保存 AD 阵营地区的采集点位置。", "Stores HarvestMap gathering locations in Aldmeri Dominion zones.")
specific("HarvestMapDC", "为 HarvestMap 保存 DC 阵营地区的采集点位置。", "Stores HarvestMap gathering locations in Daggerfall Covenant zones.")
specific("HarvestMapEP", "为 HarvestMap 保存 EP 阵营地区的采集点位置。", "Stores HarvestMap gathering locations in Ebonheart Pact zones.")
specific("HarvestMapDLC", "为 HarvestMap 保存 DLC 和章节地图中的采集点位置。", "Stores HarvestMap gathering locations in DLC and chapter zones.")
specific("HarvestMapNF", "为 HarvestMap 保存其他分区模块未涵盖的采集点位置。", "Stores gathering locations that fall outside the other HarvestMap region modules.")
specific("PotionMaker", "根据你已有的炼金材料，列出可以调制的药剂。", "Shows which potions you can brew with the reagents you already have.")
specific("CookingFavoriteFoods", "收藏常做的食物，下次在烹饪火堆旁更容易找到对应食谱。", "Saves favorite foods so you can find their recipes quickly at a cooking fire.")
specific("EnchantingFavoriteGlyphs", "收藏常用的雕文，方便下次在附魔台重复制作。", "Saves favorite glyphs so you can craft them again at an enchanting table.")
specific("CraftingStations", "帮你查找所需制作台的位置。", "Helps you locate the crafting station you need.")
specific("VotansCraftingQuickAccess", "提供快捷入口，方便在制作台切换到所需的制作功能。", "Provides shortcuts to the crafting options you need at a station.")
specific("CraftingExperience", "显示制作时获得的经验，方便跟踪制作技能的提升。", "Shows the inspiration you gain from crafting so you can track skill progress.")
specific("HarvensResearchTimers", "显示正在研究的装备特性还要多久完成。", "Shows how much time remains on active equipment trait research.")
specific("DeconJunkMarker", "在分解界面标出已设为杂物的物品，方便核对后再分解。", "Highlights items marked as junk so you can review them before deconstruction.")
specific("DeconSelectAll", "在分解界面一次选中所有符合条件的物品。", "Lets you select all eligible items at once in the deconstruction panel.")
specific("AlchemyTooltips", "在物品提示里查看炼金试剂的特性。", "Displays alchemical reagent traits in item tooltips.")
specific("AlchemyUnknown", "帮你找出尚未发现的炼金试剂特性。", "Helps you identify reagent traits you have yet to discover.")
specific("AutoAcceptNextWrit", "连续处理制作委托时自动接受下一份委托。", "Automatically accepts the next writ when you are working through several jobs.")
specific("MasterWritInventoryMarker", "配合 WritWorthy 在背包中标记大师委托，方便挑选。", "Adds WritWorthy markers to master writs in your inventory.")
specific("Writ2Style", "帮你查找完成大师委托所需的样式书。", "Helps you find the motif needed to craft an item for a master writ.")
specific("RecipePriceForWritWorthy", "在 WritWorthy 中查看配方和样式书的价格。", "Shows prices for recipes and motifs in WritWorthy.")
specific("DailyAlchemyKRPatch", "为每日炼金委托插件 Daily Alchemy 提供韩语翻译。", "Adds Korean translations to Daily Alchemy.")
specific("DailyProvisioningKRPatch", "为每日烹饪委托插件 Daily Provisioning 提供韩语翻译。", "Adds Korean translations to Daily Provisioning.")
specific("DolgubonsLazyWritCreatorZHPatch", "为 Dolgubon's Lazy Writ Crafter 提供中文翻译。", "Adds Chinese translations to Dolgubon's Lazy Writ Crafter.")
specific("DolgubonsLazyWritCreatorRUPatch", "为 Dolgubon's Lazy Writ Crafter 提供俄语翻译。", "Adds Russian translations to Dolgubon's Lazy Writ Crafter.")
specific("SurveyZoneList", "按地图区域列出手头的资源调查报告，便于集中采集。", "Lists crafting surveys by zone so you can gather from nearby sites in one trip.")
specific("FishingSound", "在鱼上钩时播放提示音，提醒你及时收竿。", "Plays an audible cue when a fish bites so you know when to reel it in.")
specific("FishingVibration", "在鱼上钩时用震动提醒你收竿。", "Uses vibration to signal when a fish bites and it is time to reel in.")

purpose("副本匹配和排队", "在地下城查找器里挑选要打的副本，再排队匹配队友。", "Choose dungeons in the finder and queue for a group.")
purpose("地下城任务进度", "查看当前角色还有哪些地下城任务没做完。", "Check which dungeon quests this character still needs to finish.")
purpose("地下城和试炼成就", "组队前查看已完成的地下城和试炼成就，挑选下一个挑战。", "Review dungeon and trial achievements before choosing your group's next challenge.")
purpose("副本机制预警", "在副本战斗中提示需要及时应对的首领技能。", "Watch for alerts when a boss uses a mechanic that needs a quick response.")
purpose("试炼机制提醒", "在试炼中留意屏幕上的机制提示，及时配合队友行动。", "Use on-screen trial alerts to time your response with the group.")
purpose("副本机制攻略", "开打前查阅首领的关键技能和应对方法。", "Look up a boss's key attacks and how to handle them before the pull.")
purpose("试炼攻略和站位", "开打前与队友核对试炼中的站位和分工。", "Review positions and assignments with your trial group before the pull.")
purpose("试炼分段计时", "记录试炼各阶段的用时，找出可以提速的路段。", "Compare split times to see where your trial group could save time.")
purpose("试炼招募检索", "查找正在招募队员的试炼队伍。", "Look for trial groups that are recruiting players.")
purpose("骨笼试炼机制", "在骨笼试炼中留意危险技能的预警，提前调整站位。", "Watch for attack warnings in Ossein Cage so you can reposition in time.")
purpose("云栖城试炼机制", "在云栖城根据战斗提示处理分配给你的机制。", "Follow encounter cues for your assigned role in Cloudrest.")
purpose("LC 试炼机制", "在 Lucent Citadel 试炼中跟踪首领机制，配合团队行动。", "Track boss mechanics in Lucent Citadel to coordinate with your group.")
purpose("恐帆礁石试炼机制", "在恐帆礁石查看火焰和寒霜易伤的目标与剩余时间。", "See who has fire or frost fragility and how long it lasts in Dreadsail Reef.")
purpose("石林试炼机制", "在石林试炼中留意机制提示，及时处理首领点名。", "Watch for Rockgrove alerts to know when a boss mechanic targets you.")
purpose("理智边缘试炼机制", "在理智边缘查看炸弹和连锁闪电的计时，提前准备应对。", "Track bomb and chain lightning timers in Sanity's Edge to prepare for each attack.")
purpose("庇护圣所试炼机制", "在庇护圣所跟踪多名首领的战况，配合团队切换目标。", "Follow the bosses in Asylum Sanctorium to coordinate target swaps.")
purpose("制造大厅试炼机制", "在制造大厅试炼中留意换坦提示，及时接手首领。", "Watch for tank swap cues in Halls of Fabrication so you know when to take over.")
purpose("太阳尖顶试炼机制", "在太阳尖顶跟踪战斗机制，提前准备应对巨龙的攻击。", "Follow encounter cues in Sunspire to prepare for the dragons' attacks.")
purpose("凯恩之盾试炼机制", "在凯恩之盾查看首领技能提示，按团队分工应对。", "Use boss alerts in Kyne's Aegis to carry out your group's assignments.")
purpose("珊瑚鹫巢副本机制", "在珊瑚鹫巢查阅首领战的打法和注意事项。", "Review encounter tips for the bosses in Coral Aerie.")
purpose("地下城进度和历史", "回顾打过的地下城，找出还没完成的副本。", "Review past dungeon runs to see which ones you still need to clear.")
purpose("地下城攻略和提示", "查看当前地下城的打法提示，了解下一场战斗要注意什么。", "Check dungeon tips to see what to watch for in the next fight.")
purpose("公共地下城首领", "根据地图标记寻找公共地下城里的首领。", "Follow map markers to find bosses in public dungeons.")
purpose("地下城匹配工具", "在地下城查找器中选择目标副本，安排组队匹配。", "Use the dungeon finder to set up a queue for your preferred dungeons.")
purpose("地下城排序和轮换", "整理地下城列表，方便挑选下一场要打的副本。", "Organize the dungeon list to pick your next run more easily.")
purpose("随机地下城计时", "查看随机地下城奖励的冷却时间，决定何时再排队。", "Check the cooldown before your next random dungeon reward.")
purpose("地下城誓约标记", "在地下城查找器中找出誓约任务对应的副本。", "Spot pledge dungeons in the dungeon finder before you queue.")
purpose("地下城传送", "选择要去的地下城，快捷发起传送。", "Choose a dungeon and start traveling there from a shortcut.")
purpose("地下城专用换装", "为不同地下城准备配装，进本后用 Wizard's Wardrobe 切换。", "Set up dungeon loadouts and switch between them with Wizard's Wardrobe.")
purpose("地下城套装进度", "查看地下城套装还缺哪些部件，决定下一趟刷哪里。", "Check which dungeon set pieces you still need before choosing where to farm.")
purpose("地下城评分和记录", "记录地下城得分，方便比较不同场次的表现。", "Compare scores from previous dungeon runs to track your progress.")
purpose("试炼完成次数", "查看各项试炼已经通关多少次。", "Check how many times you have completed each trial.")
purpose("试炼战斗辅助", "在试炼战斗中查看机制提示，跟上团队的行动节奏。", "Follow mechanic cues during trial fights to stay in sync with your group.")
purpose("试炼传送", "选择目标试炼，快捷发起传送与队友会合。", "Travel to a selected trial to meet up with your group.")
purpose("试炼机制图标联动", "将 CrutchAlerts 的机制提示与 OdySupportIcons 的团队图标联动。", "Connect CrutchAlerts with OdySupportIcons to show group icons for mechanics.")
purpose("副本机制预警翻译", "为 CrutchAlerts 添加韩语翻译，方便阅读战斗提示。", "Read CrutchAlerts combat warnings in Korean.")

purpose("联盟战争态势", "查看西罗帝尔各处的战况，决定下一步去哪里支援。", "Follow the fighting in Cyrodiil to decide where to send reinforcements.")
purpose("攻城和要塞状态", "查看要塞的攻防状态，判断哪里需要增援。", "Check keep status to see where your alliance needs help.")
purpose("攻城视角切换", "操作攻城器械时切换视角，观察目标和周围战况。", "Switch camera views while using siege weapons to see the target and nearby fighting.")
purpose("战役积分和奖励", "查看联盟战争战役进度，判断离奖励目标还有多远。", "Review campaign progress to see how close you are to the next reward.")
purpose("战役排队状态", "等待进入西罗帝尔时查看战役排队进度。", "Check your campaign queue while waiting to enter Cyrodiil.")
purpose("战役和联盟排名", "查看联盟战争中的排名信息，了解当前战役表现。", "Check Alliance War rankings to see how you're doing in the campaign.")
purpose("追踪联盟点数", "统计对战获得的联盟点数，查看本次活动的收益。", "Track the Alliance Points you earn during a PvP session.")
purpose("帝都石数量提醒", "查看随身携带的泰尔瓦石数量，决定何时回银行存放。", "Check how many Tel Var Stones you're carrying before deciding when to bank them.")
purpose("战区任务管理", "在西罗帝尔整理战区任务，方便和队友一起完成目标。", "Manage Cyrodiil missions so your group can work on the same objectives.")
purpose("战区地图水井", "在西罗帝尔地图上寻找附近的亚历德水井。", "Find nearby Ayleid wells on the Cyrodiil map.")
purpose("战区聊天和队伍", "在西罗帝尔与队友沟通，协调队伍行动。", "Coordinate with your group while fighting in Cyrodiil.")
purpose("战区快捷栏", "在西罗帝尔通过快捷栏取用常用战斗物品。", "Use quickslots to reach your usual combat items in Cyrodiil.")
purpose("玩家对战提示", "与其他玩家交战时留意威胁提示，及时调整应对。", "Watch for threats during PvP fights so you can react in time.")
purpose("玩家对战统计", "查看玩家对战记录，回顾自己的战斗表现。", "Review PvP statistics to see how your fights went.")
purpose("玩家击杀播报", "在玩家对战中接收击杀提示，了解交战结果。", "Follow kill notifications during PvP fights.")
purpose("玩家对战辅助", "调整玩家对战时使用的辅助功能，方便专注当前战斗。", "Adjust PvP tools to suit how you play in combat.")
purpose("战场排队和模式", "参加战场前选择想玩的模式并安排排队。", "Set up your preferred Battlegrounds mode before joining the queue.")
purpose("战场统计和计分板", "查看战场比分和玩家数据，比较双方的表现。", "Check Battlegrounds scores and player stats to compare team performance.")
purpose("战场提示和奖励", "参加战场时查看比赛提示，留意赛后奖励。", "Follow Battlegrounds notifications and keep track of match rewards.")
purpose("决斗和玩家竞技", "寻找对手，参加玩家之间的决斗或竞技比赛。", "Find opponents for duels or competitive PvP matches.")
purpose("移动战场界面", "移动战场信息面板，避免挡住战斗视野。", "Move the Battlegrounds display out of the way of the action.")
purpose("玩家对战界面", "调整对战界面的信息显示，方便交战时查看战况。", "Adjust how the PvP interface displays combat information during fights.")
purpose("战区地图标签", "通过西罗帝尔地图上的文字标签快速辨认地点。", "Use labels on the Cyrodiil map to identify locations at a glance.")
purpose("决斗表现统计", "查看决斗统计，比较自己在不同对局中的表现。", "Compare your duel statistics across matches.")
purpose("对战银行管理", "通过银行整理对战相关的物品和资源。", "Manage your PvP supplies at the bank.")

specific("BetterDungeonFinder", "在同一列表中查看誓约和技能点进度，选择普通或老兵地下城排队。", "Check pledges and skill points, then queue for normal or veteran dungeons in one list.")
specific("DungeonQueueMemory", "保存选好的地下城列表，下次排队时继续使用。", "Save your dungeon selection to reuse the next time you queue.")
specific("SortedDungeons", "给地下城列表排序，快速找到想排的副本。", "Sort the dungeon list to find the runs you want to queue for.")
specific("DungeonQuestReminder", "进本时提醒你留意尚未完成的地下城任务。", "Get a reminder about unfinished quests when you enter a dungeon.")
specific("PithkaAchievementTracker", "查看地下城和试炼成就，组队时核对自己已经完成的挑战。", "Check dungeon and trial achievements while looking for a group.")
specific("CombatAlerts", "首领使出特定危险技能时发出预警，方便及时格挡或闪避。", "Get warnings for selected boss attacks so you can block or dodge in time.")
specific("CrutchAlerts", "在首领血条上查看机制触发的血量节点，提前准备应对。", "See mechanic thresholds on boss health bars so you can prepare before a phase change.")
specific("CrutchAlertsExtensions", "为 CrutchAlerts 补充额外的战斗提示。", "Adds extra encounter alerts to CrutchAlerts.")
specific("RaidNotifier", "试炼中发生关键事件时在屏幕上提醒，方便及时处理机制。", "Get on-screen alerts for key trial events that need your attention.")
specific("RaidNotifierZHPatch", "为 RaidNotifier 添加中文翻译，方便阅读试炼提示。", "Read RaidNotifier's trial alerts in Chinese.")
specific("TrialPositions", "编排试炼站位，导入或导出站位方案与队友共享。", "Plan trial positions and share them with your group through import and export.")
specific("KecajTrialIcons", "用试炼图标帮助队员辨认各自的站位。", "Use trial icons to help group members find their assigned positions.")
specific("AsquartOsseinCageHelper", "在骨笼试炼中查看腐肉层数，并接收尖刺牢笼等技能预警。", "Track Carrion stacks and get warnings for attacks such as Spike Cage in Ossein Cage.")
specific("HowToCloudrest", "在云栖城查看传送门和耀斑提示，及时进门或与队友集合。", "Watch portal and flare alerts in Cloudrest to know when to enter or stack with teammates.")
specific("BSCs-CloudrestFlareHelper", "在云栖城留意耀斑提示，及时与队友集合分摊伤害。", "Use flare alerts in Cloudrest to stack with teammates and share the damage.")
specific("DontPortalTwice", "在云栖城提醒你避免连续两次进入传送门。", "Get a reminder to avoid taking consecutive portals in Cloudrest.")
specific("CloudrestPortalSafe", "在云栖城查看自己是否可以安全进入传送门。", "Check when it is safe for you to enter a portal in Cloudrest.")
specific("LucentCitadelHelper", "在 Lucent Citadel 尾王战中查看谁携带电流效果及其剩余时间。", "Track who has Fluctuating Current and how long it lasts on Lucent Citadel's final boss.")
specific("QcellDreadsailReefHelperLanguageOverride", "调整 Qcell 恐帆礁石助手的提示语言。", "Override the display language for Qcell's Dreadsail Reef Helper.")
specific("QcellRockgroveHelper", "在石林查看中毒队员的名字和所在侧，及时配合处理。", "See which players are poisoned in Rockgrove and which side they are on.")
specific("AsylumPriorityTarget", "在庇护圣所查看当前应优先攻击的目标。", "Check which target to focus on in Asylum Sanctorium.")
specific("LokkestiizAtronachTimer", "在太阳尖顶对战洛克斯提兹时查看元素侍灵计时。", "Track atronach timing during the Lokkestiiz fight in Sunspire.")
specific("CyrHUD", "在游戏画面上查看西罗帝尔哪些要塞正在交战，方便就近支援。", "See which Cyrodiil keeps are under attack without opening the map.")
specific("CyrodiilAlert", "西罗帝尔的要塞状态发生变化时接收提醒，及时调整攻防路线。", "Get notified when keep status changes in Cyrodiil so you can adjust your route.")
specific("KeepTracker", "跟踪西罗帝尔要塞状态，选择下一处进攻或防守目标。", "Track Cyrodiil keeps to choose where to attack or defend next.")
specific("NineResourcez", "查看夺取三座要塞和九处资源点的任务进度。", "Track progress on the quests to capture three keeps and nine resources.")
specific("APMeter", "查看本次对战赚了多少联盟点数（AP）。", "Check how many Alliance Points (AP) you've earned this session.")
specific("CyrodiilScoreViewer", "比较西罗帝尔战役中各联盟的得分。", "Compare alliance scores in the current Cyrodiil campaign.")
specific("CampaignRewardTracker", "跟踪战役奖励进度，查看是否达到目标奖励等级。", "Check your progress toward the campaign reward tier you want.")
specific("CyrodiilMissionShare", "把西罗帝尔任务分享给队友，一起完成目标。", "Share Cyrodiil missions so your group can work on the same objectives.")
specific("CyroLeader", "带队时使用西罗帝尔的队长工具协调队伍行动。", "Use group leader tools to coordinate your team in Cyrodiil.")
specific("PvPMeter", "查看对战中的击杀和死亡统计，回顾个人表现。", "Review your kills and deaths after PvP fights.")
specific("KillCounter", "统计玩家击杀次数，查看本次对战的战果。", "Keep count of the players you defeat in PvP.")
specific("GroupKillFeed", "在击杀播报中查看队伍的击杀情况。", "Follow your group's kills in the PvP kill feed.")
specific("CustomKillSound", "在对战中完成击杀时播放自选提示音。", "Play a custom sound when you land a killing blow in PvP.")
specific("PvPSkillTracker", "跟踪对战中的技能使用情况，留意关键技能。", "Track skill use during PvP to spot key abilities.")
specific("GankProbability", "参考遭遇偷袭的风险提示，决定何时提高警惕。", "Watch for signs of a possible ambush while traveling in PvP areas.")
specific("BattlegroundModeSaver", "保存偏好的战场模式，方便下次排队。", "Save your preferred Battlegrounds mode for the next queue.")
specific("RequestDM", "在战场排队时请求死亡竞赛模式。", "Request Deathmatch when queuing for Battlegrounds.")
specific("BattlegroundCoffers", "跟踪战场奖励箱，查看参加比赛获得的奖励。", "Track the reward coffers you earn from Battlegrounds.")
specific("BetterBGSounds", "通过战场提示音留意比赛中的关键事件。", "Listen for audio cues about key events in Battlegrounds.")
specific("Arena", "参加排位或非排位的一对一决斗。", "Join ranked or unranked one-on-one duels.")
