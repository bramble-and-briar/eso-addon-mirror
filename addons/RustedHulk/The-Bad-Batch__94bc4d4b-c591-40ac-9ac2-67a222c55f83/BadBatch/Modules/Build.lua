--[[
    Build
    Part of "The Bad Batch" PvP suite for The Elder Scrolls Online (PS5 / console), by RustedHulk.

    A full-screen sheet of YOUR current build (layout "1B + S1", approved
    2026-12-16):
        header : name, race, class, mundus
        cards  : SKILLS (front/back/werewolf bar icons, scribed skills, Class Mastery, food)
                 CHAMPION (12 slotted stars, by tree)
                 GEAR (sets with counts, armour weights, traits, enchants,
                       jewelry, weapons, poisons)
        STATS  : Health / Magicka / Stamina (max + regen), Offense, Defense.
                 Your stats as they are right now, wherever you are (1.0.5).
                 Resists show a gold CAPPED pill at 33,100 (50% mitigation)
                 or how far off the cap they are. Crit Resist the same at 3,300
                 (cancels the base 50% crit damage bonus).
    Opened from the Bad Batch menu: Build card > Open My Build, or /bbbuild.

    Where the numbers come from (read from ESO's own UI source, Nov 2026):
      * Stats: GetPlayerStat(stat, STAT_BONUS_OPTION_APPLY_BONUS), the same
        call the game's own gamepad Character screen uses. These are your
        LIVE numbers, so in Cyrodiil they already include Battle Spirit.
      * 1.0.5 (RustedHulk): the Raw / Battle Spirit / Cont. Attack /
        Combined views and the L1 / R1 switch were removed. The sheet
        shows the live numbers only.
      * Skills: GetSlotTexture / GetSlotBoundId on HOTBAR_CATEGORY_PRIMARY and
        _BACKUP (slots 3-8, 8 = ultimate). Scribed skills: GUESS on the
        GetCraftedAbility* calls (wrapped so a miss just hides the line).
      * Champion: GetAssignableChampionBarStartAndEndSlots, GetSlotBoundId on
        HOTBAR_CATEGORY_CHAMPION, the tree of each slot and the game's own
        tree textures (ZO_GetChampionBarDisciplineTextures).
      * Mundus: GetUnitActiveMundusStoneBuffIndices (as the game's Character
        screen). Food: the PvP Alerts food finder.
      * Gear: item links on BAG_WORN.

    Lines marked "GUESS:" are not confirmed in game yet.
]]

local ADDON_NAME = "BadBatch_Build"

Build = Build or {}
local BD = Build

BD.name        = ADDON_NAME
BD.displayName = "Build"
BD.version     = "1.6.2"

local SV_VERSION = 1
local SCENE_NAME = "badBatchBuildGamepad"

local TEX_ICON   = "BadBatch/textures/bb_build.dds"
local TEX_CIRCLE = "BadBatch/textures/bb_circle.dds"

local RESIST_CAP = 33100   -- 50% mitigation
-- 0.9.5: Crit Resist. 66 points = 1% less crit damage taken (UESP Online:Critical_Resistance).
-- 3,300 cancels the base 50% crit bonus; attackers' extra Crit Damage still gets through.
local CRIT_CAP   = 3300

BD.defaults = {
    learned = {},      -- ["bs"] / ["ca"] = ability id of the buff, once seen
}


---------------------------------------------------------------------------
-- Style (same colours as the menu, rustedhulk.com)
---------------------------------------------------------------------------

local function Hex(hex, alpha)
    return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, alpha or 1 }
end

local C = {
    screen  = Hex("0B0706", 0.96),
    card    = Hex("1A110E"),
    tile    = Hex("2A1A14"),
    edge    = Hex("47190C"),
    rust    = Hex("700500"),
    gold    = Hex("FFDF6E"),
    text    = Hex("F4EFEA"),
    soft    = Hex("E6DCD4"),
    muted   = Hex("B39C90"),
    faint   = Hex("8A766C"),
    dark    = Hex("0B0706"),
    health  = Hex("E0675C"),
    magicka = Hex("6FA8DC"),
    stamina = Hex("7BC47F"),
    offense = Hex("FFDF6E"),
    defense = Hex("E8833A"),
}

local TREE_COLOR = {}   -- filled in Initialize (constants exist by then)

local FONT_TITLE = "ZoFontGamepad42"
local FONT_BIG   = "ZoFontGamepad34"
local FONT_ROW   = "ZoFontGamepad27"
local FONT_SMALL = "ZoFontGamepad20"

local L_BG, L_CARD, L_TILE, L_ICON, L_PILL, L_TEXT = 0, 2, 4, 6, 7, 10

local SIDE, GAP, RADIUS = 60, 24, 18
local HEAD_H  = 84    -- header block (0.8.7: "The Bad Batch · Build" line removed to give the page more room)
local STATS_H = 236   -- stats band (0.9.0: 250 -> 236, cards a little shorter)
local STRIP_H = 150   -- room left for the game's keybind strip (PS5 photo: strip top ~957 of 1080; 0.9.0 cards end ~922)

local wm = WINDOW_MANAGER

local function Paint(c, color) c:SetColor(color[1], color[2], color[3], color[4]) end

local function Tex(name, parent, color, level)
    local t = wm:CreateControl(name, parent, CT_TEXTURE)
    Paint(t, color)
    t:SetDrawLevel(level or L_CARD)
    return t
end

local function Label(name, parent, font, color, align)
    local l = wm:CreateControl(name, parent, CT_LABEL)
    l:SetFont(font)
    Paint(l, color)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetDrawLevel(L_TEXT)
    return l
end

-- Text that never wraps letter by letter (needs a width), "..." when too long.
local function Fit(l, lines)
    l:SetMaxLineCount(lines or 1)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
end

-- Rounded box from 4 quarters of bb_circle.dds + 3 rectangles (same as the menu).
local CORNERS = {
    { "TL", TOPLEFT,     0,   0.5, 0,   0.5 },
    { "TR", TOPRIGHT,    0.5, 1,   0,   0.5 },
    { "BL", BOTTOMLEFT,  0,   0.5, 0.5, 1   },
    { "BR", BOTTOMRIGHT, 0.5, 1,   0.5, 1   },
}

local function RBox(name, parent, radius, color, level)
    local box = wm:CreateControl(name, parent, CT_CONTROL)
    box.parts = {}
    for _, c in ipairs(CORNERS) do
        local t = Tex(name .. c[1], box, color, level)
        t:SetTexture(TEX_CIRCLE)
        t:SetTextureCoords(c[3], c[4], c[5], c[6])
        t:SetDimensions(radius, radius)
        t:SetAnchor(c[2], box, c[2], 0, 0)
        box.parts[#box.parts + 1] = t
    end
    local mid = Tex(name .. "C", box, color, level)
    mid:SetAnchor(TOPLEFT, box, TOPLEFT, radius, 0)
    mid:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -radius, 0)
    local left = Tex(name .. "L", box, color, level)
    left:SetAnchor(TOPLEFT, box, TOPLEFT, 0, radius)
    left:SetAnchor(BOTTOMRIGHT, box, BOTTOMLEFT, radius, -radius)
    local right = Tex(name .. "R", box, color, level)
    right:SetAnchor(TOPLEFT, box, TOPRIGHT, -radius, radius)
    right:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, -radius)
    box.parts[#box.parts + 1] = mid
    box.parts[#box.parts + 1] = left
    box.parts[#box.parts + 1] = right
    return box
end

local function PaintBox(box, color)
    for _, t in ipairs(box.parts) do Paint(t, color) end
end

local function Num(n)
    if n == nil then return "-" end
    n = zo_round(n)
    if ZO_CommaDelimitNumber then return ZO_CommaDelimitNumber(n) end
    return tostring(n)
end

local function Clean(s)
    if not s or s == "" then return "" end
    return zo_strformat("<<1>>", s)
end

-- 0.9.9: passes back every value (it used to stop at 7, which lost the
-- buff's ability id, so a Battle Spirit already on you was never taken out of Raw).
local function SafeReturn(ok, ...)
    if ok then return ... end
end
local function Safe(fn, ...)
    return SafeReturn(pcall(fn, ...))
end

---------------------------------------------------------------------------
-- Reading the build
---------------------------------------------------------------------------

local SKILL_SLOTS = { 3, 4, 5, 6, 7, 8 }   -- 8 = ultimate

local function ReadBar(hotbar)
    local bar = {}
    for i, slot in ipairs(SKILL_SLOTS) do
        local icon = Safe(GetSlotTexture, slot, hotbar)
        bar[i] = { icon = (icon and icon ~= "") and icon or nil, ult = (i == #SKILL_SLOTS) }
    end
    return bar
end

-- "Mender's Bond: Damage Shield, Sage's Remedy, Evasion" for each scribed skill slotted.
local function ReadScribed()
    local out, seen = {}, {}
    if not ACTION_TYPE_CRAFTED_ABILITY then return out end
    for _, hotbar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for _, slot in ipairs(SKILL_SLOTS) do
            if Safe(GetSlotType, slot, hotbar) == ACTION_TYPE_CRAFTED_ABILITY then
                local id = Safe(GetSlotBoundId, slot, hotbar)
                if id and not seen[id] then
                    seen[id] = true
                    local name = Clean(Safe(GetCraftedAbilityDisplayName, id))   -- GUESS
                    local scripts = {}
                    local a, b, c = Safe(GetCraftedAbilityActiveScriptIds, id)  -- GUESS
                    for _, sid in ipairs({ a, b, c }) do
                        if sid and sid ~= 0 then
                            local sn = Clean(Safe(GetCraftedAbilityScriptDisplayName, sid))  -- GUESS
                            if sn ~= "" then scripts[#scripts + 1] = sn end
                        end
                    end
                    if name ~= "" then
                        out[#out + 1] = #scripts > 0 and (name .. ": " .. table.concat(scripts, ", ")) or name
                    end
                end
            end
        end
    end
    return out
end

-- { { name = "Warfare", type = ..., stars = { {name, icon}, ... } }, ... } in bar order.
local function ReadChampion()
    local trees, byId = {}, {}
    local first, last = Safe(GetAssignableChampionBarStartAndEndSlots)
    if not first then return trees end
    for slot = first, last do
        local disciplineId = Safe(GetRequiredChampionDisciplineIdForSlot, slot, HOTBAR_CATEGORY_CHAMPION)
        if disciplineId then
            local tree = byId[disciplineId]
            if not tree then
                local dtype = Safe(GetChampionDisciplineType, disciplineId)
                local textures = ZO_GetChampionBarDisciplineTextures and dtype and ZO_GetChampionBarDisciplineTextures(dtype)
                tree = {
                    name  = Clean(Safe(GetChampionDisciplineName, disciplineId)),
                    color = TREE_COLOR[dtype] or C.muted,
                    icon  = textures and textures.slotted,
                    stars = {},
                }
                byId[disciplineId] = tree
                trees[#trees + 1] = tree
            end
            local skillId = Safe(GetSlotBoundId, slot, HOTBAR_CATEGORY_CHAMPION)
            local name = skillId and skillId ~= 0 and Clean(Safe(GetChampionSkillName, skillId)) or ""
            tree.stars[#tree.stars + 1] = name ~= "" and name or "Empty"
        end
    end
    return trees
end

-- 1.2.8: Class Mastery (Update 50). The mastery line is a class skill line with
-- isClassMastery = true (7th return of GetSkillLineDynamicInfo). The passives you
-- picked are the ones marked purchased. Masteries only work while you are not
-- subclassing, so a line from another class means they are off.
-- Returns { {name, icon}, ... } and a note when there are none.
local function ReadMastery()
    local picked, subclassed, hasLine = {}, false, false
    if not SKILL_TYPE_CLASS then return picked, "Not available" end
    local myClass = Safe(GetUnitClassId, "player")
    local numLines = Safe(GetNumSkillLines, SKILL_TYPE_CLASS) or 0
    for line = 1, numLines do
        local _, _, isActive, _, _, _, isMastery = Safe(GetSkillLineDynamicInfo, SKILL_TYPE_CLASS, line)
        local classId = GetSkillLineClassId and Safe(GetSkillLineClassId, SKILL_TYPE_CLASS, line)
        if isMastery then
            if not classId or classId == 0 or classId == myClass then
                hasLine = true
                for i = 1, (Safe(GetNumSkillAbilities, SKILL_TYPE_CLASS, line) or 0) do
                    local name, icon, _, _, _, purchased = Safe(GetSkillAbilityInfo, SKILL_TYPE_CLASS, line, i)
                    if purchased and name and name ~= "" then
                        picked[#picked + 1] = { name = Clean(name), icon = icon }
                    end
                end
            end
        elseif isActive and classId and classId ~= 0 and myClass and classId ~= myClass then
            subclassed = true
        end
    end
    if subclassed then return {}, "Off while subclassing" end
    if #picked == 0 then return picked, hasLine and "None picked" or "Not unlocked" end
    return picked
end

local function ReadMundus()
    local names = {}
    local indices = { Safe(GetUnitActiveMundusStoneBuffIndices, "player") }
    for _, buffIndex in ipairs(indices) do
        local name = Safe(GetUnitBuffInfo, "player", buffIndex)
        if name and name ~= "" then names[#names + 1] = Clean(name) end
    end
    return table.concat(names, ", ")
end

local function ReadFood()
    local PA = PvPAlerts
    if not (PA and PA.FindFoodBuff and PA.sv) then return nil end
    local buff = Safe(PA.FindFoodBuff, PA)
    if not buff then return "None" end
    local text = Clean(buff.name)
    if buff.timed and buff.ending then
        local left = buff.ending - GetFrameTimeSeconds()
        if left > 0 then text = text .. "  ·  " .. zo_round(left / 60) .. " min" end
    end
    return text
end

local BODY = { "EQUIP_SLOT_HEAD", "EQUIP_SLOT_SHOULDERS", "EQUIP_SLOT_CHEST", "EQUIP_SLOT_HAND",
               "EQUIP_SLOT_WAIST", "EQUIP_SLOT_LEGS", "EQUIP_SLOT_FEET" }
local JEWELRY = { "EQUIP_SLOT_NECK", "EQUIP_SLOT_RING1", "EQUIP_SLOT_RING2" }
local FRONT = { "EQUIP_SLOT_MAIN_HAND", "EQUIP_SLOT_OFF_HAND" }
local BACK  = { "EQUIP_SLOT_BACKUP_MAIN", "EQUIP_SLOT_BACKUP_OFF" }

local function Link(slotName)
    local slot = _G[slotName]
    if slot == nil then return nil end
    local link = Safe(GetItemLink, BAG_WORN, slot)
    if link and link ~= "" then return link end
end

-- "4 Impenetrable, 3 Reinforced" from a list of names (most first).
local function CountText(list)
    local counts, order = {}, {}
    for _, n in ipairs(list) do
        if n and n ~= "" then
            if not counts[n] then counts[n] = 0; order[#order + 1] = n end
            counts[n] = counts[n] + 1
        end
    end
    table.sort(order, function(a, b) return counts[a] > counts[b] end)
    local parts = {}
    for _, n in ipairs(order) do parts[#parts + 1] = counts[n] .. " " .. n end
    return table.concat(parts, ", ")
end

local function TraitName(link)
    local trait = Safe(GetItemLinkTraitInfo, link)
    if not trait or trait == ITEM_TRAIT_TYPE_NONE then return nil end
    return Clean(GetString("SI_ITEMTRAITTYPE", trait))
end

local function EnchantName(link)
    local has, header = Safe(GetItemLinkEnchantInfo, link)
    if not has or not header or header == "" then return nil end
    header = Clean(header)
    header = header:gsub(" [Ee]nchantment$", ""):gsub("^Glyph of ", "")   -- English tidy-up only
    return header
end

local function ReadGear()
    local g = { sets = {} }
    local sets, setOrder = {}, {}
    local function AddSet(link, weight, front, back)
        local hasSet, setName, _, _, maxEquipped, setId = Safe(GetItemLinkSetInfo, link, false)
        if not hasSet then return end
        local key = setId or setName
        local s = sets[key]
        if not s then
            s = { name = Clean(setName), max = maxEquipped or 5, front = 0, back = 0 }
            sets[key] = s
            setOrder[#setOrder + 1] = s
        end
        if front then s.front = s.front + weight end
        if back then s.back = s.back + weight end
    end
    local function Weight(link)
        return (Safe(GetItemLinkEquipType, link) == EQUIP_TYPE_TWO_HAND) and 2 or 1
    end

    local armor, traits, enchants = { 0, 0, 0 }, {}, {}
    for _, slot in ipairs(BODY) do
        local link = Link(slot)
        if link then
            AddSet(link, 1, true, true)
            local at = Safe(GetItemLinkArmorType, link)
            if at == ARMORTYPE_LIGHT then armor[1] = armor[1] + 1
            elseif at == ARMORTYPE_MEDIUM then armor[2] = armor[2] + 1
            elseif at == ARMORTYPE_HEAVY then armor[3] = armor[3] + 1 end
            traits[#traits + 1] = TraitName(link)
            enchants[#enchants + 1] = EnchantName(link)
        end
    end
    local weights = {}
    if armor[1] > 0 then weights[#weights + 1] = armor[1] .. " Light" end
    if armor[2] > 0 then weights[#weights + 1] = armor[2] .. " Medium" end
    if armor[3] > 0 then weights[#weights + 1] = armor[3] .. " Heavy" end
    g.apparel = table.concat(weights, " · ")
    g.apparelTraits = CountText(traits)
    g.apparelEnchants = CountText(enchants)

    local jt, je = {}, {}
    for _, slot in ipairs(JEWELRY) do
        local link = Link(slot)
        if link then
            AddSet(link, 1, true, true)
            jt[#jt + 1] = TraitName(link)
            je[#je + 1] = EnchantName(link)
        end
    end
    g.jewelry = CountText(jt)
    g.jewelryEnchants = CountText(je)

    local function Bar(slots, isFront)
        local parts = {}
        for _, slot in ipairs(slots) do
            local link = Link(slot)
            if link then
                AddSet(link, Weight(link), isFront, not isFront)
                local wt = Safe(GetItemLinkWeaponType, link)
                local name = wt and wt ~= WEAPONTYPE_NONE and Clean(GetString("SI_WEAPONTYPE", wt)) or Clean(GetItemLinkName(link))
                local extra = {}
                extra[#extra + 1] = TraitName(link)
                extra[#extra + 1] = EnchantName(link)
                if #extra > 0 then name = name .. " (" .. table.concat(extra, ", ") .. ")" end
                parts[#parts + 1] = name
            end
        end
        return table.concat(parts, " + ")
    end
    g.front = Bar(FRONT, true)
    g.back  = Bar(BACK, false)

    local poisons = {}
    local pf, pb = Link("EQUIP_SLOT_POISON"), Link("EQUIP_SLOT_BACKUP_POISON")
    if pf then poisons[#poisons + 1] = Clean(GetItemLinkName(pf)) .. " (front)" end
    if pb then poisons[#poisons + 1] = Clean(GetItemLinkName(pb)) .. " (back)" end
    g.poison = #poisons > 0 and table.concat(poisons, ", ") or "None"

    -- Set rows: the pill shows the most pieces you have on (either bar).
    -- 0.8.7: "5/3" confused (RustedHulk). When the bars differ, the name says
    -- where: "(front bar)", "(back bar)" or "(3 on back bar)".
    for _, s in ipairs(setOrder) do
        local f, b = zo_min(s.front, s.max), zo_min(s.back, s.max)
        local count, note = tostring(zo_max(f, b)), nil
        if f ~= b then
            if b == 0 then note = "front bar"
            elseif f == 0 then note = "back bar"
            elseif f > b then note = b .. " on back bar"
            else note = f .. " on front bar" end
        end
        s.count, s.sortBy = count, zo_max(f, b)
        s.label = note and (s.name .. " (" .. note .. ")") or s.name
        g.sets[#g.sets + 1] = s
    end
    table.sort(g.sets, function(a, b) return a.sortBy > b.sortBy end)
    return g
end

---------------------------------------------------------------------------
-- Stats: live numbers
---------------------------------------------------------------------------

local STAT_KEYS -- filled in Initialize: key -> STAT_* constant(s)

local BUFF_NAMES = { bs = "battle spirit", ca = "continuous attack" }

-- Which of the two buffs are on you now: { bs = abilityId, ca = abilityId }
function BD:ActiveBuffs()
    local active = {}
    local n = Safe(GetNumBuffs, "player") or 0
    for i = 1, n do
        local name, _, _, _, _, _, _, _, _, _, abilityId = Safe(GetUnitBuffInfo, "player", i)
        if name then
            local low = zo_strlower(name)
            for key, match in pairs(BUFF_NAMES) do
                if low:find(match, 1, true) then
                    active[key] = abilityId or true
                    if abilityId then self.sv.learned[key] = abilityId end
                end
            end
        end
    end
    return active
end


local function StatValue(statTypes, effects)
    -- penetration: the higher of physical and spell
    local best
    for _, st in ipairs(statTypes) do
        local v = (Safe(GetPlayerStat, st, STAT_BONUS_OPTION_APPLY_BONUS) or 0) - ((effects and effects[st]) or 0)
        if not best or v > best then best = v end
    end
    return best
end

-- 1.0.5 (RustedHulk): the sheet shows your stats as they are right now,
-- wherever you are (Battle Spirit included if you are in Cyrodiil). The
-- Raw / Battle Spirit / Cont. Attack / Combined views were removed.
function BD:ReadStats()
    local live = {}
    for key, statTypes in pairs(STAT_KEYS) do
        local v = StatValue(statTypes, nil)
        live[key] = v and zo_round(v)
    end
    return live
end

---------------------------------------------------------------------------
-- Screen
---------------------------------------------------------------------------

local function CardBox(name, parent)
    local c = wm:CreateControl(name, parent, CT_CONTROL)
    c.bg = RBox(name .. "Bg", c, RADIUS, C.card, L_CARD)
    c.bg:SetAnchorFill(c)
    return c
end

local function Heading(name, parent, text)
    local h = Label(name, parent, FONT_BIG, C.gold)
    h:SetAnchor(TOPLEFT, parent, TOPLEFT, 26, 18)
    h:SetText(text)
    return h
end

local function Small(name, parent, text, color)
    local l = Label(name, parent, FONT_SMALL, color or C.muted)
    l:SetText(text and zo_strupper(text) or "")
    return l
end

function BD:CreateScreen()
    if self.tlw then return end
    local W = GuiRoot:GetWidth() or 1920
    local H = GuiRoot:GetHeight() or 1080

    local tlw = wm:CreateTopLevelWindow("BadBatchBuild")
    tlw:SetAnchorFill(GuiRoot)
    tlw:SetHidden(true)
    self.tlw = tlw

    local bg = Tex("BadBatchBuildBg", tlw, C.screen, L_BG)
    bg:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, 0)
    bg:SetAnchor(BOTTOMRIGHT, tlw, BOTTOMRIGHT, 0, -STRIP_H + 6)

    local measure = Label("BadBatchBuildMeasure", tlw, FONT_SMALL, C.text)
    measure:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, 0)
    measure:SetAlpha(0)
    self.measure = measure

    -- Header
    local name = Label("BadBatchBuildName", tlw, FONT_TITLE, C.text)
    name:SetAnchor(BOTTOMLEFT, tlw, TOPLEFT, SIDE, HEAD_H - 16)
    self.nameLabel = name
    local who = Label("BadBatchBuildWho", tlw, FONT_ROW, C.text, TEXT_ALIGN_RIGHT)
    who:SetAnchor(BOTTOMRIGHT, tlw, TOPRIGHT, -SIDE, HEAD_H - 20)
    who:SetDimensions(W * 0.55, 36)
    Fit(who)
    self.whoLabel = who
    local rule = Tex("BadBatchBuildRule", tlw, C.edge, L_CARD)
    rule:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, HEAD_H)
    rule:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, 0, HEAD_H)
    rule:SetHeight(2)

    -- Three cards
    local top = HEAD_H + 20
    local colW = (W - 2 * SIDE - 2 * GAP) / 3
    local colH = H - STRIP_H - STATS_H - top - 24
    local inner = colW - 52

    local skills = CardBox("BadBatchBuildSkills", tlw)
    self.skillsCard = skills
    skills:SetAnchor(TOPLEFT, tlw, TOPLEFT, SIDE, top)
    skills:SetDimensions(colW, colH)
    local champ = CardBox("BadBatchBuildChamp", tlw)
    champ:SetAnchor(TOPLEFT, skills, TOPRIGHT, GAP, 0)
    champ:SetDimensions(colW, colH)
    local gear = CardBox("BadBatchBuildGear", tlw)
    gear:SetAnchor(TOPLEFT, champ, TOPRIGHT, GAP, 0)
    gear:SetDimensions(colW, colH)

    -- SKILLS
    Heading("BadBatchBuildSkillsH", skills, "SKILLS")
    self.bars = {}
    local y = 72
    self.barTitles = {}
    for b, title in ipairs({ "Front bar", "Back bar", "Werewolf bar" }) do
        local l = Small("BadBatchBuildBarT" .. b, skills, title)
        self.barTitles[b] = l
        l:SetAnchor(TOPLEFT, skills, TOPLEFT, 26, y)
        y = y + 28
        local tiles = {}
        for i = 1, #SKILL_SLOTS do
            local frame = RBox("BadBatchBuildTile" .. b .. "_" .. i, skills, 8, C.edge, L_TILE)
            frame:SetAnchor(TOPLEFT, skills, TOPLEFT, 26 + (i - 1) * 72, y)
            frame:SetDimensions(64, 64)
            local icon = Tex("BadBatchBuildIcon" .. b .. "_" .. i, frame, C.text, L_ICON)
            icon:SetAnchor(TOPLEFT, frame, TOPLEFT, 3, 3)
            icon:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -3, -3)
            tiles[i] = { frame = frame, icon = icon }
        end
        self.bars[b] = tiles
        y = y + 64 + 14
    end
    -- Scribed / Food sit under the werewolf bar when it shows, else under the back bar.
    self.pairTopWolf = y
    self.pairTopNoWolf = y - (28 + 64 + 14)
    local function Pair(key, title)
        local k = Small("BadBatchBuild" .. key .. "K", skills, title)
        k:SetAnchor(TOPLEFT, skills, TOPLEFT, 26, y)
        local v = Label("BadBatchBuild" .. key .. "V", skills, FONT_ROW, C.soft)
        v.key = k
        v:SetAnchor(TOPLEFT, k, BOTTOMLEFT, 0, 2)
        v:SetWidth(inner)
        v:SetVerticalAlignment(TEXT_ALIGN_TOP)
        Fit(v, 2)
        y = y + 90
        return v
    end
    self.scribedLabel = Pair("Scribed", "Scribed")
    self.foodLabel = Pair("Food", "Food")

    -- 1.3.8: Class Mastery lives in the Skills card (Craig), between Scribed and Food.
    -- Two picks side by side, icon + name, like the champion stars.
    local mt = Small("BadBatchBuildMasteryT", skills, "Class Mastery")
    self.mastery = { title = mt, rows = {} }
    for s = 1, 2 do
        local icon = Tex("BadBatchBuildMasteryI" .. s, skills, C.text, L_ICON)
        icon:SetDimensions(28, 28)
        local ml = Label("BadBatchBuildMasteryL" .. s, skills, FONT_ROW, C.soft)
        ml:SetAnchor(LEFT, icon, RIGHT, 8, 0)
        ml:SetWidth(inner / 2 - 44)
        Fit(ml)
        self.mastery.rows[s] = { icon = icon, label = ml }
    end
    local mn = Label("BadBatchBuildMasteryNote", skills, FONT_ROW, C.faint)
    mn:SetWidth(inner)
    Fit(mn)
    self.mastery.note = mn
    self.skillsInner = inner

    -- CHAMPION
    Heading("BadBatchBuildChampH", champ, "CHAMPION")
    self.trees = {}
    y = 72
    for t = 1, 3 do
        local tl = Small("BadBatchBuildTree" .. t, champ, "")
        tl:SetAnchor(TOPLEFT, champ, TOPLEFT, 26, y)
        local stars = {}
        for s = 1, 4 do
            local col, row = (s - 1) % 2, math.floor((s - 1) / 2)
            local icon = Tex("BadBatchBuildStarI" .. t .. "_" .. s, champ, C.text, L_ICON)
            icon:SetDimensions(28, 28)
            icon:SetAnchor(TOPLEFT, champ, TOPLEFT, 26 + col * (inner / 2), y + 30 + row * 36)
            local sl = Label("BadBatchBuildStarL" .. t .. "_" .. s, champ, FONT_ROW, C.text)
            sl:SetAnchor(LEFT, icon, RIGHT, 8, 0)
            sl:SetWidth(inner / 2 - 44)
            Fit(sl)
            stars[s] = { icon = icon, label = sl }
        end
        self.trees[t] = { label = tl, stars = stars }
        y = y + 30 + 2 * 36 + 18
    end


    -- GEAR
    Heading("BadBatchBuildGearH", gear, "GEAR")
    self.setRows = {}
    y = 70
    for i = 1, 6 do
        local pill = RBox("BadBatchBuildSetP" .. i, gear, 14, C.tile, L_PILL)
        pill:SetAnchor(TOPLEFT, gear, TOPLEFT, 26, y)
        pill:SetDimensions(64, 30)
        local count = Label("BadBatchBuildSetC" .. i, pill, FONT_SMALL, C.gold, TEXT_ALIGN_CENTER)
        count:SetAnchorFill(pill)
        local sname = Label("BadBatchBuildSetN" .. i, gear, FONT_ROW, C.text)
        sname:SetAnchor(LEFT, pill, RIGHT, 12, 0)
        sname:SetWidth(inner - 80)
        Fit(sname)
        self.setRows[i] = { pill = pill, count = count, name = sname }
        y = y + 36
    end
    self.gearTop = y
    self.gearRows = {}
    for i, title in ipairs({ "Apparel", "Jewelry", "Weapons", "Poison" }) do
        local k = Small("BadBatchBuildGearK" .. i, gear, title)
        local v = Label("BadBatchBuildGearV" .. i, gear, FONT_SMALL, C.soft)
        v:SetWidth(inner)
        v:SetVerticalAlignment(TEXT_ALIGN_TOP)
        Fit(v, 2)
        self.gearRows[i] = { key = k, value = v }
    end
    self.gearCard = gear

    -- STATS band
    local bandTop = top + colH + 22
    local st = Label("BadBatchBuildStatsH", tlw, FONT_BIG, C.gold)
    st:SetAnchor(TOPLEFT, tlw, TOPLEFT, SIDE, bandTop)
    st:SetText("STATS")


    local cardsTop = bandTop + 52
    local cardH = STATS_H - 52 - 6
    -- 0.9.3 (RustedHulk): three cards, no coloured top lines. Health, Magicka
    -- and Stamina share one Resources card (max + regen each).
    local avail = W - 2 * SIDE - 2 * 18
    local widths = { avail * 0.40, avail * 0.30, avail * 0.30 }
    local x = SIDE
    self.pools, self.lists = {}, {}
    local pools = { { "Health", "hmax", "hreg" }, { "Magicka", "mmax", "mreg" }, { "Stamina", "smax", "sreg" } }
    local REGEN_W, MAX_W = 120, 150
    local function RowY(r) return 44 + (r - 1) * ((cardH - 52) / 3) end
    for i = 1, 3 do
        local cardW = widths[i]
        local card = CardBox("BadBatchBuildStat" .. i, tlw)
        card:SetAnchor(TOPLEFT, tlw, TOPLEFT, x, cardsTop)
        card:SetDimensions(cardW, cardH)
        x = x + cardW + 18
        local title = Small("BadBatchBuildStatT" .. i, card, "", C.gold)
        title:SetAnchor(TOPLEFT, card, TOPLEFT, 20, 14)
        if i == 1 then
            title:SetText("RESOURCES")
            local hMax = Small("BadBatchBuildStatHMax", card, "Max")
            hMax:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            hMax:SetDimensions(MAX_W, 26)
            hMax:SetAnchor(TOPRIGHT, card, TOPRIGHT, -(20 + REGEN_W + 20), 14)
            local hReg = Small("BadBatchBuildStatHReg", card, "Regen")
            hReg:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            hReg:SetDimensions(REGEN_W, 26)
            hReg:SetAnchor(TOPRIGHT, card, TOPRIGHT, -20, 14)
            for r, pdef in ipairs(pools) do
                local ry = RowY(r)
                local k = Label("BadBatchBuildStatPK" .. r, card, FONT_ROW, C.soft)
                k:SetAnchor(TOPLEFT, card, TOPLEFT, 20, ry)
                k:SetText(pdef[1])
                local mv = Label("BadBatchBuildStatPM" .. r, card, FONT_BIG, C.text, TEXT_ALIGN_RIGHT)
                mv:SetDimensions(MAX_W, 40)
                mv:SetAnchor(TOPRIGHT, card, TOPRIGHT, -(20 + REGEN_W + 20), ry - 4)
                local rv = Label("BadBatchBuildStatPR" .. r, card, FONT_BIG, C.text, TEXT_ALIGN_RIGHT)
                rv:SetDimensions(REGEN_W, 40)
                rv:SetAnchor(TOPRIGHT, card, TOPRIGHT, -20, ry - 4)
                self.pools[r] = { key = pdef[2], regen = pdef[3], maxLabel = mv, regenLabel = rv }
            end
        else
            local isOff = (i == 2)
            title:SetText(isOff and "OFFENSE" or "DEFENSE")
            local rows = {}
            for r = 1, 3 do
                local ry = RowY(r)
                local k = Label("BadBatchBuildStatK" .. i .. r, card, FONT_ROW, C.soft)
                k:SetAnchor(TOPLEFT, card, TOPLEFT, 20, ry)
                local v = Label("BadBatchBuildStatV" .. i .. r, card, FONT_BIG, C.text, TEXT_ALIGN_RIGHT)
                v:SetAnchor(TOPRIGHT, card, TOPRIGHT, -20, ry - 4)
                local tag = RBox("BadBatchBuildStatTag" .. i .. r, card, 12, C.gold, L_PILL)
                tag:SetAnchor(RIGHT, v, LEFT, -10, 2)
                tag:SetDimensions(90, 26)
                local tl = Label("BadBatchBuildStatTagL" .. i .. r, tag, FONT_SMALL, C.dark, TEXT_ALIGN_CENTER)
                tl:SetAnchorFill(tag)
                rows[r] = { key = k, value = v, tag = tag, tagLabel = tl }
            end
            self.lists[i - 1] = rows
        end
    end
end

function BD:TextWidth(text)
    local m = self.measure
    m:SetText(text or "")
    local w = m:GetTextWidth() or 0
    if w <= 0 then w = #(text or "") * 11 end
    return w
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local OFFENSE = { { "Weapon Damage", "wd" }, { "Spell Damage", "sd" }, { "Penetration", "pen" } }
local DEFENSE = { { "Phys Resist", "pres", RESIST_CAP }, { "Spell Resist", "sres", RESIST_CAP }, { "Crit Resist", "cres", CRIT_CAP } }

function BD:DrawStats()
    local cur = self.stats or self:ReadStats()
    self.stats = cur
    local function ChangeColor() return C.text end
    for _, p in ipairs(self.pools) do
        p.maxLabel:SetText(Num(cur[p.key]))
        Paint(p.maxLabel, ChangeColor(p.key))
        p.regenLabel:SetText(Num(cur[p.regen]))
        Paint(p.regenLabel, ChangeColor(p.regen))
    end

    for li, spec in ipairs({ OFFENSE, DEFENSE }) do
        for r, row in ipairs(self.lists[li]) do
            local s = spec[r]
            local v = cur[s[2]]
            row.key:SetText(s[1])
            row.value:SetText(Num(v))
            Paint(row.value, ChangeColor(s[2]))
            row.tag:SetHidden(true)
            if s[3] and v then
                row.tag:SetHidden(false)
                local text
                local cap = s[3]
                if v >= cap then
                    text = "CAPPED"
                    PaintBox(row.tag, C.gold); Paint(row.tagLabel, C.dark); Paint(row.value, C.gold)
                else
                    text = string.format("%.1fK TO CAP", (cap - v) / 1000)
                    PaintBox(row.tag, C.tile); Paint(row.tagLabel, C.muted)
                end
                row.tagLabel:SetText(text)
                row.tag:SetWidth(self:TextWidth(text) + 20)
            end
        end
    end
end

function BD:Draw()
    if not self.tlw then return end
    -- Header
    self.nameLabel:SetText(GetDisplayName() or Clean(GetUnitName("player")))   -- 1.0.3: account name (RustedHulk)
    local parts = { Clean(GetUnitRace("player")), Clean(GetUnitClass("player")) }
    local mundus = ReadMundus()
    if mundus ~= "" then parts[#parts + 1] = mundus end
    self.whoLabel:SetText(table.concat(parts, "   |   "))

    -- Skills
    -- 0.8.7: werewolf bar too (its own hotbar; shown when it has skills slotted)
    local wolfBar = HOTBAR_CATEGORY_WEREWOLF and ReadBar(HOTBAR_CATEGORY_WEREWOLF)
    local hasWolf = false
    if wolfBar then
        for _, s in ipairs(wolfBar) do if s.icon then hasWolf = true end end
    end
    local bars = { ReadBar(HOTBAR_CATEGORY_PRIMARY), ReadBar(HOTBAR_CATEGORY_BACKUP), hasWolf and wolfBar or nil }
    local scribed = ReadScribed()
    local scribedLines = zo_clamp(#scribed, 1, 2)
    local picked, masteryNote = ReadMastery()

    -- 1.3.8: the Skills card is laid out here so Scribed, Class Mastery and Food
    -- always fit; with the werewolf bar showing, the skill tiles get a bit smaller.
    local card = self.skillsCard
    local size = 64
    if hasWolf then size = (scribedLines > 1) and 46 or 52 end
    local y = 72
    for b, tiles in ipairs(self.bars) do
        local bar = bars[b]
        local title = self.barTitles[b]
        title:SetHidden(bar == nil)
        title:ClearAnchors()
        title:SetAnchor(TOPLEFT, card, TOPLEFT, 26, y)
        for i, tile in ipairs(tiles) do
            tile.frame:SetHidden(bar == nil)
            tile.frame:ClearAnchors()
            tile.frame:SetAnchor(TOPLEFT, card, TOPLEFT, 26 + (i - 1) * (size + 8), y + 26)
            tile.frame:SetDimensions(size, size)
            local s = bar and bar[i]
            if s then
                PaintBox(tile.frame, s.ult and C.gold or C.edge)
                tile.icon:SetHidden(s.icon == nil)
                if s.icon then tile.icon:SetTexture(s.icon) end
            end
        end
        if bar then y = y + 26 + size + 12 end
    end

    -- Scribed
    self.scribedLabel.key:ClearAnchors()
    self.scribedLabel.key:SetAnchor(TOPLEFT, card, TOPLEFT, 26, y)
    self.scribedLabel:SetText(#scribed > 0 and table.concat(scribed, "\n") or "None slotted")
    y = y + 26 + 30 * scribedLines + 12

    -- Class Mastery
    local m = self.mastery
    m.title:ClearAnchors()
    m.title:SetAnchor(TOPLEFT, card, TOPLEFT, 26, y)
    for i, row in ipairs(m.rows) do
        local pick = picked[i]
        row.icon:ClearAnchors()
        row.icon:SetAnchor(TOPLEFT, card, TOPLEFT, 26 + (i - 1) * (self.skillsInner / 2), y + 28)
        row.icon:SetHidden(pick == nil or not pick.icon or pick.icon == "")
        row.label:SetHidden(pick == nil)
        if pick then
            if pick.icon and pick.icon ~= "" then row.icon:SetTexture(pick.icon) end
            row.label:SetText(pick.name)
        end
    end
    m.note:ClearAnchors()
    m.note:SetAnchor(TOPLEFT, card, TOPLEFT, 26, y + 26)
    m.note:SetHidden(#picked > 0)
    m.note:SetText(masteryNote or "")
    y = y + 28 + 32 + 12

    -- Food
    self.foodLabel.key:ClearAnchors()
    self.foodLabel.key:SetAnchor(TOPLEFT, card, TOPLEFT, 26, y)
    self.foodLabel:SetText(ReadFood() or "Turn on Alerts to see food")

    -- Champion
    local trees = ReadChampion()
    for t, ui in ipairs(self.trees) do
        local tree = trees[t]
        ui.label:SetHidden(tree == nil)
        if tree then
            ui.label:SetText(zo_strupper(tree.name))
            Paint(ui.label, tree.color)
        end
        for s, star in ipairs(ui.stars) do
            local name = tree and tree.stars[s]
            star.icon:SetHidden(name == nil)
            star.label:SetHidden(name == nil)
            if name then
                if tree.icon then star.icon:SetTexture(tree.icon) end
                star.label:SetText(name)
                Paint(star.label, name == "Empty" and C.faint or C.text)
            end
        end
    end

    -- Gear
    local g = ReadGear()
    for i, row in ipairs(self.setRows) do
        local s = g.sets[i]
        row.pill:SetHidden(s == nil)
        row.name:SetHidden(s == nil)
        if s then
            row.count:SetText(s.count)
            row.name:SetText(s.label)
        end
    end
    local values = {
        table.concat({ g.apparel, g.apparelTraits, g.apparelEnchants }, "  ·  "),
        g.jewelry .. ((g.jewelryEnchants ~= "") and ("  ·  " .. g.jewelryEnchants) or ""),
        "Front: " .. (g.front ~= "" and g.front or "-") .. "\nBack: " .. (g.back ~= "" and g.back or "-"),
        g.poison,
    }
    local y = 70 + 36 * zo_min(#g.sets, #self.setRows) + 10
    for i, row in ipairs(self.gearRows) do
        row.key:ClearAnchors(); row.value:ClearAnchors()
        row.key:SetAnchor(TOPLEFT, self.gearCard, TOPLEFT, 26, y)
        row.value:SetAnchor(TOPLEFT, row.key, BOTTOMLEFT, 0, 2)
        row.value:SetText(values[i] ~= "" and values[i] or "-")
        local twoLines = values[i]:find("\n", 1, true) or (self:TextWidth(values[i]) > row.value:GetWidth())
        y = y + 26 + (twoLines and 56 or 30) + 10
    end

    -- Stats: read once each time the sheet opens (0.9.9), so switching
    -- views compares the same numbers instead of a fresh reading.
    if not self.stats then self.stats = self:ReadStats() end
    self:DrawStats()
end


---------------------------------------------------------------------------
-- Scene
---------------------------------------------------------------------------

function BD:CreateScene()
    self:CreateScreen()
    self.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        { name = "Back", keybind = "UI_SHORTCUT_NEGATIVE",
          callback = function() SCENE_MANAGER:HideCurrentScene() end },
    }
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    if FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then
        scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    end
    if MINIMIZE_CHAT_FRAGMENT then scene:AddFragment(MINIMIZE_CHAT_FRAGMENT) end
    scene:AddFragment(ZO_SimpleSceneFragment:New(self.tlw))
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
            self.stats = nil
            zo_callLater(function() self:SafeDraw() end, 0)
            -- food minutes tick down while open
            EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "Tick", 5000, function() self:SafeDraw() end)
        elseif newState == SCENE_HIDDEN then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
            EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "Tick")
        end
    end)
    self.scene = scene
end

-- A read error must not leave a blank screen: keep what drew and say why in the menu.
function BD:SafeDraw()
    local ok, err = pcall(self.Draw, self)
    if not ok then self.lastError = tostring(err) end
end

function BD:Open()
    if not self.scene then return end
    if BadBatch and BadBatch.IsEnabled and not BadBatch:IsEnabled() then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return
    end
    SCENE_MANAGER:Push(SCENE_NAME)
end

---------------------------------------------------------------------------
-- Menu
---------------------------------------------------------------------------


function BD:RegisterMenu()
    if not (BadBatch and BadBatch.RegisterTool) then return end
    BadBatch:RegisterTool({
        id = "build",
        icon = TEX_ICON,
        name = "Build",
        order = 15,
        subtitle = "Your build",
        description = "Your current build on one screen: skills, champion stars, gear and the stats that matter in PvP.",
        pages = {
            {
                name = "Build",
                description = "Opens a full-screen sheet of the build you have on now, with your stats as they are right now.",
                options = {
                    { type = "button", label = "Open My Build", buttonText = "OPEN",
                      tooltip = "Shows your skills, champion stars, gear and stats. Also /bbbuild.",
                      onClick = function() self:Open() end },
                    { type = "info", label = "Last error", diag = true, value = function() return self.lastError or "None" end },
                },
            },
        },
    })
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function BD:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("Build_SV", SV_VERSION, nil, self.defaults)
    self.sv.learned = self.sv.learned or {}

    STAT_KEYS = {
        hmax = { STAT_HEALTH_MAX },  hreg = { STAT_HEALTH_REGEN_COMBAT },
        mmax = { STAT_MAGICKA_MAX }, mreg = { STAT_MAGICKA_REGEN_COMBAT },
        smax = { STAT_STAMINA_MAX }, sreg = { STAT_STAMINA_REGEN_COMBAT },
        wd   = { STAT_POWER },       sd   = { STAT_SPELL_POWER },
        pen  = { STAT_PHYSICAL_PENETRATION, STAT_SPELL_PENETRATION },
        pres = { STAT_PHYSICAL_RESIST }, sres = { STAT_SPELL_RESIST },
        cres = { STAT_CRITICAL_RESISTANCE },
    }
    if CHAMPION_DISCIPLINE_TYPE_COMBAT then
        TREE_COLOR[CHAMPION_DISCIPLINE_TYPE_COMBAT] = C.magicka         -- Warfare, blue
        TREE_COLOR[CHAMPION_DISCIPLINE_TYPE_CONDITIONING] = C.health    -- Fitness, red
        TREE_COLOR[CHAMPION_DISCIPLINE_TYPE_WORLD] = C.stamina          -- Craft, green
    end

    self:CreateScene()
    self:RegisterMenu()
    SLASH_COMMANDS["/bbbuild"] = function() self:Open() end

    -- Learn the two buffs whenever they show up, even with the sheet closed.
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_EFFECT_CHANGED, function(_, changeType, _, effectName, unitTag, _, _, _, _, _, _, _, _, _, _, abilityId)
        if changeType ~= EFFECT_RESULT_GAINED or not effectName then return end
        local low = zo_strlower(effectName)
        for key, match in pairs(BUFF_NAMES) do
            if low:find(match, 1, true) and abilityId then self.sv.learned[key] = abilityId end
        end
    end)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
end

-- Bundled in the Bad Batch add-on: wait for "BadBatch" to load.
local HOST_ADDON = "BadBatch"

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= HOST_ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    BD:Initialize()
end)
