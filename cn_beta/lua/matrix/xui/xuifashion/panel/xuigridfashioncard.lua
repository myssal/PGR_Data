---@class XUiGridFashionCard: XUiNode
local XUiGridFashionCard = XClass(XUiNode, "XUiGridFashionCard")

local defaultSales = 100
local oneHourSeconds = 60 * 60
local oneDaySeconds = 24 * oneHourSeconds

function XUiGridFashionCard:OnStart()
    self.ImgTabLb.gameObject:SetActiveEx(false)
    self._Pointers = {}
    self:_AddLongPressListener(self.GameObject)
end

function XUiGridFashionCard:OnDisable()
    self:_RemoveLeftTimeTimer()
end

function XUiGridFashionCard:OnEnable()
    if self._PurchaseData or self._PurchaseOptionList then
        self:_RefreshLeftTime()
    end
end

function XUiGridFashionCard:OnDestroy()
    self:_RemoveLeftTimeTimer()
    for _, pointer in ipairs(self._Pointers) do
        pointer:RemoveAllListeners()
    end
end

function XUiGridFashionCard:_AddLongPressListener(gameObject)
    local pointer = gameObject:GetComponent(typeof(CS.XUiPointer))
    pointer:AddPointerDownListener(handler(self, self._OnPointerDown))
    pointer:AddPointerUpListener(handler(self, self._OnPointerUp))
    pointer:AddPointerClickListener(handler(self, self._OnPointerClick))
    table.insert(self._Pointers, pointer)
end

function XUiGridFashionCard:_OnPointerDown()
    self.Parent:OnPointerDown()
end

function XUiGridFashionCard:_OnPointerUp()
    self.Parent:OnPointerUp()
end

function XUiGridFashionCard:_OnPointerClick(eventData)
    self.Parent:OnCardClick(self.Index)
end

function XUiGridFashionCard:Refresh(cardData, isEnableGroupSales, isShopSource)
    local isShow = cardData ~= nil
    self.PanelCard.gameObject:SetActiveEx(isShow)
    if not isShow then
        self:_RemoveLeftTimeTimer()
        return
    end

    self._FashionId = cardData.FashionId
    self._IsWeaponFashion = cardData.IsWeaponFashion
    self._IsShopSource = isShopSource
    self._PurchaseOptionList = cardData.PurchaseOptionList or {}
    self._PurchaseData = cardData.PurchaseData

    if not self._IsSelectedObjectBound then
        self._IsSelectedObjectBound = true
        self.DynamicGrid.UnActiveSelected = self.RImgBlack.gameObject
    end

    self:_RefreshDiscount()
    self:_RefreshLeftTime()
    self:_RefreshGiftBadge()
    self:RefreshGroupSalesState(isEnableGroupSales)
end

function XUiGridFashionCard:_RefreshDiscount()
    local isDiscount = false
    local discountText
    if self._PurchaseData then
        local tag = self._PurchaseData.Tag
        local discount = XDataCenter.PurchaseManager.GetLBDiscountValue(self._PurchaseData)
        isDiscount = XTool.IsNumberValid(tag)
                and XPurchaseConfigs.GetTagType(tag) == XPurchaseConfigs.PurchaseTagType.Discount
                and discount < 1
        if isDiscount then
            if XOverseaManager.IsJPRegion() then
                discountText = XUiHelper.GetDiscountTextV2(discount)
            elseif XOverseaManager.IsKRRegion() or XOverseaManager.IsENRegion() then
                discountText = tostring(math.floor((1 - discount) * 100))
                        .. XPurchaseConfigs.GetTagDes(tag)
            else
                discountText = string.format("%.1f", discount * 10)
                if not string.IsNilOrEmpty(self._PurchaseData.DiscountShowStr) then
                    discountText = self._PurchaseData.DiscountShowStr
                end
                discountText = discountText .. XPurchaseConfigs.GetTagDes(tag)
            end
        end
    elseif not XTool.IsTableEmpty(self._PurchaseOptionList) then
        local purchaseOption = self._PurchaseOptionList[1]
        local goodsData = purchaseOption.GoodsData
        local activityIsOpen = XShopManager.GetShopActivityIsOpen(purchaseOption.ShopId)
        local sales = defaultSales
        if activityIsOpen then
            sales = goodsData.ActivityDiscount
        end

        local appliedBuyTimes = 0
        for buyTimes, currentSales in pairs(goodsData.OnSales) do
            if goodsData.TotalBuyTimes >= buyTimes - 1 and buyTimes > appliedBuyTimes then
                appliedBuyTimes = buyTimes
                sales = currentSales
            end
        end

        local displaySales = activityIsOpen and math.floor(sales / 100) or sales
        isDiscount = displaySales < defaultSales
        if isDiscount then
            if activityIsOpen then
                if XOverseaManager.IsJPRegion() then
                    discountText = XUiHelper.GetDiscountTextV2(displaySales)
                else
                    discountText = XUiHelper.GetDiscountText(displaySales)
                end
            else
                discountText = XUiHelper.GetDiscountText(displaySales)
            end
        end
    end

    self.Tab.gameObject:SetActiveEx(isDiscount)
    if isDiscount then
        self.TxtSaleRate.text = discountText
    end
end

function XUiGridFashionCard:_RefreshGiftBadge()
    local isShow = false
    if not self._IsWeaponFashion then
        local fashionConfig = XFashionConfigs.GetFashionTemplate(self._FashionId)
        isShow = fashionConfig and XTool.IsNumberValid(fashionConfig.GiftId)
    end
    self.ImgTabLb.gameObject:SetActiveEx(isShow)
end

function XUiGridFashionCard:_RefreshLeftTime()
    self:_RemoveLeftTimeTimer()
    local endTime = 0
    if self._PurchaseData then
        endTime = XDataCenter.PurchaseManager.GetPurchaseBuyDataEndTime(self._PurchaseData) or 0
    else
        for _, purchaseOption in ipairs(self._PurchaseOptionList) do
            local selloutTime = purchaseOption.GoodsData.SelloutTime
            if selloutTime > 0 then
                endTime = selloutTime
                if purchaseOption.CurrencyType == XShopManager.SkinCurrencyType.HongKa then
                    break
                end
            end
        end
    end

    self._LeftTime = XShopManager.GetLeftTime(endTime)
    if self._LeftTime <= 0 then
        self.TxtTime.gameObject:SetActiveEx(false)
        return
    end

    self.TxtTime.gameObject:SetActiveEx(true)
    self:_RefreshLeftTimeText()
    XScheduleManagerPro.ScheduleForever(self._OnLeftTimeTimer, self, 1000)
end

function XUiGridFashionCard:_OnLeftTimeTimer()
    self._LeftTime = self._LeftTime - 1
    self:_RefreshLeftTimeText()
end

function XUiGridFashionCard:_RefreshLeftTimeText()
    if self._LeftTime <= 0 then
        self:_RemoveLeftTimeTimer()
        self.TxtTime.gameObject:SetActiveEx(false)
        return
    end

    if self._LeftTime >= oneDaySeconds then
        self.TxtTime.text = math.floor(self._LeftTime / oneDaySeconds) .. XUiHelper.GetText("Day")
    else
        self.TxtTime.text = math.ceil(self._LeftTime / oneHourSeconds) .. XUiHelper.GetText("Hour")
    end
end

function XUiGridFashionCard:_RemoveLeftTimeTimer()
    XScheduleManagerPro.UnSchedule(self._OnLeftTimeTimer, self)
end

function XUiGridFashionCard:RefreshOwnedState()
    if not self._FashionId then
        return
    end
    local isOwned
    if self._IsGroupSales then
        local fashionGroup = XMVCA.XFashionSuit:GetFashionGroupByFashionId(self._FashionId)
        isOwned = self:_CheckGroupOwned(fashionGroup)
    elseif self._IsWeaponFashion then
        isOwned = XDataCenter.WeaponFashionManager.CheckHasFashion(self._FashionId)
                and not XDataCenter.WeaponFashionManager.IsFashionTimeLimit(self._FashionId)
    else
        isOwned = XDataCenter.FashionManager.CheckHasFashion(self._FashionId)
                and XDataCenter.FashionManager.IsFashionInTime(self._FashionId)
    end
    self.BtnCondition.gameObject:SetActiveEx(isOwned)
end

function XUiGridFashionCard:_CheckGroupOwned(fashionGroup)
    return XDataCenter.FashionManager.CheckHasFashion(fashionGroup.FashionId)
            and XDataCenter.FashionManager.IsFashionInTime(fashionGroup.FashionId)
            and XDataCenter.WeaponFashionManager.CheckHasFashion(fashionGroup.WeaponFashionId)
            and not XDataCenter.WeaponFashionManager.IsFashionTimeLimit(fashionGroup.WeaponFashionId)
end

function XUiGridFashionCard:RefreshGroupSalesState(isEnableGroupSales)
    if not self._FashionId then
        return
    end
    local fashionGroup = XMVCA.XFashionSuit:GetFashionGroupByFashionId(self._FashionId)
    -- 武器海报只有从商店进入时，开启套装购买才替换为角色海报并显示套装标签
    local isSourceValid = not self._IsWeaponFashion or self._IsShopSource
    local isShow = isEnableGroupSales == true and isSourceValid
            and fashionGroup and XTool.IsNumberValid(fashionGroup.GainType)
    self._IsGroupSales = isShow
    if isShow then
        -- 整套已买齐时恢复各自原海报，不显示套装标记。
        isShow = not self:_CheckGroupOwned(fashionGroup)
    end
    self:RefreshOwnedState()
    self.PanelSuit.gameObject:SetActiveEx(isShow) -- 不仅要在FashionGroup中，有GainType的才会显示套装
    self:_RefreshIcon(isShow, fashionGroup)
end

function XUiGridFashionCard:_RefreshIcon(isGroupSales, fashionGroup)
    local fashionId = self._FashionId
    if isGroupSales and self._IsWeaponFashion then
        fashionId = fashionGroup.FashionId
    end

    local goodsShowParams = XGoodsCommonManager.GetGoodsShowParamsByTemplateId(fashionId)
    local icon = goodsShowParams.CharacterIcon
    if self._IsWeaponFashion and not isGroupSales then
        icon = goodsShowParams.ShopIcon
    end
    if icon then
        self.RImgIcon:SetRawImage(icon)
    end
end


return XUiGridFashionCard
