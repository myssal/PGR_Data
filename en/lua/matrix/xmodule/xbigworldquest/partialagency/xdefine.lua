---@type XBigWorldQuestAgency
local XBigWorldQuestAgency = XClassPartial("XBigWorldQuestAgency")

local XBWQuestViewData = require("XModule/XBigWorldQuest/Data/XBWQuestViewData")
local XBWQuestNodeViewData = require("XModule/XBigWorldQuest/Data/XBWQuestNodeViewData")
local XBWTrackData = require("XModule/XBigWorldQuest/Data/XBWTrackData")

---@type StatusSyncFight.LevelManager.BehaviorTree.XBtRuntimeQuery
local BTRuntimeQuery = CS.StatusSyncFight.LevelManager.BehaviorTree.XBtRuntimeQuery

--任务系统注册的条件检查Id(条件表 XTableCondition)
local ConditionId = {
    QuestFinish = 10101001, --任务完成
    StepFinish = 10101002, --任务步骤完成
    ObjectiveFinish = 10101003, --任务目标完成
    QuestInProgressOrReady = 10101005, --任务进行中或已激活
    InviteResultFinish = 10101007, --邀约结局达成数量
}

local QuestShieldState = {
    BackToNormal = 0, --进入正常状态
    IntoInstance = 1, --进入副本状态
}

local QuestViewShield = {
    --领取时屏蔽
    ShieldWhenReceive = 1,
    --完成时屏蔽
    ShieldWhenFinish = 2,
}

local QuestViewShieldTypeList = {
    [0] = 0,
    [1] = QuestViewShield.ShieldWhenReceive,
    [2] = QuestViewShield.ShieldWhenFinish,
    [3] = QuestViewShield.ShieldWhenReceive | QuestViewShield.ShieldWhenFinish
}

local PopViewClassification = {
    None = 0, --不开弹窗
    Eden = 1, --伊甸任务
    Guidance = 2, --引航任务
    HeartWhisper = 3, --心语任务
    Invitation = 4, --邀约任务
    Chronicle = 5, --漫纪任务
    WindWhisper = 6, --风闻任务
}

local PopViewUIName = {
    [PopViewClassification.Eden] = "UiBigWorldTaskObtainDrama", --伊甸任务
    [PopViewClassification.Guidance] = "UiBigWorldTaskObtainDramaPilotage", --引航任务
    [PopViewClassification.HeartWhisper] = "UiBigWorldTaskObtainDramaHeart", --心语任务
    [PopViewClassification.Invitation] = "UiBigWorldTaskObtainInvitation", --邀约任务
    [PopViewClassification.Chronicle] = "UiBigWorldTaskObtainDramaWander", --漫纪任务
    [PopViewClassification.WindWhisper] = "UiBigWorldTaskObtain", --风闻任务
}

function XBigWorldQuestAgency:InitDefine()
    self.PatternKeyToValue = {
        Current = 0,
        Max = 0,
    }
    self._ReplaceProgressHandler = function(key)
        local v = self.PatternKeyToValue[key]
        return v and tostring(v) or key
    end
    self._NodesStateCache = {}
    self._TreePool = {}
    self._TreeNodePool = {}
    self._TrackDataPool = {}
    self:InitQuestRed()
    self:InitEnum()
    XMVCA.XBigWorldUI:AddFightUiCb("UiBigWorldTaskMain", handler(self, self.OpenQuestMainByFight), handler(self, self.CloseQuestMain))
end

function XBigWorldQuestAgency:ReleaseDefine()
    self._QuestRedDict = false
    self._DefaultTrackIds = false
    self.PatternKeyToValue = false
    self._ReplaceProgressHandler = false
    self._NodesStateCache = false
    self._TreePool = false
    self._TreeNodePool = false
    self._TrackDataPool = false
end

---@return XBWQuestViewData
function XBigWorldQuestAgency:SpawnQuestViewData(bTreeClassification, hostId)
    local count = #self._TreePool
    if count > 0 then
        ---@type XBWQuestViewData
        local data = table.remove(self._TreePool, count)
        data:Init(bTreeClassification, hostId)
        return data
    else
        return XBWQuestViewData.New(bTreeClassification, hostId)
    end
end

---@param viewData XBWQuestViewData
function XBigWorldQuestAgency:DespawnQuestViewData(viewData)
    if not viewData then
        return
    end
    viewData:Reset()
    table.insert(self._TreePool, viewData)
end

---@param parent XBWQuestViewData
---@return XBWQuestNodeViewData
function XBigWorldQuestAgency:SpawnQuestNodeViewData(nodeId, parent)
    local count = #self._TreeNodePool
    if count > 0 then
        ---@type XBWQuestNodeViewData
        local data = table.remove(self._TreeNodePool, count)
        data:Init(nodeId, parent)
        return data
    else
        return XBWQuestNodeViewData.New(nodeId, parent)
    end
end

---@param viewData XBWQuestNodeViewData
function XBigWorldQuestAgency:DespawnNodeQuestViewData(viewData)
    if not viewData then
        return
    end
    viewData:Reset()
    table.insert(self._TreeNodePool, viewData)
end

--- 克隆一份展示数据快照(从对象池Spawn，含子节点)
---@param source XBWQuestViewData
---@return XBWQuestViewData
function XBigWorldQuestAgency:CloneQuestViewData(source)
    if not source then
        return
    end
    local copy = self:SpawnQuestViewData(source:GetBTreeClassification(), source:GetHostId())
    copy:CopyFrom(source)
    return copy
end

--- 主动获取"当前状态"的展示数据快照(HUD主动刷新/TaskContent详情/TaskGroup位置文本共用)。
--- 返回的是缓存的克隆，所有权归调用方：入队则随队列回池，自行使用后需DespawnQuestViewData
---@param bTreeClassification number BTreeClassification
---@param hostId number
---@return XBWQuestViewData|nil 缓存未建立(未进战斗/该宿主无展示数据)时返回nil
function XBigWorldQuestAgency:SpawnCurrentQuestViewData(bTreeClassification, hostId)
    local current = self._Model:GetDisplayViewData(bTreeClassification, hostId)
    if not current then
        return
    end
    return self:CloneQuestViewData(current)
end

---@return XBWTrackData
function XBigWorldQuestAgency:SpawnTrackData(bTreeClassification, hostId)
    local count = #self._TrackDataPool
    ---@type XBWTrackData
    local data
    if count > 0 then
        data = table.remove(self._TrackDataPool, count)
    else
        data = XBWTrackData.New()
    end
    data:Init(hostId, bTreeClassification)
    return data
end

---@param trackData XBWTrackData
function XBigWorldQuestAgency:DespawnTrackData(trackData)
    if not trackData then
        return
    end
    trackData:Reset()
    table.insert(self._TrackDataPool, trackData)
end

--region Lua Call CSharp

function XBigWorldQuestAgency:GetQuestState(questId)
    local success, state = BTRuntimeQuery.GetQuestStateForLua(questId)
    if not success then
        return self.QuestState.InActive
    end
    return state
end

function XBigWorldQuestAgency:GetBTNodeState(bTreeClassification, hostId, nodeId)
    local success, state = BTRuntimeQuery.GetNodeStateForLua(bTreeClassification, hostId, nodeId)
    if not success then
        return self.BTNodeState.InActive
    end
    return state
end

function XBigWorldQuestAgency:GetBTNodesState(bTreeClassification, hostId, nodeIds)
    table.clear(self._NodesStateCache)
    BTRuntimeQuery.GetNodeStateBatchForLua(bTreeClassification, hostId, nodeIds, self._NodesStateCache)
    return self._NodesStateCache
end

function XBigWorldQuestAgency:CheckQuestFinish(questId)
    if not questId or questId <= 0 then
        return false
    end
    local state = self:GetQuestState(questId)
    return state == XMVCA.XBigWorldQuest.QuestState.Finished
end

function XBigWorldQuestAgency:CheckNormalQuestFinish(questId)
    if not questId or questId <= 0 then
        return false
    end
    return XMVCA.XBigWorldQuest:GetQuestCategory(questId) == XMVCA.XBigWorldQuest.QuestCategory.NormalQuest and self:CheckQuestFinish(questId)
end

function XBigWorldQuestAgency:CheckQuestInProgress(questId)
    if not questId or questId <= 0 then
        return false
    end
    local state = self:GetQuestState(questId)
    return state == XMVCA.XBigWorldQuest.QuestState.InProgress
end

function XBigWorldQuestAgency:CheckQuestReady(questId)
    if not questId or questId <= 0 then
        return false
    end
    local state = self:GetQuestState(questId)
    return state == XMVCA.XBigWorldQuest.QuestState.Ready
end

function XBigWorldQuestAgency:CheckInviteQuestNotInProgress(questId)
    if not questId or questId <= 0 then
        return false
    end
    if not self:IsInviteQuest(questId) then
        return false
    end
    return self:GetQuestState(questId) ~= self.QuestState.InProgress
end

function XBigWorldQuestAgency:CheckQuestNodeFinish(questId, nodeId)
    local state = self:GetBTNodeState(self.BTreeClassification.Quest, questId, nodeId)
    return state == self.BTNodeState.FinishedSuccess
end

function XBigWorldQuestAgency:IsBTNodeRunning(bTreeClassification, hostId, nodeId)
    local state = self:GetBTNodeState(bTreeClassification, hostId, nodeId)
    return state == self.BTNodeState.Running
end

--endregion

--region Condition

function XBigWorldQuestAgency:InitConditionCheck()
    local func = XMVCA.XBigWorldService.RegisterConditionFunc
    local agency = XMVCA.XBigWorldService

    func(agency, ConditionId.QuestFinish, handler(self, self.ConditionCheckQuestFinish))
    func(agency, ConditionId.QuestInProgressOrReady, handler(self, self.ConditionCheckQuestInProgressAndReady))
    func(agency, ConditionId.StepFinish, handler(self, self.ConditionCheckStepFinish))
    func(agency, ConditionId.ObjectiveFinish, handler(self, self.ConditionCheckObjectiveFinish))
    func(agency, ConditionId.InviteResultFinish, handler(self, self.ConditionCheckInviteResultFinish))
end

function XBigWorldQuestAgency:ReleaseConditionCheck()
    if not XMVCA:IsRegisterAgency(ModuleId.XBigWorldService) then
        return
    end

    local func = XMVCA.XBigWorldService.UnRegisterConditionFunc
    local agency = XMVCA.XBigWorldService

    func(agency, ConditionId.QuestFinish)
    func(agency, ConditionId.QuestInProgressOrReady)
    func(agency, ConditionId.StepFinish)
    func(agency, ConditionId.ObjectiveFinish)
    func(agency, ConditionId.InviteResultFinish)
end

--- 检查任务是否完成
---@param template XTableCondition
---@return boolean, string
function XBigWorldQuestAgency:ConditionCheckQuestFinish(template)
    local params = template.Params
    local questId = params[1]
    return self:CheckQuestFinish(questId), template.Desc
end

--- 检查任务是否进行中或已激活
---@param template XTableCondition
---@return boolean, string
function XBigWorldQuestAgency:ConditionCheckQuestInProgressAndReady(template)
    local params = template.Params
    local questId = params[1]
    local isSuccess = self:CheckQuestInProgress(questId) or self:CheckQuestReady(questId)

    return isSuccess, template.Desc
end

--- 检查任务步骤是否完成
---@param template XTableCondition
---@return boolean, string
function XBigWorldQuestAgency:ConditionCheckStepFinish(template)
    local params = template.Params
    local questId, stepId = params[1], params[2]
    return self:CheckQuestNodeFinish(questId, stepId), template.Desc
end

--- 检查任务目标是否完成
---@param template XTableCondition
---@return boolean, string
function XBigWorldQuestAgency:ConditionCheckObjectiveFinish(template)
    local params = template.Params
    local questId, objectiveId = params[1], params[2]
    if not questId or questId <= 0 then
        XLog.Warning(string.format("此Condition目标配置了无效QuestId, conditionId = %s", template.Id))
        return false, template.Desc
    end
    return self:CheckQuestNodeFinish(questId, objectiveId), template.Desc
end

--- 检查邀约结局达成数量
---@param template XTableCondition
---@return boolean, string
function XBigWorldQuestAgency:ConditionCheckInviteResultFinish(template)
    local count = template.Params[1]
    local index = 2
    local sum = 0
    while true do
        local resultId = template.Params[index]
        if not resultId or resultId <= 0 then
            break
        end
        if self:CheckInviteResultFinish(resultId) then
            sum = sum + 1
        end
        index = index + 1
    end

    return sum >= count, template.Desc
end

--endregion

--region Function Shield

function XBigWorldQuestAgency:InitShield()
    XMVCA.XBigWorldFunction:RegisterFunctionControllerByMethod(XMVCA.XBigWorldFunction.FunctionType.Task, self,
            self.OnChangeControlState)
end

function XBigWorldQuestAgency:ReleaseShield()
    XMVCA.XBigWorldFunction:RemoveFunctionControllerByMethod(XMVCA.XBigWorldFunction.FunctionType.Task, self,
            self.OnChangeControlState)
end

---@param controlData XBWFunctionControlData
function XBigWorldQuestAgency:OnChangeControlState(controlData)
    local state = controlData:GetArgByIndex(1)
    if not state then
        XLog.Error("屏蔽任务失败，参数异常!")
        return
    end
    if state == QuestShieldState.BackToNormal then
        --返回正常状态
        self._IsSkipToMainShield = false
    elseif state == QuestShieldState.IntoInstance then
        --进入副本，任务的表现
        self._IsSkipToMainShield = true
    end
end

function XBigWorldQuestAgency:IsSkipToMainShield()
    return self._IsSkipToMainShield
end

--endregion Function Shield

--region RedPoint

function XBigWorldQuestAgency:InitQuestRed()
    if self._QuestRedDict then
        return
    end
    local key = self._Model:GetCookieKey("NEW_QUEST_UNDERTAKEN")
    local dict
    local data = XSaveTool.GetData(key)
    if data then
        dict = data
    else
        dict = {}
    end

    self._QuestRedDict = dict
end

function XBigWorldQuestAgency:SaveQuestRed()
    if not self._QuestRedDict then
        return
    end
    local key = self._Model:GetCookieKey("NEW_QUEST_UNDERTAKEN")
    XSaveTool.SaveData(key, self._QuestRedDict)
end

function XBigWorldQuestAgency:CheckQuestRed()
    local typeIds = self:GetQuestTypeIds()
    for _, typeId in pairs(typeIds) do
        if self:CheckQuestRedWithQuestType(typeId) then
            return true
        end
    end
    if self:CheckAllInviteRedPoint() then
        return true
    end
    return false
end

function XBigWorldQuestAgency:CheckQuestRedWithQuestType(typeId)
    local dict = self._Model:GetDisplayViewByBTreeClassification(self.BTreeClassification.Quest)
    if not dict then
        return false
    end
    local isCheckAll = typeId == self.QuestClassification.All or not typeId
    for questId, _ in pairs(dict) do
        if (isCheckAll or self:GetQuestType(questId) == typeId) and self:GetGroupIdByQuestId(questId, true) > 0 then
            if self:CheckQuestRedWithQuestId(questId) then
                return true
            end
        end
    end
    return false
end

function XBigWorldQuestAgency:CheckQuestRedWithQuestId(questId)
    if not questId or questId <= 0 then
        return false
    end
    if self:IsLevelInstQuest(questId) then
        return false
    end
    local viewData = self:GetQuestViewData(questId)
    if not viewData then
        return false
    end
    return not self._QuestRedDict[questId]
end

function XBigWorldQuestAgency:MarkQuestRedPoint(questId)
    if not questId or questId <= 0 then
        return
    end
    if self._QuestRedDict[questId] then
        return
    end
    self._QuestRedDict[questId] = true
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_QUEST_RED_POINT_REFRESH)
end

function XBigWorldQuestAgency:RemoveQuestRedPoint(questId)
    if not questId or questId <= 0 then
        return
    end
    if not self._QuestRedDict[questId] then
        return
    end
    self._QuestRedDict[questId] = nil
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_QUEST_RED_POINT_REFRESH)
end

function XBigWorldQuestAgency:CheckAllInviteRedPoint()
    local questIds = self:GetInviteIds()
    for _, questId in pairs(questIds) do
        if self:CheckInviteRedPoint(questId) then
            return true
        end
    end
    return false
end

function XBigWorldQuestAgency:CheckInviteRedPoint(questId)
    if self:CheckInviteFinish(questId) and not self:CheckInviteRewardReceived(questId) then
        return true
    end

    return false
end

--endregion RedPoint

function XBigWorldQuestAgency:InitEnum()
    self.QuestClassification = {
        All = 0, --全部任务
        HeartWhisper = 1, --心语任务
        Chronicle = 2, --漫纪任务
        WindWhisper = 3, --风闻任务
        Eden = 4, --伊甸任务
        Invitation = 5, --邀约任务
        Guidance = 6, --引航任务
    }

    self.BTreeClassification = {
        Quest = 0, --任务行为树
        LevelPlay = 1, --关卡玩法行为树
    }

    self.BTreeCompositeClassification = {
        Sequence = CS.StatusSyncFight.LevelManager.BehaviorTree.EBtNodeType.Sequence, --顺序节点
        Parallel = CS.StatusSyncFight.LevelManager.BehaviorTree.EBtNodeType.Parallel, --并行节点
    }

    self.QuestDeliverClassification = {
        Normal = 1, --普通交付
        Manual = 2, --手动交付
    }

    self.QuestCategory = {
        NormalQuest = CS.EDlcQuestCategory.NormalQuest:GetHashCode(), -- 普通任务
        InstLevelStoryQuest = CS.EDlcQuestCategory.InstLevelStoryQuest:GetHashCode(), --剧情副本任务
        InstLevelPlayQuest = CS.EDlcQuestCategory.InstLevelPlayQuest:GetHashCode(), --玩法副本任务
        InviteQuest = CS.EDlcQuestCategory.InviteQuest:GetHashCode(), --好感度邀约任务(可重复完成、无完成奖励)
    }

    self.QuestOpType = {
        --弹窗展示
        PopupBegin = 1,
        --弹窗关闭
        PopupEnd = 2,
        --任务领取
        QuestReceive = 3,
        --任务追踪
        QuestTrack = 4,
        --任务取消追踪
        QuestUnTrack = 5,
        --任务完成
        QuestFinish = 6,
        --步骤激活
        StepActive = 7,
        --步骤完成
        StepFinish = 8,
        --步骤刷新
        StepRefresh = 9,
        --流程激活
        ObjectiveActive = 10,
        --流程完成
        ObjectiveFinish = 11,
        --刷新流程
        ObjectiveRefresh = 12,
    }

    self.BTreeState = {
        InActive = 0, --未激活
        Running = 1, --运行中
        Suspended = 2, --挂起
        Rollback = 3, --回滚中
        Finished = 4, --已完成
    }

    self.BTNodeState = {
        InActive = 0,
        Running = 1,
        FinishingSuccess = 2,
        FinishingFailure = 3,
        FinishedSuccess = 4,
        FinishedFailure = 5,
    }

    self.QuestState = {
        InActive = 0, --不活跃/未激活
        Ready = 1, --已激活未接取
        InProgress = 2, --进行中
        Finished = 3, --已经完成
    }

    self.EQuestSkipToByFightState = {
        None = 0,
        NotExistMessage = 1, -- 不存在目标短信
        ExistMessage = 2, -- 存在目标短信
        SameAreaGroup = 3, -- 当前位置与目标位置在相同区域
        DifferentAreaGroupSameLevel = 4, -- 当前位置同关卡不同区域
        DifferentLevel = 5, -- 与追踪目标不同关卡
        NotExistPin = 6, -- 不存在图钉
        NotExistMap = 7, -- 不存在地图
        LevelInValid = 8, -- 场景无效
    }

    self.InviteQuestType = {
        Normal = 1, --正常邀约任务
        Single2Multi = 2,  --单邀约选项解锁多结局
    }

    self.QuestItemType = {
        NormalItem = 1,
        SpineItem = 2,
        PhotoItem = 3,
        TextItem = 4,
    }
end

--region UI Operate

function XBigWorldQuestAgency:CloseQuestMain()
    XMVCA.XBigWorldUI:Close("UiBigWorldTaskMain")
end

function XBigWorldQuestAgency:OpenQuestMainByFight(data)
    self:OpenQuestMain(nil, nil)
end

function XBigWorldQuestAgency:OpenQuestMain(index, questId)
    if self:IsSkipToMainShield() then
        return
    end
    XMVCA.XBigWorldUI:PopToAndOpen("UiBigWorldTaskMain", index, questId)
end

function XBigWorldQuestAgency:OpenQuestMainByType(questType)
    local index = 1
    if questType then
        for idx, typeId in pairs(self:GetQuestTypeIds()) do
            if typeId == questType then
                --因为主界面会有全部，所以需要 + 1
                index = idx + 1
            end
        end
    end
    self:OpenQuestMain(index)
end

---@param data table @{ TipId: int }
function XBigWorldQuestAgency:OnOpenMainlineSkipTip(data)
    if not data then
        return
    end

    local tipId = data.TipId
    local template = self:GetMainLineTipTemplate(tipId)
    local conditionId = template and template.Condition
    if template and XTool.IsNumberValid(conditionId) and conditionId > 0 then
        local passed = XMVCA.XBigWorldService:CheckCondition(conditionId)
        if not passed then
            self:SendMainlineSkipTipOpNotify(false)
            return
        end
    end
    XMVCA.XBigWorldUI:OpenWithFightSequence("UiBigWorldPopupTaskInterception", false, tipId)
end

function XBigWorldQuestAgency:CheckPopViewOpenWhenQuestReceive(questId)
    local template = self:GetQuestTemplate(questId)
    if not template then
        return false
    end
    local value = QuestViewShieldTypeList[template.ShieldPopViewType]
    return (value & QuestViewShield.ShieldWhenReceive) ~= 0
end

function XBigWorldQuestAgency:CheckPopViewOpenWhenQuestFinish(questId)
    local template = self:GetQuestTemplate(questId)
    if not template then
        return false
    end
    local value = QuestViewShieldTypeList[template.ShieldPopViewType]
    return (value & QuestViewShield.ShieldWhenFinish) ~= 0
end

function XBigWorldQuestAgency:GetPopupTaskObtainUiName(questId, isFinish)
    local template = self:GetQuestTemplate(questId)
    if not template then
        return
    end
    local isShield = false
    if isFinish then
        isShield = self:CheckPopViewOpenWhenQuestFinish(questId)
    else
        isShield = self:CheckPopViewOpenWhenQuestReceive(questId)
    end
    local typeTemplate = self:GetQuestTypeTemplate(template.Type)
    local popView = typeTemplate and typeTemplate.PopType or PopViewClassification.None
    if isShield or popView == PopViewClassification.None then
        return
    end

    local uiName = PopViewUIName[popView]
    if string.IsNilOrEmpty(uiName) then
        XLog.Error(string.format("任务:%s, 弹窗类型:%s, 不存在对应弹窗类型", questId, popView))
        return
    end
    return uiName
end

function XBigWorldQuestAgency:PopupTaskObtain(questId, isFinish, isManual)
    if self:IsManualPopQuest(questId) ~= isManual then
        return
    end
    
    local uiName = self:GetPopupTaskObtainUiName(questId, isFinish)
    if string.IsNilOrEmpty(uiName) then
        return
    end
    --锁住打脸
    XMVCA.XBigWorldFunction:FreezeFunctionEvent()
    XMVCA.XBigWorldUI:OpenWithFightSequence(uiName, false, questId, isFinish)
end

--endregion UI Operate

function XBigWorldQuestAgency:IsQuestItem(id)
    if not XTool.IsNumberValid(id) then
        return false
    end

    return XArrangeConfigs.GetType(id) == XArrangeConfigs.Types.QuestItem
end

function XBigWorldQuestAgency:SendMainlineSkipTipOpNotify(isSkip)
    XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_MAINLINE_SKIP_TIP_OP_NOTIFY, { IsSkip = isSkip })
end

---@param template XTableMainLineTip
---@return boolean canSkip
---@return string tips
function XBigWorldQuestAgency:CheckMainlineSkipTip(template)
    if not template then
        return false
    end
    local skipId = template.SkipFunction
    if not XTool.IsNumberValid(skipId) or skipId <= 0 then
        return false
    end
    local isUnlock = XMVCA.XBigWorldSkipFunction:CheckUnlock(skipId)
    if not isUnlock then
        return false
    end
    local params = XMVCA.XBigWorldSkipFunction:GetSkipParamsBySkipId(skipId)
    local chapterId = params and tonumber(params[1]) or 0
    if XTool.IsNumberValid(chapterId) then
        local canOpen, tips = XMVCA.XMainLine2:CheckCanOpenChapter(chapterId)
        if not canOpen then
            return false, tips
        end
    end
    return true
end