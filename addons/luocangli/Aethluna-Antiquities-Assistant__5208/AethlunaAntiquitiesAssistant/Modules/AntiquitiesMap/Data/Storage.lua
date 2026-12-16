--[[
    Aethluna Antiquities Assistant
    Data/Storage.lua -- 存档读写、点位去重与覆盖

    ══════════════════════════════════════════════════════════════
    设计要点：只记录"点位"，不记录"古物"
    ══════════════════════════════════════════════════════════════

    同一个挖掘点在不同时间可能挖出不同的古物，
    所以古物名称不是区分维度，位置才是。

    由此得到的规则：
      · 同一张地图上，距离小于「合并半径」的记录 = 同一个挖掘点
      · 同一位置只保留一条，重复记录时坐标和时间戳都覆盖为最新
      · 不做多次采样平均，不需要样本数

    ══════════════════════════════════════════════════════════════
    存档结构（按账号隔离）
    ══════════════════════════════════════════════════════════════

        AAA_SavedVars = {
            version  = 1,
            settings = { ... },              -- 设置：账号共享
            accounts = {
                ["@账号名"] = {              -- 每个账号独立
                    ["NA Megaserver"] = {    -- 每个服务器独立
                        mapData = { [mapName] = { "x,y,z,ts,src", ... } },
                    },
                },
            },
        }

    为什么要按账号隔离：
      · 换账号登录时不应该看到别人的探索记录
      · NA / EU 两个服务器坐标体系不同，混在一起会错位

    为什么设置仍账号共享：
      · 界面语言、pin 大小这类偏好，玩家不希望每次换号重设

    记录字段（逗号分隔，5 个）：
        1 x      世界坐标（米）
        2 y      世界坐标（米）
        3 z      高度（米）
        4 ts     记录时间戳（秒）
        5 src    坐标来源，见 Addon.SOURCE

    兼容性：旧版 6/7 字段格式（含 count、nameId）读取时自动忽略多余字段。
--]]

local Addon = AethlunaAA
local M   = Addon.Modules.AntiquitiesMap

local Storage = {}
M.RegisterModule("storage", Storage)

local CallbackManager = Addon.Core.callbackManager
local Events          = Addon.Core.events

local function GetSettings() return M.settings end

------------------------------------------------------------
-- 重复点位策略
--
-- 判定标准：新观测与已有记录的距离 < settings.dedupeRadius（默认 15 米）。
--
--   false（当前）：命中已有记录时直接返回，不新增也不覆盖。
--                  同一个挖掘点重复记录没有意义，覆盖还会把原有
--                  时间戳刷成最新，让「这个点什么时候挖的」失真。
--   true          ：命中时覆盖坐标和时间戳（旧行为）。
--
-- 改回覆盖行为只需把这个常量置 true，AddRecord 里的覆盖分支保持完整。
--
-- Duplicate dig-site policy. A new observation within dedupeRadius metres
-- of an existing record counts as the same site.
--
--   false (current): return the existing record untouched - no insert,
--                    no overwrite. Overwriting would refresh the
--                    timestamp and lose when the site was really dug.
--   true          : overwrite coordinates and timestamp (old behaviour).
--
-- Flip this to true to restore overwriting; the code path stays intact.
------------------------------------------------------------
local STORAGE_OVERWRITE_DUPLICATE = false

------------------------------------------------------------
-- 账号 / 服务器识别
--
-- 点位数据按「账号 + 服务器」隔离：
--   · 换账号时不应该看到别的账号的探索记录
--   · NA / EU 坐标体系不同，混在一起会错位
------------------------------------------------------------

--- 当前登录账号名（形如 "@Aethluna"）。
--- 未登录/取不到时返回 "unknown"，保证不会崩。
function Storage.GetAccountName()
    local ok, name = pcall(GetDisplayName)
    if ok and type(name) == "string" and name ~= "" then
        return name
    end
    return "unknown"
end

--- 当前服务器名（"NA Megaserver" / "EU Megaserver" 等）。
function Storage.GetServerName()
    local ok, name = pcall(GetWorldName)
    if ok and type(name) == "string" and name ~= "" then
        return name
    end
    return "unknown"
end

--- 取当前账号在当前服务器的数据表 { [mapName] = { "x,y,z,ts,src", ... } }。
---
--- 所有读写点位的地方都必须走这个函数，不要直接碰 AAA_SavedVars。
function Storage.GetDataTable()
    local sv = AAA_SavedVars
    if type(sv) ~= "table" then return {} end

    sv.accounts = sv.accounts or {}

    local account = Storage.GetAccountName()
    local server  = Storage.GetServerName()

    sv.accounts[account] = sv.accounts[account] or {}
    local byServer = sv.accounts[account]

    byServer[server] = byServer[server] or {}
    local bucket = byServer[server]

    bucket.mapData = bucket.mapData or {}
    return bucket.mapData
end

--- 当前账号+服务器的标识，用于日志和诊断
function Storage.GetScopeLabel()
    return string.format("%s @ %s", Storage.GetAccountName(), Storage.GetServerName())
end

------------------------------------------------------------
-- 序列化 / 反序列化
--
-- 格式：x,y,z,ts,src       （5 字段）
--
-- 不再记录 count（样本数）。
-- 同一位置只有一条记录，坐标和时间戳都覆盖为最新一次的值，
-- 不做多次采样平均，只保留最新观测。
------------------------------------------------------------
function Storage.Serialize(record)
    return string.format("%.1f,%.1f,%.1f,%d,%d",
        record.x or 0,
        record.y or 0,
        record.z or 0,
        record.ts or 0,
        record.source or Addon.SOURCE.PLAYER
    )
end

--- 解析一条记录。
---
--- 当前格式：
---   5 字段  x,y,z,ts,src
---
--- 兼容读取旧存档（count 会被忽略，只取前 5 位）：
---   6 字段  x,y,z,ts,src,count              中间版本
---   7 字段  x,y,z,ts,src,nameId,count       更老的版本
function Storage.Deserialize(str, isMerged)
    if type(str) ~= "string" then return nil end

    local parts = {}
    for part in string.gmatch(str, "[^,]+") do
        table.insert(parts, part)
    end
    if #parts < 2 then return nil end

    local x = tonumber(parts[1])
    local y = tonumber(parts[2])
    if not x or not y then return nil end

    local z      = tonumber(parts[3]) or 0
    local ts     = tonumber(parts[4]) or 0
    local source = tonumber(parts[5]) or Addon.SOURCE.PLAYER

    -- 第 6、7 位（count / nameId）一律忽略：当前格式不再使用
    return {
        x = x, y = y, z = z,
        ts = ts, source = source,
        merged = isMerged and true or false,
    }
end

------------------------------------------------------------
-- 初始化
------------------------------------------------------------
function Storage.Initialize()
    AAA_SavedVars = AAA_SavedVars or {}

    local sv = AAA_SavedVars
    sv.version = sv.version or Addon.DATA_VERSION
    sv.names   = nil   -- 旧版遗留字段，不再使用

    sv.accounts = sv.accounts or {}

    -- 设置：先把本模块的默认值合并进全局默认表，再补齐存档缺失项
    for key, default in pairs(M.defaultSettings) do
        if Addon.defaultSettings[key] == nil then
            Addon.defaultSettings[key] = default
        end
    end

    sv.settings = sv.settings or {}
    for key, default in pairs(Addon.defaultSettings) do
        if sv.settings[key] == nil then
            if type(default) == "table" then
                sv.settings[key] = Addon.Core.utils.DeepCopy(default)
            else
                sv.settings[key] = default
            end
        end
    end
    M.settings = sv.settings

    -- 这两项固定开启：旧存档里如果被关过，这里强制纠正回来。
    -- 它们没有对应的 UI 开关了，留着 false 会让用户以为是 bug。
    sv.settings.autoRecord     = true
    sv.settings.showMergedData = true

    -- 默认配色：薄荷绿（127, 255, 212）
    -- 图标和 3D 光柱都会用这个颜色着色。
    -- 设为纯白（1,1,1）则保持贴图原色不着色。
    if type(sv.settings.pinColor) ~= "table" then
        sv.settings.pinColor = { r = 127/255, g = 255/255, b = 212/255, a = 1.00 }
    end

    -- 解码缓存
    Storage.decoded      = {}
    Storage.decodedOwn   = {}
    Storage.decodedMerge = {}

    Storage.LoadMergedData()
    Storage.RebuildAllIndexes()

    Storage.RegisterEvents()
    Storage.ReportMergedStatus()
end

function Storage.RegisterEvents()
    CallbackManager.RegisterForEvent(Events.SETTING_CHANGED, function(_, setting)
        if setting == "showMergedData" then
            Storage.RebuildAllIndexes()
        end
    end)
end

------------------------------------------------------------
-- 合并数据包
------------------------------------------------------------
--- 清空【所有账号、所有服务器】的点位。
---
--- 与 ClearAll 的区别：
---   ClearAll          只清当前账号 + 当前服务器（玩家主动清理本角色数据）
---   ClearAllAccounts  清掉整个 accounts 表（仅供手动/调试使用，不参与自动流程）
---
--- 设置项不受影响（语言、pin 大小等仍然保留）。
--- @return number 被清除的记录总数
function Storage.ClearAllAccounts()
    local sv = AAA_SavedVars
    if type(sv) ~= "table" then return 0 end

    local count = 0
    if type(sv.accounts) == "table" then
        for _, byServer in pairs(sv.accounts) do
            if type(byServer) == "table" then
                for _, bucket in pairs(byServer) do
                    if type(bucket) == "table" and type(bucket.mapData) == "table" then
                        for _, rawList in pairs(bucket.mapData) do
                            if type(rawList) == "table" then
                                count = count + #rawList
                            end
                        end
                    end
                end
            end
        end
    end

    sv.accounts = {}

    Storage.decoded    = {}
    Storage.decodedOwn = {}
    CallbackManager.FireCallbacks(Events.DATA_CLEARED, nil)

    return count
end

--- 只清掉"合并数据里已经有"的本机点位。
---
--- 与 ClearAllAccounts 的区别：
---   ClearAllAccounts   清空全部本机记录（不问内容）
---   PruneCoveredRecords 逐点比对，只有合并数据里存在同位置的点才删
---
--- 为什么这样更安全：
---   玩家本机可能记录了一些合并包里还没有的点（比如自己刚挖的、
---   别人还没导出给你的）。整体清空会把这些新记录一并丢掉，
---   而逐点比对只会删掉"重复"的那些，独有记录保留。
---
--- 比对半径用 settings.dedupeRadius（默认 15 米），
--- 与显示层的去重保持同一标准。
--- @return number pruned 删掉的记录数, number kept 保留的记录数
function Storage.PruneCoveredRecords()
    local sv = AAA_SavedVars
    if type(sv) ~= "table" or type(sv.accounts) ~= "table" then
        return 0, 0
    end

    local settings = GetSettings()
    local radius   = tonumber(settings.dedupeRadius) or 15
    local radiusSq = radius * radius

    local pruned = 0
    local kept   = 0

    for _, byServer in pairs(sv.accounts) do
        if type(byServer) == "table" then
            for _, bucket in pairs(byServer) do
                if type(bucket) == "table" and type(bucket.mapData) == "table" then
                    for mapName, rawList in pairs(bucket.mapData) do
                        if type(rawList) == "table" then
                            local mergedList = Storage.decodedMerge[mapName]
                            local survivors  = {}

                            for _, entry in ipairs(rawList) do
                                local record = Storage.Deserialize(entry, false)
                                local covered = false

                                if record and mergedList then
                                    for _, mrec in ipairs(mergedList) do
                                        local dx = mrec.x - record.x
                                        local dy = mrec.y - record.y
                                        if dx * dx + dy * dy <= radiusSq then
                                            covered = true
                                            break
                                        end
                                    end
                                end

                                if covered then
                                    pruned = pruned + 1
                                else
                                    table.insert(survivors, entry)
                                    kept = kept + 1
                                end
                            end

                            -- 全删光的整张地图键一起清掉
                            if #survivors > 0 then
                                bucket.mapData[mapName] = survivors
                            else
                                bucket.mapData[mapName] = nil
                            end
                        end
                    end
                end
            end
        end
    end

    -- 缓存失效，下次读取会重新计算
    Storage.decoded    = {}
    Storage.decodedOwn = {}

    return pruned, kept
end

function Storage.LoadMergedData()
    -- 云端合并数据挂在 AethlunaAA.MergedMapData 下
    -- （见 Core/Namespace.lua 与 Data/MergedMapData.lua）
    local merged = AethlunaAA and AethlunaAA.MergedMapData
    if type(merged) ~= "table" or type(merged.mapData) ~= "table" then
        Storage.hasMergedData      = false
        Storage.mergedMeta         = nil
        Storage.mergedRecordCount  = 0
        return
    end

    Storage.hasMergedData = true
    Storage.mergedMeta = {
        generatedAt = merged.generatedAt or 0,
        sourceFiles = merged.sourceFiles or 0,
        toolVersion = merged.toolVersion or "?",
    }

    local count = 0
    Storage.decodedMerge = {}
    for mapName, list in pairs(merged.mapData) do
        if type(list) == "table" then
            local records = {}
            for _, entry in ipairs(list) do
                local record = Storage.Deserialize(entry, true)
                if record then
                    table.insert(records, record)
                    count = count + 1
                end
            end
            if #records > 0 then
                Storage.decodedMerge[mapName] = records
            end
        end
    end
    Storage.mergedRecordCount = count

    -- ── 清理被合并数据覆盖的本机点位 ──
    --
    -- 不是整体清空，而是逐点比对：
    -- 只有当合并数据里存在同位置（距离 < dedupeRadius）的点时，
    -- 才删掉本机那条记录。本机独有的点会保留。
    --
    -- 只在"这份合并数据是新的"时做一次，避免重复加载时反复清理。
    -- 判断依据：合并数据的 generatedAt 比上次处理过的更大。
    if GetSettings().clearOwnAfterMerge then
        local stamp   = Storage.mergedMeta.generatedAt or 0
        local handled = GetSettings().lastMergeHandledAt or 0

        if stamp > handled then
            local pruned, kept = Storage.PruneCoveredRecords()

            AAA_SavedVars.settings.lastMergeHandledAt = stamp

            if pruned > 0 then
                Addon.Core.utils.Print(
                    Addon.Core.utils.GetString("MSG_OWN_CLEARED_AFTER_MERGE"),
                    pruned, kept)
            end

            if M.index and M.index.Invalidate then
                M.index.Invalidate()
            end
        end
    end
end

function Storage.ReportMergedStatus()
    if not Storage.hasMergedData then
        Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_MERGED_EMPTY"))
        return
    end
    local mapCount = 0
    for _ in pairs(Storage.decodedMerge) do mapCount = mapCount + 1 end
    Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_MERGED_LOADED"),
        Storage.mergedRecordCount, mapCount,
        Addon.Core.utils.FormatTimestamp(Storage.mergedMeta.generatedAt))
end

------------------------------------------------------------
-- 索引构建
------------------------------------------------------------
function Storage.GetOwnRecords(mapName)
    if Storage.decodedOwn[mapName] then
        return Storage.decodedOwn[mapName]
    end

    local records = {}
    local raw = Storage.GetDataTable()[mapName]
    if type(raw) == "table" then
        for _, entry in ipairs(raw) do
            local record = Storage.Deserialize(entry, false)
            if record then
                table.insert(records, record)
            end
        end
    end
    Storage.decodedOwn[mapName] = records
    return records
end

function Storage.GetMergedRecords(mapName)
    if not GetSettings().showMergedData then return nil end
    return Storage.decodedMerge[mapName]
end

--- 某张地图上的全部可见记录（自有 + 合并，已去重）。
---
--- ── 为什么要去重 ──
--- 自有记录和合并记录是两张独立的表；同一位置可能各有一条，
--- 显示时就会叠出两个光柱。
--- 此外，早期版本重复记录没有正确合并，存档里也可能残留多条同位置记录。
---
--- ── 去重规则 ──
--- 把自有与合并记录合在一起后，按位置聚类：
--- 距离 < dedupeRadius 的视为同一个点位，只保留【时间戳最新】的那条。
--- 时间戳相同时保留先出现的（自有记录排在前面）。
---
--- 结果缓存到 Storage.decoded，记录增删时会失效重算，
--- 所以"初始化"和"点位更新"两个时机都会重新去重。
function Storage.GetRecords(mapName)
    if not mapName then return nil end
    if Storage.decoded[mapName] then
        return Storage.decoded[mapName]
    end

    local settings = GetSettings()
    local radius   = tonumber(settings.dedupeRadius) or 15

    -- ── 1. 收集全部记录（自有在前，合并在后）──
    local all = {}

    for _, record in ipairs(Storage.GetOwnRecords(mapName)) do
        table.insert(all, record)
    end

    local mergedRecords = Storage.GetMergedRecords(mapName)
    if mergedRecords then
        for _, record in ipairs(mergedRecords) do
            table.insert(all, record)
        end
    end

    -- ── 2. 按位置去重：保留时间戳最新的 ──
    local kept = {}

    for _, record in ipairs(all) do
        local slot = nil

        for index, existing in ipairs(kept) do
            local dist = Addon.Core.utils.Distance2D(
                existing.x, existing.y, record.x, record.y)
            if dist < radius then
                slot = index
                break
            end
        end

        if slot then
            -- 同位置已有：时间戳更新的替换掉旧的
            if (record.ts or 0) > (kept[slot].ts or 0) then
                kept[slot] = record
            end
        else
            table.insert(kept, record)
        end
    end

    Storage.decoded[mapName] = kept
    return kept
end

function Storage.GetMapNames()
    local names, seen = {}, {}
    for mapName in pairs(Storage.GetDataTable()) do
        if not seen[mapName] then
            seen[mapName] = true
            table.insert(names, mapName)
        end
    end
    if GetSettings().showMergedData then
        for mapName in pairs(Storage.decodedMerge) do
            if not seen[mapName] then
                seen[mapName] = true
                table.insert(names, mapName)
            end
        end
    end
    table.sort(names)
    return names
end

function Storage.RebuildAllIndexes()
    Storage.decoded    = {}
    Storage.decodedOwn = {}
    if M.index then
        M.index.Rebuild()
    end
end

------------------------------------------------------------
-- 记录写入（纯位置去重）
------------------------------------------------------------
--- 在指定地图上找距离 (x,y) 最近的记录
function Storage.FindNearest(mapName, x, y, maxDistance)
    local records = Storage.GetRecords(mapName)
    if not records then return nil end

    local best, bestDist = nil, math.huge
    for _, record in ipairs(records) do
        local dist = Addon.Core.utils.Distance2D(record.x, record.y, x, y)
        if dist < bestDist then
            bestDist = dist
            best     = record
        end
    end

    if maxDistance and bestDist > maxDistance then
        return nil, bestDist
    end
    return best, bestDist
end

--- 新增一条记录。
--- 同一张地图上，合并半径内已有的记录会被视为同一个挖掘点，做加权均值。
--- 不看古物名称 —— 同一个点可能挖出不同古物，位置才是身份。
--- @return record|nil, boolean merged
function Storage.AddRecord(mapName, x, y, z, source)
    if not mapName or not x or not y then return nil, false end

    local settings = GetSettings()
    local radius   = tonumber(settings.dedupeRadius) or 15
    source         = source or Addon.SOURCE.PLAYER

    local dataTable = Storage.GetDataTable()
    dataTable[mapName] = dataTable[mapName] or {}
    local rawList = dataTable[mapName]

    -- ── 1. 先在自己记录的里找 ──
    local ownRecords = Storage.GetOwnRecords(mapName)
    local targetIndex, targetDist = nil, math.huge

    for index, record in ipairs(ownRecords) do
        local dist = Addon.Core.utils.Distance2D(record.x, record.y, x, y)
        if dist < radius and dist < targetDist then
            targetDist  = dist
            targetIndex = index
        end
    end

    local now = GetTimeStamp()

    -- ── 已有同位置记录：跳过，不做任何改动 ──
    --
    -- 当前策略：判定为同一个点位时直接返回，既不新增也不覆盖。
    -- 理由：同一个挖掘点重复记录没有意义，覆盖还会把原有观测的
    -- 时间戳刷成最新，让"这个点什么时候挖的"失去参考价值。
    --
    -- 下面保留完整的覆盖逻辑，由 STORAGE_OVERWRITE_DUPLICATE 控制。
    -- 想改回"覆盖"行为时，把这个常量置 true 即可，不用改代码结构。
    --
    -- Current policy: when a new dig is judged to be the same site,
    -- return immediately - do not insert, do not overwrite. Overwriting
    -- would refresh the original timestamp and lose the information about
    -- when that site was actually dug.
    --
    -- The overwrite path below is kept intact and gated by
    -- STORAGE_OVERWRITE_DUPLICATE so the behaviour can be flipped back
    -- without restructuring the code.
    if targetIndex and not STORAGE_OVERWRITE_DUPLICATE then
        -- 命中已有记录，直接返回原记录，不做任何写入
        -- Hit an existing record: return it untouched, write nothing.
        return ownRecords[targetIndex], true
    end

    -- ── 已有同位置记录：直接覆盖（仅在开关打开时执行）──
    --
    -- 不做多次采样平均，也不累加权重。
    -- 同一位置永远只有一条记录，坐标和时间戳都是最近一次的观测值，
    -- 不做多次采样平均，只保留最新观测。
    if targetIndex then
        local record = ownRecords[targetIndex]

        record.x = x
        record.y = y
        record.z = z or 0
        record.ts = now
        if source < (record.source or Addon.SOURCE.PLAYER) then
            record.source = source
        end

        rawList[targetIndex] = Storage.Serialize(record)

        Storage.decoded[mapName] = nil
        CallbackManager.FireCallbacks(Events.RECORD_UPDATED, mapName, record)
        return record, true
    end

    -- ── 2. 自己没记录，但合并数据里有同位置的 ──
    --
    -- 合并数据是别的玩家上传的，坐标可能有偏差。这里分两种策略：
    --
    --   STORAGE_OVERWRITE_DUPLICATE = false（当前）：
    --     视为同一个挖掘点，直接返回合并记录，什么都不写。
    --     这样反复挖同一个点不会产生任何存档变化。
    --   STORAGE_OVERWRITE_DUPLICATE = true：
    --     在自己这边新增一条，时间戳取最新观测，位置用本次观测，
    --     让点位逐步校准到玩家实际挖的位置。
    --
    -- Merged records come from other players and may be slightly off.
    --   false (current): treat it as the same site and return the merged
    --                    record untouched - nothing is written, so digging
    --                    the same spot repeatedly changes nothing.
    --   true          : add an own record with the latest observation so
    --                    the position drifts towards where you actually dig.
    local mergedRecords = Storage.decodedMerge and Storage.decodedMerge[mapName]

    if mergedRecords then
        for _, mrec in ipairs(mergedRecords) do
            local dist = Addon.Core.utils.Distance2D(mrec.x, mrec.y, x, y)
            if dist < radius then
                if not STORAGE_OVERWRITE_DUPLICATE then
                    -- 命中合并点，直接返回，不写入
                    -- Hit a merged site: return it, write nothing.
                    return mrec, true
                end

                -- 找到了已有的合并点：在自己这边也记一条，
                -- 时间戳用最新观测，位置用本次观测
                local record = {
                    x = x, y = y, z = z or 0,
                    ts = now,
                    source = source,
                    merged = false,
                }
                table.insert(rawList, Storage.Serialize(record))
                table.insert(ownRecords, record)

                Storage.decoded[mapName] = nil
                CallbackManager.FireCallbacks(Events.RECORD_UPDATED, mapName, record)
                return record, true
            end
        end
    end

    -- ── 3. 全新的点：追加 ──
    local record = {
        x = x, y = y, z = z or 0,
        ts = now,
        source = source,
        merged = false,
    }
    table.insert(rawList, Storage.Serialize(record))
    table.insert(ownRecords, record)

    Storage.decoded[mapName] = nil
    CallbackManager.FireCallbacks(Events.RECORD_ADDED, mapName, record)
    return record, false
end

------------------------------------------------------------
-- 删除
------------------------------------------------------------
function Storage.DeleteRecord(mapName, record)
    local rawList = Storage.GetDataTable()[mapName]
    if not rawList then return false end

    -- 按坐标匹配，避免序列化格式差异导致删不掉
    for index, entry in ipairs(rawList) do
        local parsed = Storage.Deserialize(entry, false)
        if parsed and parsed.x == record.x and parsed.y == record.y then
            table.remove(rawList, index)
            break
        end
    end

    if #rawList == 0 then
        Storage.GetDataTable()[mapName] = nil
    end

    Storage.decoded[mapName]    = nil
    Storage.decodedOwn[mapName] = nil
    CallbackManager.FireCallbacks(Events.RECORD_DELETED, mapName, record)
    return true
end

--- 删除距离 (x,y) 最近的一条自有记录
function Storage.DeleteNearest(mapName, x, y, maxDistance)
    local records = Storage.GetOwnRecords(mapName)
    local best, bestDist = nil, math.huge
    for _, record in ipairs(records) do
        local dist = Addon.Core.utils.Distance2D(record.x, record.y, x, y)
        if dist < bestDist then
            bestDist = dist
            best     = record
        end
    end
    if not best then return nil, nil end
    if maxDistance and bestDist > maxDistance then
        return nil, bestDist
    end
    Storage.DeleteRecord(mapName, best)
    return best, bestDist
end

function Storage.ClearMap(mapName)
    local count = 0
    local rawList = Storage.GetDataTable()[mapName]
    if rawList then
        count = #rawList
        Storage.GetDataTable()[mapName] = nil
    end
    Storage.decoded[mapName]    = nil
    Storage.decodedOwn[mapName] = nil
    CallbackManager.FireCallbacks(Events.DATA_CLEARED, mapName)
    return count
end

function Storage.ClearAll()
    -- 只清空当前账号 + 当前服务器的数据，
    -- 不要动其他账号的记录（那是别人的探索成果）。
    local dataTable = Storage.GetDataTable()

    local count = 0
    for _, rawList in pairs(dataTable) do
        count = count + #rawList
    end

    for mapName in pairs(dataTable) do
        dataTable[mapName] = nil
    end

    Storage.decoded    = {}
    Storage.decodedOwn = {}
    CallbackManager.FireCallbacks(Events.DATA_CLEARED, nil)
    return count
end

------------------------------------------------------------
-- 统计
------------------------------------------------------------
function Storage.GetStatistics()
    local ownCount, mergedCount = 0, 0
    local mapSet = {}

    for mapName, rawList in pairs(Storage.GetDataTable()) do
        ownCount = ownCount + #rawList
        mapSet[mapName] = true
    end
    if GetSettings().showMergedData then
        for mapName, records in pairs(Storage.decodedMerge) do
            mergedCount = mergedCount + #records
            mapSet[mapName] = true
        end
    end

    return ownCount, mergedCount, Addon.Core.utils.TableSize(mapSet)
end
