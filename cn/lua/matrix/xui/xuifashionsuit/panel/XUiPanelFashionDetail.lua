---@class XUiPanelFashionDetail: XUiNode
---@field Parent   XUiFashionSuitDetail
---@field _Control XFashionSuitControl
local XUiPanelFashionDetail = XClass(XUiNode, "XUiPanelFashionDetail")
local XUiPanelFashionCardList = require("XUi/XUiFashion/Panel/XUiPanelFashionCardList")

local SkipType = XEnumConst.FashionSuit.SkipType
local PanelStoryTipsBottom = {
    Long = 394,
    Short = 334,
}

function XUiPanelFashionDetail:OnStart(fashionSuitId, skipType, fashionCardListData)
    self._ButtonGroup = require("XUi/XUiFashionSuit/Panel/XUiPanelFashionSuitButtonGroup").New(self.PanelBtnGroup, self)
    self._Helper = self.Parent:GetHelper()
    self._Context = self.Parent:GetContextUi()
    self._FashionCardListData = fashionCardListData
    self._SuitConfig = self._Control:GetFashionSuitById(fashionSuitId)
    self._SuitId = fashionSuitId
    self._SkipType = skipType
    self._UiConfig = self._Control:GetFashionSuitUiConfigById(self._SuitId)
    self._JumptoPointer = self.RImgLogoBg:GetComponent(typeof(CS.XUiPointer))
    self._JumptoPointer:AddPointerClickListener(handler(self, self.OnJumptoPointerClick))
    if fashionCardListData then
        self.PanelFashionCardList = XUiPanelFashionCardList.New(self.PanelFashionList, self, fashionCardListData,
                self._Context.SourceId)  -- 海报列表实例化
    else
        self.PanelFashionList.gameObject:SetActiveEx(false)
    end
    self:InitComponent()
end

function XUiPanelFashionDetail:OnGetLuaEvents()
    return { XEventId.EVENT_WEAPOM_SYM, XEventId.EVENT_CHARACTER_SYN, XEventId.EVENT_LB_UPDATE, XEventId.EVENT_SHOP_BUY_SUCCESS }
end

function XUiPanelFashionDetail:OnNotify(evt, ...)
    if evt == XEventId.EVENT_WEAPOM_SYM or evt == XEventId.EVENT_CHARACTER_SYN
        or evt == XEventId.EVENT_LB_UPDATE or evt == XEventId.EVENT_SHOP_BUY_SUCCESS then
        self:UpdateBuyBtn()
    end
end

function XUiPanelFashionDetail:InitComponent()
    self._ButtonGroup:InitContext(self._Context, self._Helper)
end

function XUiPanelFashionDetail:UpdateGroupSales(id)
    local isVisible = XMVCA.XFashionSuit:IsAllowGroupSales(id)
    local offsetMin = self.PanelStoryTips.transform.offsetMin
    offsetMin.y = isVisible and PanelStoryTipsBottom.Long or PanelStoryTipsBottom.Short
    self.PanelStoryTips.transform.offsetMin = offsetMin
    local skipUpdateView = true
    if self._RecordId then
        skipUpdateView = self._RecordId == id
    end
    self._RecordId = id
    self._ButtonGroup:SetBtnBuySuitVisible(isVisible, skipUpdateView, self._FashionCardListData)
end

function XUiPanelFashionDetail:UpdateFashionDetail()
    self.TxtFashionName.text = self._Helper:GetName()
    self.TxtCharacterName.text = self._Helper:GetCharacterName()
    self.ImgTagNew.gameObject:SetActiveEx(self._Helper:IsTagNewVisible())
    self.TxtSuitName.text = self._SuitConfig.Name
    self.RImgSuitIcon:SetRawImage(self._UiConfig.SuitBanner)
    self.TxtStoryTips.text = self._Helper:GetDesc()
end

function XUiPanelFashionDetail:SelectFashionCard(fashionId)
    if self.PanelFashionCardList then
        self.PanelFashionCardList:SelectFashionCard(fashionId)
    end
end

function XUiPanelFashionDetail:UpdateJumptoBtn()
    self.BtnJumpto.gameObject:SetActiveEx(self._SkipType ~= SkipType.SuitMain)
end

function XUiPanelFashionDetail:OnJumptoPointerClick()
    if self._SkipType == SkipType.SuitMain then
        return
    end
    local fashionId = self._Context.FashionId or self._Context.FashionGroup.FashionId
    local suitId = self._SuitId
    XScheduleManager.ScheduleNextFrame(function()
        XLuaUiManager.PopThenOpen("UiFashionSuitMain", suitId, fashionId)
    end)
end

-- 因为PanelGift在界面的布局发生调整（锚点位于左下），ShowGift具体逻辑移到外面写
function XUiPanelFashionDetail:ShowGift()
    -- 购买回调沿用此入口，由外层界面刷新赠品。
    self.Parent:ShowGift()
end

function XUiPanelFashionDetail:ApplyGroupSalesState(isVisible, isEnable)
    local isOpen = isVisible and isEnable
    if isOpen then
        self._Context:SwitchToGroup()
    else
        self._Context:SwitchToSingle()
    end
    self._Helper:SetGroupSales(isOpen)
    self:UpdateBuyBtn()
    if self.PanelFashionCardList then
        self.PanelFashionCardList:RefreshGroupSalesState(isEnable)
    end
end

function XUiPanelFashionDetail:SetGroupSales(isVisible, isEnable)
    self:ApplyGroupSalesState(isVisible, isEnable)
    self.Parent:UpdateView()
end

function XUiPanelFashionDetail:UpdateBuyBtn()
    self._ButtonGroup:UpdateBuyBtn()
end

function XUiPanelFashionDetail:RegisterTimerFun(id, fun)
    self.Parent:RegisterTimerFun(id, fun)
end

function XUiPanelFashionDetail:RemoveTimerFun(id)
    self.Parent:RemoveTimerFun(id)
end
return XUiPanelFashionDetail
