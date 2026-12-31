local ACUR = AntiquityCurator

-- Every chat line the addon prints goes through here, so each one says which
-- addon it is from: "[Antiquity Curator] ...".
function ACUR.Say(text)
    CHAT_ROUTER:AddSystemMessage(ACUR.COLOR.head .. "[" .. GetString(SI_ACUR_TITLE) .. "]" .. ACUR.COLOR.r .. " " .. text)
end
