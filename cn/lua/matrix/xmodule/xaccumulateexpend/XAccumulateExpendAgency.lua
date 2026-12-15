---@class XAccumulateExpendAgency : XAgency
---@field private _Model XAccumulateExpendModel
---累销活动 Agency：活动中心 Entry 的数据来源（奖励进度/规则/溢出记录）。
---旧面板 UiAccumulateDraw 仍走 XAccumulateExpendControl 自己的实现，不受影响。
local XAccumulateExpendAgency = XClass(XAgency, "XAccumulateExpendAgency")

local XAccumulateExpendReward = require("XModule/XAccumulateExpend/XEntity/XAccumulateExpendReward")
local XAccumulateExpendRuler = require("XModule/XAccumulateExpend/XEntity/XAccumulateExpendRuler")

-- 溢出一次性提示存档前缀（按溢出记录 Id 分期）
local OVERFLOW_TIP_KEY_PREFIX = "ACCUMULATE_EXPEND_OVERFLOW_TIP_"
-- 活动中心里本活动对应的 Entry 类名（用于反查活动中心活动 Id）
local CENTER_ENTRY_CLASS_NAME = "XUiActivityEntryAccumulateDraw"

function XAccumulateExpendAgency:OnInit()
    self._OpenKey = "ACCUMULATE_EXPEND_OPEN_"

    -- 奖励列表缓存（按活动 Id 失效）
    ---@type XAccumulateExpendReward[]
    self._RewardList = nil
    self._RewardActivityId = nil

    -- 规则列表缓存
    ---@type XAccumulateExpendRuler[]
    self._RulerList = nil
    self._RulerActivityId = nil

    -- 溢出记录：ExpendOverflowId → 记录
    self._OverflowItems = nil
end

function XAccumulateExpendAgency:InitRpc()
    XRpc.NotifyAccumulateExpendData = Handler(self, self.OnNotifyAccumulateExpendData)
    -- 溢出记录整包下发（含 ShowText/DescText/CapRule）
    XRpc.NotifyExpendOverflowData = Handler(self, self.OnNotifyExpendOverflowData)
    -- 溢出进度实时推送（TotalConsume / Overflow）
    XRpc.NotifyExpendOverflowProgress = Handler(self, self.OnNotifyExpendOverflowProgress)
end

function XAccumulateExpendAgency:InitEvent()
    -- 任务进度变化时失效奖励/进度缓存
    XEventManager.AddEventListener(XEventId.EVENT_TASK_SYNC, self.InvalidateRewardData, self)
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_TASK, self.InvalidateRewardData, self)
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_MULTI, self.InvalidateRewardData, self)
end

function XAccumulateExpendAgency:RemoveEvent()
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_SYNC, self.InvalidateRewardData, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_TASK, self.InvalidateRewardData, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_MULTI, self.InvalidateRewardData, self)

    self:InvalidateRewardData()
    self._OverflowItems = nil
end

--region 活动基础信息

---当前累销活动 Id（以服务端下发为准）
---@return number 0=无活动
function XAccumulateExpendAgency:GetActivityId()
    return self._Model:GetActivityId() or 0
end

function XAccumulateExpendAgency:GetTimeStr()
    if self:CheckIsOpen() then
        local activityId = self._Model:GetActivityId()

        if XTool.IsNumberValid(activityId) then
            local timeId = self._Model:GetActivityTimeIdById(activityId)

            if XTool.IsNumberValid(timeId) then
                local endTime = XFunctionManager.GetEndTimeByTimeId(timeId)
                local nowTime = XTime.GetServerNowTimestamp()
                local time = endTime - nowTime

                return XUiHelper.GetTime(math.max(time, 0), XUiHelper.TimeFormatType.ACTIVITY)
            end
        end
    end

    return ""
end

---活动剩余时间（秒），未配置/未开放返回 0
---@return number
function XAccumulateExpendAgency:GetLeftTime()
    local activityId = self:GetActivityId()
    if not XTool.IsNumberValid(activityId) then
        return 0
    end

    local endTime = self:GetEndTime()
    if endTime <= 0 then
        return 0
    end

    return math.max(endTime - XTime.GetServerNowTimestamp(), 0)
end

function XAccumulateExpendAgency:GetEndTime()
    local activityId = self:GetActivityId()
    if not XTool.IsNumberValid(activityId) then
        return 0
    end

    local timeId = self._Model:GetActivityTimeIdById(activityId)
    if not XTool.IsNumberValid(timeId) then
        return 0
    end

    return XFunctionManager.GetEndTimeByTimeId(timeId)
end

function XAccumulateExpendAgency:GetStartTime()
    local activityId = self:GetActivityId()
    if not XTool.IsNumberValid(activityId) then
        return 0
    end

    local timeId = self._Model:GetActivityTimeIdById(activityId)
    if not XTool.IsNumberValid(timeId) then
        return 0
    end

    return XFunctionManager.GetStartTimeByTimeId(timeId)
end

function XAccumulateExpendAgency:CheckIsOpen()
    local activityId = self._Model:GetActivityId()

    if not XTool.IsNumberValid(activityId) then
        return false
    end

    local conditionIds = self._Model:GetActivityConditionIdsById(activityId)

    if not XTool.IsTableEmpty(conditionIds) then
        for _, conditionId in pairs(conditionIds) do
            if XTool.IsNumberValid(conditionId) then
                if not XConditionManager.CheckCondition(conditionId) then
                    return false
                end
            end
        end
    end

    local timeId = self._Model:GetActivityTimeIdById(activityId)

    return XFunctionManager.CheckInTimeByTimeId(timeId, false)
end

function XAccumulateExpendAgency:CheckIsFirstOpen()
    local activityId = self._Model:GetActivityId()

    if not XTool.IsNumberValid(activityId) then
        return false
    end

    local isOpened = XSaveTool.GetData(self._OpenKey .. XPlayer.Id .. activityId)

    return not isOpened
end

---当前期是否有可领取奖励
---只扫当前活动的奖励列表：历史期任务若残留 Achieved，不应点亮当前期红点（也无法在界面里领掉）
---@return boolean
function XAccumulateExpendAgency:CheckHasReward()
    local rewardList = self:GetRewardList()

    for _, reward in ipairs(rewardList) do
        if reward:IsAchieved() then
            return true
        end
    end

    return false
end

--endregion

--region 奖励与进度

function XAccumulateExpendAgency:InvalidateRewardData()
    self._RewardList = nil
    self._RewardActivityId = nil
    self._RulerList = nil
    self._RulerActivityId = nil
end

function XAccumulateExpendAgency:GetItemId()
    local activityId = self:GetActivityId()
    if not XTool.IsNumberValid(activityId) then
        return 0
    end

    return self._Model:GetActivityItemIdById(activityId)
end

function XAccumulateExpendAgency:GetItemIcon()
    local activityId = self:GetActivityId()
    if not XTool.IsNumberValid(activityId) then
        return nil
    end

    return self._Model:GetActivityItemIconById(activityId)
end

---奖励进度列表（按任务配置顺序，含特殊/主奖励标记）
---@param isForceRefresh boolean|nil
---@return XAccumulateExpendReward[]
function XAccumulateExpendAgency:GetRewardList(isForceRefresh)
    local activityId = self:GetActivityId()

    if not self._RewardList or isForceRefresh or self._RewardActivityId ~= activityId then
        self:_RefreshRewardList(activityId)
    end

    return self._RewardList
end

function XAccumulateExpendAgency:_RefreshRewardList(activityId)
    local rewardList = {}

    if XTool.IsNumberValid(activityId) then
        local configs = self._Model:GetRewardConfigs()
        for _, config in pairs(configs) do
            if config.ActivityId == activityId then
                rewardList[#rewardList + 1] = XAccumulateExpendReward.New(config.TaskId, config.IsSpecialShow, config.IsMainReward)
            end
        end
    end

    -- 按档位进度升序，保证列表顺序稳定
    table.sort(rewardList, function(a, b)
        return (a:GetItemCount() or 0) < (b:GetItemCount() or 0)
    end)

    self._RewardList = rewardList
    self._RewardActivityId = activityId
end

function XAccumulateExpendAgency:GetRewardCount()
    local rewardList = self:GetRewardList()

    if XTool.IsTableEmpty(rewardList) then
        return 0
    end

    return #rewardList
end

---当前聚焦索引：首个可领取，否则首个未完成；空列表返回 0
---@return number
function XAccumulateExpendAgency:GetCurrentRewardIndex()
    local rewardList = self:GetRewardList()
    if XTool.IsTableEmpty(rewardList) then
        return 0
    end

    for i, reward in ipairs(rewardList) do
        if reward:IsAchieved() then
            return i
        end
    end
    for i, reward in ipairs(rewardList) do
        if not reward:IsFinish() then
            return i
        end
    end

    return #rewardList
end

---进度数值：首个未完成档位的进度；全完成时取末档（不低于末档要求）
---列表 Grid 与旧面板共用此接口
---@return number
function XAccumulateExpendAgency:GetCurrentRewardCount()
    local rewardList = self:GetRewardList()

    if XTool.IsTableEmpty(rewardList) then
        return 0
    end

    for _, reward in ipairs(rewardList) do
        if not reward:IsComplete() then
            return reward:GetProgress()
        end
    end

    local lastReward = rewardList[#rewardList]
    return lastReward and math.max(lastReward:GetProgress(), lastReward:GetItemCount()) or 0
end

---累销进度文本（达上限时显示上限文案）
---@return string
function XAccumulateExpendAgency:GetProgressText()
    local rewardList = self:GetRewardList()
    if XTool.IsTableEmpty(rewardList) then
        return "0"
    end

    local progress = self:GetCurrentRewardCount()
    local lastReward = rewardList[#rewardList]

    if lastReward and progress >= lastReward:GetItemCount() then
        return XUiHelper.GetText("AccumulateExpendMaxProgress", lastReward:GetItemCount())
    end

    return tostring(progress)
end

---@param index number|nil
---@return XAccumulateExpendReward|nil
function XAccumulateExpendAgency:GetNextSpecialReward(index)
    local rewardList = self:GetRewardList()
    local length = self:GetRewardCount()
    index = index or self:GetCurrentRewardIndex()

    -- 空列表时 index 为 0，需拦住避免取到 rewardList[0]
    if length <= 0 or index < 1 or index > length then
        return nil
    end

    for i = index, length do
        local reward = rewardList[i]
        if reward and reward:IsSpecialShow() then
            return reward
        end
    end

    return nil
end

---最后一个特殊奖励（主奖励）的索引，无则 0
---@return number
function XAccumulateExpendAgency:GetAtLastSpecialRewardIndex()
    local rewardList = self:GetRewardList()

    for i = #rewardList, 1, -1 do
        if rewardList[i]:IsSpecialShow() then
            return i
        end
    end

    return 0
end

---所有奖励是否都已领取完毕（完成态判定用）
---@param activityId number|nil 累销活动 Id，无效时按服务端当前活动
---@return boolean
function XAccumulateExpendAgency:CheckAllFinish(activityId)
    local rewardList

    if not XTool.IsNumberValid(activityId) or activityId == self:GetActivityId() then
        rewardList = self:GetRewardList()
    else
        -- 非当前期：按目标期现场构建，不污染当前缓存
        rewardList = {}
        local configs = self._Model:GetRewardConfigs()
        for _, config in pairs(configs) do
            if config.ActivityId == activityId then
                rewardList[#rewardList + 1] = XAccumulateExpendReward.New(config.TaskId, config.IsSpecialShow, config.IsMainReward)
            end
        end
    end

    if XTool.IsTableEmpty(rewardList) then
        return false
    end

    for _, reward in ipairs(rewardList) do
        if not reward:IsDataReady() or not reward:IsFinish() then
            return false
        end
    end

    return true
end

---一键领取所有已达成奖励
function XAccumulateExpendAgency:ReceiveAllReward()
    local rewardList = self:GetRewardList()
    local taskIds = {}

    for _, reward in ipairs(rewardList) do
        if reward:IsAchieved() then
            taskIds[#taskIds + 1] = reward:GetTaskId()
        end
    end

    if XTool.IsTableEmpty(taskIds) then
        return
    end

    XDataCenter.TaskManager.FinishMultiTaskRequest(taskIds, function(goodsList)
        XUiManager.OpenUiObtain(goodsList)
    end)
end

---活动基础规则（BaseRuleTitles/BaseRules 成对）
---@return XAccumulateExpendRuler[]
function XAccumulateExpendAgency:GetRulerList()
    local activityId = self:GetActivityId()

    if not self._RulerList or self._RulerActivityId ~= activityId then
        local rulers = {}
        if XTool.IsNumberValid(activityId) then
            local rulerTitles = self._Model:GetActivityBaseRuleTitlesById(activityId) or {}
            local baseRules = self._Model:GetActivityBaseRulesById(activityId) or {}
            local count = math.min(#rulerTitles, #baseRules)

            for i = 1, count do
                rulers[i] = XAccumulateExpendRuler.New(rulerTitles[i], baseRules[i])
            end
        end
        self._RulerList = rulers
        self._RulerActivityId = activityId
    end

    return self._RulerList
end

--endregion

--region 溢出记录（ExpendOverflow）

---整包溢出记录：文案仅在 ShowTimeId 内下发
---@param data table|nil { Items = { { ExpendOverflowId, ItemId, ExpendCap, TotalConsume, Overflow, ShowText, DescText, CapRule } } }
function XAccumulateExpendAgency:OnNotifyExpendOverflowData(data)
    self._OverflowItems = {}

    local items = data and data.Items
    if items then
        for _, item in ipairs(items) do
            local recordId = item and item.ExpendOverflowId
            if XTool.IsNumberValid(recordId) then
                self._OverflowItems[recordId] = {
                    ExpendOverflowId = recordId,
                    ItemId = item.ItemId,
                    ExpendCap = item.ExpendCap,
                    TotalConsume = item.TotalConsume or 0,
                    Overflow = item.Overflow or 0,
                    ShowText = item.ShowText or "",
                    DescText = item.DescText or "",
                    CapRule = item.CapRule or "",
                }
            end
        end
    end

    XEventManager.DispatchEvent(XEventId.EVENT_ACCUMULATE_DRWA_UPDATE)
end

---溢出进度推送：只更新累计值与溢出值
---@param data table|nil { ExpendOverflowId, ItemId, TotalConsume, Overflow }
function XAccumulateExpendAgency:OnNotifyExpendOverflowProgress(data)
    local recordId = data and data.ExpendOverflowId
    if not XTool.IsNumberValid(recordId) then
        return
    end

    self._OverflowItems = self._OverflowItems or {}
    local item = self._OverflowItems[recordId]
    if not item then
        item = { ExpendOverflowId = recordId, ShowText = "", DescText = "", CapRule = "" }
        self._OverflowItems[recordId] = item
    end

    item.ItemId = data.ItemId or item.ItemId
    item.TotalConsume = data.TotalConsume or item.TotalConsume
    item.Overflow = data.Overflow or item.Overflow

    XEventManager.DispatchEvent(XEventId.EVENT_ACCUMULATE_DRWA_UPDATE)
end

---当前活动配置关联的溢出记录 Id；未配置时不展示溢出信息
---@return number 0=无
function XAccumulateExpendAgency:GetExpendOverflowId()
    local activityId = self:GetActivityId()
    if not XTool.IsNumberValid(activityId) then
        return 0
    end

    local recordId = self._Model:GetActivityExpendOverflowIdById(activityId)
    return XTool.IsNumberValid(recordId) and recordId or 0
end

---当前活动溢出信息
---@return table|nil { ExpendOverflowId, TotalConsume, Overflow, ShowText, DescText, CapRule, HasText }
function XAccumulateExpendAgency:GetOverflowInfo()
    local recordId = self:GetExpendOverflowId()
    if recordId <= 0 then
        return nil
    end

    local item = self._OverflowItems and self._OverflowItems[recordId]
    if not item then
        return nil
    end

    return {
        ExpendOverflowId = recordId,
        TotalConsume = item.TotalConsume or 0,
        Overflow = item.Overflow or 0,
        ShowText = item.ShowText or "",
        DescText = item.DescText or "",
        CapRule = item.CapRule or "",
        HasText = not string.IsNilOrEmpty(item.DescText),
    }
end

function XAccumulateExpendAgency:_GetOverflowTipKey(expendOverflowId)
    return OVERFLOW_TIP_KEY_PREFIX .. XPlayer.Id .. "_" .. tostring(expendOverflowId)
end

---溢出开启后的一次性蓝点：文案已下发且本期未读过
---@return boolean
function XAccumulateExpendAgency:IsOverflowTipNew()
    local info = self:GetOverflowInfo()
    if not info or not info.HasText then
        return false
    end

    return XSaveTool.GetData(self:_GetOverflowTipKey(info.ExpendOverflowId)) ~= true
end

---标记溢出提示已读（落存档）
function XAccumulateExpendAgency:MarkOverflowTipRead()
    local info = self:GetOverflowInfo()
    if not info then
        return
    end

    XSaveTool.SaveData(self:_GetOverflowTipKey(info.ExpendOverflowId), true)
end

---按服务端 ShowText 拼接展示文本
---%s=未溢出数据，%d=溢出值；溢出值为 0 时去掉 "+%d"
---@param progressText string 未溢出进度文本
---@return string
function XAccumulateExpendAgency:FormatOverflowText(progressText)
    local info = self:GetOverflowInfo()
    if not info or string.IsNilOrEmpty(info.ShowText) then
        return progressText or ""
    end

    local showText = info.ShowText
    local overflow = info.Overflow or 0

    if not showText:find("%", 1, true) then
        return showText  -- 服务端直接给成品文本
    end

    local format = showText
    if overflow <= 0 then
        format = format:gsub("%+%s*%%d", "")
        format = format:gsub("%s+$", "")
    end

    local ok, text = pcall(string.format, format, progressText, overflow)
    if ok then
        return text
    end

    XLog.Error(string.format("[AccumulateExpend] 溢出文案格式化失败 ShowText=%s Overflow=%s err=%s",
        tostring(showText), tostring(overflow), tostring(text)))
    return progressText or ""
end

--endregion

--region 入口

---标记活动已查看（清"首次开启"红点键）
function XAccumulateExpendAgency:MarkActivityOpened()
    local activityId = self:GetActivityId()
    if not XTool.IsNumberValid(activityId) then
        return
    end

    XSaveTool.SaveData(self._OpenKey .. XPlayer.Id .. activityId, true)
end

---活动中心里本活动的活动 Id（按 Entry 类名反查，避免硬编码）
---@return number 0=未配置
function XAccumulateExpendAgency:_GetCenterActivityId()
    local allCfgs = XMVCA.XActivityCenter:GetAllActivityCfgs()
    if not allCfgs then
        return 0
    end

    for _, cfg in pairs(allCfgs) do
        if cfg.EntryClassName == CENTER_ENTRY_CLASS_NAME then
            return cfg.Id
        end
    end

    return 0
end

---左侧入口点击：跳活动中心对应活动（旧面板已下线）
function XAccumulateExpendAgency:OnEnterActivity()
    if not self:CheckIsOpen() then
        return
    end

    local activityId = self:GetActivityId()
    if not XTool.IsNumberValid(activityId) then
        return
    end

    -- 点击即视为已读
    self:MarkActivityOpened()

    local centerActivityId = self:_GetCenterActivityId()
    if XTool.IsNumberValid(centerActivityId) then
        XMVCA.XActivityCenter:ExOpenActivityByActivityId(centerActivityId)
    else
        XMVCA.XActivityCenter:ExOpenActivityCenter()
    end
end

function XAccumulateExpendAgency:OnNotifyAccumulateExpendData(data)
    self._Model:SetActivityId(data.ActivityId)
    XEventManager.DispatchEvent(XEventId.EVENT_ACCUMULATE_DRWA_UPDATE)
end

--endregion

return XAccumulateExpendAgency
