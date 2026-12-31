--------------------------------------------------------------------------------
-- KGuildBankItems
-- Deposits backpack items into guild banks, and withdraws them from your bank,
-- based on item names (or part of a name) set per guild in the addon panel.
--------------------------------------------------------------------------------

KGuildBankItems = KGuildBankItems or {}
local KGBI = KGuildBankItems

local NAME = "KGuildBankItems"
local SV_NAME = "KGuildBankItems_SV"

local MOVE_DELAY_MS     = 60    -- pause between two item moves
local MOVE_TIMEOUT_MS   = 8000  -- max wait for the server to confirm one move
local SWITCH_TIMEOUT_MS = 6000  -- max wait when switching to another guild bank
local REFRESH_DELAY_MS  = 200

local defaults = {
    terms       = {},    -- [guildId] = "Design, Diagram, Formula"
    showSummary = true,
    allGuilds   = true,  -- after one guild, switch to the next one automatically
    showIcon    = true,
    iconLocked  = false,
    iconX       = 300,
    iconY       = 350,
}

ZO_CreateStringId("SI_BINDING_NAME_KGUILDBANKITEMS_DEPOSIT", "Deposit Items")
ZO_CreateStringId("SI_BINDING_NAME_KGUILDBANKITEMS_WITHDRAW", "Withdraw Items")

-- "run" changes on every start and stop, so callbacks from an older run do nothing
local deposit  = { running = false, run = 0 }
local withdraw = { running = false, run = 0 }

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

local function Print(msg)
    d(string.format("|c66CCFF[%s]|r %s", NAME, msg))
end
KGBI.Print = Print -- also used by the UI file

-- "Design, Diagram ; Formula" -> { "design", "diagram", "formula" }
local function GetTerms(guildId)
    local list = {}
    local text = KGBI.sv.terms[guildId]
    if type(text) ~= "string" then return list end
    for part in string.gmatch(text, "[^,;]+") do
        local term = zo_strtrim(part)
        if term ~= "" then list[#list + 1] = zo_strlower(term) end
    end
    return list
end

local function GetCleanItemName(bagId, slotIndex)
    local name = GetItemName(bagId, slotIndex)
    if name == "" then return "" end
    return zo_strlower(zo_strformat(SI_TOOLTIP_ITEM_NAME, name))
end

local function GetStackCount(bagId, slotIndex)
    local count = GetSlotStackSize(bagId, slotIndex) -- first return value only
    return count
end

local function ReadBags(bags)
    local items = {}
    for _, bagId in ipairs(bags) do
        for slotIndex = 0, GetBagSize(bagId) - 1 do
            if GetStackCount(bagId, slotIndex) > 0 then
                items[#items + 1] = { bag = bagId, slot = slotIndex, name = GetCleanItemName(bagId, slotIndex) }
            end
        end
    end
    return items
end

local function Matches(name, terms)
    for _, term in ipairs(terms) do
        if string.find(name, term, 1, true) then return true end
    end
    return false
end

-- Has the item left the slot it was read from (fully or partly)?
local function HasLeftSlot(entry)
    return GetStackCount(entry.bag, entry.slot) < entry.count
        or GetCleanItemName(entry.bag, entry.slot) ~= entry.name
end

local function IsStillThere(entry)
    return GetStackCount(entry.bag, entry.slot) > 0
        and GetCleanItemName(entry.bag, entry.slot) == entry.name
end

local function CanDeposit(guildId)
    return DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_DEPOSIT)
        and DoesGuildHavePrivilege(guildId, GUILD_PRIVILEGE_BANK_DEPOSIT)
end

local function IsBlocked(bagId, slotIndex)
    return IsItemStolen(bagId, slotIndex)
        or IsItemPlayerLocked(bagId, slotIndex)
        or IsItemBound(bagId, slotIndex)
end

-- Returns the items that can be deposited, and how many matching items can not
local function SplitMatches(items, terms)
    local queue, blocked = {}, 0
    for _, item in ipairs(items) do
        if Matches(item.name, terms) then
            if IsBlocked(item.bag, item.slot) then
                blocked = blocked + 1
            else
                queue[#queue + 1] = item
            end
        end
    end
    return queue, blocked
end

-- A guild that can be deposited into, or nil and why not ("permission" or "names")
local function GetGuildEntry(guildId)
    if not CanDeposit(guildId) then return nil, "permission" end
    local terms = GetTerms(guildId)
    if #terms == 0 then return nil, "names" end
    return { id = guildId, terms = terms }
end

-- Guilds to deposit into, the selected one first. When the list is empty,
-- the second value says why.
local function GetDepositGuilds(selected)
    if not KGBI.sv.allGuilds then
        local entry, why = GetGuildEntry(selected)
        return { entry }, why
    end

    local list, seen, why = {}, {}, "names"
    local function add(guildId)
        if seen[guildId] then return end
        seen[guildId] = true
        local entry, reason = GetGuildEntry(guildId)
        if entry then
            list[#list + 1] = entry
        elseif reason == "permission" and #GetTerms(guildId) > 0 then
            why = "permission" -- names are set, but there is no deposit access
        end
    end
    add(selected)
    for i = 1, GetNumGuilds() do add(GetGuildId(i)) end
    return list, why
end

-- Distinct backpack slots matching any of the guilds, and the most blocked items
local function CountMatches(guilds)
    local items = ReadBags({ BAG_BACKPACK })
    local seen, count, blockedMax = {}, 0, 0
    for _, guild in ipairs(guilds) do
        local queue, blocked = SplitMatches(items, guild.terms)
        blockedMax = math.max(blockedMax, blocked)
        for _, item in ipairs(queue) do
            if not seen[item.slot] then
                seen[item.slot] = true
                count = count + 1
            end
        end
    end
    return count, blockedMax
end

-- Items in the open bank that match the names of ALL guilds.
-- Also returns whether any name is set at all.
local function BuildWithdrawQueue()
    local terms = {}
    for i = 1, GetNumGuilds() do
        for _, term in ipairs(GetTerms(GetGuildId(i))) do terms[#terms + 1] = term end
    end
    local queue = {}
    if #terms == 0 then return queue, false end

    local mainBag = GetBankingBag()
    local bags = { mainBag }
    if mainBag == BAG_BANK then bags[2] = BAG_SUBSCRIBER_BANK end

    for _, item in ipairs(ReadBags(bags)) do
        if Matches(item.name, terms) then queue[#queue + 1] = item end
    end
    return queue, true
end

--------------------------------------------------------------------------------
-- Keybind strip buttons
--------------------------------------------------------------------------------

local function NewButton(keybind, onPress)
    local button = { label = "", enabled = false, active = false }
    button.group = {
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
        {
            name     = function() return button.label end,
            keybind  = keybind,
            enabled  = function() return button.enabled end,
            callback = onPress,
        },
    }
    return button
end

local StartDeposit, StartWithdraw, Stop

deposit.button = NewButton("KGUILDBANKITEMS_DEPOSIT", function()
    if deposit.running then Stop(deposit, "stopped by you") else StartDeposit() end
end)

withdraw.button = NewButton("KGUILDBANKITEMS_WITHDRAW", function()
    if withdraw.running then Stop(withdraw, "stopped by you") else StartWithdraw() end
end)

local function SetButton(button, label, enabled)
    button.label, button.enabled = label, enabled
    if button.active then KEYBIND_STRIP:UpdateKeybindButtonGroup(button.group) end
end

local function RefreshDepositButton()
    local button = deposit.button
    if deposit.running then
        local label = deposit.switching and "Stop (switching guild...)"
            or string.format("Stop (%d/%d)", deposit.index, #deposit.queue)
        return SetButton(button, label, true)
    end

    local guildId = GetSelectedGuildBankId()
    if not guildId then return SetButton(button, "Deposit Items", false) end

    local guilds, why = GetDepositGuilds(guildId)
    if #guilds == 0 then
        local note = why == "permission" and "no permission" or "no names set"
        return SetButton(button, "Deposit Items (" .. note .. ")", false)
    end
    local count = CountMatches(guilds)
    SetButton(button, string.format("Deposit Items (%d)", count), count > 0)
end

local function RefreshWithdrawButton()
    local button = withdraw.button
    if withdraw.running then
        return SetButton(button, string.format("Stop (%d/%d)", withdraw.index, #withdraw.queue), true)
    end
    if not IsBankOpen() then return SetButton(button, "Withdraw Items", false) end

    local queue, hasTerms = BuildWithdrawQueue()
    if not hasTerms then return SetButton(button, "Withdraw Items (no names set)", false) end
    SetButton(button, string.format("Withdraw Items (%d)", #queue), #queue > 0)
end

local refreshToken = 0
local function ScheduleRefresh()
    refreshToken = refreshToken + 1
    local token = refreshToken
    zo_callLater(function()
        if token ~= refreshToken then return end
        if deposit.button.active then RefreshDepositButton() end
        if withdraw.button.active then RefreshWithdrawButton() end
    end, REFRESH_DELAY_MS)
end

-- Scenes exist for keyboard and gamepad mode
local function AttachButton(sceneName, button, refresh)
    local scene = SCENE_MANAGER:GetScene(sceneName)
    if not scene then return end
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWN and not button.active then
            refresh()
            KEYBIND_STRIP:AddKeybindButtonGroup(button.group)
            button.active = true
        elseif newState == SCENE_HIDING and button.active then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(button.group)
            button.active = false
        end
    end)
end

--------------------------------------------------------------------------------
-- Shared job control
--------------------------------------------------------------------------------

local function Start(job, queue)
    job.running, job.run = true, job.run + 1
    job.queue, job.index, job.pending = queue, 0, nil
    job.done, job.skipped = 0, 0
end

-- important = show the reason even when the chat summary is turned off
Stop = function(job, reason, important)
    if not job.running then return end
    job.running, job.run = false, job.run + 1
    job.pending, job.switching = nil, nil

    if KGBI.sv.showSummary then
        local msg = string.format("%s %d item(s)", job == deposit and "Deposited" or "Withdrew", job.done)
        if job.skipped > 0 then msg = msg .. string.format(", skipped %d", job.skipped) end
        if reason then msg = msg .. " (" .. reason .. ")" end
        Print(msg .. ".")
    elseif important then
        Print("Stopped: " .. reason)
    end
    ScheduleRefresh()
end

-- Runs fn later, unless this run has been stopped in the meantime
local function Later(job, ms, fn)
    local run = job.run
    zo_callLater(function()
        if job.running and job.run == run then fn() end
    end, ms)
end

-- Next queued item that is still in its slot
local function NextEntry(job)
    local entry
    repeat
        job.index = job.index + 1
        entry = job.queue[job.index]
    until not entry or IsStillThere(entry)
    if entry then entry.count = GetStackCount(entry.bag, entry.slot) end
    return entry
end

--------------------------------------------------------------------------------
-- Deposit: one item at a time, waiting for the server
--------------------------------------------------------------------------------

local DepositNext, NextGuild

local function DepositResult(wasDeposited)
    deposit.pending = nil
    if wasDeposited then
        deposit.done = deposit.done + 1
        deposit.guildDone = deposit.guildDone + 1
    else
        deposit.skipped = deposit.skipped + 1
    end
    RefreshDepositButton()
    Later(deposit, MOVE_DELAY_MS, DepositNext)
end

-- Success needs both: the guild bank reported it, and the item left the backpack
local function CheckDeposit()
    local entry = deposit.running and deposit.pending
    if entry and deposit.confirmed and HasLeftSlot(entry) then DepositResult(true) end
end

local function GuildFinished(note)
    local guildName = GetGuildName(deposit.guildId)
    deposit.pending, deposit.guildId = nil, nil

    if note then
        Print(string.format("%s: %s", guildName, note))
    elseif KGBI.sv.showSummary and #deposit.guilds > 1 and deposit.guildDone > 0 then
        Print(string.format("%s: deposited %d item(s).", guildName, deposit.guildDone))
    end
    NextGuild()
end

DepositNext = function()
    if not IsGuildBankOpen() or GetSelectedGuildBankId() ~= deposit.guildId then
        return Stop(deposit, "bank closed or guild changed", true)
    end

    local entry = NextEntry(deposit)
    -- an item may have been locked, bound or stolen since the queue was built
    while entry and IsBlocked(entry.bag, entry.slot) do
        deposit.skipped = deposit.skipped + 1
        entry = NextEntry(deposit)
    end
    if not entry then return GuildFinished() end

    deposit.pending, deposit.confirmed = entry, false
    RefreshDepositButton()
    TransferToGuildBank(entry.bag, entry.slot)

    Later(deposit, MOVE_TIMEOUT_MS, function()
        if deposit.pending ~= entry then return end
        if HasLeftSlot(entry) then
            DepositResult(true)
        else
            -- moving on could credit a late reply to the next item
            Stop(deposit, "no answer from the server", true)
        end
    end)
end

-- Starts on a guild whose bank is selected; false when it has nothing to take
local function BeginGuild(guild)
    local queue = SplitMatches(ReadBags({ BAG_BACKPACK }), guild.terms)
    if #queue == 0 then return false end

    deposit.queue, deposit.index = queue, 0
    deposit.guildId, deposit.guildDone = guild.id, 0
    deposit.switching = nil
    DepositNext()
    return true
end

local function ContinueAfterSwitch()
    local guild = deposit.switching
    deposit.switching = nil
    if not BeginGuild(guild) then NextGuild() end
end

NextGuild = function()
    while deposit.running do
        deposit.guildPos = deposit.guildPos + 1
        local guild = deposit.guilds[deposit.guildPos]
        if not guild then return Stop(deposit) end

        if guild.id == GetSelectedGuildBankId() then
            if BeginGuild(guild) then return end
        elseif #SplitMatches(ReadBags({ BAG_BACKPACK }), guild.terms) > 0 then
            deposit.switching, deposit.selected = guild, false
            RefreshDepositButton()
            SelectGuildBank(guild.id)

            -- safety net: normally SELECTED and then ITEMS_READY arrive first
            Later(deposit, SWITCH_TIMEOUT_MS, function()
                if deposit.switching ~= guild then return end
                if deposit.selected and GetSelectedGuildBankId() == guild.id then
                    ContinueAfterSwitch()
                else
                    Stop(deposit, "could not switch to " .. GetGuildName(guild.id), true)
                end
            end)
            return
        end
    end
end

StartDeposit = function()
    if deposit.running then return end
    if not IsGuildBankOpen() then return Print("Open a guild bank first.") end

    local selected = GetSelectedGuildBankId()
    if not selected then return Print("No guild bank selected.") end

    local guilds, why = GetDepositGuilds(selected)
    if #guilds == 0 then
        if KGBI.sv.allGuilds then
            return Print("No guild has item names set (with deposit access). Add them in the panel (/kgbi panel) after closing the bank.")
        elseif why == "permission" then
            return Print(string.format("You can't deposit into %s.", GetGuildName(selected)))
        end
        return Print(string.format("No item names set for %s. Add them in the panel (/kgbi panel) after closing the bank.", GetGuildName(selected)))
    end

    local total, blocked = CountMatches(guilds)
    if total == 0 then
        local msg = "No matching items to deposit."
        if blocked > 0 then
            msg = msg .. string.format(" (%d matching item(s) are stolen, locked or bound)", blocked)
        end
        return Print(msg)
    end

    Start(deposit, {})
    deposit.guilds, deposit.guildPos = guilds, 0
    deposit.guildId, deposit.guildDone = nil, 0
    NextGuild()
end

--------------------------------------------------------------------------------
-- Withdraw: bank -> backpack
--------------------------------------------------------------------------------

local WithdrawNext

local function HasArrived(entry)
    return GetCleanItemName(BAG_BACKPACK, entry.dest) == entry.name
end

local function WithdrawDone()
    withdraw.pending = nil
    withdraw.done = withdraw.done + 1
    RefreshWithdrawButton()
    Later(withdraw, MOVE_DELAY_MS, WithdrawNext)
end

WithdrawNext = function()
    if not IsBankOpen() then return Stop(withdraw, "bank closed", true) end

    local entry = NextEntry(withdraw)
    if not entry then return Stop(withdraw) end

    entry.dest = FindFirstEmptySlotInBag(BAG_BACKPACK)
    if not entry.dest then return Stop(withdraw, "backpack is full", true) end

    withdraw.pending = entry
    RefreshWithdrawButton()

    -- RequestMoveItem is protected
    if not CallSecureProtected("RequestMoveItem", entry.bag, entry.slot, BAG_BACKPACK, entry.dest, entry.count) then
        return Stop(withdraw, "could not move the item (in combat?)", true)
    end

    Later(withdraw, MOVE_TIMEOUT_MS, function()
        if withdraw.pending ~= entry then return end
        if HasArrived(entry) or HasLeftSlot(entry) then
            WithdrawDone()
        else
            Stop(withdraw, "no answer from the server", true)
        end
    end)
end

StartWithdraw = function()
    if withdraw.running then return end
    if not IsBankOpen() then return Print("Open your bank first.") end

    local queue, hasTerms = BuildWithdrawQueue()
    if not hasTerms then
        return Print("No item names set. Add them in the panel (/kgbi panel) after closing the bank.")
    end
    if #queue == 0 then return Print("No matching items to withdraw from the bank.") end

    Start(withdraw, queue)
    WithdrawNext()
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

-- Errors that only affect the current item: skip it and keep going
local SKIPPABLE_REASONS = {
    [GUILD_BANK_BAD_ITEM]               = true,
    [GUILD_BANK_CANT_BE_STORED]         = true,
    [GUILD_BANK_NO_DEPOSIT_STOLEN_ITEM] = true,
    [GUILD_BANK_ITEM_NOT_FOUND]         = true,
}

-- Errors that affect the whole guild bank: go to the next guild
local GUILD_LEVEL_REASONS = {
    [GUILD_BANK_NO_SPACE_LEFT]         = true,
    [GUILD_BANK_NO_DEPOSIT_PERMISSION] = true,
    [GUILD_BANK_GUILD_TOO_SMALL]       = true,
    [GUILD_BANK_NOT_A_MEMBER]          = true,
    [GUILD_BANK_NOT_IN_A_GUILD]        = true,
}

local function OnTransferError(_, reason)
    if not (deposit.running and deposit.pending) then return end

    if SKIPPABLE_REASONS[reason] then
        return DepositResult(false)
    end
    local text = GetString("SI_GUILDBANKRESULT", reason)
    if text == "" then text = tostring(reason) end
    if GUILD_LEVEL_REASONS[reason] then
        GuildFinished(text)
    else
        Stop(deposit, text, true)
    end
end

local function OnGuildBankItemAdded(_, _, addedByLocalPlayer)
    if addedByLocalPlayer then
        deposit.confirmed = true
        CheckDeposit()
    end
end

local function OnGuildBankQuantityUpdated()
    deposit.confirmed = true
    CheckDeposit()
end

local function OnGuildBankSelected()
    if deposit.running then
        local selected = GetSelectedGuildBankId()
        if deposit.switching then
            if selected == deposit.switching.id then deposit.selected = true end
        elseif selected ~= deposit.guildId then
            Stop(deposit, "guild changed", true)
        end
    end
    ScheduleRefresh()
end

local function OnGuildBankItemsReady()
    if deposit.running and deposit.switching and deposit.selected
        and GetSelectedGuildBankId() == deposit.switching.id then
        ContinueAfterSwitch()
    end
    ScheduleRefresh()
end

local function OnBackpackSlotUpdate(_, _, slotIndex)
    CheckDeposit()
    local entry = withdraw.running and withdraw.pending
    if entry and slotIndex == entry.dest and HasArrived(entry) then WithdrawDone() end
    if deposit.button.active or withdraw.button.active then ScheduleRefresh() end
end

local function OnGuildsChanged()
    KGBI.UI.OnGuildsChanged()
    ScheduleRefresh()
end

--------------------------------------------------------------------------------
-- Settings and init
--------------------------------------------------------------------------------

-- Settings are kept per server. Versions up to 1.4.0 stored one "Default" table;
-- it is copied once for each server and left untouched.
local function LoadSettings()
    local sv = ZO_SavedVars:NewAccountWide(SV_NAME, 1, nil, defaults, GetWorldName())
    if sv.migrated then return sv end

    local root = _G[SV_NAME]
    local account = root.Default and root.Default[GetDisplayName()]
    local old = account and account["$AccountWide"]
    if old and old.version == 1 then
        local keys = { "panelPosition" }
        for key in pairs(defaults) do keys[#keys + 1] = key end
        for _, key in ipairs(keys) do
            local value = old[key]
            if type(value) == "table" then
                sv[key] = ZO_DeepTableCopy(value, {})
            elseif value ~= nil then
                sv[key] = value
            end
        end
    end
    sv.migrated = true
    return sv
end

local function OnSlashCommand(arg)
    arg = zo_strlower(zo_strtrim(arg or ""))
    if arg == "stop" then
        Stop(deposit, "stopped by you")
        Stop(withdraw, "stopped by you")
    elseif arg == "withdraw" then
        StartWithdraw()
    elseif arg == "panel" then
        KGBI.UI.Toggle()
    elseif arg == "icon" then
        KGBI.UI.SetIconShown(not KGBI.sv.showIcon)
    elseif arg == "" or arg == "deposit" then
        StartDeposit()
    else
        Print("Commands: /kgbi (or /kgbi deposit), /kgbi withdraw, /kgbi stop, /kgbi panel, /kgbi icon")
    end
end

local function Register(suffix, event, callback)
    EVENT_MANAGER:RegisterForEvent(NAME .. suffix, event, callback)
end

local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Activated", EVENT_PLAYER_ACTIVATED)
    AttachButton("guildBank", deposit.button, RefreshDepositButton)
    AttachButton("gamepad_guild_bank", deposit.button, RefreshDepositButton)
    AttachButton("bank", withdraw.button, RefreshWithdrawButton)
    AttachButton("gamepad_banking", withdraw.button, RefreshWithdrawButton)
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    KGBI.sv = LoadSettings()
    KGBI.OnSettingsChanged = ScheduleRefresh
    KGBI.UI.Create()

    Register("Activated", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    Register("Selected", EVENT_GUILD_BANK_SELECTED, OnGuildBankSelected)
    Register("Ready", EVENT_GUILD_BANK_ITEMS_READY, OnGuildBankItemsReady)
    Register("Added", EVENT_GUILD_BANK_ITEM_ADDED, OnGuildBankItemAdded)
    Register("Quantity", EVENT_GUILD_BANK_UPDATED_QUANTITY, OnGuildBankQuantityUpdated)
    Register("Error", EVENT_GUILD_BANK_TRANSFER_ERROR, OnTransferError)
    Register("Close", EVENT_CLOSE_GUILD_BANK, function() Stop(deposit, "bank closed") end)
    Register("CloseBank", EVENT_CLOSE_BANK, function() Stop(withdraw, "bank closed") end)
    Register("Joined", EVENT_GUILD_SELF_JOINED_GUILD, OnGuildsChanged)
    Register("Left", EVENT_GUILD_SELF_LEFT_GUILD, OnGuildsChanged)
    Register("Slot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnBackpackSlotUpdate)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Slot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        REGISTER_FILTER_BAG_ID, BAG_BACKPACK)

    SLASH_COMMANDS["/kgbi"] = OnSlashCommand
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
