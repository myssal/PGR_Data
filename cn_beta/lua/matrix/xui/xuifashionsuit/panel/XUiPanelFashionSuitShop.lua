---@class XUiPanelFashionSuitShop
local XUiPanelFashionSuitShop = XClass(nil, "XUiPanelFashionSuitShop")

function XUiPanelFashionSuitShop:Ctor(root)
    ---@type XUiPanelFashionSuitButtonGroup
    self._Parent = root
end

function XUiPanelFashionSuitShop:InitContext(context, helper)
    ---@type XUiHelperFashionSuit
    self._Helper = helper
    ---@type XFashionContext
    self._Context = context
end

function XUiPanelFashionSuitShop:ActionBuy(params, fashionGroup)
    self._Params = params
    ---@type XTableFashionGroup
    self._FashionGroup = fashionGroup
    self._ShopIds = {}
    self._GoodsDatas = {}
    self._GoodsDataDicts = { {}, {} }
    self._ActivityOpens = {}
    self._CurPrices = {}
    self._Sales = {}
    self:SetGroupGoodsData()
    self:ShowGoods()
end

function XUiPanelFashionSuitShop:SetGroupGoodsData()
    self._GoodsDataDicts = { {}, {} }
    local currentParams = self._Context:GetCurParams()
    local buyCount = self._Helper:IsEnableGroupSales() and 1 or #currentParams / 2
    for _, id in ipairs(self._Params) do
        local params = self._Context:GetParams(id)
        for index = 1, buyCount do
            local paramIndex = index * 2 - 1
            local groupShopId = params[paramIndex]
            local groupGoodsId = params[paramIndex + 1]
            if XShopManager.IsShopOpen(groupShopId) then
                local groupGoodsData = XShopManager.GetShopGoodsInfo(groupShopId, groupGoodsId)
                if groupGoodsData then
                    self._GoodsDataDicts[index][groupGoodsData] = groupShopId
                end
            end
        end
    end
end

function XUiPanelFashionSuitShop:ShowGoods()
    self._ShopIds = {}
    self._GoodsDatas = {}
    local currentParams = self._Context:GetCurParams()
    local hasBuy1 = XTool.IsNumberValid(currentParams[1]) and XTool.IsNumberValid(currentParams[2])
    local hasBuy2 = not self._Helper:IsEnableGroupSales()
            and XTool.IsNumberValid(currentParams[3]) and XTool.IsNumberValid(currentParams[4])
    local buyCount = self._Helper:IsEnableGroupSales() and 1 or #currentParams / 2
    for index = 1, buyCount do
        local paramIndex = index * 2 - 1
        local shopId = currentParams[paramIndex]
        local goodsId = currentParams[paramIndex + 1]
        if XTool.IsNumberValid(shopId) and XTool.IsNumberValid(goodsId) then
            self._ShopIds[index] = shopId
            if XShopManager.IsShopOpen(shopId) then
                self._GoodsDatas[index] = XShopManager.GetShopGoodsInfo(shopId, goodsId)
            end
        end
    end
    self._Parent:SetBuyButtonVisible(hasBuy1, hasBuy2)
    self._Parent:SetHideTime()
    if hasBuy1 and not self._GoodsDatas[1] then
        self._Parent:SetBuyClose(1)
    end
    if hasBuy2 and not self._GoodsDatas[2] then
        self._Parent:SetBuyClose(2)
    end

    for index = 1, 2 do
        if self._GoodsDatas[index] then
            self:GetDiscountActivityIsOpen(index)
            self:ShowGoodsDiscount(index)
            self:ShowGoodsPrice(index)
        end
    end
    --下架时间
    for index = 1, 2 do
        if self._GoodsDatas[index] then
            self:CheckGoodsRemovalTime(index)
            self:CheckGoodsCondition(index)
        end
    end
end

function XUiPanelFashionSuitShop:ShowGoodsDiscount(index)
    local shopId = self._ShopIds[index]
    local goodsData = self._GoodsDatas[index]
    local hideSales, discount
    self._Sales[index] = XMVCA.XFashionSuit:GetShopGoodsSale(shopId, goodsData)
    if goodsData.Tags == XShopManager.ShopTags.DisCount then
        if self._Sales[index] < 100 then
            discount = XUiHelper.GetDiscountText(self._Sales[index])
        else
            hideSales = true
        end
    end
    if self._ActivityOpens[index] then
        discount = XUiHelper.GetDiscountText(math.floor(goodsData.ActivityDiscount / 100))
        self._Parent:SetDiscount(true, discount, nil, index)
    elseif goodsData.Tags == XShopManager.ShopTags.Not or hideSales then
        self._Parent:SetDiscount(false, nil, nil, index)
    else
        self._Parent:SetDiscount(true, discount, nil, index)
    end

    --显示商店折扣倒计时
    local activityEndTime = XShopManager.GetShopActivityEndTime(shopId)
    local activityOpen = XShopManager.GetShopActivityIsOpen(shopId)
    if activityOpen and activityEndTime and activityEndTime > 0 then
        local gameTime = activityEndTime - XTime.GetServerNowTimestamp()
        if gameTime > 0 then
            local leftTimeStr = XUiHelper.GetText("FashionSuitDiscountActivityTip",
                XUiHelper.GetTime(gameTime, XUiHelper.TimeFormatType.ACTIVITY))
            self._Parent:SetDiscountCountDown(leftTimeStr, index)
        end
    end
end

function XUiPanelFashionSuitShop:ShowGoodsPrice(index)
    local goodsData = self._GoodsDatas[index]
    local consumeId = goodsData.ConsumeList[1].Id
    local consumeCount = XMVCA.XFashionSuit:GoodsConsumeCount(self._GoodsDataDicts[index])
    self._Parent:SetConsumeIcon(true, consumeId, index)
    self._Parent:SetOriginalPrice(self._Sales[index] ~= 100, consumeCount, index)
    self._CurPrices[index] = XMVCA.XFashionSuit:GetRealGoodsPriceWithDiscount(self._GoodsDataDicts[index])

    -- 需要判断是否足够
    local isEnough = self:_CheckBuyEnough(self._CurPrices[index], consumeId)

    local priceStr = isEnough and tostring(self._CurPrices[index]) or XUiHelper.GetText("PurchaseFashionSuitDetailCoinNotEnough", self._CurPrices[index])

    self._Parent:SetCurPrice(priceStr, index)
end

---@return number, number 实际价格，原价, itemId
function XUiPanelFashionSuitShop:GetPrice(index)
    index = index or 1
    local consumeId = self._GoodsDatas[index].ConsumeList[1].Id
    local consumeCount = XMVCA.XFashionSuit:GoodsConsumeCount(self._GoodsDataDicts[index])
    local realPrice = XMVCA.XFashionSuit:GetRealGoodsPriceWithDiscount(self._GoodsDataDicts[index])
    
    return realPrice, consumeCount, consumeId
end

function XUiPanelFashionSuitShop:CheckGoodsRemovalTime(index)
    local time = self._GoodsDatas[index].SelloutTime
    if time and time > 0 then
        local remainTime = math.max(0, XShopManager.GetLeftTime(time))
        self._Parent:SetRemainTime(remainTime, index)
        if remainTime <= 0 then
            self._Parent:SetHasBeTakenDown(index)
        else
            local dataTime = XUiHelper.GetTime(remainTime, XUiHelper.TimeFormatType.SHOP)
            self._Parent:SetWillBeTakenDown(XUiHelper.GetText("TimeSoldOut", dataTime), index)
            self._Parent:SettOff(index)
        end
    end
end

function XUiPanelFashionSuitShop:CheckGoodsCondition(index)
    local conditionIds = self:GoodsConditionIds(index)
    for id, _ in pairs(conditionIds) do
        local ret, desc = XConditionManager.CheckCondition(id)
        if not ret then
            self._Parent:SetBuyCondition(desc, index)
            return
        end
    end
end

function XUiPanelFashionSuitShop:GoodsConditionIds(index)
    local conditionIds = {}
    for data in pairs(self._GoodsDataDicts[index]) do
        for _, id in pairs(data.ConditionIds) do
            conditionIds[id] = true
        end
    end
    return conditionIds
end

--- 判断当前是否足够资源购买，参数依赖外部传参
function XUiPanelFashionSuitShop:_CheckBuyEnough(needCount, consumeId)

    if not XTool.IsNumberValidEx(needCount) or not XTool.IsNumberValidEx(consumeId) then
        -- 参数不充分默认足够
        return true
    end

    local haveCount = XDataCenter.ItemManager.GetCount(consumeId)

    return haveCount >= needCount
end

--region V4.2商店打折

function XUiPanelFashionSuitShop:GetDiscountActivityIsOpen(index)
    local shopId = self._ShopIds[index]
    local goodsData = self._GoodsDatas[index]
    if not goodsData then
        return
    end
    self._ActivityOpens[index] = XMVCA.XFashionSuit:GetDiscountActivityIsOpen(shopId, goodsData)
    if self._ActivityOpens[index] and goodsData.ActivityConsumeCount == 0 then
        XShopManager.GetShopInfo(shopId, function()
            self:ShowGoods()
        end)
    end
    if not self._ActivityOpens[index] and goodsData.ActivityConsumeCount ~= 0 then
        XShopManager.GetShopInfo(shopId, function()
            self:ShowGoods()
        end)
    end
end

--endregion

--region 购买

function XUiPanelFashionSuitShop:OnShopBuy(index)
    index = index or 1
    local goodsData = self._GoodsDatas[index]
    if not goodsData then
        return
    end

    local consumeId = goodsData.ConsumeList[1].Id
    if not XMVCA.XFashionSuit:CheckShopGoodsBuy(consumeId, self._CurPrices[index]) then
        return
    end

    if self._Helper:IsEnableGroupSales() then
        local shopIds, goodsIds = {}, {}
        for data, shopId in pairs(self._GoodsDataDicts[index]) do
            table.insert(shopIds, shopId)
            table.insert(goodsIds, data.Id)
        end
        XShopManager.MultiBuyShop(shopIds, goodsIds, function(goodList)
            self:OnShopBuyViewRefresh(goodList)
        end, nil, self._ActivityOpens[index])
    else
        XShopManager.BuyShop(self._ShopIds[index], goodsData.Id, 1, function(res)
            self:OnShopBuyViewRefresh(res.GoodList)
        end, nil, self._ActivityOpens[index])
    end
end

function XUiPanelFashionSuitShop:OnShopBuyViewRefresh(goodList)
    self._Parent:UpdateView()
    self._Parent.Parent:ShowGift()
    self._Parent.Parent.Parent:CallPurchaseCb(goodList)
    XUiManager.TipMsg(XUiHelper.GetText("BuySuccess"), nil, function()
        if not XTool.IsTableEmpty(goodList) then
            XUiManager.OpenUiObtain(goodList, nil, nil, nil, nil, {
                IsIgnoreOpenFashionTipCheck = true
            })
        end
    end)
end

--endregion

return XUiPanelFashionSuitShop
