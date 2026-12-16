-- Only the two fold states may be character-specific. All tracked data remains shared.
local A=ALTHarvestItems
function A:WindowProfileState()
    self.db.windowProfiles=self.db.windowProfiles or {perCharacter=false,characters={},global={
        minimized=self.db.ui.minimized==true,surveyMinimized=self.db.ui.surveyMinimized==true}}
    return self.db.windowProfiles
end
function A:ActiveWindowProfile()
    local state=self:WindowProfileState()
    local id=GetCurrentCharacterId and GetCurrentCharacterId()
    if state.perCharacter and id then
        id=tostring(id)
        if not state.characters[id] then state.characters[id]={minimized=state.global.minimized,surveyMinimized=state.global.surveyMinimized} end
        return state.characters[id]
    end
    return state.global
end
function A:SaveWindowProfile()
    local profile=self:ActiveWindowProfile()
    profile.minimized=self.db.ui.minimized==true
    profile.surveyMinimized=self.db.ui.surveyMinimized==true
end
local migrate=A.Migrate
function A:Migrate()
    migrate(self)
    if self:WindowProfileState().perCharacter then
        local profile=self:ActiveWindowProfile()
        self.db.ui.minimized=profile.minimized==true
        self.db.ui.surveyMinimized=profile.surveyMinimized==true
    else self:SaveWindowProfile() end
end
for _,method in ipairs({'ToggleMinimized','ToggleSurveyMinimized'}) do
    local original=A[method]
    A[method]=function(self,...)
        local result=original(self,...); self:SaveWindowProfile(); return result
    end
end
function A:SetCharacterWindowMode(enabled)
    self:SaveWindowProfile()
    self:WindowProfileState().perCharacter=enabled==true
    local target=self:ActiveWindowProfile()
    local main,survey=target.minimized==true,target.surveyMinimized==true
    if self.window and (self.db.ui.minimized==true)~=main then self:ToggleMinimized()
    else self.db.ui.minimized=main end
    if self.surveyWindow and (self.db.ui.surveyMinimized==true)~=survey then self:ToggleSurveyMinimized()
    else self.db.ui.surveyMinimized=survey end
    self:SaveWindowProfile()
    if self.mainSettings then self:RefreshMainSettings() end
end
local refresh=A.RefreshMainSettings
function A:RefreshMainSettings()
    refresh(self)
    if self.mainSettings.characterWindows then
        self.mainSettings.characterWindows:SetText(self:T('WINDOW_CHARACTER_MODE')..': '..self:T(self:WindowProfileState().perCharacter and 'ON' or 'OFF'))
    end
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self)
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsWindowProfile',EVENT_PLAYER_DEACTIVATED,function() self:SaveWindowProfile() end)
end
