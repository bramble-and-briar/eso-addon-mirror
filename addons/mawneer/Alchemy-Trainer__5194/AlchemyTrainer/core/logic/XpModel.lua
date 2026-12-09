-- XP-per-craft samples, kept account-wide in SavedVariables. Pure Lua.
--
-- Everything is stored as *base* XP, before inspiration bonuses: a sample is the XP one craft
-- gave divided by the bonus of the character that made it, so samples from characters with
-- different bonuses (ESO Plus, Orc, champion points) can be shared. Get returns base XP times the
-- current character's bonus (boostFn, read from the game by core/Bonus.lua).
--
-- Keys are chosen by the addon (AlchemyTrainer: the solvent; ProvisioningTrainer: the dish's level).
-- Built-in values (XpDefaults.lua) are base XP from published tables; a sample measured on the
-- account always wins over them.

local NS = TrainerCore_Target
NS.XpModel = NS.XpModel or {}
local XpModel = NS.XpModel

local MAX_WEIGHT = 20 -- older samples fade once a key has this many
local STORE_VERSION = 2 -- 2: samples are base XP (version 1 stored XP with bonuses included)

-- The game pays XP only up to the top rank, so the batch that reaches it gives less per craft than
-- the solvent or dish is worth (seen in game: 17,984 instead of 20,000). A sample whose rank after
-- the craft is the top rank is therefore not a measurement. Crafting lines all stop at 50.
XpModel.TOP_RANK = 50

-- store: the SavedVariables table to keep samples in (created if missing).
-- defaults: optional built-in base values { [key] = xp } (XpDefaults.lua).
-- boostFn: optional function returning the current character's bonus multiplier (1 = none).
function XpModel.New(store, defaults, boostFn)
    store.samples = store.samples or {}
    if (store.version or 1) < STORE_VERSION then
        store.samples = {} -- old samples mixed bonuses in; they cannot be converted
        store.version = STORE_VERSION
    end
    for key, s in pairs(store.samples) do
        if s.rank and s.rank >= XpModel.TOP_RANK then store.samples[key] = nil end -- cut short by the cap
    end
    return setmetatable({ store = store, defaults = defaults or {}, boostFn = boostFn }, { __index = XpModel })
end

-- The current character's bonus multiplier.
function XpModel:Boost()
    local b = self.boostFn and self.boostFn() or 1
    return (b and b > 0) and b or 1
end

-- Records the XP one craft gave, as observed in game (bonus included). `info` fields are kept
-- on the sample (rank, predicted).
function XpModel:Record(key, observedXp, info)
    if not key or not observedXp or observedXp <= 0 then return end
    if info and info.rank and info.rank >= XpModel.TOP_RANK then return end -- cut short by the cap
    local base = observedXp / self:Boost()
    local s = self.store.samples[key]
    if not s then
        s = { xp = base, n = 0 }
        self.store.samples[key] = s
    end
    local weight = math.min(s.n, MAX_WEIGHT)
    s.xp = (s.xp * weight + base) / (weight + 1)
    s.n = s.n + 1
    s.last = base
    if info then
        for k, v in pairs(info) do s[k] = v end
    end
end

local function scaled(base, boost) return math.floor(base * boost + 0.5) end

-- XP per craft for the current character, and the record behind it, or nil. record.base is the
-- base XP; record.builtIn is set for a value from the built-in table.
function XpModel:Get(key)
    local boost = self:Boost()
    local s = self.store.samples[key]
    if s and s.n > 0 then
        return scaled(s.xp, boost), setmetatable({ base = s.xp, boost = boost }, { __index = s })
    end
    local d = self.defaults[key]
    if d then return scaled(d, boost), { xp = d, base = d, boost = boost, n = 0, builtIn = true } end
    return nil
end

-- Only what was measured on this account (ignores built-in values), for the current character.
function XpModel:GetMeasured(key)
    local s = self.store.samples[key]
    if s and s.n > 0 then return scaled(s.xp, self:Boost()), s end
    return nil
end

-- How measurements compare with the built-in table: median of measured base / built-in over the
-- keys that have both, and how many. About 1 when the tables and the detected bonus are right; an
-- unreadable bonus (an event) or a wrong table shows here. nil when nothing can be compared.
function XpModel:Calibration()
    local ratios = {}
    for key, s in pairs(self.store.samples) do
        local d = self.defaults[key]
        if d and d > 0 and s.n > 0 and s.xp > 0 then ratios[#ratios + 1] = s.xp / d end
    end
    if #ratios == 0 then return nil, 0 end
    table.sort(ratios)
    local mid = math.floor((#ratios + 1) / 2)
    local median = (#ratios % 2 == 1) and ratios[mid] or (ratios[mid] + ratios[mid + 1]) / 2
    return median, #ratios
end

-- "measured" or "built-in" for a known key; the planner treats both as firm, unlike "estimate".
function XpModel.SourceOf(record)
    return (record and record.builtIn) and "built-in" or "measured"
end

function XpModel:Forget(key)
    if key then
        self.store.samples[key] = nil
    else
        self.store.samples = {}
    end
end

-- Every key with a value, measured or built-in.
function XpModel:Keys()
    local keys, seen = {}, {}
    for k in pairs(self.store.samples) do keys[#keys + 1] = k seen[k] = true end
    for k in pairs(self.defaults) do if not seen[k] then keys[#keys + 1] = k end end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    return keys
end
