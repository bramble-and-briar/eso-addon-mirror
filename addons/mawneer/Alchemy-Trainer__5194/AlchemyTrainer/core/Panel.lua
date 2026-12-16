-- The settings panel (Settings > Addons), when LibAddonMenu-2.0 is installed. Optional: without it
-- the "set" and "price" commands do the same. One panel per addon: the shared groups are built here,
-- and an addon adds its own group through NS.panelExtras (a list of LibAddonMenu controls), placed
-- before "Advanced".

local NS = TrainerCore_Target
NS.Panel = NS.Panel or {}
local Panel = NS.Panel
local Core = NS.Core

local panelControl -- the panel LibAddonMenu returns, for refreshes

local function lam() return LibAddonMenu2 end

-- The author as the addon's manifest declares it (## Author), read from the game's addon manager,
-- so the name lives in one place.
local function manifestAuthor()
    local manager = GetAddOnManager and GetAddOnManager()
    if not manager then return nil end
    for i = 1, manager:GetNumAddOns() do
        local name, _, author = manager:GetAddOnInfo(i)
        if name == NS.name then return author end
    end
    return nil
end

local function refresh()
    if panelControl and CALLBACK_MANAGER then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panelControl) end
end

-- Price overrides, sorted by item name: { { id, name, gold } }.
local function overrides()
    local list = {}
    for id, gold in pairs(NS.settings.priceOverrides or {}) do
        list[#list + 1] = { id = id, name = Core.ItemName(id), gold = gold }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

local selectedOverride -- item id chosen in the dropdown

local function overrideDropdownName() return NS.name .. "PanelOverrides" end

local function updateOverrideChoices()
    local list = overrides()
    local names, ids = {}, {}
    for _, o in ipairs(list) do names[#names + 1] = o.name ids[#ids + 1] = o.id end
    if #names == 0 then names, ids = { "-" }, { 0 } end
    local stillThere = false
    for _, id in ipairs(ids) do if id == selectedOverride then stillThere = true end end
    if not stillThere then selectedOverride = ids[1] end
    local dropdown = _G[overrideDropdownName()]
    if dropdown and dropdown.UpdateChoices then dropdown:UpdateChoices(names, ids) end
end

function Panel.OverridesText()
    local list = overrides()
    if #list == 0 then return "None set." end
    local lines = {}
    for _, o in ipairs(list) do
        -- The market price is what LibPrice says without the override.
        local saved = NS.settings.priceOverrides[o.id]
        NS.settings.priceOverrides[o.id] = nil
        NS.Prices.ClearCache()
        local market = NS.Prices.Get(o.id)
        NS.settings.priceOverrides[o.id] = saved
        lines[#lines + 1] = string.format("%s: %s (market %s)", o.name, Core.FormatGold(o.gold),
            market and Core.FormatGold(market) or "unknown")
    end
    NS.Prices.ClearCache()
    return table.concat(lines, "\n")
end

function Panel.RemoveOverride(id)
    if not id or id == 0 then return end
    NS.settings.priceOverrides[id] = nil
    NS.Prices.ClearCache()
    updateOverrideChoices()
    refresh()
end

function Panel.ClearOverrides()
    NS.settings.priceOverrides = {}
    NS.Prices.ClearCache()
    updateOverrideChoices()
    refresh()
end

local function noOverrides() return next(NS.settings.priceOverrides or {}) == nil end

local function setting(key) return function() return NS.settings[key] end end
local function setSetting(key) return function(v) NS.settings[key] = v NS.Prices.ClearCache() end end

-- The controls, in order. Exposed for the tests.
function Panel.Controls()
    local controls = {
        { type = "description", text = function() return "Inspiration bonus on this character: " .. NS.Bonus.Describe() .. "." end },

        { type = "header", name = "Levelling" },
        { type = "checkbox", name = "Spend skill points automatically",
          tooltip = "At each breakpoint the plan needs. Off: start stops so you spend the point yourself.",
          getFunc = setting("spendPoints"), setFunc = setSetting("spendPoints"), default = NS.SettingsCore.DEFAULTS.spendPoints },
        { type = "checkbox", name = string.format("Start when I open %s %s station",
              NS.stationName:match("^[aeiouAEIOU]") and "an" or "a", NS.stationName),
          getFunc = setting("autoStart"), setFunc = setSetting("autoStart"), default = NS.SettingsCore.DEFAULTS.autoStart },

        { type = "header", name = "Cost" },
        { type = "dropdown", name = "First price source",
          tooltip = "Prices are taken from this source first. If it has no price, Arkadius Trade Tools is next, then the other one.",
          choices = { "Tamriel Trade Centre", "Master Merchant" }, choicesValues = { "ttc", "mm" },
          getFunc = setting("priceOrder"), setFunc = setSetting("priceOrder"), default = NS.SettingsCore.DEFAULTS.priceOrder },
        { type = "slider", name = "Value of items I own", min = 0, max = 100, step = 5,
          tooltip = "100%: counted at market price, so rare ones are kept. 0%: used first, as if free.",
          getFunc = function() return math.floor((NS.settings.ownedValue or 1) * 100 + 0.5) end,
          setFunc = function(v) NS.settings.ownedValue = v / 100 end, default = 100 },
        { type = "editbox", name = "Never use an ingredient more expensive than", tooltip = "Gold per unit.",
          textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT,
          getFunc = function() return tostring(NS.settings.maxUnitPrice or 0) end,
          setFunc = function(v)
              local n = tonumber(v)
              if n and n >= 0 then NS.settings.maxUnitPrice = math.floor(n) end
          end, default = tostring(NS.SettingsCore.DEFAULTS.maxUnitPrice) },
        { type = "description", title = "Price overrides",
          text = function() return Panel.OverridesText() .. "\nSet one with " .. NS.slash .. " price <item> <gold>." end },
        { type = "dropdown", name = "Override", reference = overrideDropdownName(), width = "half",
          choices = { "-" }, choicesValues = { 0 },
          getFunc = function() return selectedOverride or 0 end, setFunc = function(v) selectedOverride = v end,
          disabled = noOverrides },
        { type = "button", name = "Remove", width = "half", disabled = noOverrides,
          func = function() Panel.RemoveOverride(selectedOverride) end },
        { type = "button", name = "Clear all overrides", disabled = noOverrides, isDangerous = true,
          warning = "Removes every price override; market prices apply again.",
          func = function() Panel.ClearOverrides() end },
    }
    for _, c in ipairs(NS.panelExtras or {}) do controls[#controls + 1] = c end
    controls[#controls + 1] = { type = "submenu", name = "Advanced", controls = {
        { type = "slider", name = "Crafts per batch", min = 1, max = 100, step = 1,
          getFunc = setting("batchSize"), setFunc = setSetting("batchSize"), default = NS.SettingsCore.DEFAULTS.batchSize },
        { type = "slider", name = "Stop below this many free bag slots", min = 1, max = 20, step = 1,
          getFunc = setting("minFreeSlots"), setFunc = setSetting("minFreeSlots"), default = NS.SettingsCore.DEFAULTS.minFreeSlots },
    } }
    return controls
end

function Panel.Init()
    local LAM = lam()
    if not (LAM and LAM.RegisterAddonPanel) then return end
    local panelName = NS.name .. "Panel"
    panelControl = LAM:RegisterAddonPanel(panelName, {
        type = "panel", name = NS.title, displayName = NS.title, author = manifestAuthor(),
        version = NS.version, slashCommand = nil, registerForRefresh = true, registerForDefaults = true,
    })
    LAM:RegisterOptionControls(panelName, Panel.Controls())
    if CALLBACK_MANAGER then
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
            if panel == panelControl then updateOverrideChoices() refresh() end
        end)
    end
end
