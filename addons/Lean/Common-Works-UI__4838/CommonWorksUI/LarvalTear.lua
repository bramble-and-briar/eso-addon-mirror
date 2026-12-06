-- Common Works — LarvalTear build wheel and current-build display
--
-- A hold-to-open radial wheel of the character's LarvalTear builds, and a draggable
-- label naming the current one.
--
-- Read builds only on wheel open; refresh the label on pointer changes (HookLarvalTear)
-- and on skill, passive, gear, CP and attribute events (WatchBuild).
-- Create nothing without LarvalTear.

CommonWorksUI = CommonWorksUI or {}
local CW = CommonWorksUI

local UI = CW.UI
local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

-- ZO_RadialMenu has no entry cap; 1-10 limits only its unused keybind display.
-- Widen the stock 300px wheel to keep fourteen slice centers ~100px apart.
-- Cancel takes one slice, leaving thirteen builds per page.
local MAX_SLICES = 14
local WHEEL_SIZE = 450
local SHEET_SIZE = MAX_SLICES - 1

-- A layer is addressed by its resolved name, not by the string id.
local WHEEL_LAYER = GetString(SI_KEYBINDINGS_LAYER_CW_LT_WHEEL)

-- One texture for every slice: LarvalTear builds carry no art of their own.
local SLICE_ICON = "EsoUI/Art/Inventory/inventory_tabIcon_armor_up.dds"
-- The last slice is always Cancel, so MAX_SLICES - 1 builds fit.
local CANCEL_ICON_UP   = "EsoUI/Art/HUD/radialIcon_cancel_up.dds"
local CANCEL_ICON_OVER = "EsoUI/Art/HUD/radialIcon_cancel_over.dds"

-- Tooltip dropper art tints well; the worn-slot silhouette is too dim.
-- Scale to 1.4x text height to offset its mostly empty 32px box.
local POISON_ICON = "EsoUI/Art/Tooltips/icon_poison.dds"
local POISON_SCALE = 1.4
local POISON_GAP = 4
local WATCH_EVENT = "CommonWorks_LTWatch"

-- Shown while the setup has drifted from the saved build, so unsaved edits are not lost.
local DIRTY_COLOR = { 1.00, 0.45, 0.75, 1 }
local PEN_ICON = "EsoUI/Art/Buttons/edit_up.dds"

-- Inside the slice spacing, or neighbouring names overlap; longer ellipsises.
local ENTRY_LABEL_WIDTH = 120

-- LarvalTear's current-build pointer: what the wheel sets, and what the label reads through.
local POINTER_SETTERS = { "SetCurrentBuildCardState", "SyncSelectedBuildCardState" }

-- Check LarvalTear entry points once; incompatible versions count as absent.
-- The pointer setters are checked at their call sites instead, so a rename there costs
-- the label a refresh rather than the wheel and the poison alert too.
local function LT()
    local ltm = LarvalTearMod
    if type(ltm) ~= "table" then return nil end
    local store = ltm.Modules and ltm.Modules.BuildStore
    if type(store) ~= "table" then return nil end
    if type(store.GetSelectedPageId) ~= "function"
        or type(store.GetRuntimeBuildEntriesForPage) ~= "function"
        or type(store.GetBuildById) ~= "function"
        or type(ltm.RunBuildById) ~= "function"
        or type(ltm.GetCurrentBuildCardState) ~= "function" then return nil end
    return ltm, store
end

function CW.LarvalTearAvailable()
    return LT() ~= nil
end

local function DisplayEnabled()
    return CW.SavedVars.ltBuildDisplay
end

local function PoisonAlertEnabled()
    return CW.SavedVars.ltPoisonAlert
end

local function FontSize()
    return zo_clamp(CW.SavedVars.ltBuildFontSize, 14, 72)
end

-- UI.lua's equivalent helper is file-local there.
local function FontString(size)
    UI.RefreshFontChoices()
    local fonts = UI.FONTS
    local face = fonts[CW.SavedVars.ltBuildFontFace] or fonts[CW.defaults.ltBuildFontFace]
    return face .. "|" .. size .. "|soft-shadow-thick"
end

-- Its own range, well under the name's 14-72: these are captions, not a second headline.
local function SetsFontSize()
    return zo_clamp(CW.SavedVars.ltBuildSetsFontSize, 8, 14)
end

-- Every slot that can carry a set, both bars included: also every slot a build saves.
local SET_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_NECK, EQUIP_SLOT_CHEST, EQUIP_SLOT_SHOULDERS,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS,
    EQUIP_SLOT_FEET, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2, EQUIP_SLOT_HAND,
    EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}

-- Count both bars; GetItemLinkSetInfo counts only the active bar.
-- Two-handers count twice and leave the off hand empty; mythics (maxEquipped 1) need no count.
local function SetLines()
    local sets, order = {}, {}
    for _, slot in ipairs(SET_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        local hasSet, setName, _, _, maxEquipped, setId = GetItemLinkSetInfo(link, false)
        if hasSet then
            -- Merge perfected ids into the base set for one line per set;
            -- 0 means no perfected version, so retain the piece's own id and name.
            local baseId = GetItemSetUnperfectedSetId(setId)
            if baseId > 0 then
                setId, setName = baseId, GetItemSetName(baseId)
            end
            local e = sets[setId]
            if not e then
                e = { n = 0, max = maxEquipped, name = zo_strformat("<<C:1>>", setName) }
                sets[setId] = e
                order[#order + 1] = e
            end
            local _, _, _, equipType = GetItemLinkInfo(link)
            e.n = e.n + (equipType == EQUIP_TYPE_TWO_HAND and 2 or 1)
        end
    end
    -- Biggest bonus first, so the five-pieces head the list and a monster set tails it.
    table.sort(order, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
    end)

    local mythic, lines = nil, {}
    for _, e in ipairs(order) do
        if e.max == 1 then
            mythic = e.name
        else
            lines[#lines + 1] = zo_strformat(CW.L.LT_SET_LINE, e.n, e.name)
        end
    end
    if mythic then table.insert(lines, 1, mythic) end
    return table.concat(lines, "\n")
end

local display, label, setsLabel, poisonIcon, penIcon
local currentName, currentDirty
local placementRequested = false

-- Warn about missing poison only for builds named as PvP.
local function ApplyPoisonIcon()
    if HasItemInSlot(BAG_WORN, EQUIP_SLOT_POISON) or HasItemInSlot(BAG_WORN, EQUIP_SLOT_BACKUP_POISON) then
        poisonIcon:SetColor(unpack(CW.SavedVars.ltBuildColor))
        poisonIcon:SetHidden(false)
    elseif currentName and currentName:lower():find("pvp", 1, true) then
        poisonIcon:SetColor(0.90, 0.20, 0.20, 1)
        poisonIcon:SetHidden(false)
    else
        poisonIcon:SetHidden(true)
    end
end

-- Size the drag target to the name only; set lines hang below it.
-- Including them shifts the name around its saved anchor (center by default) on gear or scene changes,
-- since GetTextHeight returns 0 for hidden labels.
local function Resize()
    ApplyPoisonIcon()
    local shown = not poisonIcon:IsHidden()
    local size = zo_round(FontSize() * POISON_SCALE)
    local pen = FontSize()
    local iw = (shown and size + POISON_GAP or 0) + (currentDirty and pen + POISON_GAP or 0)
    local w = math.max(label:GetTextWidth() + iw, 40)
    local h = math.max(label:GetTextHeight(), FontSize() + 4, shown and size or 0)
    poisonIcon:SetDimensions(size, size)
    penIcon:SetDimensions(pen, pen)
    poisonIcon:ClearAnchors()
    poisonIcon:SetAnchor(LEFT, currentDirty and penIcon or label, RIGHT, POISON_GAP, 0)
    -- Centred together, so the label slides left by half the icon as it appears
    -- rather than the whole box jumping.
    label:SetAnchor(CENTER, display, CENTER, -iw / 2, 0)
    display:SetDimensions(w + 8, h + 4)
end

local function BuildDisplay()
    if display then return end

    display = WM:CreateTopLevelWindow("CW_LTBuild")
    display:SetClampedToScreen(false)
    display:SetDrawLayer(DL_OVERLAY)
    display:SetMouseEnabled(false)
    display:SetMovable(false)
    display:SetHidden(true)
    display:SetHandler("OnMoveStart", function(self) self:SetClampedToScreen(true) end)
    display:SetHandler("OnMoveStop", function(self)
        UI.SaveLarvalTearBuildPosition()
        self:SetClampedToScreen(false)
    end)

    label = WM:CreateControl("CW_LTBuildLabel", display, CT_LABEL)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetDrawLevel(3)

    setsLabel = WM:CreateControl("CW_LTBuildSets", display, CT_LABEL)
    setsLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    setsLabel:SetVerticalAlignment(TEXT_ALIGN_TOP)
    setsLabel:SetMaxLineCount(0)        -- one line per set
    setsLabel:SetAnchor(TOP, label, BOTTOM, 0, 0)
    setsLabel:SetDrawLevel(3)
    setsLabel:SetHidden(true)

    -- Icons anchor edge-midpoint to edge-midpoint, so they stay centred on the text
    -- however tall either gets. Resize anchors the poison icon after the pen.
    poisonIcon = WM:CreateControl("CW_LTBuildPoison", display, CT_TEXTURE)
    poisonIcon:SetTexture(POISON_ICON)
    poisonIcon:SetDrawLevel(3)
    poisonIcon:SetHidden(true)

    penIcon = WM:CreateControl("CW_LTBuildPen", display, CT_TEXTURE)
    penIcon:SetTexture(PEN_ICON)
    penIcon:SetColor(unpack(DIRTY_COLOR))
    penIcon:SetAnchor(LEFT, label, RIGHT, POISON_GAP, 0)
    penIcon:SetDrawLevel(3)
    penIcon:SetHidden(true)

    UI.ApplyLarvalTearBuildPosition()
end

function UI.ApplyLarvalTearBuildPosition()
    UI.ApplyWidgetPosition(display, "ltBuildPosition")
end

function UI.SaveLarvalTearBuildPosition()
    UI.SaveWidgetPosition(display, "ltBuildPosition")
end

function UI.ApplyLarvalTearBuildStyle()
    if not label then return end
    label:SetFont(FontString(FontSize()))
    label:SetColor(unpack(currentDirty and DIRTY_COLOR or CW.SavedVars.ltBuildColor))
    setsLabel:SetFont(FontString(SetsFontSize()))
    setsLabel:SetColor(unpack(CW.SavedVars.ltBuildSetsColor))
    Resize()
end

-- Draggable whenever visible. CW.inGameplay follows the action bar,
-- so the label hides with the HUD in stores, skills and map scenes.
function UI.ApplyLarvalTearBuildVisibility()
    if not display then return end
    local enabled = DisplayEnabled()
    local placing = enabled and placementRequested and UI.SettingsPanelOpen()
    local showing = enabled and currentName ~= nil and CW.inGameplay

    -- SetText, never string.format: a build can be named anything, "50%" included.
    label:SetText(currentName or (placing and CW.L.LT_NO_BUILD or ""))
    label:SetColor(unpack(currentDirty and DIRTY_COLOR or CW.SavedVars.ltBuildColor))
    penIcon:SetHidden(not currentDirty)

    -- Read off the worn bag, not the build: what is actually on beats what was applied.
    local sets = currentName and CW.SavedVars.ltBuildSets and SetLines() or ""
    setsLabel:SetText(sets)
    setsLabel:SetHidden(sets == "")
    Resize()

    local shown = showing or placing
    display:SetHidden(not shown)
    display:SetMouseEnabled(shown)
    display:SetMovable(shown)
end

function UI.SetLarvalTearBuildPlacementMode(on)
    placementRequested = on == true
    if display then UI.ApplyLarvalTearBuildVisibility() end
end
-- No tab: already movable whenever it is up, so placement mode has nothing to add.
CW.RegisterHudWidget(UI.SetLarvalTearBuildPlacementMode, UI.ApplyLarvalTearBuildVisibility)

-- A build carries no poison, so applying one leaves whichever bar you last poisoned.
local function PoisonText()
    local front = HasItemInSlot(BAG_WORN, EQUIP_SLOT_POISON)
    local back  = HasItemInSlot(BAG_WORN, EQUIP_SLOT_BACKUP_POISON)
    if front and back then return CW.L.LT_POISON_BOTH end
    if front then return CW.L.LT_POISON_FRONT end
    if back then return CW.L.LT_POISON_BACK end
    return CW.L.LT_POISON_NONE
end

-- A walk of every skill line, so the result is cached per build until a skill event,
-- apply or save clears passivesFor.
local passivesDirty, passivesFor = false, nil

-- All build-application paths hit these hooks, but loading does not; this means "just applied".
local function OnBuildApplied(ltm)
    local state = ltm:GetCurrentBuildCardState()
    CW.SavedVars.ltBuildByChar[GetCurrentCharacterId()] = state and state.buildId
    passivesFor = nil
    if PoisonAlertEnabled() then UI.ShowPoisonAlert(PoisonText()) end
    CW.RefreshLarvalTearBuild()
end

-- A rank missing on either side counts as 0: leveling a line adds unbought passives.
local function PassivesDiffer(store, build)
    if type(store.CaptureCurrentPassiveSnapshotForBuild) ~= "function" then return false end
    local cur = store:CaptureCurrentPassiveSnapshotForBuild(build, build.id, "all", build.passiveSnapshot)
    local a = cur and cur.lines or {}
    local b = build.passiveSnapshot and build.passiveSnapshot.lines or {}
    for _, pair in ipairs({ { a, b }, { b, a } }) do
        local x, y = pair[1], pair[2]
        for lineId, ranks in pairs(x) do
            local other = y[lineId] or {}
            for i, r in pairs(ranks) do
                if r ~= (other[i] or 0) then return true end
            end
        end
    end
    return false
end

-- Uses LarvalTear's own captures, so a fresh save compares equal.
-- Subclass and outfit are left out.
local function Differs(store, build)
    if type(store.CaptureCurrentSkillState) ~= "function"
        or type(store.CaptureCurrentChampionPointsForBuild) ~= "function" then return false end

    -- Both lists are sorted by bar, then slot.
    local saved = build.skills and build.skills.slots or {}
    local cur = store:CaptureCurrentSkillState().slots
    if #cur ~= #saved then return true end
    for i, c in ipairs(cur) do
        local s = saved[i]
        if c.hotbarCategory ~= s.hotbarCategory or c.slot ~= s.slot or c.abilityId ~= s.abilityId
            or (c.craftedAbilityId or 0) ~= (s.craftedAbilityId or 0) then return true end
        local cs, ss = c.scriptIds or {}, s.scriptIds or {}
        for k = 1, 3 do
            if (cs[k] or 0) ~= (ss[k] or 0) then return true end
        end
    end

    -- By unique id: links change as weapons lose charge.
    local gear = build.equipment or {}
    for _, slot in ipairs(SET_SLOTS) do
        local s = gear[slot]
        if (s and s.uniqueId or "0") ~= Id64ToString(GetItemUniqueId(BAG_WORN, slot)) then return true end
    end

    local savedCp = build.championPoints or {}
    for group, c in pairs(store:CaptureCurrentChampionPointsForBuild()) do
        local s = savedCp[group] or {}
        local slotted, allocated = s.slotted or {}, s.allocated or {}
        for k = 1, 4 do
            if (c.slotted[k] or 0) ~= (slotted[k] or 0) then return true end
        end
        for id, n in pairs(c.allocated) do
            if allocated[id] ~= n then return true end
        end
        for id, n in pairs(allocated) do
            if c.allocated[id] ~= n then return true end
        end
    end

    local a = build.attributes or {}
    return GetAttributeSpentPoints(ATTRIBUTE_HEALTH) ~= (a.health or 0)
        or GetAttributeSpentPoints(ATTRIBUTE_MAGICKA) ~= (a.magicka or 0)
        or GetAttributeSpentPoints(ATTRIBUTE_STAMINA) ~= (a.stamina or 0)
end

-- After a reload LarvalTear reports the card selected in its window, not the build
-- applied, so ours comes first; its pointer covers a first run or a deleted build.
function CW.RefreshLarvalTearBuild()
    if not (display and DisplayEnabled()) then return end
    local ltm, store = LT()
    local name, dirty
    if ltm then
        local id = CW.SavedVars.ltBuildByChar[GetCurrentCharacterId()]
        local build = id and store:GetBuildById(id)
        if not build then
            local state = ltm:GetCurrentBuildCardState()
            id = state and state.buildId
            build = id and store:GetBuildById(id)
        end
        name = build and build.displayName
        if build and passivesFor ~= id then
            passivesDirty, passivesFor = PassivesDiffer(store, build), id
        end
        dirty = build and (passivesDirty or Differs(store, build))
    end
    currentName, currentDirty = name, dirty
    UI.ApplyLarvalTearBuildVisibility()
end

local controller, wheelFrame, sheetLabel
local sheet, sheetCount = 1, 1

local function Apply(buildId, pageId)
    local ltm = LT()
    if not ltm then return end
    -- RunBuildById does not update the current-build pointer;
    -- apply then sync, matching LarvalTear's keybind path.
    ltm:RunBuildById(buildId, function() CW.RefreshLarvalTearBuild() end,
        { pageId = pageId, source = "commonworks_wheel" })
    for _, name in ipairs(POINTER_SETTERS) do
        if type(ltm[name]) == "function" then ltm[name](ltm, buildId, pageId) end
    end
    CW.RefreshLarvalTearBuild()
end

local function Wheel()
    if controller then return controller end

    -- Full-screen: the menu anchors inside it and the sweep is measured from its centre.
    wheelFrame = WM:CreateTopLevelWindow("CW_LTWheel")
    wheelFrame:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    wheelFrame:SetDimensions(GuiRoot:GetWidth(), GuiRoot:GetHeight())
    -- Found by the controller as <parent name> .. "Menu".
    local menu = WM:CreateControlFromVirtual("CW_LTWheelMenu", wheelFrame, "ZO_RadialMenuTemplate")
    -- Entry positions, and so the gap between names, derive from these. The centre
    -- dead zone is 35% of the radius.
    menu:SetDimensions(WHEEL_SIZE, WHEEL_SIZE)
    menu:SetHidden(true)

    -- Stay below the template's centered Action label, within the dead zone.
    sheetLabel = WM:CreateControl("CW_LTWheelSheet", menu, CT_LABEL)
    sheetLabel:SetFont("ZoFontGameShadow")
    sheetLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    sheetLabel:SetAnchor(CENTER, menu, CENTER, 0, 100)
    sheetLabel:SetHidden(true)

    local cls = ZO_InteractiveRadialMenuController:Subclass()

    -- The stock third argument is an item-count badge; the template has no name label.
    -- Avoid the field `label`: ZO_RadialMenu re-anchors it on pooled controls' second layout.
    function cls:SetupEntryControl(entryControl, data)
        ZO_SetupSelectableItemRadialMenuEntryTemplate(entryControl, false)
        local lbl = entryControl.cwLabel
        if not lbl then
            lbl = WM:CreateControl(nil, entryControl, CT_LABEL)
            lbl:SetFont("ZoFontGameShadow")
            lbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            lbl:SetVerticalAlignment(TEXT_ALIGN_TOP)
            lbl:SetDimensions(ENTRY_LABEL_WIDTH, 24)
            lbl:SetMaxLineCount(1)
            lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)   -- truncate, never wrap
            lbl:SetInheritScale(false)
            lbl:SetAnchor(TOP, entryControl, BOTTOM, 0, 2)
            entryControl.cwLabel = lbl
        end
        lbl:SetText(data.displayName or "")
    end

    -- Read builds on every open to pick up changes without cache invalidation.
    function cls:PopulateMenu()
        local _, store = LT()
        if not store then return end
        local pageId = store:GetSelectedPageId()
        local entries = pageId and store:GetRuntimeBuildEntriesForPage(pageId)
        if not entries then return end

        sheetCount = zo_max(zo_ceil(#entries / SHEET_SIZE), 1)
        sheetLabel:SetText(string.format(CW.L.LT_WHEEL_SHEET, sheet, sheetCount))
        sheetLabel:SetHidden(sheetCount < 2)

        local first = (sheet - 1) * SHEET_SIZE + 1
        for i = first, zo_min(first + SHEET_SIZE - 1, #entries) do
            local e = entries[i]
            local buildId = e.buildId
            self.menu:AddEntry(e.displayName or buildId, SLICE_ICON, SLICE_ICON,
                function() Apply(buildId, e.pageId or pageId) end, e)
        end
        -- A nil callback closes ZO_RadialMenu without applying a build.
        local cancel = GetString(SI_RADIAL_MENU_CANCEL_BUTTON)
        self.menu:AddEntry(cancel, CANCEL_ICON_UP, CANCEL_ICON_OVER, nil,
            { displayName = cancel })
    end

    -- RadialMenu is the stock layer, blocking attack and block; ours carries the paging
    -- binds. ZO_RadialMenu pushes and removes both.
    controller = cls:New(wheelFrame, "ZO_SelectableItemRadialMenuEntryTemplate",
        "DefaultRadialMenuAnimation", "SelectableItemRadialMenuEntryAnimation",
        { "RadialMenu", WHEEL_LAYER })
    return controller
end

-- Release on Cancel, or inside the dead zone, to apply nothing.
function CW.LarvalTearWheelDown()
    if not CW.SavedVars.ltWheel then return end
    if not CW.LarvalTearAvailable() then return end
    sheet = 1
    Wheel():ShowMenu()
end

function CW.LarvalTearWheelUp()
    if controller then controller:StopInteraction() end
end

-- Return false to preserve camera zoom with nothing to page, including while the
-- closing animation still holds the layer. ResetData/Refresh repopulates the open menu;
-- ShowMenu would push the layers twice.
function CW.LarvalTearWheelPage(delta)
    if not (controller and controller:IsInteracting() and sheetCount > 1) then return false end
    sheet = (sheet - 1 + delta) % sheetCount + 1
    controller.menu:ResetData()
    controller:PopulateMenu()
    controller.menu:Refresh()   -- recentres the sweep, so paging never picks for you
    return true
end

-- LarvalTear has no callbacks; hook both pointer setters to cover window, keybinds and wheel.
local hooked = false

local function HookLarvalTear()
    if hooked then return end
    local ltm = LT()
    if not ltm then return end
    hooked = true
    for _, name in ipairs(POINTER_SETTERS) do
        if type(ltm[name]) == "function" then ZO_PostHook(ltm, name, OnBuildApplied) end
    end
    -- Every save and overwrite ends here, which clears the unsaved marker.
    local _, store = LT()
    if type(store.RefreshRuntimeCache) == "function" then
        ZO_PostHook(store, "RefreshRuntimeCache", function()
            passivesFor = nil
            CW.RefreshLarvalTearBuild()
        end)
    end
end

-- A build apply fires dozens of slot events; compare once they settle.
local function QueueRefresh()
    EM:RegisterForUpdate(WATCH_EVENT, 300, function()
        EM:UnregisterForUpdate(WATCH_EVENT)
        CW.RefreshLarvalTearBuild()
    end)
end

-- Poisons get used up and re-equipped between swaps, and are not part of a build.
local function OnWornSlot(_, _, slot)
    if slot == EQUIP_SLOT_POISON or slot == EQUIP_SLOT_BACKUP_POISON then Resize() else QueueRefresh() end
end

local function QueuePassiveRefresh()
    passivesFor = nil
    QueueRefresh()
end

-- Hotbar updates cover the champion bar too. Buying or refunding a passive moves skill points.
local WATCHED = { EVENT_HOTBAR_SLOT_UPDATED, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED,
    EVENT_CHAMPION_PURCHASE_RESULT, EVENT_ATTRIBUTE_UPGRADE_UPDATED }
local PASSIVE_EVENTS = { EVENT_SKILL_POINTS_CHANGED, EVENT_SKILL_RESPEC_RESULT, EVENT_SKILLS_FULL_UPDATE }

local function WatchBuild(on)
    if not on then
        EM:UnregisterForEvent(WATCH_EVENT, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        for _, e in ipairs(WATCHED) do EM:UnregisterForEvent(WATCH_EVENT, e) end
        for _, e in ipairs(PASSIVE_EVENTS) do EM:UnregisterForEvent(WATCH_EVENT, e) end
        return
    end
    EM:RegisterForEvent(WATCH_EVENT, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnWornSlot)
    EM:AddFilterForEvent(WATCH_EVENT, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    for _, e in ipairs(WATCHED) do EM:RegisterForEvent(WATCH_EVENT, e, QueueRefresh) end
    for _, e in ipairs(PASSIVE_EVENTS) do EM:RegisterForEvent(WATCH_EVENT, e, QueuePassiveRefresh) end
end

-- Called at load and again in-world, by which point the build store is populated.
function CW.UpdateLarvalTear()
    if not CW.LarvalTearAvailable() then return end

    -- Both features listen through the same hooks, so either alone earns them.
    if DisplayEnabled() or PoisonAlertEnabled() then HookLarvalTear() end
    WatchBuild(DisplayEnabled())

    if not DisplayEnabled() then
        if display then
            currentName = nil
            UI.ApplyLarvalTearBuildVisibility()
        end
        return
    end

    BuildDisplay()
    UI.ApplyLarvalTearBuildStyle()
    CW.RefreshLarvalTearBuild()
end
