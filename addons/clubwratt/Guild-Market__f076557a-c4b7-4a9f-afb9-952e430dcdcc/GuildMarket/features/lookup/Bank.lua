-- LookupBank: the game's two gamepad banks as places the add-on's screen may sit inside, so the lookup's Market opens
-- on an item there with the bank still open (James, 2026-12-16: "when I'm withdrawing or, I guess, probably depositing
-- from my bank, I would like to see the full market when I hold triangle ... or from my furnishing vault, or
-- potentially my storage coffers as well (just other places where an item can be listed and I can hover it)").
--   the bank        GAMEPAD_BANKING in its scene "gamepad_banking": the player's bank, a house's storage chest or
--                   coffer and the furnishing vault alike, by the bag the game opened (ZO_GamepadBanking:OnOpenBank,
--                   banking_gamepad.lua:149-179)
--   the guild bank  GAMEPAD_GUILD_BANK in its scene "gamepad_guild_bank" (ZO_GuildBank_Gamepad,
--                   inventory/gamepad/guildbank_gamepad.lua:166-194)
-- Both are ZO_BankingCommon_Gamepad (banking_gamepad.lua:136, guildbank_gamepad.lua:166): one parametric list screen
-- with Withdraw and Deposit tabs in its header, and one handling of its lists, tooltips and scene
-- (bankingcommon_gamepad.lua), so one cover serves both, told which screen and scene it covers.
--
-- Why inside: each bank's scene is an interaction's (ZO_InteractScene with BANKING_INTERACTION or
-- GUILD_BANKING_INTERACTION: banking_gamepad.lua:139, guildbank_gamepad.lua:171); a scene shown over it ends the
-- interaction as it hides (interactscene.lua:46-83), so the bank would close under him. Inside its scene no scene
-- changes.
--
--   LookupBank.HOST, LookupBank.SCENE              "bank", "gamepad_banking"
--   LookupBank.GUILD_HOST, LookupBank.GUILD_SCENE  "guild bank", "gamepad_guild_bank"
--                                                  each the shell's host (Shell.Host), no priority over its scene's
--                                                  other listeners
--   LookupBank.Groups() -> groups or nil           the bank's own group of buttons, once the game has made it
--                                                  (mainKeybindStripDescriptor, banking_gamepad.lua:492-607, on both
--                                                  its tabs), which holds Square held, for Stow All Furniture, in
--                                                  sight on the furnishing vault's deposit side alone (:545-554).
--                                                  The guild bank's buttons hold no Square held
--   LookupBank.Busy(host) -> words or nil          why the Market may not sit inside that host now: the guild bank
--                                                  still fetching its guild's items (below); nil otherwise
--
-- The cover, of the shared pieces (ui/Cover) and the bank's own: the screen's control and the first quadrant's
-- backdrop out of sight (the scenes' fragments: gamepadingamescenes.lua:36-43, :951-957), every group of buttons off
-- the strip (the bank's own, its item's actions, the list's triggers, the header's tabs, the lookup's, any other
-- add-on's) and the guild bank's guild selector, a lone button its header puts there while the header has the focus
-- (guildbank_gamepad.lua:770-792), the current list made inactive and the screen taken off the pad by the screen's
-- own DeactivateCurrentList (parametricscrolllistscreen.lua:133-141, as the banks' own currency selector does:
-- bankingcommon_gamepad.lua:524-547), the header's tabs inactive, the two tooltips cleared. Given back while the
-- scene shows, newest first: the item's tooltip laid by the bank's own LayoutBankingEntryTooltip, the tabs, the list
-- and the pad by ActivateCurrentList, the strip's groups and buttons. The list's cursor is never moved: Back finds the
-- same tab and the same item. What the bank's own code changes meanwhile (gold or an item in or out, a withdraw or
-- deposit the server answers, the guild's ranks) waits under the cover, since a list refreshes only as its control
-- updates in sight (inventorylist_gamepad.lua:118-131), and is done as the screen is in sight again: the list asked
-- again puts the buttons for the item under its cursor. The guild's name in the footer stays, as at a trader.
--
-- The guild bank fetches its guild's items as it opens and as he picks another guild: from EVENT_GUILD_BANK_SELECTED
-- to EVENT_GUILD_BANK_ITEMS_READY it is loading (IsLoadingGuildBank: guildbank_gamepad.lua:298-318, :800-809). Their
-- arrival, or the fetch failing (:276-282), takes the screen out of its header and makes its current list active
-- with its buttons on the strip wherever the header has the focus (SetWithdrawLoadingControlShown, :256-273, through
-- RequestLeaveHeader, parametricscrolllistscreen.lua:439-451): under the cover its list would answer the pad. So
-- while it loads the press gives the card (Busy). A withdraw or deposit is no such state: the screen sends it
-- (TransferFromGuildBank, TransferToGuildBank: guildbank_gamepad.lua:521-547) and waits on nothing; the server's
-- answer is an event of the kind above.
--
-- While covered, a bank's own code lays its tooltips again where its inventory changes (banking_gamepad.lua:708-714,
-- guildbank_gamepad.lua:289-296): after its call the left one is cleared and the shell lays the screen's own beside
-- it again (Shell.Beside), as the trader's cover does after its results' tooltip.
--
-- The bank's search box is put out of sight by its own control, not only with the screen round it: whether a bank
-- has a search to enter is read from that control's own flag (IsTextSearchEntryHidden,
-- zo_gamepadparametricscrolllistscreen.lua:377-383), by the game's RequestEnterHeader (:426-428) and by another
-- add-on's way into a search (Jump to Search, on right on the D-pad while the bank's scene shows, which the scene
-- under the Market still does). With the flag left as it was, right on a Market row also put the hidden bank into
-- its search header, its buttons on the strip over the Market's (test/features/lookup/bank_jumptosearch_test.lua).
local GM = GuildMarket
local Signal = GM.Signal
local Loop = GM.Loop
local Events = GM.Events
local Cover = GM.Cover
local Shell = GM.Shell
local Tooltips = GM.Tooltips

local LookupBank = {}

LookupBank.HOST = "bank"
LookupBank.SCENE = "gamepad_banking"
LookupBank.GUILD_HOST = "guild bank"
LookupBank.GUILD_SCENE = "gamepad_guild_bank"

-- By host: its scene's name, the game's globals of its screen and of its scene, the screen's field holding a lone
-- button of its own, and its method saying it is loading, where it has them.
local BANKS = {
  [LookupBank.HOST] = { scene = LookupBank.SCENE, screen = "GAMEPAD_BANKING", object = "GAMEPAD_BANKING_SCENE" },
  [LookupBank.GUILD_HOST] = { scene = LookupBank.GUILD_SCENE, screen = "GAMEPAD_GUILD_BANK",
    object = "GAMEPAD_GUILD_BANK_SCENE", lone = "switchActiveGuildKeybind", loading = "IsLoadingGuildBank" },
}

local covered = nil             -- the bank's screen under the cover now

local function Uncovered()
  covered = nil
end

local function BankCover(bank)
  return function(take)
    local screen, scene = rawget(_G, bank.screen), rawget(_G, bank.object)
    if type(screen) ~= "table" or not scene then
      error("the game's " .. bank.screen .. " is not made: the add-on's screen cannot sit inside it", 2)
    end
    Cover.Hide(take, screen.control)
    Cover.Hide(take, screen.textSearchHeaderControl)
    Cover.Hide(take, rawget(_G, "ZO_SharedGamepadNavQuadrant_1_Background"))
    Cover.Strip(take, scene, bank.lone and screen[bank.lone])
    screen:DeactivateCurrentList()
    take(Cover.While(scene, function() screen:ActivateCurrentList() end))
    Cover.Header(take, scene, screen.header)
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
    Cover.Tooltip(take, scene, function() screen:LayoutBankingEntryTooltip(screen:GetTargetData()) end)
    covered = screen
    take(Uncovered)
  end
end

-- The entry under a bank's cursor, whose tooltip it lays on the left (LayoutBankingEntryTooltip,
-- bankingcommon_gamepad.lua:768-783), for the price lines' stack (game/Tooltips, Selected): the game names no slot
-- of the guild bank's own items (itemtooltips.lua:1917), nor of vendor trash (:936-943).
local function Entry(bank)
  return function()
    local screen, scene = rawget(_G, bank.screen), rawget(_G, bank.object)
    local data = scene and scene:IsShowing() and screen:GetTargetData()
    if data then
      return data.bagId, data.slotIndex
    end
  end
end

for host, bank in pairs(BANKS) do
  Shell.Host(host, { scene = bank.scene, cover = BankCover(bank) })
  Tooltips.Selected("the " .. host .. "'s", GAMEPAD_LEFT_TOOLTIP, Entry(bank))
end

function LookupBank.Groups()
  local screen = rawget(_G, BANKS[LookupBank.HOST].screen)
  local group = type(screen) == "table" and screen.mainKeybindStripDescriptor
  return type(group) == "table" and { group } or nil
end

function LookupBank.Busy(host)
  local bank = BANKS[host]
  local screen = bank and bank.loading and rawget(_G, bank.screen)
  if type(screen) == "table" and screen[bank.loading](screen) then
    return "the " .. host .. " is still fetching its items"
  end
  return nil
end

local function AfterTooltip(screen)
  if covered ~= nil and covered == screen then
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
    Shell.Beside()
  end
end

Signal.On(Loop.LOADED, function()
  for host, bank in pairs(BANKS) do
    local screen = rawget(_G, bank.screen)
    if type(screen) == "table" and type(screen.LayoutBankingEntryTooltip) == "function" then
      Events.Hook(screen, "LayoutBankingEntryTooltip", "lookup: the " .. host .. "'s tooltip", AfterTooltip)
    end
  end
end)

GM.LookupBank = LookupBank
