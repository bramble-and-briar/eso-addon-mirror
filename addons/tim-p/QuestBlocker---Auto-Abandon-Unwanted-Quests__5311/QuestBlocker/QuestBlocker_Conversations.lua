local this = QuestBlocker
this.Conversations = {}
local conversations = this.Conversations

local TALK = { [CHATTER_START_TALK] = true, [CHATTER_TALK_CHOICE] = true }
local SERVICES = {
    [CHATTER_START_SHOP] = true,
    [CHATTER_START_REPAIR_ALL] = true,
    [CHATTER_START_BANK] = true,
    [CHATTER_START_GUILDBANK] = true,
    [CHATTER_START_TRADINGHOUSE] = true,
    [CHATTER_START_GUILDKIOSK_BID] = true,
    [CHATTER_START_GUILDKIOSK_PURCHASE] = true,
    [CHATTER_START_STABLE] = true,
    [CHATTER_START_BUY_BAG_SPACE] = true,
    [CHATTER_START_MAIL] = true,
    [CHATTER_START_CRAFT] = true,
    [CHATTER_START_DYE_STATION] = true,
    [CHATTER_START_RETRAIT] = true,
    [CHATTER_START_ARMORY] = true,
    [CHATTER_START_COMPANION_MENU] = true,
    [CHATTER_START_SKILL_RESPEC] = true,
    [CHATTER_START_ATTRIBUTE_RESPEC] = true,
    [CHATTER_START_KEEP] = true,
    [CHATTER_START_KEEP_TRAVEL] = true,
    [CHATTER_START_KEEP_GUILD_CLAIM] = true,
    [CHATTER_START_KEEP_GUILD_RELEASE] = true,
    [CHATTER_START_GRAVEYARD_TRAVEL] = true,
    [CHATTER_START_TRIBUTE] = true,
    [CHATTER_START_TRIAL_PROGRESSION] = true,
    [CHATTER_START_ANTIQUITY_SCRYING] = true,
}

-- The name of whoever the player is talking to, a person or a notice board, or nil.
local function GetSpeaker()
    local name = GetUnitName("interact")
    if name == "" then return nil end
    return name
end

-- Whether the key chosen in "Hold to pause QuestBlocker" is down at this moment.
function this.IsPauseKeyDown()
    local key = this.state.accountWide.pauseKey
    if key == "shift" then return IsShiftKeyDown() end
    if key == "ctrl" then return IsControlKeyDown() end
    if key == "alt" then return IsAltKeyDown() end
    return false
end

-- The interaction type can't tell when a conversation is over: a quest that ends the conversation is added just
-- before EVENT_CHATTER_END, when the type is already INTERACTION_NONE. So the conversation is tracked here instead.
local function GetConversation()
    if this.state.conversation == nil then
        -- The key is read once, so that the player can let go of it when the conversation has started.
        this.state.conversation = {
            speaker = GetSpeaker(), picked = {}, acceptedOffers = {}, isKeyHeld = this.IsPauseKeyDown(),
        }
        this.state.acceptedFrom = nil
    end
    return this.state.conversation
end

function conversations.OnEnded()
    this.state.conversation = nil
end

-- Whether a listed quest that arrives now is kept, and a book that opens now is shown: the conversation was started
-- with the key held, or it is down now.
function conversations.IsPaused()
    local conversation = this.state.conversation
    return (conversation ~= nil and conversation.isKeyHeld) or this.IsPauseKeyDown()
end

-- The game's own window and other addons all accept quests through these two functions. The speaker is read here
-- because the name can be gone by the time the quest arrives.
local function OnAcceptOfferedQuest()
    this.state.acceptedFrom = GetSpeaker()
end

local function OnAcceptSharedQuest(questId)
    this.state.acceptedShare = GetOfferedQuestShareInfo(questId)
end

-- Whether one of the giver's quests is on the profile's list.
local function IsGiverListed(giver, profile, questGivers)
    for _, questName in ipairs(profile.autoRefuse) do
        local givers = questGivers[questName]
        if givers ~= nil and this.ContainsName(giver, givers) then return true end
    end
    return false
end

function conversations.ShouldSkip(speaker, account, character, isPvp)
    if not account.enabled then return false end
    local profile = this.SelectProfile(account, character)
    if speaker ~= nil then
        if profile.talkNormally[speaker] then return false end
        if IsGiverListed(speaker, profile, account.questGivers) then return true end
    end
    return profile.skipAllDialog == "all" or (profile.skipAllDialog == "pvp" and isPvp)
end

-- Decides what to do with the choices on show: "pick" and which one, "start" to go back to the start of the
-- conversation, "leave" to leave it to the player, or "close".
-- page.choices holds { kind, key, isRed, chosenBefore, isTravel }. page.canGoBack means that the game offers to go back to the
-- start, and that a choice there hasn't been picked. page.isWaiting means that the last quest picked never came.
function conversations.ChooseAction(page, picked)
    if page.isFarewellRed then return "leave" end
    local handIn, newQuest, talk, hasService, hasUnknown
    for index, choice in ipairs(page.choices) do
        if choice.isRed then return "leave" end
        if choice.kind == CHATTER_START_COMPLETE_QUEST then
            handIn = handIn or index
        elseif choice.kind == CHATTER_START_NEW_QUEST_BESTOWAL then
            newQuest = newQuest or index
        elseif SERVICES[choice.kind] or choice.isTravel then
            hasService = true
        elseif TALK[choice.kind] then
            -- Talk that was never picked goes first, or each new conversation would pick the same first choice.
            if not picked[choice.key]
                and (talk == nil or (page.choices[talk].chosenBefore and not choice.chosenBefore)) then
                talk = index
            end
        else
            hasUnknown = true
        end
    end
    local quest = handIn or newQuest
    if quest ~= nil then
        if page.isWaiting then return "leave" end
        return "pick", quest
    end
    if hasService then return "leave" end
    if talk ~= nil then return "pick", talk end
    if page.canGoBack then return "start" end
    if hasUnknown then return "leave" end
    return "close"
end

local function IsSkipping(conversation)
    return conversation.isSkipped and this.state.accountWide.enabled
end

local function ReadPage(conversation, choiceCount, bodyText)
    local backToStart, _, isFarewellRed = GetChatterFarewell()
    local page = { choices = {}, isFarewellRed = isFarewellRed, isWaiting = conversation.isWaitingForQuest }
    for index = 1, choiceCount do
        local text, kind, _, isRed, chosenBefore, teleportId = GetChatterOption(index)
        -- The greeting at the start can vary. Further in, the same words can be another choice on another page.
        local key = bodyText and (bodyText .. "\n" .. text) or text
        -- Talk with a destination, such as a boat's, would take the player somewhere they didn't choose.
        page.choices[index] = {
            kind = kind, key = key, isRed = isRed, chosenBefore = chosenBefore, isTravel = teleportId ~= 0,
        }
    end
    if bodyText == nil then
        conversation.startPage = page
    elseif backToStart ~= "" and conversation.startPage ~= nil then
        for _, choice in ipairs(conversation.startPage.choices) do
            if TALK[choice.kind] and not conversation.picked[choice.key] then page.canGoBack = true end
        end
    end
    return page
end

local function SkipPage(conversation, choiceCount, bodyText)
    if not IsSkipping(conversation) then return end
    if conversation.isGoingToStart then bodyText = nil end
    conversation.isGoingToStart = false
    local page = ReadPage(conversation, choiceCount, bodyText)
    local action, index = conversations.ChooseAction(page, conversation.picked)
    if action == "pick" then
        local choice = page.choices[index]
        conversation.picked[choice.key] = true
        conversation.isWaitingForQuest = not TALK[choice.kind]
        SelectChatterOption(index)
    elseif action == "start" then
        conversation.isGoingToStart = true
        ResetChatter()
    elseif action == "close" then
        EndInteraction(GetInteractionType())
    end
end

local function OnChatterBegin(_, choiceCount)
    -- A loading screen or a death might cut a conversation off without EVENT_CHATTER_END.
    local speaker = GetSpeaker()
    if this.state.conversation ~= nil and speaker ~= nil and speaker ~= this.state.conversation.speaker then
        conversations.OnEnded()
    end
    local conversation = GetConversation()
    -- Decided once: EVENT_CHATTER_BEGIN comes again after each quest in the same conversation.
    if conversation.isSkipped == nil then
        -- Closing the conversation while a guard is arresting the player would mean fleeing.
        conversation.isSkipped = not conversation.isKeyHeld and not IsUnderArrest()
            and conversations.ShouldSkip(conversation.speaker, this.state.accountWide, this.state.character,
                IsInCyrodiil() or IsInImperialCity())
    end
    SkipPage(conversation, choiceCount)
end

local function OnConversationUpdated(_, bodyText, choiceCount)
    SkipPage(GetConversation(), choiceCount, bodyText)
end

-- A quest can be offered without EVENT_CHATTER_BEGIN, such as by a sealed writ. That one is left to the player.
local function OnQuestOffered()
    local conversation = GetConversation()
    if not IsSkipping(conversation) then return end
    -- An offer can have several pages, each accepted in turn. The game itself goes on once the quest is given. The
    -- same page again means that the quest can't be given.
    local offer = GetOfferedQuestInfo()
    if conversation.acceptedOffers[offer] then return end
    conversation.acceptedOffers[offer] = true
    AcceptOfferedQuest()
end

-- The game's own rule for warning that a reward would take a currency over its maximum.
local function WouldWarnBeforeHandIn(journalIndex)
    local interaction = SYSTEMS:GetObject(ZO_INTERACTION_SYSTEM_NAME)
    for _, reward in ipairs(interaction:GetRewardData(journalIndex, IsInGamepadPreferredMode())) do
        if interaction:IsCurrencyReward(reward.rewardType)
            and interaction:WouldCurrencyExceedMax(reward.rewardType, reward.amount) then
            return true
        end
    end
    return false
end

local function OnQuestCompleteDialog(_, journalIndex)
    if IsSkipping(GetConversation()) and not WouldWarnBeforeHandIn(journalIndex) then CompleteQuest() end
end

-- Without a quest coming or going, a quest that can't be given or handed in would be picked for ever.
function conversations.OnJournalChanged()
    if this.state.conversation == nil then return end
    this.state.conversation.isWaitingForQuest = false
    this.state.conversation.acceptedOffers = {}
end

function conversations.LearnGiver(questName)
    if this.state.acceptedShare == questName then
        this.state.acceptedShare = nil
        return
    end
    local giver = this.state.acceptedFrom
    this.state.acceptedFrom = nil
    if giver == nil and this.state.conversation ~= nil then giver = this.state.conversation.speaker end
    if giver == nil then return end
    local questGivers = this.state.accountWide.questGivers
    if questGivers[questName] == nil then questGivers[questName] = {} end
    local givers = questGivers[questName]
    if not this.ContainsName(giver, givers) then givers[#givers + 1] = giver end
end

function conversations.Initialize()
    ZO_PreHook("AcceptOfferedQuest", OnAcceptOfferedQuest)
    ZO_PreHook("AcceptSharedQuest", OnAcceptSharedQuest)
    EVENT_MANAGER:RegisterForEvent(this.Name, EVENT_CHATTER_BEGIN, OnChatterBegin)
    EVENT_MANAGER:RegisterForEvent(this.Name, EVENT_CONVERSATION_UPDATED, OnConversationUpdated)
    EVENT_MANAGER:RegisterForEvent(this.Name, EVENT_QUEST_OFFERED, OnQuestOffered)
    EVENT_MANAGER:RegisterForEvent(this.Name, EVENT_QUEST_COMPLETE_DIALOG, OnQuestCompleteDialog)
end
