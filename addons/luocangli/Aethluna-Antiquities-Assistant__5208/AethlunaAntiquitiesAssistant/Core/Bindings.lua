--[[
    Aethluna Antiquities Assistant
    Core/Bindings.lua -- 按键绑定字符串注册

    ══════════════════════════════════════════════════════════════
    这个文件只做一件事：注册按键绑定需要的两个 SI_ 常量。

    UI/Bindings.xml 在 manifest 里紧跟本文件，游戏解析 XML 时会
    立即查这两个常量，查不到就不显示分类 / 按键项。

    ══════════════════════════════════════════════════════════════
    安全约束
    ══════════════════════════════════════════════════════════════

    本文件执行时机很早，此时 ESO 的 UI 环境可能尚未完全就绪。
    每个可能失败的调用都包了 pcall，确保：
      · 任何一步失败都不会抛错
      · 不会中断后续 Lua 文件（尤其 Core/Init.lua）的加载
--]]

local ADDON_NAME = "AethlunaAntiquitiesAssistant"

------------------------------------------------------------
-- 取当前语言的字符串
------------------------------------------------------------
local function PickString(key, fallback)
    local ok, result = pcall(function()
        -- 直接引用全局名，不走 _G["..."]：
        -- ESO 对 _G 的读取有额外保护，早期读取可能抛错。
        -- 用 rawget 兜底更稳，它绕过元表且不会触发保护。
        --
        -- 字符串表挂在 AethlunaAA.Strings 下（见 Core/Namespace.lua）。
        -- 本文件是 manifest 里第 3 个 Lua，此时 Locales/ 已加载完，
        -- 但为稳妥仍做逐层判空。
        local ns = rawget(_G, "AethlunaAA")
        if type(ns) ~= "table" then return nil end

        local strings = ns.Strings
        if type(strings) ~= "table" then return nil end

        -- 跟随游戏客户端语言；取不到就依次退回中文、英文。
        --
        -- CVar 名是 "language.2"（带点二），不是 "language"。
        -- 写错的话 GetCVar 返回 nil，永远落到英文分支，
        -- 表现为按键界面显示英文而游戏是中文。
        local lang = "en"
        if type(GetCVar) == "function" then
            local okLang, clientLang = pcall(GetCVar, "language.2")
            if okLang and clientLang == "zh" then
                lang = "zh"
            end
        end

        local tbl = strings[lang] or strings.zh or strings.en
        if type(tbl) == "table" and tbl[key] then
            return tbl[key]
        end
        return nil
    end)

    if ok and result then return result end
    return fallback
end

------------------------------------------------------------
-- 注册按键绑定相关字符串
------------------------------------------------------------
-- 分类标题（Bindings.xml 的 <Category name="SI_BINDING_CATEGORY_AAA">）
pcall(ZO_CreateStringId, "SI_BINDING_CATEGORY_AAA",
    PickString("BIND_CATEGORY", ADDON_NAME))

-- 按键显示名（Bindings.xml 的 <Action name="AAA_USE_EYE">）
pcall(ZO_CreateStringId, "SI_BINDING_NAME_AAA_USE_EYE",
    PickString("EYE_BIND_USE", "Use Antiquarian's Eye"))

-- 按键显示名（Bindings.xml 的 <Action name="AAA_TOGGLE_MAP">）
pcall(ZO_CreateStringId, "SI_BINDING_NAME_AAA_TOGGLE_MAP",
    PickString("MAP_BIND_TOGGLE", "Toggle map markers"))

-- 按键显示名（Bindings.xml 的 <Action name="AAA_OPEN_LEADS">）
pcall(ZO_CreateStringId, "SI_BINDING_NAME_AAA_OPEN_LEADS",
    PickString("LEADS_BIND_OPEN", "Open antiquities leads"))

------------------------------------------------------------
-- 修饰键精确匹配
--
-- ══════════════════════════════════════════════════════════════
-- 要解决的问题
-- ══════════════════════════════════════════════════════════════
--
-- Bindings.xml 的 <Down> 只登记"按下哪个键"，不登记修饰键。
-- 结果：绑定到「小键盘 +」后，按 Ctrl + 小键盘 + 也会触发，
-- 即使那个组合已经绑给了别的功能。
--
-- ══════════════════════════════════════════════════════════════
-- 做法
-- ══════════════════════════════════════════════════════════════
--
-- 绑定时 ESO 存了 m1..m4（修饰键掩码）。触发瞬间再用
-- IsControlKeyDown / IsShiftKeyDown / IsAltKeyDown 读当前状态，
-- 两者一致才执行。
--
-- 严格相等而不是"包含"：绑 Ctrl+A 时松开 Ctrl 按 A 不应该触发。
------------------------------------------------------------

local function AnyModifierDown()
    local ctrl  = type(IsControlKeyDown) == "function" and IsControlKeyDown()
    local shift = type(IsShiftKeyDown)   == "function" and IsShiftKeyDown()
    local alt   = type(IsAltKeyDown)     == "function" and IsAltKeyDown()
    return ctrl, shift, alt
end


--- 读取某个 action 当前是否「刚好」按下了绑定的键。
---
--- 严格校验的含义：
---   绑定 A      → 只有裸按 A 才触发，Ctrl+A / Shift+A / Alt+A 都不触发
---   绑定 Ctrl+A → 只有 Ctrl+A 才触发，裸按 A 或 Ctrl+Shift+A 都不触发
---
--- 为什么要遍历全部槽位并逐个比对，而不是「有一个匹配就放行」：
---   如果玩家给同一个 action 绑了两个键（比如 A 和 Ctrl+A），
---   「有一个匹配就放行」会让按 Ctrl+A 时两个槽都命中，
---   虽然结果一样但逻辑不严谨。
---   更严重的是：绑 Ctrl+A 时裸按 A，如果只看「任一槽匹配」，
---   会因为 A 槽的修饰键为空而误判为匹配。
---
--- 现在的做法：
---   逐个槽位检查，要求「该槽的修饰键 == 当前按下的修饰键」，
---   并且该槽确实绑了键（keycode ~= 0）。
---
--- @param actionName string  Bindings.xml 里的 Action name
--- @return boolean matched
local function ActionModifiersMatch(actionName)
    if type(GetActionIndicesFromName) ~= "function" then return true end
    if type(GetActionBindingInfo) ~= "function" then return true end

    local r = { pcall(GetActionIndicesFromName, actionName) }
    if not r[1] then return true end

    local layerIndex, categoryIndex, actionIndex = r[2], r[3], r[4]
    if not layerIndex or not categoryIndex or not actionIndex then return true end

    local nowCtrl, nowShift, nowAlt = AnyModifierDown()
    local nowCtrlOn  = nowCtrl  == true
    local nowShiftOn = nowShift == true
    local nowAltOn   = nowAlt   == true

    -- 遍历全部绑定槽（ESO 每个 action 最多 4 个）
    for k = 1, 4 do
        local ok, keycode, m1, m2, m3, m4 =
            pcall(GetActionBindingInfo, layerIndex, categoryIndex, actionIndex, k)

        if ok and keycode and keycode ~= 0 then
            -- 这个槽绑了键，比对它的修饰键和当前状态
            local boundCtrl  = false
            local boundShift = false
            local boundAlt   = false

            if type(ZO_Keybindings_DoesKeyMatchAnyModifiers) == "function" then
                local function Has(mod)
                    local ok2, v = pcall(ZO_Keybindings_DoesKeyMatchAnyModifiers,
                        mod, m1 or 0, m2 or 0, m3 or 0, m4 or 0)
                    return ok2 and v == true
                end
                boundCtrl  = Has(KEY_CTRL)
                boundShift = Has(KEY_SHIFT)
                boundAlt   = Has(KEY_ALT)
            else
                -- 拿不到判断函数时退回放行，宁可多触发也不要完全不响应
                return true
            end

            -- 严格相等：该槽的修饰键必须和当前按下的完全一致
            if boundCtrl == nowCtrlOn
               and boundShift == nowShiftOn
               and boundAlt == nowAltOn then
                return true
            end
        end
    end

    return false
end

--- 供 Bindings.xml 的 <Down> 调用：修饰键匹配才执行。
---
--- @param actionName string
--- @param fn function 实际要执行的动作
function AethlunaAntiquitiesAssistant_Keybind(actionName, fn)
    if type(fn) ~= "function" then return end
    if not ActionModifiersMatch(actionName) then return end
    fn()
end
