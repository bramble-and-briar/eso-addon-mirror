-- CombatGuildChatHide v1.0.0
-- 選んだギルドのチャットとログイン通知を標準チャット欄に表示しない。
-- 軽量方針: メッセージ本文は保存しない。保持するのは件数(数値)だけ。

local ADDON_NAME = "CombatGuildChatHide"
local VERSION = "1.0.0"
local MAX_GUILDS = 5

local sv = nil
local chanToSlot = {}
local installed = {}
local reason = {}
local rules = {}
local routerWrapped = false
local counts = { 0, 0, 0, 0, 0 }
local statusCount = 0

for i = 1, MAX_GUILDS do
    local c = _G["CHAT_CHANNEL_GUILD_" .. i]
    if c then chanToSlot[c] = i end
end

-- ギルドチャット判定(引数の先頭2つのどちらかがチャンネル種別)
local function ChatRule(a1, a2)
    local slot = chanToSlot[a1] or chanToSlot[a2]
    if not slot or not sv then return false end
    local gid = GetGuildId(slot)
    if gid and gid ~= 0 and sv.hidden[gid] then
        counts[slot] = counts[slot] + 1
        return true
    end
    return false
end

-- ログイン通知判定(引数の先頭2つのどちらかがギルドID)
local function StatusRule(a1, a2)
    if not sv or not sv.hideStatus then return false end
    local gid = a1
    if not (type(gid) == "number" and sv.hidden[gid]) then gid = a2 end
    if type(gid) == "number" and sv.hidden[gid] then
        statusCount = statusCount + 1
        return true
    end
    return false
end

local function TryInstall(key, eventId, rule)
    if installed[key] then return end
    local router = CHAT_ROUTER
    if not router or not eventId then
        reason[key] = "失敗(チャット処理が見つからない)"
        return
    end
    local f = router.registeredMessageFormatters
    if type(f) == "table" then
        if type(f[eventId]) == "function" then
            local orig = f[eventId]
            f[eventId] = function(...)
                if rule(...) then return nil end
                return orig(...)
            end
            installed[key] = "方式1"
            return
        end
        if key == "status" then
            reason[key] = "該当の表示処理なし(通知は別の仕組みの可能性)"
            return
        end
    end
    if type(router.FormatAndAddChatMessage) == "function" then
        rules[eventId] = rule
        if not routerWrapped then
            routerWrapped = true
            local origAdd = router.FormatAndAddChatMessage
            router.FormatAndAddChatMessage = function(self, eventKey, ...)
                local r = rules[eventKey]
                if r and r(...) then return end
                return origAdd(self, eventKey, ...)
            end
        end
        installed[key] = "方式2"
        return
    end
    reason[key] = "失敗(チャット処理が見つからない)"
end

local function InstallAll()
    TryInstall("chat", EVENT_CHAT_MESSAGE_CHANNEL, ChatRule)
    TryInstall("status", EVENT_GUILD_MEMBER_PLAYER_STATUS_CHANGED, StatusRule)
end

local function Label(key)
    if installed[key] then return "接続済み(" .. installed[key] .. ")" end
    return reason[key] or "未接続"
end

local function GuildLabel(slot)
    local gid = GetGuildId(slot)
    if not gid or gid == 0 then return string.format("ギルド%d(未加入)", slot) end
    return string.format("ギルド%d: %s", slot, GetGuildName(gid))
end

local function BuildMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end
    local panelName = ADDON_NAME .. "Menu"
    LAM:RegisterAddonPanel(panelName, {
        type = "panel",
        name = "Combat Guild Chat Hide",
        displayName = "Combat Guild Chat Hide",
        version = VERSION,
        registerForRefresh = true,
    })
    local opts = {}
    opts[#opts + 1] = {
        type = "description",
        text = function()
            return string.format("チャット: %s\nログイン通知: %s", Label("chat"), Label("status"))
        end,
    }
    for i = 1, MAX_GUILDS do
        opts[#opts + 1] = {
            type = "checkbox",
            name = function() return GuildLabel(i) .. " を非表示" end,
            getFunc = function()
                local gid = GetGuildId(i)
                return (gid and gid ~= 0 and sv.hidden[gid]) == true
            end,
            setFunc = function(v)
                local gid = GetGuildId(i)
                if gid and gid ~= 0 then
                    if v then sv.hidden[gid] = true else sv.hidden[gid] = nil end
                end
            end,
            disabled = function()
                local gid = GetGuildId(i)
                return not gid or gid == 0
            end,
            default = false,
        }
    end
    opts[#opts + 1] = {
        type = "checkbox",
        name = "ログイン通知も非表示(上で選んだギルド)",
        getFunc = function() return sv.hideStatus end,
        setFunc = function(v) sv.hideStatus = v end,
        default = true,
    }
    opts[#opts + 1] = {
        type = "description",
        text = function()
            local t = {}
            for i = 1, MAX_GUILDS do
                local gid = GetGuildId(i)
                if gid and gid ~= 0 then
                    t[#t + 1] = string.format("ギルド%d: %d件", i, counts[i])
                end
            end
            t[#t + 1] = string.format("ログイン通知: %d件", statusCount)
            return "非表示にした件数(今回のログイン中)\n" .. table.concat(t, " / ")
        end,
    }
    LAM:RegisterOptionControls(panelName, opts)
end

local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED)
    InstallAll()
end

local function OnAddOnLoaded(_, name)
    if name ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("CombatGuildChatHide_SV", 1, nil, { hidden = {}, hideStatus = true })
    InstallAll()
    BuildMenu()
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
