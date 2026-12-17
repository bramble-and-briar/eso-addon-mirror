-- PreviewAnywhere.lua: root namespace, chat replies, and the SafeCall wrapper.
-- First file in the manifest so every later file can use these.
PreviewAnywhere = {
    name = "PreviewAnywhere",
    displayName = "Preview Anywhere",
    version = "1.4.3",
    savedVarsName = "PreviewAnywhereSavedVars",
    savedVarsVersion = 3,
    state = {
        savedVars = {
            enabled = true,
            -- Give the inventory (and Better Character Overview's page in it) the vendor Buy tab's
            -- preview layout: piece right of the item tooltip, not behind it. /pva invframe toggles.
            inventoryFraming = true,
            -- Furnishing Vault lists grouped by furniture category (/pva vault on|off), with
            -- "Category - Subcategory" headers (/pva vault sub), optionally also in the regular bank
            -- and house banks (/pva vault everywhere).
            vaultCategories = true,
            vaultSubcategories = true,
            vaultEverywhere = false,
        },
    },
    diagnostics = {
        initialized = false,
        initErrors = {},
    },
}

local PA = PreviewAnywhere

---string.format that never throws: falls back to joining the arguments with spaces.
---@param fmt string
---@return string
local function Fmt(fmt, ...)
    local n = select("#", ...)
    if n == 0 then
        return tostring(fmt)
    end
    local ok, s = pcall(string.format, fmt, ...)
    if ok then
        return s
    end
    local parts = { tostring(fmt) }
    for i = 1, n do
        parts[#parts + 1] = tostring((select(i, ...)))
    end
    return table.concat(parts, " ")
end
PA.Fmt = Fmt

---User-facing chat line (command replies). Always shown.
function PA.Chat(line)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(Fmt("[%s] %s", PA.displayName, line))
    end
end

---Run fn under pcall, so an error in our code stays ours. Returns ok plus fn's results.
---@param label string names the call at its site
---@param fn function
function PA.SafeCall(label, fn, ...)
    return pcall(fn, ...)
end

---Wrap a hook body so an error in our code can never abort the game's own call chain
---(0.2.2/0.2.3: a nil-index inside a post-hook on OnTargetChanged aborted the bank scene's
---hide sequence and left the vault UI stuck).
---@param label string
---@param fn function
---@return function
function PA.Guard(label, fn)
    return function(...)
        pcall(fn, ...)
    end
end

---Post-hook that keeps the game's call secure. ZO_PostHook wraps the original in an addon
---closure, so every closure the original creates while running (e.g. the bank's slot-action
---callbacks) is born on an untrusted stack and later fails on protected calls such as
---PickupInventoryItem ("X does nothing in the bank", 0.2.4 log). SecurePostHook runs the
---original untouched and calls us afterwards.
---@param targetTable table
---@param functionName string
---@param hookFunction function
function PA.SecureHook(targetTable, functionName, hookFunction)
    if type(targetTable[functionName]) ~= "function" then
        table.insert(PA.diagnostics.initErrors, "hook target missing: " .. tostring(functionName))
        return false
    end
    if SecurePostHook then
        SecurePostHook(targetTable, functionName, hookFunction)
    else
        ZO_PostHook(targetTable, functionName, hookFunction)
    end
    return true
end

