--[[
    Aethluna Antiquities Assistant
    UI/Options.lua -- 设置面板（LAM）、命令辅助函数、统计窗口
--]]

local Addon = AethlunaAA
local M   = Addon.Modules.AntiquitiesMap

local Options = {}
M.RegisterModule("options", Options)
Addon.options = Options

local Utils           = Addon.Core.utils
local CallbackManager = Addon.Core.callbackManager
local Events          = Addon.Core.events

------------------------------------------------------------
-- 设置变更通知
------------------------------------------------------------
local function NotifyChange(setting, value)
    CallbackManager.FireCallbacks(Events.SETTING_CHANGED, setting, value)
end

------------------------------------------------------------
-- 命令辅助
------------------------------------------------------------

function Addon.Core.utils.PrintCount()
    local own, merged, maps = M.storage.GetStatistics()
    Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_COUNT"), own + merged, maps)
end

function Addon.ListMaps()
    local mapNames = M.storage.GetMapNames()
    if #mapNames == 0 then
        Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_COUNT"), 0, 0)
        return
    end
    for _, mapName in ipairs(mapNames) do
        local records = M.storage.GetRecords(mapName)
        Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_COUNT_MAP"), mapName, records and #records or 0)
    end
end

function Addon.DeleteNearest(radius)
    local mapName = Addon.Core.utils.GetCurrentMapName()
    if not mapName then
        Addon.Core.utils.PrintError(Addon.Core.utils.GetString("MSG_NO_MAP"))
        return
    end
    local px, py = Addon.Core.utils.GetPlayerWorldPosition()
    if not px then
        Addon.Core.utils.PrintError(Addon.Core.utils.GetString("MSG_RECORD_FAILED"))
        return
    end
    local record, dist = M.storage.DeleteNearest(mapName, px, py, radius)
    if record then
        Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_NEAREST_DELETED"), dist)
    else
        Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_NO_NEAREST"), radius)
    end
end

function Addon.ClearCurrentMap()
    local mapName = Addon.Core.utils.GetCurrentMapName()
    if not mapName then
        Addon.Core.utils.PrintError(Addon.Core.utils.GetString("MSG_NO_MAP"))
        return
    end
    local count = M.storage.ClearMap(mapName)
    Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_CLEARED_MAP"), mapName, count)
end

------------------------------------------------------------
-- 调试输出
------------------------------------------------------------
function Addon.Core.utils.PrintDebug()
    Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_DEBUG_HEADER"))

    local function Line(key, value)
        Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_DEBUG_LINE"), key, tostring(value))
    end

    Line("version", Addon.version)
    Line("language", Addon.GetLanguage())
    Line("mapMode", M.layout.GetMapMode())
    Line("currentMap", tostring(Addon.Core.utils.GetCurrentMapName()))

    -- 记录触发：只看事件，不做位置监测
    Line("digEvent", M.digDetection.GetEventStatusText())
    Line("registered", tostring(M.digDetection.eventRegistered))
    Line("autoRecord", tostring(M.settings.autoRecord))

    Line("hasMergedData", tostring(M.storage.hasMergedData))

    -- 坐标（仅诊断展示）
    local px, py, pz = Addon.Core.utils.GetPlayerWorldPosition()
    Line("playerPos", string.format("%s, %s, %s", tostring(px), tostring(py), tostring(pz)))

    local digX, digY, digZ = M.digDetection.TryGetDigSitePosition()
    Line("digSitePos", string.format("%s, %s, %s", tostring(digX), tostring(digY), tostring(digZ)))

    Line("antiquityName", tostring(M.digDetection.GetAntiquityName()))

    local own, merged, maps = M.storage.GetStatistics()
    Line("records", string.format("own=%d merged=%d maps=%d", own, merged, maps))

    Line("hint", "run /aaa scan for full API dump")
end

--- 渲染诊断：确认 pin 是否真的被创建
function Addon.Core.utils.PrintRenderDebug()
    Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_RENDER_HEADER"))

    local function Line(key, value)
        Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_DEBUG_LINE"), key, tostring(value))
    end

    -- 当前地图与记录数
    local mapName = Addon.Core.utils.GetCurrentMapName()
    Line("currentMap", tostring(mapName))

    local records = M.storage.GetRecords(mapName)
    Line("recordsOnMap", records and #records or 0)

    -- 地图模式
    Line("mapMode", M.layout.GetMapMode())

    -- 罗盘 pin（大地图/小地图标记已移除）
    local compassCount = 0
    if M.compassPins and M.compassPins.activePins then
        for _ in pairs(M.compassPins.activePins) do compassCount = compassCount + 1 end
    end
    Line("compassPins", string.format("disabled=%s pins=%d",
        tostring(M.compassPins and M.compassPins.disabled),
        compassCount))

    -- 3D pin
    if M.worldPins and M.worldPins.GetStatusText then
        Line("worldPins", M.worldPins.GetStatusText())
    end

    -- 罗盘：暴露底层原始量，而不是渲染时加工后的值
    if M.compassPins and not M.compassPins.disabled then
        local px2, py2 = Addon.Core.utils.GetPlayerWorldPosition()
        local heading = GetPlayerCameraHeading and GetPlayerCameraHeading() or 0
        if px2 then
            Line("heading",
                string.format("deg=%.1f  raw=%.4f  /2pi=%.4f",
                    math.deg(heading), heading, heading / (2 * math.pi)))

            -- 罗盘容器几何：这是"角度错了"和"位置错了"的分界
            local cont = COMPASS and COMPASS.container
            if cont then
                local cw = cont:GetWidth()
                local ch = cont:GetHeight()
                local cl = cont:GetLeft()
                local cc = cont:GetCenter()
                Line("compassGeom",
                    string.format("w=%s h=%s left=%s center=%s",
                        tostring(cw), tostring(ch), tostring(cl), tostring(cc)))
            else
                Line("compassGeom", "COMPASS.container is nil")
            end

            -- 地图坐标系下的原始量（mode M 用的就是这些）
            local okP, plx, ply, phead = pcall(GetMapPlayerPosition, "player")
            if okP and plx then
                Line("mapPlayer",
                    string.format("localX=%.4f localY=%.4f heading=%.4f(%.1fdeg)",
                        plx, ply, phead or 0, math.deg(phead or 0)))
            else
                Line("mapPlayer", "GetMapPlayerPosition failed")
            end

            local shown = 0
            M.index.ForRecordsInRange(mapName, px2, py2,
                M.settings.compassRange or 256, function(record)
                    if shown >= 3 then return end
                    shown = shown + 1
                    local dx = record.x - px2
                    local dy = record.y - py2

                    local zoneIndex = GetUnitZoneIndex("player")
                    local ok2, tx, ty = pcall(GetNormalizedWorldPosition,
                        zoneIndex, record.x * 100, 0, record.y * 100)

                    Line(string.format("pin%d", shown),
                        string.format("world(%.1f,%.1f) worldBearing=%+.1f  mapLocal=(%s,%s) mapBearing=%s",
                            record.x, record.y,
                            math.deg(math.atan2(dx, dy)),
                            ok2 and string.format("%.4f", tx or -1) or "nil",
                            ok2 and string.format("%.4f", ty or -1) or "nil",
                            (ok2 and okP)
                                and string.format("%+.1f", math.deg(math.atan2(tx - plx, ty - ply)))
                                or "nil"))
                end)
        end
    end

    -- 玩家坐标 vs 记录坐标的距离
    local px, py = Addon.Core.utils.GetPlayerWorldPosition()
    if px and records then
        for i, record in ipairs(records) do
            if i > 3 then break end
            Line(string.format("dist%d", i),
                string.format("(%.1f,%.1f) -> %.1f m",
                    record.x, record.y, Addon.Core.utils.Distance2D(record.x, record.y, px, py)))
        end
    end
end

------------------------------------------------------------
-- 按键绑定辅助
--
-- 面板里只显示当前键位 + 一个跳转按钮，不在面板里改键。
-- 理由参见鉴宝者之眼那边：按键捕获需要专用控件，
-- 在设置面板里抢焦点容易和游戏输入冲突。
------------------------------------------------------------

--- 把 keycode + 修饰键转成可读文本（如 "Ctrl + E"）。
--- 与 AntiquariansEye/Options.lua 里的实现保持一致。
local function FormatKeybind(keycode, m1, m2, m3, m4)
    if not keycode or keycode == 0 then return "" end

    local parts = {}

    local function HasMod(which)
        if type(ZO_Keybindings_DoesKeyMatchAnyModifiers) ~= "function" then
            return false
        end
        local ok, v = pcall(ZO_Keybindings_DoesKeyMatchAnyModifiers,
            which, m1, m2, m3, m4)
        return ok and v == true
    end

    if HasMod(KEY_CTRL)  then parts[#parts + 1] = "Ctrl"  end
    if HasMod(KEY_SHIFT) then parts[#parts + 1] = "Shift" end
    if HasMod(KEY_ALT)   then parts[#parts + 1] = "Alt"   end

    local name
    if type(GetKeyName) == "function" then
        local ok, keyNameId = pcall(GetKeyName, keycode)
        if ok and keyNameId ~= nil then
            if type(GetString) == "function" then
                local ok2, s = pcall(GetString, keyNameId)
                if ok2 and type(s) == "string" and s ~= "" then
                    name = s
                end
            end
            if not name and type(keyNameId) == "string" and keyNameId ~= "" then
                name = keyNameId
            end
        end
    end

    parts[#parts + 1] = name or ("Key" .. tostring(keycode))

    local KEY_COLOR = "|c66ccff"
    local SEP_COLOR = "|cffffff"

    if #parts == 1 then
        return KEY_COLOR .. parts[1] .. "|r"
    end

    local out = {}
    for i, part in ipairs(parts) do
        if i > 1 then
            out[#out + 1] = SEP_COLOR .. " + " .. "|r"
        end
        out[#out + 1] = KEY_COLOR .. part .. "|r"
    end
    return table.concat(out)
end

--- 读取"开关地图显示"当前绑定的按键文本。未绑定时返回 nil。
function Options.GetMapKeybindText()
    if type(GetActionIndicesFromName) ~= "function" then return nil end
    if type(GetActionBindingInfo) ~= "function" then return nil end

    local r = { pcall(GetActionIndicesFromName, "AAA_TOGGLE_MAP") }
    if not r[1] then return nil end

    local layerIndex, categoryIndex, actionIndex = r[2], r[3], r[4]
    if not layerIndex or not categoryIndex or not actionIndex then
        return nil
    end

    for keyIndex = 1, 4 do
        local ok2, keycode, m1, m2, m3, m4 =
            pcall(GetActionBindingInfo, layerIndex, categoryIndex, actionIndex, keyIndex)
        if ok2 and keycode and keycode ~= 0 then
            local text = FormatKeybind(keycode, m1, m2, m3, m4)
            if text ~= "" then return text end
        end
    end

    return nil
end

--- 打开游戏的按键绑定页（Addon Keybinds）。
---
--- 与鉴宝者之眼模块共用同一套实现（Core/KeybindOpen.lua），
--- 逻辑集中在一处，避免各模块重复维护。
function Options.OpenKeybindSettings()
    -- 统一走 Core/KeybindOpen.lua（三个模块共用同一份实现）
    Addon.Core.keybindOpen.Open()
end

------------------------------------------------------------
-- 设置面板
------------------------------------------------------------
function Options.Open()
    -- 统一面板由 Core/Options.lua 管理
    Addon.Core.options.Open()
end

function Options.Initialize()
    -- 延迟 300ms 注册选项组，晚于 AntiquariansEye 的 150ms，
    -- 保证统一面板里"鉴宝者之眼"排在"古物地图标点"之前。
    zo_callLater(function()
        Options.BuildPanel()
    end, 300)
end

function Options.BuildPanel()
    -- LibAddonMenu-2.0 由 manifest 的
    --   ## DependsOn: LibAddonMenu-2.0>=43
    -- 保证存在：版本不满足时游戏根本不会加载本插件。
    -- 所以这里不需要再判空。
    local LAM = LibAddonMenu2

    local function S(tag) return Addon.Core.utils.GetString(tag) end

    local panelData = {
        type             = "panel",
        name             = S("MAP_PANEL_NAME"),
        displayName      = "|c66ccff" .. S("MAP_PANEL_NAME") .. "|r",
        author           = "|c66ccffAethluna|r",
        version          = Addon.version,
        registerForRefresh  = true,
        registerForDefaults = true,
    }

    local options = {}

    ------------------------------------------------------------
    -- 重置（只重置古物地图标点自己的设置）
    --
    -- 遍历 M.defaultSettings 而不是 Addon.defaultSettings：
    -- 后者是所有模块合并后的表，会把鉴宝者之眼和
    -- 通用设置也一起重置了。
    ------------------------------------------------------------
    table.insert(options, {
        type    = "button",
        name    = S("MAP_OPT_RESET"),
        warning = S("MAP_OPT_RESET_WARNING"),
        func    = function()
            -- 统一走 Utils:ResetToDefaults：
            -- 遍历 M.defaultSettings（只含 Map 自己的键），
            -- 以后新增设置项不用改这里。
            Addon.Core.utils.ResetToDefaults(M.defaultSettings, M.settings)

            -- 重置后让驱动重新判定（比如 mapEnabled 变回 true）
            if M.pinsDriver and M.pinsDriver.UpdatePollingState then
                pcall(M.pinsDriver.UpdatePollingState, M.pinsDriver)
            end
            -- 标记外观变了，释放已有 pin 让它按新设置重建
            if M.compassPins and M.compassPins.ReleaseAll then
                pcall(M.compassPins.ReleaseAll, M.compassPins)
            end
            if M.worldPins and M.worldPins.ReleaseAll then
                pcall(M.worldPins.ReleaseAll, M.worldPins)
            end

            local LAM = LibAddonMenu2
            if LAM and LAM.RefreshPanel and Addon.Core.options.PANEL_ID then
                pcall(function()
                    LAM:RefreshPanel(Addon.Core.options.PANEL_ID)
                end)
            end

            Addon.Core.utils.Print(Addon.Core.utils.GetString("MSG_RESET_DONE"))
        end,
        width   = "full",
    })

    table.insert(options, { type = "divider" })


    ------------------------------------------------------------
    -- 角色开关
    --
    -- 用 GetNumCharacters / GetCharacterInfo 枚举同服务器下所有角色。
    -- 用 submenu 折叠，角色多的时候不会把面板撑得很长。
    ------------------------------------------------------------
    local charList = M.GetCharacterList()

    if #charList == 0 then
        -- 拿不到角色列表时用普通 header + 说明，
        -- 不建空 submenu（点开是空的反而让人困惑）。
        table.insert(options, { type = "header", name = S("SEC_CHARACTER_TOGGLE") })
        table.insert(options, {
            type = "description",
            text = S("CHAR_NO_LIST"),
        })

        -- ⚠ GetNumCharacters 在刚登录时可能还没就绪，面板却已经建好了。
        --   这里延迟再试一次：拿到角色了就重建整个面板。
        --   只重试一次，避免角色数据真的缺失时无限循环。
        if not Addon._charRetried then
            Addon._charRetried = true
            zo_callLater(function()
                if #M.GetCharacterList() > 0 then
                    Options.BuildPanel()
                    if Addon.Core.options and Addon.Core.options.Refresh then
                        pcall(Addon.Core.options.Refresh, Addon.Core.options)
                    end
                end
            end, 3000)
        end
    else
        Addon._charRetried = nil
        -- 先按"当前角色在最前，其余按名字"排序，方便玩家找到自己
        table.sort(charList, function(a, b)
            if a.current ~= b.current then return a.current end
            return tostring(a.name) < tostring(b.name)
        end)

        local charControls = {}

        for _, ch in ipairs(charList) do
            local suffix = ch.current and S("CHAR_CURRENT_SUFFIX") or ""
            charControls[#charControls + 1] = {
                type    = "checkbox",
                name    = ch.name .. suffix,
                getFunc = function() return M.IsCharacterEnabled(ch.id) end,
                setFunc = function(value)
                    M.SetCharacterEnabled(ch.id, value)
                    NotifyChange("characterEnabled", ch.id)
                end,
                default = true,
            }
        end

        -- 只用一个 submenu「角色开关」承载所有勾选框。
        -- 不再套「角色开关 header + 角色列表 submenu」两层：
        -- 那样会让勾选框变成三级菜单，按层级规则会被默认收起，
        -- 玩家还得再点一次才能看到。
        table.insert(options, {
            type      = "submenu",
            name      = S("SEC_CHARACTER_TOGGLE"),
            tooltip   = S("DESC_CHARACTERS"),
            controls  = charControls,
            reference = "AAA_Sub_Characters",
        })
    end

    ------------------------------------------------------------
    -- 显示
    --
    -- 面板按"容器"组织，每个容器是可折叠的 submenu，
    -- 这样条目再多也不会把面板拉得很长。
    --
    --   总开关（总是可见）
    --   ├─ 标记外观     尺寸 / 图标 / 颜色
    --   ├─ 3D 标记      显示开关 / 范围
    --   └─ 罗盘标记     显示开关 / 尺寸 / 范围 / 近大远小
    ------------------------------------------------------------
    table.insert(options, { type = "header", name = S("SEC_DISPLAY") })

    -- ── 总开关 ──
    --
    -- 留在最外层：玩家最常用的就是这一项，
    -- 收进子菜单反而多一次点击。
    table.insert(options, {
        type      = "checkbox",
        name      = S("OPT_MAP_ENABLED"),
        tooltip   = S("OPT_MAP_ENABLED_TOOLTIP"),
        getFunc   = function() return M.settings.mapEnabled ~= false end,
        setFunc   = function(value)
            M.settings.mapEnabled = value
            NotifyChange("mapEnabled", value)
        end,
        default   = true,
        -- 快捷键切换后靠这个 reference 精确刷新本勾选框
        reference = "AAA_Opt_MapEnabled",
    })

    ------------------------------------------------------------
    -- 容器：3D 标记
    --
    -- 显示开关、范围，以及标记的外观（尺寸 / 图标 / 颜色）。
    -- 外观项放后面：先给"要不要显示、显示多远"，
    -- 再给"长什么样"。
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type    = "checkbox",
            name    = S("OPT_WORLD_ENABLED"),
            tooltip = S("OPT_WORLD_ENABLED_TOOLTIP"),
            getFunc = function() return M.settings.worldEnabled ~= false end,
            setFunc = function(value)
                M.settings.worldEnabled = value
                NotifyChange("worldEnabled", value)
            end,
            default = true,
        })

        table.insert(sub, {
            type     = "slider",
            name     = S("OPT_WORLD_RANGE"),
            min      = 64,
            max      = 1024,
            step     = 10,
            getFunc  = function() return M.settings.worldRange end,
            setFunc  = function(value)
                M.settings.worldRange = value
                NotifyChange("worldRange", value)
            end,
            default  = 256,
            -- 3D 显示关掉时范围没意义
            disabled = function() return M.settings.worldEnabled == false end,
        })

        table.insert(sub, { type = "divider" })

        -- ── 标记外观 ──
        table.insert(sub, {
            type    = "slider",
            name    = S("OPT_PIN_SIZE"),
            -- 这一项始终有效：3D 标记永远用它。
            min     = 16,
            max     = 256,
            step    = 1,
            getFunc = function() return M.settings.pinSize end,
            setFunc = function(value)
                M.settings.pinSize = value
                NotifyChange("pinSize", value)
            end,
            default = 64,
        })

        -- 用 LAM 自带的 iconpicker：
        --   choices 是贴图路径数组，getFunc/setFunc 都按贴图路径工作。
        --   为了存档里仍然保留可读的 key（shovel/magnifier/...），
        --   这里做一层贴图路径 <-> key 的转换。
        local iconList = M.layout.GetIconList()
        local iconTextures = {}
        local textureToKey = {}

        for _, ic in ipairs(iconList) do
            table.insert(iconTextures, ic.texture)
            textureToKey[ic.texture] = ic.key
        end

        table.insert(sub, {
            type    = "iconpicker",
            name    = S("OPT_PIN_ICON"),
            tooltip = S("OPT_PIN_ICON_TOOLTIP"),
            choices = iconTextures,
            iconSize = 40,
            maxColumns = 4,
            visibleRows = 1,
            getFunc = function()
                return M.layout.GetTextureForIcon(M.settings.pinIcon or "shovel")
            end,
            setFunc = function(texturePath)
                local key = textureToKey[texturePath]
                if not key then return end
                M.settings.pinIcon = key
                M.settings.pinTexture = texturePath
                NotifyChange("pinTexture", texturePath)
            end,
            default = M.layout.GetTextureForIcon("shovel"),
        })

        table.insert(sub, {
            type    = "colorpicker",
            name    = S("OPT_PIN_COLOR"),
            getFunc = function()
                local r, g, b, a = M.layout.GetColor()
                return r, g, b, a
            end,
            setFunc = function(r, g, b, a)
                M.settings.pinColor = { r = r, g = g, b = b, a = a }
                NotifyChange("pinColor", M.settings.pinColor)
            end,
            default = { r = 127/255, g = 255/255, b = 212/255, a = 1.00 },
        })

        table.insert(options, {
            type      = "submenu",
            name      = S("SEC_WORLD_PINS"),
            tooltip   = S("SEC_WORLD_PINS_TOOLTIP"),
            controls  = sub,
            reference = "AAA_Sub_WorldPins",
        })
    end

    ------------------------------------------------------------
    -- 罗盘尺寸联动用的两个辅助
    ------------------------------------------------------------

    --- 两个近大远小尺寸必须满足 min ≤ max，
    --- 否则插值会算出"越远越大"。钳制后调这个刷新面板，
    --- 让另一个滑块的显示跟上。
    local function SyncScaleSliders()
        -- LAM 必然存在（manifest 的 DependsOn 保证），不用判空
        local lam = LibAddonMenu2
        local coreOptions = Addon.Core and Addon.Core.options
        if not coreOptions then return end

        local panelId = coreOptions.PANEL_ID
        if not panelId then return end

        if type(lam.RefreshPanel) == "function" then
            pcall(lam.RefreshPanel, lam, panelId)
        elseif coreOptions.Refresh then
            pcall(coreOptions.Refresh, coreOptions)
        end
    end

    ------------------------------------------------------------
    -- 容器三：罗盘标记
    --
    -- 尺寸相关的三项互相灰化：
    --   · 跟随「标记大小」时，独立尺寸无意义
    --   · 近大远小开启时，上面两项尺寸都无意义
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type    = "checkbox",
            name    = S("OPT_COMPASS_ENABLED"),
            tooltip = S("OPT_COMPASS_ENABLED_TOOLTIP"),
            getFunc = function() return M.settings.compassEnabled ~= false end,
            setFunc = function(value)
                M.settings.compassEnabled = value
                NotifyChange("compassEnabled", value)
            end,
            default = true,
        })

        -- 罗盘范围紧跟显示开关：它是最常用的调节项，
        -- 而且近大远小的距离基准也用它，放前面更好找。
        table.insert(sub, { type = "divider" })

        table.insert(sub, {
            type    = "slider",
            name    = S("OPT_COMPASS_RANGE"),
            min     = 64,
            max     = 1024,
            step    = 10,
            getFunc = function() return M.settings.compassRange end,
            setFunc = function(value)
                M.settings.compassRange = value
                NotifyChange("compassRange", value)
            end,
            default = 256,
        })


        table.insert(sub, { type = "divider" })

        table.insert(sub, {
            type     = "checkbox",
            name     = S("OPT_COMPASS_FOLLOW"),
            tooltip  = S("OPT_COMPASS_FOLLOW_TOOLTIP"),
            getFunc  = function() return M.settings.compassFollowPinSize ~= false end,
            setFunc  = function(value)
                M.settings.compassFollowPinSize = value
                NotifyChange("compassFollowPinSize", value)
            end,
            default  = true,
            disabled = function() return M.settings.compassScaleEnabled == true end,
        })

        table.insert(sub, {
            type     = "slider",
            name     = S("OPT_COMPASS_PIN_SIZE"),
            tooltip  = S("OPT_COMPASS_PIN_SIZE_TOOLTIP"),
            min      = 16,
            max      = 256,
            step     = 1,
            getFunc  = function() return M.settings.compassPinSize end,
            setFunc  = function(value)
                M.settings.compassPinSize = value
                NotifyChange("compassPinSize", value)
            end,
            default  = 64,
            disabled = function()
                return M.settings.compassFollowPinSize ~= false
                    or M.settings.compassScaleEnabled == true
            end,
        })

        table.insert(sub, { type = "divider" })

        ----------------------------------------------------------
        -- 近大远小：开关 + 两个尺寸
        --
        -- 用二级 submenu 包起来：两个尺寸是这一项的附属参数，
        -- 收进去以后主面板只剩一行"罗盘近大远小"。
        ----------------------------------------------------------
        local scaleSub = {}

        table.insert(scaleSub, {
            type    = "slider",
            name    = S("OPT_COMPASS_SCALE_MAX"),
            tooltip = S("OPT_COMPASS_SCALE_MAX_TOOLTIP"),
            min     = 8,
            max     = 256,
            step    = 1,
            getFunc = function() return M.settings.compassScaleMax end,
            setFunc = function(value)
                M.settings.compassScaleMax = value
                NotifyChange("compassScaleMax", value)
                local minS = M.settings.compassScaleMin or 32
                if value < minS then
                    M.settings.compassScaleMin = value
                    NotifyChange("compassScaleMin", value)
                    SyncScaleSliders()
                end
            end,
            default = 128,
        })

        table.insert(scaleSub, {
            type    = "slider",
            name    = S("OPT_COMPASS_SCALE_MIN"),
            tooltip = S("OPT_COMPASS_SCALE_MIN_TOOLTIP"),
            min     = 8,
            max     = 256,
            step    = 1,
            getFunc = function() return M.settings.compassScaleMin end,
            setFunc = function(value)
                M.settings.compassScaleMin = value
                NotifyChange("compassScaleMin", value)
                local maxS = M.settings.compassScaleMax or 128
                if value > maxS then
                    M.settings.compassScaleMax = value
                    NotifyChange("compassScaleMax", value)
                    SyncScaleSliders()
                end
            end,
            default = 32,
        })

        table.insert(sub, {
            type    = "checkbox",
            name    = S("OPT_COMPASS_SCALE"),
            tooltip = S("OPT_COMPASS_SCALE_TOOLTIP"),
            getFunc = function() return M.settings.compassScaleEnabled == true end,
            setFunc = function(value)
                M.settings.compassScaleEnabled = value
                NotifyChange("compassScaleEnabled", value)
            end,
            default = true,
        })

        table.insert(sub, {
            type     = "submenu",
            name     = S("SEC_COMPASS_SCALE"),
            tooltip  = S("SEC_COMPASS_SCALE_TOOLTIP"),
            controls = scaleSub,
            reference = "AAA_Sub_CompassScale",
            -- 近大远小关掉时这两个尺寸没意义，整块灰掉
            disabled = function() return M.settings.compassScaleEnabled ~= true end,
        })

        table.insert(sub, { type = "divider" })

        -- ── 罗盘颜色 ──
        --
        -- 默认跟随 3D 标记的颜色。想让罗盘单独一个颜色时
        -- 取消勾选，下面那个取色器才可用。
        table.insert(sub, {
            type    = "checkbox",
            name    = S("OPT_COMPASS_FOLLOW_COLOR"),
            tooltip = S("OPT_COMPASS_FOLLOW_COLOR_TOOLTIP"),
            getFunc = function() return M.settings.compassFollowPinColor ~= false end,
            setFunc = function(value)
                M.settings.compassFollowPinColor = value
                NotifyChange("compassFollowPinColor", value)
            end,
            default = true,
        })

        table.insert(sub, {
            type    = "colorpicker",
            name    = S("OPT_COMPASS_COLOR"),
            tooltip = S("OPT_COMPASS_COLOR_TOOLTIP"),
            getFunc = function()
                local c = M.settings.compassColor
                if type(c) == "table" then
                    return c.r or 127/255, c.g or 255/255, c.b or 212/255, c.a or 1
                end
                -- 兜底：跟 3D 标记默认色一致（薄荷绿）
                return 127/255, 255/255, 212/255, 1
            end,
            setFunc = function(r, g, b, a)
                M.settings.compassColor = { r = r, g = g, b = b, a = a }
                NotifyChange("compassColor", M.settings.compassColor)
            end,
            default = { r = 127/255, g = 255/255, b = 212/255, a = 1.00 },
            disabled = function() return M.settings.compassFollowPinColor ~= false end,
        })

        table.insert(options, {
            type     = "submenu",
            name     = S("SEC_COMPASS_PINS"),
            tooltip  = S("SEC_COMPASS_PINS_TOOLTIP"),
            controls = sub,
            reference = "AAA_Sub_CompassPins",
        })
    end

    ------------------------------------------------------------
    -- 按键绑定
    --
    -- 只显示当前绑定的键 + 跳转按钮，不在面板里直接改键：
    -- ESO 的按键捕获需要专用控件，抢焦点容易和游戏输入冲突。
    -- 这段的结构照抄鉴宝者之眼的做法。
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type = "description",
            text = function()
                local ok, key = pcall(Options.GetMapKeybindText)
                if ok and key then
                    return Utils.GetString("MAP_KEYBIND_CURRENT", key)
                end
                return Utils.GetString("MAP_KEYBIND_CURRENT", S("MAP_KEYBIND_UNBOUND"))
            end,
        })

        table.insert(sub, {
            type  = "button",
            name  = S("MAP_KEYBIND_OPEN"),
            func  = function()
                Options.OpenKeybindSettings()
            end,
            width = "full",
        })

        table.insert(options, {
            type      = "submenu",
            name      = S("MAP_SEC_KEYBIND"),
            controls  = sub,
            reference = "AAA_Sub_MapKeybind",
        })
    end

    ------------------------------------------------------------
    -- 数据同步
    --
    -- 说明文字（共建呼吁 / 上传 / 下载）在 Core/Options.lua 里，
    -- 直接渲染在面板顶层，不折叠 —— 否则玩家看不到上传入口。
    --
    -- 这里只留这个子菜单，装「更新后清空旧点位」这个设置项：
    -- 分层原则是「顶层放说明，设置都留在模块内」。
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type    = "checkbox",
            name    = S("OPT_CLEAR_AFTER_MERGE"),
            tooltip = S("OPT_CLEAR_AFTER_MERGE_TOOLTIP"),
            getFunc = function() return M.settings.clearOwnAfterMerge ~= false end,
            setFunc = function(value)
                M.settings.clearOwnAfterMerge = value
                NotifyChange("clearOwnAfterMerge", value)
            end,
            default = true,
        })

        table.insert(options, {
            type      = "submenu",
            -- 用 SEC_MERGE_SUBMENU（自带 |c8080ff）而不是 SEC_MERGE：
            -- 后者是面板顶层说明段的标题，颜色由 Title() 统一加，
            -- 混用会导致这里的标题变成纯白，和同级子菜单不一致。
            name      = S("SEC_MERGE_SUBMENU"),
            controls  = sub,
            reference = "AAA_Sub_MapMerge",
        })
    end

    ------------------------------------------------------------
    -- 命令列表（方便玩家查看，顺序固定）
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type = "description",
            text = S("MAP_COMMANDS_TEXT"),
        })

        table.insert(options, {
            type      = "submenu",
            name      = S("MAP_SEC_COMMANDS"),
            controls  = sub,
            reference = "AAA_Sub_MapCommands",
        })
    end

    Addon.Core.options.AddSection(
        "AntiquitiesMap", S("MAP_PANEL_NAME"), options, 30)
end
