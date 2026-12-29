local OSF = OutfitStylesFavoritesPlus

-- Favorites.lua
-- Persistent storage of favorited style IDs, custom tag groupings, and
-- selectable account-independent profiles.
-- styleKey = collectibleData:GetId()  (integer, account-wide stable)
--
-- SavedVars schema (v1.3.0, auto-migrates v1.1.3 / v1.2.0 account-bound data):
--   OutfitStylesFavoritesPlus_SavedVars.Profiles[profileName] = {
--       favorites = { [styleKey] = true },
--       tags      = { "Tag A", "Tag B", ... },
--       styleTags = { [styleKey] = { ["Tag A"] = true } },
--   }
--   OutfitStylesFavoritesPlus_SavedVars.ProfileOrder = { "Profile 1", ... }
--   accountVars.activeProfile = "Profile 1"  (per-account active selection)

local ACCOUNT_DEFAULTS = {
    activeProfile = nil,
    migratedToProfiles = false,
}

OSF.TAG_FILTER_UNTAGGED = "__OSFP_UNTAGGED__"
OSF.DEFAULT_PROFILE_KEY = "__OSFP_DEFAULT_PROFILE__"

local BUILTIN_TAG_STRINGS = {
    ["__OSFP_PRESET_VFX__"]      = SI_OSFP_PRESET_TAG_VFX,
    ["__OSFP_PRESET_MEME__"]     = SI_OSFP_PRESET_TAG_MEME,
    ["__OSFP_PRESET_SHEATHED__"] = SI_OSFP_PRESET_TAG_HIDDEN_SHEATHED,
}

function OSF:GetDefaultProfileName()
    local name = GetString(SI_OSFP_DEFAULT_PROFILE_NAME)
    return (name ~= "" and name) or "Default Profile"
end

function OSF:GetProfileDisplayName(profileKey)
    if profileKey == OSF.DEFAULT_PROFILE_KEY then
        return self:GetDefaultProfileName()
    end
    return tostring(profileKey or "")
end

function OSF:GetTagDisplayName(tagKey)
    local strId = BUILTIN_TAG_STRINGS[tagKey]
    if strId then
        return GetString(strId)
    end
    return tostring(tagKey or "")
end

local function TrimName(name)
    if type(name) ~= "string" then return "" end
    return (name:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function EnsureProfileSchema(profile)
    if type(profile) ~= "table" then
        profile = {}
    end
    profile.favorites = type(profile.favorites) == "table" and profile.favorites or {}
    profile.tags = type(profile.tags) == "table" and profile.tags or {}
    profile.styleTags = type(profile.styleTags) == "table" and profile.styleTags or {}
    return profile
end

local LEGACY_TAG_KEY_MAP = {
    ["__OSF_PRESET_VFX__"]      = "__OSFP_PRESET_VFX__",
    ["__OSF_PRESET_MEME__"]     = "__OSFP_PRESET_MEME__",
    ["__OSF_PRESET_SHEATHED__"] = "__OSFP_PRESET_SHEATHED__",
}

local function NormalizeTagKey(tagKey)
    return LEGACY_TAG_KEY_MAP[tagKey] or tagKey
end

local function NormalizeProfileKey(profileKey)
    if profileKey == "__OSF_DEFAULT_PROFILE__" then
        return OSF.DEFAULT_PROFILE_KEY
    end
    return profileKey
end

local function DeepCopyProfile(src)
    local dst = { favorites = {}, tags = {}, styleTags = {} }
    if type(src) ~= "table" then return dst end

    if type(src.favorites) == "table" then
        for styleKey, v in pairs(src.favorites) do
            if v == true then
                dst.favorites[styleKey] = true
            end
        end
    end

    local seenTags = {}
    if type(src.tags) == "table" then
        for _, rawTag in ipairs(src.tags) do
            local tagName = NormalizeTagKey(rawTag)
            if not seenTags[tagName] then
                seenTags[tagName] = true
                table.insert(dst.tags, tagName)
            end
        end
    end

    if type(src.styleTags) == "table" then
        for styleKey, tagMap in pairs(src.styleTags) do
            if type(tagMap) == "table" then
                local copyMap = {}
                for rawTag, assigned in pairs(tagMap) do
                    if assigned then
                        copyMap[NormalizeTagKey(rawTag)] = true
                    end
                end
                if next(copyMap) ~= nil then
                    dst.styleTags[styleKey] = copyMap
                end
            end
        end
    end

    return dst
end

local function SyncProfileOrder(profiles, order)
    local seen = {}
    -- Remove stale entries not present in profiles.
    for i = #order, 1, -1 do
        local name = order[i]
        if type(profiles[name]) ~= "table" or seen[name] then
            table.remove(order, i)
        else
            seen[name] = true
        end
    end
    -- Append any newly imported/pasted profiles not yet in order.
    local extra = {}
    for name, data in pairs(profiles) do
        if type(name) == "string" and type(data) == "table" and not seen[name] then
            table.insert(extra, name)
        end
    end
    table.sort(extra)
    for _, name in ipairs(extra) do
        table.insert(order, name)
    end
end

local function PickUniqueProfileName(profiles, preferredName)
    if not profiles[preferredName] then
        return preferredName
    end
    local displayName = GetDisplayName and GetDisplayName() or ""
    if displayName ~= "" and not profiles[displayName] then
        return displayName
    end
    local idx = 2
    while profiles[preferredName .. " (" .. idx .. ")"] do
        idx = idx + 1
    end
    return preferredName .. " (" .. idx .. ")"
end

function OSF:InitializeSavedVars()
    -- Per-account storage only tracks which profile this account currently loads.
    self.accountVars = ZO_SavedVars:NewAccountWide("OutfitStylesFavoritesPlus_SavedVars", 1, nil, ACCOUNT_DEFAULTS, GetWorldName())

    -- Shared, account-independent profile store at root of OutfitStylesFavoritesPlus_SavedVars
    -- (already initialized by ESO / ZO_SavedVars:NewAccountWide above).
    local root = OutfitStylesFavoritesPlus_SavedVars
    root.Profiles = type(root.Profiles) == "table" and root.Profiles or {}
    root.ProfileOrder = type(root.ProfileOrder) == "table" and root.ProfileOrder or {}

    self.profiles = root.Profiles
    self.profileOrder = root.ProfileOrder

    -- Normalize any legacy __OSF_* profile/tag keys if a user manually renamed their old SavedVariables file.
    if type(self.profiles["__OSF_DEFAULT_PROFILE__"]) == "table" and type(self.profiles[OSF.DEFAULT_PROFILE_KEY]) ~= "table" then
        self.profiles[OSF.DEFAULT_PROFILE_KEY] = DeepCopyProfile(self.profiles["__OSF_DEFAULT_PROFILE__"])
        self.profiles["__OSF_DEFAULT_PROFILE__"] = nil
        if self.accountVars.activeProfile == "__OSF_DEFAULT_PROFILE__" then
            self.accountVars.activeProfile = OSF.DEFAULT_PROFILE_KEY
        end
    end

    SyncProfileOrder(self.profiles, self.profileOrder)

    -- One-time migration from legacy account-bound data or original OutfitStylesFavorites_SavedVars (read-only).
    if not self.accountVars.migratedToProfiles then
        local hasLegacyFavs = type(self.accountVars.favorites) == "table" and next(self.accountVars.favorites) ~= nil
        local hasLegacyTags = type(self.accountVars.tags) == "table" and #self.accountVars.tags > 0
        if hasLegacyFavs or hasLegacyTags then
            local targetKey = not self.profiles[OSF.DEFAULT_PROFILE_KEY]
                and OSF.DEFAULT_PROFILE_KEY
                or PickUniqueProfileName(self.profiles, self:GetDefaultProfileName())
            self.profiles[targetKey] = DeepCopyProfile(self.accountVars)
            table.insert(self.profileOrder, targetKey)
            self.accountVars.activeProfile = targetKey
            self.accountVars.favorites = nil
            self.accountVars.tags = nil
            self.accountVars.styleTags = nil
        elseif type(_G["OutfitStylesFavorites_SavedVars"]) == "table" then
            -- If original OutfitStylesFavorites is loaded alongside on first run,
            -- perform a safe read-only one-way import (supports both v1.1.3 and v1.3.0 formats).
            local origRoot = _G["OutfitStylesFavorites_SavedVars"]
            local importedAny = false

            if type(origRoot.Profiles) == "table" then
                local order = type(origRoot.ProfileOrder) == "table" and origRoot.ProfileOrder or nil
                local seen = {}
                local function ImportOneProfile(rawKey, rawProfile)
                    if type(rawProfile) ~= "table" then return end
                    local targetKey = NormalizeProfileKey(rawKey)
                    if not self.profiles[targetKey] then
                        self.profiles[targetKey] = DeepCopyProfile(rawProfile)
                        table.insert(self.profileOrder, targetKey)
                        importedAny = true
                    end
                end
                if order then
                    for _, k in ipairs(order) do
                        seen[k] = true
                        ImportOneProfile(k, origRoot.Profiles[k])
                    end
                end
                for k, p in pairs(origRoot.Profiles) do
                    if not seen[k] then
                        ImportOneProfile(k, p)
                    end
                end
                if importedAny and self.profiles[OSF.DEFAULT_PROFILE_KEY] then
                    self.accountVars.activeProfile = OSF.DEFAULT_PROFILE_KEY
                end
            end

            if not importedAny then
                local world = GetWorldName and GetWorldName() or nil
                local disp = GetDisplayName and GetDisplayName() or nil
                local origWorld = world and origRoot[world]
                local origAcct = type(origWorld) == "table" and disp and origWorld[disp]
                local origData = type(origAcct) == "table" and origAcct["$AccountWide"]
                if type(origData) == "table" and type(origData.favorites) == "table" and next(origData.favorites) ~= nil then
                    local targetKey = not self.profiles[OSF.DEFAULT_PROFILE_KEY]
                        and OSF.DEFAULT_PROFILE_KEY
                        or PickUniqueProfileName(self.profiles, self:GetDefaultProfileName())
                    self.profiles[targetKey] = DeepCopyProfile(origData)
                    table.insert(self.profileOrder, targetKey)
                    self.accountVars.activeProfile = targetKey
                end
            end
        end
        self.accountVars.migratedToProfiles = true
    end

    -- Ensure at least one profile always exists (Default Profile initialized from built-in preset).
    if #self.profileOrder == 0 then
        self.profiles[OSF.DEFAULT_PROFILE_KEY] = DeepCopyProfile(OSF.DEFAULT_PRESET)
        table.insert(self.profileOrder, OSF.DEFAULT_PROFILE_KEY)
    end

    -- Activate this account's remembered profile (or fall back to the first available).
    local activeName = self.accountVars.activeProfile
    if not activeName or type(self.profiles[activeName]) ~= "table" then
        activeName = self.profileOrder[1]
        self.accountVars.activeProfile = activeName
    end

    self.activeProfileName = activeName
    self.profiles[activeName] = EnsureProfileSchema(self.profiles[activeName])
    self.savedVars = self.profiles[activeName]
    self:CleanupEmptyTags(self.savedVars)
end

-- Removes any tag from profile.tags that has zero favorited styles assigned.
function OSF:CleanupEmptyTags(profile)
    local target = profile or self.savedVars
    if not target or type(target.tags) ~= "table" or #target.tags == 0 then
        return false
    end

    local usedTags = {}
    local favorites = target.favorites
    local styleTags = target.styleTags
    if type(favorites) == "table" and type(styleTags) == "table" then
        for styleKey, tagMap in pairs(styleTags) do
            if favorites[styleKey] == true and type(tagMap) == "table" then
                for tagName, assigned in pairs(tagMap) do
                    if assigned then
                        usedTags[tagName] = true
                    end
                end
            else
                -- Prune orphaned styleTags entries for styles no longer favorited.
                styleTags[styleKey] = nil
            end
        end
    end

    local removedAny = false
    for i = #target.tags, 1, -1 do
        local tagName = target.tags[i]
        if not usedTags[tagName] then
            table.remove(target.tags, i)
            removedAny = true
            if target == self.savedVars and self.selectedTag == tagName then
                self.selectedTag = nil
            end
        end
    end

    return removedAny
end

---------------------------------------------------------------------------
-- Profiles (account-independent, selectable)
---------------------------------------------------------------------------

function OSF:GetActiveProfileName()
    return self.activeProfileName or ""
end

function OSF:GetAllProfileNames()
    return self.profileOrder or {}
end

function OSF:ProfileExists(profileName)
    return profileName ~= nil and self.profiles ~= nil and type(self.profiles[profileName]) == "table"
end

function OSF:GetProfileFavoriteCount(profileName)
    local profile = self.profiles and self.profiles[profileName]
    if not profile or type(profile.favorites) ~= "table" then return 0 end
    local count = 0
    for _, v in pairs(profile.favorites) do
        if v == true then count = count + 1 end
    end
    return count
end

function OSF:SwitchProfile(profileName)
    if not self:ProfileExists(profileName) then return false end
    if self.activeProfileName == profileName then return true end

    self.activeProfileName = profileName
    self.accountVars.activeProfile = profileName
    self.profiles[profileName] = EnsureProfileSchema(self.profiles[profileName])
    self.savedVars = self.profiles[profileName]
    self:CleanupEmptyTags(self.savedVars)

    -- Reset tag filter & batch selection when switching to a different profile.
    self.selectedTag = nil
    if self.ClearBatchSelection and self.batchMode then
        self:ClearBatchSelection()
    end

    self:RefreshAll()
    return true
end

function OSF:CreateProfile(rawName, switchToNew)
    if not self.profiles then return nil, false end
    local name = TrimName(rawName)
    if name == "" or self:ProfileExists(name) then
        return nil, false
    end

    self.profiles[name] = EnsureProfileSchema({})
    table.insert(self.profileOrder, name)

    if switchToNew ~= false then
        self:SwitchProfile(name)
    else
        self:RefreshAll()
    end
    return name, true
end

function OSF:DuplicateCurrentProfile(rawName)
    if not self.profiles or not self.savedVars then return nil, false end
    local name = TrimName(rawName)
    if name == "" or self:ProfileExists(name) then
        return nil, false
    end

    self.profiles[name] = DeepCopyProfile(self.savedVars)
    table.insert(self.profileOrder, name)
    self:SwitchProfile(name)
    return name, true
end

function OSF:RenameProfile(oldName, rawNewName)
    if not self:ProfileExists(oldName) then return false end
    local newName = TrimName(rawNewName)
    if newName == "" or newName == oldName or self:ProfileExists(newName) then
        return false
    end

    self.profiles[newName] = self.profiles[oldName]
    self.profiles[oldName] = nil

    for i, name in ipairs(self.profileOrder) do
        if name == oldName then
            self.profileOrder[i] = newName
            break
        end
    end

    if self.activeProfileName == oldName then
        self.activeProfileName = newName
        self.accountVars.activeProfile = newName
        self.savedVars = self.profiles[newName]
    end

    self:RefreshAll()
    return true
end

function OSF:DeleteProfile(profileName)
    if not self:ProfileExists(profileName) then return false end
    -- Always keep at least one profile.
    if #self.profileOrder <= 1 then return false end

    self.profiles[profileName] = nil
    for i = #self.profileOrder, 1, -1 do
        if self.profileOrder[i] == profileName then
            table.remove(self.profileOrder, i)
            break
        end
    end

    if self.activeProfileName == profileName then
        self:SwitchProfile(self.profileOrder[1])
    else
        self:RefreshAll()
    end
    return true
end

-- Saves a deep copy of the currently active profile into the user's Default Profile.
function OSF:SaveCurrentToDefaultProfile()
    if not self.profiles or not self.savedVars then return false end

    local defaultKey = OSF.DEFAULT_PROFILE_KEY
    if self.activeProfileName == defaultKey then
        return true
    end

    local existed = self:ProfileExists(defaultKey)
    self.profiles[defaultKey] = DeepCopyProfile(self.savedVars)

    if not existed then
        table.insert(self.profileOrder, 1, defaultKey)
    end

    self:RefreshAll()
    return true
end

-- Overwrites Default Profile with the read-only built-in preset (OSF.DEFAULT_PRESET)
-- and loads Default Profile, without affecting any other custom profiles.
function OSF:RestoreBuiltinPreset()
    if not self.profiles then return false end

    local defaultKey = OSF.DEFAULT_PROFILE_KEY
    local existed = self:ProfileExists(defaultKey)
    self.profiles[defaultKey] = DeepCopyProfile(OSF.DEFAULT_PRESET)

    if not existed then
        table.insert(self.profileOrder, 1, defaultKey)
    end

    self.activeProfileName = defaultKey
    self.accountVars.activeProfile = defaultKey
    self.savedVars = self.profiles[defaultKey]

    self.selectedTag = nil
    if self.ClearBatchSelection and self.batchMode then
        self:ClearBatchSelection()
    end

    self:RefreshAll()
    return true
end

---------------------------------------------------------------------------
-- Favorites
---------------------------------------------------------------------------

function OSF:IsFavorite(styleKey)
    if not self.savedVars or not styleKey then return false end
    return self.savedVars.favorites[styleKey] == true
end

function OSF:AddFavorite(styleKey, suppressRefresh)
    if not self.savedVars or not styleKey then return end
    self.savedVars.favorites[styleKey] = true
    if not suppressRefresh then
        self:RefreshAll()
    end
end

function OSF:RemoveFavorite(styleKey, suppressRefresh)
    if not self.savedVars or not styleKey then return end
    self.savedVars.favorites[styleKey] = nil
    self.savedVars.styleTags[styleKey] = nil
    if not suppressRefresh then
        self:CleanupEmptyTags()
        self:RefreshAll()
    end
end

---------------------------------------------------------------------------
-- Tag definitions
---------------------------------------------------------------------------

function OSF:GetAllTags()
    if not self.savedVars then return {} end
    return self.savedVars.tags
end

function OSF:FindTagKey(tagNameOrKey)
    if not self.savedVars or not tagNameOrKey then return nil end
    for _, existing in ipairs(self.savedVars.tags) do
        if existing == tagNameOrKey or self:GetTagDisplayName(existing) == tagNameOrKey then
            return existing
        end
    end
    return nil
end

function OSF:TagExists(tagName)
    return self:FindTagKey(tagName) ~= nil
end

-- Creates a new custom tag. Returns (tagKey, createdNew).
function OSF:CreateTag(rawName, suppressRefresh)
    if not self.savedVars then return nil, false end
    local tagName = TrimName(rawName)
    if tagName == "" or tagName == OSF.TAG_FILTER_UNTAGGED then
        return nil, false
    end

    local existingKey = self:FindTagKey(tagName)
    if existingKey then
        return existingKey, false
    end

    table.insert(self.savedVars.tags, tagName)
    if not suppressRefresh then
        self:RefreshAll()
    end
    return tagName, true
end

function OSF:RenameTag(oldName, rawNewName)
    if not self.savedVars or not oldName then return false end
    local newName = TrimName(rawNewName)
    if newName == "" or newName == OSF.TAG_FILTER_UNTAGGED or newName == oldName then
        return false
    end
    if not self:TagExists(oldName) or self:TagExists(newName) then
        return false
    end

    for i, name in ipairs(self.savedVars.tags) do
        if name == oldName then
            self.savedVars.tags[i] = newName
            break
        end
    end

    for _, tagMap in pairs(self.savedVars.styleTags) do
        if tagMap[oldName] then
            tagMap[oldName] = nil
            tagMap[newName] = true
        end
    end

    if self.selectedTag == oldName then
        self.selectedTag = newName
    end

    self:RefreshAll()
    return true
end

function OSF:DeleteTag(tagName)
    if not self.savedVars or not tagName then return false end
    local removed = false
    for i = #self.savedVars.tags, 1, -1 do
        if self.savedVars.tags[i] == tagName then
            table.remove(self.savedVars.tags, i)
            removed = true
            break
        end
    end
    if not removed then return false end

    for styleKey, tagMap in pairs(self.savedVars.styleTags) do
        if tagMap[tagName] then
            tagMap[tagName] = nil
            if next(tagMap) == nil then
                self.savedVars.styleTags[styleKey] = nil
            end
        end
    end

    if self.selectedTag == tagName then
        self.selectedTag = nil
    end

    self:RefreshAll()
    return true
end

---------------------------------------------------------------------------
-- Style <-> Tag associations
---------------------------------------------------------------------------

function OSF:HasTag(styleKey, tagName)
    if not self.savedVars or not styleKey or not tagName then return false end
    local tagMap = self.savedVars.styleTags[styleKey]
    return tagMap ~= nil and tagMap[tagName] == true
end

function OSF:HasAnyTag(styleKey)
    if not self.savedVars or not styleKey then return false end
    local tagMap = self.savedVars.styleTags[styleKey]
    return tagMap ~= nil and next(tagMap) ~= nil
end

local EMPTY_TAGS = {}

-- Returns an ordered list of tag names assigned to styleKey (no allocation if untagged).
function OSF:GetTagsForStyle(styleKey)
    if not self.savedVars or not styleKey then return EMPTY_TAGS end
    local tagMap = self.savedVars.styleTags[styleKey]
    if not tagMap then return EMPTY_TAGS end

    local result = {}
    for _, tagName in ipairs(self.savedVars.tags) do
        if tagMap[tagName] then
            table.insert(result, tagName)
        end
    end
    return result
end

local function AssignNormalizedTag(self, styleKey, tagName)
    self.savedVars.favorites[styleKey] = true
    local tagMap = self.savedVars.styleTags[styleKey]
    if not tagMap then
        tagMap = {}
        self.savedVars.styleTags[styleKey] = tagMap
    end
    tagMap[tagName] = true
end

function OSF:AddTagToStyle(styleKey, rawTagName, suppressRefresh)
    if not self.savedVars or not styleKey then return false end
    local tagName = self:CreateTag(rawTagName, true)
    if not tagName then return false end

    -- Assigning a tag automatically marks the style as a favorite.
    AssignNormalizedTag(self, styleKey, tagName)

    if not suppressRefresh then
        self:RefreshAll()
    end
    return true
end

function OSF:RemoveTagFromStyle(styleKey, tagName, suppressRefresh)
    if not self.savedVars or not styleKey or not tagName then return end
    local tagMap = self.savedVars.styleTags[styleKey]
    if tagMap then
        tagMap[tagName] = nil
        if next(tagMap) == nil then
            self.savedVars.styleTags[styleKey] = nil
        end
    end
    if not suppressRefresh then
        self:CleanupEmptyTags()
        self:RefreshAll()
    end
end

function OSF:ToggleTagForStyle(styleKey, tagName)
    if self:HasTag(styleKey, tagName) then
        self:RemoveTagFromStyle(styleKey, tagName)
    else
        self:AddTagToStyle(styleKey, tagName)
    end
end

---------------------------------------------------------------------------
-- Batch operations (single refresh at the end)
---------------------------------------------------------------------------

function OSF:BatchAddFavorites(styleKeys)
    if not self.savedVars or not styleKeys then return end
    for _, styleKey in ipairs(styleKeys) do
        self.savedVars.favorites[styleKey] = true
    end
    self:RefreshAll()
end

function OSF:BatchRemoveFavorites(styleKeys)
    if not self.savedVars or not styleKeys then return end
    for _, styleKey in ipairs(styleKeys) do
        self.savedVars.favorites[styleKey] = nil
        self.savedVars.styleTags[styleKey] = nil
    end
    self:CleanupEmptyTags()
    self:RefreshAll()
end

function OSF:BatchAddTag(styleKeys, rawTagName)
    if not self.savedVars or not styleKeys then return false end
    local tagName = self:CreateTag(rawTagName, true)
    if not tagName then return false end

    for _, styleKey in ipairs(styleKeys) do
        AssignNormalizedTag(self, styleKey, tagName)
    end
    self:RefreshAll()
    return true
end

function OSF:BatchRemoveTag(styleKeys, tagName)
    if not self.savedVars or not styleKeys or not tagName then return end
    for _, styleKey in ipairs(styleKeys) do
        self:RemoveTagFromStyle(styleKey, tagName, true)
    end
    self:CleanupEmptyTags()
    self:RefreshAll()
end

---------------------------------------------------------------------------
-- Counts & UI Refresh
---------------------------------------------------------------------------

-- Single-pass O(F) count aggregation for the tag filter dropdown.
function OSF:ComputeTagCounts()
    local totalFavs = 0
    local untaggedFavs = 0
    local byTag = {}

    if not self.savedVars then
        return totalFavs, untaggedFavs, byTag
    end

    local styleTags = self.savedVars.styleTags
    for styleKey, isFav in pairs(self.savedVars.favorites) do
        if isFav == true then
            totalFavs = totalFavs + 1
            local tagMap = styleTags[styleKey]
            if not tagMap or next(tagMap) == nil then
                untaggedFavs = untaggedFavs + 1
            else
                for tagName, assigned in pairs(tagMap) do
                    if assigned then
                        byTag[tagName] = (byTag[tagName] or 0) + 1
                    end
                end
            end
        end
    end

    return totalFavs, untaggedFavs, byTag
end

function OSF:GetFavoriteCount()
    if not self.savedVars then return 0 end
    local count = 0
    for _, v in pairs(self.savedVars.favorites) do
        if v == true then count = count + 1 end
    end
    return count
end

function OSF:GetUntaggedFavoriteCount()
    if not self.savedVars then return 0 end
    local count = 0
    for styleKey, v in pairs(self.savedVars.favorites) do
        if v == true and not self:HasAnyTag(styleKey) then
            count = count + 1
        end
    end
    return count
end

function OSF:GetTagCount(tagName)
    if not self.savedVars or not tagName then return 0 end
    local count = 0
    for styleKey, tagMap in pairs(self.savedVars.styleTags) do
        if self.savedVars.favorites[styleKey] == true and tagMap[tagName] then
            count = count + 1
        end
    end
    return count
end

-- Trigger a grid rebuild when the favorites/tags set changes.
-- retainScrollPosition=true so the user stays at the same place in the list.
function OSF:RefreshPanel()
    local panel = ZO_OUTFIT_STYLES_PANEL_KEYBOARD
    if panel and panel.fragment:IsShowing() then
        panel:RefreshVisible(true)
    end
end

function OSF:RefreshAll()
    if self.RefreshProfileButton then
        self:RefreshProfileButton()
    end
    if self.RefreshTagDropdown then
        self:RefreshTagDropdown()
    end
    self:RefreshPanel()
    if self.RefreshBatchBar then
        self:RefreshBatchBar()
    end
end
