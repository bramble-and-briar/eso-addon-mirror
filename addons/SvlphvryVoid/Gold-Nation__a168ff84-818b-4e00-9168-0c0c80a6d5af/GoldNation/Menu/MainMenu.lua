GoldNation.Menu = GoldNation.Menu or {}

local LAM = LibAddonMenu2
local PANEL_NAME = "GoldNationMenu"
local inventoryItemChoices = {}
local consoleGuildWarningShown = false
local menuLoaded = false
local guildPermissionRows = {
    {
        key = "bank",
        label = "Bank access",
        reference = "GoldNationGuildBankPermission",
    },
    {
        key = "mail",
        label = "Guild mail",
        reference = "GoldNationGuildMailPermission",
    },
    {
        key = "store",
        label = "Guild store",
        reference = "GoldNationGuildStorePermission",
    },
    {
        key = "manageUsers",
        label = "Manage users",
        reference = "GoldNationGuildManageUsersPermission",
    },
}

local function getConsoleOptionSetting(settingName)
    if IsKeyboardUISupported() or not LAM.LHASConversion then
        return
    end

    local conversion = LAM.LHASConversion
    local controlTable = conversion.optionControls and conversion.optionControls[PANEL_NAME]
    local settingTable = conversion.settingTables and conversion.settingTables[PANEL_NAME]
    local convertedOption = controlTable and controlTable.nameMap and controlTable.nameMap[settingName]
    local setting = convertedOption and settingTable
        and settingTable.settings[convertedOption.conversionIndex]

    return convertedOption, setting
end

local function updateConsoleInventoryDropdown()
    local convertedOption, consoleSetting = getConsoleOptionSetting("Inventory Item")
    if not convertedOption or not consoleSetting then
        return false
    end

    local items = {}
    for _, itemName in ipairs(inventoryItemChoices) do
        items[#items + 1] = {name = itemName, data = itemName}
    end

    local function getSelectedItem()
        return savedVariables.RS_SellItem
    end

    convertedOption.items = items
    convertedOption.getFunction = getSelectedItem
    consoleSetting.items = items
    consoleSetting.getFunction = getSelectedItem
    consoleSetting:UpdateControl()
    return true
end

local function updateSellQuantityControl()
    local availableQuantity = GoldNation.RS_Trader.GetItemQuantity(savedVariables.RS_SellItem)
    local sliderMaximum = math.max(availableQuantity, 1)
    local quantity = math.floor(tonumber(savedVariables.RS_SellQty) or 1)
    quantity = math.max(1, math.min(quantity, sliderMaximum))
    savedVariables.RS_SellQty = quantity

    local slider = _G["GoldNationRSTraderSellQuantitySlider"]
    if slider then
        slider.data.max = sliderMaximum
        slider.slider:SetMinMax(1, sliderMaximum)
        slider.maxText:SetText(availableQuantity)
        slider:UpdateValue(false, quantity)

        if slider.UpdateDisabled then
            slider:UpdateDisabled()
        end
    end

    local convertedOption, consoleSetting = getConsoleOptionSetting("Sell Quantity")
    if convertedOption and consoleSetting then
        convertedOption.max = sliderMaximum
        consoleSetting.max = sliderMaximum
        consoleSetting:UpdateControl()
    end
end

local function updateConsoleGuildDropdown(guildNames)
    local convertedOption, consoleSetting = getConsoleOptionSetting("Guild")
    if not convertedOption or not consoleSetting then
        return false
    end

    local items = {}
    for _, guildName in ipairs(guildNames) do
        items[#items + 1] = {name = guildName, data = guildName}
    end

    local function getSelectedGuild()
        return GoldNation.Guild.GetSelectedGuildName()
    end

    convertedOption.items = items
    convertedOption.getFunction = getSelectedGuild
    consoleSetting.items = items
    consoleSetting.getFunction = getSelectedGuild
    consoleSetting:UpdateControl()
    return true
end

local function updateRaffleStatusText()
    local hasRafflePermissions = GoldNation.Raffle ~= nil
        and GoldNation.Raffle.HasRequiredPermissions()
    local color = hasRafflePermissions and "00FF00" or "FF0000"
    local raffleText = string.format("|c%sRaffle|r", color)
    local raffleControl = _G["GoldNationRaffleStatus"]
    if raffleControl then
        raffleControl.UpdateValue = function(descriptionControl)
            descriptionControl.desc:SetFont("ZoFontGameSmall")
            descriptionControl.desc:SetText(raffleText)
        end
        raffleControl:UpdateValue()
    end

    local convertedOption, consoleSetting = getConsoleOptionSetting("Raffle")
    if convertedOption and consoleSetting then
        local function getConsoleRaffleText()
            local consoleControl = consoleSetting.control
            if consoleControl and consoleControl.label then
                consoleControl.label:SetFont("ZoFontGameSmall")
            end
            return raffleText
        end

        convertedOption.label = raffleText
        convertedOption.labelText = getConsoleRaffleText
        consoleSetting.label = raffleText
        consoleSetting.labelText = getConsoleRaffleText
        consoleSetting:UpdateControl()
    end

    local raffleCollectionControl = _G["GoldNationCollectRaffleFunds"]
    if raffleCollectionControl and raffleCollectionControl.UpdateDisabled then
        raffleCollectionControl:UpdateDisabled()
    end

    local collectOption, collectSetting = getConsoleOptionSetting("Collect Raffle Funds")
    if collectOption and collectSetting then
        local disabled = not hasRafflePermissions
        local isDisabled = function()
            return disabled
        end
        collectOption.disabled = isDisabled
        collectSetting.disabled = isDisabled
        collectSetting:UpdateControl()
    end
end

local function updateGuildPermissionText()
    local permissions = GoldNation.Guild.GetSelectedGuildPermissions()
    for _, row in ipairs(guildPermissionRows) do
        local permissionRow = row
        local control = _G[row.reference]
        if control then
            control.UpdateValue = function(descriptionControl)
                local hasPermission = permissions[permissionRow.key]
                local color = hasPermission and "00FF00" or "FF0000"
                local value = hasPermission and "Yes" or "No"
                descriptionControl.desc:SetFont("ZoFontGameSmall")
                descriptionControl.desc:SetText(string.format("|c%s%s: %s|r", color, permissionRow.label, value))
            end
            control:UpdateValue()
        end

        local hasPermission = permissions[row.key]
        local color = hasPermission and "00FF00" or "FF0000"
        local value = hasPermission and "Yes" or "No"
        local text = string.format("|c%s%s: %s|r", color, row.label, value)
        local convertedOption, consoleSetting = getConsoleOptionSetting(row.label)
        if convertedOption and consoleSetting then
            local function getConsolePermissionText()
                local consoleControl = consoleSetting.control
                if consoleControl and consoleControl.label then
                    consoleControl.label:SetFont("ZoFontGameSmall")
                end
                return text
            end

            convertedOption.label = text
            convertedOption.labelText = getConsolePermissionText
            consoleSetting.label = text
            consoleSetting.labelText = getConsolePermissionText
            consoleSetting:UpdateControl()
        end
    end

    updateRaffleStatusText()
end

function GoldNation.Menu.RefreshRSTraderControls(itemNames)
    if itemNames then
        for index = #inventoryItemChoices, 1, -1 do
            inventoryItemChoices[index] = nil
        end
        for _, itemName in ipairs(itemNames) do
            inventoryItemChoices[#inventoryItemChoices + 1] = itemName
        end
    end

    local dropdown = _G["GoldNationRSTraderInventoryItemDropdown"]
    if dropdown then
        dropdown.data.choices = inventoryItemChoices
        dropdown:UpdateChoices(inventoryItemChoices)
        dropdown:UpdateValue()
        if dropdown.UpdateDisabled then
            dropdown:UpdateDisabled()
        end
    end

    local consoleDropdownUpdated = updateConsoleInventoryDropdown()
    if not IsKeyboardUISupported() and not consoleDropdownUpdated then
        GoldNation.DeliverMessage("Could not update the RS Trader inventory selector.", "error")
    end

    updateSellQuantityControl()
end

function GoldNation.Menu.RefreshGuildControls(guildNames)
    if not menuLoaded then
        return
    end

    local dropdown = _G["GoldNationGuildSelectorDropdown"]
    if dropdown then
        dropdown.data.choices = guildNames
        dropdown:UpdateChoices(guildNames)
        dropdown:UpdateValue()
        if dropdown.UpdateDisabled then
            dropdown:UpdateDisabled()
        end
    end

    local consoleDropdownUpdated = updateConsoleGuildDropdown(guildNames)
    if not IsKeyboardUISupported() and not consoleDropdownUpdated then
        if not consoleGuildWarningShown then
            GoldNation.DeliverMessage("Could not update the Guild selector in console settings.", "error")
            consoleGuildWarningShown = true
        end
    else
        consoleGuildWarningShown = false
    end

    updateGuildPermissionText()
end

function GoldNation.Menu.RefreshGuildPermissions()
    updateGuildPermissionText()
end

function GoldNation.Menu.RefreshRaffleStatus()
    updateRaffleStatusText()
end

local function loadAddonMenu()
    local panelName = PANEL_NAME
    
    local panelData = {
        type = "panel",
        name = GoldNation.name,
        author = GoldNation.author,
        registerForRefresh = true,
    }

    local optionsData = {
        [1] = {
            type = "submenu",
            name = "AutoLoot Menu",
            controls = {
                [1] = {
                    type = "checkbox",
                    name = "Enable AutoLoot",
                    tooltip = "Enable AutoLoot functionality. Automatically loot items from loot menus",
                    getFunc = function() return savedVariables.GN_AutoLoot end,
                    setFunc = function(value) savedVariables.GN_AutoLoot = value end,
                },
                [2] = {
                    type = "checkbox",
                    name = "Loot Gold",
                    tooltip = "Automatically loot gold from corpses.",
                    getFunc = function() return savedVariables.AL_Gold end,
                    setFunc = function(value) savedVariables.AL_Gold = value end,
                },
                [3] = {
                    type = "dropdown",
                    name = "Weapons Handling",
                    choices = {"Sell", "Keep", "Discard"},
                    getFunc = function() return savedVariables.AL_Weapons_Handle end,
                    setFunc = function(value) savedVariables.AL_Weapons_Handle = value end,
                },
                [4] = {
                    type = "dropdown",
                    name = "Armour Handling",
                    choices = {"Sell", "Keep", "Discard"},
                    getFunc = function() return savedVariables.AL_Armour_Handle end,
                    setFunc = function(value) savedVariables.AL_Armour_Handle = value end,
                },
                [5] = {
                    type = "dropdown",
                    name = "Jewellery Handling",
                    choices = {"Sell", "Keep", "Discard"},
                    getFunc = function() return savedVariables.AL_Jewellery_Handle end,
                    setFunc = function(value) savedVariables.AL_Jewellery_Handle = value end,
                },
                [6] = {
                    type = "dropdown",
                    name = "Consumables Handling",
                    choices = {"Sell", "Keep", "Discard"},
                    getFunc = function() return savedVariables.AL_Consumables_Handle end,
                    setFunc = function(value) savedVariables.AL_Consumables_Handle = value end,
                },
                [7] = {
                    type = "dropdown",
                    name = "Collectables Handling",
                    choices = {"Sell", "Keep", "Discard"},
                    getFunc = function() return savedVariables.AL_Collectables_Handle end,
                    setFunc = function(value) savedVariables.AL_Collectables_Handle = value end,
                },
                [8] = {
                    type = "checkbox",
                    name = "Bind Collectables to Account",
                    tooltip = "Bind collectables to your account.",
                    getFunc = function() return savedVariables.AL_Collectables_Bind end,
                    setFunc = function(value) savedVariables.AL_Collectables_Bind = value end,
                },
                [9] = {
                    type = "checkbox",
                    name = "Loot Stackables",
                    tooltip = "Automatically loot stackable items from corpses.",
                    getFunc = function() return savedVariables.AL_Stackables end,
                    setFunc = function(value) savedVariables.AL_Stackables = value end,
                },
                [10] = {
                    type = "checkbox",
                    name = "Open Containers",
                    tooltip = "Automatically open containers.",
                    getFunc = function() return savedVariables.AL_OpenContainers end,
                    setFunc = function(value) savedVariables.AL_OpenContainers = value end,
                },
            }
        },
        [2] = {
            type = "submenu",
            name = "Miscellaneous Menu",
            controls = {
                [1] = {
                    type = "checkbox",
                    name = "Enable AutoSell",
                    tooltip = "Automatically sell items to vendors.",
                    getFunc = function() return savedVariables.GN_AutoSell end,
                    setFunc = function(value) savedVariables.GN_AutoSell = value end,
                },
                [2] = {
                    type = "checkbox",
                    name = "Enable AutoRepair",
                    tooltip = "Automatically repair your equipment when visiting a vendor.",
                    getFunc = function() return savedVariables.GN_AutoRepair end,
                    setFunc = function(value) savedVariables.GN_AutoRepair = value end,
                },
                [3] = {
                    type = "checkbox",
                    name = "Enable AutoRecharge",
                    tooltip = "Automatically recharge your active weapon(s) with filled Soul Gems during combat.",
                    getFunc = function() return savedVariables.GN_AutoRecharge end,
                    setFunc = function(value)
                        savedVariables.GN_AutoRecharge = value
                        if value and GoldNation.AutoRecharge then
                            GoldNation.AutoRecharge.CheckWeapons()
                        end
                    end,
                },
                [4] = {
                    type = "slider",
                    name = "Weapon Recharge Threshold",
                    tooltip = "Recharge active weapons when their charge falls below this percentage.",
                    min = 1,
                    max = 100,
                    step = 1,
                    decimals = 0,
                    getFunc = function() return savedVariables.AR_Threshold end,
                    setFunc = function(value) savedVariables.AR_Threshold = math.floor(value) end,
                    disabled = function() return not savedVariables.GN_AutoRecharge end,
                },
                [5] = {
                    type = "checkbox",
                    name = "Enable LoreBooks Markers",
                    tooltip = "Display the location on the map for all uncollected lorebooks.",
                    getFunc = function() return savedVariables.GN_LoreBooks end,
                    setFunc = function(value)
                        savedVariables.GN_LoreBooks = value
                        if GoldNation.LoreBooks then
                            if value then
                                GoldNation.LoreBooks.DisplayOnMap()
                            else
                                GoldNation.LoreBooks.HideIcons()
                            end
                        end
                    end,
                },
                [6] = {
                    type = "checkbox",
                    name = "Enable SkyShards Markers",
                    tooltip = "Display the location on the map for all uncollected skyshards.",
                    getFunc = function() return savedVariables.GN_SkyShards end,
                    setFunc = function(value)
                        savedVariables.GN_SkyShards = value
                        if GoldNation.SkyShards then
                            if value then
                                GoldNation.SkyShards.DisplayOnMap()
                            else
                                GoldNation.SkyShards.HideIcons()
                            end
                        end
                    end,
                },
                [7] = {
                    type = "checkbox",
                    name = "Open System Mail",
                    tooltip = "Open system and customer-service mail with attachments, collect them, then delete the mail.",
                    getFunc = function() return savedVariables.GN_OpenSystemMail end,
                    setFunc = function(value)
                        GoldNation.HandleMail.SetSystemMailEnabled(value)
                    end,
                },
            }
        },
        [3] = {
            type = "submenu",
            name = "Guild Menu",
            controls = {
                [1] = {
                    type = "dropdown",
                    name = "Guild",
                    tooltip = "Select a guild to view your permissions.",
                    choices = GoldNation.Guild.GetGuildNames(),
                    sort = "name-up",
                    disabled = function() return #GoldNation.Guild.GetGuildNames() == 0 end,
                    getFunc = function() return GoldNation.Guild.GetSelectedGuildName() end,
                    setFunc = function(guildName) GoldNation.Guild.SetSelectedGuildName(guildName) end,
                    reference = "GoldNationGuildSelectorDropdown",
                },
                [2] = {
                    type = "description",
                    text = "Bank access",
                    reference = "GoldNationGuildBankPermission",
                },
                [3] = {
                    type = "description",
                    text = "Guild mail",
                    reference = "GoldNationGuildMailPermission",
                },
                [4] = {
                    type = "description",
                    text = "Guild store",
                    reference = "GoldNationGuildStorePermission",
                },
                [5] = {
                    type = "description",
                    text = "Manage users",
                    reference = "GoldNationGuildManageUsersPermission",
                },
                [6] = {
                    type = "button",
                    name = "Stack Banked Items",
                    tooltip = "Stack compatible items in the selected guild bank the next time it is opened. Requires bank deposit and withdrawal permissions.",
                    func = function() GoldNation.Guild.QueueBankStacking() end,
                    disabled = function() return not GoldNation.Guild.CanModifySelectedGuildBank() end,
                },
                [7] = {
                    type = "divider",
                    width = "half",
                },
                [8] = {
                    type = "description",
                    text = "https://discord.gg/NKqEwWXD5K",
                },
                [9] = {
                    type = "submenu",
                    name = "Raffle",
                    controls = {
                        [1] = {
                            type = "description",
                            text = "Raffle",
                            reference = "GoldNationRaffleStatus",
                        },
                        [2] = {
                            type = "checkbox",
                            name = "Collect Raffle Funds",
                            tooltip = "Collect exact 1,000-gold multiples from selected-guild members and add the ticket count to their member note.",
                            getFunc = function() return savedVariables.GN_CollectRaffleFunds end,
                            setFunc = function(value)
                                if not GoldNation.HandleMail.SetRaffleCollectionEnabled(value) then
                                    GoldNation.DeliverMessage(
                                        "Collect Raffle Funds requires the Raffle or Guild Master rank with all required permissions.",
                                        "error"
                                    )
                                end
                            end,
                            disabled = function()
                                return not GoldNation.Raffle or not GoldNation.Raffle.HasRequiredPermissions()
                            end,
                            reference = "GoldNationCollectRaffleFunds",
                        },
                    },
                },
            }
        },
        [4] = {
            type = "submenu",
            name = "RS Trader",
            controls = {
                [1] = {
                    type = "checkbox",
                    name = "Enable RS Trader",
                    tooltip = "Like the good old days spamming in varrock square! Give me something to sell ill spam it!",
                    getFunc = function() return savedVariables.GN_RSTrader end,
                    setFunc = function(value) savedVariables.GN_RSTrader = value end,
                },
                [2] = {
                    type = "button",
                    name = "Refresh Inventory",
                    tooltip = "Refresh your backpack inventory and update the selected item's available quantity.",
                    func = function()
                        local itemNames = GoldNation.RS_Trader.RefreshInventory()
                        if GoldNation.RS_Trader.GetItemQuantity(savedVariables.RS_SellItem) == 0 then
                            savedVariables.RS_SellItem = ""
                            savedVariables.RS_SellQty = 1
                        end

                        zo_callLater(function()
                            GoldNation.Menu.RefreshRSTraderControls(itemNames)
                        end, 0)
                    end,
                },
                [3] = {
                    type = "dropdown",
                    name = "Inventory Item",
                    tooltip = "Choose an item here or select 'Set as RS Trader item' from its inventory action menu.",
                    choices = inventoryItemChoices,
                    sort = "name-up",
                    scrollable = 10,
                    disabled = function()
                        return not GoldNation.RS_Trader.HasInventoryItems()
                    end,
                    getFunc = function() return savedVariables.RS_SellItem end,
                    setFunc = function(value)
                        savedVariables.RS_SellItem = value
                        updateSellQuantityControl()
                    end,
                    reference = "GoldNationRSTraderInventoryItemDropdown",
                },
                [4] = {
                    type = "slider",
                    name = "Sell Quantity",
                    tooltip = "Choose how many of the selected item to sell.",
                    min = 1,
                    max = 1,
                    step = 1,
                    decimals = 0,
                    getFunc = function() return savedVariables.RS_SellQty end,
                    setFunc = function(value)
                        local availableQuantity = GoldNation.RS_Trader.GetItemQuantity(savedVariables.RS_SellItem)
                        local maximum = math.max(availableQuantity, 1)
                        local quantity = math.floor(tonumber(value) or 1)
                        savedVariables.RS_SellQty = math.max(1, math.min(quantity, maximum))
                    end,
                    disabled = function()
                        return GoldNation.RS_Trader.GetItemQuantity(savedVariables.RS_SellItem) == 0
                    end,
                    reference = "GoldNationRSTraderSellQuantitySlider",
                },
                [5] = {
                    type = "editbox",
                    name = "Sell Price",
                    tooltip = "Enter the gold amount for this sale.",
                    getFunc = function() return tostring(savedVariables.RS_SellPrice) end,
                    setFunc = function(value)
                        local price = tonumber(value)
                        if price then
                            savedVariables.RS_SellPrice = math.floor(math.max(price, 0))
                        end
                    end,
                    textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT,
                },
            }
        },
        [5] = {
            type = "submenu",
            name = "Settings",
            controls = {
                [1] = {
                    type = "divider",
                    width = "half",
                },
                [2] = {
                    type = "description",
                    text = "https://discord.gg/NKqEwWXD5K",
                }
            }
        }
    }

    local panel = LAM:RegisterAddonPanel(panelName, panelData)
    LAM:RegisterOptionControls(panelName, optionsData)
end


function GoldNation.Menu.Initialize()
    loadAddonMenu()
    menuLoaded = true
    GoldNation.Menu.RefreshGuildControls(GoldNation.Guild.GetGuildNames())
end



