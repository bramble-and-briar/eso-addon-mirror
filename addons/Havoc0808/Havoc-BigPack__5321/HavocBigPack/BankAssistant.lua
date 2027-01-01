-- Havoc BigPack: voluntary deposits to the personal bank only.
local A = HavocBigPack
local NAME = "HavocBigPackBankAssistant"
local EM = EVENT_MANAGER
local settings, generation = nil, 0
local active = false
local M = {}
A.BankAssistant = M

local function tr(de,en) return A.Locale.IsGerman() and de or en end
local function message(s) d("|cEFD08AHavocBank|r: "..s) end
local function eligible(id)
    return type(id)=="number" and id>=CURT_ITERATION_BEGIN and id<=CURT_ITERATION_END
        and CanCurrencyBeStoredInLocation(id,CURRENCY_LOCATION_BANK)
        and GetCurrencyPlayerStoredLocation(id)==CURRENCY_LOCATION_CHARACTER
end
function M.CurrencyTypes()
    local result={}
    for id=CURT_ITERATION_BEGIN,CURT_ITERATION_END do
        if eligible(id) then result[#result+1]=id end
    end
    return result
end
local function rule(id)
    return settings and settings.rules[tostring(id)]
end
function M.IsEnabled() return settings and settings.enabled==true end
function M.SetEnabled(value)
    if not settings then return end
    settings.enabled=value==true
    if not settings.enabled then generation=generation+1;active=false end
end
function M.GetKeep(id)
    local r=rule(id)
    return r and r.keep
end
function M.CurrencyEnabled(id)
    local r=rule(id)
    return r and r.enabled==true or false
end
local function validKeep(value)
    return type(value)=="number" and value>=0 and value<=2147483647 and value==math.floor(value)
end
function M.SetKeep(id,input)
    if not settings or not eligible(id) then return false end
    local value
    if type(input)=="string" and input:match("^%d+$") then value=tonumber(input)
    elseif type(input)=="number" then value=input end
    if not validKeep(value) then return false end
    local key=tostring(id)
    settings.rules[key]=settings.rules[key] or {enabled=false}
    settings.rules[key].keep=value
    return true
end
function M.SetCurrencyEnabled(id,value)
    if not eligible(id) then return false end
    local r=rule(id)
    if not r or not validKeep(r.keep) then return false end
    r.enabled=value==true
    return true
end
local function safe(token)
    return token==generation and active and M.IsEnabled() and IsBankOpen()
        and GetBankingBag()==BAG_BANK and GetInteractionType()==INTERACTION_BANK
end
local function abort()
    active=false
    generation=generation+1
end
local function run(token,ids,index)
    if not safe(token) then return end
    local id=ids[index]
    if not id then active=false;return end
    local r=rule(id)
    if eligible(id) and r and r.enabled==true and validKeep(r.keep) then
        local before=GetCurrencyAmount(id,CURRENCY_LOCATION_CHARACTER)
        local bankBefore=GetCurrencyAmount(id,CURRENCY_LOCATION_BANK)
        local permitted=GetMaxCurrencyTransfer(id,CURRENCY_LOCATION_CHARACTER,CURRENCY_LOCATION_BANK)
        if type(before)=="number" and type(bankBefore)=="number" and type(permitted)=="number" then
            local amount=math.floor(math.min(before-r.keep,permitted))
            if amount>0 and safe(token) then
                -- Recheck after each transfer. Never retry an unconfirmed transaction.
                local ok=pcall(TransferCurrency,id,amount,CURRENCY_LOCATION_CHARACTER,CURRENCY_LOCATION_BANK)
                if not ok then
                    message(tr("Einzahlung von ESO abgelehnt. Vorgang beendet.","Deposit rejected by ESO. Stopped."))
                    abort()
                    return
                end
                local function confirm(attempt)
                    if not safe(token) then return end
                    local current=GetCurrencyAmount(id,CURRENCY_LOCATION_CHARACTER)
                    local stored=GetCurrencyAmount(id,CURRENCY_LOCATION_BANK)
                    if current==before-amount and stored==bankBefore+amount then
                        local name=GetCurrencyName(id,false,false);if zo_strformat then name=zo_strformat("<<1>>",name) end
                        message(name..": "..amount..tr(" eingezahlt. In der Tasche: "," deposited. In wallet: ")..current)
                        zo_callLater(function() run(token,ids,index+1) end,300)
                    elseif attempt<6 then
                        zo_callLater(function() confirm(attempt+1) end,500)
                    else
                        message(tr("Einzahlung nicht bestätigt. Vorgang beendet.","Deposit not confirmed. Stopped."))
                        abort()
                    end
                end
                zo_callLater(function() confirm(1) end,500)
                return
            end
        end
    end
    run(token,ids,index+1)
end
local function onOpen(_,bag)
    abort()
    if bag~=BAG_BANK or not M.IsEnabled() then return end
    active=true
    local token=generation
    local ids=M.CurrencyTypes()
    zo_callLater(function() run(token,ids,1) end,700)
end
local function init(_,name)
    if name~="HavocBigPack" then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    settings=A.NewWorldSavedVars("HavocBigPackSettings",1,"BankAssistant",{enabled=false,rules={}})
    if type(settings.rules)~="table" then settings.rules={} end
    EM:RegisterForEvent(NAME,EVENT_OPEN_BANK,onOpen)
    EM:RegisterForEvent(NAME,EVENT_CLOSE_BANK,abort)
    EM:RegisterForEvent(NAME,EVENT_PLAYER_DEACTIVATED,abort)
    SLASH_COMMANDS["/havocbank"]=function(input)
        local arg=(input or ""):lower():match("^%s*(%S*)%s*$")
        if arg=="an" or arg=="on" then M.SetEnabled(true);message(tr("Automatik AN. Beim nächsten Bankbesuch.","Automatic ON. Next bank visit."))
        elseif arg=="aus" or arg=="off" then M.SetEnabled(false);message(tr("Automatik AUS.","Automatic OFF."))
        else
            local open=SLASH_COMMANDS["/havocbanksettings"]
            if open then open() end
        end
    end
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,init)
