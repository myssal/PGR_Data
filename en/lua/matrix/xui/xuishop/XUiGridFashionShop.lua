local XUiGridFashionShop = XClass(nil, "XUiGridFashionShop")
function XUiGridFashionShop:Ctor(ui)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    XTool.InitUiObject(self)
    self:SetButtonCallback()
    self.PanelPrice = {self.PanelPrice1, self.PanelPrice2}
    self.TxtOldPrice = {self.TxtOldPrice1, self.TxtOldPrice2}
    self.TxtNewPrice = {self.TxtNewPrice1, self.TxtNewPrice2}
    self.RImgPrice = {self.RImgPrice1, self.RImgPrice2}
end

function XUiGridFashionShop:Init(parent, rootUi, panelFashionList)
    self.Parent = parent
    self.RootUi = rootUi or parent
    self.PanelFashionList = panelFashionList
end

function XUiGridFashionShop:OnRecycle()
    self:RemoveTimer()
    self:RemoveOnSaleTimer()
end

function XUiGridFashionShop:SetButtonCallback()
    self.BtnCondition.CallBack = function()
        self:OnBtnBuyClick()
    end
    self.BtnBuy.CallBack = function()
        self:OnBtnBuyClick()
    end
end

function XUiGridFashionShop:OnBtnBuyClick()
    if self.IsShopOnSaleLock then
        XUiManager.TipError(self.ShopOnSaleLockDecs)
        return
    end
    local buyData = self.PanelFashionList:CreateFashionBuyData(self.PurchaseOptionList, function(goodList, isShowBuyResult)
        self:OnBuyShopSuccessCb(goodList, isShowBuyResult)
    end)
    if not buyData then
        return
    end
    local customAssetsItemIds = XShopManager.GetShopShowIdList(self.PurchaseOptionList[1].ShopId)
    -- 打开涂装详情界面 UiFashionDetail / UiFashionSuitDetail
    XMVCA.XShop:OpenFashionDetailUi(self.Id, buyData, {
        isWeaponFashion = self.IsWeaponFashion, -- 是否是武器涂装
        customAssetsItemIds = customAssetsItemIds, -- 显示的货币id
        fashionCardListData = self.PanelFashionList.FashionCardListData,
    })
end

function XUiGridFashionShop:OnBuyShopSuccessCb(goodList, isShowBuyResult)
    local text = CS.XTextManager.GetText("BuySuccess")
    XUiManager.TipMsg(text, nil, function()
        if isShowBuyResult and not XTool.IsTableEmpty(goodList) then
            XUiManager.OpenUiObtain(goodList, nil, nil, nil, nil,
                    {
                        IsIgnoreOpenFashionTipCheck = true
                    })
            return
        end
    end)
    if XTool.UObjIsNil(self.ImgSellOut) then
        return
    end
    self:RefreshSellOut()
    self:RefreshCondition()
    self:RefreshOnSales()
    self:RefreshPrice()
    self:RefreshBuyCount()
    --self.Parent:RefreshBuy()
end

function XUiGridFashionShop:UpdateData(data, skinCurrencyFilterIndex)
    if data[1] and data[1].GoodsData then
        self.PurchaseOptionList = data
    else
        self.PurchaseOptionList = {
            {
                ShopId = self.Parent:GetCurShopId(),
                GoodsData = data,
            }
        }
    end
    self.Data = self.PurchaseOptionList[1].GoodsData
    self.SkinCurrencyFilterIndex = skinCurrencyFilterIndex
    self:RefreshSellOut()
    self:RefreshCondition()
    self:RefreshIcon()
    self:RefreshOnSales()
    self:RefreshPrice()
    self:RemoveTimer()
    self:RemoveOnSaleTimer()
    self:RefreshBuyCount()
    self:RefreshTimer()
    self:RefreshOnSaleTime(self.Data.OnSaleTime)
    self:RefreshGift()
end

function XUiGridFashionShop:RefreshBuyCount()
    if not self.ImgLimitLable then
        return
    end

    if not self.TxtLimitLable then
        return
    end

    if self.Data.BuyTimesLimit <= 0 then
        self.TxtLimitLable.gameObject:SetActiveEx(false)
        self.ImgLimitLable.gameObject:SetActiveEx(false)
    else
        local buynumber = self.Data.BuyTimesLimit - self.Data.TotalBuyTimes
        local limitLabel = XShopConfigs.GetBuyLimitLabel(self.Data.AutoResetClockId)
        local text = string.format(limitLabel, buynumber)

        self.TxtLimitLable.text = text
        self.TxtLimitLable.gameObject:SetActiveEx(true)
        self.ImgLimitLable.gameObject:SetActiveEx(true)
    end
end

function XUiGridFashionShop:RefreshCondition()
    if not self.BtnCondition then
        return
    end
    self.BtnCondition.gameObject:SetActiveEx(false)
    local conditionIds = self.Data.ConditionIds
    if not conditionIds or #conditionIds <= 0 then
        return
    end

    for _, id in pairs(conditionIds) do
        local ret, desc = XConditionManager.CheckCondition(id)
        if not ret then
            self.BtnCondition.gameObject:SetActiveEx(true)
            self.ImgSellOut.gameObject:SetActiveEx(false)
            self.ConditionText.text = desc
            return
        end
    end
end

function XUiGridFashionShop:RefreshSellOut()
    if not self.ImgSellOut then
        return
    end
    self.IsSellOut = false
    if self.Data.BuyTimesLimit <= 0 then
        self.ImgSellOut.gameObject:SetActiveEx(false)
    else
        if self.Data.TotalBuyTimes >= self.Data.BuyTimesLimit then
            self.ImgSellOut.gameObject:SetActiveEx(true)
            self.IsSellOut = true
        else
            self.ImgSellOut.gameObject:SetActiveEx(false)
        end
    end
end

function XUiGridFashionShop:RemoveTimer()
    XScheduleManagerPro.UnSchedule(self._OnLeftTimeTimer, self)
end

function XUiGridFashionShop:RemoveOnSaleTimer()
    XScheduleManagerPro.UnSchedule(self._OnSaleTimeTimer, self)
end

function XUiGridFashionShop:RefreshIcon()
    if type(self.Data.RewardGoods) == "number" then
        self.TemplateId = self.Data.RewardGoods
    else
        self.TemplateId = (self.Data.RewardGoods.TemplateId and self.Data.RewardGoods.TemplateId > 0) and
                              self.Data.RewardGoods.TemplateId or self.Data.RewardGoods.Id
    end

    self.IsWeaponFashion = XDataCenter.ItemManager.IsWeaponFashion(self.TemplateId)
    self.Id = self.IsWeaponFashion and XDataCenter.ItemManager.GetWeaponFashionId(self.TemplateId) or self.TemplateId

    self.GoodsShowParams = XGoodsCommonManager.GetGoodsShowParamsByTemplateId(self.Id)
    if self.GoodsShowParams.Name then
        if self.GoodsShowParams.RewardType == XArrangeConfigs.Types.Character then
            self.TxtName.text = self.GoodsShowParams.TradeName
        else
            self.TxtName.text = self.GoodsShowParams.Name
        end
    end

    local characterIcon = self.IsWeaponFashion and self.GoodsShowParams.ShopIcon or self.GoodsShowParams.CharacterIcon
    if characterIcon then
        self.RImgIcon:SetRawImage(characterIcon)
    end
end

function XUiGridFashionShop:RefreshPrice()
    local panelCount = #self.PanelPrice
    for i = 1, panelCount do
        self.PanelPrice[i].gameObject:SetActiveEx(false)
    end

    if self.SkinCurrencyFilterIndex == XShopManager.SkinCurrencyType.All then
        local bluePrintOption, bluePrintIndex = self:_GetPurchaseOption(self.PurchaseOptionList,
                XShopManager.SkinCurrencyType.BluePrint)
        local hongKaOption, hongKaIndex = self:_GetPurchaseOption(self.PurchaseOptionList,
                XShopManager.SkinCurrencyType.HongKa)
        if bluePrintOption then
            self:_RefreshPriceItem(1, bluePrintOption, bluePrintIndex)
        end
        if hongKaOption then
            self:_RefreshPriceItem(bluePrintOption and 2 or 1, hongKaOption, hongKaIndex)
        end
    else
        local purchaseOption, purchaseOptionIndex = self:_GetPurchaseOption(self.PurchaseOptionList,
                self.SkinCurrencyFilterIndex)
        if purchaseOption then
            self:_RefreshPriceItem(1, purchaseOption, purchaseOptionIndex)
        end
    end
end

function XUiGridFashionShop:_RefreshPriceItem(index, purchaseOption, purchaseOptionIndex)
    local goodsData = purchaseOption.GoodsData
    local count = goodsData.ConsumeList[1]
    if not count or not self.PanelPrice[index] then
        return
    end

    local activityIsOpen = XShopManager.GetShopActivityIsOpen(purchaseOption.ShopId)
    local sales = self.Sales[purchaseOptionIndex] or 100
    local needCount = activityIsOpen and goodsData.ActivityConsumeCount
            or math.floor(count.Count * sales / 100)

    local txtOldPrice = self.TxtOldPrice[index]
    if txtOldPrice then
        if needCount == count.Count then
            txtOldPrice.gameObject:SetActiveEx(false)
        else
            txtOldPrice.text = count.Count
            txtOldPrice.gameObject:SetActiveEx(true)
        end
    end

    local itemIcon = XDataCenter.ItemManager.GetItemIcon(count.Id)
    local rImgPrice = self.RImgPrice[index]
    if rImgPrice and itemIcon then
        rImgPrice:SetRawImage(itemIcon)
    end

    local txtNewPrice = self.TxtNewPrice[index]
    if txtNewPrice then
        txtNewPrice.text = needCount
        local itemCount = XDataCenter.ItemManager.GetCount(count.Id)
        txtNewPrice.color = itemCount < needCount and CS.UnityEngine.Color(1, 0, 0)
                or CS.UnityEngine.Color(1, 1, 1)

    end

    self.PanelPrice[index].gameObject:SetActiveEx(true)
end

function XUiGridFashionShop:RefreshOnSales()
    -- 关于折扣，单有虹卡/设计图，显示对应的折扣，如果都有，则显示虹卡的折扣
    self.Sales = {} -- Sales这个List的顺序，保证了虹卡存在时永远在[1], [2]为设计图，能够解决冲突时先显示虹卡的需求
    for index, purchaseOption in ipairs(self.PurchaseOptionList) do
        local goodsData = purchaseOption.GoodsData
        local onSales = {}
        local onSalesLongTest = {}
        XTool.LoopMap(goodsData.OnSales, function(k, sales)
            onSales[k] = sales
            table.insert(onSalesLongTest, sales)
        end)

        local sales = 100
        if XShopManager.GetShopActivityIsOpen(purchaseOption.ShopId) then
            sales = goodsData.ActivityDiscount
        end

        if #onSalesLongTest ~= 0 then
            local sortedKeys = {}
            for k, _ in pairs(onSales) do
                table.insert(sortedKeys, k)
            end
            table.sort(sortedKeys)

            for i = 1, #sortedKeys do
                if goodsData.TotalBuyTimes >= sortedKeys[i] - 1 then
                    sales = onSales[sortedKeys[i]]
                end
            end
        end
        self.Sales[index] = sales
    end
    self:RefreshPanelSale()
end

function XUiGridFashionShop:RefreshPanelSale()
    -- 热卖标签
    local isHotSale = false
    for _, purchaseOption in ipairs(self.PurchaseOptionList) do
        if purchaseOption.GoodsData.Tags == XShopManager.ShopTags.HotSale then
            isHotSale = true
            break
        end
    end
    self.TagHot.gameObject:SetActiveEx(isHotSale)

    -- 打折标签
    local activityIsOpen = XShopManager.GetShopActivityIsOpen(self.PurchaseOptionList[1].ShopId)
    local sales = self.Sales[1] or 100
    if activityIsOpen then
        sales = math.floor(sales / 100)
    end
    local isDiscount = sales < 100
    self.PanelDiscont.gameObject:SetActiveEx(isDiscount)
    if isDiscount then
        if activityIsOpen then
            if XOverseaManager.IsJPRegion() then
                self.TxtDiscont.text = XUiHelper.GetDiscountTextV2(sales)
            else
                self.TxtDiscont.text = XUiHelper.GetDiscountText(sales)
            end
        else
            self.TxtDiscont.text = XUiHelper.GetDiscountText(sales)
        end
    end
end

function XUiGridFashionShop:RefreshTimer()
    if not self.ImgLeftTime then
        return
    end

    if not self.TxtLeftTime then
        return
    end

    local selloutTime = 0
    for _, purchaseOption in ipairs(self.PurchaseOptionList) do
        local time = purchaseOption.GoodsData.SelloutTime
        if time > 0 then
            selloutTime = time
            if purchaseOption.CurrencyType == XShopManager.SkinCurrencyType.HongKa then
                break
            end
        end
    end

    if selloutTime <= 0 then
        self.TxtLeftTime.gameObject:SetActiveEx(false)
        self.ImgLeftTime.gameObject:SetActiveEx(false)
        return
    end

    self.TxtLeftTime.gameObject:SetActiveEx(true)
    self.ImgLeftTime.gameObject:SetActiveEx(true)

    self._LeftTime = XShopManager.GetLeftTime(selloutTime)

    self:_RefreshLeftTimeText()
    XScheduleManagerPro.ScheduleForever(self._OnLeftTimeTimer, self, 1000)
end

function XUiGridFashionShop:_OnLeftTimeTimer()
    self._LeftTime = self._LeftTime - 1
    self:_RefreshLeftTimeText()
end

function XUiGridFashionShop:_RefreshLeftTimeText()
    local leftTime = self._LeftTime > 0 and self._LeftTime or 0
    local dataTime = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.SHOP)
    if self.TxtLeftTime then
        self.TxtLeftTime.text = CS.XTextManager.GetText("TimeSoldOut", dataTime)
    end
    if leftTime <= 0 then
        self:RemoveTimer()
        if self.ImgSellOut then
            self.ImgSellOut.gameObject:SetActiveEx(true)
            self.IsSellOut = true
        end
    end
end

function XUiGridFashionShop:RefreshGift()
    -- 2.10 涂装赠品
    if self.Data.RewardGoods.RewardType == XRewardManager.XRewardType.Fashion then
        local fashionId = self.Data.RewardGoods.TemplateId
        local fashionCfg = XFashionConfigs.GetFashionTemplate(fashionId)
        if fashionCfg and XTool.IsNumberValid(fashionCfg.GiftId) then
            self.ImgTabLb.gameObject:SetActiveEx(true)
        else
            self.ImgTabLb.gameObject:SetActiveEx(false)
        end
    else
        self.ImgTabLb.gameObject:SetActiveEx(false)
    end
end

function XUiGridFashionShop:RefreshOnSaleTime(time)
    if not self.TxtOnSaleTime then
        return
    end

    if time <= 0 then
        self.TxtOnSaleTime.gameObject:SetActiveEx(false)
        return
    end

    self.TxtOnSaleTime.gameObject:SetActiveEx(true)
    self.ShopOnSaleLockDecs = CS.XTextManager.GetText("ActivityBriefShopOnSaleLock")

    self._SaleTime = XShopManager.GetLeftTime(time)

    self:_RefreshOnSaleTimeText()
    XScheduleManagerPro.ScheduleForever(self._OnSaleTimeTimer, self, 1000)
end

function XUiGridFashionShop:_OnSaleTimeTimer()
    self._SaleTime = self._SaleTime - 1
    self:_RefreshOnSaleTimeText()
end

function XUiGridFashionShop:_RefreshOnSaleTimeText()
    local saleTime = self._SaleTime > 0 and self._SaleTime or 0
    local dataTime = XUiHelper.GetTime(saleTime, XUiHelper.TimeFormatType.ACTIVITY)
    if self.TxtOnSaleTime then
        self.TxtOnSaleTime.text = CS.XTextManager.GetText("TimeOnSale", dataTime)
    end
    if saleTime <= 0 then
        self:RemoveOnSaleTimer()
        if self.TxtOnSaleTime then
            self.TxtOnSaleTime.gameObject:SetActiveEx(false)
        end
        self.IsShopOnSaleLock = false
    else
        self.IsShopOnSaleLock = true
    end
end

function XUiGridFashionShop:_GetPurchaseOption(purchaseOptionList, currencyType)
    for index, purchaseOption in ipairs(purchaseOptionList) do
        if not currencyType or purchaseOption.CurrencyType == currencyType then
            return purchaseOption, index
        end
    end
end

return XUiGridFashionShop
