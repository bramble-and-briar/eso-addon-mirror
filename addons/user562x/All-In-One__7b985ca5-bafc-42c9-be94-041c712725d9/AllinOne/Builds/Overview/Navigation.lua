local ME = AllinOne
local Builds = ME.Builds
local Shared = Builds.share

--------------------------------------------------
-- Overview Tooltips
--------------------------------------------------
local function SetupOverviewNavigation()
    local EMPTY_TITLE  = "Empty"
    local EMPTY_SLOT   = "Nothing is slotted here."
    local EMPTY_GEAR   = "Nothing is equipped in this slot."
    local CLEAN_MUNDUS = "Your mundus stone can't be removed by addons, so you'll need to change it yourself."
    local NO_MUNDUS    = "This build doesn't have a mundus stone."

    local function Layout(tip, name, ...)
        local fn = tip[name] or ZO_Tooltip[name]
        return fn(tip, ...)
    end

    local function TitleTip(tip, title, text)
        Layout(tip, "LayoutTitleAndDescriptionTooltip", title, text)
    end

    local function SkillTip(tip, entry)
        local abilityId = Shared.SlotAbility(entry)
        if not abilityId or abilityId == 0 then
            TitleTip(tip, EMPTY_TITLE, EMPTY_SLOT)
            return
        end
        local skillData = Shared.FindSkill(entry)
        local progression
        if skillData and Shared.IsCrafted(skillData) and type(entry.sc) == "table" and (entry.sc[1] or 0) ~= 0 then
            CraftedTip(tip, entry, skillData)
            return
        elseif skillData and Shared.IsCrafted(skillData) then
            progression = skillData:GetPointAllocatorProgressionData()
        else
            progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(abilityId)
        end
        if progression then
            Layout(tip, "LayoutSkillProgression", progression)
        else
            Layout(tip, "LayoutSimpleAbility", abilityId)
        end
    end

    local function QuickslotTip(tip, entry)
        if not entry or (entry.icon or "") == "" then
            TitleTip(tip, EMPTY_TITLE, EMPTY_SLOT)
        elseif entry.t == ACTION_TYPE_ITEM and entry.link and entry.link ~= "" then
            Layout(tip, "LayoutItem", entry.link)
        elseif entry.t == ACTION_TYPE_COLLECTIBLE and entry.id and entry.id ~= 0 then
            Layout(tip, "LayoutCollectibleFromLink", GetCollectibleLink(entry.id))
        else
            TitleTip(tip, ZO_CachedStrFormat("<<C:1>>", entry.n or ""), nil)
        end
    end

    local function GearTip(tip, slot)
        local gear = Shared.overview.build and Shared.overview.build.gear or {}
        local item = gear[slot]
        if item and item.link and item.link ~= "" then
            Layout(tip, "LayoutItem", item.link)
        else
            TitleTip(tip, GetString("SI_EQUIPSLOT", slot), EMPTY_GEAR)
        end
    end

    local function LineTip(tip, lineData)
        local header = tip:AcquireSection(tip:GetStyle("bodyHeader"))
        header:AddLine(Shared.LineName(lineData), tip:GetStyle("title"))
        tip:AddSection(header)
        Layout(tip, "LayoutSkillLinePreview", lineData, true)
    end

    local function AttributesTip(tip)
        local saved = Shared.overview.build and Shared.overview.build.attributes or {}
        Layout(tip, "LayoutArmoryBuildAttributes", {
            GetAttributeSpentPoints = function(_, attribute) return saved[attribute] or 0 end,
        })
    end

    local function MundusTip(tip, stone)
        local build = Shared.overview.build or {}
        if not stone then
            TitleTip(tip, GetString(SI_STATS_MUNDUS_TITLE), build.clean and CLEAN_MUNDUS or NO_MUNDUS)
            return
        end
        local data = { name = Shared.MundusName(stone) }
        local buffs = Shared.MundusBuffs()
        for i = 1, #buffs do
            if buffs[i].stone == stone then
                local buffName, _, _, buffSlot = GetUnitBuffInfo("player", buffs[i].buffIndex)
                data.name = buffName
                data.description = GetAbilityEffectDescription(buffSlot)
                data.mundusBuffIndex = buffs[i].buffIndex
                break
            end
        end
        if not data.description then
            data.description = "Visit " .. Shared.MundusName(stone) .. " mundus stone to get it."
        end
        Layout(tip, "LayoutMundusTooltip", data)
    end

    local function CraftedTip(tip, entry, skillData)
        local craftedId = skillData:GetCraftedAbilityId()
        local scripts = entry.sc
        Layout(tip, "LayoutCraftedAbilityByIds", craftedId, scripts[1] or 0, scripts[2] or 0, scripts[3] or 0)
        if ResetCraftedAbilityScriptSelectionOverride then ResetCraftedAbilityScriptSelectionOverride() end
    end

    local function MasteryTip(tip, abilityId)
        if not abilityId then
            TitleTip(tip, "Class Mastery", "This build doesn't have any Class Mastery passives.")
            return
        end
        local progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(abilityId)
        if progression then
            Layout(tip, "LayoutSkillProgression", progression)
        else
            Layout(tip, "LayoutSimpleAbility", abilityId)
        end
    end

    local function PassivesTip(tip)
        local button = Shared.overview.primaryButton
        TitleTip(tip, "Passives", "Press " .. (button or "A") .. " to view all passives.")
    end

    local function StatTip(tip, stat)
        local stats = Shared.overview.build and Shared.overview.build.stats or {}
        local name = GetString("SI_DERIVEDSTATS", stat)
        local description = ZO_STAT_TOOLTIP_DESCRIPTIONS and ZO_STAT_TOOLTIP_DESCRIPTIONS[stat]
        local text = description and zo_strformat(GetString(description), stats[stat] or 0) or nil
        TitleTip(tip, name, text)
    end

    local function EffectsTip(tip)
        local effects = Shared.overview.build and Shared.overview.build.effects or {}
        if #effects == 0 then
            TitleTip(tip, "Active Effects", "No buffs, debuffs or food were active when this build was saved.")
            return
        end
        local lines = {}
        for i, effect in ipairs(effects) do
            local kind = effect.food and "Food" or (effect.debuff and "Debuff" or "Buff")
            local name = ZO_CachedStrFormat("<<C:1>>", effect.name or "")
            if effect.stacks then name = name .. " x" .. effect.stacks end
            local icon = (effect.icon and effect.icon ~= "") and zo_iconFormat(effect.icon, 32, 32) .. " " or ""
            lines[i] = icon .. name .. "  |c" .. Shared.NOTE_COLOR .. kind .. "|r"
        end
        TitleTip(tip, "Active Effects", table.concat(lines, "\n"))
    end

    local function NoPassivesTip(tip, group)
        TitleTip(tip, group.name .. " Passives", "This build has no points in passive stars.")
    end

    local function PassiveStarTip(tip, star)
        local skillData = CHAMPION_DATA_MANAGER and CHAMPION_DATA_MANAGER:GetChampionSkillData(star.id)
        if skillData then
            Layout(tip, "LayoutArmoryBuildChampionSkill", skillData)
        else
            TitleTip(tip, ZO_CachedStrFormat(SI_CHAMPION_STAR_NAME, GetChampionSkillName(star.id)), nil)
        end
    end

    local function ChampionTip(tip, slot)
        local champion = Shared.overview.build and Shared.overview.build.champion or {}
        local skillId = champion.stars and champion.stars[slot]
        local skillData = skillId and skillId ~= 0 and CHAMPION_DATA_MANAGER and CHAMPION_DATA_MANAGER:GetChampionSkillData(skillId)
        if skillData then
            Layout(tip, "LayoutArmoryBuildChampionSkill", skillData)
        else
            TitleTip(tip, EMPTY_TITLE, EMPTY_SLOT)
        end
    end

--------------------------------------------------
-- Overview Navigation
--------------------------------------------------
    local POINTER = { texture = "EsoUI/Art/Buttons/Gamepad/gp_menu_rightArrow.dds", size = 32, gap = 2 }
    local nav = { items = {}, index = nil }

    local function AddItem(item)
        nav.items[#nav.items + 1] = item
    end

    local function Unscaled(value)
        local scale = Shared.overview.frame and Shared.overview.frame:GetScale() or 1
        if scale <= 0 then return value end
        return value / scale
    end

    local function BoxItem(control, tip)
        AddItem({
            ref  = control,
            size = function() return Unscaled(control:GetWidth()), Unscaled(control:GetHeight()) end,
            tip  = tip,
        })
    end

    local function RowItem(row, tip)
        local rowH = row.rowH or Shared.ROW_H
        local iconSize = row.iconSize or Shared.ROW_ICON
        local gap = row.gap or 10
        local item = {
            ref     = row.icon,
            offsetY = -(rowH - iconSize) / 2,
            size    = function()
                local text = row.name:GetText() or ""
                return iconSize + gap + zo_min(Shared.TextWidth(row.name, text), Unscaled(row.name:GetWidth())), rowH
            end,
            tip     = tip,
        }
        AddItem(item)
        return item
    end

    local function CollectItems()
        nav.items = {}
        local build = Shared.overview.build or {}

        local quickslots = build.quickslots or {}
        local wheel = {}
        for slot, view in pairs(Shared.overview.quickslots) do wheel[view.index] = { slot = slot, view = view } end
        for _, entry in ipairs(wheel) do
            local slot = entry.slot
            BoxItem(entry.view.box.control, function(side) QuickslotTip(side, quickslots[slot]) end)
        end

        local first, last = Shared.SlotRange()
        for _, category in ipairs(Shared.BAR_CATEGORIES) do
            local saved = build.bars and build.bars[category] or {}
            for slot = first, last do
                local view = Shared.overview.bars[category].slots[slot]
                BoxItem(view.box.control, function(side) SkillTip(side, saved[slot]) end)
            end
        end

        for _, list in ipairs({ Shared.WEAPON_SLOTS, Shared.ARMOR_SLOTS, Shared.JEWELRY_SLOTS }) do
            for _, slot in ipairs(list) do
                RowItem(Shared.overview.gear[slot], function(side) GearTip(side, slot) end)
            end
        end

        local lines = build.lines or {}
        if build.clean then lines = Shared.ClassLines() end
        for i = 1, 3 do
            local row = Shared.overview.lines[i]
            local lineData = lines[i] and SKILLS_DATA_MANAGER:GetSkillLineDataById(lines[i])
            if lineData and not row.name:IsControlHidden() then
                RowItem(row, function(side) LineTip(side, lineData) end)
            end
        end
        for i, row in ipairs(Shared.overview.mastery) do
            if not row.name:IsControlHidden() then
                local abilityId = (Shared.overview.masteryList or {})[i]
                RowItem(row, function(tip) MasteryTip(tip, abilityId) end)
            end
        end

        local firstLabel = Shared.overview.attributes[Shared.ATTRIBUTES[1]]
        AddItem({
            ref  = firstLabel,
            size = function()
                local width = 0
                for _, attribute in ipairs(Shared.ATTRIBUTES) do
                    local label = Shared.overview.attributes[attribute]
                    width = zo_max(width, Shared.TextWidth(label, label:GetText() or ""))
                end
                return width, Shared.ROW_H * #Shared.ATTRIBUTES
            end,
            tip  = AttributesTip,
        })

        local stones = build.mundus or {}
        for i = 1, 2 do
            local row = Shared.overview.mundus[i]
            if not row.name:IsControlHidden() then
                local stone = stones[i]
                RowItem(row, function(side) MundusTip(side, stone) end)
            end
        end

        for _, group in ipairs(Shared.overview.champion) do
            local slots = {}
            for slot in pairs(group.rows) do slots[#slots + 1] = slot end
            table.sort(slots)
            for _, slot in ipairs(slots) do
                RowItem(group.rows[slot], function(side) ChampionTip(side, slot) end)
            end
        end

        local function CenterItem(label, tip)
            local text = label:GetText() or ""
            local labelW = Unscaled(label:GetWidth())
            local width = zo_min(Shared.TextWidth(label, text), labelW)
            local item = {
                ref     = label,
                offsetX = (labelW - width) / 2,
                size    = function() return width, Shared.ROW_H end,
                tip     = tip,
            }
            AddItem(item)
            return item
        end

        local passivesItem = CenterItem(Shared.overview.lowerPassives, PassivesTip)
        passivesItem.passives = true
        for _, cell in ipairs(Shared.overview.statCells) do
            if not cell.label:IsControlHidden() then
                if cell.effects then
                    CenterItem(cell.label, EffectsTip)
                else
                    local stat = cell.stat
                    CenterItem(cell.label, function(tip) StatTip(tip, stat) end)
                end
            end
        end
    end

    local function ItemRect(item)
        local scale = Shared.overview.frame:GetScale() or 1
        local width, height = item.size()
        local left = item.ref:GetLeft() + (item.offsetX or 0) * scale
        local top = item.ref:GetTop() + (item.offsetY or 0) * scale
        return left, top, left + width * scale, top + height * scale
    end

    local function CreateHighlight()
        if Shared.overview.highlight then return end
        local arrow = WINDOW_MANAGER:CreateControl(Shared.OVERVIEW_NAME .. "Pointer", Shared.overview.body.control, CT_TEXTURE)
        arrow:SetTexture(POINTER.texture)
        arrow:SetDimensions(POINTER.size, POINTER.size)
        arrow:SetDrawLevel(10)
        arrow:SetHidden(true)
        Shared.overview.highlight = arrow
    end

    local function PlaceHighlight(item)
        local arrow = Shared.overview.highlight
        if not (arrow and item) then return end
        local accent = ZO_ColorDef:New(ME:AccentHex())
        local r, g, b = accent:UnpackRGB()
        arrow:SetColor(r, g, b, 1)
        local _, height = item.size()
        local offsetX, offsetY = item.offsetX or 0, item.offsetY or 0
        arrow:ClearAnchors()
        arrow:SetAnchor(RIGHT, item.ref, TOPLEFT, offsetX - POINTER.gap, offsetY + height / 2)
        arrow:SetHidden(false)
    end

    local function ShowTip(item)
        local info = Shared.overview.info
        if not (info and info.tooltip) then return end
        info:ClearLines(true)
        if not item then return end
        local ok = pcall(item.tip, info.tooltip)
        if not ok then info:ClearLines(true) end
        info:ResetToTop()
        zo_callLater(function() info:ResetToTop() end, 1)
    end

    local function Select(index)
        local item = nav.items[index]
        if not item then return end
        nav.index = index
        PlaceHighlight(item)
        ShowTip(item)
        if Shared.overview.keybinds and KEYBIND_STRIP then KEYBIND_STRIP:UpdateKeybindButtonGroup(Shared.overview.keybinds) end
    end

    local function CollectPassiveItems()
        nav.items = {}
        for _, group in ipairs(Shared.overview.champion) do
            for _, row in ipairs(group.pageRows) do
                if not row.name:IsControlHidden() then
                    local star = row.star
                    local item
                    if star then
                        item = RowItem(row, function(tip) PassiveStarTip(tip, star) end)
                    else
                        item = RowItem(row, function(tip) NoPassivesTip(tip, group) end)
                    end
                    item.pageGroup = group
                end
            end
        end
    end

    local function SetView(view)
        local onPage = view == "passives"
        Shared.overview.view = view
        Shared.overview.barsGroup:SetHidden(onPage)
        Shared.overview.wheel:SetHidden(onPage)
        if Shared.overview.lower then Shared.overview.lower:SetHidden(onPage) end
        for _, column in ipairs(Shared.overview.columns) do column.control:SetHidden(onPage) end
        if Shared.overview.passiveView then Shared.overview.passiveView:SetHidden(not onPage) end
    end

    function Shared.overview.SelectedGroup()
        if Shared.overview.view == "passives" then return nil end
        local item = nav.items[nav.index]
        return item and item.passives or nil
    end

    function Shared.overview.OpenPassives()
        if not Shared.overview.SelectedGroup() then return end
        nav.mainIndex = nav.index
        SetView("passives")
        CollectPassiveItems()
        Select(1)
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    end

    function Shared.overview.ClosePassives()
        SetView("main")
        CollectItems()
        Select(nav.mainIndex or 1)
        PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
    end

    local function Nearest(dx, dy)
        local current = nav.items[nav.index]
        if not current then return nil end
        local cl, ct, cr, cb = ItemRect(current)
        local cx, cy = (cl + cr) / 2, (ct + cb) / 2
        local best, bestScore
        for index, item in ipairs(nav.items) do
            if index ~= nav.index then
                local l, t, r, b = ItemRect(item)
                local along = ((l + r) / 2 - cx) * dx + ((t + b) / 2 - cy) * dy
                local edge, across
                if dx ~= 0 then
                    edge = dx > 0 and (l - cr) or (cl - r)
                    across = zo_max(0, t - cb, ct - b)
                else
                    edge = dy > 0 and (t - cb) or (ct - b)
                    across = zo_max(0, l - cr, cl - r)
                end
                if along > 1 and across <= along then
                    local score = zo_max(0, edge) + across * 2
                    if not bestScore or score < bestScore then
                        best, bestScore = index, score
                    end
                end
            end
        end
        return best
    end

    local function Move(dx, dy)
        local index = Nearest(dx, dy)
        if index then
            Select(index)
            PlaySound(SOUNDS.HOR_LIST_ITEM_SELECTED)
        end
    end

    local stockUpdate = ZO_GamepadFocus and ZO_GamepadFocus.UpdateDirectionalInput

    nav.vertical = {
        UpdateDirectionalInput = stockUpdate,
        MoveNext               = function() Move(0, 1) end,
        MovePrevious           = function() Move(0, -1) end,
    }

    nav.horizontal = {
        UpdateDirectionalInput = stockUpdate,
        MoveNext               = function() Move(1, 0) end,
        MovePrevious           = function() Move(-1, 0) end,
    }

    function Shared.overview.OnShown()
        CreateHighlight()
        SetView("main")
        CollectItems()
        if not nav.vertical.movementController then
            nav.vertical.movementController = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
            nav.horizontal.movementController = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL)
        end
        Select(1)
        if not nav.active and stockUpdate then
            DIRECTIONAL_INPUT:Activate(nav.vertical, Shared.overview.root)
            DIRECTIONAL_INPUT:Activate(nav.horizontal, Shared.overview.root)
            nav.active = true
        end
    end

    function Shared.overview.OnHiding()
        if nav.active then
            DIRECTIONAL_INPUT:Deactivate(nav.vertical)
            DIRECTIONAL_INPUT:Deactivate(nav.horizontal)
            nav.active = false
        end
        if Shared.overview.info then Shared.overview.info:ClearLines(true) end
        if Shared.overview.highlight then Shared.overview.highlight:SetHidden(true) end
        nav.index = nil
        nav.mainIndex = nil
        SetView("main")
    end
end

SetupOverviewNavigation()

function Builds:ShowOverview(build)
    if type(build) ~= "table" then return end
    Shared.CreateOverview()
    Shared.FillOverview(build)
    Shared.LayoutColumns()
    SCENE_MANAGER:Push(Shared.OVERVIEW_SCENE)
end

Builds.shared = {
    Snapshot     = Shared.Snapshot,
    SlotAbility  = Shared.SlotAbility,
    SlotRange    = Shared.SlotRange,
    Refresh      = Shared.RefreshPanel,
    IsOn         = Shared.IsOn,
    Say          = Shared.Say,
    CV           = Shared.CV,
    Bars         = Shared.BAR_CATEGORIES,
    GearSlots    = { Shared.WEAPON_SLOTS, Shared.ARMOR_SLOTS, Shared.JEWELRY_SLOTS },
}

ME:RegisterFeature(Builds)
