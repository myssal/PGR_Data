local XUiGridFashionShop = require("XUi/XUiShop/XUiGridFashionShop")
local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiPanelFashionList = XClass(nil, "XUiPanelFashionList")
local BuyCount = 1

function XUiPanelFashionList:Ctor(ui, parent, rootUi)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    self.Ui = ui
    self.Parent = parent
    self.RootUi = rootUi or parent
    self.GoodsList = {}
    self.GoodsContainer = {}
    self.GoodsOrder = {}
    self:SetCountUpdateListener()
    self:Init()
end

function XUiPanelFashionList:SetCountUpdateListener()
    XDataCenter.ItemManager.AddCountUpdateListener(XDataCenter.ItemManager.ItemId.FreeGem, function()
        self:RefreshGoodsPrice()
    end, self.Ui)
    XDataCenter.ItemManager.AddCountUpdateListener(XDataCenter.ItemManager.ItemId.Coin, function()
        self:RefreshGoodsPrice()
    end, self.Ui)
end

function XUiPanelFashionList:RefreshGoodsPrice()
    for _, v in pairs(self.DynamicTable:GetGrids()) do
        v:RefreshPrice()
    end
end

function XUiPanelFashionList:Init()
    XTool.InitUiObject(self)
    self.DynamicTable = XDynamicTableNormal.New(self.Transform)
    self.DynamicTable:SetProxy(XUiGridFashionShop)
    self.DynamicTable:SetDelegate(self)
end

function XUiPanelFashionList:HidePanel()
    if not XTool.UObjIsNil(self.GameObject) then
        self.GameObject:SetActiveEx(false)
    end
end

function XUiPanelFashionList:ShowPanel(id)
    self.GameObject:SetActive(true)
    self.IsSkinShop = false
    self.SkinCurrencyFilterIndex = nil
    self.FashionCardListData = nil
    self.GoodsList = XShopManager.GetShopGoodsList(id)
    self.DynamicTable:SetDataSource(self.GoodsList)
    self.DynamicTable:ReloadDataASync()

end

function XUiPanelFashionList:ShowScreenPanel(shopId, groupId, selectTag, isKeepOrder, skinShopIds,
                                            skinCurrencyFilterIndex)
    self.SkinCurrencyFilterIndex = skinCurrencyFilterIndex
    self.IsSkinShop = skinShopIds ~= nil

    self.GameObject:SetActive(true)
    if self.IsSkinShop then
        local purchaseOptionListList = XShopManager.GetSkinShopGoodsList(skinShopIds)
        local cardList = {}
        for _, purchaseOptionList in ipairs(purchaseOptionListList) do
            local templateId = purchaseOptionList[1].GoodsData.RewardGoods.TemplateId
            local isWeaponFashion = XDataCenter.ItemManager.IsWeaponFashion(templateId)
            local fashionId = isWeaponFashion and XDataCenter.ItemManager.GetWeaponFashionId(templateId) or templateId
            table.insert(cardList, {
                FashionId = fashionId,
                IsWeaponFashion = isWeaponFashion,
                PurchaseOptionList = purchaseOptionList,
                BuyData = self:CreateFashionBuyData(purchaseOptionList),
            })
        end
        self.FashionCardListData = {
            SourceType = XEnumConst.FashionSuit.CardListSourceType.Shop,
            CardList = cardList,
        }
        self.GoodsList = XShopManager.GetSkinShopGoodsList(skinShopIds, groupId, selectTag)
        self.GoodsList = XShopManager.FilterSkinShopGoodsByCurrency(self.GoodsList, skinCurrencyFilterIndex)
    else
        self.FashionCardListData = nil
        self.GoodsList = XShopManager.GetScreenGoodsListByTag(shopId, groupId, selectTag)
    end
    if isKeepOrder then
        self:SortByOldGoodsOrder()
    else
        self:SaveGoodsOrder()
    end
    self.DynamicTable:SetDataSource(self.GoodsList)
    self.DynamicTable:ReloadDataASync()
end

-- 动态列表事件
function XUiPanelFashionList:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:Init(self.Parent, self.RootUi, self)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self.GoodsList[index]
        grid:UpdateData(data, self.SkinCurrencyFilterIndex)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RECYCLE then
        grid:OnRecycle()
    end
end

function XUiPanelFashionList:CreateFashionBuyData(purchaseOptionList, buySuccessCb)
    ---@type XPurchaseBuyData
    local buyData = {
        IsHave = false,
        IsMultipleType = true,
        CurrencyIndex = 1,
        ItemIcon = {},
        ItemCount = {},
        ConsumeId = {},
        OriginCount = {},
        GoodsIds = {},
        ShopIds = {},
        ConsumeList = {},
        CurRewardGoods = purchaseOptionList[1].GoodsData.RewardGoods,
        GiftRewardId = purchaseOptionList[1].GoodsData.GiftRewardId,
    }

    for index, purchaseOption in ipairs(purchaseOptionList) do
        local goodsData = purchaseOption.GoodsData
        local consume = goodsData.ConsumeList[1]
        if not consume then
            return
        end

        local sales = 100
        if XShopManager.GetShopActivityIsOpen(purchaseOption.ShopId) then
            sales = goodsData.ActivityDiscount
        end
        local sortedKeys = {}
        for buyTimes in pairs(goodsData.OnSales) do
            table.insert(sortedKeys, buyTimes)
        end
        table.sort(sortedKeys)
        for _, buyTimes in ipairs(sortedKeys) do
            if goodsData.TotalBuyTimes >= buyTimes - 1 then
                sales = goodsData.OnSales[buyTimes]
            end
        end

        local activityIsOpen = XShopManager.GetShopActivityIsOpen(purchaseOption.ShopId)
        local needCount = activityIsOpen and goodsData.ActivityConsumeCount
                or math.floor(consume.Count * sales / 100)
        buyData.ItemIcon[index] = XDataCenter.ItemManager.GetItemIcon(consume.Id)
        buyData.ItemCount[index] = needCount
        buyData.ConsumeId[index] = consume.Id
        buyData.OriginCount[index] = needCount ~= consume.Count and consume.Count or nil
        buyData.GoodsIds[index] = goodsData.Id
        buyData.ShopIds[index] = purchaseOption.ShopId
        buyData.ConsumeList[index] = goodsData.ConsumeList
    end

    local function showBuyResult(goodList, isShowBuyResult)
        if buySuccessCb then
            buySuccessCb(goodList, isShowBuyResult)
            return
        end
        XUiManager.TipMsg(CS.XTextManager.GetText("BuySuccess"), nil, function()
            if isShowBuyResult and not XTool.IsTableEmpty(goodList) then
                XUiManager.OpenUiObtain(goodList, nil, nil, nil, nil, {
                    IsIgnoreOpenFashionTipCheck = true,
                })
            end
        end)
    end

    buyData.BuyCallBack = function()
        local currencyIndex = buyData.CurrencyIndex
        local shopId = buyData.ShopIds[currencyIndex]
        local goodsId = buyData.GoodsIds[currencyIndex]
        local activityIsOpen = XShopManager.GetShopActivityIsOpen(shopId)
        for _, consume in pairs(buyData.ConsumeList[currencyIndex]) do
            local itemManager = XDataCenter.ItemManager
            local isHongKaNotEnough = consume.Id == itemManager.ItemId.HongKa
                    and not itemManager.CheckItemCountById(consume.Id, buyData.ItemCount[currencyIndex])
            if isHongKaNotEnough then
                XUiManager.TipText("ShopItemHongKaNotEnough")
				-- 这里统一一下，使用购买FashionSuit时虹卡不足弹出的快捷兑换弹窗
                local payCount = buyData.ItemCount[currencyIndex] - itemManager.GetCount(consume.Id)
                XMVCA.XFashionSuit:OnMoneyNotEnough(XPurchaseConfigs.TabsConfig.Pay, nil, payCount)
                return
            end

            local isPaidGemNotEnough = consume.Id == itemManager.ItemId.PaidGem
                    and not itemManager.CheckItemCountById(consume.Id, buyData.ItemCount[currencyIndex])
            if isPaidGemNotEnough then
                XUiManager.TipText("ShopItemPaidGemNotEnough")
                XLuaUiManager.Open("UiPurchase", XPurchaseConfigs.TabsConfig.HK)
                return
            end

            if not itemManager.CheckItemCountById(consume.Id, buyData.ItemCount[currencyIndex]) then
                local skipIdList = XGoodsCommonManager.GetGoodsSkipIdParams(consume.Id)
                if XTool.IsTableEmpty(skipIdList) then
                    XUiManager.TipError(CS.XTextManager.GetText("BuyNeedItemInsufficient"))
                else
                    XLuaUiManager.Open("UiSkip", consume.Id)
                end
                return
            end
        end

        XShopManager.BuyShop(shopId, goodsId, BuyCount, function(res)
            showBuyResult(res.GoodList, res.IsShowBuyResult)
        end, function(errorCode)
            if errorCode == XCode.ShopActivityStatusInconsistent then -- 写死活动过期错误码
                XLuaUiManager.RunMain()
            end
        end, activityIsOpen)
    end
    buyData.GroupBuyCallBack = function(fashionGroupId)
        XMVCA.XFashionSuit:ShopBuyFashionGroup(fashionGroupId, function(goodList)
            showBuyResult(goodList, true)
        end)
    end
    return buyData
end

-- 更新商品信息
function XUiPanelFashionList:UpdateGoods(goodsId)
    for k, v in pairs(self.GoodsList) do
        local isTargetGoods = v.Id == goodsId
        if self.IsSkinShop then
            for _, purchaseOption in ipairs(v) do
                if purchaseOption.GoodsData.Id == goodsId then
                    isTargetGoods = true
                    break
                end
            end
        end
        if isTargetGoods then
            local grid = self.DynamicTable:GetGridByIndex(k)
            grid:UpdateData(v, self.SkinCurrencyFilterIndex)
        end
    end
end

function XUiPanelFashionList:SaveGoodsOrder() -- 刚购买完的 0.5 秒内刷新列表时，不让刚买的商品立刻跳位置
    self.GoodsOrder = {}
    if self.IsSkinShop then
        for index, data in ipairs(self.GoodsList) do
            self.GoodsOrder[data[1].GoodsData.RewardGoods.TemplateId] = index
        end
    else
        XShopManager.SaveGoodsOrder(self.GoodsList, self.GoodsOrder)
    end
end

function XUiPanelFashionList:SortByOldGoodsOrder()
    if self.IsSkinShop then
        table.sort(self.GoodsList, function(a, b)
            local orderA = self.GoodsOrder[a[1].GoodsData.RewardGoods.TemplateId] or math.huge
            local orderB = self.GoodsOrder[b[1].GoodsData.RewardGoods.TemplateId] or math.huge
            return orderA < orderB
        end)
    else
        self.GoodsList = XShopManager.SortByOldGoodsOrder(self.GoodsList, self.GoodsOrder)
    end
end

return XUiPanelFashionList
