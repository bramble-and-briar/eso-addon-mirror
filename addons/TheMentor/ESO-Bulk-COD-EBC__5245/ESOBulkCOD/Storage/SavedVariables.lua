local EBC = ESOBulkCOD

-- Account and world are explicit keys; package/transaction character ownership
-- will be recorded by those engines. Do not initialize before ADD_ON_LOADED.
function EBC.OpenStorage(root, account, world)
    if type(account) ~= "string" or account == "" or type(world) ~= "string" or world == "" then
        return nil, "IDENTITY_UNAVAILABLE"
    end
    local ok, state = EBC.ValidateRoot(root)
    if not ok then return nil, state end
    if state == "FRESH" then
        root.schemaVersion = EBC.schemaVersion
        root.accounts = {}
    end
    local accountData = root.accounts[account]
    if accountData ~= nil and type(accountData) ~= "table" then return nil, "INVALID_ACCOUNT" end
    local scope = accountData and accountData[world]
    if scope ~= nil then
        if not EBC.ValidateScope(scope) then return nil, "INVALID_SCOPE" end
        return scope
    end
    scope = EBC.NewScope()
    if accountData == nil then
        accountData = {}
        root.accounts[account] = accountData
    end
    accountData[world] = scope
    return scope
end
