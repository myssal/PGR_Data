local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

---@class XUiShopPopupItemDetail : XLuaUi
---@field BtnClose XUiComponent.XUiButton
---@field BtnTanchuangClose XUiComponent.XUiButton
---@field PanelShop UnityEngine.RectTransform
---@field TxtShopName UnityEngine.UI.Text
---@field PanelItem UnityEngine.RectTransform
---@field PanelScene UnityEngine.RectTransform
---@field PanelSkin UnityEngine.RectTransform
---@field BtnBuy02 XUiComponent.XUiButton
---@field BtnBuy01 XUiComponent.XUiButton
local XUiShopPopupItemDetail = XLuaUiManager.Register(XLuaUi, "UiShopPopupItemDetail")

local ColorRed = CS.XGame.ClientConfig:GetString("ShopCanNotBuyColor")
local ColorBlack = CS.XGame.ClientConfig:GetString("ShopCanBuyColor")
local CountBaseNumber = 100
local BuyCount = 1

function XUiShopPopupItemDetail:OnAwake()
    self.ShopCanBuyColor = XUiHelper.Hexcolor2Color(ColorBlack)
    self.ShopCanNotBuyColor = XUiHelper.Hexcolor2Color(ColorRed)
    self.BtnClose.CallBack = function() self:Close() end
    self.BtnTanchuangClose.CallBack = function() self:Close() end
    -- BtnBuy01/02 = 同一主题包的两种货币购买选项（ConsumeList 第1/2项，二选一）
    self.BtnBuy01.CallBack = function() self:OnBuyGoods(self.Data, 1) end
    self.BtnBuy02.CallBack = function() self:OnBuyGoods(self.Data, 2) end
end

---@param parent XUiShop 商店父界面
---@param data table 主题包商品（RewardGoods.TemplateId 为 Background.Id）
function XUiShopPopupItemDetail:OnStart(parent, data, cb, proxy)
    self.Parent = parent
    self.Data = data
    self.CallBack = cb
    self.Proxy = proxy
    self.ShopId = parent:GetCurShopId()

    -- 主题包 = 场景 + Background.LinkMainUiSkin 派生（与 XUiSceneSettingObtain 同源）
    self.SkinId = XMVCA.XMainUiSkin:ExGetThemePackSkinId(data.RewardGoods.TemplateId)

    self.Grid = XUiGridCommon.New(self, self.PanelShop)
    self.SceneGrid = XUiGridCommon.New(self, self.PanelScene)
    if self.SkinId ~= 0 then
        self.SkinGrid = XUiGridCommon.New(self, self.PanelSkin)
    else
        -- 无联动皮肤：隐藏皮肤物品格（合法空态）
        self.PanelSkin.gameObject:SetActiveEx(false)
    end

    -- 主题包物品格点击分流（不落通用物品 tip，ProxyClickFunc 返回 false 拦截）：
    -- Grid(主图)/GridScene 走场景预览流程（同 SettingMain 场景页预览）；
    -- GridSkin 走界面页皮肤预览流程（同设置界面皮肤页效果预览，UiSceneUiTip 装配态）
    local sceneId = data.RewardGoods.TemplateId
    local openScenePreview = function()
        XDataCenter.PhotographManager.OpenScenePreview(sceneId)
        return false
    end
    local openSkinPreview = function()
        XMVCA.XMainUiSkin:ExOpenMainUiSkinPreview(self.SkinId, "UiSceneUiTip", XMVCA.XMainUiSkin.PreviewOpenType.Assembly)
        return false
    end
    self.Grid:SetProxyClickFunc(openScenePreview)
    self.SceneGrid:SetProxyClickFunc(openScenePreview)
    if self.SkinGrid then
        self.SkinGrid:SetProxyClickFunc(openSkinPreview)
    end

    -- 第二种货币（ConsumeList 第2项）不存在时隐藏 BtnBuy02
    self.Buy01Texts = self:InitBuyTexts(self.BtnBuy01, true)
    if self:GetConsumeByIndex(data, 2) then
        self.Buy02Texts = self:InitBuyTexts(self.BtnBuy02, false)
    else
        self.BtnBuy02.gameObject:SetActiveEx(false)
    end

    self:RefreshCommon()
    self:RefreshBuyButton(self.BtnBuy01, self.Buy01Texts, data, 1)
    if self.Buy02Texts then
        self:RefreshBuyButton(self.BtnBuy02, self.Buy02Texts, data, 2)
    end
end

-- region 视图

function XUiShopPopupItemDetail:RefreshCommon()
    local template = XDataCenter.PhotographManager.GetSceneTemplateById(self.Data.RewardGoods.TemplateId)
    self.TxtShopName.text = template.Name
    self.Grid:Refresh(self.Data.RewardGoods, nil, true)
    self.Grid:ShowCount(false)
    -- 包内物品明细：第1格场景物品、第2格皮肤物品
    self.SceneGrid:Refresh(self.Data.RewardGoods)
    if self.SkinGrid then
        self.SkinGrid:Refresh({ TemplateId = self.SkinId, Count = 1 })
    end
end

---购买按钮文本槽位解析：价格/划线原价走 XUiButton.TxtGroupList 组 API（一次覆盖 Normal/Press 两态），
---组号按组内首个 Text 的 objName 自描述定位（TxtPrice/TxtOriginalPrice1），不依赖 prefab 配置顺序；
---货币图标走 XUiButton.RawImageList（prefab 已配 Normal/Press 两态）；限购/持有/折扣角标为非组节点，维持 Find。
function XUiShopPopupItemDetail:InitBuyTexts(btn, hasSaleRate)
    local priceGroupId, originalPriceGroupId
    local txtGroupList = btn.TxtGroupList
    for i = 0, txtGroupList.Count - 1 do
        local firstText = txtGroupList[i].TxtList[0]
        if firstText then
            if firstText.name == "TxtPrice" then
                priceGroupId = i
            elseif firstText.name == "TxtOriginalPrice1" then
                originalPriceGroupId = i
            end
        end
    end

    local tf = btn.transform
    local texts = {
        PriceGroupId = priceGroupId,
        OriginalPriceGroupId = originalPriceGroupId,
        TxtLimitBuy = tf:Find("PanelInformation/TxtLimitBuy"):GetComponent(typeof(CS.UnityEngine.UI.Text)),
        TxtHave = tf:Find("PanelInformation/TxtHave"):GetComponent(typeof(CS.UnityEngine.UI.Text)),
    }
    if hasSaleRate then
        texts.Tab = tf:Find("Tab")
        texts.TxtSaleRate = tf:Find("Tab/TxtSaleRate"):GetComponent(typeof(CS.UnityEngine.UI.Text))
    end
    return texts
end

function XUiShopPopupItemDetail:RefreshBuyButton(btn, texts, goods, consumeIndex)
    local consume = self:GetConsumeByIndex(goods, consumeIndex)
    local sales = self:GetCurSales(goods)
    local price = math.floor(consume.Count * sales / CountBaseNumber) * BuyCount
    local itemCount = self:GetCount(consume.Id)
    local color = itemCount >= price and self.ShopCanBuyColor or self.ShopCanNotBuyColor

    -- 可见价格层是 TxtPrice 节点自身的 Text（其下同名 Text 子节点为不可见残留），组 API 一次覆盖两态文本+颜色
    btn:SetNameAndColorByGroup(texts.PriceGroupId, tostring(price), color)
    btn:SetRawImage(XDataCenter.ItemManager.GetItemBigIcon(consume.Id))

    -- 折扣：划线原价 + 折扣角标
    local hasDiscount = sales < CountBaseNumber
    btn:ActiveTextByGroup(texts.OriginalPriceGroupId, hasDiscount)
    if hasDiscount then
        btn:SetNameByGroup(texts.OriginalPriceGroupId, tostring(consume.Count))
        if texts.TxtSaleRate then
            texts.TxtSaleRate.text = XUiHelper.GetDiscountText(sales)
            texts.Tab.gameObject:SetActiveEx(true)
        end
    elseif texts.Tab then
        texts.Tab.gameObject:SetActiveEx(false)
    end

    -- 限购
    local totalBuyTimes = goods.TotalBuyTimes or 0
    if goods.BuyTimesLimit and goods.BuyTimesLimit > 0 then
        local limitLabel = XShopConfigs.GetBuyLimitLabel(goods.AutoResetClockId)
        texts.TxtLimitBuy.text = string.format(limitLabel, goods.BuyTimesLimit - totalBuyTimes)
    else
        texts.TxtLimitBuy.gameObject:SetActiveEx(false)
    end

    -- 已持有 / 售罄置灰
    local goodsType = XArrangeConfigs.GetType(goods.RewardGoods.TemplateId)
    if goodsType == XArrangeConfigs.Types.Furniture or goodsType == XArrangeConfigs.Types.GuildGoods then
        texts.TxtHave.gameObject:SetActiveEx(false)
    else
        local count = XGoodsCommonManager.GetGoodsCurrentCount(goods.RewardGoods.TemplateId)
        texts.TxtHave.text = CS.XTextManager.GetText("CurrentlyHas", count)
    end
    local soldOut = goods.BuyTimesLimit and goods.BuyTimesLimit > 0 and totalBuyTimes >= goods.BuyTimesLimit
    btn:SetDisable(soldOut)
end

-- endregion

-- region 数据

function XUiShopPopupItemDetail:GetConsumeByIndex(goods, index)
    local consume
    local i = 0
    XTool.LoopMap(goods.ConsumeList, function(_, c)
        i = i + 1
        if i == index then
            consume = c
        end
    end)
    return consume
end

function XUiShopPopupItemDetail:GetCurSales(goods)
    local sales = 100
    local onSales = {}
    XTool.LoopMap(goods.OnSales, function(k, v)
        onSales[#onSales + 1] = { Key = k, Value = v }
    end)
    table.sort(onSales, function(a, b) return a.Key < b.Key end)
    local totalBuyTimes = goods.TotalBuyTimes or 0
    for _, item in ipairs(onSales) do
        if totalBuyTimes >= item.Key - 1 then
            sales = item.Value
        end
    end
    return sales
end

function XUiShopPopupItemDetail:GetCount(id)
    if self.Proxy and self.Proxy.GetCount then
        return self.Proxy.GetCount(id)
    end
    return XDataCenter.ItemManager.GetCount(id)
end

-- endregion

-- region 购买

function XUiShopPopupItemDetail:OnBuyGoods(goods, consumeIndex)
    local totalBuyTimes = goods.TotalBuyTimes or 0
    if goods.BuyTimesLimit and goods.BuyTimesLimit > 0 and totalBuyTimes >= goods.BuyTimesLimit then
        if not XMVCA.XEquip:ShowBoxOverLimitText() then
            XUiManager.TipText("ShopHaveNotBuyCount")
        end
        return
    end
    local consume = self:GetConsumeByIndex(goods, consumeIndex)
    local sales = self:GetCurSales(goods)
    local price = math.floor(consume.Count * sales / CountBaseNumber) * BuyCount
    self:DoBuyGoods(goods, consume.Id, price)
end

function XUiShopPopupItemDetail:DoBuyGoods(goods, consumeId, price)
    -- 货币校验：黑卡/付费石不足跳充值，其他货币不足走通用不足弹窗
    if consumeId == XDataCenter.ItemManager.ItemId.HongKa then
        if not XDataCenter.ItemManager.CheckItemCountById(consumeId, price) then
            XUiManager.TipText("ShopItemHongKaNotEnough")
            XLuaUiManager.Open("UiPurchase", XPurchaseConfigs.TabsConfig.Pay)
            return
        end
    elseif consumeId == XDataCenter.ItemManager.ItemId.PaidGem then
        if not XDataCenter.ItemManager.CheckItemCountById(consumeId, price) then
            XUiManager.TipText("ShopItemPaidGemNotEnough")
            XLuaUiManager.Open("UiPurchase", XPurchaseConfigs.TabsConfig.HK)
            return
        end
    else
        local retry = function()
            self:DoBuyGoods(goods, consumeId, price)
        end
        if not XDataCenter.ItemManager.DoNotEnoughBuyAsset(consumeId, price, BuyCount, retry, "BuyNeedItemInsufficient") then
            return
        end
    end

    local doBuy = function()
        XShopManager.BuyShop(self.ShopId, goods.Id, BuyCount, function()
            if self.CallBack then
                self.CallBack(BuyCount)
            end
            XUiManager.TipText("BuySuccess")
            self.Parent:RefreshBuy()
            self:Close()
        end)
    end

    -- 大额消费二次确认
    if XShopManager.IsNeedSecondConfirm(consumeId, price, BuyCount) then
        XShopManager.OpenBuySecondConfirm(consumeId, price, BuyCount, goods.RewardGoods.TemplateId, nil, doBuy)
        return
    end
    doBuy()
end

-- endregion

return XUiShopPopupItemDetail
