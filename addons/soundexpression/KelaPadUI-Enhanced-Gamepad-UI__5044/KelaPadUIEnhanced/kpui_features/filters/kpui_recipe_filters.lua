local KelaPadUI = KelaPadUI

-- Additional gamepad recipe filters for provisioning and furnishing plans.
-- The game's own filter still decides craftability, skills and quest relevance.
local DIALOG_NAME = "KELA_RECIPE_FILTERS"
local RETRY_EVENT_NAME = "KelaPadUI_RecipeFilters"
local states =
{
    provisioning = { text = "", qualities = {}, levels = {} },
    furnishing = { text = "", qualities = {}, levels = {} },
}
local qualityOptions =
{
    { id = ITEM_DISPLAY_QUALITY_NORMAL, label = KELA_RECIPE_FILTER_NORMAL },
    { id = ITEM_DISPLAY_QUALITY_MAGIC, label = KELA_RECIPE_FILTER_FINE },
    { id = ITEM_DISPLAY_QUALITY_ARCANE, label = KELA_RECIPE_FILTER_SUPERIOR },
    { id = ITEM_DISPLAY_QUALITY_ARTIFACT, label = KELA_RECIPE_FILTER_EPIC },
    { id = ITEM_DISPLAY_QUALITY_LEGENDARY, label = KELA_RECIPE_FILTER_LEGENDARY },
}
local levelOptions =
{
    { id = "high", label = KELA_RECIPE_FILTER_CP150 },
    { id = "unique", label = KELA_RECIPE_FILTER_UNIQUE },
    { id = "other", label = KELA_RECIPE_FILTER_OTHER_LEVELS },
}
local initialized = false
local retryRegistered = false
local queues = {}
-- Favorites are stored per station; both provisioning and furnishing use this one.
local FAVORITE_STATION = "provisioning"

local function AnySelected(selections)
    return next(selections) ~= nil
end

-- Re-read the native provisioner saved vars so the game's own filter tables
-- match the add-on selections.  Refresh() handles DirtyRecipeList().
local function SyncBaseFilters(screen)
    if screen.SetupSavedVars then
        screen:SetupSavedVars()
    end
    ZO_SavePlayerConsoleProfile()
end

local function GetState(specialIngredientType)
    if specialIngredientType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING then
        return states.furnishing
    end
    return states.provisioning
end

local function HasFilters(state, screen)
    local savedVars = screen.savedVars
    return state.text ~= "" or state.favoritesOnly == true or AnySelected(state.qualities) or AnySelected(state.levels)
        or (savedVars and (savedVars.haveIngredientsChecked or savedVars.haveSkillsChecked or savedVars.questsOnlyChecked))
end

-- Delicacies are the game's "unique" dishes: event and DLC recipes with unique
-- effects.  Index 15 is the current provisioning list; the English list name is
-- a fallback in case the index moves between game versions.
local DELICACIES_RECIPE_LIST = 15
local function IsDelicacy(recipe)
    return recipe.recipeListIndex == DELICACIES_RECIPE_LIST or recipe.recipeListName == "Delicacies"
end

local function MatchesRecipe(recipe, state, furnishing, screen)
    if state.text ~= "" then
        local name = recipe.name
        if type(name) ~= "string" or not zo_plainstrfind(zo_strlower(name), zo_strlower(state.text)) then
            return false
        end
    end
    if state.favoritesOnly and not KelaPadUI.CraftFavorites.IsFavorite(FAVORITE_STATION, recipe.resultItemId) then
        return false
    end
    if AnySelected(state.qualities) and not state.qualities[recipe.displayQuality or recipe.quality] then
        return false
    end
    local savedVars = screen.savedVars
    if savedVars and savedVars.haveIngredientsChecked and (recipe.maxIterationsForIngredients or 0) <= 0 then return false end
    if savedVars and savedVars.haveSkillsChecked and (not recipe.passesTradeskillLevelReqs or not recipe.passesQualityLevelReq) then return false end
    if savedVars and savedVars.questsOnlyChecked and not (screen.questRecipes and screen.questRecipes[recipe.resultItemId]) then return false end
    if not furnishing and AnySelected(state.levels) then
        local levelGroup = IsDelicacy(recipe) and "unique"
        if not levelGroup then
            local link = GetRecipeResultItemLink(recipe.recipeListIndex, recipe.recipeIndex)
            if not link or link == "" then
                return false
            end
            local cp = GetItemLinkRequiredChampionPoints(link)
            if type(cp) ~= "number" then
                return false
            end
            levelGroup = cp >= 150 and cp <= 160 and "high" or "other"
        end
        if not state.levels[levelGroup] then
            return false
        end
    end
    return true
end

-- RefreshRecipeList iterates these same lists and calls the pure data predicate
-- once per recipe.  Queues preserve the order even if recipes share a result ID.
local function PrepareRecipeQueues(screen, manager, craftingType)
    queues = {}
    if not GAMEPAD_PROVISIONER_CREATION_SCENE:IsShowing()
        or craftingType ~= GetCraftingInteractionType() then
        return
    end
    for _, recipeList in pairs(manager.recipeLists or {}) do
        for _, recipe in ipairs(recipeList.recipes or {}) do
            if recipe.resultItemId and recipe.requiredCraftingStationType == craftingType
                and recipe.specialIngredientType == screen.filterType then
                local queue = queues[recipe.resultItemId]
                if not queue then
                    queue = { nextIndex = 1 }
                    queues[recipe.resultItemId] = queue
                end
                queue[#queue + 1] = recipe
            end
        end
    end
end

local function RegisterDialog(screen)
    local function Refresh()
        zo_callLater(function()
            if GAMEPAD_PROVISIONER_CREATION_SCENE:IsShowing() then
                screen:DirtyRecipeList()
                KEYBIND_STRIP:UpdateKeybindButtonGroup(screen.mainKeybindStripDescriptor)
            end
        end, 0)
    end

    -- A checkbox for one of our own filters: `selections[key]` is true or absent.
    local function AddOwn(rows, text, header, selections, key)
        table.insert(rows, KelaPadUI.FilterCheckboxRow(text, header and GetString(header) or nil,
            function() return selections[key] == true end,
            function(checked)
                selections[key] = checked or nil
                Refresh()
            end))
    end

    -- A checkbox for one of the game's own provisioner filters.
    local function AddBase(rows, label, header, key)
        table.insert(rows, KelaPadUI.FilterCheckboxRow(GetString(label), header and GetString(header) or nil,
            function()
                local savedVars = screen.savedVars
                return savedVars and savedVars[key] == true
            end,
            function(checked)
                local savedVars = screen.savedVars
                if savedVars then
                    savedVars[key] = checked
                    SyncBaseFilters(screen)
                end
                Refresh()
            end))
    end

    KelaPadUI.RegisterFilterDialog(DIALOG_NAME, KELA_RECIPE_FILTER_TITLE, function(rows, dialog)
        local state = dialog.data.state
        table.insert(rows, KelaPadUI.FilterSearchRow(KELA_RECIPE_FILTER_SEARCH_HINT,
            function() return state.text end,
            function(data, text) data.state.text = text; Refresh() end))
        if KelaPadUI.GetSettingBool(KelaPadUI.Setting.SYSTEM, KelaPadUI.Setting.PANEL_FEATURES_CRAFT_FAVORITES) then
            AddOwn(rows, GetString(KELA_RECIPE_FILTER_FAVORITES), nil, state, "favoritesOnly")
        end
        for index, option in ipairs(qualityOptions) do
            AddOwn(rows, GetItemQualityColor(option.id):Colorize(GetString(option.label)),
                index == 1 and KELA_RECIPE_FILTER_QUALITY_HEADER, state.qualities, option.id)
        end
        if not dialog.data.furnishing then
            for index, option in ipairs(levelOptions) do
                AddOwn(rows, GetString(option.label), index == 1 and KELA_RECIPE_FILTER_LEVEL_HEADER, state.levels, option.id)
            end
        end
        AddBase(rows, KELA_RECIPE_FILTER_INGREDIENTS, KELA_RECIPE_FILTER_BASE_HEADER, "haveIngredientsChecked")
        AddBase(rows, KELA_RECIPE_FILTER_SKILLS, nil, "haveSkillsChecked")
        AddBase(rows, KELA_RECIPE_FILTER_QUESTS, nil, "questsOnlyChecked")
        table.insert(rows, KelaPadUI.FilterClearRow(KELA_RECIPE_FILTER_CLEAR, function()
            state.text = ""
            ZO_ClearTable(state.qualities)
            ZO_ClearTable(state.levels)
            state.favoritesOnly = nil
            local savedVars = screen.savedVars
            if savedVars then
                savedVars.haveIngredientsChecked = false
                savedVars.haveSkillsChecked = false
                savedVars.questsOnlyChecked = false
                SyncBaseFilters(screen)
            end
            Refresh()
        end))
    end)
end

function KelaPadUI.SetupRecipeFilters()
    if initialized then
        return
    end
    local screen = GAMEPAD_PROVISIONER
    if not screen or not screen.DoesRecipePassFilter or not screen.mainKeybindStripDescriptor then
        if not retryRegistered then
            retryRegistered = true
            EVENT_MANAGER:RegisterForEvent(RETRY_EVENT_NAME, EVENT_CRAFTING_STATION_INTERACT, function()
                zo_callLater(KelaPadUI.SetupRecipeFilters, 0)
            end)
        end
        return
    end
    initialized = true
    if retryRegistered then
        EVENT_MANAGER:UnregisterForEvent(RETRY_EVENT_NAME, EVENT_CRAFTING_STATION_INTERACT)
        retryRegistered = false
    end
    RegisterDialog(screen)
    -- On the class rather than the PROVISIONER_MANAGER object, so other add-ons'
    -- class hooks on GetRecipeListData still run.
    SecurePostHook(ZO_ProvisionerManager, "GetRecipeListData", function(manager, craftingType)
        PrepareRecipeQueues(screen, manager, craftingType)
    end)
    -- This is a pure data predicate.  Returning true from the pre-hook rejects
    -- an entry; otherwise the game's own predicate still runs unchanged.  The method is
    -- defined on ZO_SharedProvisioner, which the keyboard provisioner shares, so it is
    -- hooked on the class (other add-ons' class hooks still run) and only acts for this screen.
    ZO_PreHook(ZO_SharedProvisioner, "DoesRecipePassFilter", function(provisioner, specialType, _, _, _, _, _, _, _, _, resultItemId)
        if provisioner ~= screen or not GAMEPAD_PROVISIONER_CREATION_SCENE:IsShowing() then
            return false
        end
        local queue = queues[resultItemId]
        local recipe = queue and queue[queue.nextIndex]
        if not recipe then
            return false
        end
        queue.nextIndex = queue.nextIndex + 1
        return not MatchesRecipe(recipe, GetState(specialType), specialType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING, screen)
    end)
    table.insert(screen.mainKeybindStripDescriptor,
    {
        keybind = KelaPadUI.Const.GamepadFilterKeybind,
        name = function()
            local label = GetString(KELA_RECIPE_FILTER_TITLE)
            return HasFilters(GetState(screen.filterType), screen) and (label .. " *") or label
        end,
        visible = function()
            return GAMEPAD_PROVISIONER_CREATION_SCENE:IsShowing() and not ZO_CraftingUtils_IsPerformingCraftProcess()
        end,
        callback = function()
            local furnishing = screen.filterType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING
            ZO_Dialogs_ShowGamepadDialog(DIALOG_NAME, { furnishing = furnishing, state = GetState(screen.filterType) })
        end,
    })
    -- The favorite toggle and star come with the crafting favorites setting.
    if KelaPadUI.GetSettingBool(KelaPadUI.Setting.SYSTEM, KelaPadUI.Setting.PANEL_FEATURES_CRAFT_FAVORITES) then
        -- Favorite toggle on the recipe list.  The recipe is the entry's data source.
        table.insert(screen.mainKeybindStripDescriptor,
        {
            keybind = "UI_SHORTCUT_LEFT_STICK",
            name = function()
                local recipe = screen:GetRecipeData()
                local source = recipe and recipe.dataSource
                local isFavorite = source ~= nil and KelaPadUI.CraftFavorites.IsFavorite(FAVORITE_STATION, source.resultItemId)
                return GetString(isFavorite and KELA_CRAFT_FAVORITE_REMOVE or KELA_CRAFT_FAVORITE_ADD)
            end,
            visible = function()
                return GAMEPAD_PROVISIONER_CREATION_SCENE:IsShowing() and not ZO_CraftingUtils_IsPerformingCraftProcess()
                    and screen:GetRecipeData() ~= nil and not KelaPadUI.CraftFavorites.WritCycleOwnsLeftStick()
            end,
            callback = function()
                local recipe = screen:GetRecipeData()
                local source = recipe and recipe.dataSource
                if source and source.resultItemId then
                    KelaPadUI.CraftFavorites.Toggle(FAVORITE_STATION, source.resultItemId)
                    screen:DirtyRecipeList()
                    KEYBIND_STRIP:UpdateKeybindButtonGroup(screen.mainKeybindStripDescriptor)
                end
            end,
        })
        -- Star before the name of each favorite row.  RefreshRecipeList adds rows through
        -- AddEntry, so the name is set before the row is first drawn.  The hook is on the
        -- list class (a global) and does nothing for any other list.
        local favoriteMarker = zo_iconFormat("EsoUI/Art/Collections/Favorite_StarOnly.dds", 24, 24) .. " "
        ZO_PreHook(ZO_GamepadVerticalItemParametricScrollList, "AddEntry", function(list, _, data)
            if list == screen.recipeList and data and type(data.text) == "string" and data.dataSource
                and KelaPadUI.CraftFavorites.IsFavorite(FAVORITE_STATION, data.dataSource.resultItemId) then
                data.text = favoriteMarker .. data.text
            end
            return false
        end)
    end
    -- Generic dialogs restore their saved keybind state after their own hidden
    -- callbacks.  Refresh only once that restoration has completed, for both
    -- Apply and Cancel, and only while the recipe list is active.
    CALLBACK_MANAGER:RegisterCallback("OnGamepadDialogHidden", function(name)
        if name ~= DIALOG_NAME then
            return
        end
        zo_callLater(function()
            if not ZO_GenericGamepadDialog_IsShowing() and GAMEPAD_PROVISIONER_CREATION_SCENE:IsShowing()
                and screen.recipeList and screen.recipeList:IsActive() then
                if KEYBIND_STRIP:HasKeybindButtonGroup(screen.mainKeybindStripDescriptor) then
                    KEYBIND_STRIP:UpdateKeybindButtonGroup(screen.mainKeybindStripDescriptor)
                else
                    KEYBIND_STRIP:AddKeybindButtonGroup(screen.mainKeybindStripDescriptor)
                end
            end
        end, 0)
    end)
end
