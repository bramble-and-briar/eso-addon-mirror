GoldCap = GoldCap or {}
local GoldCap = GoldCap

function GoldCap:InitSettings()
    local LAM = LibAddonMenu2
    if not LAM then
        return
    end

    local panelName = "GoldCapSettingsPanel"
    local panelData = {
        type = "panel",
        name = "GoldCap",
        displayName = "|cFFD700GoldCap|r",
        author = self.author,
        version = self.version,
        registerForRefresh = true,
    }

    local optionsData = {
        {
            type = "header",
            name = "Display",
        },
        {
            type = "checkbox",
            name = "Show Tracker Window",
            tooltip = "Show or hide the GoldCap overlay.",
            getFunc = function() return self.sv.shown end,
            setFunc = function(val) self:SetShown(val) end,
        },
        {
            type = "checkbox",
            name = "Show in Menus & Crafting Stations",
            tooltip = "Keep GoldCap visible while inside inventory, bank, crafting stations, and other menus (on by default). Turn off for HUD-only mode.",
            getFunc = function() return self.sv.showInMenus ~= false end,
            setFunc = function(val)
                self.sv.showInMenus = val
                self:UpdateVisibilityMode()
            end,
        },
        {
            type = "checkbox",
            name = "Lock Window Position",
            tooltip = "Prevent dragging the tracker window with the mouse.",
            getFunc = function() return self.sv.locked end,
            setFunc = function(val) self:SetLocked(val) end,
        },
        {
            type = "checkbox",
            name = "Show Recent Loot",
            tooltip = "Display the most recently looted items with their potential and vendor values.",
            getFunc = function() return self.sv.showRecentLoot end,
            setFunc = function(val)
                self.sv.showRecentLoot = val
                self:UpdateUI()
            end,
        },
        {
            type = "slider",
            name = "Max Recent Loot Rows",
            min = 1,
            max = 10,
            step = 1,
            disabled = function() return not self.sv.showRecentLoot end,
            getFunc = function() return self.sv.maxRecentLoot end,
            setFunc = function(val)
                self.sv.maxRecentLoot = val
                self:UpdateUI()
            end,
        },
        {
            type = "header",
            name = "Pricing",
        },
        {
            type = "dropdown",
            name = "TTC Price Source",
            tooltip = "Which Tamriel Trade Centre price metric to prefer (falls back automatically if unavailable).",
            choices = { "Suggested Price", "Sale Average", "Listing Average", "Listing Minimum" },
            choicesValues = { "suggested", "saleAvg", "avg", "min" },
            getFunc = function() return self.sv.priceSource end,
            setFunc = function(val) self.sv.priceSource = val end,
        },
        {
            type = "checkbox",
            name = "Include Raw Gold Looted",
            tooltip = "Include direct gold drops, quest rewards, and pickpocketed gold in session totals and gold/hr.",
            getFunc = function() return self.sv.includeRawGold end,
            setFunc = function(val)
                self.sv.includeRawGold = val
                self:UpdateUI()
            end,
        },
        {
            type = "checkbox",
            name = "Use Vendor Price for Bound & Stolen Items",
            tooltip = "Since bound, Bind-on-Pickup, and stolen items cannot be listed on guild traders, value them at their vendor/fence price instead of TTC price.",
            getFunc = function() return self.sv.vendorBoundAndStolen end,
            setFunc = function(val) self.sv.vendorBoundAndStolen = val end,
        },
        {
            type = "slider",
            name = "Minimum Market Listing Threshold",
            tooltip = "If a looted stack's TTC value is below this amount, count it at vendor value instead (avoids inflating gold/hr with low-value items you wouldn't list).",
            min = 0,
            max = 5000,
            step = 100,
            getFunc = function() return self.sv.minMarketThreshold end,
            setFunc = function(val) self.sv.minMarketThreshold = val end,
        },
        {
            type = "checkbox",
            name = "Deduct Guild Trader Fees (8%)",
            tooltip = "Subtract the 1% listing fee and 7% guild/house cut from all market-priced items (off by default). Updates the current session live.",
            getFunc = function() return self.sv.deductTraderFee end,
            setFunc = function(val)
                self.sv.deductTraderFee = val
                self:UpdateUI()
            end,
        },
        {
            type = "header",
            name = "Crafting, Refining & Deconstruction",
        },
        {
            type = "checkbox",
            name = "Track Refining, Deconstruction & Crafting",
            tooltip = "Track materials and items gained from refining, deconstructing, improving, and crafting. If an input item was looted earlier this session, its previously recorded value is subtracted automatically.",
            getFunc = function() return self.sv.trackCrafting end,
            setFunc = function(val) self.sv.trackCrafting = val end,
        },
        {
            type = "checkbox",
            name = "Subtract Pre-Session Crafting Inputs",
            tooltip = "Off by default (only subtracts inputs farmed/looted during the current session). Turn on if you want to measure net profit/loss when refining or crafting from existing bank or craft-bag stock.",
            disabled = function() return not self.sv.trackCrafting end,
            getFunc = function() return self.sv.subtractNonSessionInputs end,
            setFunc = function(val) self.sv.subtractNonSessionInputs = val end,
        },
        {
            type = "header",
            name = "Actions",
        },
        {
            type = "button",
            name = "Reset Session",
            tooltip = "Clear the current session timer, totals, and recent loot list.",
            width = "half",
            func = function() self:ResetSession() end,
        },
        {
            type = "button",
            name = "Reset Window Position",
            tooltip = "Move the GoldCap window back to its default position.",
            width = "half",
            func = function() self:ResetWindowPosition() end,
        },
    }

    LAM:RegisterAddonPanel(panelName, panelData)
    LAM:RegisterOptionControls(panelName, optionsData)
end
