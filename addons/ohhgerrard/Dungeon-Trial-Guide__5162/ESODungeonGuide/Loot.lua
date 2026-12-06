local G = ESODungeonGuide
local blue = "|c559FFFBlue (Superior)|r"
local purple = "|cC18AFFPurple (Epic)|r"
local gold = "|cE6C65BGold (Legendary)|r"
local function quality(difficulty) return difficulty == "Normal" and blue or purple end
local function add(lines, text) lines[#lines + 1] = text end
local function sets(lines, data, perfected)
    for _, name in ipairs(data.sets or {}) do
        add(lines, "- " .. (perfected and "Perfected " or "") .. name)
    end
end

-- Pure presentation: always use the explicitly selected instance/boss/difficulty.
-- Never query the live encounter, send chat, or download data here.
function G:LootOverview(instance)
    local data = instance and self.loot and self.loot[instance.id]
    if not data then return "Loot information is not yet available." end
    if data.rule == "event" then return data.note end
    local lines = {}
    add(lines, data.rule == "asylum-sanctorium" and "Ability-altering weapon sets" or "Set pool: armor, weapons and jewelry")
    sets(lines, data, false)
    if data.monster then
        add(lines, "\nMonster set: " .. data.monster)
        add(lines, "- Helmet: final boss on Veteran or Hard Mode.")
        add(lines, "- Shoulders: Undaunted coffers, not a boss drop.")
    end
    if data.perfected then
        add(lines, "\nPerfected versions are also available. Check the boss's Loot section for difficulty requirements.")
    end
    if data.rule == "dungeon" then
        add(lines, "\nNormal boss gear: " .. blue .. "\nVeteran / Hard Mode boss gear: " .. purple)
        add(lines, "Earlier bosses: armor. Final boss: weapons or jewelry, plus a monster helmet on Veteran.")
    elseif data.rule == "cloudrest" then
        add(lines, "\nSide bosses drop non-perfected gear. Z'Maja's rewards change with +0 / +1 / +2 / +3.")
    elseif data.rule == "asylum-sanctorium" then
        add(lines, "\nWeapon reward: Saint Olms. Veteran +2 awards a Perfected weapon; +0 / +1 do not.")
    else
        add(lines, "\nNormal gear: " .. blue .. ". Veteran gear: " .. purple .. ". Jewelry quality can differ with the final encounter's difficulty.")
    end
    add(lines, "\nPossible rewards, not a guaranteed item or drop rate. Named unique items and reward coffers can follow different rules.")
    return table.concat(lines, "\n")
end

function G:BossLoot(instance, encounter, difficulty)
    local data = instance and self.loot and self.loot[instance.id]
    local boss = data and encounter and data.bosses[encounter.id]
    if not boss then return "Loot information is not yet available for this encounter." end
    if data.rule == "event" then return data.note end
    difficulty = difficulty or "Normal"
    local lines = {}
    local perfected = data.perfected and difficulty ~= "Normal"
    if data.rule == "dungeon" then
        if boss.kind == "unconfirmed" then
            add(lines, "Bonus / event encounter: its exact item rewards are not confirmed.")
            add(lines, "\nDungeon set pool (not a confirmed drop from this encounter):")
        else
            add(lines, difficulty .. "  /  " .. quality(difficulty))
            add(lines, boss.kind == "final" and "\nRandom weapon or jewelry from:" or "\nRandom set armor from:")
        end
        sets(lines, data, false)
        if boss.kind == "final" and data.monster then
            if difficulty == "Normal" then
                add(lines, "\n" .. data.monster .. " helmet: Veteran only.")
            else
                add(lines, "\nMonster helmet: " .. data.monster .. "  /  " .. purple)
                add(lines, "- Random armor weight: light, medium or heavy.")
                add(lines, "- Matching shoulders come from Undaunted coffers.")
            end
        end
        if boss.kind == "armor" then add(lines, "\nArmor slots vary by boss; the exact slot list is not yet confirmed here.") end
        if difficulty == "Hard Mode" then add(lines, "Hard Mode retains purple dungeon gear; it does not make these drops gold.") end
    elseif data.rule == "cloudrest" then
        if boss.kind == "final" then
            add(lines, difficulty .. "  /  " .. (difficulty == "Normal" and "Non-perfected" or "Perfected") .. " sets")
            sets(lines, data, perfected)
            add(lines, "\n+0: weapons.\n+1: weapons and armor.")
            add(lines, "+2: adds " .. (difficulty == "Normal" and blue or purple) .. " jewelry.")
            add(lines, "+3: jewelry becomes " .. (difficulty == "Normal" and purple or gold) .. ".")
            add(lines, "The + number counts side bosses included in Z'Maja's fight.")
        else
            add(lines, "Side-boss set armor  /  " .. quality(difficulty))
            sets(lines, data, false)
            add(lines, "\nSide-boss gear is non-perfected, including on Veteran.")
        end
    elseif data.rule == "asylum-sanctorium" then
        if boss.kind ~= "final" then
            add(lines, "Asylum weapon rewards come from defeating Saint Olms.")
            add(lines, "Leaving this saint alive adds him to Olms' fight and changes its rewards.")
        else
            add(lines, "Asylum weapon  /  " .. quality(difficulty))
            add(lines, difficulty == "Normal" and "Non-perfected weapon sets:" or "Veteran +0 / +1: non-perfected. Veteran +2: Perfected weapon.")
            sets(lines, data, difficulty == "Hard Mode")
            add(lines, "\n+2 means fighting Olms with both Llothis and Felms alive. Additional Clockwork City set rewards depend on the number of allies.")
        end
    else
        add(lines, "Trial set pool  /  " .. quality(difficulty) .. " gear")
        sets(lines, data, perfected)
        if boss.kind == "unconfirmed" then
            add(lines, "\nThis bonus encounter's exact gear rewards are not confirmed.")
        else
            add(lines, "\nThe exact weapon, armor and jewelry slots awarded by this boss are not fully verified.")
        end
        if boss.kind == "final" and difficulty == "Hard Mode" then add(lines, "Final Veteran Hard Mode reward: " .. gold .. " jewelry.") end
    end
    add(lines, "\nItems are random within their eligible pool. Named unique drops are not yet listed.")
    return table.concat(lines, "\n")
end
