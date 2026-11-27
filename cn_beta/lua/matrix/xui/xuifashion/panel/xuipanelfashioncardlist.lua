local XDynamicTableCurve = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableCurve")
local XUiGridFashionCard = require("XUi/XUiFashion/Panel/XUiGridFashionCard")

---@class XUiPanelFashionCardList: XUiNode
local XUiPanelFashionCardList = XClass(XUiNode, "XUiPanelFashionCardList")

local LongPressTime = 500
local QuickDragFactor = 2
local QuickListScale = 0.85
local QuickScaleCurve = 0.85
local TweenDuration = 0.15
local CardCentralIndex = 3  -- 显示card的数量 = 3×2-1 = 5

-- 海报列表数据
--[[
    CardListData = {
        CardList,
        SourceType,   
        [IsEnableGroupSales], -- 进入海报列表后动态加的，是否勾选套装购买，勾了的进的新详情也要勾上它
    }
    CardList = {
        FashionId,
        IsWeaponFashion,
        [PurchaseOptionList] -- 商店打开/衣橱打开且套装GainType是Shop,因为可能有多种货币购买的关系所以是List
        [PurchaseData] -- 采购打开/衣橱打开且套装GainType是Purchase
        [BuyData] -- 商店/采购打开时，外部界面已经构造好了BuyData
        [SuitId] -- 衣橱打开
    }
]]--
function XUiPanelFashionCardList:OnStart(cardListData, currentFashionId)
    self._CardListData = cardListData
    self._CardList = cardListData.CardList
    self._DisplayCardList = self._CardList
    self._SourceType = cardListData.SourceType
    -- 商店和采购在浏览界面时就有了足够的信息
    -- 但是衣橱必须要在打开详情界面后才能获得相关限时/打折信息
    if self._SourceType == XEnumConst.FashionSuit.CardListSourceType.Wardrobe then
        self:_RefreshWardrobeCardList() -- 给_CardList加这个信息
    elseif self._SourceType == XEnumConst.FashionSuit.CardListSourceType.Purchase
            and cardListData.IsEnableGroupSales == true then
        self._DisplayCardList = self:_CreatePurchaseGroupCardList()
    end
    self._CurrentIndex = self:_GetFashionIndex(currentFashionId)
    self._IsQuickMode = false
    self._IsQuickDragging = false
    self._Pointer = self.PanelFashionListSmall:GetComponent(typeof(CS.XUiPointer))
    self._DynamicTable = XDynamicTableCurve.New(self.PanelFashionListSmall)
    local imp = self._DynamicTable.Imp
    imp.CentralIndex = CardCentralIndex
    imp.MoveType = CS.XDynamicTableCurve.MovementType.Clamped
    imp.IsForceTweenOver = true
    imp.IsGridTouchEventEnable = false
    self._DynamicTable:SetProxy(XUiGridFashionCard, self)
    self._DynamicTable:SetDelegate(self)
    self._DynamicTable:SetDataSource(self._DisplayCardList)

    -- 普通模式的曲线
    self._NormalScaleCurve = imp.ScaleCurve
    self._NormalPositionCurve = imp.PositionCurve
    self._NormalDragFactor = imp.DragFactor

    -- 长按进入快速模式后的曲线
    self._QuickScaleCurve = CS.UnityEngine.AnimationCurve.Linear(0, QuickScaleCurve, 1, QuickScaleCurve)
    -- 快速模式下拉开卡片位置，避免整体缩小后间距跟着收紧,拉长曲线长度来达到间距增加
    -- 卡片位置 = (位置曲线输出 - 0.5) × 布局长度 × 方向
    self._QuickPositionCurve = CS.UnityEngine.AnimationCurve.Linear(0, -0.25, 1, 1.25)

    self._Pointer:AddPointerDownListener(handler(self, self.OnPointerDown))
    self._Pointer:AddPointerUpListener(handler(self, self.OnPointerUp))
    self._Pointer:AddPointerExitListener(handler(self, self.OnPointerExit))
    local currentCurveIndex = self._CurrentIndex - 1
    --使用 Loop 的固定窗口算法，只创建五个 Grid
    --完成初始化
    --再切换成 Clamped，限制用户不能首尾循环
    imp.MoveType = CS.XDynamicTableCurve.MovementType.Loop
    self._DynamicTable:ReloadData(currentCurveIndex)
    imp.MoveType = CS.XDynamicTableCurve.MovementType.Clamped
end

function XUiPanelFashionCardList:_RefreshWardrobeCardList()
    for _, cardData in ipairs(self._CardList) do
        local fashionGroup = XMVCA.XFashionSuit:GetFashionGroupByFashionId(cardData.FashionId)
        if fashionGroup then
            if fashionGroup.GainType == XEnumConst.FashionSuit.GainType.Shop then
                cardData.PurchaseOptionList = self:_CreateShopPurchaseOptionList(fashionGroup.FashionGainParams)
            elseif fashionGroup.GainType == XEnumConst.FashionSuit.GainType.Purchase then
                cardData.PurchaseData = XDataCenter.PurchaseManager.GetPurchaseDataById(
                        fashionGroup.FashionGainParams[1])
            end
        end
    end
end

function XUiPanelFashionCardList:_CreateShopPurchaseOptionList(params)
    local purchaseOptionList = {}
    for index = 1, #params, 2 do
        local shopId = params[index]
        local goodsId = params[index + 1]
        local goodsData = XShopManager.GetShopGoodsInfo(shopId, goodsId, true)
        if goodsData then
            local consume = goodsData.ConsumeList[1]
            local currencyType = consume and consume.Id == XDataCenter.ItemManager.ItemId.HongKa
                    and XShopManager.SkinCurrencyType.HongKa or XShopManager.SkinCurrencyType.BluePrint
            table.insert(purchaseOptionList, {
                ShopId = shopId,
                GoodsData = goodsData,
                CurrencyType = currencyType,
            })
        end
    end
    return purchaseOptionList
end

function XUiPanelFashionCardList:OnGetLuaEvents()
    return {
        XEventId.EVENT_WEAPOM_SYM,
        XEventId.EVENT_CHARACTER_SYN,
        XEventId.EVENT_LB_UPDATE,
        XEventId.EVENT_SHOP_BUY_SUCCESS,
    }
end

function XUiPanelFashionCardList:OnNotify()
    -- 收到购买或拥有状态变化通知后，立即拆开已买齐的采购套装海报并刷新套装标记。
    local isPurchaseGroupSales = self._SourceType == XEnumConst.FashionSuit.CardListSourceType.Purchase
            and self._CardListData.IsEnableGroupSales
    if isPurchaseGroupSales then
        local displayCardList = self:_CreatePurchaseGroupCardList()
        if #displayCardList ~= #self._DisplayCardList then
            local currentFashionId = self._DisplayCardList[self._CurrentIndex].FashionId
            self._DisplayCardList = displayCardList
            self:_ReloadCardList(currentFashionId)
        end
    end
    for _, grid in pairs(self._DynamicTable:GetGrids()) do
        if grid:IsValid() then
            grid:RefreshGroupSalesState(self._CardListData.IsEnableGroupSales)
        end
    end
end

function XUiPanelFashionCardList:OnDestroy()
    self:_RemoveLongPressTimer()
    if self._Pointer then
        self._Pointer:RemoveAllListeners()
    end
end

function XUiPanelFashionCardList:OnRelease()
    for _, eventId in ipairs(self:OnGetLuaEvents()) do
        XUIEventBind.RemoveEventListener(eventId, self.OnNotify, self)
    end
end

function XUiPanelFashionCardList:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local dataIndex = index + 1
        local isShopSource = self._SourceType == XEnumConst.FashionSuit.CardListSourceType.Shop
        grid:Refresh(self._DisplayCardList[dataIndex], self._CardListData.IsEnableGroupSales, isShopSource)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_BEGIN_DRAG then
        if self._IsQuickMode then
            self._IsQuickDragging = true
        else
            -- 如果还没进入快速模式就开始拖动，取消长按计时器。意思是普通滑动开始后，不应继续等待并突然进入快速模式
            self:_RemoveLongPressTimer()
        end
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_END_DRAG then
        -- 拖到首尾，再往远处拽时，不会触发TWEEN效果，所以需要监听END_DRAG来处理
        local curveIndex = self._DynamicTable.Imp.StartIndex
        if curveIndex == 0 or curveIndex == #self._DisplayCardList - 1 then
            self._IsQuickDragging = false
            self:_SetQuickMode(false)
            self:_SelectIndex(curveIndex)
        end
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_TWEEN_OVER then
        -- 中间位置在Tween吸附结束后进入新的涂装详情
        self._IsQuickDragging = false
        self:_SetQuickMode(false)
        self:_SelectIndex(self._DynamicTable.Imp.StartIndex)
    end
end

function XUiPanelFashionCardList:RefreshGroupSalesState(isEnableGroupSales)
    local isPurchaseSource = self._SourceType == XEnumConst.FashionSuit.CardListSourceType.Purchase
    local isGroupCardList = self._DisplayCardList ~= self._CardList
    -- 采购界面在切换购买套装时，海报列表特殊变换
    if isPurchaseSource and isEnableGroupSales ~= isGroupCardList then
        local currentCardData = self._DisplayCardList[self._CurrentIndex]
        local fashionGroup = XMVCA.XFashionSuit:GetFashionGroupByFashionId(currentCardData.FashionId)
        local targetFashionId = currentCardData.FashionId
        if isEnableGroupSales then -- 购买套装，记录切换前是不是武器涂装
            self._CardListData.PurchaseRestoreIsWeaponFashion = currentCardData.IsWeaponFashion
            targetFashionId = fashionGroup.FashionId
            self._DisplayCardList = self:_CreatePurchaseGroupCardList()
        else -- 还原
            if fashionGroup and XTool.IsNumberValid(fashionGroup.GainType) then
                targetFashionId = self._CardListData.PurchaseRestoreIsWeaponFashion
                        and fashionGroup.WeaponFashionId or fashionGroup.FashionId
            end
            self._DisplayCardList = self._CardList
        end
        self._CardListData.IsEnableGroupSales = isEnableGroupSales
        self:_ReloadCardList(targetFashionId)
        return
    end

    self._CardListData.IsEnableGroupSales = isEnableGroupSales
    for _, grid in pairs(self._DynamicTable:GetGrids()) do
        grid:RefreshGroupSalesState(isEnableGroupSales)
    end
end

-- 点击Card进行的跳转
function XUiPanelFashionCardList:OnCardClick(index)
    local dataIndex = index + 1
    if not self._DisplayCardList[dataIndex] or dataIndex == self._CurrentIndex then
        return
    end
    self._DynamicTable:TweenToIndex(index)  -- 直接缓动到指定的index
end

function XUiPanelFashionCardList:SelectFashionCard(fashionId)
    local index = self:_GetFashionIndex(fashionId)
    if index == self._CurrentIndex then
        return
    end

    self._CurrentIndex = index
    self._DynamicTable:TweenToIndex(index - 1)
end

-- 开定时器，长按超过LongPressTime进入快速模式
function XUiPanelFashionCardList:OnPointerDown()
    self:_RemoveLongPressTimer()
    self._LongPressTimer = XScheduleManager.ScheduleOnce(function()
        self._LongPressTimer = nil
        self:_SetQuickMode(true)
    end, LongPressTime)
end

function XUiPanelFashionCardList:OnPointerUp()
    self:_RemoveLongPressTimer()
    if not self._IsQuickDragging then
        self:_SetQuickMode(false)
    end
end

function XUiPanelFashionCardList:OnPointerExit()
    -- 快速模式缩放或拖动时可能离开原射线区域，此时不能恢复普通曲线。
    if not self._IsQuickMode then
        self:_RemoveLongPressTimer()
    end
end

function XUiPanelFashionCardList:_RemoveLongPressTimer()
    if self._LongPressTimer then
        XScheduleManager.UnSchedule(self._LongPressTimer)
        self._LongPressTimer = nil
    end
end

function XUiPanelFashionCardList:_SetQuickMode(isQuickMode)
    if self._IsQuickMode == isQuickMode then
        return
    end

    self._IsQuickMode = isQuickMode
    local imp = self._DynamicTable.Imp
    imp.ScaleCurve = isQuickMode and self._QuickScaleCurve or self._NormalScaleCurve
    imp.PositionCurve = isQuickMode and self._QuickPositionCurve or self._NormalPositionCurve
    imp.DragFactor = isQuickMode and QuickDragFactor or self._NormalDragFactor
    -- 改完曲线需要刷新所有的排列布局，计算所有item的位置和缩放
    imp:RefreshGridActiveObj()

    local scale = isQuickMode and QuickListScale or 1
    -- 本体List也进行TWEEN的一个缩小
    self:DoScale(self.PanelFashionListSmall, self.PanelFashionListSmall.localScale,
            XLuaVector3.New(scale, scale, scale), TweenDuration)
end

function XUiPanelFashionCardList:_SelectIndex(curveIndex)
    local dataIndex = curveIndex + 1
    if dataIndex == self._CurrentIndex then
        return
    end

    local cardData = self._DisplayCardList[dataIndex]
    if not cardData then
        return
    end

    self._CurrentIndex = dataIndex
    -- 海报吸附在LateUpdate完成，下一帧打开详情，让新模型赶上动画更新。
    XScheduleManager.ScheduleNextFrame(function()
        if self:IsValid() then
            self:_OpenFashionDetail(cardData)
        end
    end)
end

function XUiPanelFashionCardList:_OpenFashionDetail(cardData)
    if self._SourceType == XEnumConst.FashionSuit.CardListSourceType.Wardrobe then
        XMVCA.XShop:OpenFashionDetailUi(cardData.FashionId, nil, {
            suitId = cardData.SuitId,
            skipType = XEnumConst.FashionSuit.SkipType.SuitMain,
            customAssetsItemIds = { XDataCenter.ItemManager.ItemId.HongKa },
            fashionCardListData = self._CardListData, -- 把card数据连带传给下一个详情
            isReplaceCurrentUi = true,
        })
    elseif self._SourceType == XEnumConst.FashionSuit.CardListSourceType.Shop then
        local purchaseOptionList = cardData.PurchaseOptionList
        if not cardData.BuyData then
            return
        end

        local customAssetsItemIds = XShopManager.GetShopShowIdList(purchaseOptionList[1].ShopId)
        XMVCA.XShop:OpenFashionDetailUi(cardData.FashionId, cardData.BuyData, {
            isWeaponFashion = cardData.IsWeaponFashion,
            customAssetsItemIds = customAssetsItemIds,
            fashionCardListData = self._CardListData,
            isReplaceCurrentUi = true, --PopThenOpen界面
        })
    elseif self._SourceType == XEnumConst.FashionSuit.CardListSourceType.Purchase then
        -- 只有武器卡被合并移除时，才使用开启套装前的购买身份；已拆开的卡直接打开自己。
        if self._DisplayCardList ~= self._CardList and self._CardListData.PurchaseRestoreIsWeaponFashion then
            local fashionGroup = XMVCA.XFashionSuit:GetFashionGroupByFashionId(cardData.FashionId)
            if fashionGroup and XTool.IsNumberValid(fashionGroup.GainType)
                    and self._DisplayCardList[self:_GetFashionIndex(fashionGroup.WeaponFashionId)].FashionId
                        ~= fashionGroup.WeaponFashionId then
                for _, sourceCardData in ipairs(self._CardList) do
                    if sourceCardData.FashionId == fashionGroup.WeaponFashionId then
                        cardData = sourceCardData
                        break
                    end
                end
            end
        end
        XMVCA.XShop:OpenFashionDetailUi(cardData.FashionId, cardData.BuyData, {
            isWeaponFashion = cardData.IsWeaponFashion,
            updateCb = cardData.BuyData.PurchaseLBUpdateCb,
            customAssetsItemIds = { XDataCenter.ItemManager.ItemId.HongKa },
            fashionCardListData = self._CardListData,
            isReplaceCurrentUi = true,
        })
    end
end

function XUiPanelFashionCardList:_GetFashionIndex(fashionId)
    for index, cardData in ipairs(self._DisplayCardList) do
        if cardData.FashionId == fashionId then
            return index
        end
    end
    -- 合并列表移除了武器卡，用对应角色海报定位。
    if self._DisplayCardList ~= self._CardList then
        local fashionGroup = XMVCA.XFashionSuit:GetFashionGroupByFashionId(fashionId)
        if fashionGroup then
            for index, cardData in ipairs(self._DisplayCardList) do
                if cardData.FashionId == fashionGroup.FashionId then
                    return index
                end
            end
        end
    end
    return 1
end

function XUiPanelFashionCardList:_CreatePurchaseGroupCardList()
    local cardDataDic = {}
    for _, cardData in ipairs(self._CardList) do
        cardDataDic[cardData.FashionId] = cardData
    end

    local displayCardList = {}
    -- 未买齐的套装合并为角色海报；已买齐的角色、武器恢复各自原海报。
    for _, cardData in ipairs(self._CardList) do
        local fashionGroup = XMVCA.XFashionSuit:GetFashionGroupByFashionId(cardData.FashionId)
        local isGroupCard = fashionGroup and XTool.IsNumberValid(fashionGroup.GainType)
                and cardDataDic[fashionGroup.FashionId]
                and cardDataDic[fashionGroup.WeaponFashionId]
        local isGroupOwned = false
        if isGroupCard then
            -- 整套已永久拥有时不合并，保留角色、武器两张原卡。
            isGroupOwned = XDataCenter.FashionManager.CheckHasFashion(fashionGroup.FashionId)
                    and XDataCenter.FashionManager.IsFashionInTime(fashionGroup.FashionId)
                    and XDataCenter.WeaponFashionManager.CheckHasFashion(fashionGroup.WeaponFashionId)
                    and not XDataCenter.WeaponFashionManager.IsFashionTimeLimit(fashionGroup.WeaponFashionId)
        end
        if not isGroupCard or isGroupOwned or not cardData.IsWeaponFashion then
            table.insert(displayCardList, cardData)
        end
    end
    return displayCardList
end

function XUiPanelFashionCardList:_ReloadCardList(currentFashionId)
    self._CurrentIndex = self:_GetFashionIndex(currentFashionId)
    self._DynamicTable:SetDataSource(self._DisplayCardList)
    local imp = self._DynamicTable.Imp
    imp.MoveType = CS.XDynamicTableCurve.MovementType.Loop
    self._DynamicTable:ReloadData(self._CurrentIndex - 1)
    imp.MoveType = CS.XDynamicTableCurve.MovementType.Clamped
end

return XUiPanelFashionCardList
