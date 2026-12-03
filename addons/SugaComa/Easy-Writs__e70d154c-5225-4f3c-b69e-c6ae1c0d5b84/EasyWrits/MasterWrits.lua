local Master = {}
EasyWritsMaster = Master

Master.stations = {
    { CRAFTING_TYPE_BLACKSMITHING, "Blacksmithing", 119680 },
    { CRAFTING_TYPE_CLOTHIER, "Clothing", 121532 },
    { CRAFTING_TYPE_WOODWORKING, "Woodworking", 119682 },
    { CRAFTING_TYPE_JEWELRYCRAFTING, "Jewellery", 153737 },
    { CRAFTING_TYPE_ALCHEMY, "Alchemy", 119702, 119705 },
    { CRAFTING_TYPE_ENCHANTING, "Enchanting", 119564 },
    { CRAFTING_TYPE_PROVISIONING, "Provisioning", 119693 },
}
local DIALOG = "EASY_WRITS_MASTER_STATION"
local EMPTY_DIALOG = "EASY_WRITS_MASTER_EMPTY"

local function Say(message)
    d("[Easy Writs] " .. message)
end

local function StackId(slot)
    local id = GetItemUniqueId(BAG_BACKPACK, slot)
    return id and Id64ToString(id)
end

local function MasterQuantity(link, craft)
    local text = string.lower(GenerateMasterWritBaseText(link) or "")
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local explicit = tonumber(text:match("^%s*craft%s+(%d+)%s") or text:match("^%s*create%s+(%d+)%s"))
    if explicit and explicit > 0 then return explicit end
    if craft == CRAFTING_TYPE_PROVISIONING then return 8 end
    if craft == CRAFTING_TYPE_ALCHEMY then return 16 end
    return 1
end

local function Provision(link, required)
    local fields = { ZO_LinkHandler_ParseLink(link) }
    local id = tonumber(fields[10])
    if not id or id <= 0 then return end
    local craft, list, recipe = GetRecipeInfoFromItemId(id)
    if craft ~= CRAFTING_TYPE_PROVISIONING or not list or not recipe then return end
    local known, _, ingredients = GetRecipeInfo(list, recipe)
    local result = GetRecipeResultItemLink(list, recipe, LINK_STYLE_DEFAULT)
    if not result or GetItemLinkItemId(result) ~= id then return end
    local quantity = GetRecipeResultQuantity(list, recipe, 1)
    if not quantity or quantity < 1 then return end
    local times = math.ceil(required / quantity)
    local plan = { id = id, list = list, recipe = recipe, times = times, yield = quantity * times,
        result = result, known = known, materials = {} }
    for index = 1, ingredients do
        local link = GetRecipeIngredientItemLink(list, recipe, index, LINK_STYLE_DEFAULT)
        local id = link and GetItemLinkItemId(link)
        if not id or id <= 0 then return end
        local name, _, count = GetRecipeIngredientItemInfo(list, recipe, index)
        if not count or count <= 0 then return end
        plan.materials[#plan.materials + 1] = { id = id, name = name, need = count * times,
            have = GetCurrentRecipeIngredientCount(list, recipe, index) }
    end
    plan.canCraft = function() return GetMaxIterationsPossibleForRecipe(list, recipe) >= times end
    plan.craft = function() CraftProvisionerItem(list, recipe, times) end
    return plan
end

local function Plan(link, craft, tick)
    local required = MasterQuantity(link, craft)
    local plan, reason
    if craft == CRAFTING_TYPE_PROVISIONING then
        plan, reason = Provision(link, required)
    elseif craft == CRAFTING_TYPE_ENCHANTING then
        plan, reason = EasyWritsEnchantPlan(link, required)
    elseif craft == CRAFTING_TYPE_ALCHEMY then
        plan, reason = EasyWritsAlchemyPlan(link, tick, required)
    elseif required == 1 then
        plan, reason = EasyWritsGearPlan(link, craft)
    else
        return nil, "This gear writ requests multiple items. Quantity could not be verified."
    end
    if plan then plan.required = required end
    return plan, reason
end

local writCraftById = { [119681] = CRAFTING_TYPE_CLOTHIER }
local writCraftByName = {
    { CRAFTING_TYPE_BLACKSMITHING, "blacksmith" },
    { CRAFTING_TYPE_CLOTHIER, "clothier", "clothing" },
    { CRAFTING_TYPE_WOODWORKING, "woodwork" },
    { CRAFTING_TYPE_JEWELRYCRAFTING, "jewelry", "jewellery" },
    { CRAFTING_TYPE_ALCHEMY, "alchemy" },
    { CRAFTING_TYPE_ENCHANTING, "enchanting", "enchanter" },
    { CRAFTING_TYPE_PROVISIONING, "provisioning", "provisioner" },
}
for _, station in ipairs(Master.stations) do
    for index = 3, #station do writCraftById[station[index]] = station[1] end
end

local function WritDiscipline(link)
    local id = GetItemLinkItemId(link)
    if writCraftById[id] then return writCraftById[id] end
    local craft = GetItemLinkCraftingSkillType(link)
    if EasyWritsSupportsCraft(craft) then return craft end
    local name = string.lower(GetItemLinkName(link) or "")
    for _, entry in ipairs(writCraftByName) do
        for index = 2, #entry do
            if name:find(entry[index], 1, true) then return entry[1] end
        end
    end
end

local function Rows(station, tick, previous)
    local rows = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if tick then tick() end
        local link = GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_DEFAULT)
        local kind, specialized
        if link and link ~= "" then kind, specialized = GetItemLinkItemType(link) end
        if kind == ITEMTYPE_MASTER_WRIT or specialized == SPECIALIZED_ITEMTYPE_MASTER_WRIT then
            if WritDiscipline(link) == station[1] then
                local stack = StackId(slot)
                local count = GetSlotStackSize(BAG_BACKPACK, slot)
                local plan, reason
                if previous and station[1] == CRAFTING_TYPE_ALCHEMY then
                    local old = previous[slot]
                    if old and old.stack == stack and old.link == link then plan, reason = old.plan, old.reason end
                else
                    plan, reason = Plan(link, station[1], tick)
                end
                local prepared = stack and Master.prepared[stack]
                local first = #rows
                for unit = 1, count do
                    rows[first + unit] = { link = link, slot = slot, stack = stack, plan = plan, reason = reason,
                        unit = unit, done = prepared and prepared.link == link and unit <= prepared.count }
                end
            end
        end
    end
    return rows
end

local function UpdateAvailability(rows)
    local reserved = {}
    for _, row in ipairs(rows) do
        if row.selected then
            for _, material in ipairs(row.plan.materials) do
                reserved[material.id] = (reserved[material.id] or 0) + material.need
            end
        end
    end
    for _, row in ipairs(rows) do
        local plan = row.plan
        row.ready = plan and plan.known and not row.done and row.stack and row.stack ~= "0"
            and #plan.materials > 0 and plan.canCraft()
        row.details = {}
        if plan then
            for _, material in ipairs(plan.materials) do
                local other = (reserved[material.id] or 0) - (row.selected and material.need or 0)
                local available = math.max(0, material.have - other)
                if available < material.need then row.ready = false end
                row.details[#row.details + 1] = string.format("|c%s%s — %d/%d|r",
                    available >= material.need and "65CC65" or "FF6666", material.name, available, material.need)
            end
        end
    end
end

local function BackpackTotal(id)
    local count = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemId(BAG_BACKPACK, slot) == id then count = count + GetSlotStackSize(BAG_BACKPACK, slot) end
    end
    return count
end

local function RunNext()
    local batch = Master.batch
    if not batch then return end
    local row = batch.rows[batch.index]
    if not row then Master.batch = nil Say("Selected items crafted. Your writs are still sealed.") return end
    if GetCraftingInteractionType() ~= batch.craft or StackId(row.slot) ~= row.stack
        or GetItemLink(BAG_BACKPACK, row.slot, LINK_STYLE_DEFAULT) ~= row.link
        or GetSlotStackSize(BAG_BACKPACK, row.slot) < row.unit then
        Master.batch = nil Say("Crafting stopped because the station or sealed writ stack changed.") return
    end
    local plan = row.plan
    if batch.craft ~= CRAFTING_TYPE_ALCHEMY then plan = Plan(row.link, batch.craft) end
    if not plan or not plan.known or not plan.canCraft() then
        Master.batch = nil Say("Crafting stopped because the recipe requirements changed.") return
    end
    for _, material in ipairs(plan.materials) do
        if material.have < material.need then
            Master.batch = nil Say("Crafting stopped: missing " .. material.name .. ".") return
        end
    end
    batch.plan, batch.before = plan, BackpackTotal(plan.id)
    batch.newGear, batch.previousQuality = nil, nil
    batch.existing = nil
    if plan.boosters then
        batch.existing = {}
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local id = StackId(slot)
            if id then batch.existing[id] = true end
        end
    end
    batch.waiting = true
    plan.craft()
    zo_callLater(function()
        if Master.batch == batch and batch.waiting and batch.rows[batch.index] == row then
            Master.batch = nil
            Say("Craft result timed out. Check your backpack before trying again.")
        end
    end, 8000)
end

function Master:Completed(craft)
    local batch = self.batch
    if not batch or not batch.waiting or craft ~= batch.craft then return end
    batch.waiting = false
    local row, plan = batch.rows[batch.index], batch.plan
    zo_callLater(function()
        if self.batch ~= batch then return end
        if plan.boosters then
            local candidate, candidateId, quality
            for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
                local id = StackId(slot)
                local link = GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_DEFAULT)
                if id and id ~= "0" and not batch.existing[id] and (not batch.newGear or batch.newGear == id)
                    and plan.matches(link) then
                    if candidate then
                        self.batch = nil Say("More than one new gear item matched. Check your backpack.") return
                    end
                    candidate, candidateId, quality = slot, id, GetItemLinkFunctionalQuality(link)
                end
            end
            if not candidate or (batch.previousQuality and quality <= batch.previousQuality) then
                self.batch = nil Say("The new gear or improvement could not be verified.") return
            end
            if quality < plan.quality then
                local boosters = plan.boosters[quality + 1]
                if not boosters or IsItemPlayerLocked(BAG_BACKPACK, candidate)
                    or not CanItemBeSmithingImproved(BAG_BACKPACK, candidate, craft)
                    or GetSmithingImprovementChance(BAG_BACKPACK, candidate, boosters, craft) < 100 then
                    self.batch = nil Say("The required improvement is no longer guaranteed.") return
                end
                batch.newGear, batch.previousQuality = candidateId, quality
                batch.waiting = true
                ImproveSmithingItem(BAG_BACKPACK, candidate, boosters)
                zo_callLater(function()
                    if self.batch == batch and batch.waiting and batch.previousQuality == quality then
                        self.batch = nil Say("Upgrade timed out. Check your backpack.")
                    end
                end, 8000)
                return
            end
        elseif BackpackTotal(plan.id) - batch.before < plan.yield then
            self.batch = nil Say("Craft output could not be verified. Check your backpack.") return
        end
        local record = self.prepared[row.stack]
        local previous = record and record.link == row.link and record.count or 0
        self.prepared[row.stack] = { link = row.link, count = previous + 1 }
        batch.index = batch.index + 1
        RunNext()
    end, 650)
end

local function ShowDetails(row)
    if not row then
        GAMEPAD_TOOLTIPS:ClearLines(GAMEPAD_LEFT_DIALOG_TOOLTIP)
        return
    end
    GAMEPAD_TOOLTIPS:LayoutBagItem(GAMEPAD_LEFT_DIALOG_TOOLTIP, BAG_BACKPACK, row.slot)
    local tooltip = GAMEPAD_TOOLTIPS:GetTooltip(GAMEPAD_LEFT_DIALOG_TOOLTIP)
    local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
    local note
    if row.done then
        note = "Prepared"
    elseif row.ready then
        note = "|c65CC65Craftable|r"
    elseif row.plan and not row.plan.known then
        note = "|cFF6666" .. (row.plan.reason or "Missing knowledge: recipe not learned.") .. "|r"
    elseif row.plan then
        note = "|cFF6666Missing materials or crafting requirements.|r"
    else
        note = "|cFF6666" .. (row.reason or "Craftability check unavailable for this writ.") .. "|r"
    end
    section:AddLine(note, tooltip:GetStyle("bodyDescription"))
    if row.plan then
        section:AddLine(string.format("Required: %d  |  Planned output: %d", row.plan.required, row.plan.yield),
            tooltip:GetStyle("bodyDescription"))
    end
    for _, detail in ipairs(row.details) do
        section:AddLine(detail, tooltip:GetStyle("bodyDescription"))
    end
    tooltip:AddSection(section)
end

local function Open(station)
    if Master.batch or Master.dailyBusy() or not Master.enabled["master" .. station[1]]
        or GetCraftingInteractionType() ~= station[1] then return end
    if Master.scan or Master.page then return end
    local checks = 0
    local scan = coroutine.create(function()
        return Rows(station, function()
            checks = checks + 1
            if checks == 48 then checks = 0 coroutine.yield() end
        end)
    end)
    Master.scan = scan
    local function Resume()
        if Master.scan ~= scan then return end
        if Master.station ~= station or GetCraftingInteractionType() ~= station[1] then Master.scan = nil return end
        local ok, rows = coroutine.resume(scan)
        if not ok then Master.scan = nil Say("Writ scan failed: " .. tostring(rows)) return end
        if coroutine.status(scan) ~= "dead" then zo_callLater(Resume, 20) return end
        Master.scan = nil
        if #rows == 0 then
            Master.page = EMPTY_DIALOG
            ZO_Dialogs_ShowGamepadDialog(EMPTY_DIALOG)
            return
        end
        UpdateAvailability(rows)
        Master.page = DIALOG
        ZO_Dialogs_ShowGamepadDialog(DIALOG, { rows = rows, station = station })
    end
    Resume()
end

function Master:Install(enabled, prepared, dailyBusy)
    self.enabled, self.prepared, self.dailyBusy = enabled, prepared, dailyBusy
    ZO_Dialogs_RegisterCustomDialog(EMPTY_DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Master Writs" },
        mainText = { text = "No writs available" },
        finishedCallback = function() if self.page == EMPTY_DIALOG then self.page = nil end end,
        buttons = {
            { keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_CLOSE },
        },
    })
    ZO_Dialogs_RegisterCustomDialog(DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        title = { text = "Master Writs" },
        blockDialogReleaseOnPress = true,
        setup = function(dialog)
            local entries = {}
            for _, row in ipairs(dialog.data.rows) do
                local data = ZO_GamepadEntryData:New(GetItemLinkName(row.link))
                data.row = row
                data.setup = function(control, entry, selected, reselectingDuringRebuild, enabled, active)
                    entry:SetText((entry.row.selected and "[x] " or "[ ] ") .. GetItemLinkName(entry.row.link))
                    ZO_SharedGamepadEntry_OnSetup(control, entry, selected, reselectingDuringRebuild, enabled, active)
                end
                entries[#entries + 1] = { template = "ZO_GamepadMenuEntryTemplate", templateData = data }
            end
            dialog.info.parametricList = entries
            dialog:setupFunc()
            ShowDetails((dialog.entryList:GetTargetData() or {}).row)
            ZO_GenericGamepadDialog_ShowTooltip(dialog)
        end,
        parametricListOnSelectionChangedCallback = function(_, _, selected)
            ShowDetails(selected and selected.row)
        end,
        finishedCallback = function(dialog)
            if self.page == DIALOG then self.page = nil end
            GAMEPAD_TOOLTIPS:ClearLines(GAMEPAD_LEFT_DIALOG_TOOLTIP)
            ZO_GenericGamepadDialog_HideTooltip(dialog)
        end,
        buttons = {
            { keybind = "DIALOG_PRIMARY", text = "Select writ",
                visible = function(dialog) return #dialog.data.rows > 0 end, callback = function(dialog)
                local row = (dialog.entryList:GetTargetData() or {}).row
                if not row or not (row.ready or row.selected) then return end
                row.selected = not row.selected
                UpdateAvailability(dialog.data.rows)
                ShowDetails(row)
                ZO_GenericParametricListGamepadDialogTemplate_RefreshVisibleEntries(dialog)
            end },
            { keybind = "DIALOG_TERTIARY", text = "Craft Items",
                visible = function(dialog) return #dialog.data.rows > 0 end, callback = function(dialog)
                if #dialog.data.rows == 0 or Master.batch or Master.dailyBusy()
                    or GetCraftingInteractionType() ~= dialog.data.station[1] then return end
                local selected = {}
                local previous = {}
                for _, row in ipairs(dialog.data.rows) do previous[row.slot] = row end
                local fresh = Rows(dialog.data.station, nil, previous)
                local requested = {}
                for _, row in ipairs(dialog.data.rows) do
                    if row.selected then requested[row.stack .. ":" .. row.unit] = row.link end
                end
                for _, row in ipairs(fresh) do
                    row.selected = row.stack and requested[row.stack .. ":" .. row.unit] == row.link
                    if row.selected then requested[row.stack .. ":" .. row.unit] = nil end
                end
                if next(requested) then Say("A selected writ changed. Reopen Master Writs.") return end
                UpdateAvailability(fresh)
                for _, row in ipairs(fresh) do
                    if row.selected then
                        if not row.ready then Say("The selected batch exceeds available materials.") return end
                        selected[#selected + 1] = row
                    end
                end
                if #selected == 0 then return end
                Master.batch = { rows = selected, index = 1, craft = dialog.data.station[1] }
                ZO_Dialogs_ReleaseDialogOnButtonPress(DIALOG)
                RunNext()
            end },
            { keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_CANCEL, callback = function()
                ZO_Dialogs_ReleaseDialogOnButtonPress(DIALOG)
            end },
        },
    })
    self.menuHooks = {}
end

local MENU_TEMPLATE = "ZO_GamepadItemEntryTemplate"

local function GetStationMenu(craft)
    if craft == CRAFTING_TYPE_ALCHEMY then return GAMEPAD_ALCHEMY, "SelectMode" end
    if craft == CRAFTING_TYPE_ENCHANTING then return GAMEPAD_ENCHANTING, "SelectMode" end
    if craft == CRAFTING_TYPE_PROVISIONING then return GAMEPAD_PROVISIONER, "SetMode" end
    return SMITHING_GAMEPAD, "SetMode"
end

function Master:Enter(craft)
    self:Leave()
    if not IsInGamepadPreferredMode() then return end
    for _, station in ipairs(self.stations) do
        if station[1] == craft and self.enabled["master" .. craft] then
            local controller, method = GetStationMenu(craft)
            if not controller or not controller.modeList then return end
            if not self.menuHooks[controller] then
                ZO_PreHook(controller, method, function(object, mode)
                    local list = object.modeList
                    local target = list and list:GetTargetData()
                    if self.controller == object and target and target.easyWritsMaster
                        and (method == "SelectMode" or mode == target.mode) then
                        local station = self.station
                        zo_callLater(function()
                            if self.station == station then Open(station) end
                        end, 20)
                        return true
                    end
                end)
                self.menuHooks[controller] = true
            end
            self.controller, self.station = controller, station
            self:RefreshMenu()
            if controller.RefreshModeList and not self.menuHooks[controller.modeList] then
                SecurePostHook(controller, "RefreshModeList", function(object)
                    if self.controller == object then self:RefreshMenu() end
                end)
                self.menuHooks[controller.modeList] = true
            end
            return
        end
    end
end

function Master:RefreshMenu()
    local list = self.controller and self.controller.modeList
    if not list or not self.station or not self.enabled["master" .. self.station[1]] then return end
    for index = 1, list:GetNumEntries() do
        local data = list:GetEntryData(index)
        if data and data.easyWritsMaster then
            self.menuEntry = data
            return
        end
    end
    local data = ZO_GamepadEntryData:New("Master Writs")
    data.easyWritsMaster = true
    -- The menu passes this value into SetMode before the hook can intercept it.
    data.mode = "EasyWritsMaster"
    self.menuEntry = data
    list:AddEntry(MENU_TEMPLATE, data)
    list:Commit()
end

function Master:Leave()
    self.scan = nil
    if self.controller then
        local list = self.controller.modeList
        local entry = self.menuEntry
        self.controller, self.station, self.menuEntry = nil, nil, nil
        if list and entry then
            list:RemoveEntry(MENU_TEMPLATE, entry)
            list:Commit()
        end
        local page = self.page
        self.page = nil
        if page then ZO_Dialogs_ReleaseDialog(page) end
    end
    self.batch = nil
end