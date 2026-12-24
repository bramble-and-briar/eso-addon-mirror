--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesMap/AntiquitiesMap.lua -- 古物标点模块入口

    ══════════════════════════════════════════════════════════════
    职责
    ══════════════════════════════════════════════════════════════

    本模块只做一件事：记录古物挖掘点位，并在罗盘与 3D 世界中标记。

    它对外提供两样东西：
      · M.settings    本模块的设置表（挂在当前账号/服务器的 settings 下）
      · M.RegisterModule(name, tbl)  内部组件注册

    ══════════════════════════════════════════════════════════════
    子组件（按初始化顺序）
    ══════════════════════════════════════════════════════════════

        storage       存档读写、去重合并
        index         空间索引（100m 网格）
        layout        pin 外观（图标/颜色/大小）
        excavationDetection  挖掘检测 + 坐标抓取
        compassPins   罗盘标记
        worldPins     3D 光柱
        pinsDriver    统一渲染驱动
        options       设置面板

    ══════════════════════════════════════════════════════════════
    对外 API（供其他模块调用）
    ══════════════════════════════════════════════════════════════

        M.GetRecordCount()            当前地图记录数
        M.RecordCurrentPosition()     手动记录当前位置
        M.GetSettings()               取设置表

    ══════════════════════════════════════════════════════════════
    未来扩展
    ══════════════════════════════════════════════════════════════

    新功能不要再往这个模块加，而是新建 Modules/<Name>/：
      · 自己注册 Addon.Modules.<Name>
      · 需要点位数据时调 M.GetRecordCount() 之类的公开 API
      · 不要直接访问 M.storage 的内部字段
--]]

local Addon = AethlunaAA
------------------------------------------------------------
-- 模块对象
------------------------------------------------------------
local M = {}
M.__name = "AntiquitiesMap"
M.components = {}

Addon.Modules.AntiquitiesMap = M

------------------------------------------------------------
-- 本模块的默认设置
------------------------------------------------------------
M.defaultSettings = {
    -- ── 总开关 + 分项开关 ──
    --
    -- mapEnabled 控制整个模块：关掉后罗盘和 3D 都不再渲染，
    -- PinsDriver 的定时器也会停止，完全不产生开销。
    mapEnabled        = true,
    compassEnabled    = true,
    worldEnabled      = true,

    -- ── 角色开关 ──
    --
    -- 未列入表里的角色视为启用。
    -- 这样新角色默认就显示标记，玩家不会被"为什么没标记"困惑。
    --   disabledCharacters = { [characterId] = true }
    disabledCharacters = {},

    pinSize           = 64,
    pinIcon           = "shovel",
    pinTexture        = "AethlunaAntiquitiesAssistant/Textures/icon_shovel.dds",
    pinColor          = { r = 127/255, g = 255/255, b = 212/255, a = 1.00 },

    -- ── 罗盘尺寸 ──
    --
    -- compassFollowPinSize = true  → 罗盘跟随「标记大小」(pinSize)
    -- compassFollowPinSize = false → 罗盘用自己的 compassPinSize
    --
    -- 3D 世界标记始终用 pinSize，不受这一项影响。
    compassFollowPinSize = true,
    compassPinSize       = 64,

    -- ── 罗盘颜色 ──
    --
    -- compassFollowPinColor = true → 罗盘用 3D 标记的颜色 (pinColor)
    -- compassFollowPinColor = false → 罗盘用 compassColor
    --
    -- 默认色和 3D 标记的默认色一致（薄荷绿）。
    compassFollowPinColor = true,
    compassColor = { r = 127/255, g = 255/255, b = 212/255, a = 1.00 },

    -- ── 近大远小 ──
    --
    -- 开启后罗盘 pin 的尺寸随距离线性变化：
    --   距离 0            → compassScaleMax（最近、最大）
    --   距离 compassRange → compassScaleMin（最远、最小）
    --
    -- 只影响【罗盘】，不影响 3D 世界标记。
    compassScaleEnabled = true,
    compassScaleMin     = 32,
    compassScaleMax     = 128,

    compassRange      = 256,
    worldRange        = 256,
    compassMode       = nil,
    compassMirror     = false,

    autoRecord        = true,
    showMergedData    = true,
    dedupeRadius      = 15,

    -- 检测到新的合并数据时，自动清空本机自己的点位（所有账号 / 所有服务器）。
    --
    -- 用途：合并工具已经把各方数据汇总进 MergedMapData.lua，
    --       本机继续留着原始点位会造成重复展示和二次合并。
    -- 玩家可以关掉这个开关，保留自己的原始记录。
    clearOwnAfterMerge = true,
    lastMergeHandledAt = 0,   -- 内部：上次自动清空时处理的合并数据时间戳
}

------------------------------------------------------------
-- 组件注册
------------------------------------------------------------
--- 注册子组件。组件会挂到 M 下，并加入本模块的初始化队列。
---
--- 注意：这里不能用 Addon:RegisterModule，因为它的签名是
--- (name, tbl, parent)，而 M 上也有一个同名的 RegisterModule，
--- 两者容易混淆。直接操作更清晰。
function M.RegisterModule(name, tbl)
    assert(type(name) == "string", "component name must be a string")
    assert(type(tbl) == "table", "component '" .. tostring(name) .. "' is not a table")

    M[name] = tbl
    tbl.__name = name
    tbl.__owner = M
    table.insert(M.components, tbl)

    -- 加入全局初始化队列，保证统一的顺序与错误隔离
    table.insert(Addon.modules, tbl)

    return tbl
end

M.RegisterForEvent = M.RegisterModule

------------------------------------------------------------
-- 初始化
------------------------------------------------------------
function M.Initialize()
    -- 子组件已由 Addon:InitializeModules 按注册顺序初始化，
    -- 这里只做模块级的事情。
end

------------------------------------------------------------
-- 对外 API
------------------------------------------------------------

--- 当前地图的记录数
function M.GetRecordCount()
    local mapName = Addon.Core.utils.GetCurrentMapName()
    if not mapName then return 0 end
    local records = M.storage.GetRecords(mapName)
    return records and #records or 0
end

--- 手动记录当前位置
function M.RecordCurrentPosition()
    if M.excavationDetection and M.excavationDetection.Record then
        return M.excavationDetection.Record()
    end
    return false
end

--- 取设置表（其他模块只读取，不要写）
function M.GetSettings()
    return M.settings
end

------------------------------------------------------------
-- 角色开关
--
-- ── 为什么用 GetNumCharacters / GetCharacterInfo ──
-- ESO 在游戏内【可以】枚举同服务器下的所有角色，
-- 这两个 API 是游戏官方接口，可以安全调用。
--
-- 返回值（GetCharacterInfo）：
--   name, gender, classId, raceId, alliance, level, characterId, ...
--                                                    ↑ 第 7 个
--
-- ── 为什么用"禁用表"而不是"启用表" ──
-- 不在表里 = 启用。新角色一出现就默认显示标记，
-- 玩家不会因为忘了配置而看不到标记。
------------------------------------------------------------

--- 角色 ID 是否有效。
---
--- ⚠ characterId 在 ESO 里是【字符串】（形如 "123456"），
---   不是数字。这里两种都接受，避免上游取错类型时静默失效。
--- @return any|nil 有效的 ID，无效返回 nil
local function NormalizeCharId(id)
    if type(id) == "string" and id ~= "" then
        return id
    end
    if type(id) == "number" and id > 0 then
        return tostring(id)
    end
    return nil
end

--- 当前角色的唯一 ID。取不到返回 nil。
function M.GetCurrentCharacterId()
    if type(GetCurrentCharacterId) ~= "function" then return nil end
    local id = GetCurrentCharacterId()
    return NormalizeCharId(id)
end

--- 枚举当前服务器下的所有角色。
--- @return table { { id = string, name = string, current = boolean }, ... }
function M.GetCharacterList()
    local list = {}

    -- ⚠ GetNumCharacters / GetCharacterInfo 需要角色的账户数据已加载。
    --   刚登录那一刻可能返回 0，所以除了这里判空，
    --   设置面板还会在面板打开时重新取一次。
    if type(GetNumCharacters) ~= "function" or type(GetCharacterInfo) ~= "function" then
        return list
    end

    local count = GetNumCharacters()
    if type(count) ~= "number" or count <= 0 then
        return list
    end

    local currentId = M.GetCurrentCharacterId()

    for i = 1, count do
        -- GetCharacterInfo 的返回值顺序（官方定义，多个插件一致）：
        --
        --   1 name (string)
        --   2 gender
        --   3 level
        --   4 classId
        --   5 raceId
        --   6 alliance
        --   7 characterId (string!)
        --   8 locationId
        --
        -- ⚠ characterId 是【字符串】。之前按数字取，取不到就退化成
        --   "扫描最后一个 >0 的整数"，结果所有角色都拿到同一个字段
        --   （level），表现为勾一个全部一起变。
        -- 直接接多返回值：
        --   name, gender, level, classId, raceId, alliance, characterId, locationId
        local rawName, _, _, _, _, _, charIdRaw = GetCharacterInfo(i)
        local charId = NormalizeCharId(charIdRaw)

        if charId then
                local name = rawName
                if type(name) == "string" then
                    local formatted = zo_strformat("<<1>>", name)
                    if type(formatted) == "string" then
                        name = formatted
                    end
                end

                table.insert(list, {
                    id      = charId,
                    name    = name or charId,
                    current = (charId == currentId),
                    index   = i,
                })
            end
    end

    return list
end

--- 角色是否启用（不在禁用表里就算启用）。
function M.IsCharacterEnabled(charId)
    local id = NormalizeCharId(charId)
    if not id then return true end

    local disabled = M.settings and M.settings.disabledCharacters
    if type(disabled) ~= "table" then return true end
    return disabled[id] ~= true
end

--- 当前角色是否启用。
function M.IsCurrentCharacterEnabled()
    local id = M.GetCurrentCharacterId()
    if not id then return true end   -- 取不到 ID 时不禁用，宁可多显示
    return M.IsCharacterEnabled(id)
end

--- 设置某角色启用状态。
function M.SetCharacterEnabled(charId, enabled)
    local id = NormalizeCharId(charId)
    if not id then return end

    local s = M.settings
    if type(s.disabledCharacters) ~= "table" then
        s.disabledCharacters = {}
    end
    if enabled then
        s.disabledCharacters[id] = nil
    else
        s.disabledCharacters[id] = true
    end
end

--- 标记是否应渲染（总开关 + 本角色）。
function M.ShouldRender()
    local s = M.settings
    if not s or s.mapEnabled == false then return false end
    return M.IsCurrentCharacterEnabled()
end
