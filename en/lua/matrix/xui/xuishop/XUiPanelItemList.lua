local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiGridShop = require("XUi/XUiShop/XUiGridShop")
local XUiGridMainShop = require("XUi/XUiShop/XUiGridMainShop")
local XUiPanelItemList = XClass(nil, "XUiPanelItemList")

function XUiPanelItemList:Ctor(ui, parent,rootUi, uiParams, refreshCb, isMainShop)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    self.Ui = ui
    self.Parent = parent
	self.RootUi = rootUi or parent
    self.UiParams = uiParams
    self.RefreshCb = refreshCb
    self._IsMainShop = isMainShop
    self.GoodsList = {}
    self.GoodsContainer = {}
    self.GoodsOrder = {}
    self:SetCountUpdateListener()
    self:Init()
end

function XUiPanelItemList:SetCountUpdateListener()
    XDataCenter.ItemManager.AddCountUpdateListener(XDataCenter.ItemManager.ItemId.FreeGem, function() self:RefreshGoodsPrice() end, self.Ui)
    XDataCenter.ItemManager.AddCountUpdateListener(XDataCenter.ItemManager.ItemId.Coin,function() self:RefreshGoodsPrice() end, self.Ui)
end

function XUiPanelItemList:RefreshGoodsPrice()
    for _,v in pairs(self.DynamicTable:GetGrids()) do
        v:RefreshPrice()
    end
end

function XUiPanelItemList:Init()
    XTool.InitUiObject(self)
    self.DynamicTable = XDynamicTableNormal.New(self.Transform)
    local gridClass = self._IsMainShop and XUiGridMainShop or XUiGridShop
    self.DynamicTable:SetProxy(gridClass)
    self.DynamicTable:SetDelegate(self)
end

function XUiPanelItemList:HidePanel()
    if not XTool.UObjIsNil(self.GameObject) then
        self.GameObject:SetActiveEx(false)
    end
end

function XUiPanelItemList:ShowPanel(id)
    self.GameObject:SetActive(true)
    self.IsSkinShop = false
    self.SkinCurrencyFilterIndex = nil
    self.GoodsList = XShopManager.GetShopGoodsList(id)

    self:ShowGoods()
    self.DynamicTable:SetDataSource(self.GoodsList)
    self.DynamicTable:ReloadDataASync()
end

function XUiPanelItemList:ShowScreenPanel(shopId,groupId,selectTag,isKeepOrder,skinShopIds,skinCurrencyFilterIndex)
    self.GameObject:SetActive(true)
    self.SkinCurrencyFilterIndex = skinCurrencyFilterIndex
    self.IsSkinShop = skinShopIds ~= nil
    if self.IsSkinShop then
        self.GoodsList = XShopManager.GetSkinShopGoodsList(skinShopIds, groupId, selectTag)
        self.GoodsList = XShopManager.FilterSkinShopGoodsByCurrency(self.GoodsList, skinCurrencyFilterIndex)
    else
        self.GoodsList = XShopManager.GetScreenGoodsListByTag(shopId,groupId,selectTag)
    end
    if isKeepOrder then
        self:SortByOldGoodsOrder()
    else
        self:SaveGoodsOrder()
    end
    self:ShowGoods()
    self.DynamicTable:SetDataSource(self.GoodsList)
    self.DynamicTable:ReloadDataASync()
end


--动态列表事件
function XUiPanelItemList:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:Init(self.Parent,self.RootUi, self.UiParams)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self.GoodsList[index]
        local purchaseOption = self.IsSkinShop and self:_GetPurchaseOption(data, self.SkinCurrencyFilterIndex)
        local displayData = purchaseOption and purchaseOption.GoodsData or data
        local shopId = purchaseOption and purchaseOption.ShopId or self.Parent:GetCurShopId()
        grid:UpdateData(displayData, self.UiParams, shopId, self.IsSkinShop and data or nil,
                self.SkinCurrencyFilterIndex)
        if self.RefreshCb then
            self.RefreshCb(grid, index)
        end
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RECYCLE then
        grid:OnRecycle()
    end
end

--初始化列表
function XUiPanelItemList:ShowGoods()
    --商品数量显示
    if not self.GoodsList or #self.GoodsList <= 0 then
        if self.TxtDesc then
            self.TxtDesc.gameObject:SetActive(true)
        end
        if self.TxtHint then
            self.TxtHint.text = CS.XTextManager.GetText("ShopNoGoodsDesc")
        end
    else
        if self.TxtDesc then
            self.TxtDesc.gameObject:SetActive(false)
        end
        if self.TxtHint then
            self.TxtHint.text = ""
        end
    end

    --self:UpdateGoods()
end

--更新商品信息
function XUiPanelItemList:UpdateGoods(goodsId)
    for k, v in pairs(self.GoodsList) do
        if self:_ContainsGoodsId(v, goodsId) then
            local grid = self.DynamicTable:GetGridByIndex(k)
            local purchaseOption = self.IsSkinShop and self:_GetPurchaseOption(v, self.SkinCurrencyFilterIndex)
            local displayData = purchaseOption and purchaseOption.GoodsData or v
            local shopId = purchaseOption and purchaseOption.ShopId or self.Parent:GetCurShopId()
            grid:UpdateData(displayData, self.UiParams, shopId, self.IsSkinShop and v or nil,
                    self.SkinCurrencyFilterIndex)
        end
    end
end

function XUiPanelItemList:SaveGoodsOrder()
    self.GoodsOrder = {}
    if self.IsSkinShop then
        for index, data in ipairs(self.GoodsList) do
            self.GoodsOrder[self:_GetGoodsOrderId(data)] = index
        end
    else
        XShopManager.SaveGoodsOrder(self.GoodsList, self.GoodsOrder)
    end
end

function XUiPanelItemList:SortByOldGoodsOrder()
    if self.IsSkinShop then
        table.sort(self.GoodsList, function(a, b)
            local orderA = self.GoodsOrder[self:_GetGoodsOrderId(a)] or math.huge
            local orderB = self.GoodsOrder[self:_GetGoodsOrderId(b)] or math.huge
            return orderA < orderB
        end)
    else
        self.GoodsList = XShopManager.SortByOldGoodsOrder(self.GoodsList, self.GoodsOrder)
    end
end

function XUiPanelItemList:_GetPurchaseOption(purchaseOptionList, currencyType)
    for _, purchaseOption in ipairs(purchaseOptionList) do
        if currencyType == XShopManager.SkinCurrencyType.All
                or purchaseOption.CurrencyType == currencyType then
            return purchaseOption
        end
    end
end

function XUiPanelItemList:_GetGoodsOrderId(data)
    local goodsData = data[1] and data[1].GoodsData or data
    return data[1] and goodsData.RewardGoods.TemplateId or goodsData.Id
end

function XUiPanelItemList:_ContainsGoodsId(data, goodsId)
    if data[1] and data[1].GoodsData then
        for _, purchaseOption in ipairs(data) do
            if purchaseOption.GoodsData.Id == goodsId then
                return true
            end
        end
        return false
    end
    return data.Id == goodsId
end

return XUiPanelItemList
