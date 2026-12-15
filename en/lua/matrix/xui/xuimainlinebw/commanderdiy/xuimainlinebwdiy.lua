local XUiBigWorldDIY = require("XUi/XUiBigWorld/XCommanderDIY/XUiBigWorldDIY")

---@class XUiMainLineBWDIY : XUiBigWorldDIY
local XUiMainLineBWDIY = XMVCA.XBigWorldUI:Register(XUiBigWorldDIY, "UiMainLineBWDIY")

function XUiMainLineBWDIY:GetConfirmPopupUiName()
    return "UiMainLineBWPopupConfirm"
end

---@param isEnterStagePopup boolean|nil 是否主线进关前弹窗入口，该入口禁止返回
function XUiMainLineBWDIY:OnStart(isEnterStagePopup)
    self._IsEnterStagePopup = isEnterStagePopup
    XUiBigWorldDIY.OnStart(self)

    if isEnterStagePopup then
        self.BtnBack.gameObject:SetActiveEx(false)
    end
    self.BtnMainUi.gameObject:SetActiveEx(not isEnterStagePopup and not XMVCA.XBigWorldGamePlay:IsInGame())
    self.BtnChange.gameObject:SetActiveEx(not XMVCA.XBigWorldGamePlay:IsInGame())
    self.TxtTips.text = XUiHelper.GetText("MainLineCommanderDiyTipContent")
end

---主线保存退出使用带手柄按键映射的主线确认框，其余保存流程沿用基类
function XUiMainLineBWDIY:OnBtnBackClick()
    self._Control:AskSaveAndFinishCallBack(function(isSuccess)
        if isSuccess then
            if not XMVCA.XBigWorldCommanderDIY:IsFromOpenGuide() then
                XUiManager.TipMsg(XMVCA.XBigWorldService:GetText("DIYSaveSuccessTip"))
            end
        else
            self._Control:ResetCommanderFashion()
        end
        self:Close()
    end, self:GetConfirmPopupUiName())
end

---主线进关弹窗中，已初始化保存成功后关闭并继续进关；其他入口沿用基类保存逻辑
function XUiMainLineBWDIY:OnBtnSaveClick()
    if not self._IsEnterStagePopup or self._IsFrist then
        XUiBigWorldDIY.OnBtnSaveClick(self)
        return
    end

    self._Control:TrySaveFashionInfo(function(_, isCancel)
        if isCancel then
            return
        end

        if not XMVCA.XBigWorldCommanderDIY:IsFromOpenGuide() then
            XUiManager.TipMsg(XMVCA.XBigWorldService:GetText("DIYSaveSuccessTip"))
        end
        self:Close()
    end, nil, self:GetConfirmPopupUiName())
end

function XUiMainLineBWDIY:_InitFirstPanel()
    if not self._Control:CheckIsInitDIY() then
        self._IsFrist = true
        self.BtnBack.gameObject:SetActiveEx(false)
        self.BtnResetting.gameObject:SetActiveEx(false)
        self.BtnSave:SetNameByGroup(0, XMVCA.XBigWorldService:GetText("DIYFirstConfirmText"))
    else
        self._IsFrist = false
        self.BtnBack.gameObject:SetActiveEx(true)
        self.BtnResetting.gameObject:SetActiveEx(false)
    end
end

function XUiMainLineBWDIY:_ShowPanel()
    if self._Control:CheckIsInitDIY() then
        self:_ShowComponentPanel()
        self:_LoadCurrentModel()
    else
        self:_ShowGenderPanel()
        self:_LoadAllModel()
    end
end

---主线首次选择的男女模型均使用指挥官养成配置的默认形象
function XUiMainLineBWDIY:_LoadAllModel()
    self._ModelHelper:LoadMainLineDefaultModel(XEnumConst.PlayerFashion.Gender.Male)
    self._ModelHelper:PlayAppearAnimation(XEnumConst.PlayerFashion.Gender.Male)
    self._ModelHelper:LoadMainLineDefaultModel(XEnumConst.PlayerFashion.Gender.Female)
    self._ModelHelper:PlayAppearAnimation(XEnumConst.PlayerFashion.Gender.Female)
end

---已初始化时沿用空花共享搭配，未初始化时才使用主线默认涂装所属页签
function XUiMainLineBWDIY:_InitOutfitTab()
    local outfitType

    if self._Control:CheckIsInitDIY() then
        outfitType = self._Control:GetCurrentModifiedOutfitType()
    else
        outfitType = self:_GetConfigOutfitType()
    end

    self.currentOutfitTab = outfitType
    self.PanelOutfitTab:SelectIndex(outfitType, false)
    self:_HandleOutfitTabChanged(outfitType)
end

---@return number 默认涂装所在的搭配页签，未匹配时回退常服
function XUiMainLineBWDIY:_GetConfigOutfitType()
    local gender = self._Control:GetCurrentValidGender()
    local fashionId = XMVCA.XCommander:GetDefaultFashionIdByGenderIdFromCommanderDefaultFashion(gender)

    for index in ipairs(self.outfitButtonList) do
        local config = self._Control:GetDlcPlayerFashionOutfitConfigById(index)

        if config and not XTool.IsTableEmpty(config.AllowFashionIds) then
            for _, allowFashionId in ipairs(config.AllowFashionIds) do
                if allowFashionId == fashionId then
                    return index
                end
            end
        end
    end

    return XEnumConst.PlayerFashion.OutfitType.Normal
end

---主线确认放弃未保存修改后继续切换目标页签，取消时恢复原页签
function XUiMainLineBWDIY:OnOutfitTabChanged(tabIndex)
    if self.currentOutfitTab == tabIndex then
        return
    end

    if self._Control:CheckNeedSyncInfo() then
        self._Control:OpenConfirmDiscardChangesPopup(nil, function(_, isCancel)
            self:_OnMainLineOutfitTabSwitch(tabIndex, isCancel)
        end, self:GetConfirmPopupUiName())
    else
        self:_OnMainLineOutfitTabSwitch(tabIndex, false)
    end
end

function XUiMainLineBWDIY:_OnMainLineOutfitTabSwitch(tabIndex, isCancel)
    if isCancel then
        self.PanelOutfitTab:SelectIndex(self.currentOutfitTab, false)
        return
    end

    self.currentOutfitTab = tabIndex
    self.PanelOutfitTab:SelectIndex(tabIndex, false)
    self:_HandleOutfitTabChanged(tabIndex)
    self._Control:SaveFashionInfo(function()
        XUiManager.TipMsg(XMVCA.XBigWorldService:GetText("OutfitSwitchedSuccessfully"))
    end)
end

return XUiMainLineBWDIY
