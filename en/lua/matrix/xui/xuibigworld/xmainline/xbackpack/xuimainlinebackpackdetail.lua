---@class XUiMainLineBackpackDetail : XUiNode
---@field TxtItem UnityEngine.UI.Text
---@field TxtNumber UnityEngine.UI.Text
---@field RImgIcon UnityEngine.UI.RawImage
---@field TxtExp UnityEngine.UI.Text
---@field TxtDetail UnityEngine.UI.Text
---@field PanelConsume UnityEngine.RectTransform
---@field ItemObtain UnityEngine.RectTransform
---@field PanelMax UnityEngine.RectTransform
---@field BtnEquip XUiComponent.XUiButton
---@field BtnUse XUiComponent.XUiButton
---@field _Control XMainLineBWItemControl
---@field Parent XUiMainLineBackpack
local XUiMainLineBackpackDetail = XClass(XUiNode, "XUiMainLineBackpackDetail")

-- region 生命周期

function XUiMainLineBackpackDetail:OnStart()
    self._ItemId = 0
    local txtNumberGift = self.Transform:FindTransform("TxtNumberGift")
    if txtNumberGift then
        self.TxtNumberGift = txtNumberGift:GetComponent(typeof(CS.UnityEngine.UI.Text))
        self.TxtNumberGift.gameObject:SetActiveEx(false)

        local btnTip = txtNumberGift:FindTransform("Image")
        if btnTip then
            self.BtnTip = btnTip:GetComponent(typeof(CS.UnityEngine.UI.Button))
        end

        self.PanelGiftTips = txtNumberGift:FindTransform("PanelGiftTips")
        if self.PanelGiftTips then
            self.PanelGiftTips.gameObject:SetActiveEx(false)

            local txtGiftTips = self.PanelGiftTips:FindTransform("TxtGiftTips")
            if txtGiftTips then
                self.TxtGiftTips = txtGiftTips:GetComponent(typeof(CS.UnityEngine.UI.Text))
                self.TxtGiftTips.text = XUiHelper.GetText("MainLineBackpackGiftTips")
            end
        end
    end
    self:_RegisterButtonClicks()
end

function XUiMainLineBackpackDetail:OnEnable()
    self:_RegisterSchedules()
    self:_RegisterListeners()
    self:_RegisterRedPointEvents()
end

function XUiMainLineBackpackDetail:OnDisable()
    self:_RemoveSchedules()
    self:_RemoveListeners()
end

function XUiMainLineBackpackDetail:OnDestroy()

end

-- endregion

-- region 按钮事件

function XUiMainLineBackpackDetail:OnBtnEquipClick()
    XLuaUiManager.Open("UiMainLineEquipCostPopup", self._ItemId)
end

function XUiMainLineBackpackDetail:OnBtnUseClick()
    if not self._Control:CanOperateItem(self._ItemId) then
        return
    end

    self._Control:SendUesItemCmd(self._ItemId, 1)
    self.Parent:Close()
end

function XUiMainLineBackpackDetail:OnBtnTipClick()
    if self.PanelGiftTips then
        self._IsGiftTipsShow = not self._IsGiftTipsShow
        self.PanelGiftTips.gameObject:SetActiveEx(self._IsGiftTipsShow or false)
    end
end

-- endregion

function XUiMainLineBackpackDetail:Refresh(itemParams, goodsParams)
    if self.PanelGiftTips then
        self._IsGiftTipsShow = false
        self.PanelGiftTips.gameObject:SetActiveEx(false)
    end

    local itemId = itemParams.TemplateId
    local worldDesc = goodsParams.WorldDesc
    local desc = goodsParams.Description
    local count = itemParams.Count or 0
    local useType = XMVCA.XMainLineBWItem:GetUseTypeByIdFromDlcMainlineQuestItem(itemId)
    local maxCount = XMVCA.XMainLineBWItem:GetMaxCountByIdFromDlcMainlineQuestItem(itemId)
    local isShowMaxTag = XMVCA.XMainLineBWItem:GetIsShowMaxCountByIdFromDlcMainlineQuestItem(itemId)

    self._ItemId = itemId
    self.TxtItem.text = goodsParams.Name
    self.TxtNumber.text = tostring(math.min(count, maxCount))

    if self.TxtNumberGift then
        local extraTempCount = self._Control:GetBackpackItemExtraTempCount(itemId)
        self.TxtNumberGift.text = tostring(extraTempCount)
        self.TxtNumberGift.gameObject:SetActiveEx(extraTempCount > 0)
    end

    local agency = XMVCA.XBigWorldGamePlay:GetCurrentAgency()
    local qualityBgPath = agency:GetString("MainLineBackpackQualityBg" .. tostring(goodsParams.Quality))

    if not string.IsNilOrEmpty(qualityBgPath) then
        self.QualityBg:SetRawImage(qualityBgPath)
    end

    if self.PanelMax then
        self.PanelMax.gameObject:SetActiveEx(maxCount <= count and isShowMaxTag)
    end

    if string.IsNilOrEmpty(desc) then
        self.TxtDetail.gameObject:SetActiveEx(false)
    else
        self.TxtDetail.text = XUiHelper.ReplaceTextNewLine(desc)
        self.TxtDetail.gameObject:SetActiveEx(true)
    end
    if string.IsNilOrEmpty(desc) then
        self.ItemObtain.gameObject:SetActiveEx(false)
    else
        self.TxtExp.text = XUiHelper.ReplaceTextNewLine(worldDesc)
        self.ItemObtain.gameObject:SetActiveEx(true)
    end

    self.RImgIcon:SetRawImage(goodsParams.Icon)
    self.BtnEquip.gameObject:SetActiveEx(XMVCA.XMainLineBWItem:CheckItemCanEquip(itemId))
    self.BtnUse.gameObject:SetActiveEx(useType == XMVCA.XMainLineBWItem.ItemUseType.BackpackAndQuickBar)
    self:_RefreshButtonState()
end

--- 播放详情展开动画（节点：PanelItemDetail/Animation/Enable）
function XUiMainLineBackpackDetail:PlayEnableAnimation()
    self:PlayAnimation("Enable")
end

--- 使用动画播放中所有道具均不可操作；选中道具在CD中时同样置灰
function XUiMainLineBackpackDetail:_RefreshButtonState()
    local isDisable = not self._Control:CanOperateItem(self._ItemId)
    self.BtnUse:SetDisable(isDisable, not isDisable)
end

-- region 私有方法

function XUiMainLineBackpackDetail:_RegisterButtonClicks()
    -- 在此处注册按钮事件
    self.BtnEquip:AddEventListener(Handler(self, self.OnBtnEquipClick))
    self.BtnUse:AddEventListener(Handler(self, self.OnBtnUseClick))
    if self.BtnTip then
        XUiHelper.RegisterClickEvent(self, self.BtnTip, self.OnBtnTipClick)
    end
end

function XUiMainLineBackpackDetail:_RegisterSchedules()
    -- 在此处注册定时器
end

function XUiMainLineBackpackDetail:_RemoveSchedules()
    -- 在此处移除定时器
end

function XUiMainLineBackpackDetail:_RegisterListeners()
    -- 在此处注册事件监听
end

function XUiMainLineBackpackDetail:_RemoveListeners()
    -- 在此处移除事件监听
end

function XUiMainLineBackpackDetail:_RegisterRedPointEvents()
    -- 在此处注册红点事件
    -- self:AddRedPointEvent(...)
end

-- endregion

return XUiMainLineBackpackDetail
