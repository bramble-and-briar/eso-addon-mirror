local AFC = AriesFurnitureCatalog
local GUI, Data = AFC.GUI, AFC.Data
local Advanced = GUI.AdvancedFilters
local Sources = {}
GUI.SourceFilters = Sources

local ZANIL_SELLER_ID = 56

-- A complete branch is true. Partial branches contain just the selected keys.
local function BuildCraftMatcher(craft)
    if not craft then return nil end
    local requiredKnowledge, filterStation
    if craft ~= true then
        if craft.known ~= craft.unknown then requiredKnowledge = craft.known == true end
        local count, total = 0, #Data.CraftProfessionLabels
        for i = 1, total do
            if craft[i] then count = count + 1 end
        end
        filterStation = count > 0 and count < total
    end
    return function(item)
        if not item.bp then return false end
        if filterStation and not craft[Data.GetFurnitureCraftProfession(item.id)] then return false end
        return requiredKnowledge == nil or Data.IsRecipeKnown(item.bp, "all") == requiredKnowledge
    end
end

local function MatchesTrader(item, traders)
    -- Basic filters list purchasable antiquities under Antiquities.
    if item.ant then return false end
    local sell = item.sell
    local goldBundle = item.bundles and item.bundles.gold
    if not sell and not goldBundle then return false end
    if traders ~= true and traders.zanil and sell and sell.gold then
        for _, offer in pairs(sell.gold) do
            if offer[2] == ZANIL_SELLER_ID then return true end
        end
    end
    -- req_a == 1 denotes ESO Plus, not an achievement.
    local anyCurrency = traders == true or (traders.requirement and ((item.req_a and item.req_a > 1) or item.req_q))
    if goldBundle and (anyCurrency or traders.gold) then return true end
    if sell then
        for _, currency in ipairs(Advanced.MerchantCurrencies) do
            if sell[currency] and (anyCurrency or traders[currency]) then return true end
        end
    end
    return false
end

local function BuildMatcher(selected)
    if not next(selected) then return nil end
    local favorites = selected.favorites and Data.GetFavorites()
    local craftMatch = BuildCraftMatcher(selected.craft)
    if craftMatch and next(selected) == "craft" and not next(selected, "craft") then
        return craftMatch, true
    end
    local currency, drops = selected.currency, selected.drops
    local traders = currency == true or (currency and currency.traders)
    local crowns = currency == true or (currency and currency.crowns)
    local rewards = currency == true or (currency and currency.rewards)
    local shops = Advanced.ShopSources
    local dropTypes
    if drops and (drops ~= true or AFC.settings.sources.ShowOneTimeDrops == false) then
        dropTypes = {}
        for index, types in ipairs(Advanced.DropCheckTypes) do
            if (drops == true or drops[index]) and Advanced.IsDropTypeVisible(index) then
                for kind in pairs(types) do
                    dropTypes[kind] = true
                end
            end
        end
    end
    return function(item)
        if favorites and favorites[item.id] then return true end
        if item.unknown then return selected.unavailable == true end
        if selected.antiquity and item.ant then return true end
        if crowns then
            if (crowns == true or crowns.direct) and item.sell and item.sell.crowns then return true end
            if (crowns == true or crowns.bundle) and item.bundles and item.bundles.crowns then return true end
        end
        if rewards then
            if (rewards == true or rewards.crates) and shops[3](item) then return true end
            if (rewards == true or rewards.tomes) and shops[4](item) then return true end
            if (rewards == true or rewards.bars) and shops[2](item) then return true end
        end
        if traders and MatchesTrader(item, traders) then return true end
        if drops and (item.drop or (item.bundles and item.bundles.drop)) then
            if not dropTypes then return true end
            if item.bundles and item.bundles.drop and dropTypes.quest_ach then return true end
            if item.drop then
                for kind in pairs(item.drop) do
                    if dropTypes[kind] then return true end
                end
            end
        end
        return craftMatch ~= nil and craftMatch(item)
    end
end

local function Node(key, stringId, icon, children)
    return { key = key, name = GetString(stringId), icon = icon, children = children }
end

local function SourceTree()
    local icons = GUI.CatalogAppearance
    local craft = {
        Node("known", SI_NAME__AFC__MAIN_GROUPS__CRAFT_KNOWN, "/esoui/art/cadwell/check.dds"),
        Node(
            "unknown",
            SI_NAME__AFC__MAIN_GROUPS__CRAFT_UNKNOWN,
            "/esoui/art/icons/u26_unknown_antiquity_questionmark.dds"
        ),
    }
    for i, label in ipairs(Data.CraftProfessionLabels) do
        craft[#craft + 1] = Node(i, label, icons.CraftIcon(i))
    end
    local drops = {}
    for i, label in ipairs(Advanced.CheckLabels.drops) do
        if Advanced.IsDropTypeVisible(i) then drops[#drops + 1] = Node(i, label, icons.DropIcon(i)) end
    end
    local traders = {
        Node(
            "requirement",
            SI_NAME__AFC__MAIN_GROUPS__REQUIREMENT,
            "/esoui/art/menubar/gamepad/gp_playermenu_icon_achievements.dds"
        ),
        Node("zanil", SI_NAME__AFC__MAIN_GROUPS__ZANIL, "/esoui/art/guild/gamepad/gp_guild_menuicon_trader.dds"),
    }
    for i, currency in ipairs(Advanced.MerchantCurrencies) do
        traders[#traders + 1] = Node(currency, Advanced.CheckLabels.traders[i], icons.CurrencyIcon(i))
    end
    -- Extra return values in the last argument to Node would become children.
    local crownIcon = GetCurrencyKeyboardIcon(CURT_CROWNS)
    local gemIcon = GetCurrencyKeyboardIcon(CURT_CROWN_GEMS)
    local tradeBarIcon = GetCurrencyKeyboardIcon(CURT_TRADE_BARS)
    local tomeIcon = GetCurrencyKeyboardIcon(CURT_TOME_POINTS)
    local currency = {
        Node("traders", SI_NAME__AFC__MAIN_GROUPS__IN_GAME, icons.CurrencyIcon(1), traders),
        Node("crowns", SI_NAME__AFC__MAIN_GROUPS__CROWNS, crownIcon, {
            Node(
                "direct",
                SI_NAME__AFC__MAIN_GROUPS__DIRECT,
                "/esoui/art/menubar/gamepad/gp_playermenu_icon_store.dds"
            ),
            Node(
                "bundle",
                SI_NAME__AFC__MAIN_GROUPS__BUNDLE,
                "/esoui/art/treeicons/gamepad/gp_store_indexicon_bundles.dds"
            ),
        }),
        Node(
            "rewards",
            SI_NAME__AFC__MAIN_GROUPS__CRATES,
            "/esoui/art/treeicons/gamepad/gp_store_indexicon_lootcrates.dds",
            {
                Node("crates", SI_NAME__AFC__MAIN_GROUPS__CROWN_CRATES, gemIcon),
                Node("bars", SI_NAME__AFC__MAIN_GROUPS__TRADE_BARS, tradeBarIcon),
                Node("tomes", SI_NAME__AFC__MAIN_GROUPS__TOMES, tomeIcon),
            }
        ),
    }
    return {
        Node("favorites", SI_NAME__AFC__MAIN_GROUPS__FAVORITES, "/esoui/art/collections/favorite_staronly.dds"),
        Node(
            "craft",
            SI_NAME__AFC__MAIN_GROUPS__CRAFT_ALL,
            "/esoui/art/treeicons/gamepad/achievement_categoryicon_crafting.dds",
            craft
        ),
        Node("drops", SI_NAME__AFC__MAIN_GROUPS__DROP, "/esoui/art/tooltips/icon_bag.dds", drops),
        Node(
            "currency",
            SI_NAME__AFC__MAIN_GROUPS__CURRENCY,
            "/esoui/art/inventory/gamepad/gp_inventory_icon_currencies.dds",
            currency
        ),
        Node("antiquity", SI_NAME__AFC__MAIN_GROUPS__ANTIQUITY, "/esoui/art/compass/antiquity_digsite_icon.dds"),
        Node("unavailable", SI_NAME__AFC__MAIN_GROUPS__UNAVAILABLE, "/esoui/art/miscellaneous/status_locked.dds"),
    }
end

local restoreSources, rebuildSources

function Sources.RefreshDropOptions()
    if not rebuildSources then return end
    Sources.match, Sources.craftOnly = BuildMatcher(rebuildSources(SourceTree()))
    Advanced.UpdateConditionalGroup("drops")
    Advanced.UpdateGroupModified("drops")
    Advanced.LayoutGroups()
    if not AriesFurnitureCatalogGuiMainWindow:IsHidden() and Data.IsDataReady() then
        GUI.RefreshMainWindow()
        GUI.ItemCard.Refresh()
    end
end

function Sources.Reset()
    Sources.match, Sources.craftOnly = nil, nil
    restoreSources({})
end

function Sources.Initialize()
    restoreSources, rebuildSources = GUI.CreateTreePicker(
        AFCBasicFiltersGroupsBox,
        SourceTree(),
        GetString(SI_NAME__AFC__MAIN_GROUPS__ALL),
        GetString(SI_NAME__AFC__MAIN_GROUPS__COUNT),
        function(selected)
            Sources.match, Sources.craftOnly = BuildMatcher(selected)
            GUI.RefreshMainWindow()
        end
    )
end
