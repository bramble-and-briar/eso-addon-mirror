-- Read only rewards currently exposed by a valid native journal slot.
-- No guessed values, no tooltip side effects and no cache of randomized loot.
local TN=TamrielNavigator
local Rewards={}
TN.Rewards=Rewards
function Rewards.Preview(goal)
    if not goal then return TN.L("guideRewardUnknown") end
    local group
    local ids=goal.dailySource=="giver" and goal.questIds or {goal.questId}
    for _,id in ipairs(ids or {}) do
        local category=TN.RewardCatalog[id]
        if not category or group and group~=category then return TN.L("guideRewardUnknown") end
        group=category
    end
    if group=="trial" then return TN.L("guideRewardEstimate",TN.L("guideRewardTrial")) end
    if not group then return TN.L("guideRewardUnknown") end
    local region=TN.RewardRegionName(group)
    if not region then return TN.L("guideRewardUnknown") end
    return TN.L("guideRewardEstimate",TN.L("guideRewardGold").." · "..TN.L("guideRewardCoffer",region))
end
function Rewards.Describe(goal)
    if not goal then return TN.L("guideRewardUnknown") end
    if goal.dailySource=="giver" then return Rewards.Preview(goal) end
    if goal.dailySource~="journal" or not TN.Travel.IsDaily(goal) then return TN.L("guideRewardUnknown") end
    local slot=goal.journalIndex
    local count=GetJournalQuestNumRewards(slot)
    local parts={}
    for i=1,count do
        local kind,name,amount,_,usable,_,itemType=GetJournalQuestRewardInfo(slot,i)
        if kind~=REWARD_TYPE_NONE and not (kind==REWARD_TYPE_AUTO_ITEM and itemType==REWARD_ITEM_TYPE_COLLECTIBLE and not usable) then
            local currency=GetCurrencyTypeFromRewardType(kind)
            if currency~=CURT_NONE then
                if amount>0 then
                    local currencyName=TN.DisplayName(GetCurrencyName(currency,IsCountSingularForm(amount),true))
                    if currencyName~="" then parts[#parts+1]=tostring(amount).." "..currencyName end
                end
            else
                local label=TN.DisplayName(name)
                if label~="" then
                    parts[#parts+1]=(amount>1 and tostring(amount).." × " or "")..label
                end
            end
        end
    end
    if #parts==0 then return Rewards.Preview(goal) end
    return TN.L("guideReward",table.concat(parts," · "))
end
