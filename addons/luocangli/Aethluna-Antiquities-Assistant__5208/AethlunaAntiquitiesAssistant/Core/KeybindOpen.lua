--[[
    Aethluna Antiquities Assistant
    Core/KeybindOpen.lua -- 打开游戏的「插件按键绑定」页

    ══════════════════════════════════════════════════════════════
    为什么单独抽出来
    ══════════════════════════════════════════════════════════════

    三个模块（鉴宝者之眼、古物地图标点、古物线索）都有
    「打开按键绑定设置」按钮，逻辑完全一样。

    之前各写一份，古物线索那份用了 SCENE_MANAGER:Show("keybindings")，
    但游戏里没有这个场景名，点了没反应。

    现在统一走这里，一处维护。

    ══════════════════════════════════════════════════════════════
    原理
    ══════════════════════════════════════════════════════════════

    libAddonKeybinds 通过 KEYBOARD_OPTIONS.panelNames 注册额外页面：

        panelNames[0] = "Standard Keybinds"（游戏原生）
        panelNames[1] = "Addon Keybinds"  （插件用）

    所以不能写死索引（页数会随装的插件变），要按名字找。

    步骤：
        1. 打开游戏菜单的 InGame 场景
        2. 找到「控制」节点
        3. 在其中选中名字匹配 "Addon Keybinds" 的条目
        4. 找不到就退回任何含 "Keybind" / "按键" 的条目
--]]

local Addon = AethlunaAA

local KeybindOpen = {}
Addon.Core.keybindOpen = KeybindOpen

--- 「插件按键绑定」页面可能的名字（不同语言客户端不同）
local TARGET_NAMES = {
    "Addon Keybinds",
    "插件按键绑定",
    "Erweiterungen",
    "Extensions",
    "Extensiones",
    "Estensioni",
    "Extensions d'add-on",
}

local function IsTargetName(name)
    if type(name) ~= "string" then return false end
    for _, t in ipairs(TARGET_NAMES) do
        if name == t then return true end
    end
    return false
end

--- 在「控制」节点里选中按键绑定页。
local function SelectKeybindPage()
    local kbMenu = ZO_GameMenu_InGame
        and ZO_GameMenu_InGame.gameMenu
        and ZO_GameMenu_InGame.gameMenu.headerControls
        and ZO_GameMenu_InGame.gameMenu.headerControls[GetString(SI_GAME_MENU_CONTROLS)]

    if not kbMenu then return end

    local fallback

    for _, node in ipairs(kbMenu:GetChildren()) do
        local data = node:GetData()
        if data and type(data.name) == "string" then
            if IsTargetName(data.name) then
                node:GetTree():SelectNode(node)
                return
            end

            -- 兜底：任何名字含 "Keybind" / "按键" 的条目
            if not fallback then
                local lower = string.lower(data.name)
                if lower:find("keybind", 1, true)
                    or data.name:find("按键", 1, true)
                    or data.name:find("鍵", 1, true) then
                    fallback = node
                end
            end
        end
    end

    if fallback then
        fallback:GetTree():SelectNode(fallback)
    end
end

--- 打开游戏的按键绑定页（优先「插件按键绑定」）。
function KeybindOpen.Open()
    local sm = SCENE_MANAGER
    if not sm then return end

    -- SCENE_MANAGER 自身没有 IsSceneShowing 方法，
    -- 要用 GetScene 拿到场景对象再问 IsShowing。
    local alreadyShown = false
    if type(sm.GetScene) == "function" then
        local ok, scene = pcall(sm.GetScene, sm, "gameMenuInGame")
        if ok and scene and type(scene.IsShowing) == "function" then
            local showing = scene.IsShowing(scene)
            alreadyShown = showing == true
        end
    end

    if alreadyShown then
        SelectKeybindPage()
    else
        sm:CallWhen("gameMenuInGame", SCENE_SHOWN, SelectKeybindPage)
        sm:Show("gameMenuInGame")
    end
end
