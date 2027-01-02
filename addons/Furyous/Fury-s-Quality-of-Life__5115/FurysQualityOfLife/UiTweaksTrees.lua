-- Fury's Quality of Life - UI tweaks: lists fully open. The quest journal and the skills window fold
-- their lists so only one heading is open at a time. This opens every heading each time the game
-- fills such a list; turning it off gives the list back its one-at-a-time rule.

local QOL = FurysQualityOfLife

local NONE = {}
-- list = the name of the switch that opens it
local watched = {}

local function OpenAll(tree)
    if not QOL.SV()[watched[tree]] then return end
    tree:SetExclusive(false)
    tree:SetSuspendAnimations(true)
    for _, node in ipairs(tree.rootNode:GetChildren() or NONE) do
        node:SetOpen(true, false)
    end
    tree:SetSuspendAnimations(false)
    if not tree:GetSelectedNode() then tree:SelectAnything() end
end

-- Back to the game's rule: only the heading of the selected line stays open.
local function OneOpen(tree)
    tree:SetExclusive(true)
    local node = tree:GetSelectedNode()
    local heading = node and node:GetParent()
    if heading and heading ~= tree.rootNode then tree:SetNodeOpen(heading, true, false) end
end

local function Apply(tree, switch)
    if QOL.SV()[switch] then
        if not watched[tree] then
            watched[tree] = switch
            SecurePostHook(tree, "Commit", OpenAll)
        end
        OpenAll(tree)
    elseif watched[tree] then
        OneOpen(tree)
    end
end

function QOL.RefreshUiTrees()
    Apply(ZO_QUEST_JOURNAL_QUESTS_KEYBOARD.navigationTree, "uiOpenQuests")
    Apply(ZO_QUEST_JOURNAL_RUMORS_KEYBOARD.navigationTree, "uiOpenQuests")
    Apply(SKILLS_WINDOW.skillLinesTree, "uiOpenSkills")
    Apply(COMPANION_SKILLS_KEYBOARD.skillLinesTree, "uiOpenSkills")
end

function QOL.InitUiTrees()
    local sv = QOL.SV()
    if not (sv.uiOpenQuests or sv.uiOpenSkills) then return end
    local name = QOL.name .. "UiTrees"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_ACTIVATED)
        QOL.RefreshUiTrees()
    end)
end
