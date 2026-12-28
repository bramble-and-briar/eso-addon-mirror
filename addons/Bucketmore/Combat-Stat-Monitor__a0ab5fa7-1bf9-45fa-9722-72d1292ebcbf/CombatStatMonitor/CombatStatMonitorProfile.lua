-- CombatStatMonitorProfile.lua (v1.3.0)
-- フレンドに見せるビルド一覧表(/csm p)。開いた時だけ情報を読みます。

local SM = CombatStatMonitor
local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER

local WIDTH, HEIGHT = 1560, 920
local WATCH = "CombatStatMonitor_ProfileWatch"
local GOLD, WHITE = { 1.00, 0.85, 0.45 }, { 1, 1, 1 }

local view, byCmd, wasFighting = nil, false, false

-- APIが無い/失敗する場合は nil を返す
local function Call(name, ...)
    local f = _G[name]
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d2, e = pcall(f, ...)
    if ok then return a, b, c, d2, e end
    return nil
end

local function Clean(s)
    if type(s) ~= "string" or s == "" then return nil end
    return Call("zo_strformat", "<<1>>", s) or s
end

local function EnumName(prefix, v)
    if not v or v == 0 then return nil end
    return Clean(Call("GetString", prefix, v))
end

-- ムンダスの効果ID
local MUNDUS = {
    [13940] = true, [13943] = true, [13974] = true, [13975] = true, [13976] = true,
    [13977] = true, [13978] = true, [13979] = true, [13980] = true, [13981] = true,
    [13982] = true, [13984] = true, [13985] = true,
}

local function Mundus()
    local found = {}
    for i = 1, Call("GetNumBuffs", "player") or 0 do
        local name, _, _, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        if MUNDUS[abilityId] then found[#found + 1] = Clean(name) end
    end
    return #found > 0 and table.concat(found, " / ") or "--"
end

local function BasicText()
    local lines = {}
    local race = Clean(Call("GetUnitRace", "player")) or "--"
    local class = Clean(Call("GetUnitClass", "player")) or "--"
    lines[1] = race .. "  /  " .. class .. "    レベル " .. tostring(Call("GetUnitLevel", "player") or "--")
        .. "    CP " .. tostring(Call("GetPlayerChampionPointsEarned") or "--")
    lines[2] = "ムンダス  " .. Mundus()
    local parts = {}
    for _, p in ipairs({
        { "HP", "COMBAT_MECHANIC_FLAGS_HEALTH", "POWERTYPE_HEALTH", "ATTRIBUTE_HEALTH" },
        { "マジカ", "COMBAT_MECHANIC_FLAGS_MAGICKA", "POWERTYPE_MAGICKA", "ATTRIBUTE_MAGICKA" },
        { "スタミナ", "COMBAT_MECHANIC_FLAGS_STAMINA", "POWERTYPE_STAMINA", "ATTRIBUTE_STAMINA" },
    }) do
        local power = _G[p[2]] or _G[p[3]]
        local _, max, effective
        if power then _, max, effective = Call("GetUnitPower", "player", power) end
        local spent = _G[p[4]] and Call("GetAttributeSpentPoints", _G[p[4]])
        parts[#parts + 1] = p[1] .. " " .. tostring(effective or max or "--")
            .. (spent and (" (振り " .. spent .. ")") or "")
    end
    lines[3] = table.concat(parts, "    ")
    return table.concat(lines, "\n")
end

local GEAR = {
    { "頭", "EQUIP_SLOT_HEAD" }, { "肩", "EQUIP_SLOT_SHOULDERS" }, { "胴", "EQUIP_SLOT_CHEST" },
    { "手", "EQUIP_SLOT_HAND" }, { "腰", "EQUIP_SLOT_WAIST" }, { "脚", "EQUIP_SLOT_LEGS" },
    { "足", "EQUIP_SLOT_FEET" }, { "首", "EQUIP_SLOT_NECK" }, { "指輪1", "EQUIP_SLOT_RING1" },
    { "指輪2", "EQUIP_SLOT_RING2" }, { "表 右", "EQUIP_SLOT_MAIN_HAND" }, { "表 左", "EQUIP_SLOT_OFF_HAND" },
    { "裏 右", "EQUIP_SLOT_BACKUP_MAIN" }, { "裏 左", "EQUIP_SLOT_BACKUP_OFF" },
}

local function GearText(slotName)
    local slot = _G[slotName]
    local link = slot and Call("GetItemLink", _G.BAG_WORN, slot)
    if type(link) ~= "string" or link == "" then return "--" end
    local hasSet, setName = Call("GetItemLinkSetInfo", link)
    local name = (hasSet and Clean(setName)) or Clean(Call("GetItemLinkName", link)) or "--"
    local info = {}
    local weapon = EnumName("SI_WEAPONTYPE", Call("GetItemLinkWeaponType", link))
    local armor = EnumName("SI_ARMORTYPE", Call("GetItemLinkArmorType", link))
    if weapon or armor then info[#info + 1] = weapon or armor end
    local trait = EnumName("SI_ITEMTRAITTYPE", (Call("GetItemLinkTraitInfo", link)))
    if trait then info[#info + 1] = trait end
    if #info > 0 then name = name .. "  [" .. table.concat(info, "・") .. "]" end
    return name
end

local function SkillText(slot, bar)
    if bar == nil then return "--" end
    local id = Call("GetSlotBoundId", slot, bar)
    if not id or id == 0 then return "--" end
    -- スクライビングのスキルは、アビリティIDに変換してから名前を取る
    if _G.ACTION_TYPE_CRAFTED_ABILITY and Call("GetSlotType", slot, bar) == _G.ACTION_TYPE_CRAFTED_ABILITY then
        id = Call("GetAbilityIdForCraftedAbilityId", id) or id
    end
    return Clean(Call("GetAbilityName", id)) or "--"
end

local function ChampionText()
    local bar = _G.HOTBAR_CATEGORY_CHAMPION
    if bar == nil then return "--" end
    -- 系統ごとに1行にまとめる
    local order, groups = {}, {}
    for slot = 1, 12 do
        local id = Call("GetSlotBoundId", slot, bar)
        if id and id ~= 0 then
            local disc = Call("GetRequiredChampionDisciplineIdForSlot", slot, bar)
            local title = (disc and Clean(Call("GetChampionDisciplineName", disc))) or "スター"
            if not groups[title] then
                groups[title] = {}
                order[#order + 1] = title
            end
            local g = groups[title]
            g[#g + 1] = Clean(Call("GetChampionSkillName", id)) or "--"
        end
    end
    local lines = {}
    for _, title in ipairs(order) do
        lines[#lines + 1] = title .. ":  " .. table.concat(groups[title], " / ")
    end
    return #lines > 0 and table.concat(lines, "\n") or "--"
end

local function Create()
    view = {}
    local root = WM:CreateTopLevelWindow("CombatStatMonitorProfile")
    root:SetHidden(true)
    root:SetMouseEnabled(false)
    root:SetDimensions(WIDTH, HEIGHT)
    root:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    root:SetDrawLayer(DL_OVERLAY)
    root:SetDrawTier(DT_HIGH)
    root:SetDrawLevel(100)
    local gh = GuiRoot:GetHeight() or 1080
    local gw = GuiRoot:GetWidth() or 1920
    root:SetScale(math.min(1, (gw - 40) / WIDTH, (gh - 40) / HEIGHT))
    view.root = root

    local bg = WM:CreateControl("CombatStatMonitorProfileBG", root, CT_TEXTURE)
    bg:SetAnchorFill(root)
    bg:SetColor(0.02, 0.02, 0.05, 0.97)
    bg:SetDrawLevel(100)

    local count = 0
    local function Label(x, y, w, h, size, color, text)
        count = count + 1
        local c = WM:CreateControl("CombatStatMonitorProfileL" .. count, root, CT_LABEL)
        c:SetFont(string.format("$(GAMEPAD_MEDIUM_FONT)|%d|soft-shadow-thick", size))
        c:SetDimensions(w, h)
        c:SetAnchor(TOPLEFT, root, TOPLEFT, x, y)
        c:SetColor(color[1], color[2], color[3], 1)
        if h <= 34 then
            c:SetMaxLineCount(1)
            if _G.TEXT_WRAP_MODE_ELLIPSIS then c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
        end
        c:SetDrawLevel(103)
        if text then c:SetText(text) end
        return c
    end

    view.title = Label(24, 14, 1500, 44, 34, GOLD)
    view.basic = Label(24, 64, 1500, 108, 24, WHITE)

    Label(24, 184, 300, 34, 26, GOLD, "能力値")
    view.stats = {}
    for i = 1, 13 do
        local y = 224 + (i - 1) * 31
        view.stats[i] = { name = Label(24, y, 200, 31, 22, WHITE),
            value = Label(224, y, 110, 31, 22, WHITE) }
    end

    Label(370, 184, 500, 34, 26, GOLD, "装備")
    view.gear = {}
    for i, g in ipairs(GEAR) do
        local y = 224 + (i - 1) * 31
        Label(370, y, 80, 31, 22, GOLD, g[1])
        view.gear[i] = Label(454, y, 640, 31, 22, WHITE)
    end

    view.skills = {}
    for b, title in ipairs({ "表のスキル", "裏のスキル" }) do
        local top = 184 + (b - 1) * 232
        Label(1120, top, 416, 34, 26, GOLD, title)
        view.skills[b] = {}
        for i = 1, 6 do
            view.skills[b][i] = Label(1120, top + 40 + (i - 1) * 31, 416, 31, 22, WHITE)
        end
    end

    Label(24, 672, 600, 34, 26, GOLD, "チャンピオンポイント (セット中)")
    view.cp = Label(24, 712, 1512, 190, 22, WHITE)
end

local function Fill()
    local name = Clean(Call("GetUnitName", "player")) or "--"
    local account = Clean(Call("GetUnitDisplayName", "player"))
    view.title:SetText(name .. (account and ("   " .. account) or ""))
    view.basic:SetText(BasicText())
    local stats = SM.ProfileStats()
    for i, row in ipairs(view.stats) do
        local s = stats[i]
        row.name:SetText(s and s[1] or "")
        row.value:SetText(s and s[2] or "")
    end
    for i, g in ipairs(GEAR) do view.gear[i]:SetText(GearText(g[2])) end
    local bars = { _G.HOTBAR_CATEGORY_PRIMARY, _G.HOTBAR_CATEGORY_BACKUP }
    for b = 1, 2 do
        for i = 1, 6 do
            local text = SkillText(i + 2, bars[b])
            view.skills[b][i]:SetText((i == 6 and "ULT  " or (i .. "  ")) .. text)
        end
    end
    view.cp:SetText(ChampionText())
end

function SM.ProfileHide()
    EM:UnregisterForUpdate(WATCH)
    byCmd = false
    if view then view.root:SetHidden(true) end
end

-- HUD復帰・設定画面を閉じた時に閉じるのは、設定画面のボタンで開いた一覧表だけ
function SM.ProfileHideFromScene()
    if not byCmd then SM.ProfileHide() end
end

local function Fighting()
    return IsUnitInCombat("player") and not IsUnitDead("player")
end

local function Watch()
    local fighting = Fighting()
    if fighting and not wasFighting then return SM.ProfileHide() end
    wasFighting = fighting
    local showing = (HUD_SCENE and HUD_SCENE:IsShowing()) or (HUD_UI_SCENE and HUD_UI_SCENE:IsShowing())
    view.root:SetHidden(not showing)
end

local function Open()
    if not view then Create() end
    Fill()
    view.root:SetHidden(false)
end

function SM.ProfileCommand()
    if byCmd then return SM.ProfileHide() end
    if Fighting() then
        d("[CombatStatMonitor] 戦闘中は一覧表を開けません")
        return
    end
    SM.ProfileHide()
    Open()
    byCmd, wasFighting = true, false
    EM:RegisterForUpdate(WATCH, 250, Watch)
    Watch()
end

function SM.ProfileMenuOptions()
    return {
        { type = "header", name = "ビルド一覧表 (/csm p)" },
        {
            type = "button", name = "一覧表を表示 / 閉じる",
            func = function()
                if view and not view.root:IsHidden() then return SM.ProfileHide() end
                SM.SheetHide()
                Open()
            end,
        },
    }
end
