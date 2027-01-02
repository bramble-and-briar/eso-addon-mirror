-- Kozy Build Share & Export, (c) 2026 Kozy, all rights reserved (see LICENSE). Built with AI assistance (Claude).
-- Kozy Build Share & Export: reads the character and opens kozy-eso.com/build-editor/import#<payload>.
-- Payload format is documented in src/lib/addon-import.ts. Gear, glyphs, skills and passives are read by the
-- game's own ids, so they do not depend on the client language; only buff names (Mundus, food) are names.
local ADDON = "KozyEsoBuildPort"
local VERSION = "0.14.0"
-- Single global namespace (Passives.lua creates it first); SavedVariables is the only other global.
KozyEsoBuildPort = KozyEsoBuildPort or {}
local KEBP = KozyEsoBuildPort
local URL = "https://kozy-eso.com/build-editor/import#"

local EQUIP = {
  { EQUIP_SLOT_HEAD, "head" }, { EQUIP_SLOT_CHEST, "chest" }, { EQUIP_SLOT_SHOULDERS, "shoulders" },
  { EQUIP_SLOT_HAND, "hands" }, { EQUIP_SLOT_WAIST, "waist" }, { EQUIP_SLOT_LEGS, "legs" },
  { EQUIP_SLOT_FEET, "feet" }, { EQUIP_SLOT_NECK, "necklace" },
  { EQUIP_SLOT_RING1, "ring1" }, { EQUIP_SLOT_RING2, "ring2" },
  { EQUIP_SLOT_MAIN_HAND, "b1m" }, { EQUIP_SLOT_OFF_HAND, "b1o" },
  { EQUIP_SLOT_BACKUP_MAIN, "b2m" }, { EQUIP_SLOT_BACKUP_OFF, "b2o" },
}

-- Strip ESO grammar markers ("Name^F"), colour codes and apostrophes; every other run of
-- non-alphanumerics becomes "-". Output is URL-safe as is and the site normalises names the same way.
local function clean(s)
  s = tostring(s or "")
  s = s:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
  s = zo_strformat("<<1>>", s)
  s = s:gsub("\226\128\153", ""):gsub("'", "")
  s = s:gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", "")
  return s
end

local JEWELRY = { necklace = true, ring1 = true, ring2 = true }

-- Glyph types of the game (ENCHANTMENT_SEARCH_CATEGORY_TYPE numbers, the same in every language) and the
-- short codes of ENCHANT_CODE in src/lib/addon-import.ts.
local GLYPH_CODE = {
  armor   = { [11] = "h", [13] = "m", [17] = "s", [36] = "p" },
  jewelry = { [31] = "ip", [32] = "im", [33] = "dp", [34] = "ds", [12] = "rh", [14] = "rm", [18] = "rs", [37] = "rp" },
  weapon  = { [1] = "wfo", [2] = "wwd", [3] = "wsh", [4] = "wcr", [6] = "wfl", [9] = "wfr", [10] = "wha", [16] = "wpo",
              [19] = "wwk", [20] = "whe", [22] = "wst", [23] = "wma", [24] = "wob", [35] = "wpr" },
}
-- What /kbe debug prints, one line per thing read.
local rawSlots = {}

local function gearLine(slot, key)
  local link = GetItemLink(BAG_WORN, slot)
  if link == "" then return nil end
  local _, setName = GetItemLinkSetInfo(link)
  local traitType = GetItemLinkTraitType(link)
  local trait = ""
  if traitType ~= ITEM_TRAIT_TYPE_NONE then trait = GetString("SI_ITEMTRAITTYPE", traitType) end
  local weaponType = GetItemLinkWeaponType(link)
  local kind = JEWELRY[key] and "jewelry" or (key:sub(1, 1) == "b" and weaponType ~= WEAPONTYPE_SHIELD) and "weapon" or "armor"
  local enchantId = GetItemLinkFinalEnchantId(link)
  local category = enchantId > 0 and GetEnchantSearchCategoryType(enchantId) or 0
  rawSlots[#rawSlots + 1] = string.format("glyph %s: type %d", key, category)
  return table.concat({
    "G", key, clean(setName), clean(trait), GLYPH_CODE[kind][category] or "", tostring(GetItemLinkDisplayQuality(link)),
    tostring(GetItemLinkArmorType(link)), tostring(weaponType),
  }, "_")
end

-- Scribed skills: the bar gets "$<n>" and an S_ line lists grimoire + its 3 active scripts.
local scribed, scribedIdx = {}, {}
local function scribeRef(crafted)
  if not crafted or crafted == 0 then return nil end
  if scribedIdx[crafted] == nil then
    if #scribed >= 3 then return nil end
    local parts = { clean(GetCraftedAbilityDisplayName(crafted)) }
    local ids = { GetCraftedAbilityActiveScriptIds(crafted) }
    for i = 1, 3 do
      local id = ids[i]
      parts[#parts + 1] = (id and id > 0) and clean(GetCraftedAbilityScriptDisplayName(id)) or ""
    end
    scribed[#scribed + 1] = table.concat(parts, ".")
    scribedIdx[crafted] = #scribed - 1
  end
  return "$" .. scribedIdx[crafted]
end

-- A scribed skill on the bar is its own action type: the "bound id" is then the crafted ability id,
-- not an ability id (GetAbilityName returns nothing for it).
local function slotValue(slot, hotbar)
  local id = GetSlotBoundId(slot, hotbar)
  if id <= 0 then return "" end
  local slotType = GetSlotType(slot, hotbar)
  local name = clean(GetAbilityName(id))
  rawSlots[#rawSlots + 1] = string.format("hotbar %d slot %d: type %d id %d name '%s'", hotbar, slot, slotType, id, name)
  local crafted
  if slotType == ACTION_TYPE_CRAFTED_ABILITY then
    crafted = id
  else
    crafted = GetAbilityCraftedAbilityId(id)
  end
  return scribeRef(crafted) or name
end

local function barLine(bar, hotbar)
  local f = { "B", tostring(bar) }
  for slot = 3, 8 do -- 3..7 skills, 8 ultimate
    f[#f + 1] = slotValue(slot, hotbar)
  end
  return table.concat(f, "_")
end

-- Purchased passive abilities of the character, by the game's ability id (the same in every language) and by
-- cleaned lowercase name, which only serves the few passives that have no id in Passives.lua (werewolf).
local function ownedAbilities()
  local owned = {}
  for st = 1, GetNumSkillTypes() do
    for sl = 1, GetNumSkillLines(st) do
      for ab = 1, GetNumSkillAbilities(st, sl) do
        local name, _, _, passive, _, purchased = GetSkillAbilityInfo(st, sl, ab)
        if passive and purchased then
          owned[GetSkillAbilityId(st, sl, ab, false)] = true
          owned[clean(name):lower()] = true
        end
      end
    end
  end
  return owned
end

KEBP.OwnedAbilities = ownedAbilities

-- Bitmask over KEBP.PASSIVE_IDS (Passives.lua, same order as passiveOrder() on the site).
local function passiveMask(owned)
  local ids, names, hex = KEBP.PASSIVE_IDS, KEBP.PASSIVES, {}
  for n = 1, #ids, 4 do
    local v = 0
    for b = 0, 3 do
      local i = n + b
      v = v * 2 + ((ids[i] and (owned[ids[i]] or owned[names[i]])) and 1 or 0)
    end
    hex[#hex + 1] = string.format("%x", v)
  end
  return #ids .. "_" .. table.concat(hex)
end

-- Class masteries (U51) are purchased abilities too.
local function masteryLine(owned)
  local found = {}
  for i, name in ipairs(KEBP.MASTERIES) do
    if owned[KEBP.MASTERY_IDS[i]] then found[#found + 1] = name end
  end
  return "Q_" .. table.concat(found, ".")
end

-- A long buff (>= 15 min total or >= 10 min left) is a food or drink candidate.
function KEBP.IsFoodBuff(started, ending)
  return ending > 0 and ((ending - started) >= 900 or ending - GetFrameTimeSeconds() >= 600)
end

-- Mundus: the game tells us the buff indices (GetUnitActiveMundusStoneBuffIndices). Other long buffs
-- are food/drink candidates.
local function buffLines()
  local isMundus = {}
  local i1, i2 = GetUnitActiveMundusStoneBuffIndices("player")
  if i1 then isMundus[i1] = true end
  if i2 then isMundus[i2] = true end
  local mundus, foods, foodIds = nil, {}, {}
  for i = 1, GetNumBuffs("player") do
    local name, started, ending, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
    local c = clean(name)
    local remaining = ending - GetFrameTimeSeconds()
    rawSlots[#rawSlots + 1] = string.format("buff %d: '%s' started %.0f ending %.0f remaining %.0f", i, c, started, ending, remaining)
    if isMundus[i] then
      mundus = mundus or c
    elseif #foods < 4 and KEBP.IsFoodBuff(started, ending) then
      foods[#foods + 1] = c
      foodIds[#foodIds + 1] = abilityId
    end
  end
  -- Food buffs go out by name and by ability id: the name of a buff differs from its item and from language to language.
  return "M_" .. (mundus or ""), "F_" .. table.concat(foods, ".") .. "_" .. table.concat(foodIds, ".")
end

-- Slotted champion stars (the site finds the tree from the star name).
local function championLine()
  local names = {}
  for slot = 1, 12 do
    local id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION)
    if id > 0 then names[#names + 1] = clean(GetChampionSkillName(id)) end
  end
  return "K_" .. table.concat(names, ".")
end

-- The character's class skill lines (U51 subclasses). The game lists every class line (all classes,
-- "Vengeance-" variants, "Class-Mastery"), so only lines with at least one purchased ability count.
local function classLinesLine()
  local names = {}
  for sl = 1, GetNumSkillLines(SKILL_TYPE_CLASS) do
    local name = clean(GetSkillLineInfo(SKILL_TYPE_CLASS, sl))
    local purchased = 0
    for ab = 1, GetNumSkillAbilities(SKILL_TYPE_CLASS, sl) do
      local _, _, _, _, _, isPurchased = GetSkillAbilityInfo(SKILL_TYPE_CLASS, sl, ab)
      if isPurchased then purchased = purchased + 1 end
    end
    rawSlots[#rawSlots + 1] = string.format("class skill line %d: %s (purchased %d)", sl, name, purchased)
    if purchased > 0 and not name:find("^Vengeance") and not name:find("^Class%-Mastery") then
      names[#names + 1] = name
    end
  end
  return "L_" .. table.concat(names, ".")
end

-- The slotted poisons, front bar first.
local function poisonLine()
  local names = {}
  for _, slot in ipairs({ EQUIP_SLOT_POISON, EQUIP_SLOT_BACKUP_POISON }) do
    local link = GetItemLink(BAG_WORN, slot)
    if link ~= "" then names[#names + 1] = clean(GetItemLinkName(link)) end
  end
  if #names > 0 then return "X_" .. table.concat(names, "_") end
end

local function build()
  scribed, scribedIdx, rawSlots = {}, {}, {}
  local lines = { "KBE2" }
  lines[#lines + 1] = table.concat({ "C", clean(GetUnitClass("player")), clean(GetUnitRace("player")) }, "_")
  lines[#lines + 1] = classLinesLine()
  lines[#lines + 1] = table.concat({
    "T", tostring(GetAttributeSpentPoints(ATTRIBUTE_HEALTH)),
    tostring(GetAttributeSpentPoints(ATTRIBUTE_MAGICKA)), tostring(GetAttributeSpentPoints(ATTRIBUTE_STAMINA)),
  }, "_")
  local mundusLine, foodLine = buffLines()
  lines[#lines + 1] = mundusLine
  lines[#lines + 1] = foodLine
  lines[#lines + 1] = poisonLine() -- nothing when no poison is slotted
  lines[#lines + 1] = championLine()
  for _, e in ipairs(EQUIP) do
    local line = gearLine(e[1], e[2])
    rawSlots[#rawSlots + 1] = string.format("equip %s: slot %d %s", e[2], e[1], line and "worn" or "EMPTY")
    if line then lines[#lines + 1] = line end
  end
  lines[#lines + 1] = barLine(1, HOTBAR_CATEGORY_PRIMARY)
  lines[#lines + 1] = barLine(2, HOTBAR_CATEGORY_BACKUP)
  for _, entry in ipairs(scribed) do lines[#lines + 1] = "S_" .. entry end
  local owned = ownedAbilities()
  lines[#lines + 1] = masteryLine(owned)
  lines[#lines + 1] = "P_" .. passiveMask(owned)
  return table.concat(lines, "~")
end

-- SavedVariables are kept per server so NA, EU and PTS do not overwrite each other.
local function sv()
  local world = GetWorldName()
  KozyEsoBuildPort_SV[world] = KozyEsoBuildPort_SV[world] or {}
  return KozyEsoBuildPort_SV[world]
end

KEBP.SavedVars = sv

local function say(msg) d("|c8b5cf6Kozy|r Build Share & Export: " .. msg) end

-- Hidden command "/kbe decap": shows the payload in a window so it can be copied (Ctrl+A, Ctrl+C) and pasted
-- on the site's admin import page, which turns it into a build file. Not in the help text or the README on purpose.
local codeWindow
local function showCode(text)
  if not codeWindow then
    local wm = WINDOW_MANAGER
    local w = wm:CreateTopLevelWindow("KozyEsoBuildPortCode")
    w:SetDimensions(680, 320)
    w:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    w:SetMouseEnabled(true)
    w:SetMovable(true)
    w:SetClampedToScreen(true)
    w:SetHidden(true)
    wm:CreateControlFromVirtual("KozyEsoBuildPortCodeBg", w, "ZO_DefaultBackdrop"):SetAnchorFill()
    local title = wm:CreateControl("KozyEsoBuildPortCodeTitle", w, CT_LABEL)
    title:SetFont("ZoFontGameBold")
    title:SetText("Kozy Build Share & Export: select all (Ctrl+A) and copy (Ctrl+C)")
    title:SetAnchor(TOP, w, TOP, 0, 14)
    local boxBg = wm:CreateControlFromVirtual("KozyEsoBuildPortCodeBox", w, "ZO_EditBackdrop")
    boxBg:SetAnchor(TOPLEFT, w, TOPLEFT, 16, 46)
    boxBg:SetAnchor(BOTTOMRIGHT, w, BOTTOMRIGHT, -16, -56)
    local edit = wm:CreateControlFromVirtual("KozyEsoBuildPortCodeEdit", boxBg, "ZO_DefaultEditMultiLineForBackdrop")
    edit:SetAnchor(TOPLEFT, boxBg, TOPLEFT, 6, 4)
    edit:SetAnchor(BOTTOMRIGHT, boxBg, BOTTOMRIGHT, -6, -4)
    edit:SetMaxInputChars(60000)
    local close = wm:CreateControlFromVirtual("KozyEsoBuildPortCodeClose", w, "ZO_DefaultButton")
    close:SetAnchor(BOTTOM, w, BOTTOM, 0, -14)
    close:SetText("Close")
    close:SetHandler("OnClicked", function() w:SetHidden(true) end)
    codeWindow = { window = w, edit = edit }
  end
  codeWindow.edit:SetText(text)
  codeWindow.window:SetHidden(false)
  codeWindow.edit:TakeFocus()
  codeWindow.edit:SelectAll()
end

local function onCommand(arg)
  local payload = build()
  sv().last = payload -- fallback: copy it from the SavedVariables file
  -- Everything /kbe debug prints is also saved, so it can be read from the file after /reloadui.
  sv().debug = { version = VERSION, api = GetAPIVersion(), slots = rawSlots }
  if arg == "debug" then
    say("version " .. VERSION .. ", API " .. GetAPIVersion())
    say("payload length " .. #payload .. ", URL length " .. (#URL + #payload))
    for _, r in ipairs(rawSlots) do say(r) end
    for line in payload:gmatch("[^~]+") do say(line:sub(1, 160)) end
    return
  end
  if arg == "decap" then
    showCode(payload)
    say("code ready (" .. #payload .. " characters)")
    return
  end
  say("opening the Build Editor (" .. (#URL + #payload) .. " characters)")
  RequestOpenUnsafeURL(URL .. payload)
end

-- Key binding (Controls > Add-ons): Bindings.xml calls this global.
function KEBP.Export() onCommand("") end
KEBP.Say = say

-- Settings panel (LibAddonMenu-2.0 is a required dependency in the manifest).
local function registerSettings()
  local LAM = LibAddonMenu2
  local panelId = ADDON .. "Panel"
  LAM:RegisterAddonPanel(panelId, {
    type = "panel",
    name = "Kozy Build Share & Export",
    displayName = "|c8b5cf6Kozy|r Build Share & Export",
    author = "|c8b5cf6Kozy|r",
    version = VERSION,
  })
  LAM:RegisterOptionControls(panelId, {
    { type = "description", title = "Open your build online",
      text = "Type /kbe in the chat. To use a key instead: Esc > Settings > Controls > Add-Ons > Kozy Build Share & Export, then bind \"Open build in kozy-eso\". "
        .. "Your browser opens the kozy-eso.com Build Editor with your current gear, skills and passives." },
    { type = "button", name = "Export now", tooltip = "Same as /kbe", func = function() onCommand("") end, width = "half" },
    { type = "button", name = "Build card", tooltip = "Same as /kbc", func = function() KEBP.ToggleCard() end, width = "half" },
    { type = "description", text = "/kbc shows your whole build in one window, ready to screenshot. "
        .. "/kbs puts a link to it in the chat: whoever has the addon can click it and see your build." },
    { type = "description", text = "/kbe debug prints the raw data in the chat if something looks wrong." },
  })
end

local function onAddOnLoaded(_, name)
  if name ~= ADDON then return end
  EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
  KozyEsoBuildPort_SV = KozyEsoBuildPort_SV or {}
  SLASH_COMMANDS["/kbe"] = onCommand
  SLASH_COMMANDS["/kbc"] = function() KEBP.ToggleCard() end
  SLASH_COMMANDS["/kbs"] = function() KEBP.ShareCard() end
  KEBP.InitShare()
  KEBP.InitCard()
  ZO_CreateStringId("SI_BINDING_NAME_KOZY_ESO_BUILDPORT_EXPORT", "Open build in kozy-eso")
  ZO_CreateStringId("SI_BINDING_NAME_KOZY_ESO_BUILDPORT_CARD", "Show build card")
  registerSettings()
end
EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, onAddOnLoaded)
