---@class XShopAgency : XAgency
---@field private _Model XShopModel
local XShopAgency = XClass(XAgency, "XShopAgency")
function XShopAgency:OnInit()

end

function XShopAgency:InitRpc()
    XRpc.NotifyAccumulateExpendShopData = handler(self, self.RecieveAccumulateExpendShopDataNotify)
    self.RequestName = {
        EnterAccumulateExpendShop = "EnterAccumulateExpendShopRequest",
        ClaimSignReward = "ClaimSignRewardRequest",
    }
end

function XShopAgency:InitEvent()

end
--region 累消商店
function XShopAgency:RecieveAccumulateExpendShopDataNotify(data)
    -- self._Model:RecieveActivityData(data)
    self._Model:SetAccumulateExpendShopData(data)
    XEventManager.DispatchEvent(XEventId.EVENT_NOTIFY_ACCUMULATE_EXPEND_SHOP_DATA)
end

--检查并发放待领取的代币
function XShopAgency:EnterAccumulateExpendShop(cb)
    XNetwork.Call(self.RequestName.EnterAccumulateExpendShop, {}, function(res)
    if res.RewardGoodsList then
        XUiManager.OpenUiObtainByUi("UiAccumulateExpendShopPopupDailyReward",res.RewardGoodsList)
    end   
        if cb then
            cb()
        end
    end)
end

--领取每日签到奖励
function XShopAgency:AccumulateExpendShopSign(cb)
    XNetwork.Call(self.RequestName.ClaimSignReward, {}, function(res)
        if res.RewardGoodsList then
            XUiManager.OpenUiObtainByUi("UiAccumulateExpendShopPopupDailyReward",res.RewardGoodsList)
        end   
        if cb then
            cb()
        end
    end)
end

function XShopAgency:GetAccumulateExpendShopLeftTime(timeId)
    return self._Model:GetAccumulateExpendShop():GetLeftTime(timeId)
end

function XShopAgency:IsShowAccumulateExpendShopRedPoint()
    return self._Model:GetAccumulateExpendShop():IsRedPointShow()
end

function XShopAgency:GetAccumulateExpendShopConvertedCount()
    return self._Model:GetAccumulateExpendShop():GetConvertedCount()
end
--endregion

--region 涂装商店打开涂装详情
---@param fashionid number 角色涂装Id、武器涂装Id
---@param buyData table 购买数据
---@param params table 可选项参数table，包含以下字段：
---@param params.isShowFashionIconWithoutGift boolean 是否显示时装图标
---@param params.isNeedCD boolean 是否需要购买冷却
---@param params.customWeaponFashionId number 自定义武器涂装Id
---@param params.customDesc string 自定义描述
---@param params.suitId number 套装Id，默认获取时装套装Id
---@param params.isWeaponFashion boolean 是否是武器涂装，默认false
---@param params.updateCb function 更新回调，默认nil
---@param params.skipType number 跳过类型，默认nil
---@param params.customAssetsItemIds number[] 自定义资源栏显示道具
function XShopAgency:OpenFashionDetailUi(fashionid, buyData, params)
    local isShowFashionIconWithoutGift, isNeedCD, customWeaponFashionId, customDesc, suitId, isWeaponFashion, updateCb, skipType
    if params then
        isShowFashionIconWithoutGift = params.isShowFashionIconWithoutGift
        isNeedCD = params.isNeedCD
        customWeaponFashionId = params.customWeaponFashionId
        customDesc = params.customDesc
        isWeaponFashion = params.isWeaponFashion
        suitId = params.suitId
        updateCb = params.updateCb
        skipType = params.skipType
    end
    --v4.3 涂装套装详情界面支持显示武器涂装
    suitId = suitId or XMVCA.XFashionSuit:GetFashionSuitId(fashionid)
    if suitId then
        -- 合并商店信息与礼包信息并行请求，全部就绪后再打开详情。
        self:RunParallel({
            function(done)
                self:_GetShopAllInfo(suitId, done)
            end,
            function(done)
                XDataCenter.PurchaseManager.LBInfoDataReq(done)
            end,
        }, function()
            XLuaUiManager.Open("UiFashionSuitDetail", suitId, fashionid, skipType, updateCb)
        end)
    else
        local reqQueue = {}
        local shopIds = XMVCA.XFashionSuit:GetGroupSalesShopIds(fashionid)
        --请求商店商品信息
        table.insert(reqQueue, function(next)
            self:_GetShopInfoList(shopIds, next, XShopManager.ActivityShopType.FashionShop)
        end)
        --开始执行
        self:RunChain(reqQueue, function()
            XLuaUiManager.Open("UiFashionDetail", fashionid, isWeaponFashion, buyData, isShowFashionIconWithoutGift, isNeedCD, customWeaponFashionId, customDesc, params.customAssetsItemIds)
        end)
    end
end

function XShopAgency:OpenCommanderDIYDetailUi(partId,buyData, params)
    XMVCA.XBigWorldUI:Open("UiShopPopupSkyGardenFashion", partId, buyData, params)
end

--- 请求涂装套装涉及商店的 基础信息+商品信息+开启信息
function XShopAgency:_GetShopAllInfo(suitId, cb)
    local shopIds = XMVCA.XFashionSuit:GetSuitShopIds(suitId)
    XShopManager.GetShopAllInfo(shopIds, cb)
end

function XShopAgency:_GetShopInfoList(shopIdList, cb, shopType, notTip)
    if XTool.IsTableEmpty(shopIdList) or not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.ShopCommon, nil, true) then
        if cb then
            cb()
        end
        return
    end
    XShopManager.GetShopInfoList(shopIdList, cb, shopType, notTip)
end

--- 并行执行所有请求，全部完成后触发finalCb
---@param tasks fun(done:function)[] 每个任务完成时调用传入的done
---@param finalCb function 全部任务完成后的回调
function XShopAgency:RunParallel(tasks, finalCb)
    local total = #tasks
    if total <= 0 then
        if finalCb then
            finalCb()
        end
        return
    end
    local finished = 0
    for _, task in ipairs(tasks) do
        local isCalled = false
        task(function()
            -- 防止单个任务重复回调导致finalCb提前触发
            if isCalled then
                return
            end
            isCalled = true
            finished = finished + 1
            if finished >= total and finalCb then
                finalCb()
            end
        end)
    end
end

function XShopAgency:RunChain(steps, finalCb)
    local index = 1
    local function next()
        local step = steps[index]
        index = index + 1

        if step then
            step(next)
        else
            if finalCb then
                finalCb()
            end
        end
    end
    next()
end

function XShopAgency:OpenFashionDetailShowUi(fashionid,IsWeaponFashion)
    XLuaUiManager.Open("UiFashionDetail", fashionid, IsWeaponFashion)
end

return XShopAgency
