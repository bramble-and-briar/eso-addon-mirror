GoldNation.Menu = GoldNation.Menu or {}

local LAM = LibAddonMenu2
local PANEL_NAME = "GoldNationMenu"
local inventoryItemChoices = {}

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

local function loadAddonMenu()
    local panelName = PANEL_NAME
    
    local panelData = {
        type = "panel",
        name = GoldNation.name,
        author = GoldNation.author,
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
                [4] = {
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
            }
        },
        [3] = {
            type = "submenu",
            name = "Guild Menu",
            controls = {
                [1] = {
                    type = "button",
                    name = "Donate to guild",
                    tooltip = "Currently not implemented.",
                    getFunc = function() return savedVariables.GN_DebugMode end,
                    setFunc = function(value) savedVariables.GN_DebugMode = value end,
                },
                [2] = {
                    type = "divider",
                    width = "half",
                },
                [3] = {
                    type = "description",
                    text = "https://discord.gg/NKqEwWXD5K",
                }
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
                [6] = {
                    type = "divider",
                    width = "half",
                },
                [7] = {
                    type = "checkbox",
                    name = "Enable RS Trader chat adverts",
                    tooltip = "Display your RS Trader listing in chat every 30 seconds while RS Trader is enabled.",
                    getFunc = function() return savedVariables.RS_Vocals end,
                    setFunc = function(value) savedVariables.RS_Vocals = value end,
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
end



