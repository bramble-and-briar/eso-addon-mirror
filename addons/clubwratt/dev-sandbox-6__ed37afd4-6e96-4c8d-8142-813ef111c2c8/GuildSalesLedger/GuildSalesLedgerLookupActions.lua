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

---Wrap a hook's body (a game callback, a keybind, a timer): an error is recorded as GSL.Guard records it, and the hook
---throws nothing even where that recording faults (review-gate of gsl-ux3: a hook body never throws).
---@param label string
---@param fn function
---@return function
local function Guard(label, fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            pcall(GSL.RecordError, label, err)
        end
    end
end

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
-- The seek's bound: the cursor is put on the held item's row when the Market's scene is the one on show and its reading
-- has ended, whichever comes last (Lookup.Seek, called from the scene's SHOWN and from the reading's end: no look on a
-- timer); past this the seek is given up with one line saying why. Half a minute: an index built from nothing takes
-- seconds, more on a console.
local SEEK_BOUND_MS = 30000

local shownLinks = {}       -- tooltip type -> the item link its tooltip was last laid out for
local objectToType = setmetatable({}, { __mode = "k" })     -- a tooltip object -> its type (false: none of the named)
local hooked = false
local classHooked = false   -- the two class hooks are placed once, whatever becomes of the rest
local sceneHeard = false
local pressedMs = nil       -- when the last lookup was pressed (game ms): the save's lines are written for SAVE_WINDOW_MS after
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
    { name = Lookup.NAME, keybind = Lookup.KEYBIND, order = 60, visible = Visible, callback = Guard("LookupPressed", Pressed) },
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

-- (Only on a scene shown: the console's rule, refresh a button only while its scene is SCENE_SHOWN; eso-console-debugging
-- console-facts, Events.)
local function Refresh()
    if added and type(KEYBIND_STRIP.UpdateKeybindButtonGroup) == "function" then
        local scene = SCENE_MANAGER:GetCurrentScene()
        if scene and scene:GetState() == SCENE_SHOWN then
            KEYBIND_STRIP:UpdateKeybindButtonGroup(group)
        end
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

---The cursor onto the held item's row, once the Market's scene is the one on show and its reading has ended (whichever
---comes last: called from the scene's SHOWN, Lookup's OnSceneState, and from the reading's end, Lookup.RowsTaken), and
---at the bound (`final`), where it is given up with the reason if neither has come. Until 0.56.0 it looked once, 150 ms
---after the press, and on his console the inventory was still the scene on show then (hiding about 200 ms after the
---press: console.log L32531, L32563, L32582), so it gave up silently and the cursor stayed on the first row of the name
---(reports/tooltip-variant §2). The row is the one whose key is the held item's exactly (a potion's variant by its
---last field); for an item whose id says what it is, the key the item resolver gives (Item.HeldKeyOfLink). One line,
---after the press's: where the cursor is, or why not.
---@param final boolean|nil the bound is reached
local function SeekNow(final)
    local current = aside
    if not current or current.sought then
        return
    end
    local screen = GSL.Table.GetScreen()
    local shown = screen ~= nil and GSL.Table.IsShowing() and not GSL.Table.IsOverTrader()
    local reading = shown and (screen.job or screen.quiet or not screen.kind)
    if not shown or reading then
        if final then
            current.sought = true
            GSL.Log("lookup: the seek for %s was given up after %ds: %s", current.name, SEEK_BOUND_MS / 1000,
                not shown and "the Market was never shown" or "its reading had not ended")
        end
        return
    end
    current.sought = true
    local rows = ZO_ScrollList_GetDataList(screen.list)
    local found, foundAt, named = nil, nil, 0
    for index = 1, #rows do
        local data = rows[index].data
        if data and data.name == current.name then
            named = named + 1
            if not found and data.key == current.key then
                found, foundAt = data, named
            end
        end
    end
    if found then
        if screen:GetSelectedData() ~= found then
            pcall(ZO_ScrollList_SelectDataAndScrollIntoView, screen.list, found, nil, true)
        end
        GSL.Log("lookup: the Market shows %s: the cursor on the held item's row (row %d of %d of that name; key %s); %s", current.name, foundAt, named, current.key, GSL.MemText())
    else
        GSL.Log("lookup: the Market shows %s: the held item has no listing kept (no row of key %s among %d row(s) of that name): the cursor on the first row; %s",
            current.name, current.key, named, GSL.MemText())
    end
end
Lookup.Seek = Guard("LookupSeek", SeekNow)

---The Market's reading has ended and its rows are taken (TableActions' Screen:TakeResult): the held item's row is sought
---where the Market was opened for one and its scene is on show.
function Lookup.RowsTaken()
    if aside and not aside.sought then
        Lookup.Seek()
    end
end

---The Market a lookup pushed, dropped from the game's queue: another scene was shown while the scene under it hid, or
---that one was shown again (zo_scenemanager_leader.lua:256-268 and :275-281), and the game tells the dropped scene so
---through its OnRemovedFromQueue (zo_scenemanager_base.lua:272-274; zo_scene.lua:162, "meant to be overriden"). That
---Market will not come (no SHOWN, no HIDDEN of it), so the lookup ends here: the ticks put back, and no seek after it
---that would move the cursor of a Market opened later by its own road (review-gate S1).
local function OnMarketDropped(_scene, nextScene)
    local current = aside
    if not current then
        return
    end
    local nextName = type(nextScene) == "table" and type(nextScene.GetName) == "function" and nextScene:GetName() or nil
    GSL.Log("lookup: the Market for %s will not be shown: the game dropped it from its queue (%s): the lookup ended", current.name,
        nextName and GSL.Fmt("%s shown in its place", nextName) or "the scene before it shown again")
    Restore()
end
local onMarketDropped = Guard("LookupMarketDropped", OnMarketDropped)

---The Market's own scene, pushed, on one item.
---@return boolean opened
local function OpenMarket(name, key, sceneName)
    local options = GSL.Browse.Options()
    aside = { name = name, key = key, kinds = options.kinds, prices = options.prices, categories = options.categories, seenWithin = options.seenWithin, view = options.view }
    -- The ticks are the saved ones: what is set aside is saved beside them for the time of the
    -- showing, so a UI reload in the middle of it loses nothing (Initialize puts them back).
    GSL.state.savedVars.lookupAside = { kinds = aside.kinds, prices = aside.prices, categories = aside.categories, seenWithin = aside.seenWithin, view = aside.view }
    options.kinds, options.prices, options.categories, options.seenWithin = {}, {}, {}, nil
    GSL.FinderUtils.Normalize(options)
    local ok, opened, before = Lookup.HoldingSave(sceneName, GSL.Table.OpenWith, name)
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
    -- (The scene is made by the first opening: told from here on when the game drops it from its queue.)
    local scene = SCENE_MANAGER:GetScene(GSL.Table.SCENE_NAME)
    if scene then
        scene.OnRemovedFromQueue = onMarketDropped
    end
    -- The bound: the seek given up, with its reason, where the scene's SHOWN and the reading's end have not both come.
    local sought = aside
    zo_callLater(Guard("LookupSeekBound", function()
        if aside == sought then
            SeekNow(true)
        end
    end), SEEK_BOUND_MS)
    -- (Where the push showed the scene at once and its rows are in hand already, now.)
    Lookup.Seek()
    return true
end

-- What a lookup that opens the Market has cost the add-on pool for a moment on his console: the highest of the 9 rises
-- measured at a lookup pressed in the inventory, 7.8 to 8.6 MB with the Lua heap flat (P4 of the lookup-memory
-- diagnosis, reports/lookup-memory/report.md section 2; at console.log L24050-24055 one took the pool from 81.91 to
-- 89.81 MB and the game reloaded the UI). On 0.54.1 the rise moved to the inventory's own ask as it hid and measured
-- 8.96 to 9.62 MB over four presses (console.log L28825-28828, L28895-28898, L28929-28932, L28950-28953): the bound is
-- the highest, rounded up. Its cause is the game's profile save asked for in the hide the press began (below,
-- Lookup.HoldingSave); this bound stays until his log shows the rise gone.
Lookup.COST_MB = 9.7

-- The game's profile save, held back while the press pushes the Market's scene (gsl-ux3, 2026-12-08). James's log on
-- 0.54.0, console.log L26433-26441: `inventory shown: 50.22`, `pressed in gamepad_inventory_root: 50.22`, `the game's
-- profile save asked for in gamepad_inventory_root: 58.87` (the post-hook below, right after the save), the Lua heap flat
-- at 126.2, then `save data write began: 58.87`, and `save data write began: 50.55` when the next save began (again
-- L26451-26462, and L26402-26405 at the session's first press). The push hides the inventory inside the press, and its
-- hiding asks for the save there (gamepadinventory.lua:197 -> SwitchActiveList :313-316, leaving the item list). The best
-- fit (an inference; no line shows the engine's billing): the save run inside the add-on's call is billed to the add-on
-- pool until its write is done, while the same ask from the game's own frames is not (a category backed out of,
-- L26400-26401: 36.31 -> 36.04; the other back-outs' asks show no step of 8 MB either). Not ruled out by the log: the
-- first save after the press wrote saved data (lookupAside, OpenMarket) costs it wherever it is asked; or other work of
-- the inventory's hiding before the ask (:190-196). So for the push alone the game's global is a stand-in that counts the
-- asks; the inventory's ask at its HIDDEN (:214), which on a console came in a later frame (L26437-26438), makes the save.
-- Wherever an ask was held back, the game's autosave is marked to write (autosaving_console.lua:71-74: its own call of
-- the save within a minute, as deathrecap.lua:172 marks it): where the inventory hid whole inside the push (its HIDDEN
-- ask held back too) that is the save, and where its HIDDEN never comes (shown again while hiding, or a fault in a
-- callback leaving it HIDING: review-gate S1) it is the only one; where the HIDDEN ask does come it saves first and the
-- autosave writes once more within the minute. An add-on
-- has no route to a scene change that does not carry its stack (eso-console-debugging console-facts): the scene is
-- still pushed from the press; only the save leaves it.
-- gsl-save, 2026-12-08: 0.54.1 on his console (console.log L28825-28828): `pressed: 61.44`, `held back (1): 61.97`, then
-- the inventory's own ask as it hid, after the press, `asked for in gamepad_inventory_root: 71.06`, the Lua heap flat at
-- 132.6; the same at the three presses after (L28895-28898, L28929-28932, L28950-28953: +8.96 to +8.97). So the ask
-- held back was not the rise's cause alone: the ask the hide the press began makes when it ends costs the same, where
-- an ask of the game's own frames costs nothing (a back-out's L28823 and L28915, made right after the add-on wrote saved
-- data at the Market's Back, L28911-28912; the autosave's in the Market, L28937), and the 9 MB goes at the next such
-- ask (L28878, L28915, L28937, L28962). The best fit (an inference: no line shows the engine's billing or that ask's
-- stack): the hide begun in the press is the add-on's to the end, its last fragment's hiding included, so its HIDDEN
-- ask is billed to the add-on pool like one inside the press. So after a press whose scene is still hiding, a window
-- (pending, at most HIDE_FRAMES frames or HIDE_MS) holds that one ask back too, where the game's autosave can be marked
-- to make the save from its own OnUpdate (autosaving_console.lua:36-50) within a minute; any other ask in the window,
-- or one with no autosave to mark, is the game's save at once. Its lines: the ask as it hid with the add-ons on its
-- stack, and the first save after it whatever it reads.
-- gsl-save, after the release gate (review-gate.md, 2026-12-08). R1: the game's function is captured once, at the
-- add-on's Initialize (after its own post-hook, before any press), and the stand-in forwards only to that capture; the
-- global is swapped only where it is exactly that function at the press. Where it is not (another add-on wrapped it
-- after this one loaded), the press goes ahead with no swap and one line says so. So a wrapper another add-on put round
-- the stand-in while it stood in the global reaches the game's save once through it, and never the wrapper again.
-- R2: a held ask's mark for the game's autosave is set in a frame after the ask (an update of its own, MARK_NAME), never
-- inside it: the autosave clears its mark after its own call of the save (autosaving_console.lua:47-49,
-- `ZO_SavePlayerConsoleProfile(); self.isDirty = false`), so a mark set inside that call was erased, and the autosave's
-- own ask, held where it came in the window with the inventory HIDDEN and its own ask not made, had no save after it.
-- Set a frame later, the mark outlives any call it was held in; the isDirty flag has no other writer than that tick
-- (grep of autosaving_console.lua), so the next minute's tick makes the save. Where that update cannot be registered,
-- the ask is not held: the game's save runs at once. S2: every ask that meets the stand-in in the window writes one
-- line: held, or passed through to the game's save (the word rides on the post-hook's own line, after the save).
local holding = nil         -- while a press pushes the Market: { asks, hidden, scene, frame }
local gameSave = nil        -- the game's ZO_SavePlayerConsoleProfile as it stood at Initialize, this add-on's post-hook on it
local pending = nil         -- after a press, until its scene's ask as it hides: { scene, ticks, frame, pool, ms }
local afterHeld = nil       -- that ask held back: { pool, ms } for the line of the first save after it
local held2 = { markDue = false, passVia = nil }   -- the autosave's mark awaited a frame; the words for an ask passed through
local HIDE_FRAMES = 90
local HIDE_MS = 3000
local HIDE_NAME = GSL.name .. "_LookupHeldHide"
local MARK_NAME = GSL.name .. "_LookupHeldMark"
local SAVE_GLOBAL = "ZO_SavePlayerConsoleProfile"
local PASS_HIDING = "an ask in the window after the press, the press's scene hiding: passed through to the game's save"
local PASS_NO_MARK = "an ask in the window after the press, the press's scene hidden, the game's autosave not to be asked: passed through to the game's save"
local standIn               -- (below)

---@return boolean read, number|nil the frame's time (GetFrameTimeMilliseconds, read under pcall)
local function FrameNow()
    local ok, now = pcall(GetFrameTimeMilliseconds)
    return ok and type(now) == "number", now
end

---@return any the scene's state, or nil (read under pcall; makes no closure: the window's watch runs it every frame)
local function StateOf(sceneName)
    local manager = SCENE_MANAGER
    if type(manager) ~= "table" or type(manager.GetScene) ~= "function" then
        return nil
    end
    local ok, scene = pcall(manager.GetScene, manager, sceneName)
    if not ok or type(scene) ~= "table" or type(scene.GetState) ~= "function" then
        return nil
    end
    local okState, state = pcall(scene.GetState, scene)
    return okState and state or nil
end

---The add-ons whose code is on the stack below the stand-in (debug.traceback, as Error Catcher reads it), by name.
---@return string
local function AddOnsOnStack()
    if type(debug) ~= "table" or type(debug.traceback) ~= "function" then
        return "not read"
    end
    local ok, trace = pcall(debug.traceback, "", 1)
    if not ok or type(trace) ~= "string" then
        return "not read"
    end
    local names, seen, below = {}, {}, false
    for frame in trace:gmatch("[^\n]+") do
        -- (The frames on top are the reading's own: the C calls and this file's; the stand-in's caller is below them.)
        if not below and not frame:find("[C]", 1, true) and not frame:find("LookupActions", 1, true) and not frame:find("stack traceback", 1, true) and frame:find("%S") then
            below = true
        end
        if below then
            local name = frame:match("AddOns/([^/]+)/")
            if name and not seen[name] then
                seen[name] = true
                names[#names + 1] = name
            end
        end
    end
    return #names > 0 and table.concat(names, ", ") or "none seen"
end

---The window after a press closed: the game's function back where the stand-in still stands, the watch gone.
local function ClosePending()
    pending = nil
    pcall(EVENT_MANAGER.UnregisterForUpdate, EVENT_MANAGER, HIDE_NAME)
    if not holding and rawget(_G, SAVE_GLOBAL) == standIn and type(gameSave) == "function" then
        rawset(_G, SAVE_GLOBAL, gameSave)
    end
end

---@param window table
---@return boolean the window is over (by its count, its time, the clock unread, or the scene shown again)
local function WindowOver(window)
    local read, now = FrameNow()
    local state = StateOf(window.scene)
    return window.ticks >= HIDE_FRAMES or not read or now - window.frame >= HIDE_MS
        or state == nil or state == SCENE_SHOWING or state == SCENE_SHOWN
end

-- (Never throws, makes no closure, and ends by its count whatever its body does: review-gate N2.)
local function watchHide()
    local window = pending
    if not window then
        pcall(EVENT_MANAGER.UnregisterForUpdate, EVENT_MANAGER, HIDE_NAME)
        return
    end
    window.ticks = window.ticks + 1
    local ok, over = pcall(WindowOver, window)
    if not ok or over then
        ClosePending()
    end
end

-- The autosave's mark for a held ask, a frame after it (R2, above). (Never throws.) Where the mark cannot be set after
-- all, the game's save is asked here, in the game's frame: a held save is always followed by a save.
local function markLater()
    pcall(EVENT_MANAGER.UnregisterForUpdate, EVENT_MANAGER, MARK_NAME)
    if not held2.markDue then
        return
    end
    held2.markDue = false
    local autosave = rawget(_G, "AUTO_SAVING")
    local marked = type(autosave) == "table" and type(autosave.MarkDirty) == "function" and pcall(autosave.MarkDirty, autosave)
    if not marked then
        local saved = type(gameSave) == "function" and pcall(gameSave)
        pcall(GSL.Log, "lookup memory: the game's autosave could not be asked to write after a held ask: the game's save %s", saved and "is asked now" or "could NOT be asked")
    end
end

---@param window table the press's window
---@param stack string the add-ons on the ask's stack
local function HiddenLine(window, stack)
    local read, now = FrameNow()
    Lookup.MemMark(GSL.Fmt("the inventory's ask as it hid, %d ms after the press: held back; the game's autosave writes within a minute; add-on code on the stack: %s",
        read and now - window.frame or -1, stack), true)
end

---The ask met with the press's scene HIDDEN, in the window: held back where the autosave's mark can be set a frame on.
---@return boolean held
local function HoldHidden(window)
    local autosave = rawget(_G, "AUTO_SAVING")
    if not (type(autosave) == "table" and type(autosave.MarkDirty) == "function") then
        return false
    end
    if not held2.markDue then
        local ok, done = pcall(EVENT_MANAGER.RegisterForUpdate, EVENT_MANAGER, MARK_NAME, 0, GSL.Metered("LookupMark", markLater))
        if not ok or done == false then
            return false
        end
        held2.markDue = true
    end
    local stack = AddOnsOnStack()
    ClosePending()
    afterHeld = { pool = window.pool, ms = window.ms }
    pcall(HiddenLine, window, stack)
    return true
end

---An ask in the window passed through to the game's save, its line written after the save (the post-hook's, with the
---words; its own where the post-hook did not take them).
local function PassThrough(words)
    held2.passVia = words
    local ok, err = pcall(gameSave)
    if held2.passVia then
        held2.passVia = nil
        pcall(Lookup.MemMark, "the game's profile save asked for: " .. words, true)
    end
    if not ok then
        error(err, 0)
    end
end

-- (Never throws but where the game's save throws: it is called from the game's hiding.) It holds an ask back only inside
-- its own press: a press is under way (holding) and this is that press's frame (holding.frame; the push is synchronous,
-- so a press spans no frame), or in the window after it as above. Met anywhere else, kept by anything after its press,
-- left in the global by a press that never finished or wrapped by another add-on, it puts the game's function back
-- where it still stands in the global and passes the ask to the function captured at Initialize, never another.
standIn = function()
    local window = pending
    if window and not holding then
        if type(gameSave) ~= "function" then
            ClosePending()
            return
        end
        if StateOf(window.scene) == SCENE_HIDDEN then
            if HoldHidden(window) then
                return
            end
            ClosePending()
            return PassThrough(PASS_NO_MARK)
        end
        return PassThrough(PASS_HIDING)
    end
    local held = holding
    if held then
        local read, now = FrameNow()
        if not (read and held.frame == now) then
            held = nil
        end
    end
    if not held then
        holding = nil
        local game = gameSave
        if type(game) ~= "function" then
            return
        end
        if rawget(_G, SAVE_GLOBAL) == standIn then
            rawset(_G, SAVE_GLOBAL, game)
        end
        return game()
    end
    held.asks = held.asks + 1
    held.hidden = held.hidden or StateOf(held.scene) == SCENE_HIDDEN
end

---@param held table the press's holding
---@param marked boolean the game's autosave was asked to write
local function HeldLine(held, marked, waiting)
    Lookup.MemMark(GSL.Fmt("the game's profile save asked for inside the press: held back (%d); %s", held.asks,
        not marked and "the game's autosave could not be asked: the next save writes"
        or held.hidden and "the inventory hid inside the press: the game's autosave is asked to write"
        or waiting and "the game's autosave is asked to write; the inventory's own ask as it hides is held back too"
        or "the game's autosave is asked to write; the inventory's own ask as it hides may save first, in the game's frames"), true)
end

---Call fn(...) with the game's profile save held back. The game's function is its own again whatever fn did and
---whatever the recording of its fault did: GSL.SafeCall records a fault outside its own pcall, so it runs under one
---more here and the restore after it cannot be skipped (review-gate R1); the stand-in's frame stamp covers the rest.
---@param sceneName string the scene the press was made in
---@return boolean ok, any ... GSL.SafeCall's (false alone where SafeCall itself threw)
function Lookup.HoldingSave(sceneName, fn, ...)
    if pending then
        ClosePending()
    end
    local read, now = FrameNow()
    local game = gameSave
    local current = rawget(_G, SAVE_GLOBAL)
    if current == standIn and type(game) == "function" and not (holding and read and holding.frame == now) then
        -- (Left in the global in an earlier frame by a press that never finished: the game's function back first.)
        holding = nil
        rawset(_G, SAVE_GLOBAL, game)
        current = game
    end
    if type(game) ~= "function" or holding or not read then
        return GSL.SafeCall("LookupOpen", fn, ...)
    end
    if current ~= game then
        -- (review-gate R1: another add-on's function stands in the global. No swap: the press goes ahead as the game asks.)
        pcall(Lookup.MemMark, "the game's profile save is not the game's own at the press (another add-on wrapped it after this one loaded): not held back", true)
        return GSL.SafeCall("LookupOpen", fn, ...)
    end
    local poolOk, poolAt = pcall(GSL.PoolMb)
    local held = { asks = 0, hidden = false, scene = sceneName, frame = now }
    holding = held
    rawset(_G, SAVE_GLOBAL, standIn)
    local results = { pcall(GSL.SafeCall, "LookupOpen", fn, ...) }
    if rawget(_G, SAVE_GLOBAL) == standIn then
        rawset(_G, SAVE_GLOBAL, game)
    end
    if holding == held then
        holding = nil
    end
    -- (The autosave marked first, before anything else is read: review-gate N3.)
    local marked = false
    if held.asks > 0 then
        local autosave = rawget(_G, "AUTO_SAVING")
        marked = type(autosave) == "table" and type(autosave.MarkDirty) == "function" and pcall(autosave.MarkDirty, autosave)
    end
    -- (The Market opened and the press's scene still hiding, its ask as it hides not met: the window for that ask, where
    -- the game takes its watch: RegisterForUpdate's own answer is read, review-gate N1.)
    local state = StateOf(sceneName)
    if results[1] and results[2] and results[3] and not held.hidden and (state == SCENE_HIDING or state == SCENE_HIDDEN)
        and rawget(_G, SAVE_GLOBAL) == game then
        local okMs, ms = pcall(GetGameTimeMilliseconds)
        local window = { scene = sceneName, ticks = 0, frame = now, pool = poolOk and poolAt or nil, ms = okMs and ms or nil }
        pending = window
        local okWatch, done = pcall(EVENT_MANAGER.RegisterForUpdate, EVENT_MANAGER, HIDE_NAME, 0, GSL.Metered("LookupHide", watchHide))
        if okWatch and done ~= false then
            rawset(_G, SAVE_GLOBAL, standIn)
        else
            pending = nil
        end
    end
    if held.asks > 0 then
        pcall(GSL.SafeCall, "LookupHeldLine", HeldLine, held, marked == true, pending ~= nil)
    end
    if not results[1] then
        return false
    end
    return results[2], results[3], results[4]
end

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
        -- The row sought is the held item's (the item resolver's key: a craft bag's link names the entry the scans hold).
        local opened = OpenMarket(name, GSL.Item.HeldKeyOfLink(link, true) or key, sceneName)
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
    local where = "the game's profile save asked for in " .. tostring(scene and scene:GetName() or "no scene")
    local via = held2.passVia
    if via then
        -- (gsl-save S2: an ask the stand-in passed through in the window after a press: its words on this line.)
        held2.passVia = nil
        Lookup.MemMark(where .. ": " .. via, true)
        return
    end
    local after = afterHeld
    if after then
        -- (gsl-save: the first save after the inventory's ask as it hid was held back, written whatever it reads.)
        afterHeld = nil
        Lookup.MemMark(GSL.Fmt("%s: the first after a held one, %d s after the press, the add-on pool %s MB at the press", where,
            after.ms and math.floor((GetGameTimeMilliseconds() - after.ms) / 1000) or -1, after.pool and string.format("%.2f", after.pool) or "not read"), true)
        return
    end
    SaveMark(where)
end

-- The frames after a category backed out of (gsl-ux3, logging only). James, 2026-12-08 about 12:40: "Only real hitch is
-- when backing out of some inventory category, I assume were removing some hooks." His log cannot say what it was: the
-- add-on's lines carry no time, and the profile save the inventory asks for at every such back-out (the game's Back on its
-- item list, gamepadinventory.lua:896-898 -> SwitchActiveList :313-316) wrote a line only near a press (L26391, L26401,
-- L26498, L26501, L26513, each in gamepad_inventory_root). This add-on takes nothing off at a back-out (its button stays
-- on the strip, hidden with no item's tooltip up), so the candidates are the game's save written then, and the add-on's
-- own jobs that happen to run (the market store's round: 119-137 ms frames with forced collections of 59-72 ms, some in
-- gamepad_inventory_root, L26394-26398, L26506-26510). So at every back-out the next frames are timed: one line with the
-- category and how many items it held and whether it had new ones (the category's entry, gamepadinventory.lua:1183), the
-- longest frame with the add-ons' time in it, the frames of 50 ms or more, the frame a save data write began in, and the
-- add-on's jobs at the longest frame. A back-out is the inventory's own SwitchActiveList from an item list to a category
-- list with its scene shown (a SecurePostHook on the class, after the game's call; the list types are the game's strings,
-- gamepadinventory.lua:18-22, set at :310-311): not the autosave's ask, nor a switch to the craft bag, nor its closing.
-- Nothing is put on the strip; the watch ends with its line.
local WATCH_FRAMES = 30
local WATCH_MS = 2000
local WATCH_NAME = GSL.name .. "_LookupBackOut"
local CATEGORY_LISTS = { categoryList = true, vengeanceCategoryList = true }
local ITEM_LISTS = { itemList = true, vengeanceItemList = true }
local watch = nil           -- { category, count, newItems, startMs, lastMs, frames, calls, longest, at, addonMs, slow, wrote, jobs }

local function Finish(w, now)
    watch = nil
    EVENT_MANAGER:UnregisterForUpdate(WATCH_NAME)
    if w.frames == 0 then
        GSL.Log("inventory: backed out of %s (%s item(s)%s): cut short before a frame was timed (backed out again in the same frame); %s",
            w.category, tostring(w.count), w.newItems and ", new items among them" or "", GSL.MemText())
        return
    end
    GSL.Log("inventory: backed out of %s (%s item(s)%s): the next %d frame(s) over %d ms: longest %d ms (frame %d)%s; %d of 50 ms or more; a save data write began %s; the add-on's jobs then: %s; %s",
        w.category, tostring(w.count), w.newItems and ", new items among them" or "", w.frames, now - w.startMs, w.longest, w.at,
        w.addonMs and GSL.Fmt(", the add-ons' time in it %d ms", w.addonMs) or ", the add-ons' time not read", w.slow,
        w.wrote and ("in frame " .. w.wrote) or "in none of them", w.jobs, GSL.MemText())
end

---One watched frame (may throw: watchFrame, below, holds it). The two reads of the longest frame are each under pcall,
---so a fault in either leaves its part "not read" and the line whole (review-gate S2).
---@param w table the watch
local function WatchFrame(w)
    local now = GetFrameTimeMilliseconds()
    local took = now - w.lastMs
    w.lastMs, w.frames = now, w.frames + 1
    if took >= 50 then
        w.slow = w.slow + 1
    end
    if took > w.longest then
        w.longest, w.at = took, w.frames
        local cpu = rawget(_G, "GetTotalUserAddOnCPUTimeUsedLastFrameMS")
        local okCpu, ms = false, nil
        if type(cpu) == "function" then
            okCpu, ms = pcall(cpu)
        end
        w.addonMs = okCpu and type(ms) == "number" and ms or nil
        local labels = GSL.Query and GSL.Query.LabelsText
        local okJobs, jobs = false, nil
        if type(labels) == "function" then
            okJobs, jobs = pcall(labels)
        end
        w.jobs = okJobs and tostring(jobs) or "not read"
    end
    if w.frames >= WATCH_FRAMES or now - w.startMs >= WATCH_MS then
        Finish(w, now)
    end
end

---The update, every frame of a watch (throws nothing). Its calls are counted before the body runs, so the watch ends by
---WATCH_FRAMES calls whatever the body does; a fault ends it at once, with one ERROR line (review-gate S2).
local function watchFrame()
    local w = watch
    if w == nil then
        EVENT_MANAGER:UnregisterForUpdate(WATCH_NAME)
        return
    end
    w.calls = w.calls + 1
    local ok, err = true, nil
    if w.calls <= WATCH_FRAMES then
        ok, err = pcall(WatchFrame, w)
    end
    if (not ok or w.calls >= WATCH_FRAMES) and watch == w then
        watch = nil
        EVENT_MANAGER:UnregisterForUpdate(WATCH_NAME)
    end
    if not ok then
        pcall(GSL.RecordError, "LookupBackOutFrame", err)
    end
end

local seenList = nil        -- the list type the inventory was on after the last SwitchActiveList heard (review-gate S3)

---The inventory switched its list (after the game's SwitchActiveList): from an item list to a category list, its scene
---shown, is a category backed out of. Only a call that changed the list type counts: the game's early return for the
---list on show (gamepadinventory.lua:300-302) leaves previousListType as it was, and the header's refresh onto the
---categories (:344) has the backpack tab's callback (:1881) call it again inside the back-out's own call (review-gate
---S3). (A back-out while the last one's frames are still watched ends that watch with its line, cut short.)
---@param inventory table the game's inventory screen
function Lookup.BackOut(inventory)
    local list = type(inventory) == "table" and inventory.currentListType or nil
    local changed = list ~= seenList
    seenList = list
    if not changed then
        return
    end
    local scene = SCENE_MANAGER:GetCurrentScene()
    if not (type(inventory) == "table" and CATEGORY_LISTS[inventory.currentListType] and ITEM_LISTS[inventory.previousListType]
        and scene and scene:GetName() == "gamepad_inventory_root" and scene:GetState() == SCENE_SHOWN) then
        return
    end
    if watch then
        Finish(watch, GetFrameTimeMilliseconds())
    end
    local category, count, newItems = "a category", "?", false
    -- (The lists of the inventory on show, its vengeance ones included: gamepadinventory.lua:994-1010. The category list
    -- keeps its place on the category left; the item list still holds that category's items.)
    local ok, data = pcall(function() return inventory:GetActiveCategoryList():GetTargetData() end)
    if ok and type(data) == "table" then
        -- (brandNew: a boolean, or a function of the entry: zo_gamepadentrydata.lua:162-170)
        local isNew = data.brandNew
        if type(isNew) == "function" then
            local okNew, value = pcall(isNew, data)
            isNew = okNew and value
        end
        category, newItems = tostring(data.text or category), isNew == true
    end
    local okCount, n = pcall(function() return inventory:GetActiveItemList():GetNumItems() end)
    if okCount and type(n) == "number" then
        count = n
    end
    local now = GetFrameTimeMilliseconds()
    watch = { category = category, count = count, newItems = newItems, startMs = now, lastMs = now, frames = 0, calls = 0, longest = -1, at = 0, slow = 0, jobs = "none" }
    EVENT_MANAGER:RegisterForUpdate(WATCH_NAME, 0, GSL.Metered("LookupWatch", watchFrame))
end

local function BackOutWrite()
    if watch and not watch.wrote then
        watch.wrote = watch.frames + 1
    end
end

-- The save line (gsl-save, report.md A3; logging only). Backing out of an item list, closing a trader or a menu makes the
-- game save the console profile, and the console writes every add-on's saved data with it: on his console the frame the
-- write began in took 212-223 ms with no add-on code in it (console.log L28823-28824, L28915-28917), and a rough reading
-- of two points says about 30 ms a megabyte saved. So at every EVENT_SAVE_DATA_START one line: the frame the write began
-- in (its start read at the event, its end at the next frame's update, as Lookup.BackOut times frames) with the add-ons'
-- time in it (GetTotalUserAddOnCPUTimeUsedLastFrameMS, read in the frame after) and the frame before
-- (GetFrameDeltaTimeMilliseconds at the event), the scene, this add-on's saved text by part and all add-ons' saved data
-- on disk with this one's share. The saved figures are read once at load (Lookup.SavedAtLoad, from the figures the load
-- line and the Market store's line already work out; the add-on manager's disk figures, ESOUIDocumentation.txt
-- AddOnManager), so a save walks nothing. Written for the first SAVE_LINE_FIRST saves of a UI load, after that only
-- where the frame took SAVE_LINE_MS or more: a session of dozens of back-outs keeps its long frames and a handful of
-- ordinary ones to compare them with. One line formats one string (with the pool's), nothing per save where none is
-- written but the update's registration.
local saveWatch = {
    count = 0, waiting = false, frame = 0, before = -1, scene = "no scene", ticks = 0, faultSaid = false,
    saved = "this add-on's saved text not read at load", disk = "all add-ons' saved data on disk not read at load",
}
local SAVE_LINE_FIRST = 20
local SAVE_LINE_MS = 100
local SAVE_FRAME_NAME = GSL.name .. "_SaveFrame"

---The frame after the one a write began in (may throw: saveFrameUpdate holds it).
local function SaveFrameTick()
    local s = saveWatch
    local read, now = FrameNow()
    s.ticks = s.ticks + 1
    if read and now == s.frame and s.ticks < 5 then
        return      -- (still the frame the write began in: the update was registered before this frame's updates ran)
    end
    s.waiting = false
    EVENT_MANAGER:UnregisterForUpdate(SAVE_FRAME_NAME)
    local took = read and now - s.frame or -1
    if s.count > SAVE_LINE_FIRST and took < SAVE_LINE_MS then
        return
    end
    local cpu = rawget(_G, "GetTotalUserAddOnCPUTimeUsedLastFrameMS")
    local okCpu, addonMs = false, nil
    if type(cpu) == "function" then
        okCpu, addonMs = pcall(cpu)
    end
    if okCpu and type(addonMs) == "number" and s.before >= 0 and took >= 0 then
        GSL.Log("save data write %d: began in a frame of %d ms (the add-ons' %d ms of it; the frame before %d ms) in %s; saved: %s; %s; %s",
            s.count, took, addonMs, s.before, s.scene, s.saved, s.disk, GSL.MemText())
    else
        GSL.Log("save data write %d: began in a frame of %s ms (the add-ons' %s of it; the frame before %s) in %s; saved: %s; %s; %s",
            s.count, took >= 0 and tostring(took) or "?", okCpu and type(addonMs) == "number" and (tostring(addonMs) .. " ms") or "time not read",
            s.before >= 0 and (tostring(s.before) .. " ms") or "not read", s.scene, s.saved, s.disk, GSL.MemText())
    end
end

-- (Never throws; ends in its fifth frame at most; one ERROR line a UI load at most.)
local function saveFrameUpdate()
    local ok, err = pcall(SaveFrameTick)
    if not ok then
        saveWatch.waiting = false
        pcall(EVENT_MANAGER.UnregisterForUpdate, EVENT_MANAGER, SAVE_FRAME_NAME)
        if not saveWatch.faultSaid then
            saveWatch.faultSaid = true
            pcall(GSL.RecordError, "LookupSaveFrame", err)
        end
    end
end

---EVENT_SAVE_DATA_START: count it, and time its frame (a write begun while the last one's frame is awaited is counted only).
local function SaveStart()
    local s = saveWatch
    s.count = s.count + 1
    if s.waiting then
        return
    end
    local read, now = FrameNow()
    if not read then
        return
    end
    local delta = rawget(_G, "GetFrameDeltaTimeMilliseconds")
    local okDelta, before = false, nil
    if type(delta) == "function" then
        okDelta, before = pcall(delta)
    end
    s.before = okDelta and type(before) == "number" and math.floor(before + 0.5) or -1
    s.frame, s.ticks = now, 0
    local scene = SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene()
    s.scene = scene and scene:GetName() or "no scene"
    local okReg, done = pcall(EVENT_MANAGER.RegisterForUpdate, EVENT_MANAGER, SAVE_FRAME_NAME, 0, GSL.Metered("LookupSaveFrame", saveFrameUpdate))
    s.waiting = okReg and done ~= false
end

---The saved figures, once, at load (GuildSalesLedgerMain, after its load line): this add-on's saved text by part from
---the figures the add-on already works out at load, and the add-on manager's disk figures (nil-guarded: a client
---without them says "not read").
---@param parts table { sales = { bytes, strings }, scans = ..., store = ..., gone = ... } (a part not read: nil)
---@param manager any the game's add-on manager (GetAddOnManager()), or nil
function Lookup.SavedAtLoad(parts, manager)
    local function part(name)
        local p = parts and parts[name]
        return type(p) == "table" and tonumber(p[1]) or 0, type(p) == "table" and tonumber(p[2]) or 0
    end
    local sb, sn = part("sales")
    local cb, cn = part("scans")
    local mb, mn = part("store")
    local gb, gn = part("gone")
    local MB = 1024 * 1024
    saveWatch.saved = GSL.Fmt("this add-on about %.2f MB of text in %d string(s) at load (sales %.2f MB in %d, scans %.2f MB in %d, the store %.2f MB in %d, gone %.2f MB in %d)",
        (sb + cb + mb + gb) / MB, sn + cn + mn + gn, sb / MB, sn, cb / MB, cn, mb / MB, mn, gb / MB, gn)
    local total, own = nil, nil
    if manager ~= nil and (type(manager) == "table" or type(manager) == "userdata") then
        local okTotal, value = pcall(function() return manager:GetTotalUserAddOnSavedVariablesDiskUsageMB() end)
        total = okTotal and tonumber(value) or nil
        local okCount, count = pcall(function() return manager:GetNumAddOns() end)
        for index = 1, okCount and tonumber(count) or 0 do
            local okName, name = pcall(function() return manager:GetAddOnInfo(index) end)
            if okName and name == GSL.name then
                local okOwn, mine = pcall(function() return manager:GetUserAddOnSavedVariablesDiskUsageMB(index) end)
                own = okOwn and tonumber(mine) or nil
                break
            end
        end
    end
    saveWatch.disk = total and GSL.Fmt("all add-ons %.2f MB on disk at load, this one %s", total, own and string.format("%.2f", own) or "not read")
        or "all add-ons' saved data on disk not read at load (the game gives no figure)"
    return saveWatch.saved, saveWatch.disk
end

-- The held button after Back out of the Market (gsl-ux3). James, 2026-12-08 about 12:40: "when I held triangle to
-- search, then backed out of the market, the hold triangle wasnt rendered till i hovered a different item and came back".
-- The cause: the manager tells of a scene HIDDEN only after it has shown the next one (zo_scenemanager_leader.lua:343-392
-- shows it, zo_scenemanager_base.lua:284-295 then fires SceneStateChanged). Back from the Market shows the inventory,
-- which lays its item's tooltip out as it shows (gamepadinventory.lua:186 -> :361); the Market's HIDDEN, told after,
-- took the button off and forgot every tooltip's item, so nothing was left to put it back until another tooltip was
-- laid out. So a scene's leaving speaks for the screen on show only while that scene is the one on show: what it holds
-- (the button, the items remembered, the keybind seen taken) is let go as it begins to hide (it is current then), and a
-- HIDDEN told once the next scene is current lets go nothing of that one.
local backFromMarket = nil  -- the Market shown for an item began to hide: the next named scene shown says where its button stands

local function LetGo()
    Remove()
    skipScene = nil
    for tooltipType in pairs(shownLinks) do
        shownLinks[tooltipType] = nil
    end
end

local function OnSceneState(scene, _oldState, newState)
    local sceneName = scene and scene:GetName()
    if sceneName == "gamepad_inventory_root" and (newState == SCENE_SHOWN or newState == SCENE_HIDDEN) then
        Lookup.MemMark(newState == SCENE_SHOWN and "inventory shown" or "inventory hidden")
    end
    local onShow = scene ~= nil and SCENE_MANAGER:GetCurrentScene() == scene
    if newState == SCENE_HIDING or newState == SCENE_HIDDEN then
        if onShow then
            LetGo()
        end
        if newState == SCENE_HIDING and aside and sceneName == GSL.Table.SCENE_NAME then
            backFromMarket = true
        end
        -- The Market shown for an item has gone (not: left for a preview, to which it comes back).
        if newState == SCENE_HIDDEN and aside and sceneName == GSL.Table.SCENE_NAME then
            local screen = GSL.Table.GetScreen()
            if not (screen and screen.away) then
                Restore()
            end
        end
    elseif newState == SCENE_SHOWN and onShow then
        if aside and not aside.sought and sceneName == GSL.Table.SCENE_NAME then
            -- The Market opened for an item is the scene on show: its row is sought where its reading has ended too.
            Lookup.Seek()
        end
        if Missing() == nil and CurrentLink() then
            -- A tooltip laid out while the scene was still coming up.
            TryAdd()
        end
        if backFromMarket then
            backFromMarket = nil
            if SCENES[sceneName] ~= nil then
                GSL.Log("lookup: back in %s from the Market: the held button %s", sceneName, added and "is on the strip"
                    or GSL.Fmt("is NOT on the strip (%s)", CurrentLink() == nil and "no item's tooltip is up" or skipScene == sceneName and "another button holds its keybind" or tostring(Missing() or "not offered")))
            end
        end
    end
end

local onLayout, onClear = Guard("LookupLayoutItem", OnLayoutItem), Guard("LookupClearLines", OnClearLines)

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
    -- SecurePostHook only: the game's LayoutItem and ClearLines run first and whole, the lookup's reading follows (a
    -- ZO_PostHook would run the game's call inside the add-on's closure, untrusted on a console: reports/taint/report.md,
    -- A6/A7). A tooltip the game made before the add-on loaded holds the class's functions as its own and is left so:
    -- no button on its item until a reload. Through 0.56.3 it was wrapped on itself with ZO_PostHook (HookMadeBefore),
    -- which never ran in his sessions ("0 tooltip(s) made before the add-on").
    local hook = rawget(_G, "SecurePostHook")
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
    if not sceneHeard then
        sceneHeard = true
        manager:RegisterCallback("SceneStateChanged", Guard("LookupSceneState", OnSceneState))
    end
    if not saveHeard then
        saveHeard = true
        -- A post-hook on the global the game calls by name, with SecurePostHook only (review S3): the game's own call
        -- runs first and stays its own, the reading follows it. ZO_PostHook would wrap the game's save in the add-on's
        -- code, so where a client lacks SecurePostHook there is no hook and no line (logging only).
        local secure = rawget(_G, "SecurePostHook")
        if type(secure) == "function" and type(rawget(_G, "ZO_SavePlayerConsoleProfile")) == "function" then
            secure(_G, "ZO_SavePlayerConsoleProfile", Guard("LookupProfileSave", OnProfileSave))
        end
        -- (gsl-save, review-gate R1) The game's save function, captured once, here, before any press: the stand-in
        -- forwards only to it, and a press swaps the global only where it is exactly this function.
        local captured = rawget(_G, "ZO_SavePlayerConsoleProfile")
        if type(captured) == "function" and captured ~= standIn then
            gameSave = captured
        end
        -- (gsl-ux3) The inventory's list switches, after the game's call (SecurePostHook only, as above): a category backed out of.
        local inventoryClass = rawget(_G, "ZO_GamepadInventory")
        if type(secure) == "function" and type(inventoryClass) == "table" and type(inventoryClass.SwitchActiveList) == "function" then
            secure(inventoryClass, "SwitchActiveList", Guard("LookupBackOut", function(inventory) Lookup.BackOut(inventory) end))
        end
        local events = rawget(_G, "EVENT_MANAGER")
        if events and rawget(_G, "EVENT_SAVE_DATA_START") and rawget(_G, "EVENT_SAVE_DATA_COMPLETE") then
            events:RegisterForEvent(GSL.name .. "_LookupSaveStart", EVENT_SAVE_DATA_START, Guard("LookupSaveStart", function() SaveStart(); SaveMark("save data write began"); BackOutWrite() end))
            events:RegisterForEvent(GSL.name .. "_LookupSaveDone", EVENT_SAVE_DATA_COMPLETE, Guard("LookupSaveDone", function() SaveMark("save data write completed") end))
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

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("LookupActions")
end
