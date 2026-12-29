-- Temporary skill edits: never write to saved setup tables.
local RMS = RobusMatrixschrank
local edits = setmetatable({}, {__mode = "k"})
local function copy(t)
    local result = {}
    for k,v in pairs(t or {}) do result[k] = type(v)=="table" and copy(v) or v end
    return result
end
function RMS.GetEffectiveSkillSetup(setup)
    local edit = setup and edits[setup]
    if not edit then return setup end
    local view = {}
    for k,v in pairs(setup) do view[k]=v end
    for k,v in pairs(edit.bars) do view[k]=v end
    view.skillsSaved=true
    return view
end
function RMS.ClearTemporarySkills(setup)
    if setup then edits[setup]=nil end
end
function RMS.SetTemporarySkill(index,row,column,data)
    local setup=RMS.GetSetup(index)
    if not setup or not setup.skillsSaved or (row~=1 and row~=2) or column<1 or column>6 then return false end
    if RMS.isApplyingComplete or RMS.isApplyingSkills or IsUnitInCombat("player") then return false end
    local edit=edits[setup]
    if not edit then
        edit={raid=RMS.GetSelectedRaid(),bars={frontBar=copy(setup.frontBar),backBar=copy(setup.backBar),frontBarData=copy(setup.frontBarData),backBarData=copy(setup.backBarData)}}
        edits[setup]=edit
    end
    local bar=row==1 and "frontBar" or "backBar"
    edit.bars[bar][column]=data.id
    edit.bars[bar.."Data"][column]=copy(data)
    return true
end
function RMS.ReceiveTemporarySkill(index,row,column)
    if type(GetCursorAbilityId)~="function" or type(ClearCursor)~="function" then
        d("RMS Skill: Cursor-API fehlt."); return false
    end
    local id=GetCursorAbilityId()
    if not id or id<=0 then
        if type(GetCursorCraftedAbilityId)=="function" and (GetCursorCraftedAbilityId() or 0)>0 then
            d("RMS Skill: Schriftlehre noch nicht unterstützt.")
        end
        return false
    end
    local texture=RMS.GetAbilityTexture(id)
    if not texture then d("RMS Skill: Kein Symbol für "..id); return false end
    if type(IsAbilityPassive)=="function" and IsAbilityPassive(id) then return false end
    if type(IsAbilityUltimate)=="function" and IsAbilityUltimate(id)~=(column==6) then
        d("RMS Skill: Ultimate-Platz beachten."); return false
    end
    if RMS.SetTemporarySkill(index,row,column,{id=id,name=RMS.GetAbilityDisplayName(id),texture=texture,actionType=ACTION_TYPE_ABILITY or 0,crafted=false}) then
        ClearCursor()
        d("RMS Skill: Temporär geändert - "..RMS.GetAbilityDisplayName(id))
        return true
    end
    d("RMS Skill: Änderung blockiert (Setup oder Kampf).")
    return false
end
local lastRaid
EVENT_MANAGER:RegisterForEvent("RMSTemporarySkills",EVENT_PLAYER_ACTIVATED,function()
    local raid=RMS.DetectCurrentRaid and RMS.DetectCurrentRaid()
    local key=raid and (raid.storageKey or raid.name)
    if lastRaid and lastRaid~=key then
        for setup,edit in pairs(edits) do
            if edit.raid~=RMS.GeneralSettings.storageKey then edits[setup]=nil end
        end
    end
    lastRaid=key
end)
