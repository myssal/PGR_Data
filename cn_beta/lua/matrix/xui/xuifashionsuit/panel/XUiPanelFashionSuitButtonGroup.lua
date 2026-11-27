---@class XUiPanelFashionSuitButtonGroup : XUiNode 套装涂装三级界面购买、跳转和穿戴按钮
---@field Parent XUiPanelFashionDetail
---@field _Control XFashionSuitControl
local XUiPanelFashionSuitButtonGroup = XClass(XUiNode, "XUiPanelFashionSuitButtonGroup")

local FashionStatus = XDataCenter.FashionManager.FashionStatus
local GainType = XEnumConst.FashionSuit.GainType
local UpdateTimerTypeEnum = {
    SettOff = 1,
    SettOn = 2
}

function XUiPanelFashionSuitButtonGroup:OnRelease()
    if self._Id then
        self:RemoveTimerFun()
    end
end

function XUiPanelFashionSuitButtonGroup:OnStart()
    self._RemainTimes = { 0, 0 }
    self._UpdateTimerTypes = {}
    self._IsDisCount = false
    self._SingleBuyBtns = { self.BtnBuy }
    self._SingleTxtTimes = { self.TxtTime }
    self._SingleRawImageConsumes = { self.RawImageConsume }
    self._SingleImgTagDiscounts = { self.ImgTagDiscount }
    self._SingleTxtDiscounts = { self.TxtDiscount }
    self._SingleTxtOriginalPrices = {
        { self.TxtOriginalPrice5, self.TxtOriginalPrice6 },
    }
    self._MultipleBuyBtns = { self.BtnBuy1, self.BtnBuy2 }
    self._MultipleTxtTimes = { self.TxtTime1, self.TxtTime2 }
    self._MultipleRawImageConsumes = { self.RawImageConsume1, self.RawImageConsume2 }
    self._MultipleImgTagDiscounts = { self.ImgTagDiscount1, self.ImgTagDiscount2 }
    self._MultipleTxtDiscounts = { self.TxtDiscount1, self.TxtDiscount2 }
    self._MultipleTxtOriginalPrices = {
        { self.TxtOriginalPrice1, self.TxtOriginalPrice2 },
        { self.TxtOriginalPrice3, self.TxtOriginalPrice4 },
    }
    self._BuyBtns = self._SingleBuyBtns
    self._TxtTimes = self._SingleTxtTimes
    self._RawImageConsumes = self._SingleRawImageConsumes
    self._ImgTagDiscounts = self._SingleImgTagDiscounts
    self._TxtDiscounts = self._SingleTxtDiscounts
    self._TxtOriginalPrices = self._SingleTxtOriginalPrices

    self.BtnBuy.CallBack = function() self:OnBtnBuyClick(1) end
    self.BtnBuy1.CallBack = function() self:OnBtnBuyClick(1) end
    self.BtnBuy2.CallBack = function() self:OnBtnBuyClick(2) end
    self.BtnGet.CallBack = handler(self, self.OnBtnGetClick)
    self.BtnWear.CallBack = handler(self, self.OnBtnWearClick)
    self.BtnRandomWear:AddEventListener(handler(self, self.OnBtnRandomWearClick))
    self.BtnBuySuit:AddEventListener(handler(self, self.OnBtnBuySuitClick))
    ---@type XUiPanelFashionSuitPurchase
    self._Purchase = require("XUi/XUiFashionSuit/Panel/XUiPanelFashionSuitPurchase").New(self)
    ---@type XUiPanelFashionSuitShop
    self._Shop = require("XUi/XUiFashionSuit/Panel/XUiPanelFashionSuitShop").New(self)
end

function XUiPanelFashionSuitButtonGroup:InitContext(context, helper)
    ---@type XUiHelperFashionSuit
    self._Helper = helper
    ---@type XFashionContext
    self._Context = context
    self._Context:RegistActionHandlers(XEnumConst.FashionSuit.Action.Wear, handler(self, self.ActionWear))
    self._Context:RegistActionHandlers(XEnumConst.FashionSuit.Action.Buy, handler(self, self.ActionBuy))
    self._Context:RegistActionHandlers(XEnumConst.FashionSuit.Action.JoinRandom, handler(self, self.ActionJoinRandom))

    self._Purchase:InitContext(context, helper)
    self._Shop:InitContext(context, helper)
end

function XUiPanelFashionSuitButtonGroup:OnBtnGetClick()
    local skipId = self._Context:GetCurParams()[1]
    if not XTool.IsNumberValid(skipId) then
        return
    end

    XLuaUiManager.Open("UiSkip", self._Context.SourceId, nil, nil, { skipId })
end

function XUiPanelFashionSuitButtonGroup:OnBtnWearClick()
    XMVCA.XFashionSuit:RecursionUseFashion(self._CharacterId, self._Params, function()
        XUiManager.TipText("UseSuccess")
        self:UpdateView()
    end)
end

function XUiPanelFashionSuitButtonGroup:OnBtnBuyClick(index)
    self._PurchaseOptionIndex = index or 1
    self:OnBuyBefore()
    XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.SFX, 1011)
end

function XUiPanelFashionSuitButtonGroup:OnBtnRandomWearClick()
    local characterId = self._Context.CharacterId
    XMVCA.XFashionSuit:JoinFashionToRandom(characterId, self._Params[1], self._Params[2], function()
        XUiManager.TipText("FashionAddToRandomTip")
        self:UpdateView()
    end)
end

function XUiPanelFashionSuitButtonGroup:UpdateBuyBtn()
    if self._Id then
        self:RemoveTimerFun()
    end
    for index = 1, #self._RemainTimes do
        self._RemainTimes[index] = 0
        self._UpdateTimerTypes[index] = nil
    end
    self._Id = self._Context.SourceId
    self._FashionGroup = XMVCA.XFashionSuit:GetFashionGroupByFashionId(self._Id)
    self._Context:AppyActionHandler()
end

function XUiPanelFashionSuitButtonGroup:ActionBuy(characterId, params)
    self._CharacterId = characterId
    self._Params = params
    
    self.BtnBuy.gameObject:SetActiveEx(false)
    self.BtnBuy1.gameObject:SetActiveEx(false)
    self.BtnBuy2.gameObject:SetActiveEx(false)
    self.BtnGet.gameObject:SetActiveEx(false)
    self.BtnWear.gameObject:SetActiveEx(false)
    self.BtnRandomWear.gameObject:SetActiveEx(false)
    
    self._GainType = self._FashionGroup.GainType

    if self._GainType == GainType.Shop then
        local currentParams = self._Context:GetCurParams()
        local hasBuy2 = not self._Helper:IsEnableGroupSales()
                and XTool.IsNumberValid(currentParams[3]) and XTool.IsNumberValid(currentParams[4])
        self:SetBuyButtonVisible(true, hasBuy2)
        local buy1Valid = true
        local buy2Valid = true
        for _, id in ipairs(params) do
            local gainParams = self._Context:GetParams(id)
            local currentBuy1Valid, currentBuy2Valid = XMVCA.XFashionSuit:CheckGainParamsValid(self._GainType, gainParams)
            buy1Valid = buy1Valid and currentBuy1Valid
            buy2Valid = buy2Valid and currentBuy2Valid
        end
        if not buy1Valid then
            self:SetBuyClose(1)
        end
        if hasBuy2 and not buy2Valid then
            self:SetBuyClose(2)
        end
        self._Shop:ActionBuy(params, self._FashionGroup)
        return
    end

    for _, id in ipairs(params) do
        local gainParams = self._Context:GetParams(id)
        if not XMVCA.XFashionSuit:CheckGainParamsValid(self._GainType, gainParams) then
            self:SetBuyClose()
            return
        end
    end
    if self._GainType == GainType.Purchase then
        self:SetBuyButtonVisible(true, false)
        self._Purchase:ActionBuy(params, self._FashionGroup)
    elseif self._GainType == GainType.Skip then
        self.BtnGet.gameObject:SetActiveEx(true)
    else
        self:SetBuyClose()
    end
end

function XUiPanelFashionSuitButtonGroup:ActionWear(characterId, params)
    local isEmpty = #params == 0
    self._CharacterId = characterId
    self._Params = params
    self.BtnBuy.gameObject:SetActiveEx(false)
    self.BtnBuy1.gameObject:SetActiveEx(false)
    self.BtnBuy2.gameObject:SetActiveEx(false)
    self.BtnGet.gameObject:SetActiveEx(false)
    self.BtnRandomWear.gameObject:SetActiveEx(false)
    local wearTextKey = self._Helper:IsEnableGroupSales() and "FashionDetailSuitWear" or "FashionDetailWear"
    self.BtnWear:SetName(XUiHelper.GetText(wearTextKey))
    self.BtnWear.gameObject:SetActiveEx(true)
    self.BtnWear:SetDisable(isEmpty, not isEmpty)
    self:RemoveTimerFun()
end

function XUiPanelFashionSuitButtonGroup:ActionJoinRandom(characterId, params)
    local isEmpty = #params == 0
    self._CharacterId = characterId
    self._Params = params
    self.BtnBuy.gameObject:SetActiveEx(false)
    self.BtnBuy1.gameObject:SetActiveEx(false)
    self.BtnBuy2.gameObject:SetActiveEx(false)
    self.BtnGet.gameObject:SetActiveEx(false)
    self.BtnWear.gameObject:SetActiveEx(false)
    self.BtnRandomWear.gameObject:SetActiveEx(true)
    self.BtnRandomWear:SetDisable(isEmpty, not isEmpty)
    self:RemoveTimerFun()
end

function XUiPanelFashionSuitButtonGroup:UpdateView()
    self:UpdateBuyBtn()
end

---设置货币Icon
function XUiPanelFashionSuitButtonGroup:SetConsumeIcon(isVisible, itemId, index)
    index = index or 1
    local rawImageConsume = self._RawImageConsumes[index]
    if isVisible then
        rawImageConsume.gameObject:SetActiveEx(true)
        local path = XDataCenter.ItemManager.GetItemIcon(itemId)
        if path then
            rawImageConsume:SetRawImage(path)
        end
    else
        rawImageConsume.gameObject:SetActiveEx(false)
    end
end

---设置旧价格
function XUiPanelFashionSuitButtonGroup:SetOriginalPrice(isVisible, price, index)
    index = index or 1
    for _, txt in pairs(self._TxtOriginalPrices[index]) do
        if isVisible then
            txt.gameObject:SetActiveEx(true)
            if price then
                txt.text = price
            end
        else
            txt.gameObject:SetActiveEx(false)
        end
    end
end

---设置当前价格
function XUiPanelFashionSuitButtonGroup:SetCurPrice(price, index)
    index = index or 1
    local btnBuy = self._BuyBtns[index]
    btnBuy:SetNameByGroup(0, price)
    btnBuy:SetDisable(false, true)
end

---设置折扣
function XUiPanelFashionSuitButtonGroup:SetDiscount(isVisible, discount, tagSprice, index)
    index = index or 1
    local imgTagDiscount = self._ImgTagDiscounts[index]
    local txtDiscount = self._TxtDiscounts[index]
    if isVisible then
        imgTagDiscount.gameObject:SetActiveEx(true)
        if not string.IsNilOrEmpty(tagSprice) then
            imgTagDiscount:SetSprite(tagSprice)
        end
        if discount then
            if XOverseaManager.IsJPRegion() then
                txtDiscount.text = XUiHelper.GetDiscountTextV2(discount)
            else
                txtDiscount.text = discount
            end
        end
    else
        imgTagDiscount.gameObject:SetActiveEx(false)
    end
end

---设置为免费获取
function XUiPanelFashionSuitButtonGroup:SetPriceFree()
    self._BuyBtns[1]:SetDisable(false, true)
    self:SetOriginalPrice(false)
    self:SetCurPrice(XUiHelper.GetText("PurchaseFreeText"))
end

---设置上架时间
function XUiPanelFashionSuitButtonGroup:SetWaitListed(timeStr, index)
    index = index or 1
    self:SetBuyClose(index)
    self._TxtTimes[index].gameObject:SetActiveEx(true)
    self._TxtTimes[index].text = timeStr
end

---设置商品下架时间
function XUiPanelFashionSuitButtonGroup:SetWillBeTakenDown(timeStr, index)
    index = index or 1
    self._BuyBtns[index]:SetDisable(false, true)
    self._TxtTimes[index].gameObject:SetActiveEx(true)
    self._TxtTimes[index].text = timeStr
end

---设置折扣倒计时
function XUiPanelFashionSuitButtonGroup:SetDiscountCountDown(timeStr, index)
    index = index or 1
    self._BuyBtns[index]:SetButtonState(XUiButtonState.Normal)
    self._TxtTimes[index].gameObject:SetActiveEx(true)
    self._TxtTimes[index].text = timeStr
end

---设置商品已下架
function XUiPanelFashionSuitButtonGroup:SetHasBeTakenDown(index)
    index = index or 1
    self:SetBuyClose(index)
    self._TxtTimes[index].gameObject:SetActiveEx(true)
    self._TxtTimes[index].text = XUiHelper.GetText("PurchaseLBSettOff")
end

---设置时间隐藏
function XUiPanelFashionSuitButtonGroup:SetHideTime(index)
    if index then
        self._TxtTimes[index].gameObject:SetActiveEx(false)
        return
    end
    for _, txtTime in ipairs(self._TxtTimes) do
        txtTime.gameObject:SetActiveEx(false)
    end
end

---设置购买条件
function XUiPanelFashionSuitButtonGroup:SetBuyCondition(condTxt, index)
    index = index or 1
    self:SetBuyClose(index)
    self._TxtTimes[index].gameObject:SetActiveEx(true)
    self._TxtTimes[index].text = condTxt
end

---设置商店/礼包未开启
function XUiPanelFashionSuitButtonGroup:SetBuyClose(index)
    if index then
        self._BuyBtns[index].gameObject:SetActiveEx(true)
        self._BuyBtns[index]:SetDisable(true, false)
        self:SetHideTime(index)
        self:SetConsumeIcon(false, nil, index)
        self:SetDiscount(false, nil, nil, index)
        return
    end
    self:SetBuyButtonVisible(true, false)
    self.BtnBuy:SetDisable(true, false)
    self:SetHideTime()
    self:SetConsumeIcon(false)
    self:SetDiscount(false)
end

--region 购买前置判断

--- 执行正常购买流程前的处理，用于特殊逻辑
function XUiPanelFashionSuitButtonGroup:OnBuyBefore()
    --3.1莉莉丝可肝卡池特殊涂装
    local lilithFashionId = XGachaConfigs.GetClientConfigNumber('SpeicalFashionFromPurchaseToGachaShop', 1)

    if XTool.IsNumberValid(lilithFashionId) and lilithFashionId == self._Id then
        local skipCondition = XGachaConfigs.GetClientConfigNumber('SpecialConditionFromPurchaseToGachaShop', 1)
        -- 判断条件满足，因为具有特殊性，未配置视为不可跳转
        if XTool.IsNumberValid(skipCondition) and XConditionManager.CheckCondition(skipCondition) then
            local skipId = XGachaConfigs.GetClientConfigNumber('SpecialSkipToGachaShop', 1)
            if XTool.IsNumberValid(skipId) then
                XLuaUiManager.Open('UiGachaCanLiverDialog', handler(self, self.OnBuy), skipId)
                return
            end
        end
    end

    -- 构建viewmodel
    local realCost, originCost, itemId = self:_GetPrice(self._PurchaseOptionIndex)

    -- 倒计时：复用按钮区已算的剩余时间，重建绝对结束时间戳（仅下架场景），传入二级弹窗显示倒计时
    local endTime = nil
    local purchaseOptionIndex = self._PurchaseOptionIndex or 1
    local remainTime = self._RemainTimes[purchaseOptionIndex]
    if self._UpdateTimerTypes[purchaseOptionIndex] == UpdateTimerTypeEnum.SettOff and remainTime > 0 then
        endTime = XTime.GetServerNowTimestamp() + remainTime
    end

    local isHideWorldDesc = false
    if self._Helper:IsEnableGroupSales() then
        local giftId = XFashionConfigs.GetFashionTemplate(self._FashionGroup.FashionId).GiftId
        isHideWorldDesc = not XTool.IsNumberValid(giftId)
    end

    ---@type CoatingBuyTipsViewModel
    local viewModel = {
        Title = self._Helper:GetName(),
        SubTitle = "", --todo
        DetailDesc = self._Helper:GetDesc(),
        RewardDataList = self._Helper:GetRewards(),
        RealCost = realCost,
        OriginCost = originCost,
        ItemId = itemId,
        AssetsItemIds = self.Parent.Parent._ShowAssetsItemIds,
        EndTime = endTime,
        IsTimeLimit = XTool.IsNumberValid(endTime),
        IsHideWorldDesc = isHideWorldDesc,
    }

    -- 打开详情界面
    XLuaUiManager.Open("UiPurchaseBuyCoatingTips", viewModel, handler(self, self.OnBuy))
end

function XUiPanelFashionSuitButtonGroup:OnBuy()
    if not self.Parent then
        return
    end
    if self._GainType == GainType.Purchase then
        self._Purchase:OnPurchaseBuy()
    elseif self._GainType == GainType.Shop then
        self._Shop:OnShopBuy(self._PurchaseOptionIndex)
    end
end

--endregion

---设置剩余时间
function XUiPanelFashionSuitButtonGroup:SetRemainTime(time, index)
    self._RemainTimes[index or 1] = time
end

---注册倒计时
function XUiPanelFashionSuitButtonGroup:SettOff(index)
    index = index or 1
    self._UpdateTimerTypes[index] = UpdateTimerTypeEnum.SettOff
    self.Parent:RegisterTimerFun(self._Id, handler(self, self.UpdateTimer))
    self:UpdateTimer(index)
end

---移除倒计时
function XUiPanelFashionSuitButtonGroup:RemoveTimerFun()
    self.Parent:RemoveTimerFun(self._Id)
end

---更新倒计时
function XUiPanelFashionSuitButtonGroup:UpdateTimer(updateIndex)
    local hasActiveTimer = false
    for index, remainTime in ipairs(self._RemainTimes) do
        local updateTimerType = self._UpdateTimerTypes[index]
        if updateTimerType and (not updateIndex or updateIndex == index) then
            remainTime = remainTime - 1
            self._RemainTimes[index] = remainTime
            if remainTime <= 0 then
                if updateTimerType == UpdateTimerTypeEnum.SettOff then
                    self:SetHasBeTakenDown(index)
                else
                    self:SetHideTime(index)
                end
                self._UpdateTimerTypes[index] = nil
            elseif updateTimerType == UpdateTimerTypeEnum.SettOff then
                local timeStr = XUiHelper.GetTime(remainTime, XUiHelper.TimeFormatType.PURCHASELB)
                self:SetWillBeTakenDown(XUiHelper.GetText("PurchaseSetOffTime", timeStr), index)
            else
                local timeStr = XUiHelper.GetTime(remainTime, XUiHelper.TimeFormatType.PURCHASELB)
                self:SetWaitListed(XUiHelper.GetText("PurchaseSetOnTime", timeStr), index)
            end
        end
        hasActiveTimer = hasActiveTimer or self._UpdateTimerTypes[index] ~= nil
    end
    if not hasActiveTimer then
        self:RemoveTimerFun()
    end
end

--function XUiPanelFashionSuitButtonGroup:ShowWearPopup()
--    local characterId = XDataCenter.FashionManager.GetCharacterId(self._Id)
--    local isOwnCharacter = XMVCA.XCharacter:IsOwnCharacter(characterId)
--    if not isOwnCharacter then
--        return
--    end
--    
--    XUiManager.DialogTip(XUiHelper.GetText("TipTitle"), XUiHelper.GetText("FashionSuitWearTip"), nil, nil, function()
--        XDataCenter.FashionManager.UseFashion(self._Id, function()
--            XUiManager.TipText("UseSuccess")
--            self:UpdateView()
--        end)
--    end)
--end

function XUiPanelFashionSuitButtonGroup:SetButtonBg(buyBg, getBg, wearBg, randomWearBg)
    self.BtnBuy:SetRawImage(buyBg)
    self.BtnBuy1:SetRawImage(buyBg)
    self.BtnGet:SetRawImage(getBg)
    self.BtnWear:SetRawImage(wearBg)
    self.BtnRandomWear:SetRawImage(randomWearBg)
end

-- 设置按钮显示的个数，目前现有的涂装，采购和商店的，都是限时BtnBuy，未来如果出现多货币的商店的涂装（采购的情况一定是BtnBuy），显示BtnBuy1和BtnBuy2
function XUiPanelFashionSuitButtonGroup:SetBuyButtonVisible(hasBuy1, hasBuy2)
    if hasBuy2 then
        self._BuyBtns = self._MultipleBuyBtns
        self._TxtTimes = self._MultipleTxtTimes
        self._RawImageConsumes = self._MultipleRawImageConsumes
        self._ImgTagDiscounts = self._MultipleImgTagDiscounts
        self._TxtDiscounts = self._MultipleTxtDiscounts
        self._TxtOriginalPrices = self._MultipleTxtOriginalPrices
    else
        self._BuyBtns = self._SingleBuyBtns
        self._TxtTimes = self._SingleTxtTimes
        self._RawImageConsumes = self._SingleRawImageConsumes
        self._ImgTagDiscounts = self._SingleImgTagDiscounts
        self._TxtDiscounts = self._SingleTxtDiscounts
        self._TxtOriginalPrices = self._SingleTxtOriginalPrices
    end
    self.BtnBuy.gameObject:SetActiveEx(hasBuy1 and not hasBuy2)
    self.BtnBuy1.gameObject:SetActiveEx(hasBuy1 and hasBuy2)
    self.BtnBuy2.gameObject:SetActiveEx(hasBuy2)
end

--region 成套购买

--只有从涂装套装主界面跳转过来时 才开启成套购买功能
function XUiPanelFashionSuitButtonGroup:SetBtnBuySuitVisible(bo, skipUpdateView, fashionCardListData)
    local isVisible = bo and self._Context.FashionGroup.GainType ~= GainType.Skip
    self._IsGroupSalesVisible = isVisible
    self._IsGroupSalesEnable = fashionCardListData and fashionCardListData.IsEnableGroupSales == true
    self.BtnBuySuit.gameObject:SetActiveEx(isVisible)
    local isOpen = isVisible and self._IsGroupSalesEnable == true
    self.BtnBuySuit:SetButtonState(isOpen and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    if skipUpdateView and self._Helper:IsEnableGroupSales() == isOpen then
        self.Parent:ApplyGroupSalesState(self._IsGroupSalesVisible, self._IsGroupSalesEnable)
    else
        self.Parent:SetGroupSales(self._IsGroupSalesVisible, self._IsGroupSalesEnable)
    end
end

function XUiPanelFashionSuitButtonGroup:OnBtnBuySuitClick()
    self._IsGroupSalesEnable = self.BtnBuySuit.ButtonState == CS.UiButtonState.Select
    self.Parent:SetGroupSales(self._IsGroupSalesVisible, self._IsGroupSalesEnable) -- 调用父亲，让它去调用CardList更新套装标签
end

--endregion

--region 参数获取

---@return number, number 实际价格，原价, itemId
function XUiPanelFashionSuitButtonGroup:_GetPrice(index)
    if self._GainType == GainType.Purchase then
        return self._Purchase:GetPrice()
    elseif self._GainType == GainType.Shop then
        return self._Shop:GetPrice(index)
    end
end

--endregion

return XUiPanelFashionSuitButtonGroup
