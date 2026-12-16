--[[
    Aethluna Antiquities Assistant
    Detect/DigDetection.lua -- 仅在"开始挖掘古物"时记录点位

    ══════════════════════════════════════════════════════════════
    核心结论（依据 ESOUI Wiki "Constant Values" 实测核对）
    ══════════════════════════════════════════════════════════════

    古物挖掘**没有**专属 EVENT_* 事件。
    该 wiki 页面列出了 252 个 EVENT_ 常量，没有任何一个与 ANTIQUITY 相关。

    古物是通过「交互（interaction）」机制驱动的：
        INTERACTION_ANTIQUITY_DIG_SPOT     ← 挖掘点（我们要的）
        INTERACTION_ANTIQUITY_SCRYING      ← 占卜（选符文）

    所以检测方式是：
        ZO_PreHook(INTERACTIVE_WHEEL_MANAGER, "StartInteraction", ...)
        钩子里 GetInteractionType() == INTERACTION_ANTIQUITY_DIG_SPOT 即为挖掘

    ══════════════════════════════════════════════════════════════
    设计约束
    ══════════════════════════════════════════════════════════════

    1) 事件驱动，不轮询
       只在玩家按下挖掘的那一刻记录。没有定时器在后台读坐标。

    2) 绝不遍历 _G
       _G 里混有 protected 函数（如 PreviewFurnitureMarketProduct），
       插件读到就会抛 "Attempt to access a private function ... from insecure code"，
       还会污染调用栈信任状态。
       → 只用 pcall(_G[name]) 按名字探测。

    3) 坐标优先级
       1. 游戏直接给出的挖掘点世界坐标（当前版本没有，保留以备将来）
       2. 玩家自身位置 —— 按下挖掘时角色就站在挖掘点上
       3. 相机位置 —— 兜底
--]]

local Addon = AethlunaAA
local M   = Addon.Modules.AntiquitiesMap

local DigDetection = {}
M.RegisterModule("digDetection", DigDetection)

local CallbackManager = Addon.Core.callbackManager
local Events          = Addon.Core.events

-- 两次记录之间的最小间隔，防止多个钩子重复触发
local RECORD_DEBOUNCE_MS = 2000

------------------------------------------------------------
-- 安全探测（不遍历 _G）
------------------------------------------------------------
local function TryGlobal(name)
    local ok, value = pcall(function() return _G[name] end)
    if ok then return value end
    return nil
end

local function TryGlobalNumber(name)
    local value = TryGlobal(name)
    if type(value) == "number" then return value end
    return nil
end

local function HasFunction(fnName)
    return type(TryGlobal(fnName)) == "function"
end

local function SafeCall(fnName, ...)
    local fn = TryGlobal(fnName)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then return nil end
    return a, b, c
end

------------------------------------------------------------
-- 交互常量（Wiki 实测确认存在）
------------------------------------------------------------
local DIG_INTERACTION_CONSTANTS = {
    "INTERACTION_ANTIQUITY_DIG_SPOT",
}

local SCRYING_INTERACTION_CONSTANTS = {
    "INTERACTION_ANTIQUITY_SCRYING",
}

local KNOWN_INTERACTION_CONSTANTS = {
    "INTERACTION_NONE",
    "INTERACTION_HARVEST",
    "INTERACTION_FISH",
    "INTERACTION_LOOT",
    "INTERACTION_LOCKPICK",
    "INTERACTION_ANTIQUITY_DIG_SPOT",
    "INTERACTION_ANTIQUITY_SCRYING",
}

local digTypeCache = nil

--- 返回 { [interactionValue] = constantName }，只含真正存在的常量
function DigDetection.GetDigInteractionTypes()
    if digTypeCache then return digTypeCache end

    digTypeCache = {}
    for _, name in ipairs(DIG_INTERACTION_CONSTANTS) do
        local value = TryGlobalNumber(name)
        if value then digTypeCache[value] = name end
    end
    for _, name in ipairs(SCRYING_INTERACTION_CONSTANTS) do
        local value = TryGlobalNumber(name)
        if value then digTypeCache[value] = name end
    end

    return digTypeCache
end

function DigDetection.HasDigConstants()
    return next(DigDetection.GetDigInteractionTypes()) ~= nil
end

function DigDetection.GetInteractionType()
    local current = SafeCall("GetInteractionType")
    if type(current) == "number" then return current end
    return 0
end

function DigDetection.GetInteractionName()
    local current = DigDetection.GetInteractionType()
    if current == 0 then return "INTERACTION_NONE" end

    local digName = DigDetection.GetDigInteractionTypes()[current]
    if digName then return digName end

    for _, name in ipairs(KNOWN_INTERACTION_CONSTANTS) do
        if TryGlobalNumber(name) == current then return name end
    end

    return tostring(current)
end

--- 当前交互是否是古物挖掘
function DigDetection.IsDigInteraction()
    local current = DigDetection.GetInteractionType()
    if current == 0 then return false end
    return DigDetection.GetDigInteractionTypes()[current] ~= nil
end

------------------------------------------------------------
-- 安全枚举 EVENT_* 全局量（仅诊断）
--
function DigDetection.RegisterInteractionHook()
    local constants = DigDetection.GetDigInteractionTypes()
    if not next(constants) then
        DigDetection.hookInstalled = false
        DigDetection.hookCount = 0
        return false
    end

    local function Capture()
        DigDetection.lastInteractionType = DigDetection.GetInteractionType()
        local ok, action, name = pcall(GetGameCameraInteractableActionInfo)
        DigDetection.lastInteractionAction = ok and action or nil
        DigDetection.lastInteractionName = ok and name or nil
    end

    local installed = 0

    if _G["INTERACTIVE_WHEEL_MANAGER"] then
        local ok1 = pcall(function()
            ZO_PreHook(INTERACTIVE_WHEEL_MANAGER, "StartInteraction", function()
                Capture()
                DigDetection.CheckInteraction()
            end)
        end)
        local ok2 = pcall(function()
            ZO_PreHook(INTERACTIVE_WHEEL_MANAGER, "HandleUpAction", function()
                Capture()
                DigDetection.CheckInteraction()
            end)
        end)
        if ok1 then installed = installed + 1 end
        if ok2 then installed = installed + 1 end
    end

    DigDetection.hookInstalled = installed > 0
    DigDetection.hookCount = installed
    return DigDetection.hookInstalled
end

--- 钩子内调用：判断当前交互是否是挖掘，是则记录
function DigDetection.CheckInteraction()
    if not DigDetection.IsDigInteraction() then return end

    local now = GetGameTimeMilliseconds()

    if DigDetection.lastRecordAt and (now - DigDetection.lastRecordAt) < RECORD_DEBOUNCE_MS then
        return
    end
    DigDetection.lastRecordAt  = now
    DigDetection.lastEventAt   = now
    DigDetection.lastEventName = DigDetection.GetInteractionName()

    CallbackManager.FireCallbacks(Events.DIG_STARTED, DigDetection.lastEventName)

    if not M.settings.autoRecord then return end

    local ok, err = pcall(DigDetection.Record, nil, false)
    if not ok then
        d("|cff5555AAA record error: " .. tostring(err) .. "|r")
    end
end

function DigDetection.HasDigEvent()
    return DigDetection.hookInstalled == true
end

--- 调试用：触发路径状态
function DigDetection.GetEventStatusText()
    local parts = {}

    if DigDetection.hookInstalled then
        table.insert(parts, "hook:" .. tostring(DigDetection.hookCount))
    end

    if DigDetection.sceneHandles and #DigDetection.sceneHandles > 0 then
        table.insert(parts, "scene:" .. table.concat(DigDetection.sceneHandles, ","))
    end

    local constNames = {}
    for _, name in pairs(DigDetection.GetDigInteractionTypes()) do
        table.insert(constNames, name)
    end
    if #constNames > 0 then
        table.insert(parts, "const:" .. table.concat(constNames, ","))
    end

    if #parts == 0 then
        return "none (INTERACTION_ANTIQUITY_DIG_SPOT missing?)"
    end

    local lastFired = "-"
    if DigDetection.lastEventAt then
        lastFired = tostring(GetGameTimeMilliseconds() - DigDetection.lastEventAt) .. "ms ago"
    end

    return string.format("%s  lastFired=%s  last=%s",
        table.concat(parts, " | "), lastFired, tostring(DigDetection.lastEventName))
end

------------------------------------------------------------
-- 场景探测（辅助触发路径）
--
-- 全部用 pcall 保护：SCENE_MANAGER.scenes 的结构在不同版本可能不同，
-- 一旦这里抛错会中断整个 Initialize 链，导致后续模块全都不初始化。
------------------------------------------------------------
local digScenes = nil

------------------------------------------------------------
-- 挖掘场景白名单
--
-- 不能简单地匹配名字里含 "antiquit"——ESO 里这类场景有好几个，
-- 其中"线索 / 搜索"界面也会触发 StateChange，
-- 误判成挖掘就会在玩家打开线索界面时原地记一个点。
--
-- 只认下面这些真正代表"进入挖掘小游戏"的场景。
------------------------------------------------------------
local DIG_SCENE_NAMES = {
    ["antiquitydig"]        = true,   -- 挖掘小游戏
    ["antiquitydiggame"]    = true,
    ["antiquitydigging"]    = true,
    ["antiquitiesdig"]      = true,
}

--- 判断某个场景名是否为挖掘场景。
--- 精确匹配白名单，不做模糊包含判断。
local function IsDigSceneName(name)
    local lower = string.lower(name)

    if DIG_SCENE_NAMES[lower] then return true end

    -- 兜底：名字里必须同时含 "antiquit" 和 "dig"，
    -- 这样 antiquitiesScrying / antiquitiesSearch / antiquitiesJournal
    -- 之类都不会被误判。
    if lower:find("antiquit") and lower:find("dig") then
        -- 但排除掉明显不是挖掘的
        if lower:find("search") or lower:find("journal")
            or lower:find("scrying") or lower:find("browse") then
            return false
        end
        return true
    end

    return false
end

local function CollectDigScenes()
    if digScenes then return digScenes end

    digScenes = {}

    local ok, scenes = pcall(function() return SCENE_MANAGER and SCENE_MANAGER.scenes end)
    if not ok or type(scenes) ~= "table" then return digScenes end

    -- 用 pcall 包住整个遍历：不仅是 pairs()，迭代本身也可能抛错
    pcall(function()
        for name, scene in pairs(scenes) do
            if type(name) == "string" and IsDigSceneName(name) then
                table.insert(digScenes, { name = name, scene = scene })
            end
        end
    end)

    return digScenes
end

function DigDetection.GetDigSceneNames()
    local names = {}
    for _, entry in ipairs(CollectDigScenes()) do
        table.insert(names, entry.name)
    end
    return names
end

function DigDetection.RegisterDigScenes()
    DigDetection.sceneHandles = {}

    for _, entry in ipairs(CollectDigScenes()) do
        local ok = pcall(function()
            -- 注意：scene 是游戏的 ZO_Scene 对象，RegisterCallback 是
            -- 它的方法，必须用冒号调用（点号会丢失 self，回调注册不成功）。
            entry.scene:RegisterCallback("StateChange", function(oldState, newState)
                DigDetection.OnSceneStateChange(entry.name, oldState, newState)
            end)
        end)
        if ok then
            table.insert(DigDetection.sceneHandles, entry.name)
        end
    end

    DigDetection.sceneRegistered = #DigDetection.sceneHandles > 0
    return DigDetection.sceneRegistered
end

function DigDetection.OnSceneStateChange(sceneName, oldState, newState)
    local started = (newState == SCENE_SHOWING)
        or (newState == SCENE_FRAGMENT_SHOWING)
        or (newState == SCENE_FRAGMENT_SHOWN)

    if not started then return end

    -- 二次确认：场景名必须真的是挖掘场景
    -- （CollectDigScenes 已经过滤过，这里再防一手，
    --   因为回调可能被外部或其他路径触发）
    if not IsDigSceneName(tostring(sceneName)) then return end

    local now = GetGameTimeMilliseconds()

    if DigDetection.lastRecordAt and (now - DigDetection.lastRecordAt) < RECORD_DEBOUNCE_MS then
        return
    end
    DigDetection.lastRecordAt  = now
    DigDetection.lastEventAt   = now
    DigDetection.lastEventName = "scene:" .. tostring(sceneName)

    CallbackManager.FireCallbacks(Events.DIG_STARTED, sceneName)

    if not M.settings.autoRecord then return end

    local ok, err = pcall(DigDetection.Record, nil, false)
    if not ok then
        d("|cff5555AAA record error: " .. tostring(err) .. "|r")
    end
end

------------------------------------------------------------
-- 挖掘点坐标（游戏直给，当前版本没有）
------------------------------------------------------------
function DigDetection.TryGetDigSitePosition()
    if HasFunction("GetAntiquityDigSiteWorldPosition") then
        local x, z, y = SafeCall("GetAntiquityDigSiteWorldPosition")
        if x and y then return x, y, z or 0 end
    end

    local manager = TryGlobal("ANTIQUITY_MANAGER")
    if manager then
        local ok, method = pcall(function() return manager.GetDigSiteWorldPosition end)
        if ok and type(method) == "function" then
            local ok2, x, z, y = pcall(method, manager)
            if ok2 and x and y then return x, y, z or 0 end
        end
    end

    return nil
end

------------------------------------------------------------
-- 坐标解析
------------------------------------------------------------
function DigDetection.ResolvePosition()
    local digX, digY, digZ = DigDetection.TryGetDigSitePosition()
    if digX and digY then
        return { x = digX, y = digY, z = digZ or 0, source = Addon.SOURCE.DIGSITE }
    end

    local px, py, pz = Addon.Core.utils.GetPlayerWorldPosition()
    if px and py then
        return { x = px, y = py, z = pz or 0, source = Addon.SOURCE.PLAYER }
    end

    local camX, camY, camZ = Addon.Core.utils.GetCameraWorldPosition()
    if camX and camY then
        return { x = camX, y = camY, z = camZ or 0, source = Addon.SOURCE.CAMERA }
    end

    return nil
end

------------------------------------------------------------
-- 古物名称
------------------------------------------------------------
function DigDetection.GetAntiquityName()
    local manager = TryGlobal("ANTIQUITY_MANAGER")
    if not manager then return nil end

    for _, methodName in ipairs({
        "GetCurrentAntiquityName", "GetActiveAntiquityName", "GetTrackedAntiquityName",
    }) do
        local ok, method = pcall(function() return manager[methodName] end)
        if ok and type(method) == "function" then
            local ok2, name = pcall(method, manager)
            if ok2 and type(name) == "string" and name ~= "" then return name end
        end
    end

    return nil
end

------------------------------------------------------------
-- 记录
--
-- 只记录点位，不记录古物：
-- 同一个挖掘点在不同时间可能挖出不同古物，位置才是身份。
------------------------------------------------------------
function DigDetection.Record(explicitName, silent)
    local mapName = Addon.Core.utils.GetCurrentMapName()
    if not mapName then
        if not silent then Addon.Core.utils.PrintError(Addon.Core.utils.GetString("MSG_NO_MAP")) end
        return false, Addon.Core.utils.GetString("MSG_NO_MAP")
    end

    local position = DigDetection.ResolvePosition()
    if not position then
        if not silent then Addon.Core.utils.PrintError(Addon.Core.utils.GetString("MSG_RECORD_FAILED")) end
        return false, Addon.Core.utils.GetString("MSG_RECORD_FAILED")
    end

    local record, merged = M.storage.AddRecord(
        mapName, position.x, position.y, position.z, position.source)

    if not record then
        if not silent then Addon.Core.utils.PrintError(Addon.Core.utils.GetString("MSG_RECORD_FAILED")) end
        return false, Addon.Core.utils.GetString("MSG_RECORD_FAILED")
    end

    -- 记录成功时不再输出聊天提示：
    -- 挖掘过程中频繁记录，每次弹一条消息会刷屏。
    -- 失败仍然提示（上面那段），因为那是需要玩家注意的异常。
    return true
end

function DigDetection.OnSniffed(eventCode, a1, a2)
    if not DigDetection.sniffing then return end

    local entry = DigDetection.captured[eventCode]
    if not entry then
        entry = { count = 0, samples = {} }
        DigDetection.captured[eventCode] = entry
    end
    entry.count = entry.count + 1

    if #entry.samples < 2 then
        table.insert(entry.samples, string.format("%s(%s)",
            tostring(a1), type(a1) == "number" and "num" or type(a1)))
    end

    if entry.count > 50 then entry.count = 50; entry.capped = true end
end

function DigDetection.RegisterSlashCommands()
    local Cmd = Addon.Core.commandManager
    if not Cmd then return end    -- 命令系统未加载时跳过（如单元测试环境）

    local U   = Addon.Core.utils
    local mod = "AntiquitiesMap"

    -- 查询
    Cmd.Register("count", function()
        U.PrintCount()
    end, U.GetString("CMD_HELP_COUNT"), mod, 10)

    Cmd.Register("list", function()
        Addon.ListMaps()
    end, U.GetString("CMD_HELP_LIST"), mod, 20)

    -- 诊断
    Cmd.Register("debug", function()
        U.PrintDebug()
    end, U.GetString("CMD_HELP_DEBUG"), mod, 30)

    -- 删除
    Cmd.Register("del", function(rest)
        Addon.DeleteNearest(tonumber(rest) or 50)
    end, U.GetString("CMD_HELP_DEL"), mod, 40)

    -- clear / clearall 直接执行，不再要求 yes 确认
    Cmd.Register("clear", function()
        Addon.ClearCurrentMap()
    end, U.GetString("CMD_HELP_CLEAR"), mod, 50)

    Cmd.Register("clearall", function()
        U.Print(U.GetString("MSG_CLEARED_ALL"), M.storage.ClearAll())
    end, U.GetString("CMD_HELP_CLEARALL"), mod, 60)
end

------------------------------------------------------------
-- 轮询条件判断
--
-- 只在满足全部条件时才进行定时更新，避免无谓的每帧开销：
--   1. 当前角色已学考古技能
--   2. 位于户外大世界（非地牢 / 非战场 / 非 AVA）
--   3. 不在 PvP 区域
------------------------------------------------------------

--- 考古技能线是否已学。
---
--- ── 为什么不能只按英文名匹配 ──
--- 中文客户端的技能线名是"古物"，不是 "Antiquities"。
--- 按名字匹配必须同时认得各语言写法。
---
--- ── 判断方式 ──
--- 遍历技能线，找名字匹配的那条，用 GetSkillLineInfo 返回的
--- 等级字段判断是否已学（> 0）。
---
--- 匹配关键词覆盖：Antiquities（英）/ 古物（中）/ 上古文物（中备用）
--- 结果缓存，换角色时自动失效。
--- 安全获取某类技能线的数量。
---
--- GetNumSkillLines 的正确签名是 GetNumSkillLines(skillType)，
--- 不传参数会返回一个无意义的总数（且各返回字段全为空）。
function DigDetection.GetNumSkillLinesSafe(skillType)
    if type(GetNumSkillLines) ~= "function" then return 0 end

    local ok, n = pcall(GetNumSkillLines, skillType)
    if ok and type(n) == "number" then return n end
    return 0
end

--- 考古技能线是否已学。
---
--- ── 为什么不能按名字匹配 ──
--- 中文客户端里技能线名是"古物"，且 GetSkillLineInfo 的
--- 返回值里名字字段可能为空（取决于客户端/版本）。
--- 按名字匹配不可靠。
---
--- ── 正确做法 ──
--- 古物技能线属于 SKILL_TYPE_WORLD(4)。
--- GetSkillLineInfo(skillType, index) 返回：
---   1) name        技能线名
---   2) rank        已学等级（0 = 未学）
---   3) discovered  是否已发现
---   4) skillLineId 技能线 ID
--- 遍历 WORLD 类型，找名字匹配的，用 rank > 0 判断已学。
--- 若名字取不到，则退化为"任意 WORLD 技能线 rank > 0 中含古物 ID"。
--- 古物技能线的 ID。
---
--- 实测（中文客户端）：
---   索引4 名称="探知" 等级=10 ID=155    ← Scrying
---   索引5 名称="挖取" 等级=10 ID=157    ← Excavation
---
--- ID 与语言无关，比按名字匹配可靠得多。
--- 注意"探知"不是"占卜"、"挖取"不是"挖掘"，所以按名字匹配
--- 中文时很容易漏掉——用 ID 就没这个问题。
DigDetection.ANTIQUITY_SKILL_LINE_IDS = {
    [155] = "探知",   -- Scrying
    [157] = "挖取",   -- Excavation
}

--- 考古技能是否已学。
---
--- 判定：探知(155) 和 挖取(157) 都必须【已学】且等级 > 0。
---
--- ⚠ 不能只用 rank > 0 判断：
---   未学的技能线 rank 也会返回 1（占位值），
---   必须同时看 GetSkillLineInfo 的第 4 个返回值 discovered。
---   实测（未学考古的角色）：
---     探知 -> rank=1, discovered=false
---     挖取 -> rank=1, discovered=false
---   只看 rank 会把「没学」误判成「已学」。
---
--- 结果按角色缓存，换角色自动失效。
function DigDetection.IsAntiquitySkillUnlocked()
    -- 缓存：同一角色不用反复遍历
    local charKey = DigDetection.GetCharacterKey()
    if DigDetection.skillCache and DigDetection.skillCache.key == charKey then
        return DigDetection.skillCache.unlocked
    end

    local hasScrying    = false   -- 155 探知 / Scrying
    local hasExcavation = false   -- 157 挖取 / Excavation

    if type(GetSkillLineInfo) == "function" then
        local WORLD = rawget(_G, "SKILL_TYPE_WORLD") or 4
        local num   = DigDetection.GetNumSkillLinesSafe(WORLD)

        for i = 1, num do
            -- 返回: name, rank, discovered, skillLineId, ...
            local r = { pcall(GetSkillLineInfo, WORLD, i) }

            if r[1] then
                local rank       = r[3]
                local discovered = r[4]
                local id         = r[5]

                -- discovered 才是「是否已学」，rank 单独不可靠
                if discovered == true and type(rank) == "number" and rank > 0 then
                    if id == 155 then hasScrying    = true end
                    if id == 157 then hasExcavation = true end
                end
            end
        end
    end

    local unlocked = hasScrying and hasExcavation

    DigDetection.skillCache = { key = charKey, unlocked = unlocked }
    return unlocked
end

function DigDetection.GetCharacterKey()
    local name, account = "?", "?"

    if type(GetUnitName) == "function" then
        local ok, n = pcall(GetUnitName, "player")
        if ok and type(n) == "string" then name = n end
    end

    if type(GetDisplayName) == "function" then
        local ok, a = pcall(GetDisplayName)
        if ok and type(a) == "string" then account = a end
    end

    return account .. "/" .. name
end

--- 当前地图内容类型（取不到时返回 MAP_CONTENT_NONE）。
function DigDetection.GetMapContentTypeSafe()
    if type(GetMapContentType) ~= "function" then
        return rawget(_G, "MAP_CONTENT_NONE") or 0
    end

    local ok, v = pcall(GetMapContentType)
    if ok and type(v) == "number" then return v end
    return rawget(_G, "MAP_CONTENT_NONE") or 0
end

--- 是否位于户外大世界（排除地牢 / 战场 / AVA）。
function DigDetection.IsInOutdoorWorld()
    local t = DigDetection.GetMapContentTypeSafe()

    local DUNGEON   = rawget(_G, "MAP_CONTENT_DUNGEON")
    local BATTLE    = rawget(_G, "MAP_CONTENT_BATTLEGROUND")
    local AVA       = rawget(_G, "MAP_CONTENT_AVA")

    if DUNGEON and t == DUNGEON then return false end
    if BATTLE  and t == BATTLE  then return false end
    if AVA     and t == AVA     then return false end

    return true
end

--- 是否在 PvP 区域。
---
--- 判断依据：
---   · 地图内容类型为 AVA / 战场
---   · 或 IsPlayerInAvAWorld() 为真
function DigDetection.IsInPvP()
    local t = DigDetection.GetMapContentTypeSafe()

    local AVA    = rawget(_G, "MAP_CONTENT_AVA")
    local BATTLE = rawget(_G, "MAP_CONTENT_BATTLEGROUND")

    if AVA    and t == AVA    then return true end
    if BATTLE and t == BATTLE then return true end

    if type(IsPlayerInAvAWorld) == "function" then
        local ok, v = pcall(IsPlayerInAvAWorld)
        if ok and v then return true end
    end

    return false
end

--- 地图标点模块是否应该轮询：技能 + 户外 + 非 PvP。
function DigDetection.ShouldPoll()
    if not DigDetection.IsAntiquitySkillUnlocked() then return false end
    if not DigDetection.IsInOutdoorWorld()        then return false end
    if DigDetection.IsInPvP()                     then return false end
    return true
end

------------------------------------------------------------
-- 初始化
------------------------------------------------------------
function DigDetection.Initialize()
    DigDetection.lastEventAt  = nil
    DigDetection.lastRecordAt = nil

    -- 主路径：交互钩子 + INTERACTION_ANTIQUITY_DIG_SPOT
    local hookOk = DigDetection.RegisterInteractionHook()

    -- 辅助路径：古物场景 StateChange
    DigDetection.RegisterDigScenes()

    if not hookOk then
        Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_EVENT_MISSING"))
    end

    DigDetection.RegisterSlashCommands()
end
