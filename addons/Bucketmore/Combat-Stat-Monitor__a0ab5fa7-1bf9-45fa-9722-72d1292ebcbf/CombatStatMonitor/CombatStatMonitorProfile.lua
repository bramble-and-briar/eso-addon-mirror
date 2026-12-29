-- CombatStatMonitorProfile.lua (v1.3.2)
-- フレンドに見せるビルド一覧表(/csm p)。開いた時だけ情報を読みます。

local SM = CombatStatMonitor
local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER

local WIDTH, HEIGHT = 1560, 1040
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

local QUALITY = {
    [2] = { 0.35, 0.90, 0.35 }, [3] = { 0.35, 0.65, 1.00 }, [4] = { 0.75, 0.45, 1.00 },
    [5] = { 1.00, 0.82, 0.25 }, [6] = { 1.00, 0.55, 0.15 },
}

local function GearText(slotName)
    local slot = _G[slotName]
    local link = slot and Call("GetItemLink", _G.BAG_WORN, slot)
    if type(link) ~= "string" or link == "" then return "--" end
    local icon = Call("GetItemLinkIcon", link)
    local color = QUALITY[Call("GetItemLinkDisplayQuality", link) or 1] or WHITE
    local hasSet, setName = Call("GetItemLinkSetInfo", link)
    local name = (hasSet and Clean(setName)) or Clean(Call("GetItemLinkName", link)) or "--"
    local info = {}
    local weapon = EnumName("SI_WEAPONTYPE", Call("GetItemLinkWeaponType", link))
    local armor = EnumName("SI_ARMORTYPE", Call("GetItemLinkArmorType", link))
    if weapon or armor then info[#info + 1] = weapon or armor end
    local trait = EnumName("SI_ITEMTRAITTYPE", (Call("GetItemLinkTraitInfo", link)))
    if trait then info[#info + 1] = trait end
    if #info > 0 then name = name .. "  [" .. table.concat(info, "・") .. "]" end
    return name, icon, color
end

-- セットごとの部位数(表/裏の武器を分けて数える。両手武器は2部位)
local function SetCountText()
    local order, sets = {}, {}
    for _, g in ipairs(GEAR) do
        local slotName = g[2]
        local slot = _G[slotName]
        local link = slot and Call("GetItemLink", _G.BAG_WORN, slot)
        if type(link) == "string" and link ~= "" then
            local hasSet, setName = Call("GetItemLinkSetInfo", link)
            setName = hasSet and Clean(setName)
            if setName then
                local e = sets[setName]
                if not e then
                    e = { body = 0, front = 0, back = 0 }
                    sets[setName] = e
                    order[#order + 1] = setName
                end
                local two = _G.EQUIP_TYPE_TWO_HAND and Call("GetItemLinkEquipType", link) == _G.EQUIP_TYPE_TWO_HAND
                local key = "body"
                if slotName:find("BACKUP") then
                    key = "back"
                elseif slotName:find("_HAND$") and slotName ~= "EQUIP_SLOT_HAND" then
                    key = "front"
                end
                e[key] = e[key] + (two and 2 or 1)
            end
        end
    end
    local parts = {}
    for _, name in ipairs(order) do
        local e = sets[name]
        local front, back = e.body + e.front, e.body + e.back
        if front == back then
            parts[#parts + 1] = name .. " " .. front .. "部位"
        else
            parts[#parts + 1] = name .. " 表" .. front .. "・裏" .. back .. "部位"
        end
    end
    return "セット  " .. (#parts > 0 and table.concat(parts, "  /  ") or "--")
end

local function SkillText(slot, bar)
    if bar == nil then return "--" end
    local id = Call("GetSlotBoundId", slot, bar)
    if not id or id == 0 then return "--" end
    -- スクライビングのスキルは、アビリティIDに変換してから名前を取る
    if _G.ACTION_TYPE_CRAFTED_ABILITY and Call("GetSlotType", slot, bar) == _G.ACTION_TYPE_CRAFTED_ABILITY then
        id = Call("GetAbilityIdForCraftedAbilityId", id) or id
    end
    return Clean(Call("GetAbilityName", id)) or "--", Call("GetAbilityIcon", id)
end

-- セット中のスターを系統ごとにまとめる
local function ChampionGroups()
    local bar = _G.HOTBAR_CATEGORY_CHAMPION
    local order, groups = {}, {}
    if bar == nil then return order end
    for slot = 1, 12 do
        local id = Call("GetSlotBoundId", slot, bar)
        if id and id ~= 0 then
            local disc = Call("GetRequiredChampionDisciplineIdForSlot", slot, bar)
            local title = (disc and Clean(Call("GetChampionDisciplineName", disc))) or "スター"
            if not groups[title] then
                local color = GOLD
                local kind = disc and Call("GetChampionDisciplineType", disc)
                if kind ~= nil then
                    if kind == _G.CHAMPION_DISCIPLINE_TYPE_COMBAT then color = { 0.40, 0.70, 1.00 }
                    elseif kind == _G.CHAMPION_DISCIPLINE_TYPE_CONDITIONING then color = { 1.00, 0.45, 0.40 }
                    elseif kind == _G.CHAMPION_DISCIPLINE_TYPE_WORLD then color = { 0.45, 0.90, 0.45 }
                    end
                end
                groups[title] = { title = title, color = color, names = {} }
                order[#order + 1] = groups[title]
            end
            local g = groups[title].names
            g[#g + 1] = Clean(Call("GetChampionSkillName", id)) or "--"
        end
    end
    return order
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

    local function Box(x, y, w, h, color, alpha, level)
        count = count + 1
        local t = WM:CreateControl("CombatStatMonitorProfileB" .. count, root, CT_TEXTURE)
        t:SetDimensions(w, h)
        t:SetAnchor(TOPLEFT, root, TOPLEFT, x, y)
        t:SetColor(color[1], color[2], color[3], alpha)
        t:SetDrawLevel(level or 101)
        return t
    end
    local function Icon(x, y, size)
        Box(x - 2, y - 2, size + 4, size + 4, GOLD, 0.55, 102)
        Box(x, y, size, size, { 0, 0, 0 }, 1, 103)
        count = count + 1
        local t = WM:CreateControl("CombatStatMonitorProfileI" .. count, root, CT_TEXTURE)
        t:SetDimensions(size, size)
        t:SetAnchor(TOPLEFT, root, TOPLEFT, x, y)
        t:SetDrawLevel(104)
        t:SetHidden(true)
        return t
    end
    -- 枠: 薄い背景と金の線
    local function Panel(x, y, w, h, title)
        Box(x, y, w, h, { 0.12, 0.12, 0.20 }, 0.75)
        Box(x, y, w, 3, GOLD, 0.9, 102)
        return Label(x + 14, y + 10, w - 28, 34, 26, GOLD, title)
    end

    -- 外枠と見出し帯
    Box(0, 0, WIDTH, 5, GOLD, 1, 102)
    Box(0, HEIGHT - 5, WIDTH, 5, GOLD, 1, 102)
    Box(0, 0, 5, HEIGHT, GOLD, 1, 102)
    Box(WIDTH - 5, 0, 5, HEIGHT, GOLD, 1, 102)
    Box(5, 5, WIDTH - 10, 164, { 0.20, 0.14, 0.05 }, 0.65)
    view.classIcon = Icon(28, 30, 112)
    view.title = Label(166, 18, 1360, 54, 42, GOLD)
    view.basic = Label(166, 74, 1360, 96, 24, WHITE)

    view.statsTitle = Panel(20, 182, 330, 598)
    view.stats = {}
    for i = 1, 13 do
        local y = 232 + (i - 1) * 41
        if i % 2 == 1 then Box(26, y - 4, 318, 38, WHITE, 0.05, 102) end
        view.stats[i] = { name = Label(34, y, 190, 32, 22, { 0.75, 0.80, 0.90 }),
            value = Label(228, y, 112, 32, 23, WHITE) }
    end

    Panel(362, 182, 738, 598, "装備")
    view.gear = {}
    for i, g in ipairs(GEAR) do
        local y = 230 + (i - 1) * 39
        Label(376, y + 2, 76, 32, 21, GOLD, g[1])
        view.gear[i] = { icon = Icon(458, y, 34), text = Label(506, y + 2, 582, 32, 22, WHITE) }
    end

    view.skills = {}
    for b, title in ipairs({ "表のスキル", "裏のスキル" }) do
        local top = 182 + (b - 1) * 302
        Panel(1112, top, 428, 296, title)
        view.skills[b] = {}
        for i = 1, 6 do
            local y = top + 48 + (i - 1) * 41
            local ult = i == 6
            view.skills[b][i] = { icon = Icon(1128, y, 36),
                text = Label(1178, y + 3, 352, 32, 22, ult and GOLD or WHITE) }
        end
    end

    Box(20, 792, 1520, 40, { 0.20, 0.14, 0.05 }, 0.75)
    view.sets = Label(34, 796, 1492, 32, 23, GOLD)

    Panel(20, 844, 1520, 182, "チャンピオンポイント (セット中)")
    view.cp = {}
    for i = 1, 3 do
        local x = 34 + (i - 1) * 502
        view.cp[i] = { title = Label(x, 890, 490, 30, 22, GOLD), text = Label(x, 920, 490, 104, 20, WHITE) }
    end
end

local function SetIcon(control, path)
    local ok = type(path) == "string" and path ~= ""
    if ok then control:SetTexture(path) end
    control:SetHidden(not ok)
end

local function Fill()
    local name = Clean(Call("GetUnitName", "player")) or "--"
    local account = Clean(Call("GetUnitDisplayName", "player"))
    view.title:SetText(name .. (account and ("   " .. account) or ""))
    view.basic:SetText(BasicText())
    local classId = Call("GetUnitClassId", "player")
    SetIcon(view.classIcon, classId and (Call("ZO_GetGamepadClassIcon", classId) or Call("GetClassIcon", classId)))
    local pair = Call("GetActiveWeaponPairInfo")
    view.statsTitle:SetText("能力値" .. (pair == 1 and " (表バー)" or (pair == 2 and " (裏バー)" or "")))
    view.sets:SetText(SetCountText())
    local stats = SM.ProfileStats()
    for i, row in ipairs(view.stats) do
        local s = stats[i]
        row.name:SetText(s and s[1] or "")
        row.value:SetText(s and s[2] or "")
    end
    for i, g in ipairs(GEAR) do
        local text, icon, color = GearText(g[2])
        color = color or WHITE
        view.gear[i].text:SetText(text)
        view.gear[i].text:SetColor(color[1], color[2], color[3], 1)
        SetIcon(view.gear[i].icon, icon)
    end
    local bars = { _G.HOTBAR_CATEGORY_PRIMARY, _G.HOTBAR_CATEGORY_BACKUP }
    for b = 1, 2 do
        for i = 1, 6 do
            local text, icon = SkillText(i + 2, bars[b])
            view.skills[b][i].text:SetText((i == 6 and "ULT  " or "") .. text)
            SetIcon(view.skills[b][i].icon, icon)
        end
    end
    local groups = ChampionGroups()
    for i, col in ipairs(view.cp) do
        local g = groups[i]
        col.title:SetText(g and g.title or (i == 1 and "--" or ""))
        col.text:SetText(g and table.concat(g.names, "\n") or "")
        local c = g and g.color or GOLD
        col.title:SetColor(c[1], c[2], c[3], 1)
    end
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
        { type = "header", name = "ビルド一覧表" },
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
