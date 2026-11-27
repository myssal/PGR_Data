---@class XRaceFightDanmakuModel : XModelBase
---@field _MainModel XRaceFightModel
---@field private _DanmakuGroups table<number, table<number, integer>>
---@field private _LocalDanmakuQueue XQueue
---@field private _AvailableDanmakuIds number[]
---@field private _AvailableDanmakuIdDict table<number, boolean>
---@field private _SendPageList XRaceFightDanmakuSendPageMO[] 发送面板分页（词库固定后由Control构建塞入，仅存切分结构不存配置内容）
---@field private _WaitDanmakuGroups table<number, table<number, integer>> 等待池（负段号→弹幕计数组；入池归一化后等待期桶的唯一存放处，与正常池隔离）
---@field private _MaxWaitDanmakuIndex number|nil 等待池最大段号（最接近开赛；nil=池空）
---@field private _MinWaitDanmakuIndex number|nil 等待池最小段号（最早等待段，扫描下界）
local XRaceFightDanmakuModel = XClass(XModelBase, "XRaceFightDanmakuModel")

function XRaceFightDanmakuModel:OnInit()
    self._LocalDanmakuQueue = XQueue.New()
    self._AvailableDanmakuIdDict = {}
    self:ResetAll()
end

function XRaceFightDanmakuModel:ClearPrivate()
    self:ResetAll()
end

function XRaceFightDanmakuModel:ResetAll()
    self._DanmakuGroups = {}
    self._WaitDanmakuGroups = {}
    self._MaxWaitDanmakuIndex = nil
    self._MinWaitDanmakuIndex = nil
    self._LocalDanmakuQueue:Clear()
    self._AvailableDanmakuIds = {}
    table.clear(self._AvailableDanmakuIdDict)
    self._SendPageList = nil
end

--region 发送面板分页

---设置发送面板分页（由Control构建后塞入）
---@param pageList XRaceFightDanmakuSendPageMO[]
function XRaceFightDanmakuModel:SetSendPageList(pageList)
    self._SendPageList = pageList
end

---@return XRaceFightDanmakuSendPageMO[]|nil
function XRaceFightDanmakuModel:GetSendPageList()
    return self._SendPageList
end

--endregion

---@return boolean
function XRaceFightDanmakuModel:HasLocalDanmaku()
    return not self._LocalDanmakuQueue:IsEmpty()
end

---@param index number
---@return integer
function XRaceFightDanmakuModel:GetDanmakuCount(index)
    local group = self._DanmakuGroups[index]
    if not group then return 0 end
    local totalCount = 0
    for _, count in pairs(group) do
        totalCount = totalCount + count
    end
    return totalCount
end

---@param danmakuIds number[]
function XRaceFightDanmakuModel:SetAvailableDanmakuIds(danmakuIds)
    self._AvailableDanmakuIds = danmakuIds
    local dict = self._AvailableDanmakuIdDict
    table.clear(dict)
    for _, danmakuId in ipairs(danmakuIds) do
        dict[danmakuId] = true
    end
end

---@param danmakuId number
---@return boolean
function XRaceFightDanmakuModel:IsDanmakuAvailable(danmakuId)
    return self._AvailableDanmakuIdDict[danmakuId] == true
end

---@return number[]
function XRaceFightDanmakuModel:GetAvailableDanmakuIds()
    return self._AvailableDanmakuIds
end

---@param index number
---@return boolean
function XRaceFightDanmakuModel:HasDanmaku(index)
    if not self._LocalDanmakuQueue:IsEmpty() then
        return true
    end
    local group = self._DanmakuGroups[index]
    return group ~= nil and next(group) ~= nil
end

---@param index number|nil
---@return number|nil danmakuId
---@return boolean isLocalPlayer
function XRaceFightDanmakuModel:ConsumeDanmaku(index)
    if not self._LocalDanmakuQueue:IsEmpty() then
        return self._LocalDanmakuQueue:Dequeue(), true
    end
    if index == nil then
        return nil, false
    end

    local group = self._DanmakuGroups[index]
    if not group then
        return nil, false
    end

    local totalCount = 0
    for _, count in pairs(group) do
        totalCount = totalCount + count
    end
    if totalCount <= 0 then
        self._DanmakuGroups[index] = nil
        return nil, false
    end

    local randomCount = math.random(totalCount)
    for danmakuId, count in pairs(group) do
        randomCount = randomCount - count
        if randomCount <= 0 then
            if count > 1 then
                group[danmakuId] = count - 1
            else
                group[danmakuId] = nil
                if next(group) == nil then
                    self._DanmakuGroups[index] = nil
                end
            end
            return danmakuId, false
        end
    end
    return nil, false
end

---@param index number
---@param group table<number, integer>
function XRaceFightDanmakuModel:AddDanmakuData(index, group)
    --负段（等待期桶）入独立等待池并维护扫描边界；正常池永远只有非负段
    local groups
    if index < 0 then
        if self._MaxWaitDanmakuIndex == nil or index > self._MaxWaitDanmakuIndex then
            self._MaxWaitDanmakuIndex = index
        end
        if self._MinWaitDanmakuIndex == nil or index < self._MinWaitDanmakuIndex then
            self._MinWaitDanmakuIndex = index
        end
        groups = self._WaitDanmakuGroups
    else
        groups = self._DanmakuGroups
    end
    local storedGroup = groups[index]
    for danmakuId, count in pairs(group) do
        if count > 0 then
            if not storedGroup then
                storedGroup = {}
                groups[index] = storedGroup
            end
            storedGroup[danmakuId] = (storedGroup[danmakuId] or 0) + count
        end
    end
end

---等待池是否非空（帧未 tick 时 UI 等待期装填驱动判定用）
---@return boolean
function XRaceFightDanmakuModel:HasWaitDanmaku()
    return self._MaxWaitDanmakuIndex ~= nil
end

---等待池扫描消费：从最新负段往回扫到最早负段，取第一个有数据的段内随机一条（滑最新语义）
---帧未 tick（未开赛）时等待期桶的唯一消费入口，由 Control:ConsumeDanmaku 兜底转入；
---段内取数逻辑与 ConsumeDanmaku 同款（独立内联不复用，正池读取保持原样）
---@return number|nil danmakuId
---@return boolean isLocalPlayer
function XRaceFightDanmakuModel:ConsumeWaitDanmaku()
    local start = self._MaxWaitDanmakuIndex
    if start == nil then
        return nil, false
    end
    for index = start, self._MinWaitDanmakuIndex, -1 do
        local group = self._WaitDanmakuGroups[index]
        if group then
            local totalCount = 0
            for _, count in pairs(group) do
                totalCount = totalCount + count
            end
            if totalCount > 0 then
                local randomCount = math.random(totalCount)
                for danmakuId, count in pairs(group) do
                    randomCount = randomCount - count
                    if randomCount <= 0 then
                        if count > 1 then
                            group[danmakuId] = count - 1
                        else
                            group[danmakuId] = nil
                            if next(group) == nil then
                                self._WaitDanmakuGroups[index] = nil
                            end
                        end
                        return danmakuId, false
                    end
                end
            else
                self._WaitDanmakuGroups[index] = nil
            end
        end
    end
    return nil, false
end

---@param danmakuId number
function XRaceFightDanmakuModel:AddLocalDanmaku(danmakuId)
    self._LocalDanmakuQueue:Enqueue(danmakuId)
end

return XRaceFightDanmakuModel
