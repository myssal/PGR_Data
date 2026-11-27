local XUiButtonLongClick = require("XUi/XUiCommon/XUiButtonLongClick")
local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")



---@class XUiShopPopupExchange : XLuaUi
local XUiShopPopupExchange = XLuaUiManager.Register(XLuaUi, "UiShopPopupExchange")

local MaxCount = CS.XGame.Config:GetInt("ShopBuyGoodsCountLimit")
local CanNotBuyColor = CS.XGame.ClientConfig:GetString("ShopCanNotBuyColor")
local CanBuyColor = CS.XGame.ClientConfig:GetString("ShopCanBuyColor")
local LongClickInterval = 100
local LongClickSpeedBase = 150
local TenAddCount = 10  -- 点击+10按钮时增加的兑换数量
local CountBase = 100

function XUiShopPopupExchange:OnStart(parent, shopId, goodsData, callback, shopCanBuyColor, proxy, isDefaultMax)
    if not goodsData then
        self:Close()
        return
    end

    self.Parent = parent
    self.ShopId = shopId
    self.Data = goodsData
    self.CallBack = callback
    self.ShopCanBuyColor = shopCanBuyColor or CanBuyColor
    self.Proxy = proxy
    self.IsDefaultMax = isDefaultMax  -- 是否默认选中最大的兑换数量，false时兑换数量选择1
    self.MinCount = 1
    self.Count = 1
    self.MaxCount = 1
    self.CanBuyCount = 1

    self:SetSelectTextData()

    self.Grid = XUiGridCommon.New(self, self.Grid256New)
    self:InitPanel()

    self:AutoAddListener()
    self.WgtBtnAddSelect = self.BtnAdd.gameObject:GetComponent("XUiPointer")
    self.WgtBtnMinusSelect = self.BtnReduce.gameObject:GetComponent("XUiPointer")

    XUiButtonLongClick.New(self.WgtBtnAddSelect, LongClickInterval, self, nil,
        self.BtnAddSelectLongClickCallback, nil, true)
    XUiButtonLongClick.New(self.WgtBtnMinusSelect, LongClickInterval, self, nil,
        self.BtnMinusSelectLongClickCallback, nil, true)
end

function XUiShopPopupExchange:AutoAddListener()
    self.BtnMax.CallBack = handler(self, self.OnBtnMaxClick)
    self.BtnConfirm.CallBack = handler(self, self.OnBtnUseClick)
    self.BtnAdd.CallBack = handler(self, self.OnBtnAddSelectClick)
    self.BtnReduce.CallBack = handler(self, self.OnBtnMinusSelectClick)
    self.BtnTanchuangClose.CallBack = handler(self, self.OnBtnBlockClick)
    self.BtnClose.CallBack = handler(self, self.OnBtnBlockClick)

    if self.BtnTen then
        self.BtnTen:AddEventListener(handler(self, self.OnBtnTenClick))
    end

    self.TxtSelect.onValueChanged:AddListener(handler(self, self.OnSelectTextChange))
    self.TxtSelect.onEndEdit:AddListener(handler(self, self.OnSelectTextInputEnd))
end

function XUiShopPopupExchange:SetSelectTextData()
    self.TxtSelect.characterLimit = 4
    self.TxtSelect.contentType = CS.UnityEngine.UI.InputField.ContentType.IntegerNumber
end

function XUiShopPopupExchange:InitPanel()
    self.Consumes = {}
    self.BuyConsumes = {}

    XTool.LoopMap(self.Data.ConsumeList, function(_, consume)
        table.insert(self.Consumes, {
            Id = consume.Id,
            Count = consume.Count,
        }) -- 单次基础消耗
        table.insert(self.BuyConsumes, {
            Id = consume.Id,
            Count = 0,
        }) -- 实际总消耗
    end)

    if not self.Data.RewardGoods then
        self:Close()
        return
    end

    self:RefreshCommon() -- 新的兑换界面用Gird256New显示兑换道具
    self:RefreshRoleTips()
    self:RefreshItemInfo()
    self:GetSalesInfo()
    self:GetMaxCount()
    self:RefreshConsumes()
    self:SetCanBuyCount()
    self:JudgeBuy()
    self:SetCanAddOrMinusBtn()
    if self.IsDefaultMax then
        self:OnBtnMaxClick()
    else
        self.TxtSelect.text = self.Count
    end
end

function XUiShopPopupExchange:RefreshCommon()
    self.Grid:Refresh(self.Data.RewardGoods, nil, true)
    self.Grid:ShowCount(false)
    self.TxtCount.text = CS.XTextManager.GetText("ShopGridCommonCount", self.Data.RewardGoods.Count)
end

function XUiShopPopupExchange:RefreshRoleTips()
    local itemId = self.Data.RewardGoods.TemplateId
    local characterId = XMVCA.XCharacter:GetCharcterIdByFragmentItemId(itemId)
    if not characterId or not XMVCA.XCharacter:IsOwnCharacter(characterId) then
        self.RoleTips.gameObject:SetActiveEx(false)
        return
    end

    local currentQuality = XMVCA.XCharacter:GetCharacterQuality(characterId)
    local maxQuality = XMVCA.XCharacter:GetCharMaxQuality(characterId)
    if currentQuality >= maxQuality then
        self.RoleTips.gameObject:SetActiveEx(false)
        return
    end

    local nextQuality = currentQuality + 1
    local currentLevel = XMVCA.XCharacter:GetCharacterQualityDesc(currentQuality)
    local nextLevel = XMVCA.XCharacter:GetCharacterQualityDesc(nextQuality)
    local needToBuy = XMVCA.XCharacter:GetNextQualityNeedToBuyCount(characterId)
    self.RoleTips.gameObject:SetActiveEx(true)
    self.TextRoleTips.text = CS.XTextManager.GetText("ShopItemRoleTips", currentLevel, needToBuy, nextLevel)
end

function XUiShopPopupExchange:RefreshItemInfo()
    local rewardId = self.Data.RewardGoods.TemplateId
    local rewardGoodsShowParams = XGoodsCommonManager.GetGoodsShowParamsByTemplateId(rewardId)
    local goodsType = XArrangeConfigs.GetType(rewardId)
    local isHideOwnCount = goodsType == XArrangeConfigs.Types.Furniture
            or goodsType == XArrangeConfigs.Types.GuildGoods  -- 家具和工会商品不显示拥有的数量
    self.RImgAfterCost:SetRawImage(rewardGoodsShowParams.BigIcon or rewardGoodsShowParams.Icon)
    self.TxtAfterName.text = rewardGoodsShowParams.Name
    self.TxtAfterCostCount.transform.parent.gameObject:SetActiveEx(not isHideOwnCount)
    if not isHideOwnCount then
        self.TxtAfterCostCount.text = XGoodsCommonManager.GetGoodsCurrentCount(rewardId)
    end

    local consume = self.Consumes[1]
    local isFree = not consume
    self.TxtBeforeName.transform.parent.gameObject:SetActiveEx(not isFree)
    if isFree then
        return
    end

    self.RImgBeforeCost:SetRawImage(XDataCenter.ItemManager.GetItemBigIcon(consume.Id))
    self.TxtBeforeName.text = XDataCenter.ItemManager.GetItemName(consume.Id)
    self.TxtBeforeCostCount.text = self:GetCountProxy(consume.Id)
end

function XUiShopPopupExchange:GetSalesInfo()
    self.OnSales = {}
    XTool.LoopMap(self.Data.OnSales, function(count, sales)
        self.OnSales[count] = sales
    end)
end

function XUiShopPopupExchange:GetMaxCount()
    self.Sales = CountBase
    local sortedKeys = {}
    for count in pairs(self.OnSales) do
        table.insert(sortedKeys, count)
    end
    table.sort(sortedKeys)

    local leftSalesGoods = MaxCount
    for _, count in ipairs(sortedKeys) do
        if self.Data.TotalBuyTimes >= count - 1 then
            self.Sales = self.OnSales[count]
        else
            leftSalesGoods = count - self.Data.TotalBuyTimes - 1
            break
        end
    end

    local leftShopTimes = XShopManager.GetShopLeftBuyTimes(self.ShopId) or MaxCount
    local leftGoodsTimes = MaxCount
    if self.Data.BuyTimesLimit and self.Data.BuyTimesLimit > 0 then
        leftGoodsTimes = self.Data.BuyTimesLimit - self.Data.TotalBuyTimes
    end

    self.MaxCount = math.min(leftGoodsTimes, leftShopTimes, leftSalesGoods)
    self.MaxCount = XMVCA.XEquip:GetMaxCountOfBoxOverLimit(
        self.Data.RewardGoods.TemplateId,
        self.MaxCount,
        self.Data.RewardGoods.Count
    )

    if self.BuyHintText then
        local textKey = self.MaxCount < math.min(leftGoodsTimes, leftShopTimes, leftSalesGoods)
                and "MaxCanShopBuyText" or "CanShopBuyText"
        self.BuyHintText.text = CS.XTextManager.GetText(textKey)
    end
end

function XUiShopPopupExchange:RefreshConsumes()
    for index, consume in ipairs(self.Consumes) do
        local buyConsume = self.BuyConsumes[index]
        buyConsume.Id = consume.Id
        buyConsume.Count = math.floor(consume.Count * self.Sales / CountBase) * self.Count
    end

    local consume = self.BuyConsumes[1]
    if consume then
        self.TxtNeedNum.text = math.floor(consume.Count)
    end
end

function XUiShopPopupExchange:SetCanBuyCount()
    local canBuyCount = self.MaxCount
    for _, consume in ipairs(self.BuyConsumes) do
        local itemCount = self:GetCountProxy(consume.Id)
        local singleCount = math.floor(consume.Count / self.Count)
        if singleCount > 0 then
            canBuyCount = math.min(math.floor(itemCount / singleCount), canBuyCount)
        end
    end
    self.CanBuyCount = math.max(self.MinCount, canBuyCount)
end

function XUiShopPopupExchange:JudgeBuy()
    self.HaveNotBuyCount = self.Count > self.MaxCount or self.Count == 0
    self.NotEnough = {}
    if self.HaveNotBuyCount then
        return
    end

    for index, consume in ipairs(self.BuyConsumes) do  -- 当前配置下 self.BuyConsumes 长度一定是 1，后面真的存在多种消耗时再修改
        local itemCount = self:GetCountProxy(consume.Id)
        local isEnough = consume.Count <= itemCount
        self:ChangeCostColor(isEnough, index)
        if not isEnough then
            self.NotEnough[index] = {
                ItemId = consume.Id,
                UseItemCount = consume.Count,
            }
        end
    end
end

function XUiShopPopupExchange:ChangeCostColor(isEnough, index)
    if index ~= 1 then
        return
    end
    local color = isEnough and self.ShopCanBuyColor or CanNotBuyColor
    self.TxtNeedNum.color = XUiHelper.Hexcolor2Color(color)
end

function XUiShopPopupExchange:SetCanAddOrMinusBtn()
    self.BtnReduce.interactable = self.Count > self.MinCount
    self.BtnAdd.interactable = self.MaxCount > self.Count
    self.BtnMax:SetDisable(self.MaxCount <= 1)
    self.BtnTen:SetDisable(self.MaxCount <= 1)
    self.PanelTxt.gameObject:SetActiveEx(self.MaxCount < MaxCount)
    self.TxtCanBuy.text = self.MaxCount
end

function XUiShopPopupExchange:OnBtnBlockClick()
    self:Close()
end

function XUiShopPopupExchange:RemoveUI()
    XLuaUiManager.Remove(self.Name)
end

function XUiShopPopupExchange:OnBtnAddSelectClick()
    if self.Count + 1 > self.MaxCount then
        XMVCA.XEquip:ShowBoxOverLimitText()
        return
    end
    self.Count = self.Count + 1
    self:RefreshConsumes()
    self:JudgeBuy()
    self.TxtSelect.text = self.Count
    self:SetCanAddOrMinusBtn()
end

function XUiShopPopupExchange:OnBtnMinusSelectClick()
    if self.Count - 1 < self.MinCount then
        return
    end
    self.Count = self.Count - 1
    self:RefreshConsumes()
    self:JudgeBuy()
    self.TxtSelect.text = self.Count
    self:SetCanAddOrMinusBtn()
end

function XUiShopPopupExchange:BtnAddSelectLongClickCallback(time)
    if self.Count + 1 > self.MaxCount then
        XMVCA.XEquip:ShowBoxOverLimitText()
        return
    end

    local delta = math.max(0, math.floor(time / LongClickSpeedBase))
    self.Count = math.min(self.Count + delta, self.MaxCount)
    self:RefreshConsumes()
    self:JudgeBuy()
    self.TxtSelect.text = self.Count
    self:SetCanAddOrMinusBtn()
end

function XUiShopPopupExchange:BtnMinusSelectLongClickCallback(time)
    if self.Count - 1 < self.MinCount then
        return
    end

    local delta = math.max(0, math.floor(time / LongClickSpeedBase))
    self.Count = self.Count - delta
    if self.Count <= 0 then
        self.Count = 0
    end
    self:RefreshConsumes()
    self:JudgeBuy()
    self.TxtSelect.text = self.Count
    self:SetCanAddOrMinusBtn()
end

function XUiShopPopupExchange:OnBtnMaxClick()
    self.Count = math.min(self.MaxCount, self.CanBuyCount)
    self:RefreshConsumes()
    self:JudgeBuy()
    self.TxtSelect.text = self.Count
    self:SetCanAddOrMinusBtn()
end

function XUiShopPopupExchange:OnBtnTenClick()
    if self.Count >= self.MaxCount then
        XMVCA.XEquip:ShowBoxOverLimitText()
        return
    end
    
    local limitCount = self.CanBuyCount
    if self.Count > self.CanBuyCount then
        limitCount = self.MaxCount
    end

    self.Count = math.min(self.Count + TenAddCount, limitCount)
    self:RefreshConsumes()
    self:JudgeBuy()
    self.TxtSelect.text = self.Count
    self:SetCanAddOrMinusBtn()
end

function XUiShopPopupExchange:OnSelectTextChange()
    if self.TxtSelect.text == nil or self.TxtSelect.text == "" then
        return
    end

    if self.TxtSelect.text == "0" then
        self.TxtSelect.text = 1
    end

    local count = tonumber(self.TxtSelect.text)
    if not count or count <= 0 then
        count = 1
        self.TxtSelect.text = count
    end

    local currentMaxCount = math.max(math.min(MaxCount, self.MaxCount), 1)
    if count > currentMaxCount then
        count = currentMaxCount
        self.TxtSelect.text = count
    end

    self.Count = count
    self:RefreshConsumes()
    self:JudgeBuy()
end

function XUiShopPopupExchange:OnSelectTextInputEnd()
    if self.TxtSelect.text == nil or self.TxtSelect.text == "" then
        self.TxtSelect.text = 1
        self.Count = tonumber(self.TxtSelect.text)
        self:RefreshConsumes()
        self:JudgeBuy()
    end
end

function XUiShopPopupExchange:OnBtnUseClick()
    if self.HaveNotBuyCount then
        if not XMVCA.XEquip:ShowBoxOverLimitText() then
            XUiManager.TipText("ShopHaveNotBuyCount")
        end
        return
    end

    local continueBuy = function()
        for index, consume in pairs(self.NotEnough) do
            if consume.ItemId == XDataCenter.ItemManager.ItemId.PaidGem then
                if not XDataCenter.ItemManager.CheckItemCountById(consume.ItemId, consume.UseItemCount) then
                    XUiManager.TipText("ShopItemPaidGemNotEnough")
                    XLuaUiManager.Open("UiPurchase", XPurchaseConfigs.TabsConfig.HK)
                    return
                end
            elseif consume.ItemId == XDataCenter.ItemManager.ItemId.HongKa then
                if not XDataCenter.ItemManager.CheckItemCountById(consume.ItemId, consume.UseItemCount) then
                    XUiManager.TipText("ShopItemHongKaNotEnough")
                    XLuaUiManager.Open("UiPurchase", XPurchaseConfigs.TabsConfig.Pay)
                    return
                end
            elseif not XDataCenter.ItemManager.DoNotEnoughBuyAsset(
                    consume.ItemId,
                    consume.UseItemCount,
                    1,
                    handler(self, self.OnBtnUseClick),
                    "BuyNeedItemInsufficient"
            ) then
                return
            end
            self.NotEnough[index] = nil
        end

        local buy = function()
            XShopManager.BuyShop(self.ShopId, self.Data.Id, self.Count, function()
                if self.CallBack then
                    self.CallBack(self.Count)
                end
                XUiManager.TipText("BuySuccess")
                self.Parent:RefreshBuy()
                self:RemoveUI()
            end)
        end

        for _, consume in ipairs(self.BuyConsumes) do
            if XShopManager.IsNeedSecondConfirm(consume.Id, consume.Count, self.Count) then
                XShopManager.OpenBuySecondConfirm(
                    consume.Id,
                    consume.Count,
                    self.Count,
                    self.Data.RewardGoods.TemplateId,
                    nil,
                    function()
                        self:CheckBuyItemTypeOfWeaponFashion(buy)
                    end
                )
                return
            end
        end

        self:CheckBuyItemTypeOfWeaponFashion(buy)
    end

    if self.Proxy and self.Proxy.CheckPaidGemTip and self.Proxy.CheckPaidGemTip(self) then
        local title = CS.XTextManager.GetText("TipTitle")
        local content = CS.XTextManager.GetText("CheckPaidGemTip")
        XLuaUiManager.Open("UiDialog", title, content, XUiManager.DialogType.Normal, nil, continueBuy)
    else
        continueBuy()
    end
end

function XUiShopPopupExchange:CheckBuyItemTypeOfWeaponFashion(callback)
    local templateId = self.Data.RewardGoods.TemplateId
    if XDataCenter.ItemManager.IsWeaponFashion(templateId) then
        local fashionId = XDataCenter.ItemManager.GetWeaponFashionId(templateId)
        if XDataCenter.WeaponFashionManager.CheckHasFashion(fashionId) then
            local textKey = XDataCenter.ItemManager.IsWeaponFashionTimeLimit(templateId)
                    and "BuyWeaponFashionIsTimeLimit" or "BuyWeaponFashionIsNotTimeLimit"
            self:TipDialog(nil, callback, textKey)
            return
        end
    end
    callback()
end

function XUiShopPopupExchange:GetCountProxy(itemId)
    if self.Proxy and self.Proxy.GetCount then
        return self.Proxy.GetCount(itemId)
    end
    return XDataCenter.ItemManager.GetCount(itemId)
end

function XUiShopPopupExchange:TipDialog(cancelCallback, confirmCallback, textKey)
    XLuaUiManager.Open("UiDialog", CS.XTextManager.GetText("TipTitle"), CS.XTextManager.GetText(textKey),
        XUiManager.DialogType.Normal, cancelCallback, confirmCallback)
end

return XUiShopPopupExchange
