local ME = AllinOne
local AR = ME.Antiquity
local Shared = AR.share

--------------------------------------------------
-- Travel
--------------------------------------------------
local function WayshrinesByZone()
    local zones = {}
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local known, _, _, _, _, _, poiType, _, locked = GetFastTravelNodeInfo(nodeIndex)
        if known and not locked and poiType == POI_TYPE_WAYSHRINE
            and GetFastTravelNodeHouseId(nodeIndex) == 0
            and not GetFastTravelNodeOutboundOnlyInfo(nodeIndex) then
            local zoneIndex = GetFastTravelNodePOIIndicies(nodeIndex)
            local zoneId = zoneIndex and GetZoneId(zoneIndex) or 0
            if zoneId and zoneId ~= 0 then
                local nodes = zones[zoneId]
                if not nodes then
                    nodes = {}
                    zones[zoneId] = nodes
                end
                nodes[#nodes + 1] = nodeIndex
            end
        end
    end
    return zones
end

local function ZoneWayshrines(zones, zoneId)
    if not zoneId or zoneId == 0 then return nil end
    local nodes = zones[zoneId]
    if nodes then return nodes end
    local parentId = GetParentZoneId(zoneId)
    if parentId and parentId ~= 0 and parentId ~= zoneId then
        return zones[parentId]
    end
    return nil
end

local function RecallCost(nodeIndex)
    return GetRecallCost(nodeIndex) or 0
end

local function TravelTo(nodes, antiquityId)
    if IsUnitDead("player") or IsInCampaign() or not CanLeaveCurrentLocationViaTeleport() then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, "You can't travel from here right now.")
        return
    end

    local nodeIndex = nodes[math.random(#nodes)]

    local cost = RecallCost(nodeIndex)
    local currency = GetRecallCurrency(nodeIndex)
    if cost > GetCurrencyAmount(currency, CURRENCY_LOCATION_CHARACTER) then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, "You don't have enough gold to travel.")
        return
    end

    AR.travelLead = { id = antiquityId, startMs = GetFrameTimeMilliseconds(), loading = false }
    FastTravelToNode(nodeIndex)
    SCENE_MANAGER:ShowBaseScene()
end

--------------------------------------------------
-- Journal
--------------------------------------------------
local function OnJournalShown()
    local antiquityId = AR.journalLead
    AR.journalLead = nil
    if not antiquityId then return end

    local journal = rawget(_G, "ANTIQUITY_JOURNAL_GAMEPAD")
    local category = rawget(_G, "ZO_SCRYABLE_ANTIQUITY_CURRENT_ZONE_SUBCATEGORY_DATA")
    if not (journal and category and journal.ViewCategory) then return end

    local manager = rawget(_G, "ANTIQUITY_DATA_MANAGER")
    local antiquityData = manager and manager.GetAntiquityData and manager:GetAntiquityData(antiquityId)
    pcall(journal.ViewCategory, journal, category, true, antiquityData)
end

function AR:InstallJournalHook()
    local scene = SCENE_MANAGER:GetScene(Shared.JOURNAL_SCENE)
    if not scene then return end
    scene:RegisterCallback("StateChange", function(oldState, newState)
        if newState == SCENE_SHOWN then OnJournalShown() end
    end)
end

function AR:OpenJournal(antiquityId)
    if not SCENE_MANAGER:GetScene(Shared.JOURNAL_SCENE) then return end
    if IsUnitDead("player") then return end
    self.journalLead = antiquityId

    local mainMenu = SYSTEMS and SYSTEMS.GetObject and SYSTEMS:GetObject("mainMenu")
    if mainMenu and type(mainMenu.ShowAntiquityJournal) == "function" then
        mainMenu:ShowAntiquityJournal()
    else
        SCENE_MANAGER:Push(Shared.JOURNAL_SCENE)
    end
end

function Shared.OnPlayerDeactivated()
    local lead = AR.travelLead
    if not lead then return end
    if GetFrameTimeMilliseconds() - lead.startMs <= Shared.TRAVEL_WINDOW_MS then
        lead.loading = true
    else
        AR.travelLead = nil
    end
end

function AR:TakeTravelLead()
    local lead = self.travelLead
    self.travelLead = nil
    if lead and lead.loading then return lead.id end
    return nil
end

--------------------------------------------------
-- List
--------------------------------------------------
local function LeadOption(lead, zones)
    local antiquityId = lead.id
    local name = ZO_CachedStrFormat(SI_ANTIQUITY_NAME_FORMATTER, GetAntiquityName(antiquityId))
    local colorDef = GetAntiquityQualityColor(GetAntiquityQuality(antiquityId))
    if colorDef then name = colorDef:Colorize(name) end

    local zoneId = GetAntiquityZoneId(antiquityId)
    local zoneName = zoneId and zoneId ~= 0 and zo_strformat(SI_ZONE_NAME, GetZoneNameById(zoneId)) or ""

    local tooltip = "Time Left: " .. Shared.LongTime(lead.remaining)
    if zoneName ~= "" then
        tooltip = "Zone: " .. zoneName .. "\n" .. tooltip
    end

    local option = {
        type    = "button",
        name    = name .. "   " .. Shared.ShortTime(lead.remaining),
        tooltip = tooltip,
    }

    local nodes = ZoneWayshrines(zones, zoneId)
    if nodes and #nodes > 0 then
        option.buttonText = "Travel"
        option.tooltip = function()
            local cost = RecallCost(nodes[1])
            local costText = "It costs gold to travel."
            if cost > 0 then costText = "It costs " .. ZO_CommaDelimitNumber(cost) .. " gold to travel." end
            return tooltip .. "\n\nTravel takes you to a random wayshrine you've unlocked in this zone. " .. costText
        end
        option.func = function() TravelTo(nodes, antiquityId) end
    elseif zoneName ~= "" then
        option.tooltip = tooltip .. "\n\nYou haven't unlocked a wayshrine you can travel to in this zone."
    end

    return option
end

function AR:BuildPageOptions()
    local options = {}
    local settings = self:SettingOptions()
    for i = 1, #settings do options[#options + 1] = settings[i] end

    local list = Shared.ExpiringLeads()
    local zones = #list > 0 and WayshrinesByZone() or {}
    options[#options + 1] = {
        type = "header",
        name = "Expiring Leads (" .. #list .. ")",
    }

    if #list == 0 then
        local emptyText = "No leads expire within " .. Shared.LimitText() .. "."
        if Shared.LimitSeconds() <= 0 then emptyText = "Set Days or Hours to see your expiring leads." end
        options[#options + 1] = {
            type    = "button",
            name    = emptyText,
            tooltip = "Leads with less time left than your " .. ME:TipName("Days") .. " and " .. ME:TipName("Hours") .. " show up here.",
        }
    else
        for i = 1, #list do
            options[#options + 1] = LeadOption(list[i], zones)
        end
    end

    self.pageOptions = options
    self.dirty = false
    return options
end

function AR:PageOptions()
    if self.dirty or not self.pageOptions then
        return self:BuildPageOptions()
    end
    return self.pageOptions
end

function AR:GetOptions()
    if not self.submenu then
        self.submenu = {
            type    = "submenu",
            name    = "Antiquities",
            icon    = Shared.SUBMENU_ICON,
            tooltip = ME:Bullets({
                "Reminds you when your leads are about to expire",
                "Lists your expiring leads",
                "Uses your Antiquarian's Eye for you",
            }),
            options = function() return AR:PageOptions() end,
        }
    end
    return { self.submenu }
end

function AR:OnSettingsState(newState)
    if newState == SCENE_HIDDEN then
        self.dirty = true
        self.pageOptions = nil
    end
end

ME:RegisterFeature(AR)
