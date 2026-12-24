-- The one global: MasterWritsCompanion. Every file starts with a local reference to it.
MasterWritsCompanion = {
  name = "MasterWritsCompanion",
  -- Shown in both window titles; keep in step with Version in the manifest.
  VERSION = "0.5.6b",
  -- Dev build: keeps the log. The release zip is built with this set to false.
  DEV = false,
  -- Free bag slots kept for rewards: left when withdrawing, and needed to start writ quests or hand writs in
  -- (Autodelivery). One rule for every kind of writ.
  BAG_RESERVE = 4,
  COLOR = { RED = "FF5555", GREEN = "55FF55", GREY = "999999", YELLOW = "FFDD44", BLUE = "5AAEFF", ORANGE = "F0B44C", PURPLE = "B48CFF" },
}
local MasterWritsCompanion = MasterWritsCompanion

local SV_DEFAULTS = {
  includeBag = true,
  includeBank = true,
  showCompleted = true,
  sealedChoices = {},
  keepItems = {},
  keyTab = "alchemy",
  tab = "all",
  windowOpen = false,
}

function MasterWritsCompanion.Print(fmt, ...)
  CHAT_ROUTER:AddSystemMessage("[MasterWritsCompanion] " .. string.format(fmt, ...))
end

-- Log kept in SavedVariables, never printed; only the newest LOG_LIMIT lines.
local LOG_LIMIT = 3000

function MasterWritsCompanion.Log(fmt, ...)
  if not MasterWritsCompanion.DEV or not MasterWritsCompanion.sv then return end
  local log = MasterWritsCompanion.sv.log or {}
  MasterWritsCompanion.sv.log = log
  table.insert(log, string.format("%s %s", os.date("%Y-%m-%d %H:%M:%S"), string.format(fmt, ...)))
  while #log > LOG_LIMIT do
    table.remove(log, 1)
  end
end

-- Runs fn and logs its duration when it is PERF_LOG_MS or more.
local PERF_LOG_MS = 20
function MasterWritsCompanion.Timed(label, fn, ...)
  if not MasterWritsCompanion.DEV then return fn(...) end
  local started = GetGameTimeMilliseconds()
  local a, b, c = fn(...)
  local took = GetGameTimeMilliseconds() - started
  if took >= PERF_LOG_MS then
    MasterWritsCompanion.Log("Perf: %s %d ms", label, took)
  end
  return a, b, c
end

function MasterWritsCompanion.Colorize(hex, text)
  return string.format("|c%s%s|r", hex, text)
end

function MasterWritsCompanion.ItemName(link)
  return zo_strformat("<<C:1>>", GetItemLinkName(link))
end

-- Writ order, A-Z: item name, then set, style, trait name (Divines, not the stone) for gear and the effect
-- ids for alchemy. The default list order and the crafting order. Returns nil when all are equal.
local WRIT_ORDER_FIELDS = { "name", "setName", "styleName", "traitName", "effectOrder" }
function MasterWritsCompanion.WritOrder(a, b)
  for _, field in ipairs(WRIT_ORDER_FIELDS) do
    local x, y = zo_strlower(a[field] or ""), zo_strlower(b[field] or "")
    if x ~= y then return x < y end
  end
end

-- Puts an item link into the chat input the way the game does it: style "brackets", default text.
-- Crafting order: MasterWritsCompanion.WritOrder (as the list's default order), then the key.
function MasterWritsCompanion.CraftOrder(a, b)
  local before = MasterWritsCompanion.WritOrder(a, b)
  if before ~= nil then return before end
  return a.key < b.key
end

function MasterWritsCompanion.LinkInChat(link)
  local data = link:match("^|H%d:(.-)|h")
  ZO_LinkHandler_InsertLink(data and string.format("|H%d:%s|h|h", LINK_STYLE_BRACKETS, data) or link)
end

-- A crafting passive's value via GetNonCombatBonus (language-independent); nil if the constant is missing.
function MasterWritsCompanion.SkillBonus(constantName)
  local bonus = _G[constantName]
  if bonus == nil then return nil end
  return GetNonCombatBonus(bonus)
end

-- Filled slots of these bags holding one of these item types (any if nil), as { bag, slot } pairs.
-- Uses the game's inventory cache; a bag whose cache is incomplete is read slot by slot.
function MasterWritsCompanion.ItemSlots(bags, itemTypes)
  local result = {}
  for _, bag in ipairs(bags) do
    local cache = SHARED_INVENTORY:GetOrCreateBagCache(bag)
    local cached = 0
    if cache then
      for _ in pairs(cache) do
        cached = cached + 1
      end
    end
    if cache and cached == GetNumBagUsedSlots(bag) then
      for slot, data in pairs(cache) do
        if not itemTypes or itemTypes[data.itemType] then
          table.insert(result, { bag, slot })
        end
      end
    else
      for slot = 0, GetBagSize(bag) - 1 do
        local itemType = GetItemType(bag, slot)
        if itemType ~= ITEMTYPE_NONE and (not itemTypes or itemTypes[itemType]) then
          table.insert(result, { bag, slot })
        end
      end
    end
  end
  return result
end

-- A writ quest accepts only items crafted by the turning-in character.
function MasterWritsCompanion.IsMine(bag, slot)
  return zo_strformat("<<1>>", GetItemCreatorName(bag, slot)) == zo_strformat("<<1>>", GetUnitName("player"))
end

-- Upper-cases the first letter only (<<C:1>> capitalizes every word, wrong in German and Russian).
-- Handles Latin, common accented letters and Cyrillic.
local UPPER_FIRST = {
  ["ä"] = "Ä", ["ö"] = "Ö", ["ü"] = "Ü", ["à"] = "À", ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ё"] = "Ё",
}
function MasterWritsCompanion.CapitalFirst(text)
  if not text or text == "" then return text or "" end
  local first, second = text:byte(1), text:byte(2) or 0
  if first >= 97 and first <= 122 then return string.char(first - 32) .. text:sub(2) end
  local two = text:sub(1, 2)
  if UPPER_FIRST[two] then return UPPER_FIRST[two] .. text:sub(3) end
  if first == 0xD0 and second >= 0xB0 and second <= 0xBF then -- Cyrillic a-p
    return string.char(0xD0, second - 0x20) .. text:sub(3)
  elseif first == 0xD1 and second >= 0x80 and second <= 0x8F then -- Cyrillic r-ya
    return string.char(0xD0, second + 0x20) .. text:sub(3)
  end
  return text
end

-- The item a writ asks for: language pattern, else first parentheses, else the task line up to ';' or '.'.
local function MatchItemName(text, pattern)
  -- A line break at the end, so patterns ending in "[;\n]" also find the last line.
  local name = pattern and (text .. "\n"):match(pattern)
  if name and name ~= "" then return name end
  -- Other client languages usually put the item in parentheses.
  name = text:match("%(([^()\n]+)%)")
  if name and name ~= "" then return name end
  -- Many languages put a "Consume to start quest:" line first; the task is on the next line.
  local task = text:match("^[^\n]*:%s*\n%s*([^\n]+)") or text
  task = (task:match("^[^;]*") or task):match("^%s*(.-)%s*$")
  return task:match("^(.-)%.$") or task
end

function MasterWritsCompanion.WritItemName(text, pattern)
  return MasterWritsCompanion.CapitalFirst(MatchItemName(text or "", pattern))
end

-- English writ texts lowercase some words ("platinum Necklace"): every word is capitalized there only;
-- other languages keep their own case.
function MasterWritsCompanion.GearDisplayName(name)
  if GetCVar("language.2") == "en" then return zo_strformat("<<C:1>>", name) end
  return MasterWritsCompanion.CapitalFirst(name)
end

function MasterWritsCompanion.LinkFromItemId(itemId)
  return string.format("|H1:item:%d:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", itemId or 0)
end

local function OnSlash(args)
  local cmd = zo_strlower(zo_strtrim(args or ""))
  if cmd == "" then
    MasterWritsCompanion.UI.Toggle()
  elseif cmd == "report" then
    MasterWritsCompanion.Report.Summary()
  elseif cmd == "craft" then
    MasterWritsCompanion.Craft.Start()
  elseif cmd == "stop" then
    MasterWritsCompanion.Activity.Stop()
  elseif (cmd == "log" or cmd == "log clear") and not MasterWritsCompanion.DEV then
    MasterWritsCompanion.Print(MasterWritsCompanion.L.LOG_NONE)
  elseif cmd == "log" then
    MasterWritsCompanion.Print(MasterWritsCompanion.L.LOG_INFO,
      #(MasterWritsCompanion.sv.log or {}))
  elseif cmd == "log clear" then
    MasterWritsCompanion.sv.log = {}
    MasterWritsCompanion.Print(MasterWritsCompanion.L.LOG_CLEARED)
  else
    MasterWritsCompanion.Print("%s", MasterWritsCompanion.L.COMMANDS)
  end
end

local function OnPlayerActivated()
  EVENT_MANAGER:UnregisterForEvent(MasterWritsCompanion.name, EVENT_PLAYER_ACTIVATED)
  -- The quest journal is loaded by now: settle quests that changed while the addon couldn't see them.
  MasterWritsCompanion.Journal.Reconcile()
  MasterWritsCompanion.Log("Login: v%s dev, %s, API %d, LibCharacterKnowledge %s, LibSets %s", MasterWritsCompanion.VERSION, GetUnitName("player"),
    GetAPIVersion(), LibCharacterKnowledge and "yes" or "no", LibSets and "yes" or "no")
  -- The window comes back if it was open when the game was left.
  if MasterWritsCompanion.sv.windowOpen then
    MasterWritsCompanion.UI.Show()
  end
end

local function OnAddOnLoaded(_, addonName)
  if addonName ~= MasterWritsCompanion.name then return end
  EVENT_MANAGER:UnregisterForEvent(MasterWritsCompanion.name, EVENT_ADD_ON_LOADED)
  MasterWritsCompanion.sv = ZO_SavedVars:NewAccountWide("MasterWritsCompanionSV", 1, nil, SV_DEFAULTS)
  -- "Hide skipped" became "Skipped" (checked = shown).
  if MasterWritsCompanion.sv.showSkipped == nil then
    MasterWritsCompanion.sv.showSkipped = not MasterWritsCompanion.sv.hideSkipped
  end
  MasterWritsCompanion.sv.hideSkipped = nil
  -- keyItems meant "show in Materials Used"; Keep materials (keepItems) starts fresh with its own defaults.
  MasterWritsCompanion.sv.keyItems = nil
  -- Potions were told by name before 0.4.9b: those names, previews and icons (by name) are dropped.
  if MasterWritsCompanion.sv.potionNames or MasterWritsCompanion.sv.alchemyResults then
    MasterWritsCompanion.sv.potionNames, MasterWritsCompanion.sv.alchemyResults, MasterWritsCompanion.sv.potionIcons = nil, nil, nil
  end
  -- Quest names are stored in the client's language: dropped and relearned after a language change.
  -- Holiday quest and mediator names are kept.
  local language = GetCVar("language.2")
  if MasterWritsCompanion.sv.language and MasterWritsCompanion.sv.language ~= language then
    for _, key in ipairs({ "questCrafts" }) do
      MasterWritsCompanion.sv[key] = nil
    end
  end
  MasterWritsCompanion.sv.language = language
  -- A log left by a dev build isn't kept by the release build.
  if not MasterWritsCompanion.DEV then
    MasterWritsCompanion.sv.log = nil
  end
  -- First: what others do on the same events already finds the old recipes and plan dropped.
  MasterWritsCompanion.Recipes.Init()
  MasterWritsCompanion.Plan.Init()
  MasterWritsCompanion.Session.Init()
  MasterWritsCompanion.XpBonus.Init()
  MasterWritsCompanion.Rewards.Init()
  MasterWritsCompanion.Journal.Compact()
  MasterWritsCompanion.WritTooltip.Init()
  MasterWritsCompanion.GuildStore.Init()
  MasterWritsCompanion.OpenButton.Init()
  MasterWritsCompanion.Marks.Init()
  MasterWritsCompanion.Bank.Init()
  MasterWritsCompanion.UI.Init()
  MasterWritsCompanion.XpWindow.Init()
  MasterWritsCompanion.KeyWindow.Init()
  MasterWritsCompanion.TurnIn.Init()
  -- Old data no longer used.
  for _, key in ipairs({ "probe", "probeGear", "alchemyDump", "turnInLog", "alchemyLearnLog", "alchemyNames",
      "alchemyChoice", "autoHandIn", "minimized", "potionItems", "pinned" }) do
    MasterWritsCompanion.sv[key] = nil
  end
  SLASH_COMMANDS["/mwc"] = OnSlash
  EVENT_MANAGER:RegisterForEvent(MasterWritsCompanion.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(MasterWritsCompanion.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
