-- Fury's Quality of Life - UI tweaks: taller lists and slimmer rows. The game's bag, bank, store and
-- crafting windows hang on one shared background, the other windows on a few more: each background
-- and window is anchored to the screen's top and bottom. Rows get slimmer through the game's own
-- "row height" call. Off means off: nothing is changed until a switch is on, and turning it off puts
-- the game's own sizes back.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "UiLists"
local GAME_ROW = 52
-- The game's window background, measured from the middle of the screen.
local GAME_BG_TOP, GAME_BG_BOTTOM, GAME_BG_HEIGHT = -355, 395, 750
local ROOM_BAR, ROOM_BESIDE, ROOM_FREE, ROOM_BELOW = 100, 40, 20, 95
-- Only the bag's kind of window and its title are narrow enough to go up beside the top menu.
local BESIDE = { ZO_SharedRightPanelBackground = true, ZO_SharedRightPanelTitle = true }
local BAR_GAP = 40
local SIDE_PANEL_HEIGHT, SIDE_PANEL_BELOW = 750, 20
local ART, STRETCH, RIDE = 1, 2, 3
local CORNERS = { [RIGHT] = { TOPRIGHT, BOTTOMRIGHT }, [LEFT] = { TOPLEFT, BOTTOMLEFT } }
local BACKGROUNDS = { "ZO_SharedRightPanelBackground", "ZO_SharedRightBackground", "ZO_SharedStatsBackground",
    "ZO_SharedWideRightBackground", "ZO_SharedThinRightBackground", "ZO_SharedTreeUnderlay" }
local WINDOWS = { "ZO_Skills", "ZO_CompanionSkills_Panel_Keyboard", "ZO_StatsPanel", "ZO_QuestJournal",
    "ZO_QuestJournalQuestsPanel", "ZO_QuestJournalRumorsPanel", "ZO_Cadwell", "ZO_LoreLibrary", "ZO_Achievements",
    "ZO_AntiquityJournal_Keyboard_TopLevel", "ZO_AntiquityLore_Keyboard_TopLevel", "ZO_Leaderboards",
    "ZO_CollectionsBook_TopLevel", "ZO_ItemSetsBook_Keyboard_TopLevel", "ZO_SpecializedCollection_Book_Keyboard",
    "ZO_TributePatronBook_Keyboard_TopLevel", "ZO_OutfitStylesBook_Keyboard_TopLevel", "ZO_HousingBook_Keyboard",
    "ZO_DLCBook_Keyboard", "ZO_CompanionCharacter_Keyboard_TopLevel", "ZO_CompanionCollectionBook_Panel_Keyboard",
    "ZO_KeyboardFriendsList", "ZO_KeyboardIgnoreList", "ZO_Notifications", "ZO_MailInbox",
    "ZO_GiftInventory_Keyboard_TopLevel", "ZO_GroupMenu_Keyboard", "ZO_CampaignBrowser", "ZO_GuildHome",
    "ZO_GuildRoster", "ZO_GuildRanks", "ZO_GuildHistory_Keyboard_TL", "ZO_GuildBrowser_Keyboard_TopLevel",
    "ZO_GuildBrowser_GuildList_Keyboard_TopLevel", "ZO_GuildBrowser_ApplicationsList_Keyboard_TopLevel",
    "ZO_GuildRecruitment_Keyboard_TopLevel", "ZO_GuildRecruitment_ApplicationsList_Keyboard_TopLevel",
    "ZO_GuildRecruitment_Blacklist_Keyboard_TopLevel", "ZO_Help", "ZO_TradingHouse",
    "ZO_RestyleStationTopLevel_Keyboard", "ZO_Armory_Keyboard_TopLevel" }
-- These have nothing that can grow: they only go up with the top of their background.
local FIXED = { "ZO_SharedTitle", "ZO_SharedRightPanelTitle", "ZO_MainMenuSceneGroupBar", "ZO_GuildSelector",
    "ZO_TradingHouseTitle", "ZO_MailSend", "ZO_Trade", "ZO_GuildCreate", "ZO_GuildHeraldry",
    "ZO_GuildMailManagement", "ZO_CampaignOverview", "ZO_CampaignSelector", "ZO_PlayerEmote_Keyboard_TopLevel",
    "ZO_Daily_Login_Rewards_Keyboard", "ZO_HelpCustomerService_Keyboard",
    "ZO_GuildBrowser_GuildInfo_Keyboard_TopLevel", "ZO_GuildBrowser_ApplicationsDefaultMessage_Keyboard_TopLevel",
    "ZO_GuildRecruitment_ApplicationsDefaultMessage_Keyboard_TopLevel", "ZO_GuildListing_Keyboard_TopLevel",
    "ZO_GuildRecruitment_GuildListingInfo_Keyboard_TopLevel" }
local ICON_MAX, ICON_MARGIN, ICON_X = 40, 8, 70
local STATUS_SIZE = 32
local GAME_FONT, SLIM_FONT = "ZoFontGameShadow", "$(BOLD_FONT)|$(KB_15)|soft-shadow-thin"
local SLIM_FONT_UNDER = 48
-- The stack count lies on the icon, so on a small icon it is smaller than the name beside it.
local GAME_COUNT_FONT, SLIM_COUNT_FONT = "ZoFontGameOutline", "$(BOLD_FONT)|$(KB_13)|soft-shadow-thick"
local NUMBER_LABELS = { "SellPriceText", "ItemCondition" }

local START_WAIT_MS = 100
local rowHeight = GAME_ROW
local watched = {}
local tall, resizing, stillIcons = false, false, false
local topBar, barWatched = false, false
-- Mail shows the bag on another background: the bag goes up beside the top menu only on its own.
local panelShown = false
local roomBelow = ROOM_BELOW
local gamePlace, gameArt = {}, {}
local MENU_ROW, SMALL_MENU_ROW, MENU_X = ZO_SCENE_MENU_HEIGHT, 32, -40
-- From the bag's top left corner; the height is measured on a picture, level with the title's words.
local SEARCH_X, SEARCH_Y = 20, -13
-- On the Send mail page the mail window's own bar is there: the box goes left of the filter icons.
local MAIL_SEARCH_X, MAIL_SEARCH_Y = 5, 29
local gameSearch, searchWatched = {}, {}
-- The bag's other tabs are windows of their own, which the game starts one title row down.
local TAB_WINDOWS = { "ZO_QuickSlot_Keyboard_TopLevel", "ZO_InventoryWallet", "ZO_QuestItems" }
local TAB_WINDOW_BELOW = -30
local BAG_HOMES = { ZO_PlayerInventory = true, ZO_CraftBag = true, ZO_QuickSlot_Keyboard_TopLevel = true }
local BANK_HOMES = { ZO_PlayerBank = true, ZO_HouseBank = true, ZO_GuildBank = true }
-- The banks keep their full title row, so the search box beside it sits lower from the window's top.
-- The headings go where the game's own layout has them in the bag, counted from the window's top.
local BANK_SEARCH_Y, BANK_HEADINGS_Y = -20, 103
local shortTop, fitBanks = false, false
local headingsKept = {}
-- the game's footprint for a right-hand window: its offset from the screen's right middle, and its height
local FOOT_Y, FOOT_HEIGHT = 32, 690
local found, seen, named = {}, {}, {}
local growing, scenesWatched = false, false

-- Every window is placed from the game's own spot: a window another addon has moved is left alone.
local function GamePlace(control)
    local place = gamePlace[control]
    if place ~= nil then return place end
    local set, point, to, toPoint, x, y = control:GetAnchor(0)
    local more = control:GetAnchor(1)
    place = false
    if set and not more and to == GuiRoot and CORNERS[point] and toPoint == point then
        place = { point = point, x = x, y = y, height = control:GetHeight() }
    end
    gamePlace[control] = place
    return place
end

local function GameArt(art)
    local was = gameArt[art]
    if was then return was end
    local _, point, to, toPoint, x, y = art:GetAnchor(0)
    was = { point = point, to = to, toPoint = toPoint, x = x, y = y, width = art:GetWidth(), height = art:GetHeight() }
    gameArt[art] = was
    return was
end

-- The art of a background is stretched by as much as the background grew.
local function FitArt(control, scale)
    for i = 1, control:GetNumChildren() do
        local art = control:GetChild(i)
        -- Dark backs' own sheet fills the background by itself
        local was = art and not art.furyBack and GameArt(art)
        if was then
            art:SetDimensions(was.width, was.height * scale)
            art:ClearAnchors()
            art:SetAnchor(was.point, was.to, was.toPoint, was.x, was.y * scale)
        end
    end
end

-- The top menu's buttons, from the first one's left edge to the last one's right edge.
local function BarSpan()
    local bar = MAIN_MENU_KEYBOARD.categoryBar
    if not bar then return end
    local left, right
    for i = 1, bar:GetNumChildren() do
        local child = bar:GetChild(i)
        if child and not child:IsHidden() then
            left = zo_min(left or child:GetLeft(), child:GetLeft())
            right = zo_max(right or child:GetRight(), child:GetRight())
        end
    end
    return left or bar:GetLeft(), right or bar:GetRight()
end

-- The top menu is in the middle of the screen: on a wide screen the bag's kind of window, at the right
-- edge, is clear of it and starts higher.
local function TopFor(control)
    if not topBar then return ROOM_FREE end
    if not (panelShown and BESIDE[control:GetName()]) then return ROOM_BAR end
    local _, right = BarSpan()
    local panelLeft = ZO_SharedRightPanelBackground:GetLeft()
    local clear = right ~= nil and right + BAR_GAP < panelLeft
    return clear and ROOM_BESIDE or ROOM_BAR
end

-- kind: STRETCH reaches from top to bottom, RIDE keeps its height and goes up with the top.
local function Place(control, kind, grow)
    local place = GamePlace(control)
    if not place then return end
    local top = TopFor(control)
    local corners = CORNERS[place.point]
    local fromTop = top + place.y - GAME_BG_TOP
    control:ClearAnchors()
    if not grow then
        control:SetAnchor(place.point, GuiRoot, place.point, place.x, place.y)
    elseif kind == RIDE then
        control:SetAnchor(place.point, GuiRoot, corners[1], place.x, fromTop)
    else
        local half = place.height / 2
        control:SetAnchor(corners[1], GuiRoot, corners[1], place.x, fromTop - half)
        control:SetAnchor(corners[2], GuiRoot, corners[2], place.x, place.y + half - GAME_BG_BOTTOM - roomBelow)
    end
    if kind == RIDE then return end
    local height = place.height
    if grow then
        height = height + GuiRoot:GetHeight() - top - roomBelow - GAME_BG_HEIGHT
    else
        control:SetHeight(height)
    end
    if kind == ART then FitArt(control, height / place.height) end
end

local function PlaceAll(names, kind, grow)
    for _, name in ipairs(names) do
        local control = _G[name]
        if control then Place(control, kind, grow) end
    end
end

-- The panel beside the character's numbers hangs on that window and has a fixed height of its own.
local function FitSidePanel(grow)
    local panel, window = ZO_AdvancedStatsPanel, ZO_StatsPanel
    if not (panel and GamePlace(window)) then return end
    panel:ClearAnchors()
    panel:SetAnchor(TOPRIGHT, window, TOPLEFT)
    if grow then
        panel:SetAnchor(BOTTOMRIGHT, window, BOTTOMLEFT, 0, SIDE_PANEL_BELOW)
    else
        panel:SetHeight(SIDE_PANEL_HEIGHT)
    end
end

-- With the game's top menu on screen the windows start under it, without it near the screen's top.
local function FitPanel()
    roomBelow = ROOM_BELOW - QOL.KeyBarSaving()
    growing = tall and GuiRoot:GetHeight() - ROOM_BAR - roomBelow > GAME_BG_HEIGHT
    PlaceAll(BACKGROUNDS, ART, growing)
    PlaceAll(WINDOWS, STRETCH, growing)
    PlaceAll(FIXED, RIDE, growing)
    for _, control in ipairs(found) do Place(control, STRETCH, growing) end
    FitSidePanel(growing)
end

-- Other addons build windows on the game's own right-hand footprint (same spot, same size) and show them
-- on the game's background. Such a window is found when its screen first shows and grows like the game's.
local function OnFootprint(control)
    if type(control) ~= "userdata" or seen[control] or named[control:GetName()] then return false end
    seen[control] = true
    local place = GamePlace(control)
    return place and place.point == RIGHT and place.y == FOOT_Y and place.height == FOOT_HEIGHT
end

local function FindWindows(scene, _, newState)
    if not tall or newState ~= SCENE_SHOWING then return end
    for _, fragment in ipairs(scene.fragments) do
        if OnFootprint(fragment.control) then
            found[#found + 1] = fragment.control
            Place(fragment.control, STRETCH, growing)
        end
    end
end

local function WatchScenes()
    if scenesWatched then return end
    scenesWatched = true
    for _, names in ipairs({ BACKGROUNDS, WINDOWS, FIXED }) do
        for _, name in ipairs(names) do named[name] = true end
    end
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", FindWindows)
end

local function OnPanelState(_, state)
    local shown = state == SCENE_FRAGMENT_SHOWING or state == SCENE_FRAGMENT_SHOWN
    if shown == panelShown then return end
    panelShown = shown
    if tall and topBar then FitPanel() end
end

local function WatchTopBar()
    if barWatched then return end
    barWatched = true
    local panel = RIGHT_PANEL_BG_FRAGMENT
    panelShown = panel:IsShowing()
    panel:RegisterCallback("StateChange", OnPanelState)
    local bar = MAIN_MENU_KEYBOARD.categoryBarFragment
    topBar = bar:IsShowing()
    bar:RegisterCallback("StateChange", function(_, state)
        local showing = state == SCENE_FRAGMENT_SHOWING
        if not (showing or state == SCENE_FRAGMENT_HIDDEN) or showing == topBar then return end
        topBar = showing
        if tall then FitPanel() end
    end)
end

local function WatchScreenSize(on)
    if on == resizing then return end
    resizing = on
    if on then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_SCREEN_RESIZED, FitPanel)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_SCREEN_RESIZED)
    end
end

-- The price with its coin, the condition and the stack count get the name's size.
local function FitNumbers(row)
    local slim = rowHeight < SLIM_FONT_UNDER
    for _, name in ipairs(NUMBER_LABELS) do
        local label = row:GetNamedChild(name)
        if label then label:SetFont(slim and SLIM_FONT or GAME_FONT) end
    end
    local count = row:GetNamedChild("ButtonStackCount")
    if count then count:SetFont(slim and SLIM_COUNT_FONT or GAME_COUNT_FONT) end
end

-- One row: the icon, the status icon, the name and the numbers follow the row's height.
local function FitRow(row)
    -- The game gives the price its own font again each time it fills a row.
    if row.furyRowHeight then FitNumbers(row) end
    if (row.furyRowHeight or GAME_ROW) == rowHeight then
        -- another addon's heading row of the game's height sets its own height again at each fill
        if row.furyRowHeight then row:SetHeight(rowHeight) end
        return
    end
    row.furyRowHeight = rowHeight
    row:SetHeight(rowHeight)
    local icon = row:GetNamedChild("Button")
    if icon then
        local size = zo_min(ICON_MAX, rowHeight - ICON_MARGIN)
        icon:SetDimensions(size, size)
        icon:ClearAnchors()
        icon:SetAnchor(CENTER, row, TOPLEFT, ICON_X, rowHeight / 2)
    end
    local status = row:GetNamedChild("Status")
    if status then
        status:ClearAnchors()
        status:SetAnchor(TOPLEFT, row, TOPLEFT, 0, (rowHeight - STATUS_SIZE) / 2)
    end
    local name = row:GetNamedChild("Name")
    if name then name:SetFont(rowHeight < SLIM_FONT_UNDER and SLIM_FONT or GAME_FONT) end
    FitNumbers(row)
end

-- A list's row type is watched once: from then on each row is fitted when the game fills it.
local function Watch(list, typeId)
    local dataType = ZO_ScrollList_GetDataTypeTable(list, typeId)
    if not dataType or dataType.furyWatched then return end
    dataType.furyWatched = true
    local fill = dataType.setupCallback
    dataType.setupCallback = function(row, ...)
        fill(row, ...)
        FitRow(row)
    end
    watched[#watched + 1] = { list = list, typeId = typeId }
end

local function WatchGameRows(list)
    -- A game window that builds its list at its first opening has none yet.
    if not list then return end
    for typeId, dataType in pairs(list.dataTypes) do
        if dataType.height == GAME_ROW then Watch(list, typeId) end
    end
end

-- The quickslot window builds its list the first time it opens: its rows are watched then.
local function WatchQuickslots()
    if QUICKSLOT_KEYBOARD.list then
        WatchGameRows(QUICKSLOT_KEYBOARD.list)
        return
    end
    SecurePostHook(QUICKSLOT_KEYBOARD, "OnDeferredInitialize", function(window)
        local first = #watched + 1
        WatchGameRows(window.list)
        if rowHeight == GAME_ROW then return end
        for i = first, #watched do
            ZO_ScrollList_UpdateDataTypeHeight(window.list, watched[i].typeId, rowHeight)
        end
    end)
end

-- In the bag lists only the game's own item rows: other addons add rows of their own there.
local function WatchAll()
    for _, inventory in pairs(PLAYER_INVENTORY.inventories) do
        if inventory.listView then Watch(inventory.listView, inventory.listDataType) end
    end
    local windows = { STORE_WINDOW, BUY_BACK_WINDOW, REPAIR_WINDOW, ENCHANTING.inventory,
        SMITHING.refinementPanel.inventory, SMITHING.improvementPanel.inventory, SMITHING.deconstructionPanel.inventory,
        UNIVERSAL_DECONSTRUCTION.deconstructionPanel.inventory }
    for _, window in ipairs(windows) do WatchGameRows(window.list) end
    WatchQuickslots()
end

-- Rows another addon adds to a bag list, such as group headings, get no taller than slimmer item rows.
-- At the game's own row height they keep their own.
local function ExtraHeight(own, height)
    return height == GAME_ROW and own or zo_min(own, height)
end

local function WatchExtra(list, typeId, dataType)
    if dataType.furyWatched then return end
    dataType.furyWatched = true
    local fill, own = dataType.setupCallback, dataType.height
    dataType.setupCallback = function(row, ...)
        fill(row, ...)
        row:SetHeight(ExtraHeight(own, rowHeight))
    end
    watched[#watched + 1] = { list = list, typeId = typeId, own = own }
end

local function WatchExtras()
    for _, inventory in pairs(PLAYER_INVENTORY.inventories) do
        local list = inventory.listView
        for typeId, dataType in pairs(list and list.dataTypes or {}) do
            if typeId ~= inventory.listDataType then WatchExtra(list, typeId, dataType) end
        end
    end
end

local function SetRowHeight(height)
    if height == rowHeight then return end
    if #watched == 0 then WatchAll() end
    WatchExtras()
    rowHeight = height
    for _, entry in ipairs(watched) do
        ZO_ScrollList_UpdateDataTypeHeight(entry.list, entry.typeId, entry.own and ExtraHeight(entry.own, height) or height)
        ZO_ScrollList_Commit(entry.list)
    end
end

-- The game grows an item's icon while the mouse is on it. This sets it straight back.
local function KeepIconsStill()
    if stillIcons then return end
    stillIcons = true
    SecurePostHook("ZO_InventorySlot_SetControlScaledUp", function(control, scaledUp)
        if scaledUp and control and QOL.SV().uiIconStill then
            ZO_InventorySlot_SetControlScaledUp(control, false, true)
        end
    end)
end

-- Another addon may put the bag's search box on the title row. With the shorter top it goes to that
-- row's new place, on the left and level with the title, each time that addon places it again.
local function SearchSpot(home)
    local name = home:GetName()
    local inMail = PLAYER_INVENTORY.appliedLayout == BACKPACK_MAIL_LAYOUT_FRAGMENT.layoutData
    if shortTop and inMail and name == "ZO_PlayerInventory" then return MAIL_SEARCH_Y, MAIL_SEARCH_X end
    if shortTop and BAG_HOMES[name] then return SEARCH_Y, SEARCH_X end
    if fitBanks and BANK_HOMES[name] then return BANK_SEARCH_Y, SEARCH_X end
end

-- In a bank the NAME and VALUE headings hang under the search box's row. With the box taken out, that
-- row has no height and the headings slide up under the filter row: this pins them to their own spot.
local function KeepHeadings(bank, keep)
    local headings = bank:GetNamedChild("SortBy")
    if not headings or (headingsKept[bank] or false) == keep then return end
    headingsKept[bank] = keep
    headings:ClearAnchors()
    if keep then
        headings:SetAnchor(TOPRIGHT, bank, TOPRIGHT, 0, BANK_HEADINGS_Y)
    else
        headings:SetAnchor(TOPRIGHT, bank:GetNamedChild("SearchDivider"), BOTTOMRIGHT)
    end
end

local function PlaceSearch(search)
    local home = search:GetParent()
    local spot, left = SearchSpot(home)
    if not spot then return end
    if BANK_HOMES[home:GetName()] then KeepHeadings(home, true) end
    local _, point, to, toPoint, x, y = search:GetAnchor(0)
    local second = search:GetAnchor(1)
    if point == LEFT and not second and x == left and y == spot then return end
    if point ~= LEFT then gameSearch[search] = { point = point, to = to, toPoint = toPoint, x = x, y = y } end
    search:ClearAnchors()
    search:SetAnchor(LEFT, home, TOPLEFT, left, spot)
end

local function FitSearch(search)
    if not search then return end
    if not searchWatched[search] then
        searchWatched[search] = true
        search:SetHandler("OnRectChanged", PlaceSearch, EVENT_NAME)
    end
    local home = search:GetParent()
    local was = gameSearch[search]
    if SearchSpot(home) then
        PlaceSearch(search)
    elseif was then
        search:ClearAnchors()
        search:SetAnchor(was.point, was.to, was.toPoint, was.x, was.y)
    end
end

-- The bank, house storage and guild bank windows, while any switch of the lists box is on.
local function FitBanks()
    for name in pairs(BANK_HOMES) do
        local bank = GetControl(name)
        if bank then
            FitSearch(GetControl(name, "SearchFiltersTextSearch"))
            if not fitBanks then KeepHeadings(bank, false) end
        end
    end
end

-- Quickslots, currency and quest items: the window and the line under its title row go up by the lift.
local function LiftTabWindow(window, lift)
    local background = ZO_SharedRightPanelBackground
    local _, _, to = window:GetAnchor(0)
    if to ~= background then return end
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, background, TOPLEFT, 0, MENU_ROW - lift)
    window:SetAnchor(BOTTOMLEFT, background, BOTTOMLEFT, 0, TAB_WINDOW_BELOW)
    local divider = window:GetNamedChild("FilterDivider")
    if not divider then return end
    divider:ClearAnchors()
    divider:SetAnchor(TOP, background, TOP, 0, DEFAULT_INVENTORY_FILTER_DIVIDER_TOP_OFFSET_Y - lift)
end

-- The bag's title row (ITEMS and its tabs) sits inside the window, above the filter icons. This makes it
-- smaller, lifts it to just above the window and moves the rest up, through the game's own layout values.
local function FitTop()
    local lift = shortTop and MENU_ROW or 0
    local layout = BACKPACK_MENU_BAR_LAYOUT_FRAGMENT
    layout:SetLayoutValue("inventoryTopOffsetY", MENU_ROW - lift)
    layout:SetLayoutValue("inventoryFilterDividerTopOffsetY", DEFAULT_INVENTORY_FILTER_DIVIDER_TOP_OFFSET_Y - lift)
    local menu = ZO_PlayerInventoryMenu
    local row = shortTop and SMALL_MENU_ROW or MENU_ROW
    menu:GetNamedChild("Bar"):SetScale(row / MENU_ROW)
    menu:SetHeight(row)
    menu:ClearAnchors()
    menu:SetAnchor(TOPRIGHT, ZO_SharedRightPanelBackground, TOPRIGHT, MENU_X, shortTop and -row or 0)
    FitSearch(ZO_PlayerInventorySearchFiltersTextSearch)
    FitSearch(ZO_CraftBagSearchFiltersTextSearch)
    FitSearch(GetControl("ZO_QuickSlot_Keyboard_TopLevel", "SearchFiltersTextSearch"))
    for _, name in ipairs(TAB_WINDOWS) do
        local window = GetControl(name)
        if window then LiftTabWindow(window, lift) end
    end
    -- The game lays the bag out again only when it thinks the layout is new.
    PLAYER_INVENTORY.appliedLayout = nil
end

-- The key bar changed its height.
function QOL.RefitUiLists()
    if tall then FitPanel() end
end

function QOL.RefreshUiLists()
    local sv = QOL.SV()
    local wantTall = sv.uiTallLists == true
    if wantTall ~= tall then
        tall = wantTall
        WatchTopBar()
        if tall then WatchScenes() end
        FitPanel()
        WatchScreenSize(tall)
        if tall then QOL.WatchStations() end
    end
    SetRowHeight(sv.uiSlimRows and sv.uiRowHeight or GAME_ROW)
    if sv.uiIconStill then KeepIconsStill() end
    if (sv.uiShortTop == true) ~= shortTop then
        shortTop = sv.uiShortTop == true
        FitTop()
    end
    local wantBanks = (sv.uiTallLists or sv.uiSlimRows or sv.uiShortTop) == true
    if wantBanks ~= fitBanks then
        fitBanks = wantBanks
        FitBanks()
    end
end

-- Waits for the first loading screen to end and one moment more, so that every addon that sets up
-- its own rows at that same moment has done so first.
function QOL.InitUiLists()
    local sv = QOL.SV()
    if not (sv.uiTallLists or sv.uiSlimRows or sv.uiIconStill or sv.uiShortTop) then return end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Start", EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Start", EVENT_PLAYER_ACTIVATED)
        zo_callLater(QOL.RefreshUiLists, START_WAIT_MS)
    end)
end
