-- AlchemySurveyRerollerNodeUtils.lua: what a compass pin's words say about its node (no side effects)
--
-- A node a survey report spawns carries a prefix the plain node lacks: "Lush Columbine", "Rich Rubedite Ore",
-- "Pristine Ruby Ash Wood", "Protean Runestone" (field logs, dev sandbox 3: each of the four read next to its plain
-- name). So the name alone says whether a node is a survey's.
local NodeUtils = {}

local PREFIXES = { "rich ", "lush ", "pristine ", "protean " }

-- the plants an alchemy survey has shown (field logs: these nine), in the order the settings list them
NodeUtils.FLOWERS = { "Blessed Thistle", "Bugloss", "Columbine", "Corn Flower", "Dragonthorn", "Lady's Smock", "Mountain Flower", "Nightshade", "Wormwood" }
local REAGENTS = {
    "Blessed Thistle", "Blue Entoloma", "Bugloss", "Columbine", "Corn Flower", "Crimson Nirnroot", "Dragonthorn", "Emetic Russula", "Imp Stool",
    "Lady's Smock", "Luminous Russula", "Mountain Flower", "Namira's Rot", "Nightshade", "Nirnroot", "Stinkhorn", "Violet Coprinus",
    "Water Hyacinth", "White Cap", "Wormwood",
}
local reagent, display = {}, {}
for _, name in ipairs(REAGENTS) do reagent[string.lower(name)] = true; display[string.lower(name)] = name end

---The node a compass pin's words stand for.
---@param desc string|nil "Lush Columbine"
---@return string|nil key lower case, survey prefix dropped ("columbine"); nil for no words
---@return boolean rich the words carried a survey prefix
function NodeUtils.Parse(desc)
    if type(desc) ~= "string" or desc == "" then return nil, false end
    local s = string.lower(desc)
    for _, p in ipairs(PREFIXES) do
        if s:sub(1, #p) == p and #s > #p then
            local key = s:sub(#p + 1)
            if not display[key] then display[key] = desc:sub(#p + 1) end
            return key, true
        end
    end
    if not display[s] then display[s] = desc end
    return s, false
end

---@param name string a name as the game writes it ("Columbine")
---@return string key
function NodeUtils.Key(name)
    return string.lower(name)
end

---@param key string
---@return string name as the game writes it ("Columbine")
function NodeUtils.Display(key)
    return display[key] or key
end

---@param key string
---@return boolean
function NodeUtils.IsReagent(key)
    return reagent[key] == true
end

AlchemySurveyReroller.NodeUtils = NodeUtils
