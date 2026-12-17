-- JumpToSearch: the tab's search offered to Jump to Search, James's add-on that takes D-pad Right on the game's
-- screens with a search box in their header: from any row it enters the box and opens the text entry, as his
-- `/jts keyboard` says; Down returns to the row (projects/jump-to-search, README.md). The tab joins it as other
-- add-ons' screens do, by its JumpToSearch.RegisterScreen (Main.lua there), on the Inventory's scene, which the tab
-- shares with Jump to Search's own target for the Inventory. On Right it asks each screen of the shown scene in turn
-- (FocusActions.TryJump there), and the Inventory's answers only where its box is in sight, which it is not on the
-- tab (Tab.lua step 4). So while the tab is up the tab hands it a screen with the surface of the game's own search
-- header (zo_gamepadparametricscrolllistscreen.lua:377-437: the calls Jump to Search makes), and no screen
-- otherwise. The press, its key's going up and the text entry are Jump to Search's; the tab binds no D-pad Right.
-- Jump to Search is optional (## OptionalDependsOn, so its files load first). Without it, or with one that takes no
-- second screen on a scene (0.3.2 and before), Right does on the tab what it does on the game's Inventory, nothing,
-- and the search is reached as the game reaches its own, by Up from the first row.
--
--   JumpToSearch.Offer(enter, type) -> text   at the add-on's load: enter() puts the cursor on the tab's search, as
--                                             Up from the first row does; type() opens the text entry on its box.
--                                             The text says what Jump to Search did, for the load line
local AI = AllInventories
local Tab, SearchBox = AI.Tab, AI.SearchBox

local JumpToSearch = {}

-- The Inventory's scene, as Jump to Search names it for its own Inventory target (JumpToSearchScreenUtils.lua:45).
JumpToSearch.SCENE = "gamepad_inventory_root"
-- The tab's name among Jump to Search's screens: its log lines and `/jts status` say it. Jump to Search refuses a
-- name already taken, and Better Character Overview registers its own screen as "allinventories"
-- (BetterCharacterOverviewScreenActions.lua:709), so the tab's name is its own.
JumpToSearch.NAME = "allinventories-tab"

local enter, typeIn = nil, nil

-- The tab's search as a screen of the game's with a search header.
local screen = {}

function screen:RequestEnterHeader()
  enter()
end

function screen:IsHeaderActive()
  return SearchBox.Lit()
end

function screen:IsTextSearchEntryHidden()
  return not SearchBox.Shown()
end

-- Jump to Search asks to open the text entry (true) right after it has entered; as the game's own does, only on a
-- search the cursor is on.
function screen:SetTextSearchFocused(focused)
  if focused and SearchBox.Lit() then
    typeIn()
  end
end

-- The screen while the tab is the one shown, with the box's header, made with the tab's list, under the names the
-- game's screens give it: Jump to Search hears its FocusDeactivated as the search is left.
local function InFront()
  if Tab.Up() then
    screen.textSearchHeaderFocus = SearchBox.Header()
    screen.headerFocus = screen.textSearchHeaderFocus
    return screen
  end
  return nil
end

function JumpToSearch.Offer(onEnter, onType)
  enter, typeIn = AI.Guard("jump to search: enter", onEnter), AI.Guard("jump to search: text entry", onType)
  local jts = rawget(_G, "JumpToSearch")
  if type(jts) ~= "table" then
    return "not installed: Right does nothing on the tab; Up from the first row enters its search"
  end
  local ok, registered = pcall(jts.RegisterScreen, JumpToSearch.NAME, JumpToSearch.SCENE, InFront)
  if ok and registered == true then
    return "the tab's search registered: Right enters it"
  end
  return ("%s took no screen on the Inventory's scene (%s): Right does nothing on the tab; Up from the first row "
    .. "enters its search"):format(tostring(jts.version), tostring(registered))
end

AI.JumpToSearch = JumpToSearch
