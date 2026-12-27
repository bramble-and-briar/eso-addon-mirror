-- 键鼠设置入口。仅注册自己的片段，不替换系统设置或其他插件的回调。
local A = AddonProfilesCN
local T = A.T
local author, version = "Toffee", "1.4.0"
local registered, opening, fragment

local function instructions()
    return {
        { T("选择配置", "Choose a profile"),
          T("可以直接编辑原始配置，也可以选择一套配置查看玩法推荐。",
            "Edit the original profile directly, or pick a profile for PVE, PVP or Crafting.") },
        { T("挑选插件", "Pick add-ons"),
          T("勾选建议开启或关闭的插件，必需依赖会同步调整。",
            "Select which add-ons to enable or disable. Required dependencies adjust automatically.") },
        { T("预览变更", "Review changes"),
          T("核对开关和共用依赖，点击“确认并重载”后生效。",
            "Check the changes and shared libraries, then confirm to reload the UI.") },
        { T("切换语言", "Language"),
          T("在主窗口左下角选择语言。切换后会自动重载界面。",
            "Choose a language at the bottom left of the main window. The UI reloads automatically.") },
    }
end

local function launch()
    if opening then return end
    opening = true
    local sm, tries = SCENE_MANAGER, 0
    sm:ShowBaseScene()
    -- 菜单关闭和 HUD 淡入是异步的。限制等待时间，避免取消退出后意外弹窗。
    local function ready()
        local base = sm:GetBaseScene()
        if base and sm:IsShowingBaseScene() and base:GetState() == SCENE_SHOWN then
            opening = false
            A.open()
        elseif tries < 50 and (sm:IsShowingBaseSceneNext() or sm:IsShowingBaseScene() or sm:IsShowing("gameMenuInGame")) then
            tries = tries + 1
            zo_callLater(ready, 40)
        else
            opening = false
        end
    end
    zo_callLater(ready, 20)
end

local function build()
    local wm = WINDOW_MANAGER
    local panel = wm:CreateTopLevelWindow("AddonProfilesCNSettings")
    panel:SetHidden(true)
    panel:SetDimensions(1010, 914)
    local function place(control, x, y, w, h)
        control:SetAnchor(TOPLEFT, panel, TOPLEFT, x, y)
        control:SetDimensions(w, h)
        return control
    end
    local function label(text, font, x, y, w, h)
        local c = place(wm:CreateControl(nil, panel, CT_LABEL), x, y, w, h)
        c:SetFont(font)
        c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        c:SetText(text)
        return c
    end
    local function background(side, x, width)
        local t = place(wm:CreateControl(nil, panel, CT_TEXTURE), x, 0, width, 1024)
        t:SetTexture("/esoui/art/miscellaneous/centerscreen_" .. side .. ".dds")
        t:SetDrawLayer(DL_BACKGROUND)
        t:SetMouseEnabled(false)
        t:SetExcludeFromResizeToFitExtents(true)
    end
    background("left", 0, 1024)
    background("right", 1024, 64)
    label(T("插件分类", "Addon Profiles"), "ZoFontWinH1", 65, 61, 410, 44)
    local meta = label("|cA6B7CB" .. T("作者", "Author") .. "|r  " .. author ..
                       "      |cA6B7CB" .. T("版本", "Version") .. "|r  " .. version,
                       "ZoFontGame", 480, 65, 448, 40)
    meta:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    local divider = wm:CreateControlFromVirtual(nil, panel, "ZO_Options_Divider")
    divider:SetAnchor(TOPLEFT, panel, TOPLEFT, 65, 108)
    label("|cF6CB80" .. T("按玩法切换插件", "Switch add-ons by activity") .. "|r", "ZoFontWinH2", 68, 144, 810, 40)
    for i, step in ipairs(instructions()) do
        local y = 200 + (i - 1) * 76
        label("|c64E5D50" .. i .. "|r", "ZoFontWinH3", 70, y, 52, 44)
        label(step[1], "ZoFontWinH4", 125, y, 188, 44)
        label("|cCEDAE5" .. step[2] .. "|r", "ZoFontGame", 320, y - 12, 610, 68)
    end
    local button = place(wm:CreateControlFromVirtual(nil, panel, "ZO_DefaultButton"), 68, 516, 256, 34)
    button:SetText(T("打开插件分类", "Open Addon Profiles"))
    button:SetHandler("OnClicked", launch)
    label(T("|cA6B7CB也可在聊天框输入|r  |c64E5D5/cjfl|r  或  |c64E5D5/apcn|r",
            "|cA6B7CBYou can also type|r  |c64E5D5/apcn|r  or  |c64E5D5/cjfl|r  |cA6B7CBin chat.|r"),
          "ZoFontGame", 352, 513, 570, 40)
    return panel, ZO_FadeSceneFragment:New(panel, true, 100)
end

local function nativeMenu()
    local panel
    ZO_GameMenu_AddSettingPanel({
        name = T("插件分类", "Addon Profiles"),
        callback = function(_, anchorFunction)
            if not panel then panel, fragment = build() end
            if type(anchorFunction) == "function" then
                anchorFunction(panel)
            else
                ZO_ReanchorControlForLeftSidePanel(panel)
            end
            SCENE_MANAGER:AddFragment(fragment)
        end,
        unselectedCallback = function()
            if fragment then SCENE_MANAGER:RemoveFragment(fragment) end
        end,
    })
end

function A.registerMenu()
    if registered then return end
    if IsKeyboardUISupported and not IsKeyboardUISupported() then return end
    if ZO_GameMenu_AddSettingPanel and ZO_FadeSceneFragment and ZO_ReanchorControlForLeftSidePanel then
        nativeMenu()
        registered = true
    elseif LibAddonMenu2 and LibAddonMenu2.RegisterAddonPanel and LibAddonMenu2.RegisterOptionControls then
        local id = "AddonProfilesCNSettingsLAM"
        local title = T("插件分类", "Addon Profiles")
        LibAddonMenu2:RegisterAddonPanel(id, { type = "panel", name = title, displayName = title,
            author = author, version = version })
        local options = {}
        for i, step in ipairs(instructions()) do
            options[i] = { type = "description", title = step[1], text = step[2], width = "full" }
        end
        options[#options + 1] = { type = "button", name = T("打开插件分类", "Open Addon Profiles"), func = launch, width = "full" }
        LibAddonMenu2:RegisterOptionControls(id, options)
        registered = true
    end
end
