local XUiActivityFuncBtnComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityFuncBtnComponentBase")
local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

---@class XUiActivityFuncBtnShopComponent : XUiActivityFuncBtnComponentBase
local XUiActivityFuncBtnShopComponent = XClass(XUiActivityFuncBtnComponentBase, "XUiActivityFuncBtnShopComponent")

function XUiActivityFuncBtnShopComponent:InitBtn()
    self.Btn = self.BtnShop
end

function XUiActivityFuncBtnShopComponent:Ctor()
    -- 默认商店名 key（Entry 语义）：共享单实例跨活动复用，Entry 每次内容刷新须重声明
    self._DefaultShopNameKey = nil
    self.ShopBubbleGridReward.gameObject:SetActiveEx(false)
    self._BubbleGrids = {}
    self._BubbleRewardItems = nil
    self._BubbleClickFunc = nil
    self._IsTimeLimitState = false
    self._TimeLimitTimeId = nil
    self._TimeLimitEndTime = nil
    self._CountDownTimerId = nil
end

function XUiActivityFuncBtnShopComponent:SetBubbleClickFunc(clickFunc)
    self._BubbleClickFunc = clickFunc
end

---声明默认商店名 key（覆盖式）：Entry 内容刷新时调用，须先于 Show(true)；传 nil 清除声明。
---共享单实例跨活动复用，key 是 Entry 语义，未重声明的 Entry 沿用上一活动残留值
---@param key string|nil 语言表 key（Text.tab 已配，如 ActivityCenterNormalShop）
function XUiActivityFuncBtnShopComponent:SetDefaultShopNameKey(key)
    self._DefaultShopNameKey = key
end

---默认商店名：Entry 声明了默认 key → 多语言文案；未声明 → 回落 prefab 占位文本（兼容旧读取链，接入默认 key 的 Entry 不会走到）
---@return string
function XUiActivityFuncBtnShopComponent:_GetDefaultShopName()
    if not string.IsNilOrEmpty(self._DefaultShopNameKey) then
        return CS.XTextManager.GetText(self._DefaultShopNameKey)
    end

    local btn = self.Btn
    if btn.TxtGroupList.Count > 0 then
        local group = btn.TxtGroupList[0]
        if group.TxtList and group.TxtList.Count > 0 then
            return group.TxtList[0].text or ""
        end
    end
    return ""
end

---@param shopName string|nil
function XUiActivityFuncBtnShopComponent:_SetShopName(shopName)
    self.Btn:SetName(string.IsNilOrEmpty(shopName) and self:_GetDefaultShopName() or shopName)
end

function XUiActivityFuncBtnShopComponent:_ResetState()
    self:_SetShopName(nil)
    self.ShopLimitedTime.gameObject:SetActiveEx(false)
    self.TxtShopLimitedTime.text = ""
    self.Btn:ShowReddot(false)
    self:_RefreshBubble()
    self._BubbleClickFunc = nil
    self:StopCountDown()
    self._IsTimeLimitState = false
    self._TimeLimitTimeId = nil
    self._TimeLimitEndTime = nil
    -- key 是 Entry 语义，复位即清，未声明 key 的 Entry 沿用各自旧口径
    self._DefaultShopNameKey = nil
end

---@param reddot boolean
---@param rewardItems table[]
---@param shopName string
function XUiActivityFuncBtnShopComponent:ShowPermanentState(reddot, rewardItems, shopName)
    self:_SetShopName(shopName)
    self.ShopLimitedTime.gameObject:SetActiveEx(false)
    self.Btn:ShowReddot(reddot)
    self:_RefreshBubble(rewardItems)
    self:StopCountDown()
    self._IsTimeLimitState = false
    self._TimeLimitEndTime = nil
end

---@param timeId number
---@param reddot boolean
---@param rewardItems table[]
---@param shopName string
---@param endTime number
function XUiActivityFuncBtnShopComponent:ShowTimeLimitState(timeId, reddot, rewardItems, shopName, endTime)
    self:_SetShopName(shopName)
    self._TimeLimitTimeId = timeId
    self._TimeLimitEndTime = endTime
    self.ShopLimitedTime.gameObject:SetActiveEx(true)
    self.TxtShopLimitedTime.text = self:_FormatLimitedTime()
    self.Btn:ShowReddot(reddot)
    self:_RefreshBubble(rewardItems)
    self._IsTimeLimitState = true
    self:StartCountDown()
end

---@param rewardItems table[]|nil
function XUiActivityFuncBtnShopComponent:_RefreshBubble(rewardItems)
    self._BubbleRewardItems = rewardItems
    local hasRewardItems = not XTool.IsTableEmpty(rewardItems)
    self.CommonTaskRewardDown.gameObject:SetActiveEx(hasRewardItems)
    if not hasRewardItems or not self.Parent then
        return
    end

    self.ShopBubbleGridReward.gameObject:SetActiveEx(false)
    XUiHelper.RefreshCustomizedList(self.ShopBubbleList, self.ShopBubbleGridReward, #rewardItems, function(index, go)
        local grid = self._BubbleGrids[go]
        if not grid then
            grid = XUiGridCommon.New(self.Parent, go)
            self._BubbleGrids[go] = grid
        end

        local rewardData = rewardItems[index]
        grid:Refresh(rewardData)
        if self._BubbleClickFunc then
            grid:SetProxyClickFunc(function()
                self._BubbleClickFunc(rewardData)
                return false
            end)
        else
            grid:SetProxyClickFunc(nil)
        end
    end)
end

function XUiActivityFuncBtnShopComponent:_FormatLimitedTime()
    local leftTime
    if XTool.IsNumberValid(self._TimeLimitEndTime) then
        leftTime = math.max(self._TimeLimitEndTime - XTime.GetServerNowTimestamp(), 0)
    else
        local timeId = self._TimeLimitTimeId
        if not XTool.IsNumberValid(timeId) then return "" end
        leftTime = XTimeUtil.GetLeftTimeByTimeId(timeId)
    end
    if XTimeUtil.IsExpired(leftTime) then return "" end
    return XTimeUtil.FormatDurationSingle(leftTime, XTimeUtil.DurationStyle.Short)
end

function XUiActivityFuncBtnShopComponent:_RefreshLimitedTimeText()
    self.TxtShopLimitedTime.text = self:_FormatLimitedTime()
end

function XUiActivityFuncBtnShopComponent:Refresh(activityId)
end

function XUiActivityFuncBtnShopComponent:OnDispose()
    self:StopCountDown()
    self:UnregisterClick()
    self._BubbleGrids = nil
    self._BubbleRewardItems = nil
    self._BubbleClickFunc = nil
    self._IsTimeLimitState = nil
    self._TimeLimitTimeId = nil
    self._TimeLimitEndTime = nil
    self._DefaultShopNameKey = nil
end

return XUiActivityFuncBtnShopComponent
