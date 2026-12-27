local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("SynergyBlock")
local EVENT_MANAGER = RaidTools.Events("SynergyBlock", "SynergyBlock")
local NAME = "SynergyBlock"
local sv, lastKey

-- {группа, название, файлы иконок из /esoui/art/icons/}
local LIST = {
  {"Классы", "Blessed / Luminous Shards (копьё храмовника)", "ability_templar_sun_strike", "ability_templar_light_strike"},
  {"Классы", "Purify (очищающий ритуал)", "ability_templar_cleansing_ritual"},
  {"Классы", "Supernova / Gravity Crush (нова)", "ability_templar_nova", "ability_templar_solar_prison"},
  {"Классы", "Shackle (знамя DK)", "ability_dragonknight_006"},
  {"Классы", "Ignite (когти DK)", "ability_dragonknight_010"},
  {"Классы", "Conduit (Lightning Splash)", "ability_sorcerer_lightning_splash"},
  {"Классы", "Charged Lightning (атронах)", "ability_sorcerer_storm_atronach"},
  {"Классы", "Hidden Refresh (тьма NB)", "ability_nightblade_015"},
  {"Классы", "Harvest (семя вардена)", "ability_warden_007"},
  {"Классы", "Портал вардена", "ability_warden_005_b"},
  {"Классы", "Grave Robber (Boneyard)", "ability_necromancer_004"},
  {"Классы", "Pure Agony (тотем некроманта)", "ability_necromancer_010_b"},
  {"Неустрашимые", "Сферы (Combustion / Healing Combustion)", "ability_undaunted_004", "ability_undaunted_004b"},
  {"Неустрашимые", "Алтарь (Blood Funnel / Feast)", "ability_undaunted_001", "ability_undaunted_001_a"},
  {"Неустрашимые", "Radiate (Inner Fire)", "ability_undaunted_002"},
  {"Неустрашимые", "Паутина (Spawn Broodlings)", "ability_undaunted_003"},
  {"Неустрашимые", "Костяной щит (Bone Wall / Spinal Surge)", "ability_undaunted_005", "ability_undaunted_005a"},
  {"Триалы и арены", "Сигилы арен", "sigil_defense_001", "sigil_healing_001", "sigil_speed_001", "sigil_power_001"},
  {"Триалы и арены", "Destructive Outbreak (Hel Ra)", "ability_sorcerer_065"},
  {"Триалы и арены", "Портал Cloudrest", "collectible_memento_pearlsummon"},
  {"Триалы и арены", "Execration (Kyne's Aegis)", "ability_necromancer_016"},
  {"Триалы и арены", "Портал Kyne's Aegis", "malatar_agonizingbolts"},
  {"Триалы и арены", "Purge Soul (Rockgrove)", "achievement_murkmire_kill_voriplasm"},
  {"Прочее", "Sanguine Burst (Lady Thorn)", "ability_u23_bloodball_chokeonit"},
  {"Прочее", "Укус вампира", "ability_u26_vampire_synergy_feed"},
  {"Прочее", "Blade of Woe", "achievement_darkbrotherhood_003"},
}

local function Key(icon)
  return (zo_strlower(icon):match("([^/]+)%.dds$")) or zo_strlower(icon)
end

local function Known(key)
  for _, e in ipairs(LIST) do
    for i = 3, #e do if e[i] == key then return true end end
  end
  return false
end

local function Checkbox(label, iconKey, keys)
  return {
    type = "checkbox",
    name = string.format("|t28:28:/esoui/art/icons/%s.dds|t %s", iconKey, label),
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

  local options = { { type = "description", text = "Включено = синергия скрыта и заблокирована." } }
  local groups = {}
  local function Group(title)
    if not groups[title] then
      groups[title] = { type = "submenu", name = title, controls = {} }
      table.insert(options, groups[title])
    end
    return groups[title].controls
  end

  for _, e in ipairs(LIST) do
    local keys = { unpack(e, 3) }
    table.insert(Group(e[1]), Checkbox(e[2], keys[1], keys))
  end
  for key, name in pairs(sv.seen) do
    if not Known(key) then
      table.insert(Group("Найденные в игре"), Checkbox(name, key, { key }))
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
    if not lastKey then d("Synergy Block: синергий ещё не было") return end
    sv.blocked[lastKey] = (not sv.blocked[lastKey]) or nil
    d(string.format("Synergy Block: %s — %s", sv.seen[lastKey],
      sv.blocked[lastKey] and "заблокирована" or "разрешена"))
    SYNERGY:OnSynergyAbilityChanged()
  end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
