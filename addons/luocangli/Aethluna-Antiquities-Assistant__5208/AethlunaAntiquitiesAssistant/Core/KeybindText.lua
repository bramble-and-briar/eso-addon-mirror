--[[
    Aethluna Antiquities Assistant
    Core/KeybindText.lua -- 按键绑定文本读取

    ══════════════════════════════════════════════════════════════
    为什么单独抽出来
    ══════════════════════════════════════════════════════════════

    鉴宝者之眼、古物地图标点、古物线索三个模块的设置面板
    都需要显示"这个功能当前绑定的是哪个键"。

    之前这段逻辑写在 AntiquariansEye/Options.lua 里，
    再复制两份会很难维护，所以提到 Core。

    ══════════════════════════════════════════════════════════════
    用法
    ══════════════════════════════════════════════════════════════

        local text = Addon.Core.keybindText.Get("AAA_USE_EYE")
        if text then
            -- 已绑定，text 形如 "|c66ccffCtrl|r + |c66ccffE|r"
        else
            -- 未绑定
        end
--]]

local Addon = AethlunaAA

local KeybindText = {}
Addon.Core.keybindText = KeybindText

------------------------------------------------------------
-- 单个按键的文本化
------------------------------------------------------------

--- 把 keycode + 修饰键转成可读文本（如 "Ctrl + E"）。
---
--- 修饰键不能用数字猜（m1=1 到底是 Ctrl 还是 Shift 取决于客户端），
--- 官方提供了 ZO_Keybindings_DoesKeyMatchAnyModifiers 直接问。
---
--- @param keycode number
--- @param m1 number|nil
--- @param m2 number|nil
--- @param m3 number|nil
--- @param m4 number|nil
--- @return string 空串表示无效
function KeybindText.FormatKey(keycode, m1, m2, m3, m4)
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

    -- 主键名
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

    -- 拼接：按键青色，连接符白色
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

------------------------------------------------------------
-- 读取某个动作的绑定
------------------------------------------------------------

--- 读取某个动作当前绑定的按键文本。
---
--- @param actionName string Bindings.xml 里的 <Action name="...">
--- @return string|nil nil 表示未绑定或读取失败
function KeybindText.Get(actionName)
    if type(actionName) ~= "string" or actionName == "" then return nil end
    if type(GetActionIndicesFromName) ~= "function" then return nil end
    if type(GetActionBindingInfo) ~= "function" then return nil end

    local r = { pcall(GetActionIndicesFromName, actionName) }
    if not r[1] then return nil end

    local layerIndex, categoryIndex, actionIndex = r[2], r[3], r[4]
    if not layerIndex or not categoryIndex or not actionIndex then
        return nil
    end

    -- 一个动作可以有多个键位，取第一个非空的
    for keyIndex = 1, 4 do
        local ok, keycode, m1, m2, m3, m4 =
            pcall(GetActionBindingInfo, layerIndex, categoryIndex, actionIndex, keyIndex)

        if ok and keycode and keycode ~= 0 then
            local text = KeybindText.FormatKey(keycode, m1, m2, m3, m4)
            if text ~= "" then return text end
        end
    end

    return nil
end

--- 读取绑定文本，未绑定时返回占位文本。
---
--- @param actionName string
--- @return string
function KeybindText.GetOrUnbound(actionName)
    local text = KeybindText.Get(actionName)
    if text then return text end
    return "|c888888" .. Addon.Core.utils.GetString("LEADS_KEYBIND_UNBOUND") .. "|r"
end
