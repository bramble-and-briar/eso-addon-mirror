-- Native keybinding navigation and an opt-in import offer for new installations.
local A=ALTHarvestItems
function A:OpenNativeKeybindings()
 self:CloseAllDialogs()
 local function selectBindings()
  local menu=ZO_GameMenu_InGame and ZO_GameMenu_InGame.gameMenu
  local parent=menu and menu.headerControls[GetString(SI_GAME_MENU_CONTROLS)]
  for _,node in ipairs(parent and parent:GetChildren() or {}) do
   local data=node:GetData()
   if data and data.name==GetString(SI_GAME_MENU_KEYBINDINGS) then node:GetTree():SelectNode(node);return end
  end
  self:Say(self:T('SET_KEYBINDS_HELP'))
 end
 if SCENE_MANAGER:GetScene('gameMenuInGame'):GetState()==SCENE_SHOWN then selectBindings()
 else SCENE_MANAGER:CallWhen('gameMenuInGame',SCENE_SHOWN,selectBindings);SCENE_MANAGER:Show('gameMenuInGame') end
end
function A:ShowSetupImport()
 if self.db.ui.setupImportState~='pending' or not self.db.languageChosen
  or self:TopDialog() or ZO_Dialogs_IsShowingDialog() then return end
 self.db.ui.setupImportState='offered'
 local w=WINDOW_MANAGER:CreateTopLevelWindow('ALTHISetupImport');self.setupImportWindow=w
 w:SetDimensions(700,300);w:SetAnchor(CENTER,GuiRoot,CENTER,0,0);w:SetMouseEnabled(true);w:SetClampedToScreen(true);self:Backdrop(w)
 local title=self:Label(w,'ZoFontWinH3');title:SetDimensions(630,32);title:SetAnchor(TOPLEFT,w,TOPLEFT,24,18);title:SetText(self:T('SET_IMPORT'))
 local ready=self.goldHistoryLib~=nil
 local label=self:Label(w,'ZoFontGame');label:SetDimensions(650,176);label:SetMaxLineCount(7);label:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
 label:SetAnchor(TOPLEFT,w,TOPLEFT,24,62)
 label:SetText(self:T('SET_IMPORT_INTRO')..'\n\n'..self:T(ready and 'GOLD_IMPORT_HELP' or 'GOLD_IMPORT_UNAVAILABLE'))
 local import=self:MenuButton(w,self:T('SET_IMPORT_NOW'),300,function()
  self.db.ui.setupImportState='done';self:CloseDialog(w);self:StartGoldImport()
 end);import:SetAnchor(BOTTOMLEFT,w,BOTTOMLEFT,24,-22);import:SetEnabled(ready)
 local later=self:MenuButton(w,self:T('SET_IMPORT_LATER'),300,function() self.db.ui.setupImportState='done';self:CloseDialog(w) end)
 later:SetAnchor(BOTTOMRIGHT,w,BOTTOMRIGHT,-24,-22);w.import=import;w.later=later
 self:CloseIcon(w);self:ShowDialog(w)
end
local initialize=A.Initialize
function A:Initialize()
 initialize(self)
 EVENT_MANAGER:RegisterForEvent('ALTHISetupImport',EVENT_PLAYER_ACTIVATED,function() self:ShowSetupImport() end)
end
