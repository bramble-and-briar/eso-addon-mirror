local this = InventoryCompanion
local contexts = {
    "backpack", "bank", "guild_bank", "house_bank", "crafting_station", "craft_bag", "furniture_vault",
}

local function NewProfile()
    local profile = {
        version = this.SettingsVersion, trackedRules = {}, trackedItems = {},
        autoCategoryOrder = { contexts = {} }, autoCategoryIntegrationEnabled = false,
        itemListInitialized = true, useCharacterItemList = false,
    }
    for _, key in ipairs(contexts) do
        profile.autoCategoryOrder.contexts[key] = {
            display = {}, matching = {}, hidden = {}, displayPositions = {},
        }
    end
    this.PrepareProfilePreferences(profile)
    return profile
end

local function WithSyntheticProfiles(callback)
    local replacements = {}
    local function Replace(owner, key, value)
        replacements[#replacements + 1] = { owner = owner, key = key, value = owner[key] }
        owner[key] = value
    end
    local ok, result = pcall(function()
        return this.RunWithIsolatedRuleState(function()
            local account, character, other = NewProfile(), NewProfile(), NewProfile()
            account.fcoIntegrationState = "enabled"
            character.itemListInitialized = false
            Replace(this, "accountWide", account)
            Replace(this, "character", character)
            Replace(this, "preLoadedRulesets", {
                acceptance = { displayName = "Acceptance", patterns = { "*map*" },
                    display = { show = true, notify = false, bank = false, group = true,
                        isExpanded = true, isHidden = false } },
            })
            Replace(_G, this.SettingsName, {
                Default = { acceptanceAccount = { ["$AccountWide"] = account, character = character },
                    otherAccount = { other = other } },
            })
            Replace(_G, "GetDisplayName", function() return "acceptanceAccount" end)
            Replace(_G, "GetItemLinkName", function(link) return link end)
            local marked = { [1] = false, [2] = false }
            Replace(_G, "FCOIS", {
                libsLoadedProperly = true, addonVars = { gAddonLoaded = true },
                settingsVars = { settings = { isIconEnabled = { [1] = true, [2] = true },
                    markedItems = {} } },
                markedItems = { [1] = {}, [2] = {} },
                GetSavedVarsMarkedItemsTableName = function() return "markedItems" end,
                IsMarked = function(_, _, ids)
                    local any, answers = false, {}
                    for _, id in ipairs(ids) do
                        answers[id] = marked[id] == true
                        any = any or answers[id]
                    end
                    return any, answers
                end,
            })
            for _, key in ipairs({
                "ResetPriorityWatch", "InvalidateEditorHistory", "RefreshTrackedItemsEditor",
                "RefreshGroupsEditor", "RefreshAutoCategoryEditor", "RefreshItemTrackerPanel",
                "UpdateEventRegistry", "StartTrackerMarkerPolling",
            }) do Replace(this, key, function() end) end
            for _, key in ipairs({ "OnProfileChanged", "OnRuleMutation", "OnFCOAvailabilityChanged",
                "ApplyDeletedFCOGroups" }) do
                Replace(this.AutoCategoryIntegration, key, function() end)
            end
            Replace(this.AutoCategoryIntegration, "PreflightDeletedFCOGroups", function() return {} end)
            Replace(this, "DiagnosticLog", { Sample = function() end, Event = function() end })
            return callback(account, character, other, marked)
        end)
    end)
    for index = #replacements, 1, -1 do
        local entry = replacements[index]
        entry.owner[entry.key] = entry.value
    end
    if not ok then error(result, 0) end
    return result
end

local function Collect(results, prefix, minimum, callback)
    local ok, lines = pcall(callback)
    if not ok then
        results[#results + 1] = "FAIL " .. prefix .. "runner: " .. tostring(lines)
        return
    end
    local valid, err = pcall(function()
        assert(type(lines) == "table", "Result group must be a list")
        local count = 0
        for key in pairs(lines) do
            assert(type(key) == "number" and key >= 1 and key % 1 == 0, "Result group is not dense")
            count = count + 1
        end
        assert(count >= minimum, "Result group omitted required checks")
        local names = {}
        for index = 1, count do
            local line = lines[index]
            assert(type(line) == "string", "Result group is not dense")
            local status, name = line:match("^(%u+) (.*)$")
            assert(status == "PASS" or status == "FAIL" or status == "WARN", "Invalid result status")
            assert(name:sub(1, #prefix) == prefix, "Invalid result group")
            assert(not names[name], "Duplicate result")
            names[name] = true
        end
        for index = 1, count do results[#results + 1] = lines[index] end
    end)
    if not valid then results[#results + 1] = "FAIL " .. prefix .. "results: " .. tostring(err) end
end

function this.RunFeatureAcceptanceTests()
    local results = {}
    local function Run(name, callback)
        local ok, err = pcall(callback)
        results[#results + 1] = (ok and "PASS " or "FAIL ") .. "Acceptance FCO: " .. name
            .. (ok and "" or ": " .. tostring(err))
    end
    if not this.FCOItemSaver.IsReady() then
        results[#results + 1] = "WARN Acceptance FCO: live metadata/sample: "
            .. this.FCOItemSaver.GetReadinessReason()
    else
        local choices
        Run("live enabled marker names and icon labels", function()
            local reason
            choices, reason = this.FCOItemSaver.GetAvailableMarkerChoices()
            assert(choices, reason)
            assert(#choices > 0, "No enabled marker choices")
            local seen = {}
            for _, choice in ipairs(choices) do
                assert(not seen[choice.id] and FCOIS.settingsVars.settings.isIconEnabled[choice.id] == true)
                assert(choice.name ~= "" and choice.label:find("|t", 1, true), "Missing icon markup")
                seen[choice.id] = true
            end
            for id, enabled in pairs(FCOIS.settingsVars.settings.isIconEnabled) do
                if enabled then assert(seen[id], "Enabled marker omitted: " .. id) end
            end
        end)
        if choices and #choices > 0 and this.accountWide.fcoIntegrationState == "enabled" then
            local found = false
            Run("live slot adapter and matcher agree", function()
                for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
                    local link = GetItemLink(BAG_BACKPACK, slot)
                    if type(link) == "string" and link ~= "" then
                        local id = choices[1].id
                        local _, answers = this.FCOItemSaver.ReadMarkers({ id }, BAG_BACKPACK, slot)
                        local rule = { compiledPatterns = {}, compiledExcludedPatterns = {},
                            markerConditions = { include = { id }, exclude = {} } }
                        assert(this.ItemMatchesRuntimeRule(link, rule, BAG_BACKPACK, slot) == answers[id])
                        found = true
                        break
                    end
                end
            end)
            if not found then
                if results[#results] == "PASS Acceptance FCO: live slot adapter and matcher agree" then
                    results[#results] = "WARN Acceptance FCO: live slot adapter and matcher agree: no backpack sample"
                end
            end
        else
            results[#results + 1] = "WARN Acceptance FCO: live slot sample: integration off/suspended or metadata unavailable"
        end
    end
    Run("pattern OR markers, exclusions and changing answers", function()
        WithSyntheticProfiles(function(_, _, _, marked)
            this.UpdateRuleMarkerConditions("acceptance", { include = { 1, 2 }, exclude = {} })
            local function Match(name, bag) return this.ItemMatchesRuntimeRule(name,
                this.GetRuntimeRules().acceptance, bag or BAG_BACKPACK, 0) end
            assert(Match("map") and not Match("sword"))
            marked[2] = true
            assert(Match("sword") and Match("sword", BAG_BANK) and Match("sword", BAG_SUBSCRIBER_BANK))
            assert(not Match("sword", BAG_VIRTUAL))
            marked[2] = false
            assert(not Match("sword"))
            this.UpdateRuleMarkerConditions("acceptance", { include = { 1 }, exclude = { 2 } })
            marked[1], marked[2] = true, true
            assert(not Match("map") and not Match("sword"))
            marked[2] = false
            this.UpdateRulePatterns("acceptance", { "*map*", "sword" .. this.constants.RULE_PATTERN_EXCLUSION_SUFFIX })
            assert(not Match("sword") and Match("map"))
        end)
    end)
    Run("reset preserves display and restores patterns", function()
        WithSyntheticProfiles(function()
            this.UpdateRuleFlag("acceptance", "notify", true)
            this.UpdateRuleProperty("acceptance", "displayName", "Edited")
            this.UpdateRulePatterns("acceptance", { "edited" })
            this.UpdateRuleMarkerConditions("acceptance", { include = { 1 }, exclude = {} })
            this.ResetRule("acceptance")
            local rule = this.GetRuntimeRules().acceptance
            assert(rule.markerConditions == nil and rule.displayName == "Acceptance"
                and rule.patterns[1] == "*map*" and rule.display.notify)
        end)
    end)
    Run("Suspend Resume and unavailable dependency retain saved data", function()
        WithSyntheticProfiles(function(account)
            this.UpdateRuleMarkerConditions("acceptance", { include = { 1 }, exclude = {} })
            local before = this.CopySavedValue(account.trackedRules)
            this.FCOItemSaver.Suspend()
            assert(this.GetRuntimeRules().acceptance.isInactive)
            this.FCOItemSaver.Resume()
            assert(not this.GetRuntimeRules().acceptance.isInactive)
            FCOIS.settingsVars.settings.isIconEnabled[1] = false
            this.InvalidateRuleCache()
            assert(this.GetRuntimeRules().acceptance.isInactive)
            FCOIS = nil
            this.FCOItemSaver.Suspend()
            assert(this.SavedValuesEqual(before, account.trackedRules))
        end)
    end)
    Run("character copy and profile import preserve values without aliasing", function()
        WithSyntheticProfiles(function(account, character)
            this.UpdateRuleMarkerConditions("acceptance", { include = { 1 }, exclude = { 2 } })
            this.SetUseCharacterItemList(true)
            assert(this.SavedValuesEqual(account.trackedRules, character.trackedRules))
            character.trackedRules.acceptance.markerConditions.include[1] = 2
            assert(account.trackedRules.acceptance.markerConditions.include[1] == 1)
            assert(this.CopyProfile("$AccountWide"))
            local copied = character.trackedRules.acceptance.markerConditions
            assert(copied.include[1] == 1 and copied.exclude[1] == 2)
            assert(copied ~= account.trackedRules.acceptance.markerConditions
                and copied.include ~= account.trackedRules.acceptance.markerConditions.include)
        end)
    end)
    Run("Turn Off cleans all profiles/backups and preserves built-in AC positions", function()
        WithSyntheticProfiles(function(account, character, other)
            for _, profile in ipairs({ account, character, other }) do
                profile.trackedRules = {
                    acceptance = { markerConditions = { include = { 1 }, exclude = {} } },
                    customMarker = { displayName = "Marker", patterns = {},
                        markerConditions = { include = { 2 }, exclude = {} } },
                    unrelated = { displayName = "Keep", patterns = { "keep" } },
                }
                for _, context in pairs(profile.autoCategoryOrder.contexts) do
                    context.display = { "ic:acceptance", "ic:customMarker", "ic:unrelated" }
                    context.matching = { "ic:acceptance", "ic:customMarker", "ic:unrelated" }
                    context.displayPositions = { ["ic:acceptance"] = 1, ["ic:customMarker"] = 2 }
                end
            end
            character.accountWideListBackup = {
                formatVersion = 1, trackedRules = this.CopySavedValue(other.trackedRules),
                trackedItems = {}, autoCategoryOrder = this.CopySavedValue(other.autoCategoryOrder),
            }
            local keep = this.CopySavedValue(other.trackedRules.unrelated)
            this.FCOItemSaver.TurnOff()
            for _, profile in ipairs({ account, character, other, character.accountWideListBackup }) do
                assert(profile.trackedRules.acceptance == nil and profile.trackedRules.customMarker == nil)
                assert(this.SavedValuesEqual(keep, profile.trackedRules.unrelated))
                for _, context in pairs(profile.autoCategoryOrder.contexts) do
                    assert(table.concat(context.display, ",") == "ic:acceptance,ic:unrelated")
                    assert(table.concat(context.matching, ",") == "ic:acceptance,ic:unrelated")
                    assert(context.displayPositions["ic:acceptance"] == 1
                        and context.displayPositions["ic:customMarker"] == nil)
                end
            end
            assert(account.fcoIntegrationState == "off")
        end)
    end)
    Collect(results, "Acceptance editor: ", 2, function()
        return WithSyntheticProfiles(function() return this.RunGroupMarkerAcceptanceTests() end)
    end)
    Collect(results, "Acceptance F16: ", 5, function() return this.RunTrackerAcceptanceTests() end)
    Collect(results, "Acceptance evidence: ", 3, function() return this.DiagnosticLog.RunAcceptanceTests() end)
    return results
end

function this.AppendFeatureAcceptanceResults(results, passed)
    local acceptance = this.RunFeatureAcceptanceTests()
    for _, result in ipairs(acceptance) do
        results[#results + 1] = result
        if result:sub(1, 5) == "PASS " then passed = passed + 1 end
    end
    return passed
end
