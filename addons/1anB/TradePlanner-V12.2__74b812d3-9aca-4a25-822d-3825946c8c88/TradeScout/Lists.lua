-- The item screen: pages of items to switch on and off for scanning. Opened with /scout items.
-- It draws its own text and takes "ethereal" keys, so no button or list control the game shares is ever made here.
TradeScout = TradeScout or {}
local TS = TradeScout
local Lists = {}
TS.Lists = Lists

local SCENE = "TradeScoutLists"
local ROWS, POLL, FIRST, REPEAT = 10, 40, 380, 90
TS.MAX_ITEMS = 100

local PAGES = {
    { title = "What you scan", note = "Everything that is switched on.", list = nil },
    { title = "Top sellers", note = "Our picks to start from, not a measured ranking.", list = function() return TS.Catalog.sellers end },
    { title = "Materials for gear", note = "What top level gear is made and improved with.", list = function() return TS.Catalog.gear end },
    { title = "Alchemy", note = "Plants, creature parts and solvents.", list = function() return TS.Catalog.alchemy end },
    { title = "Runes, food and furnishing", note = "Materials for glyphs, food and housing.", list = function() return TS.Catalog.goods end },
    { title = "Rare furnishings", note = "Plans players call costly or hard to find.", list = function() return TS.Catalog.furnishings end },
    { title = "Selling in your guilds", note = "By gold over seven days, as of your last send.", list = function() return TS.sv.best end },
    { title = "Everything else", note = "Rare materials, and items you added yourself.", list = nil },
}
local page, at, shown, held, heldAt, moved = 1, {}, false, 0, 0, 0
local scene, window, title, foot
local rows = {}

---Where an item stands on the watch list, or nil.
function Lists.Find(name)
    local low = TS.Lower(name)
    for i, item in ipairs(TS.sv.items) do
        if TS.Lower(item) == low then return i end
    end
end

---Put an item on the watch list or take it off. Returns whether it changed.
function Lists.Set(name, on)
    local i = Lists.Find(name)
    if on == (i ~= nil) then return false end
    if on then
        if #TS.sv.items >= TS.MAX_ITEMS then return false end
        TS.sv.items[#TS.sv.items + 1] = name
    else
        table.remove(TS.sv.items, i)
    end
    return true
end

-- What is switched on when the first page is turned to: an item switched off there stays in sight until the page is left.
local watching = nil
local function Watching()
    if not watching then
        watching = {}
        for i, name in ipairs(TS.sv.items) do watching[i] = name end
    end
    return watching
end

-- rare materials, then whatever is watched and on no other page; an item switched off stays until the screen closes
local extra = {}
local function Rest()
    local out, seen = {}, {}
    for p = 2, #PAGES - 1 do for _, name in ipairs(PAGES[p].list()) do seen[TS.Lower(name)] = true end end
    for _, list in ipairs({ TS.Catalog.rares, extra, TS.sv.items }) do
        for _, name in ipairs(list) do
            if not seen[TS.Lower(name)] then
                seen[TS.Lower(name)] = true
                out[#out + 1] = name
            end
        end
    end
    return out
end
PAGES[1].list, PAGES[#PAGES].list = Watching, Rest
local function Items() return PAGES[page].list() end

local BRIGHT, PLAIN, DIM, BLUE = "FFFFFF", "D9CCD6", "9A8794", "86AFC9"
local function In(colour, text) return "|c" .. colour .. text .. "|r" end
local function Gold(v) return v and TS.Gold(v) or "-" end
local function Span(low, high) return low and high and TS.Gold(low) .. " to " .. TS.Gold(high) or "-" end
local function Ago(t)
    local h = math.floor((GetTimeStamp() - t) / 3600)
    return h < 1 and "just now" or h < 48 and h .. " h ago" or math.floor(h / 24) .. " days ago"
end

-- the upper line of an item is ours, the lower what TSC showed; a dash stands where nothing is known
local function DrawRow(row, name, here)
    if not name then
        for _, cell in ipairs(row) do cell:SetText("") end
        return
    end
    local on = Lists.Find(name)
    local s, said = TS.Stats.Listed(name), TS.sv.said[TS.Lower(name)] or {}
    local c = here and BRIGHT or on and PLAIN or DIM
    local function Two(ours, theirs) return In(c, ours) .. "\n" .. In(BLUE, theirs) end
    s = s or {}
    row[1]:SetText(In(c, (here and "> " or "   ") .. name) .. "\n" .. (on and In("6FE0B0", "      ON") or In(DIM, "      off")))
    row[2]:SetText(Two("Ours", "TSC"))
    row[3]:SetText(Two(Gold(s.average), Gold(said.a and said.a / 100)))
    row[4]:SetText(Two(Gold(s.median), "-"))
    row[5]:SetText(Two(Span(s.low, s.high), Span(said.l and said.l / 100, said.h and said.h / 100)))
    row[6]:SetText(Two(s.n and s.n .. (s.more and "+" or "") or "-", ""))
    row[7]:SetText(Two(Gold(s.least), ""))
    row[8]:SetText(Two(Gold(s.most), ""))
end

---How long a scan of so many items takes, from the last one on this console.
local function ScanTime()
    local s = TS.sv.lastScan
    local each = s and s.searches and s.searches > 4 and s.ms / s.searches / 1000 or 3
    local seconds = each * #TS.sv.items
    return seconds < 90 and string.format("about %d seconds", seconds) or string.format("about %d minutes", math.floor(seconds / 60 + 0.5))
end

local function DrawFoot(name)
    local lines = {}
    if not name then
        lines[1] = In(PLAIN, page == 1 and "Nothing is switched on. Turn the page with R1 and pick some items." or "Nothing here yet. It fills after a send, once the game has handed over sales from your guilds.")
    else
        local s, said, sold = TS.Stats.Listed(name), TS.sv.said[TS.Lower(name)], TS.sv.sold[TS.Lower(name)]
        lines[1] = In(PLAIN, s and string.format("Seen at %d trader%s, last %s. Lowest at %s, highest at %s.", s.traders, s.traders == 1 and "" or "s", Ago(s.last), s.at, s.over)
            or Lists.Find(name) and "Not seen for sale in the last three days. Scan a trader to fill this in." or "Not scanned. Switch it on, then scan a trader.")
        lines[2] = In(PLAIN, (sold and string.format("Sold in your guilds, 30 days: %d sales, average %s, median %s, mostly %s.", sold.n, TS.Gold(sold.a / 100), TS.Gold(sold.m / 100), Span(sold.l / 100, sold.h / 100)) or "Sold in your guilds: none known yet.")
            .. (said and " TSC read " .. Ago(said.t) .. "." or TS.sv.tsc and " TSC: stop on a listing of it once." or " TSC: type /scout tsc on first."))
    end
    lines[#lines + 1] = string.format("X  on or off     Square  whole page     L1 R1  page     L2 R2  jump     O  back      %d of %d on, a scan takes %s", #TS.sv.items, TS.MAX_ITEMS, ScanTime())
    foot:SetText(table.concat(lines, "\n"))
end

local function Draw()
    local p, items = PAGES[page], Items()
    at[page] = math.max(1, math.min(at[page] or 1, #items))
    local on = 0
    for _, name in ipairs(items) do if Lists.Find(name) then on = on + 1 end end
    title:SetText(string.format("%s   |cD9B9D0%d/%d|r\n|cD9B9D0%d of %d on. %s Prices for one, from listings seen in the last 3 days.|r", p.title, page, #PAGES, on, #items, p.note))
    local first = math.max(1, math.min(at[page] - math.floor(ROWS / 2), #items - ROWS + 1))
    for i, row in ipairs(rows) do DrawRow(row, items[first + i - 1], first + i - 1 == at[page]) end
    DrawFoot(items[at[page]])
end

local function Move(by)
    local n = #Items()
    if n == 0 then return end
    local was = at[page] or 1
    at[page] = math.max(1, math.min(n, was + by))
    if at[page] ~= was then
        PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
        Draw()
    end
end
local function Turn(by)
    page = (page - 1 + by) % #PAGES + 1
    watching = nil
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    Draw()
end
local function Keep(name) if page == #PAGES then extra[#extra + 1] = name end end

local function Toggle()
    local name = Items()[at[page] or 1]
    if not name then return end
    Keep(name)
    if not Lists.Set(name, Lists.Find(name) == nil) then return foot:SetText("The list is full at " .. TS.MAX_ITEMS .. " items. Switch something off first.") end
    PlaySound(SOUNDS.DEFAULT_CLICK)
    Draw()
end
local function All()
    local names, on = {}, false
    for i, name in ipairs(Items()) do
        names[i] = name
        if not Lists.Find(name) then on = true end
    end
    for _, name in ipairs(names) do
        Keep(name)
        Lists.Set(name, on)
    end
    PlaySound(SOUNDS.DEFAULT_CLICK)
    Draw()
end

local function Hold(way)
    return function(up)
        held = up and 0 or way
        if not up then
            heldAt, moved = GetGameTimeMilliseconds(), 0
            Move(way)
        end
    end
end

local function Key(keybind, fn, both)
    return { name = "Trade Scout", keybind = keybind, ethereal = true, handlesKeyUp = both, callback = TS.Guard(fn) }
end
local KEYS = {
    Key("UI_SHORTCUT_PRIMARY", Toggle), Key("UI_SHORTCUT_SECONDARY", All),
    Key("UI_SHORTCUT_NEGATIVE", function() SCENE_MANAGER:ShowBaseScene() end),
    Key("UI_SHORTCUT_LEFT_SHOULDER", function() Turn(-1) end), Key("UI_SHORTCUT_RIGHT_SHOULDER", function() Turn(1) end),
    Key("UI_SHORTCUT_LEFT_TRIGGER", function() Move(-10) end), Key("UI_SHORTCUT_RIGHT_TRIGGER", function() Move(10) end),
    Key("UI_SHORTCUT_INPUT_UP", Hold(-1), true), Key("UI_SHORTCUT_INPUT_DOWN", Hold(1), true),
}

-- the stick has no key of its own, so it is read; a held direction repeats
local stick = 0
local function Poll()
    local y = GetGamepadLeftStickY(true)
    local way = y > 0.5 and -1 or y < -0.5 and 1 or 0
    if way ~= stick then
        stick = way
        Hold(way)(way == 0)
    elseif held ~= 0 then
        local now = GetGameTimeMilliseconds()
        if now - heldAt > FIRST and now - moved > REPEAT then
            moved = now
            Move(held)
        end
    end
end

local function OnShown()
    if shown then return end
    shown, held, stick, extra, watching = true, 0, 0, {}, nil
    Draw()
    for _, key in ipairs(KEYS) do
        if not KEYBIND_STRIP:HasKeybindButton(key) then KEYBIND_STRIP:AddKeybindButton(key) end
    end
    EVENT_MANAGER:RegisterForUpdate("TradeScoutLists", POLL, TS.Guard(Poll))
end
local function OnHiding()
    if not shown then return end
    shown = false
    EVENT_MANAGER:UnregisterForUpdate("TradeScoutLists")
    for _, key in ipairs(KEYS) do
        if KEYBIND_STRIP.keybinds[key.keybind] == key then KEYBIND_STRIP:RemoveKeybindButton(key) end
    end
end

local function Label(name, font, x, y, width, height, right)
    local l = WINDOW_MANAGER:CreateControl(name, window, CT_LABEL)
    l:SetFont(font)
    l:SetDimensions(width, height)
    l:SetAnchor(TOPLEFT, window, TOPLEFT, x, y)
    if right then l:SetHorizontalAlignment(TEXT_ALIGN_RIGHT) end
    return l
end
local LEFT, TOP, HIGH = 36, 152, 62
local COLUMNS = { { "Item", 470 }, { "", 70 }, { "Average", 150, true }, { "Median", 150, true }, { "Usual range", 290, true }, { "Listed", 110, true }, { "Lowest", 160, true }, { "Highest", 170, true } }
local function Build()
    window = WINDOW_MANAGER:CreateTopLevelWindow("TradeScoutListsWindow")
    window:SetDimensions(1640, 900)
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 140, 60)
    window:SetHidden(true)
    local back = WINDOW_MANAGER:CreateControl("TradeScoutListsBack", window, CT_BACKDROP)
    back:SetCenterColor(0.05, 0.02, 0.06, 0.95)
    back:SetEdgeColor(0.42, 0.23, 0.39, 1)
    back:SetEdgeTexture("", 1, 1, 2)
    back:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    back:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, 0, 0)
    title = Label("TradeScoutListsTitle", "ZoFontGamepad27", LEFT, 24, 1570, 74)
    foot = Label("TradeScoutListsFoot", "ZoFontGamepad22", LEFT, TOP + ROWS * HIGH + 14, 1570, 100)
    for i = 0, ROWS do
        local x, row = LEFT, {}
        for c, column in ipairs(COLUMNS) do
            local l = Label(string.format("TradeScoutLists%d_%d", i, c), "ZoFontGamepad22", x, i == 0 and TOP - 38 or TOP + (i - 1) * HIGH, column[2], i == 0 and 30 or HIGH, column[3])
            if i == 0 then l:SetText(In("D9B9D0", column[1])) end
            -- a long name is cut at the end of its line, so it can't push the line below it down
            if c == 1 and i > 0 then l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
            row[c] = l
            x = x + column[2]
        end
        if i > 0 then rows[i] = row end
    end
    scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    local fragment = ZO_SimpleSceneFragment:New(window)
    fragment:RegisterCallback("StateChange", TS.Guard(function(_, state)
        if state == SCENE_FRAGMENT_HIDING or state == SCENE_FRAGMENT_HIDDEN then OnHiding() end
    end))
    scene:AddFragment(fragment)
    -- keys go in only once the whole scene is up
    scene:RegisterCallback("StateChange", TS.Guard(function(_, state) if state == SCENE_SHOWN then OnShown() end end))
end

local WAITING = "TradeScoutListsWait"

-- Only the normal game view, and nothing in it that the game alone may end.
local function Ready()
    return SCENE_MANAGER:IsShowingBaseScene() and not SCENE_MANAGER:GetNextScene() and not IsGameCameraSiegeControlled() and not IsUnitDead("player")
end

---Open the screen over the normal game view. It never opens over a game menu: closing it would make that menu show
---again from add-on code, and a menu shown so fails on the first call the game keeps to itself.
function Lists.Open()
    EVENT_MANAGER:UnregisterForUpdate(WAITING)
    if shown then return end
    if GetInteractionType() == INTERACTION_TRADINGHOUSE then return TS.Show("Leave the trader first, then open your lists.", 6) end
    if not IsInGamepadPreferredMode() then return TS.Say("The item screen needs gamepad mode.") end
    if not scene then Build() end
    if Ready() then return SCENE_MANAGER:Show(SCENE) end
    TS.Show("Go back to the game and your item list opens.", 20)
    local tries = 0
    EVENT_MANAGER:RegisterForUpdate(WAITING, 250, TS.Guard(function()
        tries = tries + 1
        local ready = Ready()
        if ready or tries >= 80 or GetInteractionType() ~= INTERACTION_NONE then EVENT_MANAGER:UnregisterForUpdate(WAITING) end
        if ready then
            TS.Show("")
            SCENE_MANAGER:Show(SCENE)
        end
    end))
end
