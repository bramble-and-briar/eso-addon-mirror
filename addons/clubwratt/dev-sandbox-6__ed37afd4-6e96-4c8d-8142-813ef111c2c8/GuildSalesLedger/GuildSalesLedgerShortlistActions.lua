-- GuildSalesLedgerShortlistActions.lua: the shortlist. A row of the Market marked to buy later,
-- and the trader that holds it searched for it when the player next opens that trader.
--
-- The user, 2026-12-06, about 21:40: "If I'm just in the market and I notice an item that I want
-- to buy in some other city, I should be able to shortlist it. As soon as I go to that city and
-- interact with a trader, it will automatically search for that item."
--
-- Saved in its own small part of the saved variables, by megaserver:
-- GuildSalesLedgerSavedVars.shortlist[<world>] is a list of at most ShortlistUtils.MAX marked
-- listings, each { key, name, trader (the guild's id), guild (its name), each, stack, at }. No
-- other state outlives a use: a row's mark is read off that list as the row is drawn.
--
-- In the Market: D-pad Left on a row opens the shortlist, a dialog whose first line marks the
-- row's listing (or takes the item's mark off) and whose other lines are the marked listings
-- alone, the newest first, each of which can be taken off. So marking is D-pad Left and the
-- first button. A marked row has a gold star before its name. Each line names the guild always
-- and the place where it is known (GSL.Place.Of, the add-on's one reading of where a trader
-- stands: Smart Trader's read API where that add-on is installed, behind rawget; not needed).
-- (Why D-pad Left and a dialog, not a face button: on a row of this table the second face
-- button pressed and the third held are kept free on purpose (test/run.lua: "pressed, it is
-- nothing on a row"; "the third button held does nothing": the same buttons held open this
-- table from a trader's results, and old views cut on the second), the others are taken, and
-- D-pad Right is the table's own way to its search box.)
--
-- At a trader: a second after a trader's screen is up, where listings are marked at that guild
-- and no scan or page turning is under way, the first of them is searched for by the handoff
-- (HandoffActions: the trader's own search, sent only when the trader can take one), with one
-- alert saying what is looked for and how many more are marked here. D-pad Right on the trader's
-- results searches for the next, on the player's press. Once an opening of a trader; never over
-- a scan (the handoff refuses one that is not the table's own while pages turn, and gives up if
-- a scan begins before it has sent), nor over a search the player ran first. A listing the
-- search shows to be gone, or that the player buys (the scan's own word of a purchase:
-- Scan.Bought), is said so and taken off the list.
--
-- The add-on buys nothing: Buy is the game's own button. No scene is shown by any of it.
-- From the game's source and run offline only; not seen on a console.
local GSL = GuildSalesLedger
local ShortlistUtils = GSL.ShortlistUtils
local HandoffUtils = GSL.HandoffUtils
local StoreUtils = GSL.StoreUtils

local Shortlist = {}

Shortlist.DIALOG = "GUILD_SALES_LEDGER_SHORTLIST"
Shortlist.LIST_KEYBIND = "UI_SHORTCUT_INPUT_LEFT"
Shortlist.NEXT_KEYBIND = "UI_SHORTCUT_INPUT_RIGHT"
local OPEN_MS = 1000        -- after a trader's screen is up: it can take a search by then (the table's own watcher waits as long)
local OPEN_TRIES = 5

local worldName = nil
-- The trader open, nil with none: { guildId, tried (the marked listings searched for this
-- opening), current (the one searched for now), tries }
local visit = nil
local shownDialog = nil
local dialogScreen = nil                -- the table the dialog was opened from, while it is up
local NONE = {}                         -- an empty list, for a megaserver with nothing marked
local listCount, listName = nil, nil    -- the "Shortlist (N)" last made, kept so a move of the cursor makes no string
local nextCount, nextName = nil, nil
local nextAdded = false

local function Alert(text)
    local alert = rawget(_G, "ZO_Alert")
    if alert and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
        alert(UI_ALERT_CATEGORY_ALERT, nil, "Guild Sales Ledger: " .. text)
    end
end

---@return table[]|nil the megaserver's marked listings, where any were ever marked
local function Peek()
    local all = GSL.state.savedVars.shortlist
    return type(all) == "table" and worldName and all[worldName] or nil
end

---@return table[] the megaserver's marked listings (made on the first mark)
local function List()
    local saved = GSL.state.savedVars
    if type(saved.shortlist) ~= "table" then
        saved.shortlist = {}
    end
    if type(saved.shortlist[worldName]) ~= "table" then
        saved.shortlist[worldName] = {}
    end
    return saved.shortlist[worldName]
end

---@return integer how many listings are marked
function Shortlist.Count()
    local list = Peek()
    return list and #list or 0
end

---Where a marked listing's trader stands, as far as known: "Mournhold - Kiosk Kings". The
---guild's name always (saved with the mark); the place by the add-on's one reading of it
---(GSL.Place.Of: Smart Trader's read API where that add-on is installed, behind rawget).
---@param entry table
---@return string
function Shortlist.Place(entry)
    local Place = GSL.Place
    local ok, where = false, nil
    if Place and type(Place.Of) == "function" then
        ok, where = pcall(Place.Of, entry.trader, entry.guild)
    end
    return GSL.ScanUtils.Label(tostring(entry.guild), ok and where or nil)
end

---The Market's rows drawn again (a mark put on or taken off) and its buttons asked again.
local function RedrawTable()
    local screen = GSL.Table and GSL.Table.GetScreen and GSL.Table.GetScreen() or nil
    if screen and GSL.Table.IsShowing() then
        if type(screen.RefreshVisible) == "function" then
            GSL.SafeCall("ShortlistRedraw", screen.RefreshVisible, screen)
        end
        GSL.SafeCall("ShortlistButtons", screen.UpdateKeybinds, screen)
    end
end

---Take a marked listing off the list.
---@param entry table
---@param why string for the log
---@return boolean removed
local function Remove(entry, why)
    local list = Peek()
    for index = 1, list and #list or 0 do
        if list[index] == entry then
            table.remove(list, index)
            GSL.Count("shortlistUnmarks")
            GSL.Log("shortlist: unmarked (%s): %s at %s (%s); %d marked", why, ShortlistUtils.Words(entry), tostring(entry.guild), tostring(entry.trader), #list)
            return true
        end
    end
    return false
end

---The marked listing the row under the table's cursor stands for.
---@param screen table
---@return table|nil entry
---@return string|nil key of the row's listing, nil where the row is no listing
---@return string|nil name
---@return integer|nil traderId
---@return number|nil each
---@return integer|nil stack
local function MarkOf(screen)
    local Handoff = GSL.Handoff
    if not Handoff then
        return nil
    end
    local key, name, traderId, each, stack = Handoff.ListingOf(screen)
    if not key then
        return nil
    end
    local list = Peek()
    local index = list and ShortlistUtils.IndexOf(list, key) or nil
    local entry = index and list[index] or nil
    -- A row that is one listing is marked only where it is the listing marked; a row of the
    -- Market stands for its item.
    if entry and screen.kind ~= "trade" and not ShortlistUtils.IsListing(entry, traderId, each, stack) then
        entry = nil
    end
    return entry, key, name, traderId, each, stack
end

---The row under the table's cursor marked, or its mark taken off.
---@param screen table
function Shortlist.Toggle(screen)
    local entry, key, name, traderId, each, stack = MarkOf(screen)
    if not key then
        return
    end
    if entry then
        Remove(entry, "from its row")
    else
        local list = List()
        local marked = { key = key, name = tostring(name or ""), trader = traderId, guild = tostring(GSL.Finder.TraderName(traderId)), each = each, stack = stack, at = GetTimeStamp() }
        local dropped = ShortlistUtils.Add(list, marked, ShortlistUtils.MAX)
        GSL.Count("shortlistMarks")
        GSL.Log("shortlist: marked: %s at %s (%s); %d marked%s", ShortlistUtils.Words(marked), marked.guild, tostring(traderId), #list,
            dropped > 0 and GSL.Fmt(", the %d oldest let go (the list holds %d)", dropped, ShortlistUtils.MAX) or "")
        Alert(GSL.Fmt("shortlisted: %s at %s. It is searched for when you open that trader.", ShortlistUtils.Words(marked), Shortlist.Place(marked)))
    end
    RedrawTable()
end

---A row's name as the Market draws it: with the mark before it where the row is marked.
---(TableActions asks at every row drawn: a string is made only for a marked row.)
---@param kind string the view
---@param entry table the row's entry
---@return string
function Shortlist.RowName(kind, entry)
    local list = Peek()
    if not list or #list == 0 or not entry.key then
        return entry.name
    end
    local index = ShortlistUtils.IndexOf(list, entry.key)
    if not index then
        return entry.name
    end
    if kind ~= "trade" then
        local row = entry.row
        local stack = type(row) == "table" and math.max(1, tonumber(row.stack) or 1) or nil
        if not (stack and tonumber(row.price) and ShortlistUtils.IsListing(list[index], row.trader, row.price / stack, stack)) then
            return entry.name
        end
    end
    return ShortlistUtils.MARK .. tostring(entry.name)
end

-- ---------------------------------------------------------------- the list itself, in a dialog

---The dialog's lines: what the first button does to the row the table's cursor is on, then the marked.
local function DialogRows()
    local rows, now = {}, GetTimeStamp()
    local list = Peek()
    local marked, key, name, traderId, each, stack = nil, nil, nil, nil, nil, nil
    if dialogScreen then
        marked, key, name, traderId, each, stack = MarkOf(dialogScreen)
    end
    if key then
        local words = marked and GSL.Fmt("Take off the shortlist: %s", ShortlistUtils.Words(marked))
            or GSL.Fmt("Mark to buy later: %s, at %s", HandoffUtils.ListingWords(name, stack, each), tostring(GSL.Finder.TraderLabel(traderId)))
        rows[#rows + 1] = { template = "ZO_GamepadMenuEntryTemplate", header = "The row under the cursor", templateData = { text = words, setup = ZO_SharedGamepadEntry_OnSetup, shortlistAction = true } }
    end
    local first = #rows + 1
    for index = list and #list or 0, 1, -1 do       -- the newest first
        local entry = list[index]
        rows[#rows + 1] = { template = "ZO_GamepadMenuEntryTemplate", header = #rows + 1 == first and GSL.Fmt("Marked to buy later (%d of %d)", #list, ShortlistUtils.MAX) or nil,
            templateData = { text = ShortlistUtils.Line(entry, Shortlist.Place(entry), now), setup = ZO_SharedGamepadEntry_OnSetup, shortlistEntry = entry } }
    end
    if #rows == 0 then
        rows[1] = { template = "ZO_GamepadMenuEntryTemplate", templateData = { text = "Nothing is marked", setup = ZO_SharedGamepadEntry_OnSetup } }
    end
    return rows
end

---@return boolean the dialog can be shown
function Shortlist.DialogReady()
    return type(rawget(_G, "ESO_Dialogs")) == "table" and ESO_Dialogs[Shortlist.DIALOG] ~= nil and rawget(_G, "ZO_Dialogs_ShowGamepadDialog") ~= nil
end

---Show the shortlist: what to do with the row under the cursor, then only the marked, the newest first.
---@param screen table|nil the table it is opened from
function Shortlist.Show(screen)
    if not Shortlist.DialogReady() then
        GSL.Log("shortlist: its list cannot be shown: the game's dialogs are not there")
        return false
    end
    local info = ESO_Dialogs[Shortlist.DIALOG]
    dialogScreen = screen
    info.parametricList = DialogRows()
    shownDialog = nil
    local count = Shortlist.Count()
    ZO_Dialogs_ShowGamepadDialog(Shortlist.DIALOG, nil, { mainTextParams = { GSL.Fmt("%d listing(s) marked to buy later. Each is searched for when you open its trader.", count) } })
    GSL.Count("shortlistShown")
    GSL.Log("shortlist: its list %s: %d marked", shownDialog and "is up" or "did NOT show", count)
    return shownDialog ~= nil
end

---The dialog's first button: on its first line the row under the cursor is marked or unmarked
---and the dialog closes; on a marked listing's line that one is taken off and the list stays.
local function TakeOff(dialog)
    local data = dialog and dialog.entryList and dialog.entryList:GetTargetData() or nil
    if data and data.shortlistAction and dialogScreen then
        Shortlist.Toggle(dialogScreen)
        ZO_Dialogs_ReleaseDialogOnButtonPress(Shortlist.DIALOG)
        return
    end
    local entry = data and data.shortlistEntry or nil
    if not entry then
        return
    end
    Remove(entry, "in the list")
    ESO_Dialogs[Shortlist.DIALOG].parametricList = DialogRows()
    if shownDialog == dialog and dialog.setupFunc then
        dialog:setupFunc()
    end
end

-- ---------------------------------------------------------------- at a trader

---@return integer|nil guildId the guild whose store is open
local function Here()
    local guildId = GSL.Scan.TraderGuild()
    return guildId
end

local function Turning()
    return GSL.Scan.IsScanning() or GSL.Deals.IsTurning()
end

---The trader's results' buttons asked again (the next button's name and showing).
local function RefreshNext()
    local results = rawget(_G, "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS")
    if nextAdded and type(results) == "table" and results.keybindStripDescriptor and KEYBIND_STRIP.HasKeybindButtonGroup
        and KEYBIND_STRIP:HasKeybindButtonGroup(results.keybindStripDescriptor) then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(results.keybindStripDescriptor)
    end
end

local OnShown, OnEnd

---Search the trader open for one marked listing.
---@param entry table
---@param how string for the log
---@return boolean begun
local function Search(entry, how)
    local Handoff = GSL.Handoff
    visit.tried[entry] = true
    visit.current = entry
    local more = ShortlistUtils.At(Peek() or {}, visit.guildId, visit.tried)
    local begun, why = Handoff.Begin({ key = entry.key, name = entry.name, each = entry.each, stack = entry.stack, traderId = entry.trader }, "shortlist", OnEnd, OnShown)
    if not begun then
        visit.tried[entry] = nil
        visit.current = nil
        GSL.Log("shortlist: %s: not searched for: %s", how, tostring(why))
        return false
    end
    GSL.Count("shortlistSearches")
    GSL.Log("shortlist: %s: searching %s (%s) for %s; %d more marked here", how, tostring(entry.guild), tostring(entry.trader), ShortlistUtils.Words(entry), more)
    Alert(GSL.Fmt("shortlist: looking for %s here%s", ShortlistUtils.Words(entry), more > 0 and GSL.Fmt("; %d more marked at this trader.", more) or "."))
    return true
end

---The handoff's results are up.
OnShown = function(shown)
    local entry = visit and visit.current or nil
    if not entry then
        return
    end
    local more = ShortlistUtils.At(Peek() or {}, visit.guildId, visit.tried)
    local next = more > 0 and GSL.Fmt(" D-pad Right: the next of %d more marked here.", more) or ""
    if shown.found then
        GSL.Log("shortlist: found: %s; %d more marked here", ShortlistUtils.Words(entry), more)
        Alert(GSL.Fmt("shortlist: %s: the cursor is on it.%s", ShortlistUtils.Words(entry), next))
    elseif shown.gone then
        Remove(entry, "no longer listed at its trader")
        Alert(GSL.Fmt("shortlist: %s Taken off the shortlist.%s", tostring(shown.verdict), next))
    else
        GSL.Log("shortlist: not found, and not known to be gone: %s", tostring(shown.verdict))
        Alert(GSL.Fmt("shortlist: %s It stays on the shortlist.%s", tostring(shown.verdict), next))
    end
    RefreshNext()
end

---The handoff ended.
OnEnd = function(outcome, ended, said)
    local entry = visit and visit.current or nil
    if visit then
        visit.current = nil
    end
    if entry and ended.gone and ended.phase ~= "shown" then
        -- The search brought nothing at all: the listing is gone.
        Remove(entry, "no longer listed at its trader")
        Alert(GSL.Fmt("shortlist: %s Taken off the shortlist.", tostring(said or "it is no longer listed here.")))
    elseif entry and said then
        Alert("shortlist: " .. said)
    end
    GSL.Log("shortlist: the search ended: %s", tostring(outcome))
    RefreshNext()
end

---A second after a trader's screen is up: the first of the listings marked here is searched for.
Shortlist.AtTrader = GSL.Guard("ShortlistAtTrader", function()
    local list = Peek()
    local guildId = Here()
    if not (list and #list > 0 and guildId) or (visit and visit.guildId == guildId and visit.tries == nil) then
        return
    end
    local count, first = ShortlistUtils.At(list, guildId, nil)
    if not visit or visit.guildId ~= guildId then
        visit = { guildId = guildId, tried = {}, tries = 0 }
        GSL.Log("shortlist: at %s (%s): %d of the %d marked are listed here", tostring(GSL.Finder.TraderName(guildId)), tostring(guildId), count, #list)
    end
    if count == 0 then
        visit.tries = nil
        return
    end
    local Handoff, Table = GSL.Handoff, GSL.Table
    local scene, trader = rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE"), rawget(_G, "TRADING_HOUSE_GAMEPAD")
    local browse = rawget(_G, "ZO_TRADING_HOUSE_MODE_BROWSE")
    local why = nil
    if not (Handoff and Handoff.Ready()) then
        why = "the handoff to a trader's search is not there"
    elseif Turning() then
        why = "a scan or a turning of the trader's pages is under way"
    elseif GSL.Search and GSL.Search.Filtered(guildId) then
        -- The player was quicker: a search of his own, with filters set, is on the trader's
        -- screen. (A search of the whole store is not taken for his: one lands as a trader
        -- opens on the user's console with nothing pressed, his log of 2026-12-06, and with any
        -- search counted the shortlist would never search there. Review-faults.md, finding 3.
        -- One still out is waited for by the handoff, which asks the trader before it sends.)
        why = "a search of your own, with filters set, is on the trader's screen"
    elseif Table.IsOverTrader() then
        why = "the Market is up over the trader"
    elseif Handoff.Phase() then
        why = "a search of the handoff's is under way"
    elseif type(trader) == "table" and type(trader.GetCurrentMode) == "function" and browse ~= nil and trader:GetCurrentMode() ~= browse then
        why = "the trader's screen is not on its Browse tab"
    elseif not (type(scene) == "table" and scene:IsShowing() and SCENE_MANAGER:GetCurrentScene() == scene) then
        -- Not up yet: looked at again, a few times.
        visit.tries = visit.tries + 1
        if visit.tries < OPEN_TRIES then
            zo_callLater(Shortlist.AtTrader, OPEN_MS)
            return
        end
        why = "the trader's screen did not come up"
    end
    visit.tries = nil       -- once an opening
    if why then
        GSL.Log("shortlist: not searched for by itself: %s; D-pad Right on the trader's results searches for the first", why)
        RefreshNext()
        return
    end
    Search(first, "the trader opened")
end)

---@return boolean the next button shows on the trader's results
local function HasNext()
    if not visit or visit.guildId ~= Here() or Turning() then
        return false
    end
    local phase = GSL.Handoff and GSL.Handoff.Phase() or nil
    if phase == "waiting" or phase == "searching" then
        return false
    end
    local list = Peek()
    return list ~= nil and (ShortlistUtils.At(list, visit.guildId, visit.tried)) > 0
end

local function NextName()
    local count = visit and ShortlistUtils.At(Peek() or NONE, visit.guildId, visit.tried) or 0
    if count ~= nextCount then
        nextCount, nextName = count, GSL.Fmt("Shortlist: Next (%d)", count)
    end
    return nextName
end

---The next button, pressed: the handoff under way is let go and the next marked here searched for.
local function Next()
    if not HasNext() then
        return
    end
    local _count, entry = ShortlistUtils.At(Peek(), visit.guildId, visit.tried)
    if GSL.Handoff.Phase() then
        visit.current = nil
        GSL.Handoff.Drop("the shortlist moves to its next")
    end
    Search(entry, "the next, on the player's press")
    RefreshNext()
end

---The scan's own word of a purchase at the trader open (Scan.Bought: the item, the stack, the
---price, the guild): where it is the listing marked, the mark goes.
local function OnScan(event, data)
    local list = Peek()
    if event ~= "bought" or not list or type(data) ~= "table" or not (tonumber(data.stack) and tonumber(data.price)) then
        return
    end
    local index = ShortlistUtils.IndexOf(list, data.key)
    local entry = index and list[index] or nil
    if not (entry and ShortlistUtils.IsListing(entry, data.guildId, data.price / math.max(1, data.stack), data.stack)) then
        return
    end
    Remove(entry, "bought")
    Alert(GSL.Fmt("shortlist: %s bought: taken off the shortlist.", ShortlistUtils.Words(entry)))
    RefreshNext()
    RedrawTable()
end

-- ---------------------------------------------------------------- the buttons

---@return boolean the shortlist's button shows: a row that is a listing to mark, or anything marked to list
local function CanShow(screen)
    if GSL.Table.IsAside() or not Shortlist.DialogReady() then
        return false
    end
    local _entry, key = MarkOf(screen)
    return key ~= nil or Shortlist.Count() > 0
end

local function ListName()
    local count = Shortlist.Count()
    if count ~= listCount then
        listCount, listName = count, count > 0 and GSL.Fmt("Shortlist (%d)", count) or "Shortlist"
    end
    return listName
end

---The buttons the shortlist has on a row of the table (TableActions puts them among the rows').
---Made once a screen; asked at every move of the cursor, they make no table and no closure.
---@param screen table
---@return table[] descriptors
function Shortlist.RowButtons(screen)
    return {
        {
            name = ListName,
            keybind = Shortlist.LIST_KEYBIND,
            -- After the face buttons and the sticks, before the shoulders (the strip has no place of its own for a D-pad button: zo_keybindstrip.lua:1010-1045).
            gamepadOrder = 8.5,
            visible = function()
                local ok, shown = pcall(CanShow, screen)
                return ok and shown == true
            end,
            callback = GSL.Guard("ShortlistShow", function() Shortlist.Show(screen) end),
        },
    }
end

---@return table|nil the trader's visit as held (tests)
function Shortlist.Visit()
    return visit
end

---The dialog, the trader's opening and closing, the next button. Once, when the add-on is set up.
function Shortlist.Initialize()
    local getWorldName = rawget(_G, "GetWorldName")
    worldName = type(getWorldName) == "function" and tostring(getWorldName()) or "?"
    if rawget(_G, "ZO_Dialogs_RegisterCustomDialog") and rawget(_G, "GAMEPAD_DIALOGS") then
        ZO_Dialogs_RegisterCustomDialog(Shortlist.DIALOG, {
            canQueue = true,
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
            setup = function(dialog)
                shownDialog = dialog
                dialog:setupFunc()
            end,
            title = { text = "Shortlist" },
            mainText = { text = "<<1>>" },
            parametricList = {},
            blockDialogReleaseOnPress = true,
            buttons = {
                { keybind = "DIALOG_PRIMARY",
                  text = function(dialog)
                      local data = dialog and dialog.entryList and dialog.entryList:GetTargetData() or nil
                      return (data and data.shortlistAction) and "Select" or "Take Off"
                  end,
                  visible = function(dialog)
                      local data = dialog and dialog.entryList and dialog.entryList:GetTargetData() or nil
                      return data ~= nil and (data.shortlistEntry ~= nil or data.shortlistAction == true)
                  end,
                  callback = GSL.Guard("ShortlistTakeOff", TakeOff) },
                { keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_CLOSE or SI_DIALOG_CANCEL, callback = function() ZO_Dialogs_ReleaseDialogOnButtonPress(Shortlist.DIALOG) end },
            },
            finishedCallback = function()
                shownDialog, dialogScreen = nil, nil
                ESO_Dialogs[Shortlist.DIALOG].parametricList = {}       -- its rows are let go with it
                RedrawTable()
            end,
        })
    else
        GSL.Log("shortlist: its list has no dialog: the game's dialogs are not there")
    end
    -- At a trader: a second after its screen is up; the visit ends with the trader.
    local scene, search = rawget(_G, "TRADING_HOUSE_GAMEPAD_SCENE"), rawget(_G, "TRADING_HOUSE_SEARCH")
    if not (GSL.Handoff and type(scene) == "table" and type(scene.RegisterCallback) == "function" and type(search) == "table" and type(search.RegisterCallback) == "function"
        and type(rawget(_G, "zo_callLater")) == "function" and rawget(_G, "EVENT_CLOSE_TRADING_HOUSE")) then
        GSL.Log("shortlist: a trader is not searched by itself: the handoff, the trader's scene or its search is not there")
        return false
    end
    scene:RegisterCallback("StateChange", GSL.Guard("ShortlistScene", function(_oldState, newState)
        if newState == SCENE_SHOWN and Shortlist.Count() > 0 and not (visit and visit.tries == nil) then
            zo_callLater(Shortlist.AtTrader, OPEN_MS)
        end
    end))
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Shortlist", EVENT_CLOSE_TRADING_HOUSE, GSL.Guard("ShortlistClose", function()
        if visit then
            GSL.Log("shortlist: the trader was left: %d marked", Shortlist.Count())
        end
        visit = nil
    end))
    GSL.Scan.Listen(GSL.Guard("ShortlistScan", OnScan))
    local added = GSL.Deals.AddButtons({
        { name = NextName, keybind = Shortlist.NEXT_KEYBIND, alignment = KEYBIND_STRIP_ALIGN_LEFT, visible = HasNext, callback = GSL.Guard("ShortlistNext", Next) },
    })
    nextAdded = added ~= nil and #added > 0
    -- (Through 0.37.3 a line at every load said the shortlist was set up; now only where its button is not: the lean pass, 2026-12-07.)
    if not nextAdded then
        GSL.Log("shortlist: its next button at a trader (%s) was not added (taken already, or the results are not hooked)", Shortlist.NEXT_KEYBIND)
    end
    return true
end

GSL.Shortlist = Shortlist
