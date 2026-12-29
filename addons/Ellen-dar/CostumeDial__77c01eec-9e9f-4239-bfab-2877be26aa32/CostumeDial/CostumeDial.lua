local ADDON_ID = "CostumeDial"
local ADDON_NAME = "CostumeDial"
local MAX_SETS = 8
local DEFAULT_ICON = "/esoui/art/icons/icon_dualwield.dds"
local IS_JA = GetCVar("Language.2") == "ja"

local L = IS_JA and {
  targetSlot = "保存先スロット",
  includePrefix = "含める：",
  saveButton = "今の見た目を保存",
  saveTooltip = "チェックを入れた装着中の部位を保存します。",
  applyButton = "選んだスロットを今すぐ適用",
  costume = "コスチューム",
  hat = "帽子",
  majorAdornment = "装飾（大）",
  minorAdornment = "装飾（小）",
  facialHair = "髭",
  bodyMarking = "ボディタトゥー",
  headMarking = "ヘッドタトゥー",
} or {
  targetSlot = "Target Slot",
  includePrefix = "Include ",
  saveButton = "Save Current Look",
  saveTooltip = "Saves currently active checked items.",
  applyButton = "Apply Selected Slot Now",
  costume = "Costume",
  hat = "Hat",
  majorAdornment = "Major Adornment",
  minorAdornment = "Minor Adornment",
  facialHair = "Facial Hair",
  bodyMarking = "Body Marking",
  headMarking = "Head Marking",
}

local SLOT_CATEGORIES = {
  { key = "costume", label = L.costume, categoryType = COLLECTIBLE_CATEGORY_TYPE_COSTUME },
  { key = "hat", label = L.hat, categoryType = COLLECTIBLE_CATEGORY_TYPE_HAT },
  { key = "majorAdornment", label = L.majorAdornment, categoryType = COLLECTIBLE_CATEGORY_TYPE_FACIAL_ACCESSORY },
  { key = "minorAdornment", label = L.minorAdornment, categoryType = COLLECTIBLE_CATEGORY_TYPE_PIERCING_JEWELRY },
  { key = "facialHair", label = L.facialHair, categoryType = COLLECTIBLE_CATEGORY_TYPE_FACIAL_HAIR_HORNS },
  { key = "bodyMarking", label = L.bodyMarking, categoryType = COLLECTIBLE_CATEGORY_TYPE_BODY_MARKING },
  { key = "headMarking", label = L.headMarking, categoryType = COLLECTIBLE_CATEGORY_TYPE_HEAD_MARKING },
}

local editorState = {
  slotIndex = 1,
  include = {
    costume = true,
    hat = true,
    majorAdornment = true,
    minorAdornment = true,
    facialHair = true,
    bodyMarking = false,
    headMarking = false,
  },
}

local function GetSetLabel(index)
  return "Costume " .. index
end

local function LoadEditorFromSlot(index)
  editorState.slotIndex = index
  local setData = CostumeDialSV.sets[index]

  if setData and setData.include then
    for _, slot in ipairs(SLOT_CATEGORIES) do
      editorState.include[slot.key] = setData.include[slot.key] == true
    end
  end
end

local function ApplyCostumeSet(setData)
  if not setData or not setData.items then
    return
  end

  for _, slot in ipairs(SLOT_CATEGORIES) do
    local collectibleId = setData.items[slot.key]
    if collectibleId and collectibleId > 0 then
      if not IsCollectibleActive(collectibleId) then
        UseCollectible(collectibleId)
      end
    end
  end
end

local function SaveCurrentLook()
  local index = editorState.slotIndex
  local items = {}
  local includeCopy = {}

  for _, slot in ipairs(SLOT_CATEGORIES) do
    local isIncluded = editorState.include[slot.key] == true
    includeCopy[slot.key] = isIncluded
    if isIncluded then
      local activeId = GetActiveCollectibleByType(slot.categoryType)
      if activeId and activeId > 0 then
        items[slot.key] = activeId
      end
    end
  end

  CostumeDialSV.sets[index] = {
    items = items,
    include = includeCopy,
  }
end

local function RegisterWheelEntries()
  LibRadialMenu:RegisterAddon(ADDON_ID, ADDON_NAME)

  for index = 1, MAX_SETS do
    local setLabel = GetSetLabel(index)

    LibRadialMenu:RegisterEntry(
      ADDON_ID,
      setLabel,
      "costume_dial_" .. index,
      DEFAULT_ICON,
      function()
        ApplyCostumeSet(CostumeDialSV.sets[index])
      end,
      setLabel
    )
  end
end

local function BuildSettingsMenu()
  local LAM = LibAddonMenu2
  if not LAM then
    return
  end

  local panelData = {
    type = "panel",
    name = ADDON_NAME,
    displayName = ADDON_NAME,
    author = "Eln",
    version = "1.0.0",
    registerForRefresh = true,
  }

  LAM:RegisterAddonPanel(ADDON_ID .. "Panel", panelData)

  local slotChoices = {}
  local slotValues = {}
  for index = 1, MAX_SETS do
    slotChoices[index] = GetSetLabel(index)
    slotValues[index] = index
  end

  local options = {
    {
      type = "dropdown",
      name = L.targetSlot,
      choices = slotChoices,
      choicesValues = slotValues,
      getFunc = function()
        return editorState.slotIndex
      end,
      setFunc = function(value)
        LoadEditorFromSlot(value)
      end,
    },
  }

  for _, slot in ipairs(SLOT_CATEGORIES) do
    local slotKey = slot.key
    table.insert(options, {
      type = "checkbox",
      name = L.includePrefix .. slot.label,
      getFunc = function()
        return editorState.include[slotKey] == true
      end,
      setFunc = function(value)
        editorState.include[slotKey] = value
      end,
    })
  end

  table.insert(options, {
    type = "button",
    name = L.saveButton,
    tooltip = L.saveTooltip,
    func = function()
      SaveCurrentLook()
    end,
  })

  table.insert(options, {
    type = "button",
    name = L.applyButton,
    func = function()
      ApplyCostumeSet(CostumeDialSV.sets[editorState.slotIndex])
    end,
  })

  LAM:RegisterOptionControls(ADDON_ID .. "Panel", options)
end

local function OnAddOnLoaded(_, addonName)
  if addonName ~= ADDON_ID then
    return
  end
  EVENT_MANAGER:UnregisterForEvent(ADDON_ID, EVENT_ADD_ON_LOADED)

  CostumeDialSV = CostumeDialSV or { sets = {} }
  LoadEditorFromSlot(1)
  RegisterWheelEntries()
  BuildSettingsMenu()
end

EVENT_MANAGER:RegisterForEvent(ADDON_ID, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
