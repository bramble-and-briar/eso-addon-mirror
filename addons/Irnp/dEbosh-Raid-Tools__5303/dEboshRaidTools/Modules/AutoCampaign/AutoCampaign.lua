local L = RaidTools.L
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("AutoCampaign")
local EVENT_MANAGER = RaidTools.Events("AutoCampaign", "AutoCampaign")
local NAME = "AutoCampaign"
local sv
local announced = {}

local function Announce(id, isGroup)
  local who = L("ваш выбор")
  if isGroup and not IsUnitGroupLeader("player") then who = L("выбор лидера группы") end
  local title = L("Перемещение в кампанию")
  local text = string.format("%s (%s)", zo_strformat("<<C:1>>", GetCampaignName(id)), who)

  local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, SOUNDS.CAMPAIGN_QUEUE_ACCEPTED)
  params:SetText(title, text)
  params:SetLifespanMS(5000)
  CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
  d(title .. ": " .. text)
end

-- пробует принять; повторяет раз в секунду, пока игра ждёт подтверждения
local function Accept(id, isGroup)
  local key = NAME .. id .. tostring(isGroup)
  EVENT_MANAGER:UnregisterForUpdate(key)

  if not sv.enabled or GetCampaignQueueState(id, isGroup) ~= CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
    return
  end
  if not announced[key] then
    announced[key] = true
    Announce(id, isGroup)
  end
  EVENT_MANAGER:RegisterForUpdate(key, 1000, function() Accept(id, isGroup) end)
  ConfirmCampaignEntry(id, isGroup, true)
end

local function OnState(_, id, isGroup, state)
  if state == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
    Accept(id, isGroup)
  elseif state ~= CAMPAIGN_QUEUE_REQUEST_STATE_PENDING_ACCEPT then
    announced[NAME .. id .. tostring(isGroup)] = nil
  end
end

-- если приглашение пришло во время загрузки или /reloadui
local function CheckQueue()
  for i = 1, GetNumCampaignQueueEntries() do
    local id, isGroup = GetCampaignQueueEntry(i)
    Accept(id, isGroup)
  end
end

local function BuildMenu()
  local LAM = LibAddonMenu2
  LAM:RegisterAddonPanel(NAME .. "Panel", { type = "panel", name = "Auto Campaign Accept", registerForRefresh = true })
  LAM:RegisterOptionControls(NAME .. "Panel", {
    {
      type = "checkbox",
      name = "Автопринятие кампании",
      tooltip = "Если выключено, вход в кампанию подтверждается вручную.",
      getFunc = function() return sv.enabled end,
      setFunc = function(v)
        sv.enabled = v
        if v then CheckQueue() end
      end,
    },
  })
end

local function OnLoaded(_, addon)
  if addon ~= NAME then return end
  EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
  sv = ZO_SavedVars:NewAccountWide("AutoCampaignSV", 1, nil, { enabled = true })
  BuildMenu()

  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CAMPAIGN_QUEUE_STATE_CHANGED, OnState)
  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, CheckQueue)

  SLASH_COMMANDS["/autocamp"] = function()
    sv.enabled = not sv.enabled
    d("Auto Campaign: " .. (sv.enabled and L("включено") or L("выключено")))
    if sv.enabled then CheckQueue() end
  end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
