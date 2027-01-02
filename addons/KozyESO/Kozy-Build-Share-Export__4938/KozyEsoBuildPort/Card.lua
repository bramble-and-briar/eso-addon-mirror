-- Build card: one window with the whole build, made to be screenshotted and shared (/kbc or a key).
-- The controls are created on first use. The window is filled from a data table: the player's own build
-- (collect) or one received through a chat link (Share.lua), so both look the same.
local KEBP = KozyEsoBuildPort

local WIDTH, HEIGHT = 1240, 776
local TEXT, MUTED, ACCENT, MONO, GOLD = "ede8ff", "9a94bd", "8b5cf6", "c4b5fd", "d4a44a"
local POISON = "4ade80"
local PANEL, TILE, LINE = "101018", "15131f", "2a2640"
local HEALTH, MAGICKA, STAMINA = "e8767a", "7ab0e0", "8fd083"

-- Same class and armor weight colours as kozy-eso.com.
local CLASS_HEX = { [1] = "e05c3a", [2] = "5b8fd6", [3] = "9b59b6", [4] = "5ebd6a", [5] = "7ecac0", [6] = "d4a44a", [117] = "3cb371" }
local WEIGHT = {
  [ARMORTYPE_HEAVY] = { "ef4444", "Heavy" },
  [ARMORTYPE_MEDIUM] = { "4ade80", "Medium" },
  [ARMORTYPE_LIGHT] = { "60a5fa", "Light" },
}

-- The round class emblems (character creation art): sharper than the small list icons.
local CLASS_EMBLEM = {}
for i = 1, GetNumClasses() do
  local classId, _, _, pressed = GetClassInfo(i)
  CLASS_EMBLEM[classId] = pressed
end

local GEAR_GROUPS = {
  { "ARMOR", {
    { EQUIP_SLOT_HEAD, "Head" }, { EQUIP_SLOT_SHOULDERS, "Shoulders" }, { EQUIP_SLOT_CHEST, "Chest" },
    { EQUIP_SLOT_HAND, "Hands" }, { EQUIP_SLOT_WAIST, "Waist" }, { EQUIP_SLOT_LEGS, "Legs" }, { EQUIP_SLOT_FEET, "Feet" },
  } },
  { "JEWELRY", { { EQUIP_SLOT_NECK, "Neck" }, { EQUIP_SLOT_RING1, "Ring 1" }, { EQUIP_SLOT_RING2, "Ring 2" } } },
  { "WEAPONS", {
    { EQUIP_SLOT_MAIN_HAND, "Front main", "front" }, { EQUIP_SLOT_OFF_HAND, "Front off", "front" },
    { EQUIP_SLOT_BACKUP_MAIN, "Back main", "back" }, { EQUIP_SLOT_BACKUP_OFF, "Back off", "back" },
  } },
}

local function rgb(hex, alpha)
  return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, alpha or 1
end

local function plain(s) return zo_strformat("<<1>>", s or "") end

local window, ui
local parent -- what new controls go into: the window, or the card's body under the header
local viewing = false -- true while the card shows someone else's build
local shown -- the data on the card
local stored -- the saved build on the card, nil when it shows the live character or someone else
local count = 0

-- Several glyphs are all titled "multi-effect"; the game's number for the kind of glyph says which one it is.
-- 31 and 32 add weapon and spell damage (jewelry), 36 and 37 are the prismatic ones (armor, jewelry).
local MULTI = { [31] = "damage", [32] = "damage", [36] = "prismatic", [37] = "prismatic" }
local MULTI_NAME = {
  en = { damage = "Damage", prismatic = "Prismatic" },
  fr = { damage = "Dégâts", prismatic = "Prismatique" },
}

-- The glyph's name without the word "enchantment": English puts it after ("Weapon Damage Enchantment"),
-- French before ("Enchantement de ...").
local function enchantName(header, link)
  local name, french = plain(header):gsub("^Enchantement%s+", "")
  if french == 0 then
    name = name:gsub("%s*Enchantment$", "")
  else
    name = name:gsub("\226\128\153", "'"):gsub("^de l'", ""):gsub("^de la ", ""):gsub("^des ", ""):gsub("^de ", ""):gsub("^d'", "")
  end
  if name:lower():find("^multi%-eff") then
    local kind = MULTI[GetEnchantSearchCategoryType(GetItemLinkFinalEnchantId(link))]
    if kind then return MULTI_NAME[french == 0 and "en" or "fr"][kind] end
  end
  return (name:gsub("^%l", string.upper))
end

local function place(c, x, y)
  c:ClearAnchors()
  c:SetAnchor(TOPLEFT, window, TOPLEFT, x, y)
end

local function create(kind, x, y, w, h, level)
  count = count + 1
  local c = WINDOW_MANAGER:CreateControl("KozyEsoBuildPortCard" .. count, parent or window, kind)
  c:SetAnchor(TOPLEFT, window, TOPLEFT, x, y)
  c:SetDimensions(w, h)
  c:SetDrawTier(DT_HIGH) -- same tier as the window, so that the window does not take the hovers
  c:SetDrawLevel(level)
  return c
end

-- Hover: filling the card sets control.tip (or nil), and the game's own tooltips show it.
local function hideTips()
  ClearTooltip(AbilityTooltip)
  ClearTooltip(ItemTooltip)
  ClearTooltip(InformationTooltip)
end

local function hoverable(c)
  c:SetMouseEnabled(true)
  c:SetHandler("OnMouseEnter", function(self) if self.tip then self.tip(self) end end)
  c:SetHandler("OnMouseExit", hideTips)
  return c
end

-- The tooltip opens toward the middle of the card, so it stays on screen.
local function open(tooltip, owner)
  if owner:GetCenter() < window:GetCenter() then
    InitializeTooltip(tooltip, owner, LEFT, 8, 0, RIGHT)
  else
    InitializeTooltip(tooltip, owner, RIGHT, -8, 0, LEFT)
  end
end

local function tipText(text)
  return function(owner) open(InformationTooltip, owner); SetTooltipText(InformationTooltip, text) end
end

local function tipLink(link)
  return function(owner) open(ItemTooltip, owner); ItemTooltip:SetLink(link) end
end

local function tipAbility(id)
  return function(owner) open(AbilityTooltip, owner); AbilityTooltip:SetAbilityId(id) end
end

local function tipCrafted(id, scripts)
  return function(owner)
    open(AbilityTooltip, owner)
    AbilityTooltip:SetCraftedAbility(id, scripts[1] or 0, scripts[2] or 0, scripts[3] or 0, 0)
  end
end

-- Name, grimoire icon and skill icon of a scribed skill with these scripts, which may not be the ones the viewer uses.
local function craftedLook(id, scripts)
  SetCraftedAbilityScriptSelectionOverride(id, scripts[1] or 0, scripts[2] or 0, scripts[3] or 0)
  local name, book = plain(GetCraftedAbilityDisplayName(id)), GetCraftedAbilityIcon(id)
  local art = GetAbilityIcon(GetCraftedAbilityRepresentativeAbilityId(id))
  ResetCraftedAbilityScriptSelectionOverride()
  return name, book, art
end

-- The scribed ability in a slot, or nil.
local function craftedIn(slot, hotbar)
  local id = GetSlotBoundId(slot, hotbar)
  if id <= 0 then return nil end
  local crafted = GetSlotType(slot, hotbar) == ACTION_TYPE_CRAFTED_ABILITY and id or GetAbilityCraftedAbilityId(id)
  return crafted and crafted > 0 and crafted or nil
end

-- A texture control without a file draws a flat colour.
local function rect(x, y, w, h, color, level)
  local c = create(CT_TEXTURE, x, y, w, h, level or 1)
  c:SetColor(rgb(color))
  return c
end

local function image(x, y, w, h) return create(CT_TEXTURE, x, y, w, h, 4) end

local function label(x, y, w, h, size, color, font, align)
  local c = create(CT_LABEL, x, y, w, h, 5)
  c:SetFont(string.format("$(%s)|%d|soft-shadow-thin", font or "MEDIUM_FONT", size))
  c:SetColor(rgb(color or TEXT))
  c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
  if align then c:SetHorizontalAlignment(align) end
  return c
end

local function panel(x, y, w, h, title, edge)
  rect(x, y, w, h, PANEL)
  rect(x, y, w, 2, edge or ACCENT, 2)
  if title then label(x + 10, y + 6, w - 20, 18, 13, MONO, "BOLD_FONT"):SetText(title) end
end

-- An icon with a coloured frame: frame, dark inside, picture.
local function icon(x, y, size)
  local i = {
    frame = rect(x, y, size, size, LINE, 2),
    inside = rect(x + 2, y + 2, size - 4, size - 4, TILE, 3),
    picture = image(x + 2, y + 2, size - 4, size - 4),
  }
  return i
end

local function setIcon(i, path, frame, alpha)
  i.frame:SetColor(rgb(frame or LINE, alpha))
  local shown = path ~= nil and path ~= ""
  i.picture:SetHidden(not shown)
  if shown then i.picture:SetTexture(path) end
  i.picture:SetAlpha(alpha or 1)
end

local function tile(x, y, w, h, name)
  local box = hoverable(rect(x, y, w, h, TILE, 2))
  label(x, y + 4, w, 16, 12, MUTED, "MEDIUM_FONT", TEXT_ALIGN_CENTER):SetText(name)
  local value = label(x, y + 22, w, 26, 20, TEXT, "BOLD_FONT", TEXT_ALIGN_CENTER)
  value.box = box
  return value
end

local function resource(x, y, name, color)
  rect(x, y, 122, 74, TILE, 2)
  rect(x, y, 122, 3, color, 3)
  local title = label(x, y + 7, 122, 16, 12, MUTED, "MEDIUM_FONT", TEXT_ALIGN_CENTER)
  return {
    title = title, name = name,
    max = label(x, y + 24, 122, 30, 26, color, "BOLD_FONT", TEXT_ALIGN_CENTER),
    recovery = label(x, y + 54, 122, 16, 12, MUTED, "MEDIUM_FONT", TEXT_ALIGN_CENTER),
  }
end

local function dismiss() SCENE_MANAGER:HideTopLevel(window) end

-- Saved builds are the card's own data, kept per server and shared by all characters.
local function savedBuilds()
  local saved = KEBP.SavedVars()
  saved.builds = saved.builds or {}
  return saved.builds
end

local function titleText()
  local typed = ui.name:GetText()
  if typed == "" or typed == (shown.character or "") then return nil end
  return typed
end

-- Where this character already has a build of that name.
local function savedAt(name)
  for i, build in ipairs(savedBuilds()) do
    if build.character == shown.character and build.build == name then return i end
  end
end

-- The button says what a click does: a second build under the same name takes the first one's place.
local function refreshSave() ui.save:SetText(savedAt(titleText()) and "REPLACE" or "SAVE") end

-- ponytail: a fixed list without scrolling; add a scroll list if players ask for more.
local MAX_SAVED = 20

local function saveShown()
  local builds, copy = savedBuilds(), ZO_DeepTableCopy(shown)
  copy.build = titleText()
  local at = savedAt(copy.build)
  if not at and #builds >= MAX_SAVED then
    KEBP.Say(MAX_SAVED .. " builds are saved already: delete one in My builds first.")
    return
  end
  if at then table.remove(builds, at) end
  table.insert(builds, 1, copy)
  ui.save:SetText("SAVED")
end

-- A header button. One that makes the game open something calls dismiss() first, so that it is not under the card.
local function headerButton(x, y, w, text, action)
  local back = rect(x, y, w, 22, ACCENT, 3)
  back:SetMouseEnabled(true)
  back:SetHandler("OnMouseEnter", function(self) self:SetColor(rgb(GOLD)) end)
  back:SetHandler("OnMouseExit", function(self) self:SetColor(rgb(ACCENT)) end)
  back:SetHandler("OnMouseUp", function(_, button, inside)
    if button == MOUSE_BUTTON_INDEX_LEFT and inside then action() end
  end)
  local caption = label(x, y + 3, w, 18, 12, "ffffff", "BOLD_FONT", TEXT_ALIGN_CENTER)
  caption:SetText(text)
  return back, caption
end

-- The chosen size, never larger than the screen. step: -1 or 1 from the buttons, nil to apply the saved one.
local function rescale(step)
  local saved = KEBP.SavedVars()
  local screenW, screenH = GuiRoot:GetDimensions()
  local fit = math.min((screenW - 20) / WIDTH, (screenH - 20) / HEIGHT)
  local scale = math.min(saved.cardScale or 1, fit)
  if step then
    -- Counted from what is on screen, so that every click shows.
    saved.cardScale = math.max(0.5, math.min(1.5, (math.floor(scale * 10 + 0.5) + step) / 10))
    scale = math.min(saved.cardScale, fit)
  end
  window:SetScale(scale)
  ui.size:SetText(math.floor(scale * 100 + 0.5) .. "%")
end

local function sizeButton(x, text, step, tip)
  local button = hoverable(label(x, 4, 22, 20, 18, MUTED, "BOLD_FONT", TEXT_ALIGN_CENTER))
  button:SetText(text)
  button.tip = tipText(tip)
  button:SetHandler("OnMouseUp", function(_, mouse, inside)
    if mouse == MOUSE_BUTTON_INDEX_LEFT and inside then rescale(step) end
  end)
end

-- The three class skill lines in use, stacked: class icon, class name, skill line name.
local function buildSubclass(x)
  ui.lines = {}
  for i = 1, 3 do
    local y = 8 + (i - 1) * 40
    ui.lines[i] = {
      icon = image(x - 2, y, 38, 38),
      class = label(x + 42, y, 200, 16, 13, MUTED),
      name = label(x + 42, y + 15, 220, 22, 17, TEXT, "BOLD_FONT"),
    }
  end
end

local function buildHeader()
  ui.headerTint = rect(0, 0, WIDTH, 132, PANEL, 1)
  ui.headerLine = rect(0, 130, WIDTH, 2, GOLD, 2)
  ui.classIcon = image(10, 26, 80, 80)

  local edit = WINDOW_MANAGER:CreateControlFromVirtual("KozyEsoBuildPortCardName", window, "ZO_DefaultEditForBackdrop")
  edit:ClearAnchors()
  edit:SetAnchor(TOPLEFT, window, TOPLEFT, 100, 22)
  edit:SetDimensions(580, 52)
  edit:SetDrawTier(DT_HIGH)
  edit:SetDrawLevel(5)
  edit:SetFont("$(ANTIQUE_FONT)|40|soft-shadow-thick")
  edit:SetMaxInputChars(40)
  edit:SetHandler("OnFocusGained", function(self) self:SelectAll() end)
  edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
  edit:SetHandler("OnTextChanged", function()
    if viewing or not shown then return end
    if stored then
      stored.build = titleText() -- a saved build is renamed where it is kept
      return
    end
    local saved = KEBP.SavedVars()
    saved.cardName = saved.cardName or {}
    saved.cardName[GetCurrentCharacterId()] = titleText()
    refreshSave()
  end)
  ui.name = edit

  ui.who = label(102, 78, 596, 22, 17, TEXT)
  ui.mundus = hoverable(label(102, 101, 400, 22, 17, TEXT)) -- as wide as its text, set when filled
  local site = label(WIDTH - 310, 54, 200, 24, 19, MONO, "BOLD_FONT", TEXT_ALIGN_RIGHT)
  site:SetText("kozy-eso.com")
  site:SetMouseEnabled(true)
  site:SetHandler("OnMouseEnter", function(self) self:SetColor(rgb(GOLD)) end)
  site:SetHandler("OnMouseExit", function(self) self:SetColor(rgb(MONO)) end)
  site:SetHandler("OnMouseUp", function(_, button, inside)
    if button == MOUSE_BUTTON_INDEX_LEFT and inside then
      SCENE_MANAGER:HideTopLevel(window) -- so that the game's confirmation does not open under the card
      RequestOpenUnsafeURL("https://kozy-eso.com")
    end
  end)
  image(WIDTH - 98, 34, 64, 64):SetTexture("KozyEsoBuildPort/logo.dds")

  -- Same as /kbe and /kbs. The export reads the live character, so ShowCard hides it on any other card.
  local editor, editorText = headerButton(WIDTH - 270, 80, 160, "OPEN IN BUILD EDITOR", function()
    dismiss()
    KEBP.Export()
  end)
  local share, shareText = headerButton(WIDTH - 270, 106, 160, "SHARE IN THE CHAT", function()
    local saved = stored and ZO_DeepTableCopy(stored) -- sharing rewrites what it is given
    dismiss()
    KEBP.ShareCard(saved)
    StartChatInput() -- no text: opens the input and keeps the link that is now in it
  end)
  local save, saveText = headerButton(WIDTH - 270, 28, 78, "SAVE", saveShown)
  headerButton(WIDTH - 188, 28, 78, "MY BUILDS", function() KEBP.ShowLibrary(not ui.library.open) end)
  ui.save = saveText
  ui.live = { editor, editorText, save, saveText } -- the live character only
  ui.mine = { share, shareText } -- not on someone else's card

  local close = label(WIDTH - 22, 4, 18, 20, 16, MUTED, "BOLD_FONT", TEXT_ALIGN_CENTER)
  close:SetText("X")
  close:SetMouseEnabled(true)
  close:SetHandler("OnMouseUp", function(_, _, inside) if inside then dismiss() end end)

  sizeButton(WIDTH - 124, "-", -1, "Smaller window")
  ui.size = label(WIDTH - 100, 6, 44, 18, 13, MUTED, "MEDIUM_FONT", TEXT_ALIGN_CENTER)
  sizeButton(WIDTH - 54, "+", 1, "Bigger window")
end

local function buildSets()
  rect(0, 132, WIDTH, 40, PANEL, 1)
  ui.sets = {}
  for i = 1, 8 do
    local chip = { back = hoverable(rect(0, 139, 10, 26, TILE, 2)), badge = rect(0, 141, 24, 22, GOLD, 3) }
    chip.count = label(0, 142, 24, 20, 15, "14100a", "BOLD_FONT", TEXT_ALIGN_CENTER)
    chip.count:SetFont("$(BOLD_FONT)|15")
    chip.name = label(0, 142, 260, 20, 15, TEXT)
    ui.sets[i] = chip
  end
end

local function buildGear(x, y)
  panel(x, y, 540, 586, "GEAR")
  ui.legend = {}
  for i = 1, 4 do
    local lx = x + 170 + (i - 1) * 92
    ui.legend[i] = { dot = rect(lx, y + 12, 8, 8, ACCENT, 3), text = label(lx + 13, y + 7, 76, 18, 13, TEXT) }
  end
  ui.gear = {}
  local ry = y + 28
  for _, group in ipairs(GEAR_GROUPS) do
    label(x + 10, ry + 1, 200, 16, 11, "6f698f", "BOLD_FONT"):SetText(group[1])
    ry = ry + 18
    for _, slot in ipairs(group[2]) do
      local row = hoverable(rect(x + 10, ry, 520, 30, "141220", 2))
      ui.gear[#ui.gear + 1] = {
        hit = row, slot = slot[1], bar = slot[3],
        tint = rect(x + 10, ry, 240, 30, ACCENT, 3),
        edge = rect(x + 10, ry, 3, 30, ACCENT, 4),
        name = label(x + 20, ry + 6, 88, 20, 14, TEXT),
        icon = icon(x + 112, ry + 1, 28),
        set = label(x + 148, ry + 5, 196, 20, 15, TEXT),
        detail = label(x + 348, ry + 6, 176, 20, 13, MUTED, "MEDIUM_FONT", TEXT_ALIGN_RIGHT),
      }
      ui.gear[#ui.gear].name:SetText(slot[2])
      ry = ry + 32
    end
  end
end

local function buildMiddle(x, y)
  panel(x, y, 400, 400, "BARS")
  ui.bars = {}
  local hotbars = { { HOTBAR_CATEGORY_PRIMARY, "FRONT BAR", 0 }, { HOTBAR_CATEGORY_BACKUP, "BACK BAR", 80 } }
  for b, info in ipairs(hotbars) do
    local top = y + 28 + info[3]
    local bar = { hotbar = info[1], name = info[2], label = label(x + 10, top, 150, 16, 12, MUTED, "BOLD_FONT"), slots = {} }
    for i = 1, 5 do bar.slots[i] = icon(x + 10 + (i - 1) * 53, top + 23, 48) end
    bar.slots[6] = icon(x + 10 + 5 * 53 + 12, top + 17, 60)
    -- Only when a poison is slotted: a thick green frame right of the ultimate, and its name above the bar.
    bar.poisonFrame = rect(x + 350, top + 23, 48, 48, POISON, 1)
    bar.poison = icon(x + 352, top + 25, 44)
    bar.poisonName = label(x + 162, top - 2, 234, 18, 14, POISON, "BOLD_FONT", TEXT_ALIGN_RIGHT)
    for _, slotIcon in ipairs(bar.slots) do hoverable(slotIcon.frame) end
    hoverable(bar.poison.frame)
    ui.bars[b] = bar
  end
  ui.statsTitle = label(x + 10, y + 190, 380, 18, 13, MONO, "BOLD_FONT")
  ui.health = resource(x + 10, y + 210, "Health", HEALTH)
  ui.magicka = resource(x + 139, y + 210, "Magicka", MAGICKA)
  ui.stamina = resource(x + 268, y + 210, "Stamina", STAMINA)
  ui.damage = tile(x + 10, y + 290, 122, 50, "Damage")
  ui.crit = tile(x + 139, y + 290, 122, 50, "Crit / Crit dmg")
  ui.crit:SetFont("$(BOLD_FONT)|18|soft-shadow-thin") -- two numbers in one tile
  ui.penetration = tile(x + 268, y + 290, 122, 50, "Penetration")
  ui.spellResist = tile(x + 10, y + 344, 187, 50, "Spell resistance")
  ui.physicalResist = tile(x + 203, y + 344, 187, 50, "Physical resistance")

  local py = y + 404
  panel(x, py, 400, 182, "POTION AND FOOD")
  -- Potion and food share one row, so the potion's effects get the whole width (long in French).
  ui.potionIcon = icon(x + 10, py + 28, 36)
  ui.potionName = label(x + 52, py + 28, 148, 38, 14, TEXT, "BOLD_FONT")
  ui.foodIcon = icon(x + 208, py + 28, 36)
  ui.foodName = label(x + 250, py + 28, 140, 38, 14, TEXT)
  ui.potionEffects = label(x + 10, py + 70, 380, 110, 12, MUTED)
  for _, c in ipairs({ ui.potionIcon.frame, ui.potionName, ui.foodIcon.frame, ui.foodName }) do hoverable(c) end
end

local function buildRight(x, y)
  panel(x, y, 260, 190, "CHAMPION POINTS")
  ui.stars = {}
  for i = 1, 8 do
    local sy = y + 30 + (i - 1) * 19 + (i > 4 and 4 or 0)
    local color = i > 4 and "ef4444" or "60a5fa"
    rect(x + 12, sy + 6, 6, 6, color, 3)
    ui.stars[i] = hoverable(label(x + 26, sy, 224, 18, 14, TEXT))
  end
  panel(x, y + 198, 260, 70, "MASTERIES")
  ui.masteries = {}
  for i = 1, 3 do ui.masteries[i] = hoverable(label(x + 10, y + 224 + (i - 1) * 15, 240, 16, 13, TEXT)) end

  local top = y + 276
  panel(x, top, 260, 310, "SCRIBING")
  ui.scribed = {}
  for i = 1, 3 do
    local sy = top + 30 + (i - 1) * 84
    ui.scribed[i] = {
      icon = icon(x + 10, sy, 38),
      name = label(x + 56, sy, 196, 20, 14, TEXT, "BOLD_FONT"),
      scripts = label(x + 56, sy + 20, 196, 58, 12, MUTED),
    }
    hoverable(ui.scribed[i].icon.frame)
    hoverable(ui.scribed[i].name)
  end
end

local function fillLibrary()
  local builds = savedBuilds()
  ui.library.count:SetText(#builds == 0 and "No saved build yet. Open your card and press SAVE."
    or #builds .. " / " .. MAX_SAVED)
  for i, row in ipairs(ui.library.rows) do
    local build = builds[i]
    row.armed = false
    for _, c in ipairs(row.controls) do c:SetHidden(not build) end
    if build then
      row.emblem:SetTexture(CLASS_EMBLEM[build.classId] or "")
      row.name:SetText(build.build or build.character)
      row.info:SetText(build.character .. "  ·  " .. plain(GetRaceName(build.gender, build.raceId)) .. " "
        .. plain(GetClassName(build.gender, build.classId)) .. "  ·  CP " .. build.cp)
      row.remove:SetText("X")
    end
  end
end

-- The list of saved builds takes the place of the card under its header. The card's body is hidden: the game
-- draws all text above all textures, so a panel laid over it would let its text show through.
function KEBP.ShowLibrary(wanted)
  ui.library.open = wanted
  hideTips()
  ui.body:SetHidden(wanted)
  for _, c in ipairs(ui.library.controls) do c:SetHidden(not wanted) end
  if wanted then fillLibrary() end
end

local function openSaved(i)
  local build = savedBuilds()[i]
  if build then KEBP.ShowCard(build, false, true) end
end

-- Two clicks: the first one asks.
local function removeSaved(i, row)
  if not row.armed then
    row.armed = true
    row.remove:SetText("DELETE?")
    return
  end
  local removed = table.remove(savedBuilds(), i)
  if removed == stored then stored = nil end
  if not stored and not viewing then refreshSave() end
  fillLibrary()
end

local function buildLibrary()
  local library = { controls = {}, rows = {}, open = false }
  local function keep(c)
    library.controls[#library.controls + 1] = c
    return c
  end
  keep(label(20, 144, 300, 24, 18, MONO, "BOLD_FONT")):SetText("MY BUILDS")
  library.count = keep(label(320, 147, 900, 20, 14, MUTED, "MEDIUM_FONT", TEXT_ALIGN_RIGHT))

  for i = 1, MAX_SAVED do
    local half = MAX_SAVED / 2
    local x, y = i > half and 625 or 20, 178 + ((i - 1) % half) * 58
    local row = { controls = {} }
    local function part(c)
      row.controls[#row.controls + 1] = keep(c)
      return c
    end
    local back = part(rect(x, y, 595, 52, TILE))
    back:SetMouseEnabled(true)
    back:SetHandler("OnMouseEnter", function(self) self:SetColor(rgb(LINE)) end)
    back:SetHandler("OnMouseExit", function(self) self:SetColor(rgb(TILE)) end)
    back:SetHandler("OnMouseUp", function(_, button, inside)
      if button == MOUSE_BUTTON_INDEX_LEFT and inside then openSaved(i) end
    end)
    row.emblem = part(image(x + 6, y + 6, 40, 40))
    row.name = part(label(x + 54, y + 5, 440, 22, 17, TEXT, "BOLD_FONT"))
    row.info = part(label(x + 54, y + 28, 440, 18, 13, MUTED))
    row.remove = part(label(x + 505, y + 16, 80, 20, 13, MUTED, "BOLD_FONT", TEXT_ALIGN_CENTER))
    row.remove:SetMouseEnabled(true)
    row.remove:SetHandler("OnMouseUp", function(_, button, inside)
      if button == MOUSE_BUTTON_INDEX_LEFT and inside then removeSaved(i, row) end
    end)
    library.rows[i] = row
  end
  ui.library = library
end

local function buildWindow()
  window = WINDOW_MANAGER:CreateTopLevelWindow("KozyEsoBuildPortCardWindow")
  window:SetDimensions(WIDTH, HEIGHT)
  window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
  window:SetMouseEnabled(true)
  window:SetMovable(true)
  window:SetClampedToScreen(true)
  window:SetDrawTier(DT_HIGH)
  window:SetHidden(true)
  window:SetHandler("OnHide", hideTips)

  ui = {}
  rect(0, 0, WIDTH, HEIGHT, "09090f", 0)
  buildHeader()
  buildSubclass(704)
  ui.body = WINDOW_MANAGER:CreateControl("KozyEsoBuildPortCardBody", window, CT_CONTROL)
  ui.body:SetAnchorFill(window)
  parent = ui.body
  buildSets()
  buildGear(12, 180)
  buildMiddle(560, 180)
  buildRight(968, 180)
  parent = nil
  buildLibrary()
  SCENE_MANAGER:RegisterTopLevel(window, false)
end

local function playerStat(s) return GetPlayerStat(s, STAT_BONUS_OPTION_APPLY_BONUS) end

local function critTenths(s) return math.floor(GetCriticalStrikeChance(playerStat(s)) * 10 + 0.5) end

-- The game gives the bonus only; 50 is the critical damage every character starts with.
local function critDamage()
  local _, _, bonus = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE)
  return math.floor(50 + bonus + 0.5)
end

-- Everything the card shows, read from the player. Share.lua sends this same table.
local function collect()
  local saved = KEBP.SavedVars().cardName
  local data = {
    character = plain(GetUnitName("player")),
    account = GetDisplayName(),
    build = saved and saved[GetCurrentCharacterId()],
    classId = GetUnitClassId("player"),
    raceId = GetUnitRaceId("player"),
    gender = GetUnitGender("player"),
    cp = GetUnitChampionPoints("player"),
    rank = GetUnitAvARank("player"),
    mundus = 0, food = 0, potion = "",
    poisons = { GetItemLink(BAG_WORN, EQUIP_SLOT_POISON), GetItemLink(BAG_WORN, EQUIP_SLOT_BACKUP_POISON) },
    back = GetActiveWeaponPairInfo() == ACTIVE_WEAPON_PAIR_BACKUP,
    gear = {}, bars = {}, stars = {}, masteries = {}, lines = {},
    attributes = { GetAttributeSpentPoints(ATTRIBUTE_HEALTH), GetAttributeSpentPoints(ATTRIBUTE_MAGICKA),
      GetAttributeSpentPoints(ATTRIBUTE_STAMINA) },
  }

  -- Own class or not (subclassing): the game says which class skill lines are active.
  for i = 1, GetNumSkillLines(SKILL_TYPE_CLASS) do
    local _, _, active, _, _, _, mastery = GetSkillLineDynamicInfo(SKILL_TYPE_CLASS, i)
    if active and not mastery and GetSkillLineClassId(SKILL_TYPE_CLASS, i) > 0 and #data.lines < 3 then
      data.lines[#data.lines + 1] = GetSkillLineId(SKILL_TYPE_CLASS, i)
    end
  end

  for _, group in ipairs(GEAR_GROUPS) do
    for _, slot in ipairs(group[2]) do data.gear[#data.gear + 1] = GetItemLink(BAG_WORN, slot[1]) end
  end

  for b, hotbar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
    data.bars[b] = {}
    for i = 1, 6 do
      local slot = i + 2 -- 3..7 skills, 8 ultimate
      local id, crafted = GetSlotBoundId(slot, hotbar), craftedIn(slot, hotbar)
      local entry = { id = 0 }
      if crafted then
        entry = { crafted = crafted, scripts = { GetCraftedAbilityActiveScriptIds(crafted) } }
      elseif id > 0 then
        entry = { id = id }
      end
      if id > 0 then entry.icon = GetSlotTexture(slot, hotbar) end
      data.bars[b][i] = entry
    end
  end

  data.stats = {
    playerStat(STAT_HEALTH_MAX), playerStat(STAT_HEALTH_REGEN_COMBAT),
    playerStat(STAT_MAGICKA_MAX), playerStat(STAT_MAGICKA_REGEN_COMBAT),
    playerStat(STAT_STAMINA_MAX), playerStat(STAT_STAMINA_REGEN_COMBAT),
    playerStat(STAT_POWER), playerStat(STAT_SPELL_POWER),
    critTenths(STAT_CRITICAL_STRIKE), critTenths(STAT_SPELL_CRITICAL),
    playerStat(STAT_PHYSICAL_PENETRATION), playerStat(STAT_SPELL_PENETRATION),
    playerStat(STAT_SPELL_RESIST), playerStat(STAT_PHYSICAL_RESIST),
    critDamage(),
  }

  local potion = GetSlotItemLink(GetCurrentQuickslot(), HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
  if potion ~= "" and GetItemLinkItemType(potion) == ITEMTYPE_POTION then data.potion = potion end

  local isMundus = {}
  local first, second = GetUnitActiveMundusStoneBuffIndices("player")
  if first then
    isMundus[first] = true
    data.mundus = select(11, GetUnitBuffInfo("player", first))
  end
  if second then isMundus[second] = true end
  for i = 1, GetNumBuffs("player") do
    local _, started, ending, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
    if not isMundus[i] and KEBP.IsFoodBuff(started, ending) then
      data.food = abilityId
      break
    end
  end

  local warfare, fitness = 0, 4
  for slot = 1, 12 do
    local id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION)
    if id > 0 then
      local kind = GetChampionDisciplineType(GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION))
      local star = { id = id, points = GetNumPointsSpentOnChampionSkill(id) }
      if kind == CHAMPION_DISCIPLINE_TYPE_COMBAT and warfare < 4 then
        warfare = warfare + 1
        data.stars[warfare] = star
      elseif kind == CHAMPION_DISCIPLINE_TYPE_CONDITIONING and fitness < 8 then
        fitness = fitness + 1
        data.stars[fitness] = star
      end
    end
  end

  local owned = KEBP.OwnedAbilities()
  for _, id in ipairs(KEBP.MASTERY_IDS) do
    if owned[id] and #data.masteries < 3 then data.masteries[#data.masteries + 1] = id end
  end
  return data
end

local function fillHeader(data)
  local hex = CLASS_HEX[data.classId] or ACCENT
  local r, g, b = rgb(hex)
  ui.headerTint:SetGradientColors(ORIENTATION_HORIZONTAL, r * 0.3, g * 0.3, b * 0.3, 1, 0.063, 0.063, 0.094, 1)
  ui.headerLine:SetColor(rgb(hex))
  ui.classIcon:SetTexture(CLASS_EMBLEM[data.classId] or "")

  ui.name:SetEditEnabled(not viewing)
  ui.name:SetText(data.build or data.character or "Shared build")

  local parts = {}
  if data.build and data.character then parts[#parts + 1] = data.character end
  if data.account then parts[#parts + 1] = "|c" .. MONO .. data.account .. "|r" end
  if stored then parts[#parts + 1] = "|c" .. GOLD .. "Saved build|r" end
  parts[#parts + 1] = plain(GetRaceName(data.gender, data.raceId)) .. " |c" .. hex .. plain(GetClassName(data.gender, data.classId)) .. "|r"
  parts[#parts + 1] = "CP " .. data.cp
  if data.rank > 0 then parts[#parts + 1] = plain(GetAvARankName(data.gender, data.rank)) end
  ui.who:SetText(table.concat(parts, "  ·  "))

  local mundus = data.mundus > 0 and plain(GetAbilityName(data.mundus))
  ui.mundus:SetWidth(400)
  ui.mundus:SetText(mundus and "|c" .. MUTED .. "Mundus:|r " .. mundus:gsub("^[^:]*:%s*", "") or "")
  ui.mundus:SetWidth(ui.mundus:GetTextWidth())
  ui.mundus.tip = mundus and tipText(mundus .. "\n\n" .. GetAbilityDescription(data.mundus)) or nil
end

local function fillSubclass(data)
  for i, row in ipairs(ui.lines) do
    local id = data.lines[i]
    local name = id and plain(GetSkillLineNameById(id)) or ""
    local class = ""
    if name ~= "" then
      local classId = GetSkillLineClassId(GetSkillLineIndicesFromSkillLineId(id))
      class = plain(GetClassName(data.gender, classId))
      row.icon:SetTexture(CLASS_EMBLEM[classId] or "")
    end
    row.icon:SetHidden(name == "")
    row.class:SetText(class)
    row.name:SetText(name)
  end
end

local function fillGear(data)
  local sets, order = {}, {}
  local weights, mythics = {}, 0
  for index, row in ipairs(ui.gear) do
    local link = data.gear[index] or ""
    local color, set, detail, path, quality = LINE, "", "", nil, nil
    local edge = MONO
    row.hit.tip = link ~= "" and tipLink(link) or nil
    if link ~= "" then
      quality = GetItemLinkDisplayQuality(link)
      local r, g, b = GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, quality)
      color = string.format("%02x%02x%02x", r * 255, g * 255, b * 255)
      path = GetItemLinkIcon(link)

      local hasSet, setName = GetItemLinkSetInfo(link, true)
      set = plain(hasSet and setName or GetItemLinkName(link))
      if hasSet then
        if not sets[set] then
          sets[set] = { name = set, link = link, body = 0, front = 0, back = 0 }
          order[#order + 1] = sets[set]
        end
        local side = row.bar or "body"
        sets[set][side] = sets[set][side] + (GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND and 2 or 1)
      end

      local parts = {}
      local trait = GetItemLinkTraitType(link)
      if trait ~= ITEM_TRAIT_TYPE_NONE then parts[#parts + 1] = GetString("SI_ITEMTRAITTYPE", trait) end
      local _, enchant = GetItemLinkEnchantInfo(link)
      if enchant and enchant ~= "" then
        -- A slotted poison takes the place of the weapon glyphs; a shield keeps its own.
        local poisoned = row.bar and data.poisons[row.bar == "front" and 1 or 2] ~= ""
          and GetItemLinkWeaponType(link) ~= WEAPONTYPE_SHIELD
        parts[#parts + 1] = poisoned and ("|c" .. POISON .. "Poison|r") or enchantName(enchant, link)
      end
      detail = table.concat(parts, " · ")

      local weight = not row.bar and WEIGHT[GetItemLinkArmorType(link)]
      if weight then
        edge = weight[1]
        weights[weight[2]] = (weights[weight[2]] or 0) + 1
      end
      if quality == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE then
        edge = GOLD
        mythics = mythics + 1
      end
    end

    local r, g, b = rgb(edge)
    row.tint:SetGradientColors(ORIENTATION_HORIZONTAL, r, g, b, edge == MONO and 0 or 0.2, r, g, b, 0)
    row.edge:SetColor(rgb(edge))
    row.name:SetColor(rgb(edge))
    row.set:SetColor(rgb(color == LINE and MUTED or color))
    row.set:SetText(link ~= "" and set or "-")
    row.detail:SetText(detail)
    setIcon(row.icon, path, color)
  end

  local legend = {
    { "ef4444", "Heavy", weights.Heavy }, { "4ade80", "Medium", weights.Medium },
    { "60a5fa", "Light", weights.Light }, { GOLD, "Mythic", mythics },
  }
  for i, entry in ipairs(legend) do
    ui.legend[i].dot:SetColor(rgb(entry[1]))
    ui.legend[i].text:SetColor(rgb(entry[1]))
    ui.legend[i].text:SetText((entry[3] or 0) .. " " .. entry[2])
  end

  -- Pieces of a set = body and jewelry, plus the weapon bar that has the most of it.
  for _, s in ipairs(order) do s.pieces = s.body + math.max(s.front, s.back) end
  table.sort(order, function(a, b) return a.pieces > b.pieces end)
  local x = 12
  for i, chip in ipairs(ui.sets) do
    local s = order[i]
    for _, control in pairs(chip) do control:SetHidden(not s) end
    if s then
      chip.back.tip = tipLink(s.link)
      chip.count:SetText(s.pieces)
      chip.name:SetText(s.name)
      local width = math.min(chip.name:GetTextWidth(), 260) + 44
      place(chip.back, x, 139)
      place(chip.badge, x + 2, 141)
      place(chip.count, x + 2, 142)
      place(chip.name, x + 33, 142)
      chip.back:SetWidth(width)
      x = x + width + 8
      -- A chip that would leave the card is not shown.
      if x > WIDTH then for _, control in pairs(chip) do control:SetHidden(true) end end
    end
  end
end

local function fillBars(data)
  local scribed, seen = {}, {}
  for b, bar in ipairs(ui.bars) do
    local active = (b == 2) == data.back
    local poison, title = data.poisons[b], bar.name
    if active then title = title .. "  ·  ACTIVE" end
    bar.label:SetText(title)
    setIcon(bar.poison, poison ~= "" and GetItemLinkIcon(poison) or nil, POISON, 1)
    bar.poisonName:SetText(poison ~= "" and plain(GetItemLinkName(poison)) or "")
    bar.poisonFrame:SetHidden(poison == "")
    bar.poison.frame:SetHidden(poison == "")
    bar.poison.inside:SetHidden(poison == "")
    bar.poison.frame.tip = poison ~= "" and tipLink(poison) or nil
    bar.label:SetColor(rgb(active and GOLD or MUTED))
    for i, slotIcon in ipairs(bar.slots) do
      local entry = data.bars[b][i] or { id = 0 }
      local path, tip = entry.icon, nil
      if entry.crafted then
        local name, book, art = craftedLook(entry.crafted, entry.scripts)
        path = path or art -- a shared card carries no slot icon
        tip = tipCrafted(entry.crafted, entry.scripts)
        if not seen[entry.crafted] then
          seen[entry.crafted] = true
          scribed[#scribed + 1] = { id = entry.crafted, scripts = entry.scripts, name = name, icon = book }
        end
      elseif entry.id > 0 then
        path = path or GetAbilityIcon(entry.id)
        tip = tipAbility(entry.id)
      end
      local frame = LINE
      if i == 6 or active then frame = GOLD end
      setIcon(slotIcon, path, frame, active and 1 or 0.75)
      slotIcon.frame.tip = tip
    end
  end
  ui.statsTitle:SetText(data.back and "STATS WITH BACK BAR" or "STATS WITH FRONT BAR")

  for i, row in ipairs(ui.scribed) do
    local skill = scribed[i]
    local scripts = {}
    if skill then
      for _, script in ipairs(skill.scripts) do
        if script > 0 then scripts[#scripts + 1] = plain(GetCraftedAbilityScriptDisplayName(script)) end
      end
    end
    row.name:SetText(skill and skill.name or "")
    row.scripts:SetText(table.concat(scripts, " · "))
    for _, control in pairs(row.icon) do control:SetHidden(not skill) end
    if skill then setIcon(row.icon, skill.icon) end
    local tip = skill and tipCrafted(skill.id, skill.scripts) or nil
    row.icon.frame.tip, row.name.tip = tip, tip
  end
end

local function fillStats(data)
  local v = data.stats
  local function percent(tenths) return string.format("%.1f%%", tenths / 10) end
  for i, block in ipairs({ ui.health, ui.magicka, ui.stamina }) do
    local points = data.attributes and data.attributes[i] -- a link made by 0.13.2 carries none
    block.title:SetText(points and (block.name .. "  ·  |c" .. TEXT .. points .. " pts|r") or block.name)
    block.max:SetText(v[2 * i - 1])
    block.recovery:SetText(v[2 * i] .. " recovery")
  end
  ui.damage:SetText(math.max(v[7], v[8]))
  ui.damage.box.tip = tipText("Weapon Damage: " .. v[7] .. "\nSpell Damage: " .. v[8])
  ui.crit:SetText(percent(math.max(v[9], v[10])) .. " / " .. v[15] .. "%")
  ui.crit.box.tip = tipText("Weapon Critical: " .. percent(v[9]) .. "\nSpell Critical: " .. percent(v[10])
    .. "\nCritical Damage: " .. v[15] .. "%")
  ui.penetration:SetText(math.max(v[11], v[12]))
  ui.penetration.box.tip = tipText("Physical Penetration: " .. v[11] .. "\nSpell Penetration: " .. v[12])
  ui.spellResist:SetText(v[13])
  ui.physicalResist:SetText(v[14])
end

local function fillConsumables(data)
  local name, path, effects, link = "No potion selected", nil, {}, data.potion
  if link ~= "" then
    name, path = plain(GetItemLinkName(link)), GetItemLinkIcon(link)
    for i = 1, 4 do
      local has, description = GetItemLinkTraitOnUseAbilityInfo(link, i)
      if has then effects[#effects + 1] = description end
    end
    if #effects == 0 then
      local has, _, description = GetItemLinkOnUseAbilityInfo(link)
      if has then effects[1] = description end
    end
  end
  ui.potionName:SetText(name)
  ui.potionEffects:SetText(table.concat(effects, "\n"))
  setIcon(ui.potionIcon, path, ACCENT)
  local potionTip = link ~= "" and tipLink(link) or nil
  ui.potionIcon.frame.tip, ui.potionName.tip = potionTip, potionTip

  local food, foodPath, foodTip = "No food buff", nil, nil
  if data.food > 0 then
    food, foodPath = plain(GetAbilityName(data.food)), GetAbilityIcon(data.food)
    foodTip = tipText(food .. "\n\n" .. GetAbilityDescription(data.food))
  end
  ui.foodName:SetText(food)
  setIcon(ui.foodIcon, foodPath)
  ui.foodIcon.frame.tip, ui.foodName.tip = foodTip, foodTip
end

local function fillChampion(data)
  for i = 1, 8 do
    local star = data.stars[i]
    local name = star and plain(GetChampionSkillName(star.id))
    ui.stars[i]:SetText(name or "-")
    ui.stars[i].tip = nil
    if star then
      ui.stars[i].tip = tipText(name .. "\n\n" .. GetChampionSkillDescription(star.id, star.points)
        .. "\n\n" .. GetChampionSkillCurrentBonusText(star.id, star.points))
    end
  end
  for i, row in ipairs(ui.masteries) do
    local id = data.masteries[i]
    row:SetText(id and plain(GetAbilityName(id)) or (i == 1 and "-" or ""))
    row.tip = id and tipAbility(id) or nil
  end
end

-- Opens the card on this data; shared = it is someone else's build, saved = it comes from My builds.
function KEBP.ShowCard(data, shared, saved)
  if not window then buildWindow() end
  rescale() -- every time: the screen or UI size may have changed since
  viewing = shared == true
  shown, stored = data, saved and data or nil
  for _, c in ipairs(ui.live) do c:SetHidden(viewing or stored ~= nil) end
  for _, c in ipairs(ui.mine) do c:SetHidden(viewing) end
  KEBP.ShowLibrary(false)
  fillHeader(data)
  fillSubclass(data)
  fillGear(data)
  fillBars(data)
  fillStats(data)
  fillConsumables(data)
  fillChampion(data)
  if not viewing and not stored then refreshSave() end
  SCENE_MANAGER:ShowTopLevel(window)
end

KEBP.CollectCard = collect

-- Moving closes the card, like the game's own windows.
function KEBP.InitCard()
  EVENT_MANAGER:RegisterForEvent("KozyEsoBuildPortCard", EVENT_NEW_MOVEMENT_IN_UI_MODE, function()
    if window and not window:IsHidden() then SCENE_MANAGER:HideTopLevel(window) end
  end)

  -- A button in the bar at the top of the game's menus (LibMainMenu-2.0 is a required dependency).
  ZO_CreateStringId("SI_KOZY_BUILD_CARD_MENU", "Kozy Build Card")
  local art = "KozyEsoBuildPort/logo.dds"
  LibMainMenu2:AddMenuItem("KozyEsoBuildPortCard", {
    categoryName = SI_KOZY_BUILD_CARD_MENU,
    binding = "KOZY_ESO_BUILDPORT_CARD", -- the key the tooltip shows
    normal = art, pressed = art, highlight = art,
    callback = function()
      SCENE_MANAGER:ShowBaseScene() -- the menu closes and the card takes its place
      KEBP.ShowCard(collect())
    end,
  })
end

function KEBP.ToggleCard()
  if window and not window:IsHidden() and not viewing then
    SCENE_MANAGER:HideTopLevel(window)
  else
    KEBP.ShowCard(collect())
  end
end
