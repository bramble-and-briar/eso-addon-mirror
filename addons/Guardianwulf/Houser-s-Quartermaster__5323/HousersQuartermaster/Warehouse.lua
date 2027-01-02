-- Houser's Quartermaster: a guild bank you alone use, kept as a warehouse.
-- The game only shows a guild bank while you stand at it, so he takes notes there
-- and works from the notes elsewhere. Reads only. One guild, chosen by you.

local HQ = HousersQuartermaster
local W = {}
HQ.Warehouse = W

local DAY = 86400
local OLD_DAYS = 7
local EV = "HousersQuartermasterWarehouse"
local win, after
local buttons = {}

-- sv.warehouse = { answered = true, guild = id or nil, notes = { time, pieces, all, list = { { key, id, name, what, count, slots, max } } } }

function W.GuildName()
    local w = HQ.sv.warehouse
    if not (w and w.guild) then return nil end
    for i = 1, GetNumGuilds() do
        if GetGuildId(i) == w.guild then return GetGuildName(w.guild) end
    end
    return nil   -- left the guild
end

function W.Notes() return W.GuildName() and HQ.sv.warehouse.notes or nil end

-- what he says about his notes, or nil when they are fresh
function W.Reminder()
    local guild = W.GuildName()
    if not guild then return nil end
    local notes = W.Notes()
    if not notes then return HQ.Say("visit", { guild = guild }) end
    local days = math.floor((GetTimeStamp() - notes.time) / DAY)
    if days >= OLD_DAYS then return HQ.Say("oldnotes", { guild = guild, days = days }) end
    if HQ.TracksAll() and not notes.all then return HQ.Say("partnotes", { guild = guild }) end
    return nil
end

local function TakeNotes(quiet)
    local w = HQ.sv.warehouse
    if not (w and w.guild) or not IsGuildBankOpen() or GetSelectedGuildBankId() ~= w.guild then return end
    local kinds, list, pieces = {}, {}, 0
    HQ.EachSlot(BAG_GUILDBANK, function(slot)
        local stack, max = GetSlotStackSize(BAG_GUILDBANK, slot)
        local what = stack > 0 and HQ.KindOf(BAG_GUILDBANK, slot)
        if what then
            local key = HQ.ItemKey(BAG_GUILDBANK, slot)
            local kind = kinds[key]
            if not kind then
                kind = { key = key, id = GetItemId(BAG_GUILDBANK, slot), what = what, name = zo_strformat("<<1>>", GetItemName(BAG_GUILDBANK, slot)), count = 0, slots = 0, max = max }
                kinds[key] = kind
                list[#list + 1] = kind
            end
            kind.count, kind.slots = kind.count + stack, kind.slots + 1
            if what == "furnishing" then pieces = pieces + stack end
        end
    end)
    w.notes = { time = GetTimeStamp(), pieces = pieces, free = GetNumBagFreeSlots(BAG_GUILDBANK), all = HQ.TracksAll(), list = list }
    -- the game reports the bank ready several times a visit: he says it once, and again when the count changes
    local news = w.guild .. ":" .. pieces
    if not quiet and W.told ~= news then
        W.told = news
        d("|cC5A45A[Quartermaster]|r " .. HQ.Say("noted", { guild = W.GuildName() or "the warehouse", n = pieces .. (pieces == 1 and " furnishing" or " furnishings") }))
    end
end

W.TakeNotes = TakeNotes

-- ---------------------------------------------------------------- the question

local function Answer(guildId)
    local old = HQ.sv.warehouse
    HQ.sv.warehouse = { answered = true, guild = guildId, notes = old and old.guild == guildId and old.notes or nil }
    win:SetHidden(true)
    local line = guildId and HQ.Say("warehouse", { guild = GetGuildName(guildId) }) or HQ.Say("nowarehouse")
    d("|cC5A45A[Quartermaster]|r " .. line)
    TakeNotes()
    local go = after
    after = nil
    if go then go() end
    HQ.Homes.Refresh()
end

local function Build()
    win = WINDOW_MANAGER:CreateTopLevelWindow(EV .. "Window")
    W.win = win
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -60)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    win:SetDrawLevel(10)
    win:SetHidden(true)
    -- a solid back, so whatever is behind the window doesn't show through the words
    local back = WINDOW_MANAGER:CreateControl(EV .. "Back", win, CT_BACKDROP)
    back:SetAnchorFill(win)
    back:SetCenterColor(0.02, 0.02, 0.03, 1)
    back:SetEdgeColor(0, 0, 0, 0)
    CreateControlFromVirtual(EV .. "BG", win, "ZO_DefaultBackdrop"):SetAnchorFill(win)
    local text = WINDOW_MANAGER:CreateControl(EV .. "Text", win, CT_LABEL)
    text:SetFont("ZoFontGame")
    text:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 16)
    text:SetDimensions(420, 110)
    W.text = text
end

function W.Ask(andThen)
    if not win then Build() end
    after = andThen
    W.text:SetText(HQ.Say("askguild"))
    local choices = {}
    for i = 1, GetNumGuilds() do
        local id = GetGuildId(i)
        -- only guilds where you may both put things in and take them out again
        if DoesPlayerHaveGuildPermission(id, GUILD_PERMISSION_BANK_DEPOSIT) and DoesPlayerHaveGuildPermission(id, GUILD_PERMISSION_BANK_WITHDRAW) then
            choices[#choices + 1] = { text = GetGuildName(id), run = function() Answer(id) end }
        end
    end
    choices[#choices + 1] = { text = "No, leave guild banks alone", run = function() Answer(nil) end }
    choices[#choices + 1] = { text = "Not now", run = function()
        win:SetHidden(true)
        local go = after
        after = nil
        W.later = true          -- don't ask again until the next login
        if go then go() end
    end }
    for i, choice in ipairs(choices) do
        local b = buttons[i]
        if not b then
            b = CreateControlFromVirtual(EV .. "B" .. i, win, "ZO_DefaultButton")
            b:SetDimensions(420, 28)
            b:ClearAnchors()
            b:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 130 + (i - 1) * 34)
            buttons[i] = b
        end
        b:SetText(choice.text)
        b:SetHandler("OnClicked", choice.run)
        b:SetHidden(false)
    end
    for i = #choices + 1, #buttons do buttons[i]:SetHidden(true) end
    win:SetDimensions(460, 146 + #choices * 34)
    win:SetHidden(false)
    if not SCENE_MANAGER:IsInUIMode() then SCENE_MANAGER:SetInUIMode(true) end
end

function W.ShouldAsk() return not W.later and not (HQ.sv.warehouse and HQ.sv.warehouse.answered) and GetNumGuilds() > 0 end
function W.Hide() if win then win:SetHidden(true) end; after = nil end

-- ---------------------------------------------------------------- start

function W.Start()
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_GUILD_BANK_ITEMS_READY, function()
        TakeNotes()
        HQ.Sort.AtGuild()
    end)
    local function Later()   -- pieces going in or out: one fresh note once it settles
        EVENT_MANAGER:RegisterForUpdate(EV .. "Notes", 1000, function()
            EVENT_MANAGER:UnregisterForUpdate(EV .. "Notes")
            TakeNotes(true)
        end)
    end
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_GUILD_BANK_ITEM_ADDED, Later)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_GUILD_BANK_ITEM_REMOVED, Later)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_GUILD_BANK_UPDATED_QUANTITY, Later)
end
