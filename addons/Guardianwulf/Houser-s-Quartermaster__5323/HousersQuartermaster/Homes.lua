-- Houser's Quartermaster: your homes, with a tick for the ones you use as storehouses.
-- Reads only. Travel happens only when you press Visit.

local HQ = HousersQuartermaster
local H = {}
HQ.Homes = H

local ROWS, ROW_H = 14, 32
local LIVED_IN = 100      -- with this many furnishings or more, he asks before he calls it a storehouse
local win, icon
local rows, page, list = {}, 1, {}
local SORTS = { "A to Z", "Emptiest first", "Storehouses first" }
local said   -- his answer to the last tick, shown until the window is used again

-- every home this account owns
function H.Collect()
    local homes = {}
    for i = 1, GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_HOUSE) do
        local id = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_HOUSE, i)
        if id and id ~= 0 and IsCollectibleUnlocked(id) then
            local houseId = GetCollectibleReferenceId(id)
            homes[#homes + 1] = {
                houseId = houseId,
                name = zo_strformat("<<1>>", GetCollectibleName(id)),
                nick = GetCollectibleNickname(id),
                listed = IsHouseListed(houseId),           -- open to visitors on Home Tours
                count = GetHouseFurnitureCount(houseId),   -- nil until the game has told us
            }
        end
    end
    local sort, stores = HQ.sv.homesSort or 1, HQ.sv.storehouses
    table.sort(homes, function(a, b)
        if sort == 3 and (stores[a.houseId] == true) ~= (stores[b.houseId] == true) then return stores[a.houseId] == true end
        if sort == 2 then
            local x, y = a.count or math.huge, b.count or math.huge
            if x ~= y then return x < y end
        end
        if a.name ~= b.name then return a.name < b.name end
        return a.houseId < b.houseId
    end)
    return homes
end

-- Tick: he may work there. Untick: the house has become a home, and everything
-- he keeps about it as a storehouse must be forgotten here too.
function H.SetStorehouse(home, isStore, certain)
    win.sure:SetHidden(true)
    -- a locked home, or one receiving visitors on Home Tours, can't be ticked by mistake
    if isStore and (HQ.sv.locked[home.houseId] or home.listed) then
        said = HQ.Say(HQ.sv.locked[home.houseId] and "lockedtick" or "tourtick", { house = home.name })
        return H.Refresh()
    end
    -- a house full of furniture may be somebody's finished work (nil: the game has not told us how full it is)
    if isStore and not certain and (home.count == nil or home.count >= LIVED_IN) then
        win.sure.home = home
        win.sure.text:SetText(HQ.Say(home.count and "tickask" or "tickunknown", { house = home.name, n = HQ.Plural(home.count or 0, "furnishing", "furnishings") }))
        win.sure:SetHidden(false)
        return H.Refresh()       -- the tick waits for your answer
    end
    HQ.sv.storehouses[home.houseId] = isStore and true or nil
    if not isStore then HQ.Yard.Forget(home.houseId) end
    said = HQ.Say(isStore and "store" or "grad", { house = home.name })
    H.Refresh()              -- first show the answer, then see to the buttons
    HQ.Circle.Refresh()
end

-- Lock: hands off for good. It can't be ticked, and he won't work there even if it was.
function H.SetLocked(home, locked)
    win.sure:SetHidden(true)
    HQ.sv.locked[home.houseId] = locked and true or nil
    if locked and HQ.sv.storehouses[home.houseId] then
        HQ.sv.storehouses[home.houseId] = nil
        HQ.Yard.Forget(home.houseId)
    end
    said = HQ.Say(locked and "locked" or "unlocked", { house = home.name })
    HQ.Circle.Refresh()
    H.Refresh()
end

-- every home you have not ticked, in one press
function H.LockTheRest()
    local n = 0
    for _, home in ipairs(H.Collect()) do
        if not HQ.sv.storehouses[home.houseId] and not HQ.sv.locked[home.houseId] then
            HQ.sv.locked[home.houseId] = true
            n = n + 1
        end
    end
    said = HQ.Say("lockedrest", { n = HQ.Plural(n, "home", "homes") })
    H.Refresh()
end

local function Visit(home)
    if home.houseId == GetCurrentZoneHouseId() then
        if HQ.Yard.Here() then win:SetHidden(true); HQ.Yard.Report(true) end
        return
    end
    if not CanJumpToHouseFromCurrentLocation() then
        win.line:SetText("We cannot travel from here just now, " .. HQ.Title() .. ".")
        return
    end
    win:SetHidden(true)
    RequestJumpToHouse(home.houseId, false)
end

function H.Refresh()
    if not win or win:IsHidden() then return end
    list = H.Collect()
    local pages = math.max(1, math.ceil(#list / ROWS))
    page = math.min(math.max(page, 1), pages)
    local ticked, here = 0, GetCurrentZoneHouseId()
    local onTour
    for _, home in ipairs(list) do
        if HQ.sv.storehouses[home.houseId] then
            ticked = ticked + 1
            if home.listed then onTour = onTour or home end
        end
    end

    if said then
        win.line:SetText(said)
    elseif #list == 0 then
        win.line:SetText("I find no properties in your name, " .. HQ.Title() .. ".")
    elseif onTour then
        win.line:SetText("I hear " .. onTour.name .. " is receiving visitors on Home Tours, " .. HQ.Title() .. ". Untick it, if it is no longer a storehouse.")
    elseif ticked == 0 then
        win.line:SetText(HQ.Say("homes", { homes = #list }))
    else
        win.line:SetText(ticked .. (ticked == 1 and " storehouse" or " storehouses") .. " on my list, " .. HQ.Title() .. ". I shall leave the other households alone.")
    end
    win.page:SetText("Page " .. page .. " of " .. pages)
    win.prev:SetEnabled(page > 1)
    win.next:SetEnabled(page < pages)
    win.rest:SetText(HQ.Say("restbutton"))
    win.sort:SetText(SORTS[HQ.sv.homesSort or 1])
    win.guild:SetText(HQ.Warehouse.GuildName() and "Warehouse: " .. HQ.Warehouse.GuildName() or "Guild warehouse...")

    local asked = not win.sure:IsHidden()
    for i, row in ipairs(rows) do
        local home = list[(page - 1) * ROWS + i]
        row.home = home
        -- the homes behind his question step aside, or their names show through it
        row:SetHidden(home == nil or asked and i >= 5 and i <= 10)
        if home then
            local label = home.name
            if home.nick ~= "" and home.nick ~= home.name then label = label .. "  |cC5A45A" .. home.nick .. "|r" end
            if home.listed then label = label .. "  |c9FD6FF(on tour)|r" end
            local locked = HQ.sv.locked[home.houseId] == true
            row.name:SetText(label)
            row.name:SetAlpha(locked and 0.55 or 1)
            row.check:SetAlpha(locked and 0.3 or 1)
            row.lock:SetText(locked and "Unlock" or "Lock")
            row.count:SetText(home.count == nil and "?" or (home.count == 0 and "|c7FD67Fempty|r" or tostring(home.count)))
            ZO_CheckButton_SetCheckState(row.check, HQ.sv.storehouses[home.houseId] == true)
            local store = HQ.sv.storehouses[home.houseId]
            row.visit:SetText(home.houseId ~= here and "Visit" or store and "Count" or "Here")
            row.visit:SetEnabled(home.houseId ~= here or store == true)
        end
    end
end

local function Label(parent, font, width, ...)
    local l = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    l:SetFont(font)
    if width then l:SetWidth(width) end
    l:SetAnchor(...)
    return l
end

local function Button(name, text, width, onClick, ...)
    local b = CreateControlFromVirtual("HousersQuartermasterHomes" .. name, win, "ZO_DefaultButton")
    b:SetDimensions(width, 28)
    b:ClearAnchors()
    b:SetAnchor(...)
    b:SetText(text)
    b:SetHandler("OnClicked", onClick)
    return b
end

local function Build()
    win = WINDOW_MANAGER:CreateTopLevelWindow("HousersQuartermasterHomes")
    H.win = win
    win:SetDimensions(770, 654)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    win:SetDrawLevel(20)             -- above whatever else lies about on the screen
    win:SetHidden(true)
    -- a solid back, so whatever is behind the window doesn't show through the words
    local back = WINDOW_MANAGER:CreateControl("HousersQuartermasterHomesBack", win, CT_BACKDROP)
    back:SetAnchorFill(win)
    back:SetCenterColor(0.02, 0.02, 0.03, 1)
    back:SetEdgeColor(0, 0, 0, 0)
    local bg = CreateControlFromVirtual("HousersQuartermasterHomesBG", win, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(win)
    local close = CreateControlFromVirtual("HousersQuartermasterHomesClose", win, "ZO_CloseButton")
    close:ClearAnchors()
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -14, 14)
    close:SetHandler("OnClicked", function() win:SetHidden(true) end)

    local title = Label(win, "ZoFontWinH2", nil, TOPLEFT, win, TOPLEFT, 20, 12)
    title:SetText("Your homes")
    win.line = Label(win, "ZoFontGame", 720, TOPLEFT, win, TOPLEFT, 20, 48)
    Label(win, "ZoFontGameSmall", nil, TOPLEFT, win, TOPLEFT, 20, 92):SetText("STORE")
    Label(win, "ZoFontGameSmall", nil, TOPLEFT, win, TOPLEFT, 68, 92):SetText("HOME")
    Label(win, "ZoFontGameSmall", nil, TOPLEFT, win, TOPLEFT, 490, 92):SetText("PIECES")

    for i = 1, ROWS do
        local row = WINDOW_MANAGER:CreateControl("HousersQuartermasterHomesRow" .. i, win, CT_CONTROL)
        row:SetDimensions(730, ROW_H)
        row:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 110 + (i - 1) * ROW_H)
        row.check = CreateControlFromVirtual("HousersQuartermasterHomesCheck" .. i, row, "ZO_CheckButton")
        row.check:SetAnchor(LEFT, row, LEFT, 10, 0)
        ZO_CheckButton_SetToggleFunction(row.check, function(_, checked)
            if row.home then
                H.SetStorehouse(row.home, checked)
            end
        end)
        -- the box is small: the whole line up to the buttons does the same
        row.hit = WINDOW_MANAGER:CreateControl("HousersQuartermasterHomesHit" .. i, row, CT_CONTROL)
        row.hit:SetDimensions(530, ROW_H)
        row.hit:SetAnchor(LEFT, row, LEFT, 0, 0)
        row.hit:SetMouseEnabled(true)
        row.hit:SetHandler("OnMouseUp", function(_, button, inside)
            if inside and button == MOUSE_BUTTON_INDEX_LEFT and row.home then H.SetStorehouse(row.home, not HQ.sv.storehouses[row.home.houseId]) end
        end)
        row.check:SetMouseEnabled(false)
        row.name = Label(row, "ZoFontGame", 410, LEFT, row, LEFT, 48, 0)
        row.name:SetMaxLineCount(1)
        row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        row.count = Label(row, "ZoFontGame", 70, LEFT, row, LEFT, 470, 0)
        row.visit = CreateControlFromVirtual("HousersQuartermasterHomesVisit" .. i, row, "ZO_DefaultButton")
        row.visit:SetDimensions(90, 26)
        row.visit:ClearAnchors()
        row.visit:SetAnchor(RIGHT, row, RIGHT, 0, 0)
        row.visit:SetHandler("OnClicked", function() if row.home then Visit(row.home) end end)
        row.lock = CreateControlFromVirtual("HousersQuartermasterHomesLock" .. i, row, "ZO_DefaultButton")
        row.lock:SetDimensions(86, 26)
        row.lock:ClearAnchors()
        row.lock:SetAnchor(RIGHT, row, RIGHT, -96, 0)
        row.lock:SetHandler("OnClicked", function() if row.home then H.SetLocked(row.home, not HQ.sv.locked[row.home.houseId]) end end)
        rows[i] = row
    end

    win.sort = Button("Sort", "", 150, function()
        HQ.sv.homesSort = (HQ.sv.homesSort or 1) % #SORTS + 1
        said, page = nil, 1
        H.Refresh()
    end, BOTTOMLEFT, win, BOTTOMLEFT, 20, -14)
    win.next = Button("Next", "Next", 90, function() said, page = nil, page + 1; H.Refresh() end, BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -14)
    win.prev = Button("Prev", "Previous", 90, function() said, page = nil, page - 1; H.Refresh() end, BOTTOMRIGHT, win, BOTTOMRIGHT, -210, -14)
    win.guild = Button("Guild", "", 230, function() win:SetHidden(true); HQ.Warehouse.Ask(H.Open) end, BOTTOMLEFT, win, BOTTOMLEFT, 180, -14)
    win.rest = Button("Rest", "", 390, H.LockTheRest, BOTTOMLEFT, win, BOTTOMLEFT, 20, -48)
    -- he says it his way, so the plain words are in the tooltip
    win.rest:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -8)
        SetTooltipText(InformationTooltip, "Locks every home you have not ticked. A locked home can't be ticked, and he never works there, until you unlock it.")
    end)
    win.rest:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    win.page = Label(win, "ZoFontGame", nil, BOTTOMRIGHT, win, BOTTOMRIGHT, -116, -18)
end

-- "Are we quite certain?", over the list
local function BuildSure()
    local sure = WINDOW_MANAGER:CreateControl("HousersQuartermasterHomesSure", win, CT_CONTROL)
    win.sure = sure
    sure:SetDimensions(480, 170)
    sure:SetAnchor(CENTER, win, CENTER, 0, 0)
    sure:SetMouseEnabled(true)
    sure:SetDrawLevel(40)
    sure:SetHidden(true)
    local back = WINDOW_MANAGER:CreateControl("HousersQuartermasterHomesSureBack", sure, CT_BACKDROP)
    back:SetAnchorFill(sure)
    back:SetCenterColor(0.02, 0.02, 0.03, 1)
    back:SetEdgeColor(0, 0, 0, 0)
    back:SetDrawLevel(40)
    local bg = CreateControlFromVirtual("HousersQuartermasterHomesSureBG", sure, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(sure)
    bg:SetDrawLevel(41)
    sure.text = Label(sure, "ZoFontGame", 440, TOPLEFT, sure, TOPLEFT, 20, 20)
    sure.text:SetDrawLevel(42)
    local function Answer(name, text, run, ...)
        local b = CreateControlFromVirtual("HousersQuartermasterHomesSure" .. name, sure, "ZO_DefaultButton")
        b:SetDimensions(215, 28)
        b:ClearAnchors()
        b:SetAnchor(...)
        b:SetText(text)
        b:SetDrawLevel(42)
        b:SetHandler("OnClicked", run)
        return b
    end
    sure.yes = Answer("Yes", "It is a storehouse", function() H.SetStorehouse(sure.home, true, true) end, BOTTOMLEFT, sure, BOTTOMLEFT, 20, -16)
    sure.no = Answer("No", "Leave it be", function()
        sure:SetHidden(true)
        said = HQ.Say("tickno", { house = sure.home.name })
        H.Refresh()
    end, BOTTOMRIGHT, sure, BOTTOMRIGHT, -20, -16)
end

function H.Rows() return rows end

function H.Open()
    if not HQ.Setup.IsDone() then return HQ.Setup.Ask(H.Open) end
    if not win then Build(); BuildSure() end
    win.sure:SetHidden(true)
    said, page = nil, 1
    win:SetHidden(false)
    if not SCENE_MANAGER:IsInUIMode() then SCENE_MANAGER:SetInUIMode(true) end
    H.Refresh()
end

-- ---------------------------------------------------------------- the on-screen button (your own homes only)

local function RefreshIcon()
    local view = SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local show = view and GetCurrentZoneHouseId() ~= 0 and IsOwnerOfCurrentHouse()
    icon:SetHidden(not show)
    HQ.Circle.Refresh()
end

local function BuildIcon()
    icon = WINDOW_MANAGER:CreateTopLevelWindow("HousersQuartermasterButton")
    H.icon = icon
    icon:SetDimensions(48, 48)
    icon:SetMouseEnabled(true)
    icon:SetMovable(true)
    icon:SetClampedToScreen(true)
    icon:SetHidden(true)
    local pos = HQ.sv.iconPos
    if pos then icon:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
    else icon:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -320, -150) end
    local tex = WINDOW_MANAGER:CreateControl(nil, icon, CT_TEXTURE)
    tex:SetTexture("EsoUI/Art/Tooltips/icon_house_bank.dds")
    tex:SetAnchorFill(icon)
    local downX, downY
    icon:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, TOP, 0, 8)
        SetTooltipText(InformationTooltip, "Houser's Quartermaster\nClick for your homes. Drag to move.")
    end)
    icon:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    icon:SetHandler("OnMouseDown", function(self) downX, downY = self:GetLeft(), self:GetTop() end)
    icon:SetHandler("OnMouseUp", function(self, _, inside)
        if downX and math.abs(self:GetLeft() - downX) + math.abs(self:GetTop() - downY) > 4 then
            HQ.sv.iconPos = { x = self:GetLeft(), y = self:GetTop() }
        elseif inside then
            ClearTooltip(InformationTooltip)
            if win and not win:IsHidden() then win:SetHidden(true) else H.Open() end
        end
    end)
end

function H.Start()
    HQ.sv.locked = HQ.sv.locked or {}
    BuildIcon()
    for _, name in ipairs({ "hud", "hudui" }) do
        SCENE_MANAGER:GetScene(name):RegisterCallback("StateChange", function() zo_callLater(RefreshIcon, 50) end)
    end
    EVENT_MANAGER:RegisterForEvent("HousersQuartermasterHomes", EVENT_PLAYER_ACTIVATED, function() RefreshIcon(); HQ.Toons.Arrived(); HQ.Yard.Arrived() end)
    EVENT_MANAGER:RegisterForEvent("HousersQuartermasterHomes", EVENT_HOUSE_FURNITURE_COUNT_UPDATED, function()
        -- many can arrive at once: redraw once
        EVENT_MANAGER:RegisterForUpdate("HousersQuartermasterHomesRedraw", 200, function()
            EVENT_MANAGER:UnregisterForUpdate("HousersQuartermasterHomesRedraw")
            H.Refresh()
        end)
    end)
end
