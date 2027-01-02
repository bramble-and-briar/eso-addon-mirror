-- Optional native Addons settings listing provided by LibAddonMenu-2.0.
-- This information-only panel never changes tracking or saved settings.
local F=FarmForecast
local M={panelId="FarmForecastAddonSettingsPanel"}
F.Menu=M
function M.Register()
    if M.registered then return true end
    local lam=LibAddonMenu2
    if type(lam)~="table" or type(lam.RegisterAddonPanel)~="function" or type(lam.RegisterOptionControls)~="function" then
        return false
    end
    local panelData={
        type="panel", name="FarmForecast", displayName="FarmForecast",
        author="MasterFeldan", version=F.version,
    }
    local options={
        {type="header",name="Getting Started",width="full"},
        {type="description",title="Assign A Keybind",width="full",
            text="Open Settings > Controls > Keybindings. Find FarmForecast Under General And Assign A Key To Open / Close Farming Dashboard.\n\nYou Can Also Type /ff Or /farmforecast In Chat To Open The Dashboard."},
        {type="header",name="Features",width="full"},
        {type="description",title="Automatic Session Tracking",width="full",
            text="Tracks Item Loot On Login. Filter The Current Session From The Last 30 Minutes Through 24 Hours, Or View Saved Sessions."},
        {type="description",title="Solo Farm",width="full",
            text="Tracks All Item Loot, With An Everything Or Crafting-Materials-Only Filter. Compare Up To Four Resources, Projected Yields And Independent Resource Goals."},
        {type="description",title="Group Farming And Group Fishing",width="full",
            text="Separate Farming And Fishing Leaderboards Can Rank Participants By Estimated Gold Or Harvested Quantity. Group Farming Cycles Through By Gold Value (Resources), By Gold Value (Everything), By Total Harvested (Resources), And By Total Harvested (Everything); Its Filter Is Independent Of Solo Farm; Group Fishing Cycles Through By Gold Value (Fish Only), By Gold Value (Everything), And By Fish Caught. Fish-Only Modes Include Actual Fish And Rare Trophy Fish, Not Bait, Bags Or Other Loot. The Group Total, TTC Prices, Calendar And Latest Collections Always Include All Identified Fishing Loot. Group Fishing Ignores The Resources Filter. Group Members Are Displayed By ESO Account Name (@Name), Including You; Character Names Are Used Only When The Account Name Is Unavailable. Post Leaderboard Below The Rank Button Opens Party Chat With The Selected Ranking And Time Frame; Press Enter To Send. The Dashboard Stays Open. For Long Leaderboards, Press Enter To Send Each Part And Click Post Next. If Chat Does Not Open, Type /ffpost To Retry. Native Group Receipts Work Without Other Players Installing The Addon: Recognizable Catches (Including Regional Bags, Caught Bait And Known Fishing Furnishings) Go To Group Fishing And Other Unmatched Receipts To Group Farming. Remote Activity Is Inferred From Native Loot; Unfamiliar Fishing Rewards May Appear In Group Farming. Unknown Item Variants May Be Unpriced. Includes Your Own Activity Even While Solo. Latest Collections Is A Scrollable Chronological Log Of Every Recorded Collection, Player, Local Time And Estimated Gold Value, Newest First. Calendar History Can Be Viewed For Yourself Or Grouped By Player."},
        {type="description",title="Estimated Collection Value",width="full",
            text="Uses Tamriel Trade Centre Completed-Sale Averages When Available, Never Listing Prices."},
        {type="description",title="Retrieve Mats",width="full",
            text="Type Into The Material Field For Autocomplete Suggestions And Enter Quantities, Including Materials Not In Your Current Session. The Continuous Request List Scrolls When More Rows Are Added. Use The Calendar To Review Daily Collections And Add Materials To Either Withdrawal List. Confirm The Entire Craft Bag Or Personal Bank List Once. Confirmed Bank Requests Start When You Manually Open Your Personal Bank. Each Move Is Verified Before The Next, With Progress And A Stop Batch Button. Transfers Stop If Stock, Space Or ESO Restrictions Prevent Movement; Review And Resume When Ready. Private Transfers Are Never Attempted. Hover Items For Native Tooltips And Right-Click To Link To Chat."},
    }
    -- A missing or incompatible menu library must never block the dashboard.
    local ok,panel=pcall(function()
        local p=lam:RegisterAddonPanel(M.panelId,panelData)
        if not p then return nil end
        lam:RegisterOptionControls(M.panelId,options)
        return p
    end)
    if ok and panel then M.panel=panel; M.registered=true; return true end
    return false
end
