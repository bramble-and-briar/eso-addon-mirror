-- GuildSalesLedgerLookupActions.lua: from any item in the game's own gamepad screens, one held
-- button that shows that item in the Market.
--
-- The user, 2026-12-06, about 21:40: "When it comes to tooltips throughout the game, I know that
-- we have the Preview Anywhere add-on, which can preview furnishings and stuff like that. What I
-- think would be nice is for any item in the game, including in my craft bag, if I can hold down
-- a button and have it instantly show within the market (so that I can view the sales, or I can
-- view the listings for it in more detail). I envision that you would pretty much pre-populate
-- the market with the search requirement to filter and show me that item."
--
-- The item under the cursor is found as the user's Preview Anywhere finds it (read as a model;
-- nothing of it is needed): every gamepad item tooltip is laid out by ZO_Tooltip:LayoutItem(link),
-- so a hook on the class remembers the link by tooltip, a hook on the tooltips' ClearLines forgets
-- it, and the one whose fragment shows names the item. One string a tooltip is all that is held.
--
-- The button: the third face button HELD (Triangle / Y: UI_SHORTCUT_QUINARY, the keybind the game
-- binds to that hold; its own Search From Item at a trader is the second face button held, the
-- same way). It is free of the game's in every screen named below (the game's gamepad screens use
-- it in the mail inbox, the timed activities, the promotional events, the skills and the housing
-- editor only) and of Preview Anywhere's (the right stick's click, D-pad Left). It is put on the
-- strip, as a group of one, the first time an item's tooltip is up in a named scene that is
-- shown, with no dialog up and only where no button holds the keybind; it is taken off as the
-- scene hides. The scenes are named: a screen not known here gets nothing.
--
-- What a press does is decided by the game's word at that moment. A scene shown over an
-- interaction ends it (a bank, a vendor, a crafting station: ARCHITECTURE.md, "Why the table over
-- the trader failed"; a trade window and a loot window close the same way). So the Market's own
-- scene is pushed only from a scene named here as the player's own menu AND with no interaction
-- under way (GetInteractionType() == INTERACTION_NONE, and the scene not an interact scene);
-- everywhere else the item's card is shown in place (CardActions: a dialog, which is no scene).
--
-- The Market for one item: its search box set to the item's exact name, the ticks, categories
-- and Seen filter set aside for that showing (a tick could hide the item), the cursor put on the
-- item's row where the rows hold it. As that showing ends the box and the ticks are put back as
-- the player had left them, unless he changed them there: then they are his. Back pops to the
-- screen it came from (the scene is pushed).
--
-- From the game's source and run offline only; not seen on a console.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local Lookup = {}

Lookup.KEYBIND = "UI_SHORTCUT_QUINARY"
Lookup.NAME = "Market"

-- The scenes the button is offered in. true: the player's own menu, from which the Market's scene
-- may be pushed (still only with no interaction under way); false: an interaction, or a window a
-- scene would close: the card in place.
local SCENES = {
    gamepad_inventory_root = true,              -- the inventory: bags, the craft bag (gamepadinventory.lua); a quest item's tooltip is laid out otherwise and has no button
    gamepad_banking = false,                    -- the bank and the house banks (banking_gamepad.lua)
    gamepad_guild_bank = false,                 -- the guild bank (guildbank_gamepad.lua)
    gamepad_store = false,                      -- a vendor, a fence (storewindow_gamepad.lua)
    gamepad_smithing_refine = false,            -- crafting stations (smithing_gamepad.lua)
    gamepad_smithing_deconstruct = false,
    gamepad_smithing_improvement = false,
    gamepad_enchanting_extraction = false,      -- (enchanting_gamepad.lua)
    gamepad_enchanting_creation = false,
    gamepad_alchemy_creation = false,           -- (alchemy_gamepad.lua)
    universalDeconstructionSceneGamepad = false,
    gamepadTrade = false,                       -- the trade window (gamepadingamescenes.lua)
    lootGamepad = false,                        -- the loot windows
    lootInventoryGamepad = false,
    companionEquipmentGamepad = false,          -- a companion's gear (companionequipment_gamepad.lua)
}
local TOOLTIP_TYPES = { "GAMEPAD_LEFT_TOOLTIP", "GAMEPAD_RIGHT_TOOLTIP", "GAMEPAD_QUAD3_TOOLTIP", "GAMEPAD_QUAD1_TOOLTIP", "GAMEPAD_QUAD_2_3_TOOLTIP", "GAMEPAD_MOVABLE_TOOLTIP" }
local SEEK_MS = 150         -- between two looks at whether the Market has read its rows
local SEEK_TRIES = 200      -- half a minute: an index built from nothing takes seconds

local shownLinks = {}       -- tooltip type -> the item link its tooltip was last laid out for
local objectToType = setmetatable({}, { __mode = "k" })     -- a tooltip object -> its type (false: none of the named)
local hooked = false
local classHooked = false   -- the two class hooks are placed once, whatever becomes of the rest
local sceneHeard = false
local pressedMs = nil       -- when the last lookup was pressed (game ms): the save's lines are written for SAVE_WINDOW_MS after
local directly = setmetatable({}, { __mode = "k" })         -- the tooltips made before the add-on, hooked on themselves
local added = false         -- the button is on the strip
local skipScene = nil       -- the scene in which another button holds the keybind
local missing = nil         -- why the button is not offered, as last logged
-- The Market shown for an item, nil between two: { name, key, text (the box's before), kinds,
-- prices, categories, seenWithin (the ticks' before), tries, sought }
local aside = nil

---The game's pieces the button stands on, looked for each time.
---@return string|nil why one is missing
local function Missing()
    local tooltips, strip, manager = rawget(_G, "GAMEPAD_TOOLTIPS"), rawget(_G, "KEYBIND_STRIP"), rawget(_G, "SCENE_MANAGER")
    if not hooked then
        return "the game's item tooltips could not be hooked"
    elseif type(tooltips) ~= "table" or type(tooltips.GetTooltipFragment) ~= "function" then
        return "the game's tooltips do not say which is showing"
    elseif type(strip) ~= "table" or type(strip.AddKeybindButtonGroup) ~= "function" or type(strip.RemoveKeybindButtonGroup) ~= "function" or type(strip.keybinds) ~= "table" then
        return "the game's strip of buttons is not as expected"
    elseif type(manager) ~= "table" or type(manager.GetCurrentScene) ~= "function" then
        return "the game's scene manager is not there"
    elseif type(rawget(_G, "GetInteractionType")) ~= "function" or rawget(_G, "INTERACTION_NONE") == nil then
        return "the game does not say whether an interaction is under way"
    end
    return nil
end

---@return boolean the game has what the button needs; where not, the log says why, once per reason
local function Ready()
    local why = Missing()
    if why then
        if missing ~= why then
            missing = why
            GSL.Log("lookup: not offered: %s", why)
        end
        return false
    end
    missing = nil
    return true
end

---@return string|nil link the item whose tooltip is up
local function CurrentLink()
    local tooltips = GAMEPAD_TOOLTIPS
    for index = 1, #TOOLTIP_TYPES do
        local tooltipType = rawget(_G, TOOLTIP_TYPES[index])
        local link = tooltipType and shownLinks[tooltipType]
        if link then
            local fragment = tooltips:GetTooltipFragment(tooltipType)
            if fragment and fragment:IsShowing() then
                return link
            end
        end
    end
    return nil
end

-- (Asked at every update of the strip: makes no table and no closure.)
local function Visible()
    local ok, link = pcall(CurrentLink)
    return ok and link ~= nil
end

local function Pressed()
    Lookup.Pressed()
end

-- A group of one, made once.
local group = {
    alignment = rawget(_G, "KEYBIND_STRIP_ALIGN_LEFT"),
    { name = Lookup.NAME, keybind = Lookup.KEYBIND, order = 60, visible = Visible, callback = GSL.Guard("LookupPressed", Pressed) },
}

local function Remove()
    if added then
        added = false
        GSL.SafeCall("LookupRemove", KEYBIND_STRIP.RemoveKeybindButtonGroup, KEYBIND_STRIP, group)
    end
end

---Put the button on the strip where this is a named scene, shown, with the keybind free.
local function TryAdd()
    if added or not Ready() then
        return
    end
    local scene = SCENE_MANAGER:GetCurrentScene()
    local name = scene and scene:GetName() or nil
    if not name or SCENES[name] == nil or skipScene == name or scene:GetState() ~= SCENE_SHOWN then
        return
    end
    local dialogUp = rawget(_G, "ZO_Dialogs_IsShowingDialog")
    if dialogUp and dialogUp() then
        return
    end
    -- (Held by a button of the strip, or by one whose gamepad keybind it is: zo_keybindstrip.lua:383-395.)
    local preferred = KEYBIND_STRIP.keybindsByGamepadPreferredKeybind
    if KEYBIND_STRIP.keybinds[Lookup.KEYBIND] ~= nil or (type(preferred) == "table" and preferred[Lookup.KEYBIND] ~= nil) then
        skipScene = name
        GSL.Log("lookup: no button in %s: %s is another button's there", name, Lookup.KEYBIND)
        return
    end
    if not GSL.SafeCall("LookupAdd", KEYBIND_STRIP.AddKeybindButtonGroup, KEYBIND_STRIP, group) then
        skipScene = name
        return
    end
    added = true
    GSL.Count("lookupButtons")
end

local function Refresh()
    if added and type(KEYBIND_STRIP.UpdateKeybindButtonGroup) == "function" then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(group)
    end
end

-- ---------------------------------------------------------------- the Market for one item

---The ticks and the word of before, put back; or left, where the player changed them there.
local function Restore()
    local was = aside
    aside = nil
    if not was then
        return
    end
    GSL.state.savedVars.lookupAside = nil
    local options = GSL.Browse.Options()
    local screen = GSL.Table.GetScreen()
    local edit = screen and screen.searchEdit
    local text = edit and edit:GetText() or ""
    local untouched = text == was.name and #(options.kinds or {}) + #(options.prices or {}) + #(options.categories or {}) == 0 and options.seenWithin == nil
    if not untouched then
        GSL.Log("lookup: the Market's filters were changed there: left as set")
        return
    end
    options.kinds, options.prices, options.categories, options.seenWithin, options.view = was.kinds, was.prices, was.categories, was.seenWithin, was.view or options.view
    GSL.FinderUtils.Normalize(options)
    if edit then
        edit:SetText(was.text or "")
    end
    GSL.Log("lookup: the Market's filters are as they were before")
end

---Look whether the Market has read its rows; the cursor onto the item's row where they hold it.
Lookup.Seek = GSL.Guard("LookupSeek", function()
    local current = aside
    if not current or current.sought then
        return
    end
    local screen = GSL.Table.GetScreen()
    if not (screen and GSL.Table.IsShowing() and not GSL.Table.IsOverTrader()) then
        return
    end
    current.tries = current.tries + 1
    if (screen.job or screen.quiet or not screen.kind) and current.tries < SEEK_TRIES then
        zo_callLater(Lookup.Seek, SEEK_MS)
        return
    end
    current.sought = true
    local rows = ZO_ScrollList_GetDataList(screen.list)
    local found = nil
    for index = 1, #rows do
        local data = rows[index].data
        if data and data.key == current.key then
            found = data
            break
        end
    end
    if found and screen:GetSelectedData() ~= found then
        pcall(ZO_ScrollList_SelectDataAndScrollIntoView, screen.list, found, nil, true)
    end
    GSL.Log("lookup: the Market shows %d row(s) for \"%s\": %s; %s", #rows, current.name, found and "the cursor is on its row" or "the item is not among them (no scan holds it, or no sale)", GSL.MemText())
end)

---The Market's own scene, pushed, on one item.
---@return boolean opened
local function OpenMarket(name, key)
    local options = GSL.Browse.Options()
    aside = { name = name, key = key, kinds = options.kinds, prices = options.prices, categories = options.categories, seenWithin = options.seenWithin, view = options.view, tries = 0 }
    -- The ticks are the saved ones: what is set aside is saved beside them for the time of the
    -- showing, so a UI reload in the middle of it loses nothing (Initialize puts them back).
    GSL.state.savedVars.lookupAside = { kinds = aside.kinds, prices = aside.prices, categories = aside.categories, seenWithin = aside.seenWithin, view = aside.view }
    options.kinds, options.prices, options.categories, options.seenWithin = {}, {}, {}, nil
    GSL.FinderUtils.Normalize(options)
    local ok, opened, before = GSL.SafeCall("LookupOpen", GSL.Table.OpenWith, name)
    if not (ok and opened) then
        -- Not opened: the ticks back at once (the box was not touched, or holds what it held).
        local was = aside
        aside = nil
        GSL.state.savedVars.lookupAside = nil
        options.kinds, options.prices, options.categories, options.seenWithin, options.view = was.kinds, was.prices, was.categories, was.seenWithin, was.view or options.view
        GSL.FinderUtils.Normalize(options)
        return false
    end
    aside.text = before
    zo_callLater(Lookup.Seek, SEEK_MS)
    return true
end

-- What a lookup that opens the Market has cost the add-on pool for a moment on his console: the highest of the 9 rises
-- measured at a lookup pressed in the inventory, 7.8 to 8.6 MB with the Lua heap flat (P4 of the lookup-memory
-- diagnosis, reports/lookup-memory/report.md section 2; at console.log L24050-24055 one took the pool from 81.91 to
-- 89.81 MB and the game reloaded the UI). Its cause is not shown yet (the diagnosis's inference: the inventory's
-- profile save, asked for inside the press); this bounds it.
Lookup.COST_MB = 8.6

---The button, pressed.
function Lookup.Pressed()
    do
        -- (A memory line first, before anything of the press runs: Lookup.MemMark, above.)
        local current = SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene()
        Lookup.MemMark("pressed in " .. tostring(current and current:GetName() or "no scene"), true)
        pressedMs = GetGameTimeMilliseconds()
    end
    if not Ready() then
        return
    end
    local scene = SCENE_MANAGER:GetCurrentScene()
    local sceneName = scene and scene:GetName() or "no scene"
    local link = CurrentLink()
    local key = link and StoreUtils.KeyOfLink(link) or nil
    if not key then
        GSL.Log("lookup: pressed in %s: no item under the cursor", sceneName)
        return
    end
    local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
    -- The game's word, now: an interaction under way, or a scene that is one, and no scene is shown.
    local interaction = GetInteractionType()
    local own = SCENES[sceneName] == true and interaction == INTERACTION_NONE and type(scene.GetInteractionInfo) ~= "function"
    local wide = GSL.Fixed.wideScreen and GSL.Table ~= nil and type(GSL.Table.OpenWith) == "function"
    GSL.Count("lookups")
    -- The bound (gsl-ux2, 2026-12-08): where the pool and a lookup's cost together reach the add-on's one line of "no
    -- room" (Finder.NoRoom: 90 MB, POOL_OFF_MB, after two collections; the line every reading of the Market is refused
    -- at), the Market is not opened: its card instead, in place, and the line says why, with the pool.
    local noRoom = own and wide and GSL.Finder and GSL.Finder.NoRoom and GSL.Finder.NoRoom(Lookup.COST_MB) or nil
    if noRoom then
        GSL.Count("lookupsNoRoom")
        GSL.Log("lookup: pressed in %s: %s (%s): no room for the Market: the add-on pool at %.2f MB and a lookup's %.1f MB reach the 90 MB line; %s",
            sceneName, name, key, noRoom, Lookup.COST_MB, GSL.MemText())
        own = false
    end
    if own and wide then
        local opened = OpenMarket(name, key)
        GSL.Log("lookup: pressed in %s: %s (%s): the Market %s, on its name", sceneName, name, key, opened and "opened" or "did NOT open")
        if opened then
            return
        end
    end
    -- In place: the item's card (a dialog; no scene).
    local shown = GSL.Card ~= nil and GSL.Card.Show(link) == true
    GSL.Log("lookup: pressed in %s: %s (%s): its card, in place (%s): %s", sceneName, name, key,
        noRoom and "no room for the Market" or own and "the Market's table is not there or did not open" or GSL.Fmt("interaction %s", tostring(interaction)), shown and "shown" or "could NOT be shown")
end

-- ---------------------------------------------------------------- the hooks

local function ResolveType(object, getter)
    local cached = objectToType[object]
    if cached ~= nil then
        return cached or nil
    end
    for index = 1, #TOOLTIP_TYPES do
        local tooltipType = rawget(_G, TOOLTIP_TYPES[index])
        if tooltipType then
            local ok, candidate = pcall(getter, tooltipType)
            if ok and candidate == object then
                objectToType[object] = tooltipType
                return tooltipType
            end
        end
    end
    objectToType[object] = false
    return nil
end

local function TooltipOf(tooltipType)
    local container = GAMEPAD_TOOLTIPS:GetTooltipContainer(tooltipType)
    return container and container.tip and container.tip.tooltip
end

local function TipOf(tooltipType)
    local container = GAMEPAD_TOOLTIPS:GetTooltipContainer(tooltipType)
    return container and container.tip
end

local function OnLayoutItem(tooltip, itemLink)
    local tooltipType = ResolveType(tooltip, TooltipOf)
    if tooltipType then
        shownLinks[tooltipType] = type(itemLink) == "string" and itemLink ~= "" and itemLink or nil
        TryAdd()
        Refresh()
    end
end

local function OnClearLines(tip)
    local tooltipType = ResolveType(tip, TipOf)
    if tooltipType and shownLinks[tooltipType] then
        shownLinks[tooltipType] = nil
        Refresh()
    end
end

-- Memory lines round a lookup (gsl-ux, 2026-12-08; logging only). The parent's ask, after James's console log of
-- 0.50.0 (console.log L24053-24055): the add-on pool rose about 8 MB at a lookup from the inventory, 81.91 to 89.81 MB,
-- the Lua heap nearly flat, and the game reloaded the UI; whose rise it is, the inventory's or the press's, no line
-- said. These readings say it: the inventory shown and hidden, the lookup's press, the Market's "table showing" (its
-- own line, as ever), its first rows up and about 2 s after. Each is GSL.MemText (the add-on pool and the Lua heap;
-- collectgarbage("count") only, no collection forced). A line is written at a press, or where the pool or the heap
-- differs by MEM_STEP_MB or more from the reading before it (written or not), so an evening in the inventory moving
-- over items does not fill the log.
local MEM_STEP_MB = 0.5
local saveHeard = false     -- the profile save and the save-data events are listened to (Initialize)
local memBefore = nil      -- the reading before: { pool, heap }

---Take a reading; write its line where it is a press's or has moved MEM_STEP_MB from the reading before.
---@param where string what is happening, for the line
---@param always boolean|nil write it whatever the figures (a press)
---@param kept boolean|nil take the reading only: the caller writes a line of its own ("table showing")
function Lookup.MemMark(where, always, kept)
    local pool = GSL.PoolMb()
    local heap = GSL.HeapMb()
    local before = memBefore
    memBefore = { pool = pool, heap = heap }
    if kept then
        return
    end
    local moved = before == nil or math.abs(heap - before.heap) >= MEM_STEP_MB
        or (pool ~= nil and (before.pool == nil or math.abs(pool - before.pool) >= MEM_STEP_MB))
    if always or moved then
        GSL.Log("lookup memory: %s: %s", where, GSL.MemText())
    end
end

-- (gsl-ux2, 2026-12-08, logging only.) The diagnosis of the ~8 MB rise at a lookup from the inventory
-- (reports/lookup-memory, candidate 1) infers it is the game's profile save, which the inventory asks for as it hides
-- (gamepadinventory.lua:214, :316: ZO_SavePlayerConsoleProfile, zo_platformutils.lua:57-61) inside the press. These
-- readings settle it on his console: one after every profile save asked for, and at the game's save-data writes
-- (EVENT_SAVE_DATA_START / EVENT_SAVE_DATA_COMPLETE, the events the game's autosave spinner listens to,
-- common/console/autosaving_console.lua:24-25). A line is written within SAVE_WINDOW_MS of a lookup's press, or where
-- the reading moved MEM_STEP_MB from the reading before; nothing on screen changes.
local SAVE_WINDOW_MS = 10000

---@param where string
local function SaveMark(where)
    local near = pressedMs ~= nil and GetGameTimeMilliseconds() - pressedMs <= SAVE_WINDOW_MS
    Lookup.MemMark(where, near)
end

local function OnProfileSave()
    local scene = SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene()
    SaveMark("the game's profile save asked for in " .. tostring(scene and scene:GetName() or "no scene"))
end

local function OnSceneState(scene, _oldState, newState)
    local sceneName = scene and scene:GetName()
    if sceneName == "gamepad_inventory_root" and (newState == SCENE_SHOWN or newState == SCENE_HIDDEN) then
        Lookup.MemMark(newState == SCENE_SHOWN and "inventory shown" or "inventory hidden")
    end
    if newState == SCENE_HIDING or newState == SCENE_HIDDEN then
        Remove()
        if newState == SCENE_HIDDEN then
            skipScene = nil
            for tooltipType in pairs(shownLinks) do
                shownLinks[tooltipType] = nil
            end
            -- The Market shown for an item has gone (not: left for a preview, to which it comes back).
            if aside and scene and scene:GetName() == GSL.Table.SCENE_NAME then
                local screen = GSL.Table.GetScreen()
                if not (screen and screen.away) then
                    Restore()
                end
            end
        end
    elseif newState == SCENE_SHOWN and Missing() == nil and CurrentLink() then
        -- A tooltip laid out while the scene was still coming up.
        TryAdd()
    end
end

local onLayout, onClear = GSL.Guard("LookupLayoutItem", OnLayoutItem), GSL.Guard("LookupClearLines", OnClearLines)

---A tooltip made before the add-on loaded holds the class's functions as its own, so the class
---hooks do not reach it: it is hooked on itself, once. (A tooltip is a control of the game's:
---what it holds is asked of it plainly, as TooltipActions asks; rawget would throw on one.)
---@return integer how many were hooked now
function Lookup.HookMadeBefore()
    local count = 0
    for index = 1, #TOOLTIP_TYPES do
        local tooltipType = rawget(_G, TOOLTIP_TYPES[index])
        local ok, tip = pcall(TipOf, tooltipType)
        if tooltipType and ok and tip and tip.initialized and not directly[tip] then
            directly[tip] = true
            if type(tip.ClearLines) == "function" then
                pcall(ZO_PostHook, tip, "ClearLines", onClear)
            end
            local tooltip = tip.tooltip
            if tooltip and type(tooltip.LayoutItem) == "function" then
                pcall(ZO_PostHook, tooltip, "LayoutItem", onLayout)
            end
            count = count + 1
        end
    end
    return count
end

---Hook the item tooltips and the scenes' changes, once. (Market button on items, a switch through
---0.37.3, is fixed on: the lean pass, 2026-12-07. Lookup.Apply, which took the button off when the
---switch was turned, went with it, and the lines that said the button was set up and on a strip.)
---@return boolean hooked
function Lookup.Initialize()
    if hooked then
        return true
    end
    -- A UI reload in the middle of a showing of the Market for an item: the ticks set aside then are put back.
    local saved = GSL.state.savedVars
    if type(saved.lookupAside) == "table" then
        local left, options = saved.lookupAside, GSL.Browse.Options()
        saved.lookupAside = nil
        options.kinds, options.prices, options.categories, options.seenWithin, options.view = left.kinds or {}, left.prices or {}, left.categories or {}, left.seenWithin, left.view or options.view
        GSL.FinderUtils.Normalize(options)
        GSL.Log("lookup: the Market's ticks set aside when the UI was last loaded anew are put back")
    end
    local class, tips, tooltips, manager = rawget(_G, "ZO_Tooltip"), rawget(_G, "ZO_ScrollTooltip_Gamepad"), rawget(_G, "GAMEPAD_TOOLTIPS"), rawget(_G, "SCENE_MANAGER")
    local hook = rawget(_G, "SecurePostHook") or rawget(_G, "ZO_PostHook")
    local why = nil
    if type(class) ~= "table" or type(class.LayoutItem) ~= "function" then
        why = "the gamepad tooltip class has no LayoutItem"
    elseif type(tips) ~= "table" or type(tips.ClearLines) ~= "function" then
        why = "the gamepad scroll tooltip class has no ClearLines"
    elseif type(tooltips) ~= "table" or type(tooltips.GetTooltipContainer) ~= "function" then
        why = "the game's tooltips are not there"
    elseif type(manager) ~= "table" or type(manager.RegisterCallback) ~= "function" then
        why = "the game's scene manager takes no callback"
    elseif type(hook) ~= "function" or type(rawget(_G, "zo_callLater")) ~= "function" then
        why = "the game's hook or timer function is not there"
    end
    if why then
        GSL.Log("lookup: not set up: %s", why)
        return false
    end
    if not classHooked then
        classHooked = true
        hook(class, "LayoutItem", onLayout)
        hook(tips, "ClearLines", onClear)
    end
    pcall(Lookup.HookMadeBefore)
    if not sceneHeard then
        sceneHeard = true
        manager:RegisterCallback("SceneStateChanged", GSL.Guard("LookupSceneState", OnSceneState))
    end
    if not saveHeard then
        saveHeard = true
        -- A post-hook on the global the game calls by name, with SecurePostHook only (review S3): the game's own call
        -- runs first and stays its own, the reading follows it. ZO_PostHook would wrap the game's save in the add-on's
        -- code, so where a client lacks SecurePostHook there is no hook and no line (logging only).
        local secure = rawget(_G, "SecurePostHook")
        if type(secure) == "function" and type(rawget(_G, "ZO_SavePlayerConsoleProfile")) == "function" then
            secure(_G, "ZO_SavePlayerConsoleProfile", GSL.Guard("LookupProfileSave", OnProfileSave))
        end
        local events = rawget(_G, "EVENT_MANAGER")
        if events and rawget(_G, "EVENT_SAVE_DATA_START") and rawget(_G, "EVENT_SAVE_DATA_COMPLETE") then
            events:RegisterForEvent(GSL.name .. "_LookupSaveStart", EVENT_SAVE_DATA_START, GSL.Guard("LookupSaveStart", function() SaveMark("save data write began") end))
            events:RegisterForEvent(GSL.name .. "_LookupSaveDone", EVENT_SAVE_DATA_COMPLETE, GSL.Guard("LookupSaveDone", function() SaveMark("save data write completed") end))
        end
    end
    hooked = true
    return true
end

---@return integer what is held now: the items remembered by tooltip, plus one for a Market shown for an item
function Lookup.Held()
    local held = aside and 1 or 0
    for _ in pairs(shownLinks) do
        held = held + 1
    end
    return held
end

GSL.Lookup = Lookup
