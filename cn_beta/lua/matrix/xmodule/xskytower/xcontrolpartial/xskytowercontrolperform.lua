---Control部分类，此处用于演出与订单的进度查询
---@type XSkyTowerControl
local XSkyTowerControl = XClassPartial('XSkyTowerControl')

local PerformDataRetryInterval = 5

function XSkyTowerControl:InitPerform()
    self._PerformTimeInfoMap = {}
    self._PerformDataRefreshPending = nil
    self._PerformDataRequesting = nil
    self._NextPerformDataRequestTime = nil
    self._FloorGroupEventUnlockMap = {}
    self:UpdateAllPerformTime()
end

--- 获取进行中的订单Id
---@return number
function XSkyTowerControl:GetRunningIndentId(floorId)
    local performId = self:GetRunningPerformIdByType(XMVCA.XSkyTower.PerformType.Indent, floorId)
    return self:CheckPerformInTime(performId) and performId or nil
end

--- 获取进行中的事件（演出）Id
---@return number
function XSkyTowerControl:GetRunningPerformId(floorId)
    local performId = self:GetRunningPerformIdByType(XMVCA.XSkyTower.PerformType.Event, floorId)
    return self:CheckPerformInTime(performId) and performId or nil
end

--- 获取进行中的楼层区间事件（演出）Id
---@return number
function XSkyTowerControl:GetRunningFloorGroupPerformId(floorId)
    local performId = self:GetRunningPerformIdByType(XMVCA.XSkyTower.PerformType.FloorGroup, floorId)
    return self:CheckPerformInTime(performId) and performId or nil
end

---获取任务已完成但时间未开启的订单/事件
function XSkyTowerControl:GetLockPerformId(floorId)
    return self._LockPerformMap and self._LockPerformMap[floorId] or nil
end

function XSkyTowerControl:IsExistLockPerform()
    if XTool.IsTableEmpty(self._LockPerformMap) then
        return false
    end
    for floorId in pairs(self._LockPerformMap) do
        if self:IsExistRoom(floorId) then
            return true
        end
    end
    return false
end

function XSkyTowerControl:CheckRunningPerformFinish(floorId)
    local performId = self:GetRunningPerformId(floorId)
    if not XTool.IsNumberValid(performId) then
        return false
    end
    return self:CheckPerformFinish(performId)
end

function XSkyTowerControl:CheckPerformInTime(performId)
    if not XTool.IsNumberValid(performId) then
        return false
    end
    local timeId = self:GetPerformConfig(performId).TimeId
    return XFunctionManager.CheckInTimeByTimeId(timeId, true)
end

--- 日志全收集
---@return boolean
function XSkyTowerControl:IsAllLogCollect()
    local allFoods = self._Model:GetFoodConfigs()
    for _, food in pairs(allFoods) do
        --食物还未解锁
        if not self._Model.ClientRun:CheckFoodUnlock(food.Id) then
            return false
        end
    end

    local allIndentIds = self:GetAllIndentIds()
    for _, performId in ipairs(allIndentIds) do
        --订单还未完成
        if not self:IsFinish(performId) then
            return false
        end
    end

    local allPerformIds = self:GetAllPerformIds()
    for _, performId in ipairs(allPerformIds) do
        --事件还未完成
        if not self:IsFinish(performId) then
            return false
        end
    end

    return true
end

function XSkyTowerControl:CheckUpdateAllPerformTime()
    local nowTime = XTime.GetServerNowTimestamp()
    if self._NearestUnlockTime and nowTime >= self._NearestUnlockTime then
        self:UpdateAllPerformTime()
    end
    if not self._PerformDataRefreshPending or self._PerformDataRequesting or not self:IsActivityInTime() then
        return
    end
    if self._NextPerformDataRequestTime and nowTime < self._NextPerformDataRequestTime then
        return
    end

    --先消费本次刷新标记，等待回包期间新到点的订单仍可触发下一次刷新
    self._PerformDataRefreshPending = nil
    self._PerformDataRequesting = true
    self._NextPerformDataRequestTime = nowTime + PerformDataRetryInterval
    self:RequestPerformData(function()
        self._PerformDataRequesting = nil
        self:UpdateAllPerformTime()
    end, function()
        self._PerformDataRequesting = nil
        self._PerformDataRefreshPending = true
    end)
end

function XSkyTowerControl:UpdateAllPerformTime()
    self:UpdateFloorGroupEventStatus()
    --状态推送也会重建缓存，先记下已经到点的刷新，避免被清掉后永远不再请求
    if self._NearestUnlockTime and XTime.GetServerNowTimestamp() >= self._NearestUnlockTime then
        self._PerformDataRefreshPending = true
    end
    self._NearestUnlockTime = nil
    self._LockPerformMap = {}
    local levelUnlockPerformMap = {}
    for level = 1, self:GetSkyTowerLv() do
        for _, performId in ipairs(self:GetLvPerformIds(level)) do
            levelUnlockPerformMap[performId] = true
        end
    end
    for floorId = 1, self:GetMaxFloorId() do
        local groupId = self:GetFloorGroupIdByFloorId(floorId)
        if self:IsExistRoom(floorId) then
            local isFinish = self._FloorGroupEventUnlockMap[groupId]
            self:GetRoom(floorId):UpdateEventFurniture(isFinish)
        end
        self:UpdateFloorPerformTimeInfo(floorId, levelUnlockPerformMap)
    end
end

function XSkyTowerControl:UpdateFloorPerformTimeInfo(floorId, levelUnlockPerformMap)
    local lockPerformIds = {}
    local performIds = self._PerformTimeInfoMap[floorId] or self._Model:GetPerformIdsByFloorId(floorId)
    if XTool.IsTableEmpty(performIds) then
        return
    end
    local tempTime
    for _, performId in ipairs(performIds) do
        --开启时间判断
        local cfg = self:GetPerformConfig(performId)
        local startTime = XFunctionManager.GetStartTimeByTimeId(cfg.TimeId)
        if startTime <= XTime.GetServerNowTimestamp() then
            goto continue
        end
        --保留未到等级的候选，升级后重新判断；只为已达到解锁等级的订单/事件显示倒计时
        table.insert(lockPerformIds, performId)
        if not levelUnlockPerformMap[performId] then
            goto continue
        end
        if self._NearestUnlockTime then
            self._NearestUnlockTime = math.min(self._NearestUnlockTime, startTime)
        else
            self._NearestUnlockTime = startTime
        end
        --条件判断
        local isCondFinish = true
        for _, conditionId in ipairs(cfg.UnlockConditionIds) do
            if not XConditionManager.CheckCondition(conditionId) then
                isCondFinish = false
                break
            end
        end
        if isCondFinish and (not tempTime or tempTime > startTime) then
            self._LockPerformMap[floorId] = performId
            tempTime = startTime
        end
        :: continue ::
    end
    self._PerformTimeInfoMap[floorId] = lockPerformIds
end

function XSkyTowerControl:UpdateFloorGroupEventStatus()
    for id = 1, self:GetMaxFloorGroupId() do
        self._FloorGroupEventUnlockMap[id] = self:IsFloorGroupEventFinish(id)
    end
end

function XSkyTowerControl:IsFloorGroupEventFinish(groupId)
    local performId = self._Model:GetIntClientConfigValue("FloorGroupEventId", groupId)
    if XTool.IsNumberValid(performId) then
        local info = self._Model:GetPerformInfo(performId)
        return info and info.State == XMVCA.XSkyTower.PerformState.Finish
    end
    return false
end

return XSkyTowerControl
