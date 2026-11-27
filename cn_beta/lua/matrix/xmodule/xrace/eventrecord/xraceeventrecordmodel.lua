---@class XRaceEventRecordUiState
---@field UiName string 来源小报界面
---@field ActivityId number 活动Id
---@field PlayerId number 玩家Id
---@field RaceId number|nil 实际展示场次
---@field IsBefore boolean|nil 是否优先定位赛前
---@field IsHideChat boolean|nil 是否隐藏聊天
---@field ContentPosition number 正文滚动位置
---@field LabelStartIndex number|nil 日期列表起始索引
---@field LabelPositionX number|nil 日期列表横向滚动位置
---@field LabelPositionY number|nil 日期列表纵向滚动位置

---@class XRaceEventRecordModel : XModelBase 赛事事件记录
---@field private _MainModel XRaceModel
---@field private _EventRecords table<number,XRaceEventRecordGroup> 赛事事件记录 key=比赛Id
---@field private _SortedRecordGroups XRaceEventRecordGroup[]|nil 赛事事件记录的有序视图，nil表示待重建
---@field private _UiState XRaceEventRecordUiState|nil 聊天关闭后待消费的返回状态
local XRaceEventRecordModel = XClass(XModelBase, "XRaceEventRecordModel")

--region 生命周期

function XRaceEventRecordModel:OnInit()
    self._UiState = nil
    self._EventRecords = {}
    self._SortedRecordGroups = nil
end

function XRaceEventRecordModel:ClearPrivate()
    self._UiState = nil
    --有序视图是纯缓存，离开模块后作废，重进时按当前数据重排
    self._SortedRecordGroups = nil
end

function XRaceEventRecordModel:ResetAll()
    self._UiState = nil
    self._EventRecords = {}
    self._SortedRecordGroups = nil
end

--endregion 生命周期

--region 界面返回状态

function XRaceEventRecordModel:SaveUiState(state)
    if self._UiState or not state then
        return false
    end
    self._UiState = state
    return true
end

function XRaceEventRecordModel:GetUiState()
    return self._UiState
end

function XRaceEventRecordModel:ConsumeUiState(uiName)
    local state = self._UiState
    if state and state.UiName == uiName then
        self._UiState = nil
        return state
    end
end

function XRaceEventRecordModel:ClearUiState(expectedState)
    if not expectedState or self._UiState == expectedState then
        self._UiState = nil
    end
end

--endregion 界面返回状态

--region 记录读写

---增量合并服务端下发的赛事事件记录：按比赛Id归组，组内同Id记录覆盖、新Id追加后按Id升序排列
---本次未下发的分组会保留，整体清空请走ResetAll
---@param eventRecords XRaceEventRecord[]|nil
function XRaceEventRecordModel:UpdateEventRecords(eventRecords)
    if XTool.IsTableEmpty(eventRecords) then
        return
    end
    --仅新增记录会打乱顺序，覆盖已有记录不必重排
    local sortGroups = {}
    for _, record in pairs(eventRecords) do
        local group = self:_GetOrAddRecordGroup(record.RaceId)
        if self:_AddOrUpdateRecord(group, record) then
            sortGroups[group] = true
        end
    end
    for group in pairs(sortGroups) do
        table.sort(group.Records, function(a, b)
            --IsBefore=true（赛前）优先排在前面，组内再按Id升序
            if a.IsBefore ~= b.IsBefore then
                return a.IsBefore
            end
            return a.Id < b.Id
        end)
    end
end

---@return table<number,XRaceEventRecordGroup>
function XRaceEventRecordModel:GetEventRecords()
    return self._EventRecords
end

---@param raceId number
---@return XRaceEventRecordGroup|nil
function XRaceEventRecordModel:GetEventRecordsByRaceId(raceId)
    return self._EventRecords[raceId]
end

---取指定比赛的事件记录分组，不存在则创建
---@param raceId number
---@return XRaceEventRecordGroup
function XRaceEventRecordModel:_GetOrAddRecordGroup(raceId)
    local group = self._EventRecords[raceId]
    if not group then
        --StartTimeLong在etcd配置到达后由_SyncStartTime补齐，此处可能仍为空
        group = {
            RaceId = raceId,
            Records = {},
        }
        self._EventRecords[raceId] = group
        --分组数量变化，有序视图作废
        self._SortedRecordGroups = nil
    end
    self:_SyncStartTime(group)
    return group
end

---写入单条记录，同Id覆盖、新Id追加
---@param group XRaceEventRecordGroup
---@param record XRaceEventRecord
---@return boolean 是否为新增（新增才需要重排）
function XRaceEventRecordModel:_AddOrUpdateRecord(group, record)
    local records = group.Records
    for i, oldRecord in ipairs(records) do
        if oldRecord.Id == record.Id then
            records[i] = record
            return false
        end
    end
    table.insert(records, record)
    return true
end

--endregion 记录读写

--region 有序视图

---取事件记录分组的有序视图，按开赛时间降序
---@param isAll boolean|nil 是否返回全量；缺省只返回今天及以前已开赛的场次
---@return XRaceEventRecordGroup[]
function XRaceEventRecordModel:GetSortedEventRecordGroups(isAll)
    local allGroups = self:_GetSortedRecordGroupsAll()
    if isAll then
        return allGroups
    end
    return self:_FilterStartedGroups(allGroups)
end

---取全量分组的降序视图；结果缓存，分组增减或开赛时间补齐后才重排
---返回的是缓存本体，调用方不要增删其中元素
---@return XRaceEventRecordGroup[]
function XRaceEventRecordModel:_GetSortedRecordGroupsAll()
    if self._SortedRecordGroups then
        return self._SortedRecordGroups
    end
    local groups = {}
    for _, group in pairs(self._EventRecords) do
        table.insert(groups, group)
    end
    table.sort(groups, function(a, b)
        local aTime = a.StartTimeLong
        local bTime = b.StartTimeLong
        if aTime ~= bTime then
            --etcd未下发开赛时间的分组排到末尾，待时间补齐后重排
            if not aTime then
                return false
            end
            if not bTime then
                return true
            end
            return aTime > bTime
        end
        --同场次时间相同或同为空时按比赛Id兜底，保证顺序稳定
        return a.RaceId > b.RaceId
    end)
    self._SortedRecordGroups = groups
    return groups
end

---从降序全量视图中摘出今天及以前已开赛的场次，日界按游戏5点日切
---返回的是新数组，但元素仍是Model内的分组表，调用方不要改其内容
---@param groups XRaceEventRecordGroup[]
---@return XRaceEventRecordGroup[]
function XRaceEventRecordModel:_FilterStartedGroups(groups)
    local dayEndTime = XTime.GetSeverTomorrowFreshTime()
    local result = {}
    for _, group in ipairs(groups) do
        local startTime = group.StartTimeLong
        if not startTime then
            --未下发开赛时间的分组固定垫底，遇到第一个即可停止
            break
        end
        if startTime < dayEndTime then
            table.insert(result, group)
        end
    end
    return result
end

---取今天开赛的那一场事件记录分组，日界按游戏5点日切
---赛程上一天只排一场；万一出现多场，取今天开赛时间最小的那场
---@return XRaceEventRecordGroup|nil 今天没有比赛时为空
function XRaceEventRecordModel:GetTodayEventRecordGroup()
    local dayStartTime = XTime.GetSeverTodayFreshTime()
    local todayGroup = nil
    --默认口径已滤掉明天及以后、且按开赛时间降序，故沿途覆盖到的最后一个即今天最早开赛的那场
    for _, group in ipairs(self:GetSortedEventRecordGroups()) do
        if group.StartTimeLong < dayStartTime then
            --已越过今天进入昨天及更早，后面不会再有今天的场次
            break
        end
        todayGroup = group
    end
    return todayGroup
end

--endregion 有序视图

--region 开赛时间同步

---etcd配置到达或热更后，同步各分组的开赛时间戳，由主Model在写入etcd后调用
---开赛时间是有序视图的排序主键，且etcd只经NotifyRaceRoundConfig写入，故在此统一作废缓存
function XRaceEventRecordModel:RefreshStartTime()
    for _, group in pairs(self._EventRecords) do
        self:_SyncStartTime(group)
    end
    self._SortedRecordGroups = nil
end

---同步分组的开赛时间戳，以etcd轮次配置为准；etcd未下发该场次时保持原值
---etcd数据由主Model持有，此处经_MainModel读取
---@param group XRaceEventRecordGroup
function XRaceEventRecordModel:_SyncStartTime(group)
    local etcd = self._MainModel:GetEtcdRoundConfig(group.RaceId)
    if etcd then
        group.StartTimeLong = etcd.StartTimeLong
    end
end

--endregion 开赛时间同步

--region 红点本地记录

--本地存档中记录已读状态的数据块键名，整张“比赛Id-已读等级”表存在该键下
local ReadStateSaveKey = 'EventRecordReadState'

--已读等级：数值越大等级越高，低等级不覆盖高等级（已读赛后 > 已读赛前 > 未读）
local ReadStateUnread = 0
local ReadStateBefore = 1
local ReadStateAfter = 2

---把“是否赛前”翻译成对应的已读等级
---@param isBefore boolean
---@return number
function XRaceEventRecordModel:_ReadStateByIsBefore(isBefore)
    return isBefore and ReadStateBefore or ReadStateAfter
end

---由已读等级还原出“是否赛前”，未读时无阶段信息
---@param readState number
---@return boolean|nil
function XRaceEventRecordModel:_IsBeforeByReadState(readState)
    if readState == ReadStateBefore then
        return true
    end
    if readState == ReadStateAfter then
        return false
    end
    return nil
end

---取本地存档中的“比赛Id-已读等级”表，未存过返回空表
---XSaveUtil内部已按数据块缓存，此处不再另存一份到Model
---@return table<number,number>
function XRaceEventRecordModel:_GetReadStateMap()
    return self._SaveUtil:GetData(ReadStateSaveKey) or {}
end

---整表回写本地存档，所有写入收口于此
---@param readStateMap table<number,number>
function XRaceEventRecordModel:_SaveReadStateMap(readStateMap)
    self._SaveUtil:SaveData(ReadStateSaveKey, readStateMap)
end

---记录指定比赛的某一阶段已读；按等级覆盖，不会把高等级降回低等级
---@param raceId number
---@param isBefore boolean 本次读到的是否为赛前记录
function XRaceEventRecordModel:SaveEventRecordReadState(raceId, isBefore)
    local newState = self:_ReadStateByIsBefore(isBefore)
    local readStateMap = self:_GetReadStateMap()
    local oldState = readStateMap[raceId] or ReadStateUnread
    --等级未提升时不落盘，避免无意义的写入
    if newState <= oldState then
        return
    end
    readStateMap[raceId] = newState
    self:_SaveReadStateMap(readStateMap)
end

---取指定比赛的已读等级，未记录过为未读
---@param raceId number
---@return number
function XRaceEventRecordModel:GetEventRecordReadState(raceId)
    return self:_GetReadStateMap()[raceId] or ReadStateUnread
end

---指定比赛的某一阶段是否已读；已读赛后等级更高，查赛前同样视为已读
---@param raceId number
---@param isBefore boolean
---@return boolean
function XRaceEventRecordModel:IsEventRecordRead(raceId, isBefore)
    return self:GetEventRecordReadState(raceId) >= self:_ReadStateByIsBefore(isBefore)
end

---把存档解析成“比赛Id+是否赛前”的列表，未读的场次不在其中
---返回新数组，不与存档数据共享引用
---@return {RaceId:number, IsBefore:boolean}[]
function XRaceEventRecordModel:GetAllEventRecordReadStates()
    local result = {}
    for raceId, readState in pairs(self:_GetReadStateMap()) do
        local isBefore = self:_IsBeforeByReadState(readState)
        if isBefore ~= nil then
            table.insert(result, {
                RaceId = raceId,
                IsBefore = isBefore,
            })
        end
    end
    return result
end

---清空全部已读记录，红点整体重新亮起
function XRaceEventRecordModel:ClearEventRecordReadState()
    --只清已读数据块键，不动该模块存档中的其他数据
    self:_SaveReadStateMap({})
end

--endregion 红点本地记录

return XRaceEventRecordModel

--region 本地数据结构

---@class XRaceEventRecordGroup 单场比赛的事件记录分组；客户端按RaceId归拢并缝上etcd开赛时间，服务端不下发该结构
---@field RaceId number 比赛Id
---@field StartTimeLong number|nil 开赛时间戳，取自etcd轮次配置；etcd未下发时为空
---@field Records XRaceEventRecord[] 该场比赛的记录，按Id升序

--endregion 本地数据结构
