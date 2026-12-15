local XUiPanelRecommendBase = require("XUi/XUiPurchase/XUiPanelRecommend/XUiPanelRecommendBase")
local XUiPanelRecommendItem = require("XUi/XUiPurchase/XUiPanelRecommend/XUiPanelRecommendItem/XUiPanelRecommendItem")

---@class XUiPanelRecommendSeasonCard : XUiPanelRecommendBase 季卡推荐位
local XUiPanelRecommendSeasonCard = XClass(XUiPanelRecommendBase, "XUiPanelRecommendSeasonCard")

function XUiPanelRecommendSeasonCard:SetUi(ui)
    XUiPanelRecommendBase.SetUi(self, ui)
    if XOverseaManager.IsENRegion() then
        self:InitEnPanels()
        return
    end

    -- 背景和价格区域是两个独立按钮，分别注册购买回调。
    self._BuyItem = XUiPanelRecommendItem.New(self.UiPurchaseCommonBtn)
    self.BtnBuy:AddEventListener(function() self:OnBtnBuyClicked() end)
    self.UiPurchaseCommonBtn:AddEventListener(function() self:OnBtnBuyClicked() end)
    if self.BtnHelp then
        self.BtnHelp:AddEventListener(function() self:OnBtnHelpClick() end)
    end
end

function XUiPanelRecommendSeasonCard:SetData(data, skipFunc, buyFinished)
    self.Recommend = data
    self.SkipFunc = skipFunc
    self.BuyFinished = buyFinished

    if XOverseaManager.IsENRegion() then
        self:RefreshEnPanels()
        return
    end

    local package = data:GetPurchasePackage()[1]
    local isSellOut = package ~= nil and package:GetIsSellOut()
    self.ImgSellOut.gameObject:SetActiveEx(isSellOut)
    local buttonState = isSellOut and CS.UiButtonState.Disable or CS.UiButtonState.Normal
    self.BtnBuy:SetButtonState(buttonState)
    self.UiPurchaseCommonBtn:SetButtonState(buttonState)
    if package then
        self._BuyItem:Update(package)
    end
end

function XUiPanelRecommendSeasonCard:InitEnPanels()
    -- 英文服的 A/C 按钮分别由两个子面板收集，根 UiObject 没有价格按钮和售罄图。
    self._EnPanels = { {}, {} }
    XUiHelper.InitUiClass(self._EnPanels[1], self.PanelDetailYK)
    XUiHelper.InitUiClass(self._EnPanels[2], self.PanelDetailLB)
    self._EnPanels[1].BuyButton = self._EnPanels[1].UiPurchaseCommonBtn
    self._EnPanels[2].BuyButton = self._EnPanels[2].BtnBuyLB

    for index, panel in ipairs(self._EnPanels) do
        panel.BuyItem = XUiPanelRecommendItem.New(panel.BuyButton)
        panel.BuyButton:AddEventListener(function()
            self:OnBtnBuyClicked(index)
        end)
        panel.BtnHelp.gameObject:SetActiveEx(true)
        panel.BtnHelp:AddEventListener(function()
            self:OnBtnHelpClick(index)
        end)
        if not XTool.UObjIsNil(panel.BtnGift1) then
            panel.BtnGift1:AddEventListener(function()
                local itemId = CS.XGame.ClientConfig:GetInt(index == 2 and "SeasonCardCItemId" or "SeasonCardItemId")
                XLuaUiManager.Open("UiTip", itemId, true, self.RootUi.Name)
            end)
        end
        if not XTool.UObjIsNil(panel.BtnGift2) then
            panel.BtnGift2:AddEventListener(function()
                local package = self.Recommend:GetPurchasePackage()[index]
                local rewardGoodsList = package and package:GetRewardGoodsList()
                local blackCardReward = rewardGoodsList and rewardGoodsList[1]
                if blackCardReward then
                    XLuaUiManager.Open("UiTip", blackCardReward, true, self.RootUi.Name)
                end
            end)
        end
    end
end

function XUiPanelRecommendSeasonCard:RefreshEnPanels()
    local packages = self.Recommend:GetPurchasePackage()
    for index, panel in ipairs(self._EnPanels) do
        local package = packages[index]
        panel.BuyButton.gameObject:SetActiveEx(package ~= nil)
        if package then
            local isSellOut = package:GetIsSellOut()
            panel.BuyItem:Update(package)
            panel.BuyButton:SetButtonState(isSellOut and CS.UiButtonState.Disable or CS.UiButtonState.Normal)
            panel.BuyItem.TxtSoldOut.gameObject:SetActiveEx(isSellOut)
            panel.BuyItem.TxtOwned.gameObject:SetActiveEx(false)
        end
    end
end

function XUiPanelRecommendSeasonCard:OnBtnBuyClicked(index)
    local package = self.Recommend:GetPurchasePackage()[index or 1]
    if not package then
        XUiManager.TipText("PurchaseNotBuy")
        return
    end
    self:OnClickPackage(package)
end

function XUiPanelRecommendSeasonCard:OnBtnHelpClick(index)
    local textCode = "PurchaseSeasonCardDesc"
    if XOverseaManager.IsENRegion() and index then
        if index == 1 then
            textCode = "PurchaseSeasonCardADesc"
        elseif index == 2 then
            textCode = "PurchaseSeasonCardCDesc"
        else
            XLog.Error("英文服季卡缺少帮助文本逻辑。index：" .. index)
        end
    end
    XUiManager.UiFubenDialogTip("", XUiHelper.GetText(textCode))
end

return XUiPanelRecommendSeasonCard
