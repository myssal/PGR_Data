local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

---@class XUiActivityEntryCharacterStory : XUiActivityEntryBase
local XUiActivityEntryCharacterStory = XClass(XUiActivityEntryBase, "XUiActivityEntryCharacterStory")

function XUiActivityEntryCharacterStory:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    self.BtnGoCharacterFile.CallBack = handler(self, self.OnBtnGoCharacterFileClick)
    self.BtnGoDate.CallBack = handler(self, self.OnBtnGoStoryClick)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

function XUiActivityEntryCharacterStory:OnShowContent()
    self._CharacterId = tonumber(self.Config.SubTableKey)
    local activityId = XFubenNewCharConfig.GetActivityIdByCharacterId(self._CharacterId)
    local isRed = XRedPointConditions.Check(XRedPointConditions.Types.CONDITION_KOROMCHARACTIVITYMAINRED, activityId)
    self.BtnGoCharacterFile:ShowReddot(isRed)
end

function XUiActivityEntryCharacterStory:OnBtnGoCharacterFileClick()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.NewCharAct) then
        return
    end

    local activityId = XFubenNewCharConfig.GetActivityIdByCharacterId(self._CharacterId)
    if not XTool.IsNumberValid(activityId) then
        return
    end
    
    if not XDataCenter.FubenNewCharActivityManager.CheckActivityIsOpenByCharacterId(self._CharacterId) then
        XUiManager.TipText("RougeLikeNotInActivityTime")
        return
    end
    XDataCenter.FubenNewCharActivityManager.SkipToActivityMain(activityId)
end

function XUiActivityEntryCharacterStory:OnBtnGoStoryClick()
    XMVCA.XFavorability:OpenUiStory(self._CharacterId, XEnumConst.Favorability.FavorabilityStoryEntranceType.Other)
end

function XUiActivityEntryCharacterStory:OnDisposeExtra()
    self.BtnGoCharacterFile.CallBack = nil
    self.BtnGoDate.CallBack = nil
end

return XUiActivityEntryCharacterStory
