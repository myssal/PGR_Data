local XUiPanelRecommendBase = require("XUi/XUiPurchase/XUiPanelRecommend/XUiPanelRecommendBase")

---@class XUiPanelRecommendComboHelp : XUiPanelRecommendBase
local XUiPanelRecommendComboHelp = XClass(XUiPanelRecommendBase, "XUiPanelRecommendComboHelp")

function XUiPanelRecommendComboHelp:SetUi(ui)
    XUiPanelRecommendBase.SetUi(self, ui)
    XUiHelper.RegisterCommonClickEvent(self, self.BtnHelp, self.OnClickHelp, true, true)
end

function XUiPanelRecommendComboHelp:SetData(data, skipFunc, buyFinished)
    if self.BtnTongBlack then
        XUiPanelRecommendBase.SetData(self, data, skipFunc, buyFinished)
        XUiHelper.RegisterClickEvent(self, self.BtnTongBlack, self.OnClickComboPackage)
        self:RefreshBaselineComboButton()
    else
        self:SetTacticalData(data, skipFunc, buyFinished)
    end
end

function XUiPanelRecommendComboHelp:GetComboPackageData()
    local comboPackageIds = self.Recommend:GetCfgComboPackageIds()
    if XTool.IsTableEmpty(comboPackageIds) then
        XLog.Error("Combo package is not configured, RecommendId: " .. tostring(self.Recommend:GetPurchasePackageId()))
        return nil
    end

    local comboData = self.PurchaseManager.GetComboPurchaseDataById(comboPackageIds[1])
    if not comboData then
        XLog.Error("Combo package data not found, ComboPackageId: " .. tostring(comboPackageIds[1]))
    end
    return comboData
end

function XUiPanelRecommendComboHelp:RefreshBaselineComboButton()
    local comboData = self:GetComboPackageData()
    if not comboData then
        self.BtnTongBlack.gameObject:SetActiveEx(false)
        return
    end

    -- 礼包全部售罄时保留按钮，置灰并显示“已售罄”
    -- BtnTongBlack 绑定的是节点而非组件，按钮态需显式取 XUiButton
    local isSoldOut = comboData.IsSoldOut
    local uiButton = self.BtnTongBlack:GetComponent(typeof(CS.XUiComponent.XUiButton))
    self.BtnTongBlack.gameObject:SetActiveEx(true)
    uiButton:SetDisable(isSoldOut)
    self:ShowBuyBtnSoldOutOrOwned(self.BtnTongBlack.transform, isSoldOut)

    local uiObject = self.BtnTongBlack:GetComponent(typeof(CS.UiObject))
    local priceText = uiObject:GetObject("TxtPrice", false)
    priceText.text = tostring(comboData.Price)
end

function XUiPanelRecommendComboHelp:SetTacticalData(data, skipFunc, buyFinished)
    self.Recommend = data
    self.SkipFunc = skipFunc
    self.BuyFinished = buyFinished
    XUiHelper.RegisterClickEvent(self, self.BtnBuy, self.OnBtnBuyClicked)
    XUiHelper.RegisterClickEvent(self, self.BtnGiftBuy1, self.OnClickComboPackage)

    local comboData = self:GetComboPackageData()
    self.BtnGiftBuy1:SetDisable(not comboData or comboData.IsSoldOut)
    if comboData then
        local uiObject = self.BtnGiftBuy1.transform:GetComponent(typeof(CS.UiObject))
        local nameText = uiObject:GetObject("TxtName", false)
        local priceText = uiObject:GetObject("TxtPrice", false)
        -- 预制体里该节点已改名为 Txtlimit，UiObject 的键名还是旧名 TxtBuyLimit，取到的就是原价文本节点
        local originalPriceText = uiObject:GetObject("TxtBuyLimit", false)
        local discountText = uiObject:GetObject("TxtDiscountDes", false)
        if nameText then
            nameText.text = comboData.Name
        end
        if priceText then
            priceText.text = comboData.Price
        end
        if originalPriceText then
            originalPriceText.text = tostring(comboData.OriginalPrice)
        end
        if discountText then
            if XOverseaManager.IsTWRegion() then
                discountText.text = XPurchaseConfigs.GetTagDes(comboData.Tag)
            else
                local discount = comboData.Discount or math.floor(comboData.Price / comboData.OriginalPrice * 100)
                discountText.text = XUiHelper.GetDiscountTextV2(discount)
            end
        end
        self:ShowBuyBtnSoldOutOrOwned(self.BtnGiftBuy1.transform, comboData.IsSoldOut)
    end
    if self.ImgSellOut then
        self.ImgSellOut.gameObject:SetActiveEx(comboData ~= nil and comboData.IsSoldOut)
    end

    local packages = data:GetPurchasePackage()
    for index, _ in ipairs(data:GetPurchasePackageIdList()) do
        local buttonIndex = index + 1
        local buttonName = "BtnGiftBuy" .. buttonIndex
        local button = self[buttonName]
        local package = packages[index]
        if XTool.UObjIsNil(button) then
            XLog.Error("[XUiPanelRecommendComboHelp] Button not found: " .. buttonName)
        elseif not package then
            button.gameObject:SetActiveEx(false)
        else
            self.BtnGiftNameList[buttonIndex] = buttonName
            self:AddEditableTextComponent(button, buttonIndex, package)
            local isSoldOut = package:GetIsSellOut()
            if package:GetIsHave() or isSoldOut then
                button:SetDisable(true)
                self:ShowBuyBtnSoldOutOrOwned(button.transform, isSoldOut and not package:IsCoatingLB())
            end
            XUiHelper.RegisterClickEvent(self, button, function()
                self:OnClickPackage(package)
            end)
        end
    end
end

function XUiPanelRecommendComboHelp:OnClickComboPackage()
    local comboData = self:GetComboPackageData()
    if not comboData then
        return
    end
    if comboData.IsSoldOut then
        XUiManager.TipErrorWithKey("PurchaseSettOut")
        return
    end

    if self.RootUi.TrackHelper then
        self.RootUi.TrackHelper:StartDetailTimer(comboData.Name, 1)
    end
    XDataCenter.PurchaseManager.OpenPurchaseBuyTips(comboData, function(tabType, _, payCount)
        self.SkipFunc(tabType, nil, payCount)
    end, self.BuyFinished)
end

---@param package XPurchasePackage
function XUiPanelRecommendComboHelp:OnClickPackage(package)
    local comboData = self:GetComboPackageData()
    -- 捆绑包没折扣时不打扰，直接进小礼包详情
    if not comboData or comboData.Price == comboData.OriginalPrice then
        self.Super.OnClickPackage(self, package)
        return
    end

    XLuaUiManager.Open("UiPurchaseDialog", function()
        self.Super.OnClickPackage(self, package)
    end, handler(self, self.OnClickComboPackage))
end

function XUiPanelRecommendComboHelp:OnClickHelp()
    XLuaUiManager.Open("UiFubenDialog", XUiHelper.GetText("PurchaseComboTitle"), XUiHelper.GetText("PurchaseComboContent"))
end

return XUiPanelRecommendComboHelp
