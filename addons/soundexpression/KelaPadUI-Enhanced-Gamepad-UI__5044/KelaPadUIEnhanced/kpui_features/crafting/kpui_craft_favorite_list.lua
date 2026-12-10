local KelaPadUI = KelaPadUI

-- The part of the alchemy and enchanting favorites that both stations share. On a
-- creation screen, L3 saves the slotted mix or removes it when it is saved already,
-- and QUINARY (the filter key, unused on these screens) opens the list of favorites.
-- The list shows the saved favorites only. Each row is named by its product when one
-- is known, with the ingredients under it. Select fills the station's slots from the
-- bags in one step, and the player then presses the craft button as usual. Nothing
-- changes when an ingredient is missing from the bags or cannot go into the station
-- yet. X adds or removes the highlighted mix as a favorite.
--
-- A station file (kpui_alchemy_favorites.lua, kpui_enchanting_favorites.lua) passes
-- its own slot handling in `options`: station, dialogName, retryEventName, emptyText,
-- isReady, isCreationShowing, strip, reagentSlotCount, reagentLimit, slottedCombo,
-- productLink, canItemBeAdded, fillSlots, shape, roleCount, classify and probe. The
-- Products list (kpui_craft_products.lua) reads its own fields from the same table:
-- productsDialogName, modeClass, modeList, rootStrip, rootScene, creationScene (scene
-- names), creationSceneName, and isStationOpen.
local Favorites = KelaPadUI.CraftFavorites
local CraftFavoriteList = {}
KelaPadUI.CraftFavoriteList = CraftFavoriteList

local setupDone = {}
local retryRegistered = {}
-- Per station: the options it was set up with and the open dialog (nil while hidden).
local stations = {}

-- The sentence for the first problem with a mix, or nil when it can be recalled.
local function ProblemText(result, index)
    if #result.missing > 0 then
        return zo_strformat(GetString(KELA_CRAFT_FAVORITE_MISSING), table.concat(Favorites.ItemNames(result.missing, index), ", "))
    end
    if #result.unusable > 0 then
        return zo_strformat(GetString(KELA_CRAFT_FAVORITE_NOT_USABLE), table.concat(Favorites.ItemNames(result.unusable, index), ", "))
    end
    return nil
end

-- Checks a mix against the bags without changing anything. Returns the check result to
-- pass to FillMix, or nil after an alert when an ingredient is missing or cannot go in.
-- The check does not depend on the station's mode: canItemBeAdded must not either.
function CraftFavoriteList.CheckMix(options, mix)
    local index = Favorites.IndexIngredientBags()
    local result = Favorites.CheckCombo(mix, index, options.canItemBeAdded, options.reagentSlotCount())
    local problem = ProblemText(result, index)
    if problem then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, problem)
        return nil
    end
    return result
end

-- Puts a checked mix into the station's slots. The station must be in creation mode.
function CraftFavoriteList.FillMix(options, mix, result)
    options.fillSlots(result.slots)
    -- A favorite saved before the game knew its result gets its name now.
    Favorites.SetComboProduct(options.station, mix, options.productLink())
end

-- Fills the station's slots from the bags. Returns false, with an alert, and changes
-- nothing when any ingredient cannot be placed.
local function Recall(options, mix)
    local result = CraftFavoriteList.CheckMix(options, mix)
    if not result then
        return false
    end
    CraftFavoriteList.FillMix(options, mix, result)
    return true
end

-- The row text (the product name, or the ingredient names when no product was
-- saved) and the sub-labels (the ingredients under a product name, then what stops
-- it being used now, if anything).
local function DescribeCombo(options, mix, index)
    local ingredients = table.concat(Favorites.ItemNames(Favorites.ComboItemIds(mix), index), " + ")
    local result = Favorites.CheckCombo(mix, index, options.canItemBeAdded, options.reagentSlotCount())
    local subLabels = {}
    local productName = Favorites.ComboProductName(mix)
    if productName then
        subLabels[#subLabels + 1] = ingredients
    end
    local problem = ProblemText(result, index)
    if problem then
        subLabels[#subLabels + 1] = problem
    end
    return productName or ingredients, #subLabels > 0 and subLabels or nil
end

local function PlainEntry(text)
    return
    {
        template = "ZO_GamepadMenuEntryTemplate",
        text = text,
        templateData = { setup = ZO_SharedGamepadEntry_OnSetup },
    }
end

-- A mix row. `combo` is the mix; `productLink` is the product's link for a row that
-- comes from the bag search, so X can save the name with the favorite. `callback` runs
-- when the row is selected.
function CraftFavoriteList.ComboEntry(text, subLabels, combo, productLink, callback)
    return
    {
        template = "ZO_GamepadMenuEntryTemplate",
        text = text,
        templateData =
        {
            setup = ZO_SharedGamepadEntry_OnSetup,
            subLabels = subLabels,
            showUnselectedSublabels = true,
            craftCombo = combo,
            craftProductLink = productLink,
            callback = callback,
        },
    }
end

local function RebuildList(station)
    local state = stations[station]
    local dialog = state and state.dialog
    if not dialog then
        return
    end
    CraftFavoriteList.BuildEntries(state.options, dialog)
    dialog:setupFunc()
    KelaPadUI.RefreshGamepadDialogKeybinds(state.options.dialogName)
end

-- Puts a section's rows into the list, the first one under the section's header.
local function AppendSection(entries, headerId, rows)
    rows[1].header = headerId
    for _, row in ipairs(rows) do
        table.insert(entries, row)
    end
end

-- The favorite rows, or the message for an empty list.
local function FavoriteRows(options)
    local station = options.station
    local mixes = Favorites.GetCombos(station)
    local index = Favorites.IndexIngredientBags()
    local rows = {}
    for _, mix in ipairs(mixes) do
        local text, subLabels = DescribeCombo(options, mix, index)
        -- The dialog stays open after a recall, so another mix can be tried or removed;
        -- the alert says the slots were filled.
        rows[#rows + 1] = CraftFavoriteList.ComboEntry(text, subLabels, mix, nil, function()
            if Recall(options, mix) then
                ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, GetString(KELA_CRAFT_FAVORITE_LOADED))
            end
        end)
    end
    if #rows == 0 then
        rows[1] = PlainEntry(GetString(options.emptyText))
    end
    return rows
end

-- The whole list, from the saved favorites. Called when the dialog opens and each time
-- it changes.
function CraftFavoriteList.BuildEntries(options, dialog)
    local entries = dialog.info.parametricList
    ZO_ClearNumericallyIndexedTable(entries)
    AppendSection(entries, KELA_CRAFT_LIST_FAVORITES_HEADER, FavoriteRows(options))
end

-- The highlighted row when it is a mix, or nil. The button's visibility can be read
-- while the dialog is hidden, so a missing dialog counts as no row.
local function GetSelectedRow(dialog)
    local data = dialog and dialog.entryList and dialog.entryList:GetTargetData()
    if data and data.craftCombo then
        return data
    end
    return nil
end

-- The favorite toggle for a dialog that lists mixes. The dialog's input layer does not
-- let the shared UI shortcuts (L3) through, so the toggle uses the dialog's own secondary
-- key. It adds the highlighted mix, or removes it when it is a favorite already, then
-- calls `onChanged` so the list can redraw its stars and rows.
function CraftFavoriteList.ToggleButton(options, onChanged)
    local station = options.station
    return
    {
        keybind = "DIALOG_SECONDARY",
        text = function(dialog)
            local row = GetSelectedRow(dialog)
            local isFavorite = row ~= nil and Favorites.FindCombo(station, row.craftCombo) ~= nil
            return GetString(isFavorite and KELA_CRAFT_FAVORITE_REMOVE or KELA_CRAFT_FAVORITE_ADD)
        end,
        visible = function(dialog)
            return GetSelectedRow(dialog) ~= nil
        end,
        callback = function(dialog)
            local row = GetSelectedRow(dialog)
            if not row then
                return
            end
            if Favorites.FindCombo(station, row.craftCombo) then
                Favorites.RemoveCombo(station, row.craftCombo)
                ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, GetString(KELA_CRAFT_FAVORITE_REMOVED))
            elseif Favorites.AddCombo(station, row.craftCombo, row.craftProductLink) then
                ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, GetString(KELA_CRAFT_FAVORITE_SAVED))
            end
            onChanged()
        end,
    }
end

local function RegisterDialog(options)
    local dialogName = options.dialogName
    local station = options.station
    local state = stations[station]
    local buttons = KelaPadUI.ParametricSelectBackButtons(dialogName)
    buttons[#buttons + 1] = CraftFavoriteList.ToggleButton(options, function()
        RebuildList(station)
    end)

    KelaPadUI.RegisterGamepadDialog(dialogName,
    {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        title = { text = KELA_CRAFT_FAVORITES_TITLE },
        setup = function(dialog)
            state.dialog = dialog
            CraftFavoriteList.BuildEntries(options, dialog)
            dialog:setupFunc()
        end,
        onHidingCallback = function()
            state.dialog = nil
        end,
        parametricList = {},
        parametricListOnSelectionChangedCallback = function(dialog)
            KelaPadUI.RefreshGamepadDialogKeybinds(dialogName)
        end,
        -- No button closes the dialog by itself: Select recalls and stays open, and
        -- Back releases it explicitly.
        blockDialogReleaseOnPress = true,
        buttons = buttons,
    })
end

-- Registers the dialog and the two keybinds for one station. It can be called again
-- safely. When the station's objects do not exist yet, it waits for the next station
-- interaction and tries again then.
function CraftFavoriteList.Setup(options)
    local station = options.station
    if setupDone[station] then
        return
    end
    if not options.isReady() then
        if not retryRegistered[station] then
            retryRegistered[station] = true
            EVENT_MANAGER:RegisterForEvent(options.retryEventName, EVENT_CRAFTING_STATION_INTERACT, function()
                zo_callLater(function()
                    CraftFavoriteList.Setup(options)
                end, 0)
            end)
        end
        return
    end
    setupDone[station] = true
    if retryRegistered[station] then
        EVENT_MANAGER:UnregisterForEvent(options.retryEventName, EVENT_CRAFTING_STATION_INTERACT)
        retryRegistered[station] = false
    end
    stations[station] = { options = options }
    RegisterDialog(options)

    local strip = options.strip()
    table.insert(strip,
    {
        keybind = "UI_SHORTCUT_LEFT_STICK",
        gamepadOrder = 1040,
        name = function()
            return GetString(Favorites.FindCombo(station, options.slottedCombo()) and KELA_CRAFT_FAVORITE_REMOVE or KELA_CRAFT_FAVORITE_ADD)
        end,
        visible = function()
            return options.isCreationShowing() and not ZO_CraftingUtils_IsPerformingCraftProcess()
                and options.slottedCombo() ~= nil and not Favorites.WritCycleOwnsLeftStick()
        end,
        callback = function()
            local mix = options.slottedCombo()
            if not mix then
                return
            end
            if Favorites.FindCombo(station, mix) then
                Favorites.RemoveCombo(station, mix)
                ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, GetString(KELA_CRAFT_FAVORITE_REMOVED))
            elseif Favorites.AddCombo(station, mix, options.productLink()) then
                ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, GetString(KELA_CRAFT_FAVORITE_SAVED))
            end
            KEYBIND_STRIP:UpdateKeybindButtonGroup(strip)
        end,
    })
    table.insert(strip,
    {
        keybind = KelaPadUI.Const.GamepadFilterKeybind,
        gamepadOrder = 1050,
        name = function()
            return GetString(KELA_CRAFT_FAVORITES_TITLE)
        end,
        visible = function()
            return options.isCreationShowing() and not ZO_CraftingUtils_IsPerformingCraftProcess()
        end,
        callback = function()
            ZO_Dialogs_ShowGamepadDialog(options.dialogName)
        end,
    })

    -- Generic dialogs restore their saved keybind state after their own hidden
    -- callbacks, so the creation strip is put back once that has happened.
    CALLBACK_MANAGER:RegisterCallback("OnGamepadDialogHidden", function(name)
        if name ~= options.dialogName then
            return
        end
        zo_callLater(function()
            if not ZO_GenericGamepadDialog_IsShowing() and options.isCreationShowing() then
                if KEYBIND_STRIP:HasKeybindButtonGroup(strip) then
                    KEYBIND_STRIP:UpdateKeybindButtonGroup(strip)
                else
                    KEYBIND_STRIP:AddKeybindButtonGroup(strip)
                end
            end
        end, 0)
    end)

    -- The Products list, opened from the station's root list, uses the same options.
    KelaPadUI.CraftProducts.Setup(options)
end
