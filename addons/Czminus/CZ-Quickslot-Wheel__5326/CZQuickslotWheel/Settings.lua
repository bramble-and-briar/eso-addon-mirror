local A = CZQuickslotWheel
local LAM, WM = LibAddonMenu2, WINDOW_MANAGER
local tr = A.tr
local DIR = "CZQuickslotWheel/Textures/"
local EMPTY = "EsoUI/Art/Quickslots/quickslot_emptySlot.dds"
local SIZE = 362
local preview

local function tex(parent, name, size, layer, level)
    local c = WM:CreateControl(nil, parent, CT_TEXTURE)
    c:SetMouseEnabled(false)
    c:SetTexture(name)
    c:SetDrawTier(DT_LOW)
    c:SetDrawLayer(layer)
    c:SetDrawLevel(level)
    c:SetDimensions(size, size)
    c:SetAnchor(CENTER, parent, CENTER)
    return c
end
local function label(parent, font, sizeX, sizeY)
    local c = WM:CreateControl(nil, parent, CT_LABEL)
    c:SetFont(font)
    c:SetMouseEnabled(false)
    c:SetDrawTier(DT_HIGH)
    c:SetDrawLayer(DL_TEXT)
    c:SetDimensions(sizeX, sizeY)
    c:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return c
end

local function updatePreview()
    if not preview then return end
    local p, theme = preview, A.theme()
    local i = p.selected
    local theta = i * math.pi / 4
    if theme.native then
        p.ring:SetTexture(A.nativeSelected)
        p.ring:SetTextureRotation(math.atan2(-math.cos(theta), math.sin(theta)) + 3 * math.pi / 2)
        p.ring:SetAlpha(1)
        p.highlight:SetHidden(true)
        p.dim:SetHidden(true)
    else
        p.ring:SetTexture(theme.ring)
        p.ring:SetTextureRotation(0)
        p.ring:SetAlpha(A.saved.opacity / 100)
        p.highlight:SetTexture(theme.sectorPrefix .. i .. ".dds")
        p.highlight:SetAlpha(A.saved.opacity / 100)
        p.highlight:SetHidden(false)
        p.dim:SetAlpha(A.saved.dim / 100)
        p.dim:SetHidden(A.saved.dim == 0)
    end
    local category = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    A.applyThemeFx(p,p.pane,SIZE,theme)
    local radius = (theme.radius or A.nativeRadius) * SIZE / 512
    for idx, slot in ipairs(p.slots) do
        if p.radius ~= radius then
            local a = idx * math.pi / 4
            slot.hit:ClearAnchors()
            slot.hit:SetAnchor(CENTER, p.pane, CENTER, math.sin(a) * radius, math.cos(a) * radius)
        end
        local path = GetSlotTexture(idx, category)
        local valid = type(path) == "string" and path ~= ""
            and GetSlotType(idx, category) ~= ACTION_TYPE_NOTHING
        slot.icon:SetTexture(valid and path or EMPTY)
        slot.icon:SetDimensions(idx == i and 45 or 35, idx == i and 45 or 35)
        slot.icon:SetAlpha(valid and 1 or .67)
        local n = valid and GetSlotItemCount(idx, category)
        slot.count:SetText(type(n) == "number" and tostring(n) or "")
        if idx == i then
            local name = valid and GetSlotName(idx, category)
            p.name:SetText(name and name ~= "" and zo_strformat(SI_TOOLTIP_ITEM_NAME, name) or tr("Empty slot", "空快捷栏"))
        end
    end
    p.radius = radius
end
A.refreshPreview = updatePreview

local function createPreview(control)
    local pane = WM:CreateControl(nil, control, CT_CONTROL)
    pane:SetDimensions(SIZE, SIZE + 24)
    pane:SetAnchor(TOP, control, TOP, 0, 2)
    pane:SetMouseEnabled(false)
    local initial = GetCurrentQuickslot()
    if type(initial) ~= "number" or initial < 1 or initial > A.count then initial = 4 end
    local p = {selected = initial, slots = {}, pane = pane}
    preview = p
    pane:SetHandler("OnUpdate", function() if not pane:IsControlHidden() then A.animateFx(p,A.theme()) end end)
    local background = tex(pane, DIR .. "Dim.dds", SIZE, DL_BACKGROUND, 0)
    background:SetColor(.22, .25, .29, .72)
    -- Original black backing is intentionally faint; the live game remains
    -- visible through the actual wheel and this preview never opens it.
    background:SetAlpha(.48)
    p.dim = tex(pane, DIR .. "Dim.dds", SIZE, DL_BACKGROUND, 1)
    p.ring = tex(pane, A.nativeSelected, SIZE, DL_BACKGROUND, 2)
    p.highlight = tex(pane, A.themes.cinematic.sectorPrefix .. "1.dds", SIZE, DL_BACKGROUND, 3)
    p.name = label(pane, "ZoFontHeader3", 150, 80)
    p.name:SetAnchor(CENTER, pane, CENTER, 0, 0)
    p.name:SetMaxLineCount(3)
    p.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    for i = 1, A.count do
        local slotIndex = i
        local hit = WM:CreateControl(nil, pane, CT_CONTROL)
        hit:SetDimensions(63, 63)
        hit:SetAnchor(CENTER, pane, CENTER, math.sin(i * math.pi / 4) * A.nativeRadius * SIZE / 512, math.cos(i * math.pi / 4) * A.nativeRadius * SIZE / 512)
        hit:SetMouseEnabled(true)
        local icon = tex(hit, EMPTY, 35, DL_CONTROLS, 0)
        icon:SetDrawTier(DT_MEDIUM)
        local count = label(hit, "ZoFontGameShadow", 46, 22)
        count:SetAnchor(BOTTOMRIGHT, hit, BOTTOMRIGHT, -4, -3)
        p.slots[i] = { hit = hit, icon = icon, count = count }
        hit:SetHandler("OnMouseEnter", function()
            p.selected = slotIndex
            updatePreview()
        end)
    end
    local hint = label(pane, "ZoFontGame", SIZE, 25)
    hint:SetAnchor(BOTTOM, pane, BOTTOM, 0, 0)
    hint:SetText(tr("Hover a slot to preview its highlight", "将鼠标移至物品槽预览选中效果"))
    updatePreview()
end

function A.initSettings()
    local panelId = "CZQuickslotWheelSettings"
    local title = tr("CZ Quickslot Wheel", "CZ 快捷轮盘美化")
    A.panel = LAM:RegisterAddonPanel(panelId, {
        type = "panel", name = title, displayName = "|cB6D9EB" .. title .. "|r",
        author = "@CZminus", version = A.version,
        registerForRefresh = true, registerForDefaults = true,
    })
    local choices = {}
    for i, id in ipairs(A.themeOrder) do
        local theme = A.themes[id]
        choices[i] = tr(theme.en, theme.zh)
    end
    local function classic() return A.theme().native == true end
    LAM:RegisterOptionControls(panelId, {
        {type="description", text=tr("Six original cosmetic themes, including cinematic, western, neon, grimoire, holographic and clockwork styles. Reskins both the native keyboard utility wheel and inventory, collections and emote assignment wheels; all selection, keybinds, cooldowns and item usage remain native.",
            "六种原创轮盘主题：电影、西部、霓虹、魔典、全息和锻莫机械。同时美化原生键鼠快捷轮盘与背包、收藏、表情的分配轮盘，选择、按键、冷却、道具使用均保留游戏原有逻辑。")},
        {type="dropdown", name=tr("Wheel style", "快捷轮盘风格"), choices=choices, choicesValues=A.themeOrder,
            default=A.defaults.theme, getFunc=function() return A.saved.theme end,
            setFunc=function(v) A.saved.theme=v; A.refresh() end},
        {type="dropdown", name=tr("Language (reload UI)", "语言（重载界面生效）"),
            choices={tr("Automatic", "自动"), "English", "简体中文"}, choicesValues={"auto", "en", "zh"},
            default="auto", requiresReload=true, getFunc=function() return A.saved.language end,
            setFunc=function(v) A.saved.language=v end},
        {type="slider", name=tr("Wheel opacity (%)", "轮盘不透明度（%）"), min=60, max=100, step=1,
            default=A.defaults.opacity, disabled=classic, getFunc=function() return A.saved.opacity end,
            setFunc=function(v) A.saved.opacity=v; A.refresh() end},
        {type="slider", name=tr("Background dimming (%)", "背景暗化（%）"), min=0, max=50, step=1,
            default=A.defaults.dim, disabled=classic, getFunc=function() return A.saved.dim end,
            setFunc=function(v) A.saved.dim=v; A.refresh() end},
        {type="checkbox",name=tr("Decorative animation","轮盘动态装饰"),
            tooltip=tr("Animate scanning arcs or gears when the chosen theme supports them.","在支持的风格中显示缓慢的扫描光或机械齿轮动画。关闭后保留静态装饰。"),
            default=true,disabled=function() return not A.theme().fx end,
            getFunc=function()return A.saved.dynamic end,setFunc=function(v)A.saved.dynamic=v;A.refresh() end},
        {type="header", name=tr("Live preview", "实时预览")},
        {type="custom", width="full", reference="CZQuickslotWheelPreview",
            minHeight=SIZE+28, maxHeight=SIZE+28, createFunc=createPreview,
            refreshFunc=updatePreview},
        {type="description", text=tr("Preview uses your real quickslot items but cannot activate them. Hold your usual quickslot key (Q by default) to see the live wheel in-game. Classic immediately restores the untouched native appearance.",
            "预览读取你真实快捷栏中的物品，但不会使用道具。游戏内长按原有快捷栏按键（默认 Q）即可查看效果。选择经典风格可直接恢复原版。")},
        {type="description", text=tr("AI-assisted development. Original artwork; no extracted third-party game assets. Keyboard/mouse only. Other wheel-reskin addons may conflict; disable the competing skin.",
            "AI 辅助开发，原创绘制，不含其他游戏提取素材。仅支持键鼠。其他轮盘美化插件可能冲突，请避免同时使用。")},
    })
end
function A.openSettings() LAM:OpenToPanel(A.panel) end
