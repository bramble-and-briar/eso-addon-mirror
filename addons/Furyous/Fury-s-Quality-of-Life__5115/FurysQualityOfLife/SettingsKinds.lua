-- Fury's Quality of Life - the six kinds of help. Every feature box (SettingsCombat, Gear, Groups, Popups, Upkeep,
-- World) is sorted here by what it does for you. A row is one feature; the choices that repeat (a button, by
-- itself, an alert, a sound...) are the small buttons at its end, and the rest of the box is on the row's card.
-- The settings window and the game's settings page are both made from this list (LibFury, SettingsKinds.lua).

local QOL = FurysQualityOfLife
local G = GetString

-- What the small buttons say.
local COLUMNS = { button = SI_LIBFURY_KIND_BUTTON, auto = SI_LIBFURY_KIND_AUTO, alert = SI_LIBFURY_KIND_ALERT,
    sound = SI_LIBFURY_W_SOUND, chat = SI_LIBFURY_KIND_CHAT, skip = SI_LIBFURY_KIND_SKIP, show = SI_LIBFURY_KIND_SHOW,
    hide = SI_LIBFURY_KIND_HIDE, on = SI_CHECK_BUTTON_ON }

-- A row: its box (the key in QOL.SettingsBoxes), then column = the saved field of the switch behind that button.
-- chat = true: the box's Chat lines list. own: more fields of this row. A box with several rows is split where a
-- row's switch stands; main: gets what is left over. prefix: box name before the row's. box: the box's name.
local KINDS = {
    { title = SI_FURYSQUALITYOFLIFE_KIND_DO, text = SI_FURYSQUALITYOFLIFE_KIND_DO_TEXT, columns = { "button", "auto" },
        rows = {
            { "ArmorLock", button = "lockButtons" }, { "AutoCharge", auto = "chargeWeapons" },
            { "AutoInvite", auto = "autoInvite" }, { "AutoRepair", auto = "repairKits", own = { "repairMerchant" } },
            { "Callouts", auto = "chestCallout" }, { "Callouts", auto = "sackCallout" },
            { "CloudrestSwap", auto = "cloudrestSwap" }, { "CombatLog" },
            { "Containers", button = "openAll", auto = "bonusOpen" }, { "CraftOrder" },
            { "Deconstruct", button = "selectAll", auto = "autoDecon" }, { "DestroyWrits", button = "destroyWrits" },
            { "DismissPets", auto = "petsAway" }, { "Fishing", auto = "fishBait", prefix = true },
            { "Fishing", button = "filletButton", auto = "autoFillet", prefix = true }, { "Food", auto = "foodEat" },
            { "RefineAll", button = "refineAll", auto = "autoRefine" }, { "SneakLoot", auto = "stolenSneak" },
            { "StickerbookBind", auto = "bindOnLoot" }, { "TomeChallenges", auto = "tomeClaim" },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_TELL, text = SI_FURYSQUALITYOFLIFE_KIND_TELL_TEXT,
        columns = { "alert", "sound", "chat" },
        rows = {
            { "AutoCharge", alert = "chargeWarn", sound = "chargeSound", chat = true },
            { "AutoRepair", alert = "repairWarn", sound = "repairSound", chat = true },
            { "Fishing", alert = "fishAlert", sound = "fishSound", prefix = true },
            { "Fishing", alert = "fishBagWarn", prefix = true }, { "Fishing", alert = "fishRare", prefix = true },
            { "Food", alert = "foodWarn", sound = "foodWarnSound", chat = true }, { "GearCheck", alert = "gearCheck" },
            { "QueueAlert", alert = "queueAlert", sound = "queueSound", chat = true },
            { "Rapport", alert = "rapportLines" }, { "Reminders", alert = "researchRemind" },
            { "Reminders", alert = "ridingRemind" },
            { "StackTracker", alert = "stackWarn", sound = "stackWarnSound", prefix = true },
            { "SurveyMaps", alert = "surveysAlertScreen", sound = "surveysAlertSound", prefix = true },
            { "WhoPulled", alert = "pullCallout", chat = true },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_ASK, text = SI_FURYSQUALITYOFLIFE_KIND_ASK_TEXT, columns = { "skip" },
        rows = {
            { "AutoConfirm", skip = "lockedConfirm" }, { "AutoConfirm", skip = "destroyConfirm" },
            { "CloseBooks", skip = "booksClose" }, { "CloseBooks", skip = "motifBooksClose" },
            { "FriendLines", skip = "friendLines" }, { "GroupNotices", skip = "leaveNoAsk" },
            { "GroupNotices", skip = "largeNoAsk" }, { "LeaderPrompt", skip = "leaderNoPrompt" },
            { "MailNotices", skip = "mailNoAsk" }, { "QueueAlert", skip = "queueAccept" },
            { "SkipDialog", skip = "skipArmory", prefix = true }, { "SkipDialog", skip = "skipBank", prefix = true },
            { "SkipDialog", skip = "skipDecon", prefix = true }, { "SkipDialog", skip = "skipFence", prefix = true },
            { "SkipDialog", skip = "skipLaunder", prefix = true }, { "SkipDialog", skip = "skipMerchant", prefix = true },
            { "SkipDialog", skip = "skipStable", prefix = true }, { "Wayshrine", skip = "wayshrineNoAsk" },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_SHOW, text = SI_FURYSQUALITYOFLIFE_KIND_SHOW_TEXT, columns = { "show", "hide" },
        rows = {
            { "ChatWindows", show = "chatWindows" }, { "GroupFinder", show = "gf" },
            { "GroupFrames", show = "groupFrames", hide = "groupHideGame" },
            { "GroupFrames", show = "groupCompanions", hide = "companionHideGame" }, { "Leads", show = "leads" },
            { "LootHistory", show = "lootHist", hide = "lootHideGame" }, { "QuestTracker", hide = "trackerHide" },
            { "QuickslotPicker", show = "quickPicker" }, { "ResourceBars", show = "resBars", hide = "resHideGame" },
            { "RunSummary", show = "runSummary" }, { "SidePanel", show = "panelOn" },
            { "SkillBars", show = "barWidget", hide = "barHideGame" }, { "StackTracker", main = true },
            { "SurveyMaps", show = "surveys", main = true, box = true },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_TIDY, text = SI_FURYSQUALITYOFLIFE_KIND_TIDY_TEXT, columns = { "on" },
        rows = {
            { "ArmoryStyle", on = "armoryStyle" }, { "DungeonOrder", on = "dungeonSort" },
            { "DungeonOrder", on = "dungeonDlcGold" }, { "DungeonOrder", on = "dungeonDaily" },
            { "GearSets", on = "gearSetsBank" }, { "GroupNames", on = "groupNames" }, { "GroupNames", on = "boardNames" },
            { "GroupNames", on = "emperorNames" }, { "StickerbookQueue", on = "stickerQueue" },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_HOUSE, text = SI_FURYSQUALITYOFLIFE_KIND_HOUSE_TEXT, columns = { "on" },
        rows = {
            { "GameSettings" }, { "HouseEditor", on = "houseEditor" }, { "Housefly" },
            { "HouseLights" },
        } },
}

-- A sub heading or a note with a title starts a new part of a box.
local function StartsPart(option)
    return (option.type == "header" and option.sub == true) or (option.type == "description" and option.title ~= nil)
end

-- Saved field -> the row that has it, and the column when it is one of the row's small buttons.
local function Claims(rows)
    local claims = {}
    for _, row in ipairs(rows) do
        for _, column in ipairs(row.kind.columns) do
            local field = row.spec[column]
            if type(field) == "string" then claims[field] = { row = row, column = column } end
        end
        for _, field in ipairs(row.spec.own or {}) do claims[field] = { row = row } end
    end
    return claims
end

-- The row a part of a box goes to: the first row with a switch in that part, else the box's main row.
local function PartRow(options, from, claims, main)
    for index = from + 1, #options do
        local option = options[index]
        if StartsPart(option) then return main end
        local claim = option.field and claims[option.field]
        if claim then return claim.row end
    end
    return main
end

local function Give(row, option, claim, chatRow)
    local T = QOL.Theme
    if option.furyChatOn and chatRow then
        chatRow.chips.chat = T.ToggleOf(option, G(COLUMNS.chat))
        row = chatRow
    elseif claim and claim.column then
        row.chips[claim.column] = T.ToggleOf(option, G(COLUMNS[claim.column]))
        if option.type == "checkbox" then return end   -- a switch is the small button itself
    end
    row.controls[#row.controls + 1] = option
end

-- Hands every option of one box to one of its rows, in the box's own order.
local function Sort(options, rows)
    local claims = Claims(rows)
    local main, chatRow = rows[1], nil
    for _, row in ipairs(rows) do
        if row.spec.main then main = row end
        if row.spec.chat then chatRow = row end
    end
    local current = main
    for index = 2, #options do
        local option = options[index]
        local claim = option.field and claims[option.field]
        if StartsPart(option) then
            current = PartRow(options, index, claims, main)
        elseif claim then
            current = claim.row
        end
        Give(current, option, claim, chatRow)
    end
end

local function FirstSwitch(row)
    for _, column in ipairs(row.kind.columns) do
        local option = row.chips[column]
        if option and not option.furyToggle then return option end
    end
end

-- What the box says it does: its first plain note.
local function WhatItDoes(options)
    for _, option in ipairs(options) do
        if option.type == "description" and type(option.text) == "string" then return option.text end
    end
end

-- A row's name and hover text. A box with one row keeps the box's name; a row of a split box is named by its
-- switch. A row without small buttons says On or Off like its box did.
local function Name(row, options, alone)
    local header, switch = options[1], FirstSwitch(row)
    row.title = header.name
    if switch and not alone and not row.spec.box then
        row.title = row.spec.prefix and (header.name .. ": " .. switch.name) or switch.name
    end
    row.tip = switch and switch.tooltip
    if alone or not switch then row.tip = WhatItDoes(options) or row.tip end
    if not switch then row.state = header.state end
end

local function NewKinds()
    local kinds, byBox = {}, {}
    for index, def in ipairs(KINDS) do
        local columns = {}
        for i, key in ipairs(def.columns) do columns[i] = { key = key, title = G(COLUMNS[key]) } end
        kinds[index] = { title = G(def.title), text = G(def.text), columns = columns, rows = {} }
        for _, spec in ipairs(def.rows) do
            local row = { spec = spec, kind = def, home = kinds[index], chips = {}, controls = {} }
            byBox[spec[1]] = byBox[spec[1]] or {}
            table.insert(byBox[spec[1]], row)
        end
    end
    return kinds, byBox
end

-- boxes: box key -> its option list (the heading first). Returns the kinds for T.SettingsWindow and T.KindOptions.
function QOL.BuildKinds(boxes)
    local kinds, byBox = NewKinds()
    for key, options in pairs(boxes) do
        -- A box nobody sorted yet lands in the last kind, whole.
        local rows = byBox[key]
            or { { spec = { key }, kind = KINDS[#KINDS], home = kinds[#kinds], chips = {}, controls = {} } }
        Sort(options, rows)
        for _, row in ipairs(rows) do
            Name(row, options, #rows == 1)
            table.insert(row.home.rows, row)
        end
    end
    for _, kind in ipairs(kinds) do
        table.sort(kind.rows, function(a, b) return a.title < b.title end)
    end
    return kinds
end
