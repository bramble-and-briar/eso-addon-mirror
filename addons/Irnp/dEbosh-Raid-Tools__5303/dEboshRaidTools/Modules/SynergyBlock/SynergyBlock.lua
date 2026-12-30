local L = RaidTools.L
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("SynergyBlock")
local EVENT_MANAGER = RaidTools.Events("SynergyBlock", "SynergyBlock")
local NAME = "SynergyBlock"
local sv, lastKey

-- {группа, источник, название синергии, файлы иконок из /esoui/art/icons/}
-- В меню все названия одного вида: «Источник: Synergy»
local LIST = {
  {"Классы", "Рыцарь-дракон", "Shackle", "ability_dragonknight_006"},
  {"Классы", "Рыцарь-дракон", "Ignite", "ability_dragonknight_010"},
  {"Классы", "Чародей", "Conduit", "ability_sorcerer_lightning_splash"},
  {"Классы", "Чародей", "Charged Lightning", "ability_sorcerer_storm_atronach"},
  {"Классы", "Клинок ночи", "Hidden Refresh", "ability_nightblade_015"},
  {"Классы", "Клинок ночи", "Soul Leech", "ability_nightblade_018"},
  {"Классы", "Храмовник", "Blessed Shards / Holy Shards", "ability_templar_sun_strike", "ability_templar_light_strike"},
  {"Классы", "Храмовник", "Purify", "ability_templar_cleansing_ritual"},
  {"Классы", "Храмовник", "Supernova / Gravity Crush", "ability_templar_nova", "ability_templar_solar_prison"},
  {"Классы", "Хранитель", "Harvest", "ability_warden_007"},
  {"Классы", "Хранитель", "Icy Escape", "ability_warden_005_b"},
  {"Классы", "Некромант", "Grave Robber", "ability_necromancer_004"},
  {"Классы", "Некромант", "Pure Agony", "ability_necromancer_010_b"},
  {"Классы", "Арканист", "Runebreak", "ability_arcanist_004"},
  {"Неустрашимые", "Сфера", "Combustion / Healing Combustion", "ability_undaunted_004", "ability_undaunted_004b"},
  {"Неустрашимые", "Алтарь", "Blood Funnel / Blood Feast", "ability_undaunted_001", "ability_undaunted_001_a"},
  {"Неустрашимые", "Внутренний огонь", "Radiate", "ability_undaunted_002"},
  {"Неустрашимые", "Паутина", "Spawn Broodlings", "ability_undaunted_003"},
  {"Неустрашимые", "Костяной щит", "Bone Wall / Spinal Surge", "ability_undaunted_005", "ability_undaunted_005a"},
  {"Триалы и арены", "Арены", "Sigils", "sigil_defense_001", "sigil_healing_001", "sigil_speed_001", "sigil_power_001"},
  {"Триалы и арены", "Hel Ra Citadel", "Destructive Outbreak", "ability_sorcerer_065"},
  {"Триалы и арены", "Cloudrest", "Portal", "collectible_memento_pearlsummon"},
  {"Триалы и арены", "Kyne's Aegis", "Execration", "ability_necromancer_016"},
  {"Триалы и арены", "Kyne's Aegis", "Portal", "malatar_agonizingbolts"},
  {"Триалы и арены", "Rockgrove", "Purge Soul", "achievement_murkmire_kill_voriplasm"},
  {"Прочее", "Оборотень", "Feeding Frenzy", "ability_werewolf_005_b"},
  {"Прочее", "Вампир", "Feed", "ability_u26_vampire_synergy_feed"},
  {"Прочее", "Lady Thorn", "Sanguine Burst", "ability_u23_bloodball_chokeonit"},
  {"Прочее", "Тёмное Братство", "Blade of Woe", "achievement_darkbrotherhood_003"},
}

local function Key(icon)
  return (zo_strlower(icon):match("([^/]+)%.dds$")) or zo_strlower(icon)
end

local function Known(key)
  for _, e in ipairs(LIST) do
    for i = 4, #e do if e[i] == key then return true end end
  end
  return false
end

-- the names from the player's own game, if these synergies have been met
local function GameNames(keys)
  local names = {}
  for _, key in ipairs(keys) do names[#names + 1] = sv.seen[key] end
  if #names > 0 then return L("В вашей игре: ") .. table.concat(names, ", ") end
end

local function Checkbox(source, name, keys)
  return {
    type = "checkbox",
    name = string.format("|t28:28:/esoui/art/icons/%s.dds|t %s: %s", keys[1], L(source), name),
    tooltip = GameNames(keys),
    getFunc = function() return sv.blocked[keys[1]] == true end,
    setFunc = function(v)
      for _, k in ipairs(keys) do sv.blocked[k] = v or nil end
      SYNERGY:OnSynergyAbilityChanged()
    end,
  }
end

local function BuildMenu()
  local LAM = LibAddonMenu2
  LAM:RegisterAddonPanel(NAME .. "Panel", { type = "panel", name = "Synergy Block" })

  local options = { { type = "description", text = "Включено = синергия скрыта и заблокирована.\n"
    .. "Нет нужной синергии (например, портала арканиста)? Подойдите к ней один раз и введите /synblock: "
    .. "она заблокируется сразу. После /reloadui она появится здесь, во вкладке «Прочее»." } }
  local groups = {}
  local function Group(title)
    if not groups[title] then
      groups[title] = { type = "submenu", name = title, controls = {} }
      table.insert(options, groups[title])
    end
    return groups[title].controls
  end

  for _, e in ipairs(LIST) do
    local keys = { unpack(e, 4) }
    table.insert(Group(e[1]), Checkbox(e[2], e[3], keys))
  end
  for key, name in pairs(sv.seen) do
    if not Known(key) then
      table.insert(Group("Прочее"), Checkbox("Встречено в игре", name, { key }))
    end
  end
  LAM:RegisterOptionControls(NAME .. "Panel", options)
end

local function OnSynergy(self)
  local name, icon = GetSynergyInfo()
  if not (name and icon) then return end
  lastKey = Key(icon)
  sv.seen[lastKey] = zo_strformat("<<C:1>>", name)
  if sv.blocked[lastKey] then
    self.lastSynergyName = nil
    SHARED_INFORMATION_AREA:SetHidden(self, true)
    return true -- не даём игре показать подсказку
  end
end

local function OnLoaded(_, addon)
  if addon ~= NAME then return end
  EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
  sv = ZO_SavedVars:NewAccountWide("SynergyBlockSV", 1, nil, { blocked = {}, seen = {} })
  BuildMenu()
  ZO_PreHook(SYNERGY, "OnSynergyAbilityChanged", OnSynergy)

  -- /synblock: заблокировать или вернуть последнюю увиденную синергию
  SLASH_COMMANDS["/synblock"] = function()
    if not lastKey then d(L("Synergy Block: синергий ещё не было")) return end
    sv.blocked[lastKey] = (not sv.blocked[lastKey]) or nil
    d(string.format("Synergy Block: %s — %s", sv.seen[lastKey],
      sv.blocked[lastKey] and L("заблокирована") or L("разрешена")))
    SYNERGY:OnSynergyAbilityChanged()
  end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
