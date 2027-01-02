-- Core/Changes.lua
-- Tells panels and windows that something has changed. The code that changes it doesn't know who shows it.
-- Each panel signs up in its own file. They are told in the order of the manifest, and the settings page last.
local this = InventoryCompanion
local changes = {}
this.Changes = changes

local topics = {
    -- Another profile is in use, or many of its settings changed at once.
    ProfileSettings = true,
    -- FCO ItemSaver or Tamriel Trade Centre was turned on or off, or its data came or went. Comes before Groups.
    Integrations = true,
    -- Which groups there are, or which of them can work.
    Groups = true,
    -- FCO ItemSaver's markers came or went while it was on.
    MarkerAvailability = true,
    -- What the tracker lists.
    TrackedList = true,
    -- The counts behind the tracker are ready. Passes what RenderTrackerSnapshot needs.
    TrackerSnapshot = true,
    -- What the Summary panel shows, or its counts.
    Summary = true,
    -- The entries that the player can choose for the Summary panel.
    SummaryEntries = true,
    -- A transfer started, went on or ended. Passes what is in storage, if that was just read.
    Transfers = true,
    -- One step of a transfer, which changes only how far it is.
    TransferProgress = true,
    -- Whether the AutoCategory integration works.
    AutoCategoryStatus = true,
    -- All panels were hidden or shown at once.
    AllPanelsHidden = true,
}
local callbacks = ZO_CallbackObject:New()

local function CheckTopic(topic)
    assert(topics[topic], "Unknown topic: " .. tostring(topic))
end

function changes.SignUp(topic, callback)
    CheckTopic(topic)
    assert(type(callback) == "function", "Signing up needs a function")
    callbacks:RegisterCallback(topic, callback)
end

function changes.Announce(topic, ...)
    CheckTopic(topic)
    callbacks:FireCallbacks(topic, ...)
end
