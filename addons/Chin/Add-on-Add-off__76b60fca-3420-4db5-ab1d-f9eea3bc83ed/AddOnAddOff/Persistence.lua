local A = AddOnAddOff
local S = {}
A.Persistence = S
function S.Open(inventory)
    local defaults = { schema = 1, scope = "account", characters = {}, runtime = {}, archives = {} }
    local account = ZO_SavedVars:NewAccountWide("AddOnAddOffSavedVariables", 1, nil, defaults, GetWorldName())
    assert(account.schema == 1, "Unsupported saved settings schema")
    account.config = account.config or A.Profiles.New(inventory)
    local function migrate(config)
        if config.profiles and not config.profiles.PvE then
            local from = config.profiles.Trials or config.profiles.Dungeons or config.profiles.World
            config.profiles.PvE = A.Copy(from)
            config.revision = (config.revision or 1) + 1
        end
        for zone, profile in pairs(config.zoneOverrides or {}) do
            if profile == "Dungeons" or profile == "Trials" then config.zoneOverrides[zone] = "PvE" end
        end
        if config.profiles then config.profiles.Dungeons, config.profiles.Trials = nil, nil end
        config.contentProfiles, config.protected, config.extraEdges, config.automateLibraries, config.pruneLibraries = nil, nil, nil, nil, nil
        for _, profile in pairs(config.profiles or {}) do
            profile.addons = profile.addons or {}
            for name, node in pairs(inventory.byName) do
                if not node.library and name:find("^Lib%u") and profile.addons[name] == nil then
                    profile.addons[name] = true
                end
            end
        end
        for _, profile in pairs(config.profiles or {}) do
            for name in pairs(profile.addons or {}) do
                local node = inventory.byName[name]
                if node and node.library then profile.addons[name] = nil end
            end
        end
    end
    migrate(account.config)
    for _, config in pairs(account.characters) do migrate(config) end
    for _, archive in ipairs(account.archives) do if archive.config then migrate(archive.config) end end
    account.metrics, account.pauseLifted = nil, nil
    account.loadingArt = account.loadingArt or {}
    local characterId = tostring(GetCurrentCharacterId())
    account.runtime[characterId] = account.runtime[characterId] or { phase = "idle" }
    for _, runtime in pairs(account.runtime) do
        runtime.log, runtime.logCursor, runtime.failure, runtime.pending, runtime.errors = nil, nil, nil, nil, nil
        runtime.detected, runtime.desired, runtime.lastApplied, runtime.contentKind, runtime.lastReloadAt = nil, nil, nil, nil, nil
        runtime.experiment, runtime.experimentArchive, runtime.chatKeep, runtime.attempts = nil, nil, nil, nil
        runtime.cover = nil
    end
    local store = { account = account, characterId = characterId, runtime = account.runtime[characterId] }
    function store:Config()
        if self.account.scope == "character" then
            self.account.characters[self.characterId] = self.account.characters[self.characterId] or A.Copy(self.account.config)
            return self.account.characters[self.characterId]
        end
        return self.account.config
    end
    function store:SetScope(scope)
        assert(scope == "account" or scope == "character", "Invalid scope")
        self.account.scope = scope
        return self:Config()
    end
    return store
end
