---@class XUiSignSeasonCard : XUiNode 季卡购买详情
local XUiSignSeasonCard = XClass(XUiNode, "XUiSignSeasonCard")
local XUiPanelRecommendItem = require("XUi/XUiPurchase/XUiPanelRecommend/XUiPanelRecommendItem/XUiPanelRecommendItem")

function XUiSignSeasonCard:OnStart()
    self._BuyItem = XUiPanelRecommendItem.New(self.UiPurchaseCommonBtn)
    self.UiPurchaseCommonBtn:AddEventListener(function() self:OnBtnBuyClick() end)
    if self.BtnHelp then
        self.BtnHelp:AddEventListener(function() self:OnBtnHelpClick() end)
    end
end

function XUiSignSeasonCard:Refresh(purchaseData, buyCallBack)
    self._PurchaseData = purchaseData
    self._BuyCallBack = buyCallBack
    self._IsEnSeasonCardC = XPurchaseConfigs.CheckSeasonCardCID(purchaseData.Id)
    self:RefreshBuyState()
    if self:IsNodeShow() and not self._IsTimerRunning then
        XScheduleManagerPro.ScheduleForever(self.RefreshBuyState, self, 1000)
        self._IsTimerRunning = true
    end

    local package = XDataCenter.PurchaseManager.GetPurchasePackageById(purchaseData.Id)
    if package then
        self._BuyItem:Update(package)
        self._BuyPrice = self._BuyItem.TxtPrice and self._BuyItem.TxtPrice.text or nil
    else
        self._BuyPrice = nil
    end
    self:RefreshBuyBtnColor()

    -- 季卡图标使用预制资源，点击展示季卡物品详情；规则仍由 BtnHelp 查看。
    if self.BtnGift01 then
        self.BtnGift01:AddEventListener(function()
            local itemId = CS.XGame.ClientConfig:GetInt(self._IsEnSeasonCardC and "SeasonCardCItemId" or "SeasonCardItemId")
            XLuaUiManager.Open("UiTip", itemId, false, self.Parent.Name)
        end, true)
        self.BtnGift01:ShowTag(self._IsSellOut)
    end

    -- 第二个图标是购买时立即获得的黑卡，取礼包即时奖励而非每日奖励。
    local blackCardReward = purchaseData.RewardGoodsList and purchaseData.RewardGoodsList[1]
    if self.BtnGift02 and blackCardReward then
        self.BtnGift02:SetNameByGroup(0, XUiHelper.GetText("PayQuickBuyNumber", blackCardReward.Count))
        self.BtnGift02:AddEventListener(function()
            XLuaUiManager.Open("UiTip", blackCardReward, false, self.Parent.Name)
        end, true)
        self.BtnGift02:ShowTag(self._IsSellOut)
    end

    if self.TxtNum then
        self.TxtNum.text = CS.XGame.ClientConfig:GetInt(self._IsEnSeasonCardC and "SeasonCardCTotalReward" or "SeasonCardTotalReward")
    end
    if self.Text01 then
        self.Text01.text = XUiHelper.GetText("SeasonCardBuyDesc1")
    end
    if self.Text02 then
        self.Text02.text = self._IsEnSeasonCardC and purchaseData.Desc or XUiHelper.GetText("SeasonCardBuyDesc2")
    end
end

-- 复用采购详情的虹卡余额上色逻辑；父界面在虹卡数量变化时会调用此方法。
function XUiSignSeasonCard:RefreshBuyBtnColor()
    if not self._PurchaseData or not self._BuyItem or not self._BuyItem.TxtPrice or not self._BuyPrice then
        return
    end
    local data = self._PurchaseData
    self._BuyItem.TxtPrice.text = self.Parent:GetConsumePriceColorText(data.ConsumeId, self._BuyPrice)
end

function XUiSignSeasonCard:RefreshBuyState()
    if not self._PurchaseData then
        return
    end
    self.Parent:RefreshBuyButtonStatus(true)
    local data = self._PurchaseData
    local now = XTime.GetServerNowTimestamp()
    local isOutsideSaleTime = (data.TimeToShelve and data.TimeToShelve > 0 and now < data.TimeToShelve)
        or (data.TimeToUnShelve and data.TimeToUnShelve > 0 and now >= data.TimeToUnShelve)
        or (data.TimeToInvalid and data.TimeToInvalid > 0 and now >= data.TimeToInvalid)
    local isSellOut = not self.Parent._CanBuy or self.Parent._IsLock or data.IsSoldOut or isOutsideSaleTime
    if isSellOut ~= self._IsSellOut then
        self._IsSellOut = isSellOut
        self.UiPurchaseCommonBtn:SetButtonState(isSellOut and CS.UiButtonState.Disable or CS.UiButtonState.Normal)
        if self.BtnGift01 then
            self.BtnGift01:ShowTag(isSellOut)
        end
        if self.BtnGift02 then
            self.BtnGift02:ShowTag(isSellOut)
        end
    end
end

function XUiSignSeasonCard:OnEnable()
    if not self._PurchaseData then
        return
    end
    self:RefreshBuyState()
    if not self._IsTimerRunning then
        XScheduleManagerPro.ScheduleForever(self.RefreshBuyState, self, 1000)
        self._IsTimerRunning = true
    end
end

function XUiSignSeasonCard:OnDisable()
    if self._IsTimerRunning then
        XScheduleManagerPro.UnSchedule(self.RefreshBuyState, self)
        self._IsTimerRunning = false
    end
end

function XUiSignSeasonCard:OnDestroy()
    self:OnDisable()
end

function XUiSignSeasonCard:OnBtnBuyClick()
    self:RefreshBuyState()
    if not self._IsSellOut and self._BuyCallBack then
        self._BuyCallBack()
    end
end

function XUiSignSeasonCard:OnBtnHelpClick()
    local textKey = "PurchaseSeasonCardDesc"
    if XOverseaManager.IsENRegion() then
        textKey = self._IsEnSeasonCardC and "PurchaseSeasonCardCDesc" or "PurchaseSeasonCardADesc"
    end
    XUiManager.UiFubenDialogTip("", XUiHelper.GetText(textKey))
end

return XUiSignSeasonCard
