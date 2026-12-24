-- The item screen: pages of items to switch on and off for scanning. Opened with /scout items.
-- It draws its own text and takes "ethereal" keys, so no button or list control the game shares is ever made here.
TradeScout = TradeScout or {}
local TS = TradeScout
local Lists = {}
TS.Lists = Lists

local SCENE = "TradeScoutLists"
local ROWS, POLL, FIRST, REPEAT = 15, 40, 380, 90
TS.MAX_ITEMS = 100

local PAGES = {
    { title = "Top sellers", note = "Our picks to start from. Real sales show on the third page.", list = function() return TS.Catalog.sellers end },
    { title = "Rare furnishings", note = "Plans players call costly or hard to find.", list = function() return TS.Catalog.furnishings end },
    { title = "Selling in your guilds", note = "By gold over seven days, as of your last send.", list = function() return TS.sv.best end },
    { title = "Everything else", note = "Rare materials, and items you added yourself.", list = nil },
}
local page, at, shown, held, heldAt, moved = 1, {}, false, 0, 0, 0
local scene, window, title, body, foot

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

-- rare materials, then whatever is watched and on no other page; an item switched off stays until the screen closes
local extra = {}
local function Rest()
    local out, seen = {}, {}
    for p = 1, 3 do for _, name in ipairs(PAGES[p].list()) do seen[TS.Lower(name)] = true end end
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
local function Items() return PAGES[page].list and PAGES[page].list() or Rest() end

local function Draw()
    local p, items = PAGES[page], Items()
    at[page] = math.max(1, math.min(at[page] or 1, #items))
    local on = 0
    for _, name in ipairs(items) do if Lists.Find(name) then on = on + 1 end end
    title:SetText(string.format("%s\n|cD9B9D0%d of %d on. Page %d of %d. %s|r", p.title, on, #items, page, #PAGES, p.note))
    local first = math.max(1, math.min(at[page] - math.floor(ROWS / 2), #items - ROWS + 1))
    local today, lines = math.floor(GetTimeStamp() / 86400), {}
    for i = first, math.min(#items, first + ROWS - 1) do
        local name, here = items[i], i == at[page]
        local watched = Lists.Find(name)
        local usual = TS.Scan.Usual(name, today + 1)
        lines[#lines + 1] = string.format("|c%s%s %s   %s%s|r", here and "FFFFFF" or watched and "C9B8C6" or "85707F", here and ">" or "  ", watched and "ON " or "off", name,
            usual and "   " .. TS.Gold(usual) or "")
    end
    if #items == 0 then lines[1] = "|cC9B8C6Nothing here yet. It fills after a send, once the game has\nhanded over sales from your guilds.|r" end
    body:SetText(table.concat(lines, "\n"))
    foot:SetText(string.format("X  on or off     Square  whole page     L1 R1  page     L2 R2  jump     O  back\n%d of %d items watched. More items make a scan longer.", #TS.sv.items, TS.MAX_ITEMS))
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
    shown, held, stick, extra = true, 0, 0, {}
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

local function Label(name, font, width, y)
    local l = WINDOW_MANAGER:CreateControl(name, window, CT_LABEL)
    l:SetFont(font)
    l:SetWidth(width)
    l:SetAnchor(TOPLEFT, window, TOPLEFT, 40, y)
    return l
end
local function Build()
    window = WINDOW_MANAGER:CreateTopLevelWindow("TradeScoutListsWindow")
    window:SetDimensions(960, 860)
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 90, 60)
    window:SetHidden(true)
    local back = WINDOW_MANAGER:CreateControl("TradeScoutListsBack", window, CT_BACKDROP)
    back:SetCenterColor(0.05, 0.02, 0.06, 0.94)
    back:SetEdgeColor(0.42, 0.23, 0.39, 1)
    back:SetEdgeTexture("", 1, 1, 2)
    back:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    back:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, 0, 0)
    title = Label("TradeScoutListsTitle", "ZoFontGamepad27", 880, 28)
    body = Label("TradeScoutListsBody", "ZoFontGamepad27", 880, 130)
    foot = Label("TradeScoutListsFoot", "ZoFontGamepad22", 880, 760)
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
