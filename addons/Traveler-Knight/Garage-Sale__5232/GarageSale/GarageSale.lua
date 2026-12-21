-- Garage Sale v0.6.2 (prototype)
-- Right-click a backpack item -> "Mark for Garage Sale". This marks the ITEM
-- (same item id and quality), not just that stack, so every current and future
-- stack of it counts until you unmark it. Marks persist across sessions.
-- At a guild trader, click "Post Marked Items" (or type /garagesale) to post
-- every marked, unbound, unlocked item in your backpack at a price based on
-- TTC / Master Merchant data.
--
-- Listing size (stack splitting): each stack is posted whole, or split into
-- smaller listings first. The setting is inherited: the item's own setting,
-- else its item type's default, else the global default. Edit them in the
-- marked-items window (/garagesale marks).
--
-- /garagesale preview shows what would be posted without posting anything.

GarageSale = GarageSale or {}
local GS = GarageSale

GS.name = "GarageSale"
GS.VERSION = "0.6.3"
GS.SV_NAME = "GarageSale_SavedVars"
GS.SV_VERSION = 1   -- ZO_SavedVars wipes data if this changes; use sv.schema instead

-- Saved data layout:
--   sv.marked[itemKey] = {
--       link = itemLink,        -- so we can show the item in chat / the window
--       itemType = ITEMTYPE_*,  -- cached from the link
--       enabled = true,         -- false = paused (stays marked, isn't posted)
--       adjustPct = 0,          -- per-item price adjustment in percent
--       splitSize = nil,        -- nil = inherit; 0 = whole stack; N = up to N units per listing
--   }
--   sv.rules = {
--       global = { splitSize = 0 },
--       types  = { [itemType] = { splitSize = N } },   -- only types with a setting
--   }
GS.defaults = {
    logLevel = "info",
    marked = {},
    invButtonX = -150,  -- inventory button offset from the inventory's bottom right
    invButtonY = 35,
}

-------------------------------------------------------------------------------
-- Settings (edit these)
-------------------------------------------------------------------------------
-- If no trading house response arrives within this many ms, move on anyway.
GS.POST_TIMEOUT_MS = 4000

-- Delay between one post (or split) finishing and the next step starting.
GS.POST_GAP_MS = 500

-- How long to wait for a split stack to show up in the backpack.
GS.SPLIT_TIMEOUT_MS = 3000

-- Safety valve: never turn one stack into more than this many listings.
-- (If the listing size would exceed it, the listing size is raised to fit.)
GS.MAX_LISTINGS_PER_STACK = 20

-- The listing sizes the window cycles through. 0 = whole stack.
GS.SPLIT_OPTIONS = { 0, 1, 2, 5, 10, 25 }

-------------------------------------------------------------------------------
-- State
-------------------------------------------------------------------------------
GS.sv = nil               -- saved variables, set in OnAddOnLoaded
GS.logLevel = "info"
GS.queue = {}             -- marked stacks waiting to be processed
GS.current = nil          -- the stack being processed right now
GS.posting = false
GS.waiting = nil          -- post we're waiting on a trading house response for
GS.splitWaiting = nil     -- split we're waiting on an inventory update for
GS.tradingHouseOpen = false
GS.posted = 0             -- listings created this run
GS.failed = 0             -- listings/stacks that failed or were skipped this run
GS.startupErrors = {}

-------------------------------------------------------------------------------
-- Logging
--   error: something is broken
--   warn:  an item was skipped or failed
--   info:  normal activity (marking, posting, summaries)   <- default
--   debug: low-level detail (menu hooks, raw trading house events)
-- Change with /garagesale log <level>.
-------------------------------------------------------------------------------
local LEVELS = { error = 1, warn = 2, info = 3, debug = 4 }
local TAGS = { error = "ERROR: ", warn = "WARN: ", info = "", debug = "DEBUG: " }

local function Log(level, fmt, ...)
    if LEVELS[level] > (LEVELS[GS.logLevel] or LEVELS.info) then return end
    d(string.format("[Garage Sale] " .. TAGS[level] .. fmt, ...))
end
GS.Log = Log

local function Error(fmt, ...) Log("error", fmt, ...) end
local function Warn(fmt, ...)  Log("warn", fmt, ...) end
local function Info(fmt, ...)  Log("info", fmt, ...) end
local function Debug(fmt, ...) Log("debug", fmt, ...) end

-- Direct replies to slash commands always print, whatever the log level.
local function Say(fmt, ...)
    d(string.format("[Garage Sale] " .. fmt, ...))
end

-------------------------------------------------------------------------------
-- Item identity
-- A mark applies to an "item key" = item id + quality. Level, stack size and
-- instance data are ignored, so future drops of the same item match too. To
-- be stricter or looser, change ItemKey (e.g. drop quality, or add the
-- internal level from the link).
-------------------------------------------------------------------------------
function GS.ItemQuality(itemLink)
    return GetItemLinkDisplayQuality(itemLink)
end

local function ItemKey(itemLink)
    if not itemLink or itemLink == "" then return nil end
    local id = GetItemLinkItemId(itemLink)
    if not id or id == 0 then return nil end
    return string.format("%d:%d", id, GS.ItemQuality(itemLink))
end

-- Item key of whatever is in a slot (nil for empty slots).
local function GetKey(bag, slot)
    local _, stack = GetItemInfo(bag, slot)
    if not stack or stack <= 0 then return nil end
    return ItemKey(GetItemLink(bag, slot))
end
GS.GetKey = GetKey

-- The mark rule for whatever is in a slot, or nil if its item isn't marked.
function GS.GetRule(bag, slot)
    local key = GetKey(bag, slot)
    return key and GS.sv.marked[key] or nil
end

-- Redraw the Garage Sale window if it's open.
function GS.RefreshWindow()
    if GS.UI and GS.UI.window and not GS.UI.window:IsHidden() then
        GS.UI.Refresh()
    end
end

-- Why a slot can't be posted (nil if it can).
local function SkipReason(bag, slot)
    if IsItemBound(bag, slot) then return "bound" end
    if IsItemPlayerLocked and IsItemPlayerLocked(bag, slot) then return "locked" end
    if IsItemStolen and IsItemStolen(bag, slot) then return "stolen" end
    return nil
end

-------------------------------------------------------------------------------
-- Listing size rules (item -> type -> global)
-------------------------------------------------------------------------------
-- Item type of a marked item (cached on the mark).
function GS.ItemTypeOf(rule)
    if not rule.itemType then
        rule.itemType = GetItemLinkItemType(rule.link)
    end
    return rule.itemType
end

-- Effective listing size for a mark and where it came from.
-- Returns size (0 = whole stack, N = up to N units per listing), source
-- ("item", "type" or "global").
function GS.EffectiveSplit(rule)
    if rule.splitSize ~= nil then
        return rule.splitSize, "item"
    end
    local typeRule = GS.sv.rules.types[GS.ItemTypeOf(rule)]
    if typeRule and typeRule.splitSize ~= nil then
        return typeRule.splitSize, "type"
    end
    return GS.sv.rules.global.splitSize or 0, "global"
end

-- How a stack of `stack` units gets listed under a listing size.
-- Returns units per listing, number of listings.
function GS.PlanListing(stack, splitSize)
    if not splitSize or splitSize <= 0 or stack <= splitSize then
        return stack, 1
    end
    local count = math.ceil(stack / splitSize)
    if count > GS.MAX_LISTINGS_PER_STACK then
        splitSize = math.ceil(stack / GS.MAX_LISTINGS_PER_STACK)
        count = math.ceil(stack / splitSize)
    end
    return splitSize, count
end

-------------------------------------------------------------------------------
-- Saved variable migration
-- schema 1 -> 2: marks were [key] = itemLink, now [key] = { link, enabled, adjustPct }
-- schema 2 -> 3: adds sv.rules with the global and per-type listing sizes
-- schema 3 -> 4: master writs default to Single; inventory button default moved
-------------------------------------------------------------------------------
local function DeepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = DeepCopy(v) end
    return copy
end

-- Before 0.6.2 everything lived in one table shared by every server. Settings
-- are now kept per server (NA, EU, ...), so on first load copy the old table
-- into this server's table, once, if this server's table is still empty.
local function ImportLegacySavedVars(sv)
    if sv.legacyImported then return end
    sv.legacyImported = true
    if next(sv.marked) ~= nil then return end

    local legacy = ZO_SavedVars:NewAccountWide(GS.SV_NAME, GS.SV_VERSION, nil, {})
    if next(legacy.marked or {}) == nil then return end
    for _, field in ipairs({ "marked", "rules", "logLevel", "invButtonX", "invButtonY", "schema" }) do
        if legacy[field] ~= nil then
            sv[field] = DeepCopy(legacy[field])
        end
    end
end

local function MigrateSavedVars(sv)
    local schema = sv.schema or 1
    if schema < 2 then
        for key, value in pairs(sv.marked) do
            if type(value) == "string" then
                sv.marked[key] = { link = value, enabled = true, adjustPct = 0 }
            end
        end
        sv.schema = 2
    end
    if schema < 3 then
        sv.rules = sv.rules or {}
        sv.rules.global = sv.rules.global or { splitSize = 0 }
        sv.rules.types = sv.rules.types or {}
        -- Starting defaults: nobody wants motifs or recipes in bulk. Other types
        -- (style pages, etc.) show up in the window's Defaults tab once you mark
        -- one, and you can set them there.
        if ITEMTYPE_RACIAL_STYLE_MOTIF then
            sv.rules.types[ITEMTYPE_RACIAL_STYLE_MOTIF] = { splitSize = 1 }
        end
        if ITEMTYPE_RECIPE then
            sv.rules.types[ITEMTYPE_RECIPE] = { splitSize = 1 }
        end
        sv.schema = 3
    end
    if schema < 4 then
        -- Master writs are one-offs: list them singly unless you already chose.
        if ITEMTYPE_MASTER_WRIT and sv.rules.types[ITEMTYPE_MASTER_WRIT] == nil then
            sv.rules.types[ITEMTYPE_MASTER_WRIT] = { splitSize = 1 }
        end
        -- The inventory button's default position changed. Forget saved values
        -- that were just earlier defaults so the new default applies.
        local x, y = sv.invButtonX, sv.invButtonY
        if (x == -174 and y == -13) or (x == -24 and y == -48) then
            sv.invButtonX, sv.invButtonY = nil, nil
        end
        sv.schema = 4
    end
    -- Always make sure the tables exist (in case of hand-edited data).
    sv.rules = sv.rules or { global = { splitSize = 0 }, types = {} }
    sv.rules.global = sv.rules.global or { splitSize = 0 }
    sv.rules.types = sv.rules.types or {}
end

-------------------------------------------------------------------------------
-- Marking
-------------------------------------------------------------------------------
function GS.ToggleMark(bag, slot)
    local link = GetItemLink(bag, slot)
    local key = ItemKey(link)
    if not key then return end
    if GS.sv.marked[key] then
        GS.sv.marked[key] = nil
        Info("Unmarked %s (all stacks, including future ones)", link)
    else
        GS.sv.marked[key] = {
            link = link,
            itemType = GetItemLinkItemType(link),
            enabled = true,
            adjustPct = 0,
        }
        Info("Marked %s (all stacks, including future ones)", link)
    end
    if GS.RefreshInventoryMarkers then GS.RefreshInventoryMarkers() end
    GS.RefreshWindow()
end

-- Used by the marked-items window (works for items you no longer hold).
function GS.Unmark(key)
    local rule = GS.sv.marked[key]
    if not rule then return end
    GS.sv.marked[key] = nil
    Info("Unmarked %s", rule.link)
    if GS.RefreshInventoryMarkers then GS.RefreshInventoryMarkers() end
end

local function RegisterContextMenu()
    local getBagAndIndex = ZO_Inventory_GetBagAndIndex
    LibCustomMenu:RegisterContextMenu(function(inventorySlot, slotActions)
        -- pcall: this runs while the right-click menu is being built, so a bug here
        -- must not break the menu for every other addon.
        local ok, err = pcall(function()
            local bag, slot = getBagAndIndex(inventorySlot)
            Debug("menu hook fired: bag=%s slot=%s", tostring(bag), tostring(slot))
            if bag ~= BAG_BACKPACK or slot == nil then return end
            if IsItemBound(bag, slot) then -- bound items can't be sold
                Debug("item is bound, not offering mark")
                return
            end
            local key = GetKey(bag, slot)
            if not key then
                Debug("no item key for this slot")
                return
            end
            local label = GS.sv.marked[key] and "Unmark for Garage Sale" or "Mark for Garage Sale"
            AddCustomMenuItem(label, function()
                GS.ToggleMark(bag, slot)
            end)
            Debug("added menu item: %s", label)
        end)
        if not ok then Error("menu hook error: %s", tostring(err)) end
    end, LibCustomMenu.CATEGORY_LATE)
end

-------------------------------------------------------------------------------
-- Backpack scanning, queue building and preview
-------------------------------------------------------------------------------
-- For the window: how much of each marked item you hold (postable stacks only).
-- Returns { [itemKey] = { stacks, units, maxStack } }
function GS.ScanBackpack()
    local held = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local key = GetKey(BAG_BACKPACK, slot)
        if key and GS.sv.marked[key] and not SkipReason(BAG_BACKPACK, slot) then
            local _, stack = GetItemInfo(BAG_BACKPACK, slot)
            local h = held[key]
            if not h then
                h = { stacks = 0, units = 0, maxStack = 0 }
                held[key] = h
            end
            h.stacks = h.stacks + 1
            h.units = h.units + stack
            h.maxStack = math.max(h.maxStack, stack)
        end
    end
    return held
end

local function BuildQueue()
    local queue = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local key = GetKey(BAG_BACKPACK, slot)
        local rule = key and GS.sv.marked[key]
        if rule then
            local link = GetItemLink(BAG_BACKPACK, slot)
            local reason = SkipReason(BAG_BACKPACK, slot)
            if reason then
                Debug("Skipping %s: %s", link, reason)
            elseif rule.enabled == false then
                Debug("Skipping %s: paused", link)
            else
                local _, stack = GetItemInfo(BAG_BACKPACK, slot)
                table.insert(queue, {
                    bag = BAG_BACKPACK,
                    slot = slot,
                    stack = stack,
                    key = key,
                    link = link,
                    rule = rule,
                    splitSize = (GS.EffectiveSplit(rule)),
                })
            end
        end
    end
    return queue
end

-- Shows what we would post for each marked stack, without posting anything.
function GS.Preview()
    local queue = BuildQueue()
    if #queue == 0 then
        Say("No marked items found in your backpack.")
        return
    end
    for _, e in ipairs(queue) do
        local size, count = GS.PlanListing(e.stack, e.splitSize)
        local price, info = GS.Pricing.Suggest(e.link, size, e.rule.adjustPct)
        if not price then
            Say("%s x%d -> would skip: %s", e.link, e.stack, info)
        elseif count == 1 then
            Say("%s x%d -> %dg [%s]", e.link, e.stack, price, info.summary)
        else
            Say("%s x%d -> %d listings of x%d at ~%dg each [%s]",
                e.link, e.stack, count, size, price, info.summary)
        end
    end
end

-------------------------------------------------------------------------------
-- Posting (with stack splitting)
--
-- For each marked stack:
--   * if its listing size is smaller than the stack, split one piece off into
--     an empty backpack slot, wait for the inventory update, post that piece,
--     and repeat until what's left fits in one listing;
--   * then post whatever is left in the original slot.
-- Everything is strictly one step at a time, because inventory updates arrive
-- asynchronously.
-------------------------------------------------------------------------------
local ProcessCurrent   -- forward declaration

local function Finish(reason)
    GS.posting = false
    GS.waiting = nil
    GS.splitWaiting = nil
    GS.current = nil
    GS.queue = {}
    Info("%s Listings posted: %d, failed/skipped: %d.", reason or "Done.", GS.posted, GS.failed)
    GS.RefreshWindow()
end

-- Move on to the next marked stack.
local function NextStack()
    GS.current = nil
    GS.PostNext()
end

-- Give up on the rest of the current stack (failures are counted by the caller).
local function AbandonCurrent(reason)
    local entry = GS.current
    if entry then
        Warn("Leaving the rest of %s unposted: %s", entry.link, reason)
    end
    NextStack()
end

-- Splitting a stack goes through a protected function.
local function MoveItem(sourceBag, sourceSlot, destBag, destSlot, count)
    if IsProtectedFunction and IsProtectedFunction("RequestMoveItem") then
        CallSecureProtected("RequestMoveItem", sourceBag, sourceSlot, destBag, destSlot, count)
    else
        RequestMoveItem(sourceBag, sourceSlot, destBag, destSlot, count)
    end
end

-- Post `count` units from a backpack slot. after(ok) runs once it's done.
local function PostSlot(slot, count, after)
    local entry = GS.current
    if not GS.tradingHouseOpen then
        Finish("Guild store closed.")
        return
    end

    local price, info = GS.Pricing.Suggest(entry.link, count, entry.rule.adjustPct)
    if not price then
        Warn("Skipping %s: %s", entry.link, info)
        GS.failed = GS.failed + 1
        after(false)
        return
    end

    local listed, max = GetTradingHouseListingCounts()
    if listed and max and listed >= max then
        Finish("Listing limit reached (" .. listed .. "/" .. max .. ").")
        return
    end

    Info("Posting %s x%d for %dg [%s]", entry.link, count, price, info.summary)
    local waiting = { entry = entry, slot = slot, count = count, after = after }
    GS.waiting = waiting
    SetPendingItemPost(BAG_BACKPACK, slot, count)
    RequestPostItemOnTradingHouse(BAG_BACKPACK, slot, count, price)

    -- Fallback in case the response event isn't what we expect.
    zo_callLater(function()
        if GS.waiting == waiting then
            Warn("No response for %s after %d ms, moving on.", entry.link, GS.POST_TIMEOUT_MS)
            GS.waiting = nil
            GS.failed = GS.failed + 1
            after(false)
        end
    end, GS.POST_TIMEOUT_MS)
end

-- A split-off piece has appeared in `dest`: post it, then carry on with the stack.
local function PostSplitPiece(dest, size)
    local entry = GS.current
    if not entry then return end
    if GetKey(BAG_BACKPACK, dest) ~= entry.key then
        GS.failed = GS.failed + 1
        AbandonCurrent("the split-off piece wasn't where expected")
        return
    end
    PostSlot(dest, size, function(ok)
        if ok then
            ProcessCurrent()
        else
            AbandonCurrent("a listing failed")
        end
    end)
end

ProcessCurrent = function()
    local entry = GS.current
    if not entry then return end
    if not GS.tradingHouseOpen then
        Finish("Guild store closed.")
        return
    end

    -- Re-read the source slot: it shrinks every time we split a piece off.
    if GetKey(entry.bag, entry.slot) ~= entry.key then
        NextStack() -- nothing left of it
        return
    end
    local _, stack = GetItemInfo(entry.bag, entry.slot)
    local size = entry.listSize

    if size and size > 0 and stack > size then
        -- Split `size` units off into an empty slot.
        local dest = FindFirstEmptySlotInBag(BAG_BACKPACK)
        if not dest then
            GS.failed = GS.failed + 1
            AbandonCurrent("no free backpack slot to split into")
            return
        end
        local wait = { dest = dest, size = size }
        GS.splitWaiting = wait
        Debug("splitting x%d off slot %d into slot %d", size, entry.slot, dest)
        MoveItem(entry.bag, entry.slot, BAG_BACKPACK, dest, size)

        -- Fallback if the inventory update event never shows up: look by hand.
        zo_callLater(function()
            if GS.splitWaiting ~= wait then return end
            GS.splitWaiting = nil
            local _, piece = GetItemInfo(BAG_BACKPACK, dest)
            if piece and piece >= size then
                PostSplitPiece(dest, size)
            else
                GS.failed = GS.failed + 1
                AbandonCurrent("the split didn't go through")
            end
        end, GS.SPLIT_TIMEOUT_MS)
    else
        -- Fits in one listing: post what's in the source slot.
        PostSlot(entry.slot, stack, function()
            NextStack()
        end)
    end
end

local function OnInventorySlotUpdate(_, bagId, slotId)
    local wait = GS.splitWaiting
    if not wait or slotId ~= wait.dest then return end
    local _, stack = GetItemInfo(BAG_BACKPACK, slotId)
    if not stack or stack < wait.size then return end
    GS.splitWaiting = nil
    zo_callLater(function() PostSplitPiece(wait.dest, wait.size) end, GS.POST_GAP_MS)
end

function GS.PostNext()
    if not GS.posting then return end
    if not GS.tradingHouseOpen then
        Finish("Guild store closed.")
        return
    end

    local entry = table.remove(GS.queue, 1)
    if not entry then
        Finish("Done.")
        return
    end

    -- Make sure the item is still where we think it is.
    if GetKey(entry.bag, entry.slot) ~= entry.key then
        Warn("Skipping %s (moved or gone).", entry.link)
        GS.failed = GS.failed + 1
        return GS.PostNext()
    end

    -- Decide the listing size and check we can price it BEFORE splitting
    -- anything, so we never split an item we then can't list.
    local size, count = GS.PlanListing(entry.stack, entry.splitSize)
    local price, info = GS.Pricing.Suggest(entry.link, size, entry.rule.adjustPct)
    if not price then
        Warn("Skipping %s: %s", entry.link, info)
        GS.failed = GS.failed + 1
        return GS.PostNext()
    end

    if count > 1 then
        if entry.splitSize and entry.splitSize > 0 and size > entry.splitSize then
            Info("%s x%d: capped at %d listings, so using x%d per listing.",
                entry.link, entry.stack, GS.MAX_LISTINGS_PER_STACK, size)
        else
            Info("Splitting %s x%d into %d listings of up to x%d.", entry.link, entry.stack, count, size)
        end
    end

    entry.listSize = size
    GS.current = entry
    ProcessCurrent()
end

local function OnTradingHouseResponse(_, responseType, result)
    Debug("response: type=%s result=%s", tostring(responseType), tostring(result))
    local waiting = GS.waiting
    if not waiting then return end
    if responseType ~= TRADING_HOUSE_RESULT_POST_PENDING then return end

    GS.waiting = nil
    local ok = (result == TRADING_HOUSE_RESULT_SUCCESS)
    if ok then
        -- The mark stays: it's about the item, not this particular stack.
        GS.posted = GS.posted + 1
        Info("Posted %s x%d", waiting.entry.link, waiting.count)
    else
        GS.failed = GS.failed + 1
        Warn("Failed to post %s (result %s)", waiting.entry.link, tostring(result))
    end
    zo_callLater(function() waiting.after(ok) end, GS.POST_GAP_MS)
end

function GS.PostAllMarked()
    if not GS.tradingHouseOpen then
        Say("Open a guild store first.")
        return
    end
    if GS.posting then
        Say("Already posting.")
        return
    end
    GS.queue = BuildQueue()
    if #GS.queue == 0 then
        Say("No marked items found in your backpack.")
        return
    end
    GS.posting = true
    GS.posted = 0
    GS.failed = 0
    GS.current = nil
    Info("Processing %d marked stack(s)...", #GS.queue)
    GS.PostNext()
end

-------------------------------------------------------------------------------
-- Guild store buttons (the Post button's placement worked in testing)
-------------------------------------------------------------------------------
local function CreateButtons()
    if not ZO_TradingHouse then return end

    local post = WINDOW_MANAGER:CreateControlFromVirtual("GarageSaleButton", ZO_TradingHouse, "ZO_DefaultButton")
    post:SetDimensions(180, 28)
    post:SetAnchor(BOTTOMRIGHT, ZO_TradingHouse, BOTTOMRIGHT, -20, -10)
    post:SetText("Post Marked Items")
    post:SetHandler("OnClicked", function() GS.PostAllMarked() end)

    local marks = WINDOW_MANAGER:CreateControlFromVirtual("GarageSaleMarksButton", ZO_TradingHouse, "ZO_DefaultButton")
    marks:SetDimensions(130, 28)
    marks:SetAnchor(RIGHT, post, LEFT, -8, 0)
    marks:SetText("Marked Items")
    marks:SetHandler("OnClicked", function()
        if GS.UI and GS.UI.Toggle then GS.UI.Toggle() end
    end)
end

-------------------------------------------------------------------------------
-- Slash command
--   /garagesale                 post all marked items (at a guild store)
--   /garagesale marks           open the marked-items window
--   /garagesale preview         show what would be posted, without posting
--   /garagesale list            list marked items in chat
--   /garagesale clear           remove ALL marks (asks to confirm)
--   /garagesale log [level]     show or set log level: error|warn|info|debug
--   /garagesale invbutton x y   move the inventory button
-------------------------------------------------------------------------------
local function CountMarked()
    local n = 0
    for _ in pairs(GS.sv.marked) do n = n + 1 end
    return n
end

SLASH_COMMANDS["/garagesale"] = function(arg)
    local cmd, rest = string.match((arg or ""):lower(), "^(%S*)%s*(.-)$")
    if cmd == "" then
        GS.PostAllMarked()
    elseif cmd == "marks" or cmd == "window" then
        if GS.UI and GS.UI.Toggle then
            GS.UI.Toggle()
        else
            Say("The marked-items window isn't available (GarageSaleUI.lua missing?).")
        end
    elseif cmd == "preview" then
        GS.Preview()
    elseif cmd == "list" then
        local held = GS.ScanBackpack()
        Say("%d marked item(s):", CountMarked())
        for key, rule in pairs(GS.sv.marked) do
            local h = held[key]
            Say("  %s (%d stack(s) in backpack)%s", rule.link, h and h.stacks or 0,
                rule.enabled == false and " [paused]" or "")
        end
    elseif cmd == "clear" then
        if rest == "confirm" then
            local n = CountMarked()
            GS.sv.marked = {}
            Say("Removed %d marked item(s).", n)
        else
            Say("This removes all %d marked item(s). Type /garagesale clear confirm to proceed.", CountMarked())
        end
    elseif cmd == "log" then
        if LEVELS[rest] then
            GS.logLevel = rest
            GS.sv.logLevel = rest
            Say("Log level set to %s.", rest)
        else
            Say("Log level is %s. Usage: /garagesale log [error|warn|info|debug]", GS.logLevel)
        end
    elseif cmd == "invbutton" then
        local x, y = string.match(rest, "^(-?%d+)%s+(-?%d+)$")
        if x then
            GS.sv.invButtonX, GS.sv.invButtonY = tonumber(x), tonumber(y)
            if GS.Inventory and GS.Inventory.ApplyButtonAnchor then
                GS.Inventory.ApplyButtonAnchor()
            end
            Say("Inventory button moved to offset %d, %d from the inventory's bottom right.", tonumber(x), tonumber(y))
        else
            Say("Usage: /garagesale invbutton <x> <y> (offset from the inventory's bottom right; now %d, %d)",
                GS.sv.invButtonX or -150, GS.sv.invButtonY or 35)
        end
    else
        Say("Usage: /garagesale [marks|preview|list|clear|log|invbutton]")
    end
end

-------------------------------------------------------------------------------
-- Init
-------------------------------------------------------------------------------
local function OnAddOnLoaded(_, addonName)
    if addonName ~= GS.name then return end
    EVENT_MANAGER:UnregisterForEvent(GS.name, EVENT_ADD_ON_LOADED)

    -- Account-wide (shared by all your characters), but kept separately per
    -- server, since the same @name can be a different person on NA and EU.
    GS.sv = ZO_SavedVars:NewAccountWide(GS.SV_NAME, GS.SV_VERSION, nil, GS.defaults, GetWorldName())
    GS.sv.marked = GS.sv.marked or {}
    ImportLegacySavedVars(GS.sv)
    MigrateSavedVars(GS.sv)
    GS.logLevel = LEVELS[GS.sv.logLevel] and GS.sv.logLevel or "info"

    -- The pcalls below keep one failing piece from stopping the rest of the addon
    -- from loading; problems are reported at login.
    if LibCustomMenu then
        local ok, err = pcall(RegisterContextMenu)
        if not ok then
            table.insert(GS.startupErrors, "context menu registration failed: " .. tostring(err))
        end
    else
        table.insert(GS.startupErrors, "LibCustomMenu not found (install/enable it)")
    end

    local okB, errB = pcall(CreateButtons)
    if not okB then
        table.insert(GS.startupErrors, "guild store buttons failed: " .. tostring(errB))
    end

    if GS.Inventory and GS.Inventory.Init then
        local okI, problems = pcall(GS.Inventory.Init)
        if not okI then
            table.insert(GS.startupErrors, "inventory integration failed: " .. tostring(problems))
        else
            for _, problem in ipairs(problems) do
                table.insert(GS.startupErrors, problem)
            end
        end
    end

    -- Chat isn't ready during addon load, so report once the player is active.
    EVENT_MANAGER:RegisterForEvent(GS.name .. "_active", EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(GS.name .. "_active", EVENT_PLAYER_ACTIVATED)
        local sources = {}
        if TamrielTradeCentrePrice then table.insert(sources, "TTC") end
        if MasterMerchant then table.insert(sources, "MM") end
        Info("v%s loaded; %d item(s) marked; price sources: %s", GS.VERSION, CountMarked(),
            #sources > 0 and table.concat(sources, ", ") or "NONE (install TTC or Master Merchant)")
        for _, msg in ipairs(GS.startupErrors) do Error("%s", msg) end
        if #sources == 0 then Warn("no price source found, nothing can be priced") end
    end)

    EVENT_MANAGER:RegisterForEvent(GS.name, EVENT_OPEN_TRADING_HOUSE, function()
        GS.tradingHouseOpen = true
    end)
    EVENT_MANAGER:RegisterForEvent(GS.name .. "_close", EVENT_CLOSE_TRADING_HOUSE, function()
        GS.tradingHouseOpen = false
        if GS.UI and GS.UI.Hide then GS.UI.Hide() end
    end)
    EVENT_MANAGER:RegisterForEvent(GS.name .. "_resp", EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, OnTradingHouseResponse)
    EVENT_MANAGER:RegisterForEvent(GS.name .. "_inv", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnInventorySlotUpdate)
    EVENT_MANAGER:AddFilterForEvent(GS.name .. "_inv", EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
end

EVENT_MANAGER:RegisterForEvent(GS.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
