local A = AddOnAddOff
local M = {}
M.__index = M
A.MatrixModel = M
function M.New(inventory, config)
    return setmetatable({ inventory = inventory, config = config, search = "",
        column = 1, selection = 1, offset = 0, rows = {}, plans = {} }, M)
end
local function clean(text)
    return string.lower((text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end
function M:Rebuild()
    self.rows, self.plans = {}, {}
    for _, profileName in ipairs(A.profiles) do
        self.plans[profileName] = A.Resolver.Resolve(self.inventory, self.config.profiles[profileName].addons)
    end
    local query = clean(self.search)
    for _, name in ipairs(self.inventory.order) do
        local node = self.inventory.byName[name]
        local matches = query == "" or clean(node.title):find(query, 1, true) or clean(name):find(query, 1, true)
        if matches and not node.library then self.rows[#self.rows + 1] = name end
    end
    table.sort(self.rows, function(a, b)
        local x, y = self.inventory.byName[a], self.inventory.byName[b]
        local xn, yn = clean(x.title), clean(y.title)
        if xn == yn then return a < b end
        return xn < yn
    end)
    self.selection = math.max(1, math.min(self.selection, #self.rows))
    self.offset = math.max(0, math.min(self.offset, math.max(0, #self.rows - 10)))
end
function M:Move(delta)
    self.selection = math.max(1, math.min(self.selection + delta, #self.rows))
    if self.selection <= self.offset then self.offset = self.selection - 1 end
    if self.selection > self.offset + 10 then self.offset = self.selection - 10 end
end
function M:Column(delta) self.column = (self.column - 1 + delta) % #A.profiles + 1 end
function M:Toggle()
    local name = self.rows[self.selection]
    if not name or name == A.name then return end
    local profileName = A.profiles[self.column]
    A.Profiles.Set(self.config, profileName, name, not self.config.profiles[profileName].addons[name])
    self:Rebuild()
end
function M:Bulk(value)
    local profileName = A.profiles[self.column]
    for _, name in ipairs(self.rows) do
        if name ~= A.name then A.Profiles.Set(self.config, profileName, name, value) end
    end
    self:Rebuild()
end
function M:Cell(name, column)
    return self.plans[A.profiles[column]].enabled[name] and "On" or "Off"
end
function M:Reason(name)
    if not name then return "No matches" end
    if name == A.name then return "Always on" end
    local plan = self.plans[A.profiles[self.column]]
    for _, error in ipairs(plan.errors) do
        if error.consumer == name or error.name == name then return "Dependency issue" end
    end
    local consumers = A.Keys(plan.reasons[name] or {})
    if #consumers > 0 then return "Required: " .. table.concat(consumers, ", ") end
    return ""
end
