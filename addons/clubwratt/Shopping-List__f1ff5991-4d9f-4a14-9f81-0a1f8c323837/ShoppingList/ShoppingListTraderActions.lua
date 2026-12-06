-- ShoppingListTraderActions.lua: the add-on's buttons at a guild trader.
--
-- Browse tab: Search List (Stop Search while one runs). Search results: Add to List / Remove from
-- List for the listing under the cursor. Each button is appended to the screen's own keybind group
-- the first time a trader opens, by when every add-on has loaded and put its own buttons there:
-- the first keybind of a short list that no button in the group uses is taken, so this add-on
-- never covers another's button (Furnishing Catalog uses the Browse tab's left stick; Guild Sales
-- Ledger the results' sticks and third button).
local SL = ShoppingList
local Trader = {}

local EVENT_NAMESPACE = "ShoppingListTrader"
local AUTO_START_MS = 1500     -- after a trader opens, before Search List starts by itself: the screen settles
Trader.BROWSE_KEYS = { "UI_SHORTCUT_LEFT_STICK", "UI_SHORTCUT_QUATERNARY" }
Trader.RESULTS_KEYS = { "UI_SHORTCUT_LEFT_STICK", "UI_SHORTCUT_RIGHT_STICK", "UI_SHORTCUT_TERTIARY" }

local hooked = false
Trader.state = "no trader opened yet"

---The first keybind of candidates that no descriptor of group uses.
---@param group table a keybind group
---@param candidates string[]
---@return string|nil
local function FreeKey(group, candidates)
    for _, keybind in ipairs(candidates) do
        local taken = false
        for _, descriptor in ipairs(group) do
            if type(descriptor) == "table" and descriptor.keybind == keybind then
                taken = true
            end
        end
        if not taken then
            return keybind
        end
    end
    return nil
end

---Append a button to a screen's keybind group. A group on the strip right now is taken off
---around the change, so the strip never holds a group it has not seen whole.
---@param group table
---@param descriptor table
local function Append(group, descriptor)
    local onStrip = KEYBIND_STRIP:HasKeybindButtonGroup(group)
    if onStrip then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
    end
    table.insert(group, descriptor)
    if onStrip then
        KEYBIND_STRIP:AddKeybindButtonGroup(group)
    end
end

---The class in an object's chain that holds a method itself: a hook there runs for this object
---without replacing the method on the object, which would hide a later hook on the class.
local function Owner(object, name)
    local candidate = object
    for _ = 1, 8 do
        if type(candidate) ~= "table" then
            return nil
        end
        if type(rawget(candidate, name)) == "function" then
            return candidate
        end
        local meta = getmetatable(candidate)
        candidate = meta and meta.__index
    end
    return nil
end

local function SelectedListing()
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    local data = results and results.GetSelectedData and results:GetSelectedData()
    return data and data.itemLink and data or nil
end

local function ListButtonName()
    local data = SelectedListing()
    if data and SL.IsOnList(data.itemLink, SL.GetActiveListId()) then
        return "Remove from List"
    end
    return "Add to List"
end

---Add to List / Remove from List on the listing under the cursor. Never buys: only the item's
---link is read.
local function ToggleSelected()
    local data = SelectedListing()
    if not data then
        return
    end
    local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(data.itemLink))
    if SL.IsOnList(data.itemLink, SL.GetActiveListId()) then
        SL.RemoveItem(data.itemLink)
        SL.Alert(SL.Fmt("%s taken off the list", name))
    else
        local added, reason = SL.AddItem(data.itemLink)
        SL.Alert(added and SL.Fmt("%s added to the list", name) or SL.Fmt("%s not added: %s", name, tostring(reason)))
    end
    Trader.Refresh()
end

local function ToggleSearch()
    if SL.IsSearching() then
        SL.StopSearch()
        return
    end
    local started, reason = SL.SearchActiveList()
    if not started then
        SL.Alert(SL.Fmt("no search: %s", tostring(reason)))
    end
end

---Put the buttons on the trader's screens, once.
local function Hook()
    if hooked then
        return
    end
    local browse = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE")
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    local browseGroup = type(browse) == "table" and browse.keybindStripDescriptor
    local resultsGroup = type(results) == "table" and results.keybindStripDescriptor
    if type(browseGroup) ~= "table" or type(resultsGroup) ~= "table" then
        Trader.state = "the trader's Browse tab or results are not there"
        return
    end
    hooked = true
    local notes = {}
    local browseKey = FreeKey(browseGroup, Trader.BROWSE_KEYS)
    if browseKey then
        Append(browseGroup, {
            name = function() return SL.IsSearching() and "Stop Search" or "Search List" end,
            keybind = browseKey,
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            callback = SL.Guard("SearchListButton", ToggleSearch),
        })
        notes[#notes + 1] = "Search List on " .. browseKey
    else
        notes[#notes + 1] = "no free button for Search List"
    end
    local resultsKey = FreeKey(resultsGroup, Trader.RESULTS_KEYS)
    if resultsKey then
        Append(resultsGroup, {
            name = ListButtonName,
            keybind = resultsKey,
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            visible = function() return SelectedListing() ~= nil end,
            callback = SL.Guard("ListButton", ToggleSelected),
        })
        notes[#notes + 1] = "Add to List on " .. resultsKey
    else
        notes[#notes + 1] = "no free button for Add to List"
    end
    -- The player's Back on the results stops a search under way (the list's Deactivate, a parent
    -- class's method on the game's object).
    local owner = Owner(results, "Deactivate")
    if owner then
        SecurePostHook(owner, "Deactivate", function(list)
            if list == results then
                SL.SafeCall("OnResultsLeft", SL.Search.OnResultsLeft)
            end
        end)
    end
    Trader.state = table.concat(notes, "; ")
    SL.Log("trader: %s", Trader.state)
end

---Refresh the add-on's buttons where they are on the strip (their names change with the list and the search).
function Trader.Refresh()
    for _, name in ipairs({ "GAMEPAD_TRADING_HOUSE_BROWSE", "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS" }) do
        local screen = rawget(_G, name)
        local group = type(screen) == "table" and screen.keybindStripDescriptor
        if group and KEYBIND_STRIP:HasKeybindButtonGroup(group) then
            KEYBIND_STRIP:UpdateKeybindButtonGroup(group)
        end
    end
end

local function OnOpen()
    Hook()
    local savedVars = SL.state.savedVars
    if savedVars and savedVars.autoSearch then
        zo_callLater(SL.Guard("AutoSearch", function()
            local canStart, reason = SL.Search.CanStart()
            if canStart then
                SL.SearchActiveList()
            else
                SL.Log("trader: no search by itself: %s", tostring(reason))
            end
        end), AUTO_START_MS)
    end
end

function Trader.Initialize()
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_OPEN_TRADING_HOUSE, SL.Guard("OnOpenTrader", OnOpen))
end

SL.Trader = Trader
