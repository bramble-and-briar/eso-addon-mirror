-- SatchelExchangeListActions.lua: The player's list of containers to open.
--
-- A plain container or an event box is opened only once the player has
-- switched its own kind on. A kind is an item id: the game tells a writ crate
-- from a keepsake box by nothing else, and only the player knows which of
-- theirs is which. The list starts empty, so a fresh install opens nothing it
-- was not asked to.
--
-- Three saved sets, each keyed by item id:
--
--   openContainers   the list itself: the kinds to open
--   knownContainers  every kind met in the backpack, by the name the game
--                    showed; the settings page shows the ones switched on
--                    and, of the rest, those the backpack holds right now
--   toldContainers   the kinds already announced as left shut, or decided on
--                    in the settings
--
-- A container kept boxed for want of a listing is announced on screen
-- ("<Name> kept boxed"): word that it came and was held back on purpose, and
-- no more, since where to allow it is the settings page's to say. Three
-- limits keep it from nagging: a kind is announced once, ever; arrivals raise
-- at most one message
-- in five minutes (a kind that arrives inside that window stays unannounced
-- until it next arrives); and a kind the player has switched on or off in the
-- settings is never announced, since they have decided. One checkbox turns
-- the messages off.

local BagUtils = SatchelExchange.BagUtils

local SatchelExchangeListActions = {}

-- Arrivals raise at most one "left shut" message in this long
local ANNOUNCE_COOLDOWN_MS = 5 * 60 * 1000

---@return SatchelExchangeSavedVars
local function GetSettings()
    return SatchelExchange.state.savedVars
end

---Called when knownContainers gains a kind (the settings page redraws its rows)
---@type fun()|nil
local onKnownChanged

---@param callback fun()
function SatchelExchangeListActions.SetOnKnownChanged(callback)
    onKnownChanged = callback
end

---@param itemId integer
---@return boolean
function SatchelExchangeListActions.IsListed(itemId)
    return GetSettings().openContainers[itemId] == true
end

---The player switched a kind on or off in the settings: either way they have
---decided, so it is never announced.
---@param itemId integer
---@param listed boolean
function SatchelExchangeListActions.SetListed(itemId, listed)
    local settings = GetSettings()
    settings.openContainers[itemId] = listed and true or nil
    settings.toldContainers[itemId] = true
end

---Remember the kind in a backpack slot if it is one the list governs.
---@param slotIndex integer
---@return boolean isNew The kind was not known before
local function Meet(slotIndex)
    if BagUtils.GetContainerKind(slotIndex) ~= "container" then
        return false
    end
    local known = GetSettings().knownContainers
    local itemId = GetItemId(BAG_BACKPACK, slotIndex)
    if known[itemId] then
        return false
    end
    known[itemId] = BagUtils.GetItemDisplayName(slotIndex)
    return true
end

---@param slotIndex integer
function SatchelExchangeListActions.MeetSlot(slotIndex)
    if Meet(slotIndex) and onKnownChanged then
        onKnownChanged()
    end
end

function SatchelExchangeListActions.MeetBackpack()
    local anyNew = false
    for slotIndex in ZO_IterateBagSlots(BAG_BACKPACK) do
        anyNew = Meet(slotIndex) or anyNew
    end
    if anyNew and onKnownChanged then
        onKnownChanged()
    end
end

---The kinds of item in the backpack right now.
---@return table<integer, boolean> held itemId -> true
function SatchelExchangeListActions.GetHeldItemIds()
    local held = {}
    for slotIndex in ZO_IterateBagSlots(BAG_BACKPACK) do
        held[GetItemId(BAG_BACKPACK, slotIndex)] = true
    end
    return held
end

---Every known kind for the settings page, by name.
---@return SatchelExchangeListChoice[]
function SatchelExchangeListActions.GetChoices()
    local settings = GetSettings()
    local choices = {}
    for itemId, name in pairs(settings.knownContainers) do
        choices[#choices + 1] = { itemId = itemId, name = name }
    end
    table.sort(choices, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name
        end
        return a.itemId < b.itemId
    end)
    return choices
end

---Announce the kinds among these that have not been announced yet, in one
---message, and mark them announced.
---@param itemIds integer[] Kinds left shut just now (repeats allowed)
---@return boolean said A message was shown
local function Tell(itemIds)
    local settings = GetSettings()
    local told = settings.toldContainers
    local count, firstItemId = 0, nil
    for index = 1, #itemIds do
        local itemId = itemIds[index]
        if not told[itemId] then
            told[itemId] = true
            count = count + 1
            firstItemId = firstItemId or itemId
        end
    end
    if count == 0 then
        return false
    end
    local message
    if count == 1 then
        message = string.format("%s kept boxed", settings.knownContainers[firstItemId] or "A container")
    else
        message = string.format("%d kinds of container kept boxed", count)
    end
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, message)
    return true
end

---A container arrived and was left shut because its kind is not listed.
---Nobody asked, so this is the message under the five-minute limit.
---@param itemId integer
---@param now integer
function SatchelExchangeListActions.AnnounceArrival(itemId, now)
    local settings = GetSettings()
    if not settings.announceKeptBoxed or settings.toldContainers[itemId] then
        return
    end
    local list = SatchelExchange.state.list
    if list.lastAnnouncedAtMs and now - list.lastAnnouncedAtMs < ANNOUNCE_COOLDOWN_MS then
        return
    end
    if Tell({ itemId }) then
        list.lastAnnouncedAtMs = now
    end
end

---Open Containers left these shut because their kinds are not listed. It is
---the answer to a press, so it is said at once; still once per kind.
---@param itemIds integer[]
---@return boolean said A message was shown
function SatchelExchangeListActions.AnnounceRun(itemIds)
    if not GetSettings().announceKeptBoxed then
        return false
    end
    return Tell(itemIds)
end

SatchelExchange.ListActions = SatchelExchangeListActions
