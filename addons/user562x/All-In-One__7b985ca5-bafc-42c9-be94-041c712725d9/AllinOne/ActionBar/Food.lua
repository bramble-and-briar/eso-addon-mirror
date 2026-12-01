local ME = AllinOne
local AB = ME.ActionBar
local Shared = AB.share

--------------------------------------------------
-- Food
--------------------------------------------------
local function IsFood(abilityId, abilityType, effectType)
    if effectType == BUFF_EFFECT_TYPE_DEBUFF then return false end
    return Shared.FOOD_IDS[abilityId] == true or abilityType == ABILITY_TYPE_INTERACTIVES
end
ME.IsFoodBuff = IsFood

local attackIcons = nil

local function AttackIcons()
    if attackIcons then return attackIcons end
    local typeData = SKILLS_DATA_MANAGER and SKILLS_DATA_MANAGER.GetSkillTypeData
        and SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_AVA)
    if not typeData then return nil end
    local icons = {}
    for _, lineData in typeData:SkillLineIterator() do
        for _, skillData in lineData:SkillIterator() do
            if skillData:IsPassive() then
                for rank = 1, skillData:GetNumRanks() do
                    local rankData = skillData:GetRankData(rank)
                    local abilityId = rankData and rankData:GetAbilityId()
                    local icon = abilityId and GetAbilityIcon(abilityId)
                    if type(icon) == "string" and icon ~= "" then
                        icons[icon:lower()] = true
                    end
                end
            end
        end
    end
    attackIcons = icons
    return icons
end

local function AttackSkillIcon()
    local typeData = SKILLS_DATA_MANAGER and SKILLS_DATA_MANAGER.GetSkillTypeData
        and SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_AVA)
    if not typeData then return nil end
    local best, bestLine
    for lineIndex, lineData in typeData:SkillLineIterator() do
        for _, skillData in lineData:SkillIterator() do
            if skillData:IsPassive() and skillData.GetLineRankNeededToPurchase
                and skillData:GetLineRankNeededToPurchase() == Shared.ATTACK_RANK then
                local progression = skillData.GetCurrentProgressionData and skillData:GetCurrentProgressionData()
                local icon = progression and progression.GetIcon and progression:GetIcon()
                if type(icon) == "string" and icon ~= "" and (not bestLine or lineIndex < bestLine) then
                    best, bestLine = icon, lineIndex
                end
            end
        end
    end
    return best
end

local function IsAttack(icon, ending)
    if not (ending and ending > 0) or type(icon) ~= "string" then return false end
    local icons = AttackIcons()
    return icons ~= nil and icons[icon:lower()] == true
end

local function InPvP()
    return IsPlayerInAvAWorld() or IsInImperialCity()
end

function Shared.ShowOnRing(choice)
    return Shared.SV()[Shared.POTION_RING_KEYS[choice]] == true
end

local function SetRoundTimes(round, started, ending)
    if ending and ending > 0 and started and ending > started then
        round.started = started
        round.ending = ending
    else
        round.started = nil
        round.ending = nil
    end
    round.shown = nil
end

local function RoundActive(round)
    return round.ending ~= nil and round.ending > GetGameTimeSeconds()
end

local function UpdateTimedRound(round)
    if not round or round:IsHidden() then return end
    local remain = round.ending and (round.ending - GetGameTimeSeconds()) or 0
    if remain <= 0 then
        if round.shown ~= 0 then
            round.shown = 0
            Shared.SetRingFill(round, 0, Shared.ringR, Shared.ringG, Shared.ringB)
            round.icon:SetColor(Shared.FOOD_DIM, Shared.FOOD_DIM, Shared.FOOD_DIM, 1)
            round.value:SetHidden(true)
        end
        return
    end
    Shared.SetRingFill(round, remain / (round.ending - round.started), Shared.ringR, Shared.ringG, Shared.ringB)
    local minutes = zo_ceil(remain / 60)
    local shown
    if remain < 60 then
        shown = -zo_ceil(remain)
    elseif minutes <= Shared.FOOD_SHOW_MIN then
        shown = minutes
    else
        shown = 1000
    end
    if shown == round.shown then return end
    round.shown = shown
    round.icon:SetColor(1, 1, 1, 1)
    if shown == 1000 then
        round.value:SetHidden(true)
    elseif shown < 0 then
        Shared.SetLabel(round.value, -shown .. "s")
        round.value:SetHidden(false)
    else
        Shared.SetLabel(round.value, shown .. "m")
        round.value:SetHidden(false)
    end
end

function AB:SetFood(started, ending, icon)
    if icon and icon ~= "" then
        self.foodIcon = icon
        local cv = ME.charVariables
        if cv then cv.actionBarFoodIcon = icon end
    end
    if self.food then
        SetRoundTimes(self.food, started, ending)
        self.food.icon:SetTexture(self.foodIcon or GetAbilityIcon(Shared.FOOD_FALLBACK))
    end
end

function AB:SetBuffRound(round, started, ending, icon)
    if not round then return end
    SetRoundTimes(round, started, ending)
    if type(icon) == "string" and icon ~= "" then
        round.icon:SetTexture(icon)
        if round == self.attack then
            local account = ME.savedVariables
            if account then account.actionBarAttackIcon = icon end
        end
    end
end

function Shared.PotionRingIcon(choice)
    local icon
    if choice == "Food" then
        icon = AB.foodIcon or GetAbilityIcon(Shared.FOOD_FALLBACK)
    elseif choice == "Delve" then
        icon = GetAbilityIcon(Shared.DELVE_BUFF_ID)
    elseif choice == "Attack" then
        local account = ME.savedVariables
        icon = account and account.actionBarAttackIcon
        if type(icon) ~= "string" or icon == "" then icon = AttackSkillIcon() or Shared.ATTACK_ICON end
    end
    if type(icon) == "string" and icon ~= "" then return icon end
end

function AB:ApplyPotionRings()
    if not self.food then return end
    local preview = self.preview or self.moving or ME.placing
    local pvp = InPvP()
    self.food:SetHidden(not Shared.ShowOnRing("Food"))
    self.delve:SetHidden(not (Shared.ShowOnRing("Delve") and (preview or pvp or RoundActive(self.delve))))
    self.attack:SetHidden(not (Shared.ShowOnRing("Attack") and (preview or pvp or RoundActive(self.attack))))
    self.food.shown = nil
    self.delve.shown = nil
    self.attack.shown = nil
end

function AB:SetAttackIcon()
    local account = ME.savedVariables
    local icon = account and account.actionBarAttackIcon
    if type(icon) ~= "string" or icon == "" then icon = AttackSkillIcon() end
    if type(icon) == "string" and icon ~= "" then self.attack.icon:SetTexture(icon) end
end

function AB:ScanFood()
    if attackIcons and next(attackIcons) == nil then attackIcons = nil end
    if self.attack and not self.attack.ending then self:SetAttackIcon() end
    local cv = ME.charVariables
    if not self.foodIcon and cv and type(cv.actionBarFoodIcon) == "string" then
        self.foodIcon = cv.actionBarFoodIcon
    end
    local food, delve, attack = false, false, false
    for i = 1, GetNumBuffs("player") do
        local _, started, ending, _, _, icon, _, effectType, abilityType, _, abilityId = GetUnitBuffInfo("player", i)
        if ending and ending > 0 and effectType ~= BUFF_EFFECT_TYPE_DEBUFF then
            if not food and IsFood(abilityId, abilityType, effectType) then
                self:SetFood(started, ending, icon)
                food = true
            elseif not delve and abilityId == Shared.DELVE_BUFF_ID then
                self:SetBuffRound(self.delve, started, ending, icon)
                delve = true
            elseif not attack and IsAttack(icon, ending) then
                self:SetBuffRound(self.attack, started, ending, icon)
                attack = true
            end
        end
    end
    if not food then self:SetFood(nil, nil, nil) end
    if not delve then self:SetBuffRound(self.delve) end
    if not attack then self:SetBuffRound(self.attack) end
    self:ApplyPotionRings()
end

function AB:OnEffectChanged(changeType, started, ending, icon, effectType, abilityType, abilityId)
    if effectType == BUFF_EFFECT_TYPE_DEBUFF then return end
    local faded = changeType == EFFECT_RESULT_FADED
    if IsFood(abilityId, abilityType, effectType) then
        if faded then self:ScanFood() else self:SetFood(started, ending, icon) end
    elseif abilityId == Shared.DELVE_BUFF_ID then
        if faded then self:SetBuffRound(self.delve) else self:SetBuffRound(self.delve, started, ending, icon) end
        self:ApplyPotionRings()
    elseif IsAttack(icon, ending) or (faded and self.attack and self.attack.ending and IsAttack(icon, 1)) then
        if faded then self:SetBuffRound(self.attack) else self:SetBuffRound(self.attack, started, ending, icon) end
        self:ApplyPotionRings()
    end
end

function AB:UpdateFood()
    UpdateTimedRound(self.food)
    UpdateTimedRound(self.delve)
    UpdateTimedRound(self.attack)
end
