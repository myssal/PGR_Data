local XUiGridShop = require("XUi/XUiShop/XUiGridShop")

---@class XUiGridMainShop : XUiGridShop 主商店商品格子
local XUiGridMainShop = XClass(XUiGridShop, "XUiGridMainShop")

function XUiGridMainShop:Init(parent, rootUi, uiParams)
    self.Super.Init(self, parent, rootUi, uiParams)
    self.Grid:SetProxyClickFunc(handler(self, self._OnGridCommonClick))
    XUiHelper.RegisterClickEvent(self, self.BtnOwned, self.OnBtnConditionClick)
end

function XUiGridMainShop:_OnGridCommonClick()
    if not self._IsSceneGoods then
        return true
    end
    self:OnBuyGoods()
    return false
end

function XUiGridMainShop:OnBuyGoods()
    local isCanBuy = self:GetIsCanBuy()
    if not self.IsShopLock and isCanBuy then
        self.Parent:UpdateBuy(
                self.Data,
                function()
                    self:RefreshHave()
                    self:RefreshSellOut()
                    self:RefreshCondition()
                    self:RefreshOnSales()
                    self:RefreshPrice()
                    self:RefreshBuyCount()
                    self:RefreshRedPoint()
                    --检查是否有特殊的购买成功提示

                end,
                nil,
                self.ShopId,
                self.PurchaseOptionList
        )
    else
        if self.ShopLockDecs and self.IsShopLock then
            XUiManager.TipError(self.ShopLockDecs)
            return
        end
        if self.ShopOnSaleLockDecs and not isCanBuy then
            XUiManager.TipError(self.ShopOnSaleLockDecs)
            return
        end
    end
end

function XUiGridMainShop:UpdateData(data, shopItemTextColor, shopId, purchaseOptionList, skinCurrencyFilterIndex)
    self.PurchaseOptionList = purchaseOptionList
    self.SkinCurrencyFilterIndex = skinCurrencyFilterIndex
    local templateId = data.RewardGoods.TemplateId
    self._SceneId = XArrangeConfigs.GetType(templateId) == XArrangeConfigs.Types.Background and templateId
            or XMVCA.XMainUiSkin:ExGetThemePackSceneIdByItemId(templateId)
    self._IsSceneGoods = XTool.IsNumberValid(self._SceneId)
    self.Super.UpdateData(self, data, shopItemTextColor, shopId)
end

function XUiGridMainShop:RefreshCondition()
    self.Super.RefreshCondition(self)
    self.BtnOwned.gameObject:SetActiveEx(false)
    if self._IsSceneGoods and XDataCenter.PhotographManager.CheckSceneIsHaveById(self._SceneId) then
        self.BtnCondition.gameObject:SetActiveEx(false)
        self.BtnOwned.gameObject:SetActiveEx(true)
    end
end

function XUiGridMainShop:RefreshPrice()
    if not self.PurchaseOptionList then
        self.Super.RefreshPrice(self)
        return
    end

    for _, panelPrice in ipairs(self.PanelPrice) do
        panelPrice.gameObject:SetActiveEx(false)
    end

    -- 场景涂装商店因为货币合并，走额外的显示逻辑
    local priceIndex = 1
    if self.SkinCurrencyFilterIndex == XShopManager.SkinCurrencyType.All then
        for _, purchaseOption in ipairs(self.PurchaseOptionList) do
            if purchaseOption.CurrencyType == XShopManager.SkinCurrencyType.BluePrint then
                self:_RefreshPurchaseOptionPrice(priceIndex, purchaseOption)
                priceIndex = priceIndex + 1
                break
            end
        end
        for _, purchaseOption in ipairs(self.PurchaseOptionList) do
            if purchaseOption.CurrencyType == XShopManager.SkinCurrencyType.HongKa then
                self:_RefreshPurchaseOptionPrice(priceIndex, purchaseOption)
                break
            end
        end
    else
        for _, purchaseOption in ipairs(self.PurchaseOptionList) do
            if purchaseOption.CurrencyType == self.SkinCurrencyFilterIndex then
                self:_RefreshPurchaseOptionPrice(priceIndex, purchaseOption)
                break
            end
        end
    end
end

function XUiGridMainShop:_RefreshPurchaseOptionPrice(index, purchaseOption)
    local goodsData = purchaseOption.GoodsData
    local count = goodsData.ConsumeList[1]
    if not count or not self.PanelPrice[index] then
        return
    end

    local sales = 100
    local appliedBuyTimes = 0
    for buyTimes, currentSales in pairs(goodsData.OnSales) do
        if goodsData.TotalBuyTimes >= buyTimes - 1 and buyTimes > appliedBuyTimes then
            appliedBuyTimes = buyTimes
            sales = currentSales
        end
    end

    local needCount = math.floor(count.Count * sales / 100)
    local txtOldPrice = self["TxtOldPrice" .. index]
    if txtOldPrice then
        txtOldPrice.gameObject:SetActiveEx(needCount ~= count.Count)
        txtOldPrice.text = count.Count
    end

    local rImgPrice = self["RImgPrice" .. index]
    if rImgPrice and rImgPrice:Exist() then
        local icon = XDataCenter.ItemManager.GetItemIcon(count.Id)
        if icon then
            rImgPrice:SetRawImage(icon)
        end
    end

    local txtNewPrice = self["TxtNewPrice" .. index]
    if txtNewPrice then
        txtNewPrice.text = needCount
        local itemCount = XDataCenter.ItemManager.GetCount(count.Id)
        if itemCount < needCount then
            txtNewPrice.color = self.ShopItemTextColor
                    and XUiHelper.Hexcolor2Color(self.ShopItemTextColor.CanNotBuyColor)
                    or CS.UnityEngine.Color(1, 0, 0)
        else
            txtNewPrice.color = self.ShopItemTextColor
                    and XUiHelper.Hexcolor2Color(self.ShopItemTextColor.CanBuyColor)
                    or CS.UnityEngine.Color(0, 0, 0)
        end
    end

    if goodsData == self.Data then
        self._NeedCount = needCount
    end
    self.PanelPrice[index].gameObject:SetActiveEx(true)
end

function XUiGridMainShop:RefreshPanelSale()
    local hideSales = false
    local isHotSale = self.Data.Tags == XShopManager.ShopTags.HotSale
    self.TagHot.gameObject:SetActiveEx(isHotSale)
    if self.TxtSaleRate then
        if self.Data.Tags == XShopManager.ShopTags.DisCount or isHotSale then
            if self.Sales < 100 then
                -- 折扣显示 区分海外国服
                self.TxtSaleRate.text = XUiHelper.GetDiscountText(self.Sales)
                --self.TxtSaleRate.text = self.Sales / 10 .. CS.XTextManager.GetText("Snap")
            else
                hideSales = true
            end
        end
        if self.Data.Tags == XShopManager.ShopTags.TimeLimit then
            self.TxtSaleRate.text = CS.XTextManager.GetText("TimeLimit")
        end
        if self.Data.Tags == XShopManager.ShopTags.Recommend then
            self.TxtSaleRate.text = CS.XTextManager.GetText("Recommend")
        end
        if self.Data.Tags == XShopManager.ShopTags.Not or hideSales then
            self.TxtSaleRate.gameObject:SetActiveEx(false)
            self.TxtSaleRate.gameObject.transform.parent.gameObject:SetActiveEx(false)
        else
            self.TxtSaleRate.gameObject:SetActiveEx(true)
            self.TxtSaleRate.gameObject.transform.parent.gameObject:SetActiveEx(true)
        end
    end
end

return XUiGridMainShop
