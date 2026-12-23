local ME = AllinOne
local VS = {}
ME.Versus = VS
VS.featureName = "Multiplayer Games"

--------------------------------------------------
-- Config
--------------------------------------------------
local MESSAGE_INVITE = 7
local MESSAGE_REPLY  = 8
local MESSAGE_MOVE   = 9
local MESSAGE_QUIT   = 10

local REPLY_ACCEPT  = 1
local REPLY_DECLINE = 2
local REPLY_BUSY    = 3
local REPLY_TIMEOUT = 4

local HASH_SIZE      = 2000000000
local INVITE_MS      = 30000
local EVENT_NAME     = ME.name .. "_Versus"
local INVITE_DIALOG  = "ALLINONE_VERSUS_INVITE"
local PICK_DIALOG    = "ALLINONE_VERSUS_PICK"
local SESSION_MAX    = 1000000000

VS.games   = {}
VS.match   = nil
VS.pending = nil
VS.incoming = nil

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Lib()
    local lib = rawget(_G, "LibUser562")
    if lib and type(lib.SendGroupMessageInOrder) == "function" then return lib end
    return nil
end

local function NameHash(name)
    local hash = 5381
    name = tostring(name or ""):lower()
    for i = 1, #name do
        hash = (hash * 33 + string.byte(name, i)) % HASH_SIZE
    end
    if hash == 0 then hash = 1 end
    return hash
end

local function MyName()
    return GetUnitDisplayName("player") or ""
end

local function Prefix()
    return ME:ChatPrefix("Games")
end

local function Say(text)
    ME:Chat(Prefix() .. text)
end

local function ColoredName(name, alliance)
    local color = GetAllianceColor and alliance and GetAllianceColor(alliance)
    if color and color.Colorize then return color:Colorize(name) end
    return name
end

local function TagFor(name)
    if not IsUnitGrouped("player") then return nil end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and GetUnitDisplayName(tag) == name then return tag end
    end
    return nil
end

local function Send(id, ...)
    local lib = Lib()
    if not lib then return false end
    return lib:SendGroupMessageInOrder(id, ...)
end

local function ReleaseDialog(name)
    if ZO_Dialogs_ReleaseDialog then ZO_Dialogs_ReleaseDialog(name) end
end

--------------------------------------------------
-- Registry
--------------------------------------------------
function VS:AddGame(game)
    self.games[game.gameId] = game
end

function VS:Busy()
    return self.match ~= nil or self.pending ~= nil or self.incoming ~= nil
end

function VS:Ready()
    local share = ME.GroupShare
    return share and share.IsActive and share:IsActive() and Lib() ~= nil
end

function VS:Players()
    local list = {}
    if not IsUnitGrouped("player") or not ME.GroupShare then return list end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual(tag, "player") and IsUnitOnline(tag) and ME.GroupShare:Get(tag) then
            list[#list + 1] = { name = GetUnitDisplayName(tag), alliance = GetUnitAlliance(tag) }
        end
    end
    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end

--------------------------------------------------
-- Inviting
--------------------------------------------------
function VS:CanInvite()
    if not IsUnitGrouped("player") then
        return false, "You need to be in a group to play with someone."
    end
    if not self:Ready() then
        return false, "Turn on Group Sharing in Group first. The other player needs it on too."
    end
    if #self:Players() == 0 then
        return false, "No one in your group can play right now. They need All In One with Group Sharing on."
    end
    return true
end

function VS:Pick(game)
    local ok, why = self:CanInvite()
    if not ok then
        Say(why)
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return
    end
    if self:Busy() then
        Say("Finish or cancel your current game first.")
        return
    end
    self.pickGame = game
    if ZO_Dialogs_ShowGamepadDialog then
        ZO_Dialogs_ShowGamepadDialog(PICK_DIALOG, { title = game.title })
    end
end

function VS:Invite(game, name, alliance)
    if self:Busy() then return end
    local session = math.random(1, SESSION_MAX)
    local seed = math.random(1, SESSION_MAX)
    local extra = game.InviteExtra and game:InviteExtra() or 0
    self.pending = { game = game, name = name, alliance = alliance, session = session, seed = seed, extra = extra }
    Send(MESSAGE_INVITE, NameHash(name), game.gameId, session, seed, extra)
    Say("Invite sent to " .. ColoredName(name, alliance) .. ". Waiting for an answer...")
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Wait")
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Wait", INVITE_MS + 5000, function()
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Wait")
        local pending = VS.pending
        if pending and pending.session == session then
            VS.pending = nil
            Say(ColoredName(name, alliance) .. " didn't answer.")
        end
    end)
end

function VS:Rematch()
    local last = self.last
    if not last then return false end
    if not TagFor(last.name) then
        Say(last.name .. " left your group.")
        return false
    end
    self:Invite(last.game, last.name, last.alliance)
    return true
end

local function StartMatch(game, name, alliance, session, seed, inviter, extra)
    local first = (seed % 2 == 0) == inviter
    local tag = TagFor(name)
    local classId = tag and GetUnitClassId(tag) or 0
    VS.match = { game = game, name = name, alliance = alliance, classId = classId, session = session, seed = seed, first = first, inviter = inviter, extra = extra or 0, sent = 0, got = 0 }
    VS.last = { game = game, name = name, alliance = alliance }
    game:StartMatch(VS.match)
end

local function OnInvite(unitTag, target, gameId, session, seed, extra)
    if target ~= NameHash(MyName()) then return end
    local name = GetUnitDisplayName(unitTag)
    local game = VS.games[gameId]
    if not name or not game then return end
    if VS:Busy() then
        Send(MESSAGE_REPLY, NameHash(name), session, REPLY_BUSY)
        return
    end
    local alliance = GetUnitAlliance(unitTag)
    VS.incoming = { game = game, name = name, alliance = alliance, session = session, seed = seed, extra = extra or 0 }
    if ZO_Dialogs_ShowGamepadDialog then
        ZO_Dialogs_ShowGamepadDialog(INVITE_DIALOG, VS.incoming)
    end
    PlaySound(SOUNDS.GROUP_INVITE or SOUNDS.DEFAULT_CLICK)
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Expire")
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Expire", INVITE_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Expire")
        local incoming = VS.incoming
        if incoming and incoming.session == session then
            ReleaseDialog(INVITE_DIALOG)
            VS:Answer(false, true)
        end
    end)
end

function VS:Answer(accept, timedOut)
    local incoming = self.incoming
    if not incoming then return end
    self.incoming = nil
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Expire")
    local reply = accept and REPLY_ACCEPT or (timedOut and REPLY_TIMEOUT or REPLY_DECLINE)
    Send(MESSAGE_REPLY, NameHash(incoming.name), incoming.session, reply)
    if accept then
        StartMatch(incoming.game, incoming.name, incoming.alliance, incoming.session, incoming.seed, false, incoming.extra)
    end
end

local function OnReply(unitTag, target, session, answer)
    if target ~= NameHash(MyName()) then return end
    local pending = VS.pending
    if not pending or pending.session ~= session then return end
    if GetUnitDisplayName(unitTag) ~= pending.name then return end
    VS.pending = nil
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Wait")
    local who = ColoredName(pending.name, pending.alliance)
    if answer == REPLY_ACCEPT then
        StartMatch(pending.game, pending.name, pending.alliance, pending.session, pending.seed, true, pending.extra)
    elseif answer == REPLY_BUSY then
        Say(who .. " is busy.")
    elseif answer == REPLY_TIMEOUT then
        Say(who .. " didn't answer.")
    else
        Say(who .. " said no thanks.")
    end
end

--------------------------------------------------
-- Moves
--------------------------------------------------
function VS:SendMove(a, b, c, d)
    local match = self.match
    if not match then return false end
    match.sent = match.sent + 1
    return Send(MESSAGE_MOVE, NameHash(match.name), match.session, match.sent, a or 0, b or 0, c or 0, d or 0)
end

local function OnMove(unitTag, target, session, seq, a, b, c, d)
    if target ~= NameHash(MyName()) then return end
    local match = VS.match
    if not match or match.session ~= session then return end
    if GetUnitDisplayName(unitTag) ~= match.name then return end
    if seq ~= match.got + 1 then return end
    match.got = seq
    match.game:OnRemote(a, b, c, d)
end

function VS:Leave(silent)
    local match = self.match
    if not match then return end
    self.match = nil
    if not silent then Send(MESSAGE_QUIT, NameHash(match.name), match.session) end
end

function VS:EndMatch()
    self.match = nil
end

local function OnQuit(unitTag, target, session)
    if target ~= NameHash(MyName()) then return end
    local match = VS.match
    if not match or match.session ~= session then
        local incoming = VS.incoming
        if incoming and incoming.session == session then
            VS.incoming = nil
            ReleaseDialog(INVITE_DIALOG)
        end
        return
    end
    VS.match = nil
    match.game:OnOpponentLeft(ColoredName(match.name, match.alliance) .. " left the game.")
end

local function OnGroupLeft(_, _, _, isLocalPlayer, _, displayName)
    local match = VS.match
    if match and (isLocalPlayer or displayName == match.name) then
        VS.match = nil
        local text = isLocalPlayer and "You left the group, so the game ended." or (ColoredName(match.name, match.alliance) .. " left the group.")
        match.game:OnOpponentLeft(text)
    end
    local pending = VS.pending
    if pending and (isLocalPlayer or displayName == pending.name) then
        VS.pending = nil
    end
    local incoming = VS.incoming
    if incoming and (isLocalPlayer or displayName == incoming.name) then
        VS.incoming = nil
        ReleaseDialog(INVITE_DIALOG)
    end
end

--------------------------------------------------
-- Dialogs
--------------------------------------------------
local function PickEntrySetup(control, data, selected, reselectingDuringRebuild, enabled, active)
    ZO_SharedGamepadEntry_OnSetup(control, data, selected, reselectingDuringRebuild, enabled, active)
    local label = control.label or control:GetNamedChild("Label")
    if label then label:SetText(data.coloredText or data.text or "") end
end

local function RegisterDialogs()
    if not ZO_Dialogs_RegisterCustomDialog or not GAMEPAD_DIALOGS then return end
    ZO_Dialogs_RegisterCustomDialog(INVITE_DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = function() return ME.displayName end },
        mainText = {
            text = function(dialog)
                local data = dialog and dialog.data or VS.incoming
                if not data then return "" end
                local text = ColoredName(data.name, data.alliance) .. " wants to play " .. data.game.title .. " with you."
                if data.game.InviteNote then text = text .. data.game:InviteNote(data.extra or 0) end
                return text
            end,
        },
        buttons = {
            { keybind = "DIALOG_PRIMARY", text = "Accept", callback = function() VS:Answer(true) end },
            { keybind = "DIALOG_NEGATIVE", text = "Decline", callback = function() VS:Answer(false) end },
        },
        noChoiceCallback = function() VS:Answer(false) end,
    })
    ZO_Dialogs_RegisterCustomDialog(PICK_DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.PARAMETRIC },
        title = { text = function(dialog) return (dialog and dialog.data and dialog.data.title or "") .. " - Invite" end },
        setup = function(dialog)
            local list = {}
            local players = VS:Players()
            for i = 1, #players do
                local player = players[i]
                list[#list + 1] = {
                    template = "ZO_GamepadMenuEntryTemplate",
                    templateData = {
                        text = player.name,
                        coloredText = ColoredName(player.name, player.alliance),
                        setup = PickEntrySetup,
                        callback = function()
                            ReleaseDialog(PICK_DIALOG)
                            if VS.pickGame then VS:Invite(VS.pickGame, player.name, player.alliance) end
                        end,
                    },
                }
            end
            dialog.info.parametricList = list
            dialog:setupFunc()
        end,
        blockDialogReleaseOnPress = true,
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = "Invite",
                callback = function(dialog)
                    local data = dialog.entryList and dialog.entryList:GetTargetData()
                    if data and data.callback then data.callback() end
                end,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL,
                callback = function() ReleaseDialog(PICK_DIALOG) end,
            },
        },
    })
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function VS:Init()
    if self.loaded then return end
    self.loaded = true
    RegisterDialogs()
    local lib = Lib()
    if lib then
        lib:RegisterGroupMessage(MESSAGE_INVITE, OnInvite)
        lib:RegisterGroupMessage(MESSAGE_REPLY, OnReply)
        lib:RegisterGroupMessage(MESSAGE_MOVE, OnMove)
        lib:RegisterGroupMessage(MESSAGE_QUIT, OnQuit)
    end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GROUP_MEMBER_LEFT, OnGroupLeft)
end

function VS:ResetSkipKeys()
    return {}
end

ME:RegisterFeature(VS)
