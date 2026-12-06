local G = ESODungeonGuide

function G:GroupInCombat()
    if IsUnitInCombat("player") then return true end
    for i = 1, GetGroupSize() do
        if IsUnitInCombat(GetGroupUnitTagByIndex(i)) then return true end
    end
    return false
end

function G:GroupIsDead()
    if not IsUnitDead("player") then return false end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if DoesUnitExist(tag) and not IsUnitDead(tag) then return false end
    end
    return true
end

function G:Scan(settled, completed)
    local zone = GetZoneId(GetUnitZoneIndex("player"))
    local instance = self.byZone[zone] or self.byZone[GetParentZoneId(zone)]
    -- Name fallback is restricted to catalog instances; never match an overland boss globally.
    instance = instance or self.byName[self.Normalize(GetUnitZone("player")):gsub("^the ", "")]
    -- U51 solo MoS/MHK reuse group-instance names but have different mechanics.
    -- Zone IDs cross-checked against CrutchAlerts BossHealthBarAPI (2026-11-30).
    if zone == 1592 or zone == 1593 then instance = nil end
    self:SyncHUDAlerts(instance)
    local names, deadNames = {}, {}
    for i = 1, MAX_BOSSES do
        local tag = "boss" .. i
        if DoesUnitExist(tag) then
            local list = IsUnitDead(tag) and deadNames or names
            list[#list + 1] = GetUnitName(tag)
        end
    end
    local wiped = self:GroupIsDead()
    local combat = self:GroupInCombat() and not wiped
    self:TickHUDAlerts()
    if completed or wiped then self:ClearHUDAlerts() end
    if combat then self:ReleaseAutoDraftForCombat() end
    if combat and (self.cardPreview or self.cardInteraction) then
        self.cardPreview = nil
        self:Close() -- Release the optional navigation layer before combat input is needed.
    end
    local encounter = self:Match(instance, names, self.live.encounter)
    -- Corpses must not win over the next living encounter in the boss slots.
    local deadEncounter = not encounter and #names == 0 and self:Match(instance, deadNames, self.live.encounter)
    encounter = encounter or deadEncounter
    local now = GetFrameTimeMilliseconds()
    if combat or self.live.zone ~= zone then self.idleSince = nil
    elseif not self.idleSince then self.idleSince = now
    elseif now - self.idleSince >= 8000 then settled = true end
    local difficulty = GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_VETERAN and "Veteran" or "Normal"
    self.live = self.ReduceLive(self.live, { zone = zone, encounter = encounter,
        combat = combat, difficulty = difficulty, settled = settled,
        dead = deadEncounter ~= nil and deadEncounter ~= false, completed = completed })
    if self.live.active and wiped then
        -- An observed full group wipe is stronger evidence than the settle timer.
        self.live.active, self.live.ended = false, true
    end
    self:RenderCard()
    self:MaybeAutoDraft(encounter and not deadEncounter)
end

function G:ScheduleSettle()
    self.settleToken = (self.settleToken or 0) + 1
    local token = self.settleToken
    -- This is a UI debounce, not an asserted encounter timing. Never expire during group combat.
    zo_callLater(function()
        if token == G.settleToken and not G:GroupInCombat() then G:Scan(true) end
    end, 8000)
end

function G:InitDetection()
    self.live = { attempt = 0 }
    local em = EVENT_MANAGER
    local function refreshRole() G:RenderCard() end
    em:RegisterForEvent(self.name, EVENT_GROUP_MEMBER_ROLE_CHANGED, refreshRole)
    em:RegisterForEvent(self.name, EVENT_GROUP_UPDATE, refreshRole)
    -- Both native keyboard and gamepad role selectors call this API. Observe it without
    -- replacing it or changing the player's selection. Reading happens after the update.
    SecurePostHook("UpdateSelectedLFGRole", refreshRole)
    em:RegisterForEvent(self.name, EVENT_BOSSES_CHANGED, function()
        G:Scan(false)
        if not G:GroupInCombat() then G:ScheduleSettle() end
    end)
    em:RegisterForEvent(self.name, EVENT_PLAYER_COMBAT_STATE, function(_, combat)
        if combat then G.settleToken = (G.settleToken or 0) + 1 else G:ScheduleSettle() end
        G:Scan(false)
    end)
    em:RegisterForEvent(self.name, EVENT_UNIT_DEATH_STATE_CHANGED, function(_, tag)
        if tag == "player" or tag:find("^boss%d+$") or tag:find("^group%d+$") then
            G:Scan(false)
            G:ScheduleSettle()
        end
    end)
    em:RegisterForEvent(self.name, EVENT_RAID_TRIAL_COMPLETE, function() G:Scan(true, true) end)
    em:RegisterForEvent(self.name, EVENT_PLAYER_ACTIVATED, function()
        G:DiscoverActivities()
        G:Scan(false)
    end)
    em:RegisterForEvent(self.name, EVENT_PLAYER_DEACTIVATED, function()
        G.autoDraftCandidate = nil
        G:ReleaseAutoDraftForCombat()
        G:Close()
        G.card:SetHidden(true)
        G:SyncHUDAlerts(nil)
        G:ClearHUDAlerts()
        em:UnregisterForUpdate(G.name.."EncounterRefresh")
    end)
    -- Recover missed boss/group combat notifications without relying on a chat command.
    local function watch()
        em:RegisterForUpdate(G.name.."EncounterRefresh", 500, function() G:Scan(false) end)
    end
    em:RegisterForEvent(self.name.."EncounterWatch", EVENT_PLAYER_ACTIVATED, watch)
    watch()
end

function G:DiscoverActivities()
    -- The running client's released activity catalog supplements the packaged English catalog.
    -- It never manufactures guide content or marks newly found activities as researched.
    for _, activityType in ipairs({ LFG_ACTIVITY_DUNGEON, LFG_ACTIVITY_MASTER_DUNGEON, LFG_ACTIVITY_TRIAL }) do
        for index = 1, GetNumActivitiesByType(activityType) do
            local activity = GetActivityIdByTypeAndIndex(activityType, index)
            if not activity or activity == 0 then break end
            local zone = GetActivityZoneId(activity)
            local name = GetZoneNameById(zone)
            local instance = self.byZone[zone] or self.byName[self.Normalize(name):gsub("^the ", "")]
            if instance then
                if not self.byZone[zone] then instance.zones[#instance.zones + 1] = zone end
                self.byZone[zone] = instance
            elseif name and name ~= "" and zone ~= 0 then
                instance = { id = "client-zone-" .. zone, name = name,
                    category = activityType == LFG_ACTIVITY_TRIAL and "trial" or "dungeon",
                    zones = { zone }, encounters = {}, source = "Running ESO client activity catalog",
                    overview = "Client-listed instance. Encounter research has not been packaged.", status = "catalog" }
                self.catalog[#self.catalog + 1] = instance
                self:Index()
            end
        end
    end
end
