-- Fury's Armory Toolset: the icon view of the side panel (2026.12.19.14).
--   Voracity asked for a visual build view; Albert approved the mockup
--   https://claude.ai/artifact/ENMJSYB5jNPtKkwKScVBqn. The picked variation's skill bars, champion
--   bar and gear are drawn with the game's own icons; hovering one shows the game's own tooltip.
--   The rest (attributes, passive stars, scribed skills) stays as text under it.
local A = FurysArmory

local function T() return A.Theme end
local function Clean(text) return zo_strformat("<<1>>", text or "") end

-- 2026.12.20.04: the pane is as wide as the side panel's text (the full window can be resized);
-- the gear and champion columns are each half of it.
local PANE_W = 330
local COL = 166
local pane                -- the container in the side panel's scroll child
function A.SetIconsWidth(w)
    PANE_W = w
    COL = zo_floor(w / 2)
    if pane then pane:SetWidth(w) end
end
local SKILL = 44          -- a skill icon
local SKILL_GAP = 6
local STAR = 22           -- a champion star
local PIECE = 38          -- a gear piece
local PIECE_ROW = 42
local HEAD_H = 22

local pool = { labels = {}, cells = {} }
local used = { labels = 0, cells = 0 }

-- The view the side panel uses: "icons" (new installs) or "text".
function A.SideView() return A.SV().sideView == "text" and "text" or "icons" end
function A.SetSideView(view) A.SV().sideView = view == "text" and "text" or nil end

local function Label(font, color)
    used.labels = used.labels + 1
    local label = pool.labels[used.labels]
    if not label then
        label = WINDOW_MANAGER:CreateControl("FurysArmoryIconsLabel" .. used.labels, pane, CT_LABEL)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        pool.labels[used.labels] = label
    end
    label:SetFont(font or T().FONT_SMALL)
    label:SetColor((color or T().TEXT):UnpackRGBA())
    label:SetDimensionConstraints(0, 0, 0, 0)
    label:SetMaxLineCount(0)
    label:SetHidden(false)
    label:ClearAnchors()
    return label
end

local function HideTips()
    ClearTooltip(AbilityTooltip)
    ClearTooltip(ItemTooltip)
    ClearTooltip(ChampionSkillTooltip)
end

-- One icon with an edge: the edge shows quality (gear), the ultimate (gold) or nothing.
-- cell.tip = { kind = "ability"|"item"|"champion", value = id or link }
local function Cell(size)
    used.cells = used.cells + 1
    local cell = pool.cells[used.cells]
    if not cell then
        local name = "FurysArmoryIconsCell" .. used.cells
        cell = WINDOW_MANAGER:CreateControl(name, pane, CT_BACKDROP)
        cell:SetEdgeTexture("", 1, 1, 2)
        -- 2026.12.19.17 (Albert: no tooltip on hover): the scroll child sits on the BACKGROUND layer,
        -- under the mouse-enabled scroll area, so the cells move up to the CONTROLS layer and the
        -- icon itself takes no mouse.
        cell:SetDrawLayer(DL_CONTROLS)
        cell:SetMouseEnabled(true)
        cell.icon = WINDOW_MANAGER:CreateControl(name .. "Icon", cell, CT_TEXTURE)
        cell.icon:SetDrawLayer(DL_CONTROLS)
        cell.icon:SetMouseEnabled(false)
        cell.icon:SetAnchor(TOPLEFT, cell, TOPLEFT, 2, 2)
        cell.icon:SetAnchor(BOTTOMRIGHT, cell, BOTTOMRIGHT, -2, -2)
        cell:SetHandler("OnMouseEnter", function(self)
            local tip = self.tip
            if not tip then return end
            if tip.kind == "crafted" then
                -- 2026.12.19.27 (Albert: the tooltip changed when he rescribed, without a load): a
                -- scribed skill shows the scripts the variation saved, not the ones you have now
                InitializeTooltip(AbilityTooltip, self, RIGHT, -8, 0, LEFT)
                AbilityTooltip:SetCraftedAbility(tip.value, tip.a, tip.b, tip.c, SCRIBING_TOOLTIP_DISPLAY_FLAGS_SHOW_SELECTED_SCRIPTS)
                if tip.differs then AbilityTooltip:AddLine(GetString(SI_FURYSARMORY_SCRIBE_TIP_DIFFERS), "", T().WARN:UnpackRGB()) end
            elseif tip.kind == "item" then
                InitializeTooltip(ItemTooltip, self, RIGHT, -8, 0, LEFT)
                ItemTooltip:SetLink(tip.value)
            elseif tip.kind == "champion" then
                InitializeTooltip(ChampionSkillTooltip, self, RIGHT, -8, 0, LEFT)
                ChampionSkillTooltip:SetAbilityId(GetChampionAbilityId(tip.value))
            else
                InitializeTooltip(AbilityTooltip, self, RIGHT, -8, 0, LEFT)
                AbilityTooltip:SetAbilityId(tip.value)
            end
        end)
        cell:SetHandler("OnMouseExit", HideTips)
        pool.cells[used.cells] = cell
    end
    cell:SetDimensions(size, size)
    cell:SetCenterColor(0, 0, 0, 0.55)
    cell:SetEdgeColor(T().EDGE:UnpackRGBA())
    cell.icon:SetColor(1, 1, 1, 1)
    cell.tip = nil
    cell:SetHidden(false)
    cell:ClearAnchors()
    return cell
end

local function Head(text, y)
    local label = Label(T().FONT_SMALL, T().BLUE)
    label:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, y)
    label:SetWidth(PANE_W)
    label:SetText(text)
    return y + HEAD_H
end

------------------------------------------------------------------------------
-- Skill bars
------------------------------------------------------------------------------
-- The ability id of a saved bar entry, in the morph the variation saved.
local function EntryAbility(e, morph)
    if e.l then
        local skill = A.SkillData(e.l, e.i)
        if not skill then return nil end
        if skill:IsCraftedAbility() then return GetAbilityIdForCraftedAbilityId(skill:GetCraftedAbilityId()) end
        local skillType, lineIndex = GetSkillLineIndicesFromSkillLineId(e.l)
        if not skillType then return nil end
        local k = morph[e.l .. ":" .. e.i]
        local id = GetSpecificSkillAbilityInfo(skillType, lineIndex, e.i, (k and k > 0) and k or MORPH_SLOT_BASE, 1)
        return id ~= 0 and id or nil
    end
    if e.id and e.id ~= 0 then return e.id end
    return nil
end

local function DrawBars(s, y)
    local live = A.LiveScripts()
    local morph = {}
    for _, e in ipairs(A.Skills(s)) do morph[e.l .. ":" .. e.i] = e.k end
    for _, cat in ipairs(A.BARS) do
        local bar = (s.bars or {})[cat]
        if bar and (cat ~= HOTBAR_CATEGORY_WEREWOLF or A.BarHasAny(bar)) then
            y = Head(A.BAR_NAMES[cat], y)
            for n = 1, A.LAST_SLOT - A.FIRST_SLOT + 1 do
                local e = bar[n] or {}
                local cell = Cell(SKILL)
                cell:SetAnchor(TOPLEFT, pane, TOPLEFT, (n - 1) * (SKILL + SKILL_GAP), y)
                local id = EntryAbility(e, morph)
                local key = e.l and (e.l .. ":" .. e.i)
                local saved = key and s.scripts and s.scripts[key]
                local skill = saved and A.SkillData(e.l, e.i)
                if id and skill and skill:IsCraftedAbility() then
                    cell.icon:SetTexture(GetAbilityIcon(id))
                    local a, b, c = saved:match("(%d+):(%d+):(%d+)")
                    cell.tip = { kind = "crafted", value = skill:GetCraftedAbilityId(), a = tonumber(a) or 0, b = tonumber(b) or 0, c = tonumber(c) or 0 }
                    -- other scripts than you have scribed now: a warning edge (rescribe at an altar)
                    if live[key] ~= saved then
                        cell:SetEdgeColor(T().WARN:UnpackRGBA())
                        cell.tip.differs = true
                    end
                elseif id then
                    cell.icon:SetTexture(GetAbilityIcon(id))
                    cell.tip = { kind = "ability", value = id }
                else
                    cell.icon:SetTexture("EsoUI/Art/ActionBar/abilityFrame64_up.dds")
                    cell.icon:SetColor(1, 1, 1, 0.35)
                end
                -- the ultimate gets a gold edge
                if (e.s or (A.FIRST_SLOT + n - 1)) == A.LAST_SLOT then cell:SetEdgeColor(T().GOLD:UnpackRGBA()) end
            end
            y = y + SKILL + 8
        end
    end
    return y
end

------------------------------------------------------------------------------
-- Champion bar: each tree's stars with their names (stars have no icons of their own, so the
-- game's slotted-star art in the tree's color, and the name beside it)
------------------------------------------------------------------------------
local TREE_COLOR = {
    [CHAMPION_DISCIPLINE_TYPE_WORLD] = "GOOD",
    [CHAMPION_DISCIPLINE_TYPE_COMBAT] = "BLUE",
    [CHAMPION_DISCIPLINE_TYPE_CONDITIONING] = "BAD",
}

local function DrawChampion(s, y)
    if not IsChampionSystemUnlocked() or not s.cp or #s.cp == 0 then return y end
    y = Head(GetString(SI_FURYSARMORY_ICONS_CHAMPION), y)
    local trees, order = {}, {}
    for _, c in ipairs(s.cp) do
        local d = GetRequiredChampionDisciplineIdForSlot(c.s, HOTBAR_CATEGORY_CHAMPION)
        if not trees[d] then trees[d] = {} order[#order + 1] = d end
        table.insert(trees[d], c)
    end
    for _, d in ipairs(order) do
        local kind = GetChampionDisciplineType(d)
        local color = T()[TREE_COLOR[kind] or "TEXT"]
        local textures = ZO_GetChampionBarDisciplineTextures(kind)
        local name = Label(T().FONT_SMALL, color)
        name:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, y)
        name:SetWidth(PANE_W)
        name:SetText(Clean(GetChampionDisciplineName(d)))
        y = y + 20
        for n, c in ipairs(trees[d]) do
            local col, row = (n - 1) % 2, zo_floor((n - 1) / 2)
            local x, top = col * COL, y + row * (STAR + 4)
            local cell = Cell(STAR)
            cell:SetCenterColor(0, 0, 0, 0)
            cell:SetEdgeColor(0, 0, 0, 0)
            cell:SetAnchor(TOPLEFT, pane, TOPLEFT, x, top)
            local label = Label(T().FONT_SMALL, c.id ~= 0 and T().TEXT or T().MUTED)
            label:SetAnchor(LEFT, cell, RIGHT, 6, 0)
            label:SetWidth(COL - STAR - 10)
            if c.id ~= 0 then
                cell.icon:SetTexture(textures and textures.slotted or "")
                cell.tip = { kind = "champion", value = c.id }
                label:SetText(Clean(GetChampionSkillName(c.id)))
            else
                cell.icon:SetTexture(textures and textures.empty or "")
                label:SetText(GetString(SI_LIBFURY_W_EMPTY))
            end
        end
        y = y + zo_ceil(#trees[d] / 2) * (STAR + 4) + 6
    end
    return y + 4
end

------------------------------------------------------------------------------
-- Gear: armor on the left, jewelry and both weapon bars on the right. Under each set name, where
-- the piece is now (with Gear storage on) or the slot.
------------------------------------------------------------------------------
local LEFT_SLOTS = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET }
local RIGHT_SLOTS = { EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2, EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }
local BACK_BAR = { [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true }

local function DrawPiece(slot, g, where, x, y)
    local cell = Cell(PIECE)
    cell:SetAnchor(TOPLEFT, pane, TOPLEFT, x, y)
    local top = Label(T().FONT_SMALL, T().TEXT)
    top:SetAnchor(TOPLEFT, cell, TOPRIGHT, 6, -1)
    top:SetWidth(COL - PIECE - 10)
    local under = Label(T().FONT_SMALL, T().MUTED)
    under:SetAnchor(TOPLEFT, top, BOTTOMLEFT, 0, -3)
    under:SetWidth(COL - PIECE - 10)
    -- 2026.12.20.02 (Voracity: "not found" sat on the set name): one line each, so a long set name
    -- ends in "..." instead of wrapping onto the line under it (the tooltip has the whole name)
    top:SetMaxLineCount(1)
    under:SetMaxLineCount(1)
    local slotName = Clean(GetString("SI_EQUIPSLOT", slot))
    if not g then
        cell.icon:SetTexture(ZO_Character_GetEmptyEquipSlotTexture(slot) or "")
        cell.icon:SetColor(1, 1, 1, 0.4)
        top:SetColor(T().MUTED:UnpackRGBA())
        top:SetText(slotName)
        under:SetText(GetString(SI_LIBFURY_W_EMPTY))
        return
    end
    cell.icon:SetTexture(GetItemLinkIcon(g.link))
    cell.tip = { kind = "item", value = g.link }
    cell:SetEdgeColor(GetItemQualityColor(GetItemLinkDisplayQuality(g.link)):UnpackRGBA())
    local hasSet, setName = GetItemLinkSetInfo(g.link)
    top:SetText(hasSet and Clean(setName) or Clean(GetItemLinkName(g.link)))
    if not hasSet then top:SetColor(T().SUB:UnpackRGBA()) end
    local w = where and where[slot]
    under:SetText(w or slotName)
    if w and w == GetString(SI_FURYSARMORY_NOT_FOUND) then
        under:SetColor(T().BAD:UnpackRGBA())
        cell:SetEdgeColor(T().BAD:UnpackRGBA())
    end
end

-- How many pieces of each set: body and front bar, and the back bar on its own.
local function SetCounts(gear)
    local sets, order = {}, {}
    for _, g in ipairs(gear) do
        local hasSet, setName, _, _, maxEquipped, setId = GetItemLinkSetInfo(g.link)
        if hasSet then
            -- 2026.12.23.02: Perfected and plain pieces count as one set, as the game counts them
            local plain = GetItemSetUnperfectedSetId(setId)
            if plain ~= 0 then setName = GetItemSetName(plain) end
            local name = Clean(setName)
            local e = sets[name]
            if not e then e = { name = name, max = maxEquipped or 0, front = 0, back = 0 } sets[name] = e order[#order + 1] = e end
            local count = GetItemLinkEquipType(g.link) == EQUIP_TYPE_TWO_HAND and 2 or 1
            if BACK_BAR[g.e] then e.back = e.back + count else e.front = e.front + count end
        end
    end
    table.sort(order, function(a, b) return (a.front + a.back) > (b.front + b.back) end)
    return order
end

local function DrawGear(s, where, y)
    if s.hubGear then return y end   -- ESO-Hub gear by description stays text
    y = Head(GetString(SI_LIBFURY_W_GEAR), y)
    local bySlot = {}
    for _, g in ipairs(s.gear or {}) do bySlot[g.e] = g end
    for n = 1, #LEFT_SLOTS do
        DrawPiece(LEFT_SLOTS[n], bySlot[LEFT_SLOTS[n]], where, 0, y + (n - 1) * PIECE_ROW)
        DrawPiece(RIGHT_SLOTS[n], bySlot[RIGHT_SLOTS[n]], where, COL, y + (n - 1) * PIECE_ROW)
    end
    y = y + #LEFT_SLOTS * PIECE_ROW + 6
    local counts = SetCounts(s.gear or {})
    if #counts > 0 then
        y = Head(GetString(SI_FURYSARMORY_ICONS_SETS), y)
        for _, e in ipairs(counts) do
            local name = Label(T().FONT_SMALL, T().TEXT)
            name:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, y)
            name:SetWidth(PANE_W - 130)
            name:SetText(e.name)
            local count = Label(T().FONT_SMALL, T().SUB)
            count:SetAnchor(TOPRIGHT, pane, TOPLEFT, PANE_W, y)
            count:SetWidth(128)
            count:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            if e.front > 0 then
                count:SetText(zo_strformat(GetString(SI_FURYSARMORY_ICONS_SET_COUNT), e.front, e.max))
            else
                count:SetText(zo_strformat(GetString(SI_FURYSARMORY_ICONS_SET_COUNT_BACK), e.back, e.max))
            end
            y = y + 20
        end
        y = y + 6
    end
    return y
end

------------------------------------------------------------------------------
-- Draws the icons for snapshot s into the side panel's scroll child, under `above`.
-- Returns the pane (the text below it anchors to it).
function A.DrawIcons(child, above, s, where)
    if not pane then
        pane = WINDOW_MANAGER:CreateControl("FurysArmoryIcons", child, CT_CONTROL)
        pane:SetWidth(PANE_W)
    end
    for _, label in ipairs(pool.labels) do label:SetHidden(true) end
    for _, cell in ipairs(pool.cells) do cell:SetHidden(true) cell.tip = nil end
    used.labels, used.cells = 0, 0
    pane:ClearAnchors()
    pane:SetAnchor(TOPLEFT, above, BOTTOMLEFT, 0, 6)
    local y = DrawBars(s, 0)
    y = DrawChampion(s, y + 2)
    y = DrawGear(s, where, y + 2)
    pane:SetHeight(y)
    pane:SetHidden(false)
    return pane
end

-- 2026.12.21.36 (ESO Profiler: the first click on a variation made about 130 controls at once):
-- the pane and its first cells and labels are made ahead of time, in steps, with the main window
-- (LibFury.Prebuild). They stay hidden until a variation is drawn.
local function MakePane()
    if pane then return end
    local child = FurysArmoryWindow:GetNamedChild("SideScroll"):GetNamedChild("ScrollChild")
    pane = WINDOW_MANAGER:CreateControl("FurysArmoryIcons", child, CT_CONTROL)
    pane:SetWidth(PANE_W)
    pane:SetHidden(true)
end
local function Prewarm(cells, labels)
    MakePane()
    local usedCells, usedLabels = used.cells, used.labels
    used.cells, used.labels = #pool.cells, #pool.labels
    for _ = 1, cells do Cell(SKILL):SetHidden(true) end
    for _ = 1, labels do Label():SetHidden(true) end
    used.cells, used.labels = usedCells, usedLabels
end
function A.IconSteps()
    local steps = {}
    for _ = 1, 5 do steps[#steps + 1] = function() Prewarm(10, 6) end end
    return steps
end

function A.HideIcons()
    if not pane then return end
    pane:SetHidden(true)
    pane:SetHeight(0)
    HideTips()
end
