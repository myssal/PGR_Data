local XUiBigWorldDIY = require("XUi/XUiBigWorld/XCommanderDIY/XUiBigWorldDIY")

---@class XUiMainLineBWDIY : XUiBigWorldDIY
local XUiMainLineBWDIY = XMVCA.XBigWorldUI:Register(XUiBigWorldDIY, "UiMainLineBWDIY")

function XUiMainLineBWDIY:OnStart(forceFirst)
    XUiBigWorldDIY.OnStart(self)
    self.TxtTips.text = XUiHelper.GetText("MainLineCommanderDiyTipContent")
end

function XUiMainLineBWDIY:_InitFirstPanel(forceFirst)
    if forceFirst or not self._Control:CheckIsInitDIY() then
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

function XUiMainLineBWDIY:_ShowPanel(forceFirst)
    if not forceFirst and self._Control:CheckIsInitDIY() then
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

---主线根据默认涂装所属的BigWorldDIYOutfit配置选中对应页签
function XUiMainLineBWDIY:_InitOutfitTab()
    local outfitType = self:_GetConfigOutfitType()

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
        end)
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
