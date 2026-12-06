ESODungeonGuide = { name = "ESODungeonGuide", version = "1.0.2", catalog = {}, byId = {} }
local G = ESODungeonGuide

function G.IsGuidePartial(e)
    local c = e and e.coverage or {}
    return not (c.mechanics and c.roles and c.aoe and c.normal and c.veteran and
        (c.hardMode == "reviewed" or c.hardMode == "not applicable"))
end

function G.MechanicApplies(mechanic, difficulty)
    if mechanic.difficulties then
        for _, applicable in ipairs(mechanic.difficulties) do
            if applicable == difficulty then return true end
        end
        return false
    end
    return not mechanic.difficulty or mechanic.difficulty == difficulty or
        (mechanic.difficulty == "Veteran" and difficulty == "Hard Mode")
end

function G.Normalize(s)
    return (string.lower((s or ""):gsub("’", "'"):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%^.*", "")):gsub("^%s+", ""):gsub("%s+$", ""))
end

function G.RoleFromLFG(role)
    if role == LFG_ROLE_TANK then return "Tank" end
    if role == LFG_ROLE_HEAL then return "Healer" end
    if role == LFG_ROLE_DPS then return "DPS" end
    return "Everyone"
end

function G:CardRole()
    if self.saved.card.role ~= "Auto" then return self.saved.card.role end
    return self.RoleFromLFG(GetSelectedLFGRole())
end

function G:Index()
    self.byId, self.byZone, self.byName = {}, {}, {}
    for _, instance in ipairs(self.catalog) do
        self.byId[instance.id] = instance
        self.byName[self.Normalize(instance.name)] = instance
        self.byName[self.Normalize(instance.name):gsub("^the ", "")] = instance
        instance.bossIndex, instance.ambiguousNames = {}, {}
        for _, zone in ipairs(instance.zones or {}) do self.byZone[zone] = instance end
        for _, encounter in ipairs(instance.encounters) do
            encounter.instanceId = instance.id
            local names = { encounter.name }
            for _, alias in ipairs(encounter.aliases or {}) do names[#names + 1] = alias end
            for _, name in ipairs(names) do
                local normalized = self.Normalize(name)
                if instance.bossIndex[normalized] and instance.bossIndex[normalized] ~= encounter then instance.ambiguousNames[normalized] = true end
                instance.bossIndex[normalized] = encounter
            end
        end
    end
end

function G:GetEncounter(instanceId, encounterId)
    local instance = self.byId[instanceId]
    if instance then
        for _, encounter in ipairs(instance.encounters) do
            if encounter.id == encounterId then return encounter, instance end
        end
    end
    return nil, instance
end

function G:Match(instance, names, preferred)
    if not instance then return end
    if preferred then
        for _, current in ipairs(instance.encounters) do
            if current.id == preferred then
                for _, phaseName in ipairs(current.phaseUnits or {}) do
                    for _, name in ipairs(names) do
                        if self.Normalize(name) == self.Normalize(phaseName) then return current end
                    end
                end
            end
        end
    end
    local candidates = {}
    for _, name in ipairs(names) do
        local normalized = self.Normalize(name)
        local e = not instance.ambiguousNames[normalized] and instance.bossIndex[normalized]
        if e then candidates[e.id] = e end
    end
    -- A named main boss takes precedence over its separately fought minibosses.
    for _, e in ipairs(instance.encounters) do
        if candidates[e.id] and e.phaseUnits then return e end
    end
    -- Maintain one fight through multi-boss reorderings and phase changes.
    if preferred and candidates[preferred] then return candidates[preferred] end
    for _, e in ipairs(instance.encounters) do if candidates[e.id] then return e end end
end

function G:Search(category, query)
    local result, q = {}, self.Normalize(query)
    for _, instance in ipairs(self.catalog) do
        if instance.category == category then
            local match = self.Normalize(instance.name):find(q, 1, true)
            for _, e in ipairs(instance.encounters) do
                match = match or self.Normalize(e.name):find(q, 1, true)
                for _, alias in ipairs(e.aliases or {}) do match = match or self.Normalize(alias):find(q, 1, true) end
            end
            if match then result[#result + 1] = instance end
        end
    end
    table.sort(result, function(a, b) return a.name < b.name end)
    return result
end

function G.Difficulty(e, requested)
    if e and e.difficulties then
        for _, difficulty in ipairs(e.difficulties) do if difficulty == requested then return requested end end
        return e.difficulties[1]
    end
    if requested == "Hard Mode" and e and e.hardMode == true then return requested end
    if requested == "Veteran" or requested == "Hard Mode" then return "Veteran" end
    return "Normal"
end

function G:CycleDifficulty(view)
    local e = self:GetEncounter(view.instance, view.encounter)
    if e and e.difficulties then
        for index, difficulty in ipairs(e.difficulties) do
            if view.difficulty == difficulty then view.difficulty = e.difficulties[index % #e.difficulties + 1]; return end
        end
        view.difficulty = e.difficulties[1]; return
    end
    if view.difficulty == "Normal" then view.difficulty = "Veteran"
    elseif view.difficulty == "Veteran" and e and e.hardMode then view.difficulty = "Hard Mode"
    else view.difficulty = "Normal" end
end

-- Pure state reducer: no controls, chat, or saved journal state are touched here.
function G.ReduceLive(live, sample)
    if live.zone ~= sample.zone then
        live = { zone = sample.zone, attempt = 0 }
    end
    local e = sample.encounter
    if e and (live.encounter ~= e.id or live.instance ~= e.instanceId) then
        live = { zone = sample.zone, instance = e.instanceId, encounter = e.id,
            difficulty = G.Difficulty(e, sample.difficulty), attempt = (live.attempt or 0) + 1,
            active = sample.combat, ended = false }
    elseif e and live.ended and sample.combat and not sample.dead and not sample.completed then
        live.attempt = live.attempt + 1
        live.dismissed, live.minimized, live.ended, live.completed = false, false, false, false
        live.active = true
        live.difficulty = G.Difficulty(e, sample.difficulty)
    elseif live.encounter and sample.combat and not live.ended then
        live.active = true
    end
    if (sample.completed or sample.dead) and live.encounter then
        live.active, live.ended, live.completed = false, true, true
    elseif sample.settled and not sample.combat and live.encounter and (live.active or not e) then
        live.active, live.ended = false, true
        if sample.dead or sample.completed then live.completed = true end
    end
    return live
end

function G.BuildSummary(encounter, difficulty, limit)
    if not encounter or not encounter.summary or not limit or limit < 1 then return nil end
    local coverage = encounter.coverage or {}
    if not (coverage.mechanics == true and coverage.roles == true and coverage.aoe == true) then return nil end
    if difficulty == "Normal" and coverage.normal ~= true then return nil end
    if difficulty == "Veteran" and coverage.veteran ~= true then return nil end
    if difficulty == "Hard Mode" and (not encounter.hardMode or coverage.veteran ~= true or coverage.hardMode ~= "reviewed") then return nil end
    local parts = encounter.summary[difficulty]
    if not parts or #parts == 0 then return nil end
    local header = "[" .. encounter.name .. " | " .. difficulty .. "] "
    -- Pack complete prioritized instructions; never cut a sentence or UTF-8 sequence.
    local message = header .. parts[1]
    if #message > limit then
        message = header .. (encounter.shortSummary and encounter.shortSummary[difficulty] or "")
        if #message > limit or message == header then return nil end
        return message
    end
    for i = 2, #parts do
        local candidate = message .. " " .. parts[i]
        if #candidate <= limit then message = candidate else break end
    end
    return message
end

-- Group messages give every role an assignment. Only use complete instructions;
-- never chop a word or drop a trial's explicit off-tank assignment to fit chat.
function G.BuildGroupSummary(encounter, difficulty, limit)
    if not G.BuildSummary(encounter, difficulty, limit) then return nil end
    local header = "[" .. encounter.name .. " | " .. difficulty .. "] "
    local jobs = {}
    for _, role in ipairs({"Tank", "Healer", "DPS"}) do
        local text = (encounter.groupRoles or encounter.roles)[role]
        if not text or text == "" then return nil end
        jobs[#jobs + 1] = text
    end
    local function compose()
        return header .. "• Tank: " .. jobs[1] .. " • Healer: " .. jobs[2] .. " • DPS: " .. jobs[3]
    end
    local message = compose()
    if #message <= limit then return message end
    for n, text in ipairs(jobs) do
        if not (n == 1 and (text:find("OT") or text:lower():find("off%-tank"))) then
            jobs[n] = (text:match("^(.-)[.;] ") or text):gsub("[.;]$", "") .. "."
        end
    end
    message = compose()
    if #message <= limit then return message end
    return nil
end
