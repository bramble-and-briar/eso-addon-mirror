-- 設定画面の整理(3.6.1)
local CombatBar = CombatBar

local function Plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function Flatten(out, controls)
    for _, c in ipairs(controls) do
        if c.type == "submenu" then
            out[#out + 1] = { type = "description", title = "[ |cffdf80" .. Plain(c.name) .. "|r ]", width = "full" }
            Flatten(out, c.controls)
        else
            out[#out + 1] = c
        end
    end
end

local function SimplePreset(sub)
    local keep = {}
    for _, c in ipairs(sub.controls) do
        local t = c.type
        if (t == "dropdown" or t == "button" or t == "editbox") and not tostring(c.name):find("名前を変更", 1, true) then
            keep[#keep + 1] = c
        end
    end
    sub.controls = keep
    return sub
end

function CombatBar.TidyMenu(options)
    local subs, head, tail = {}, {}, {}
    for _, c in ipairs(options) do
        if c.type == "submenu" then
            subs[Plain(c.name)] = c
        elseif c.type ~= "divider" then
            local list = next(subs) and tail or head
            list[#list + 1] = c
        end
    end

    local out = head
    local function Group(title, ...)
        local controls = {}
        for _, key in ipairs({ ... }) do
            local sub = subs[key]
            if sub then
                if select("#", ...) > 1 then
                    controls[#controls + 1] = { type = "description", title = "[ |cffdf80" .. key .. "|r ]", width = "full" }
                end
                Flatten(controls, sub.controls)
            end
        end
        if #controls > 0 then out[#out + 1] = { type = "submenu", name = "|cFFFACD" .. title .. "|r", controls = controls } end
    end

    if subs["UIプリセット"] then out[#out + 1] = SimplePreset(subs["UIプリセット"]) end
    Group("位置とサイズ", "アクションバーのサイズと位置")
    Group("見た目", "一般", "UIカスタマイズ")
    Group("タイマーと数値", "タイマー表示", "終了間近の設定(共通)")
    for _, key in ipairs({ "通知：基本", "通知：位置と見た目", "通知：スタックと音", "通知：プロック" }) do
        out[#out + 1] = subs[key]
    end
    out[#out + 1] = subs["錬金毒"]
    Group("警告音", "その他")
    for _, c in ipairs(tail) do out[#out + 1] = c end
    return out
end
