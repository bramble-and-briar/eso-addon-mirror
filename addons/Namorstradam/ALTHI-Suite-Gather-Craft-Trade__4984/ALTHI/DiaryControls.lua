-- Explicit book foreground layers, native book fonts and safe close access.
local A=ALTHarvestItems
function A:CloseFieldDiary()
    local w=self.diaryWindow
    if not w or w:IsHidden() then return false end
    w.search:LoseFocus()
    self:CloseDialog(w)
    -- Our own window can still be hidden if a scene manager did not accept it.
    if not w:IsHidden() then w:SetHidden(true); self:RefreshDialogActionLayer() end
    return true
end
function A:HandleDiaryCloseAction()
    if self:TopDialog()~=self.diaryWindow or not self.diaryWindow then return false end
    if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() then return false end
    return self:CloseFieldDiary()
end
function A:InstallDiaryModeEscape()
    if not ZO_PreHook then return end
    if not self.diaryModeGlobalHook and type(ZO_SceneManager_ToggleUIModeBinding)=='function' then
        ZO_PreHook('ZO_SceneManager_ToggleUIModeBinding',function() return self:HandleDiaryCloseAction() end)
        self.diaryModeGlobalHook=true
    end
    if not self.diaryModeMethodHook and SCENE_MANAGER and type(SCENE_MANAGER.OnToggleUIModeBinding)=='function' then
        ZO_PreHook(SCENE_MANAGER,'OnToggleUIModeBinding',function() return self:HandleDiaryCloseAction() end)
        self.diaryModeMethodHook=true
    end
end
local function bookFont(control,face,fallbackSize)
    if not face or face=='' then return end
    local size=fallbackSize
    if control.GetFontSize then size=control:GetFontSize() or size end
    local font=ZO_CreateFontString and ZO_CreateFontString(face,size,FONT_STYLE_NORMAL) or face..'|'..size
    control:SetFont(font); control:SetStyleColor(0,0,0,0)
end
local style=A.StyleDiaryBook
function A:StyleDiaryBook(w)
    style(self,w)
    -- Layer order is explicit, rather than relying on defaults/negative levels.
    w.book:SetDrawLayer(DL_BACKGROUND); w.book:SetDrawLevel(0)
    for _,tab in ipairs(w.tabs) do
        tab:SetDrawLayer(DL_CONTROLS); tab:SetDrawLevel(10)
        tab:SetHidden(false); tab:SetAlpha(1)
        tab.paper:SetDrawLayer(DL_CONTROLS); tab.paper:SetDrawLevel(10); tab.paper:SetHidden(false)
        tab.bookmarkIcon:SetDrawLayer(DL_OVERLAY); tab.bookmarkIcon:SetDrawLevel(11)
        tab.bookmarkIcon:SetHidden(false); tab.bookmarkIcon:SetAlpha(1)
    end
    local titleFace,_,_,bodyFace
    if GetBookMediumFontInfo and BOOK_MEDIUM_YELLOWED_PAPER then
        titleFace,_,_,bodyFace=GetBookMediumFontInfo(BOOK_MEDIUM_YELLOWED_PAPER,false)
    end
    for _,control in ipairs({w.title,w.itemTitle,w.bestLabel}) do bookFont(control,titleFace,24) end
    for _,control in ipairs({w.subtitle,w.searchLabel,w.origin,w.pending,w.page,w.note}) do bookFont(control,bodyFace,18) end
    for _,row in ipairs(w.rows) do bookFont(row.label,bodyFace,18) end
    for _,card in ipairs(w.cards) do
        bookFont(card.area,titleFace,18); bookFont(card.rate,bodyFace,18); bookFont(card.detail,bodyFace,16)
    end
    w.closeWord=self:MenuButton(w,self:T('DIARY_CLOSE'),140,function() self:CloseFieldDiary() end)
    w.closeWord:SetAnchor(TOPRIGHT,w,TOPRIGHT,-40,w.diaryPageTop-48)
    w.closeWord:SetDrawLayer(DL_OVERLAY); w.closeWord:SetDrawLevel(12)
    w.closeWord:SetNormalFontColor(0.95,0.87,0.68,1)
    w.closeIcon:SetHandler('OnClicked',function() self:CloseFieldDiary() end)
    w.search:SetHandler('OnEscape',function() self:CloseFieldDiary() end)
end
local open=A.OpenFieldDiary
function A:OpenFieldDiary()
    open(self); self:InstallDiaryModeEscape()
end
