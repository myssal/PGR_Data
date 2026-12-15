---@class XQuestOperation HUD追踪操作队列：入队即数据快照(XBWQuestViewData)，按序重放动画。
---所有权约定：viewData 一经传入 Enqueue 即归队列所有(无论入队成败)，由队列在消费/丢弃时 Despawn 回池；
---事件派发方只负责 Spawn+填充，不得复用已入队的实例
---@field _View XUiBigWorldPanelQuest
local XQuestOperation = XClass(nil, "XQuestOperation")

local tableRemove = table.remove

local Pattern = "{(.-)}"
local SplitPattern = "^(.-){.-}(.-)$"

function XQuestOperation:Ctor(view)
    self._View = view
    ---队列元素: { Operate, ViewData(XBWQuestViewData快照), NodeId(本次变更的目标,无则0), IsTempShow }
    self._Queue = {}
    self._OpPool = {}
    self._OperateBehavior = {}
    self._OperateChecker = {}

    self:InitChecker()
    self:InitBehavior()
end

--region 操作记录池

---@return XBWQuestOp
function XQuestOperation:AcquireOp(operate, viewData, nodeId, isTempShow)
    local op = tableRemove(self._OpPool)
    if not op then
        op = {}
    end
    op.Operate = operate
    op.ViewData = viewData
    op.NodeId = nodeId or 0
    op.IsTempShow = isTempShow or false
    return op
end

--- 释放操作记录：快照随之归还 Agency 对象池
---@param op XBWQuestOp
function XQuestOperation:ReleaseOp(op)
    if not op then
        return
    end
    if op.ViewData then
        XMVCA.XBigWorldQuest:DespawnQuestViewData(op.ViewData)
        op.ViewData = false
    end
    self._OpPool[#self._OpPool + 1] = op
end

--endregion

--region 队列操作

--- 入队。viewData 为事件时刻的数据快照(必带，UnTrack等无内容操作传空壳快照即可)
---@param operate number QuestOpType
---@param viewData XBWQuestViewData 事件时刻的展示数据快照
---@param nodeId number|nil 本次变更的目标节点Id(目标类操作必带)
function XQuestOperation:Enqueue(operate, viewData, nodeId)
    local checker = self._OperateChecker[operate]
    if not checker then
        XLog.Error("XQuestOperation:Enqueue - No checker for operate: " .. tostring(operate))
        if viewData then
            XMVCA.XBigWorldQuest:DespawnQuestViewData(viewData)
        end
        return
    end
    if not viewData then
        XLog.Error("XQuestOperation:Enqueue - viewData is nil, operate: " .. tostring(operate))
        return
    end

    --入队前置过滤(追踪匹配/临时展示/跳过演出等)
    local pass, isTempShow = checker(operate, viewData, nodeId)
    if not pass then
        XMVCA.XBigWorldQuest:DespawnQuestViewData(viewData)
        return
    end

    local op = self:AcquireOp(operate, viewData, nodeId, isTempShow)
    if not self:CheckOp(op) then
        self:ReleaseOp(op)
        return
    end
    self._Queue[#self._Queue + 1] = op
end

function XQuestOperation:Dequeue()
    self:ReleaseRunning()
    --没有数据
    if self:IsEmpty() then
        return true
    end
    ---@type XBWQuestOp
    local op = tableRemove(self._Queue, 1)
    if not op then
        XLog.Error("XQuestOperation:Dequeue - No op to dequeue")
        return false
    end
    local hostId = op.ViewData:GetHostId()
    --副本任务与关卡状态不匹配的操作丢弃(仅任务宿主有副本语义)
    local isInstLevel = XMVCA.XBigWorldGamePlay:IsInstLevel()
    local isTempTrack = XMVCA.XBigWorldQuest:IsTempTrack(op.ViewData:GetBTreeClassification(), hostId)
    if isTempTrack ~= isInstLevel then
        ----这两种状态需要先把事件给移除掉
        --if op.Operate == XMVCA.XBigWorldQuest.QuestOpType.QuestUnTrack
        --        or op.Operate == XMVCA.XBigWorldQuest.QuestOpType.QuestFinish then
        --    self._View:RemoveStepValueChangeListener(hostId)
        --end
        self:ReleaseOp(op)
        return false
    end
    local behavior = self._OperateBehavior[op.Operate]
    if not behavior then
        XLog.Error("XQuestOperation:Dequeue - No behavior for operate: " .. tostring(op.Operate))
        self:ReleaseOp(op)
        return false
    end
    self._RunningOp = op
    return true, behavior(op)
end

--- 入队检查：同操作+同变更目标+快照数据等价(XBWQuestViewData:Equal)判重——
--- 同一目标不同进度的快照不等价，两条按序重放；
--- 取消追踪会抵消队列中未消费的同宿主追踪操作
function XQuestOperation:CheckOp(op)
    local isUnTrack = op.Operate == XMVCA.XBigWorldQuest.QuestOpType.QuestUnTrack
    for i = #self._Queue, 1, -1 do
        local queued = self._Queue[i]
        --完全相同的操作已存在
        if queued.Operate == op.Operate
                and queued.NodeId == op.NodeId
                and queued.ViewData:Equal(op.ViewData) then
            return false
        end

        --如果是取消追踪操作，且队列中存在同宿主的追踪操作，则移除追踪操作
        if isUnTrack
                and queued.Operate == XMVCA.XBigWorldQuest.QuestOpType.QuestTrack
                and queued.ViewData:GetHostId() == op.ViewData:GetHostId()
                and queued.ViewData:GetBTreeClassification() == op.ViewData:GetBTreeClassification() then
            tableRemove(self._Queue, i)
            self:ReleaseOp(queued)
            return false
        end
    end
    return true
end

function XQuestOperation:IsEmpty()
    return #self._Queue <= 0
end

function XQuestOperation:ReleaseRunning()
    if self._RunningOp then
        self:ReleaseOp(self._RunningOp)
        self._RunningOp = nil
    end
end

function XQuestOperation:Clear()
    for i = #self._Queue, 1, -1 do
        self:ReleaseOp(tableRemove(self._Queue, i))
    end
    self:ReleaseRunning()
end

--endregion

--region 通用

function XQuestOperation:GetTrackQuestId()
    return XMVCA.XBigWorldQuest:GetTrackQuestId()
end

--- 任务是否进行中(或已激活)
function XQuestOperation:IsQuestInProgress(questId)
    if not XTool.IsNumberValid(questId) then
        return false
    end
    local agency = XMVCA.XBigWorldQuest
    return agency:CheckQuestInProgress(questId) or agency:CheckQuestReady(questId)
end

--- 解析步骤标题：提取"{key}"型特殊分数占位
function XQuestOperation:ParseStepTitle(title)
    local key
    --if not string.IsNilOrEmpty(title) then
    --    key = string.match(title, Pattern)
    --    if not string.IsNilOrEmpty(key) then
    --        local before, after = string.match(title, SplitPattern)
    --        if not string.IsNilOrEmpty(before) then
    --            title = before
    --        elseif not string.IsNilOrEmpty(after) then
    --            title = after
    --        end
    --    end
    --end
    return title, key
end

--endregion

--region 入队前置过滤(checker返回: 是否通过, 是否临时展示)

function XQuestOperation:InitChecker()
    local operate = XMVCA.XBigWorldQuest.QuestOpType

    self:AddChecker(operate.QuestReceive, self.CheckQuestReceive)
    self:AddChecker(operate.QuestTrack, self.CheckQuestTrack)
    self:AddChecker(operate.QuestUnTrack, self.CheckAlwaysPass)
    self:AddChecker(operate.QuestFinish, self.CheckTrackedOnly)
    self:AddChecker(operate.StepActive, self.CheckStepActive)
    self:AddChecker(operate.StepFinish, self.CheckStepFinish)
    self:AddChecker(operate.StepRefresh, self.CheckStepRefresh)
    self:AddChecker(operate.ObjectiveActive, self.CheckObjectiveActive)
    self:AddChecker(operate.ObjectiveFinish, self.CheckObjectiveFinish)
    self:AddChecker(operate.ObjectiveRefresh, self.CheckObjectiveRefresh)
end

function XQuestOperation:AddChecker(operate, func)
    if not operate or not func then
        return
    end
    self._OperateChecker[operate] = handler(self, func)
end

function XQuestOperation:CheckAlwaysPass()
    return true, false
end

--- 检查任务领取
---@param viewData XBWQuestViewData
function XQuestOperation:CheckQuestReceive(operate, viewData)
    local hostId = viewData:GetHostId()
    local pass, isTempShow = self:CheckTempShowPass(viewData:GetBTreeClassification(), hostId)
    return pass, isTempShow
end

--- 仅追踪中的任务
---@param viewData XBWQuestViewData
function XQuestOperation:CheckTrackedOnly(operate, viewData)
    return self:GetTrackQuestId() == viewData:GetHostId(), false
end

---@param viewData XBWQuestViewData
function XQuestOperation:CheckQuestTrack(operate, viewData)
    local hostId = viewData:GetHostId()
    if self:GetTrackQuestId() ~= hostId then
        return false
    end
    if viewData:IsQuest() then
        return self:IsQuestInProgress(hostId), false
    end
    return true, false
end

--- 非追踪任务若配置了首次状态条演出则临时展示；已追踪或正在请求追踪的任务走 QuestTrack 流程，不触发临时展示
function XQuestOperation:CheckTempShowPass(bTreeClassification, hostId)
    if not XTool.IsNumberValid(hostId) then
        return false, false
    end
    if self:GetTrackQuestId() == hostId or XMVCA.XBigWorldQuest:IsPendingTrackQuest(hostId) then
        return false, false
    end
    if bTreeClassification == XMVCA.XBigWorldQuest.BTreeClassification.Quest then
        local isTempTrack = XMVCA.XBigWorldQuest:IsTempTrack(bTreeClassification, hostId)
        if XMVCA.XBigWorldQuest:IsFirstStatusBarPlay(hostId) and not isTempTrack then
            return true, true
        end
    end
    return false, false
end

---@param viewData XBWQuestViewData
function XQuestOperation:CheckStepActive(operate, viewData, stepId)
    local hostId = viewData:GetHostId()
    if self:GetTrackQuestId() ~= hostId then
        return false
    end
    --C#对所有组合节点(并行/串行容器、无文本步骤)都会推送IsStep，且先推送UI_SHOW_INFO再推送状态变更，
    --因此快照的组合节点即当前展示步骤，非展示步骤的激活直接过滤
    if viewData:GetCompositeId() == 0 then
        return true
    end
    if stepId ~= viewData:GetCompositeId() then
        return false
    end
    if viewData:IsQuest() then
        return self:IsQuestInProgress(hostId), false
    end
    return XMVCA.XBigWorldQuest:IsBTNodeRunning(viewData:GetBTreeClassification(), hostId, stepId), false
end

---@param viewData XBWQuestViewData
function XQuestOperation:CheckStepFinish(operate, viewData, stepId)
    local hostId = viewData:GetHostId()
    if self:GetTrackQuestId() ~= hostId then
        return false
    end
    if viewData:IsQuest() then
        return self:IsQuestInProgress(hostId), false
    end
    return true, false
end

---@param viewData XBWQuestViewData
function XQuestOperation:CheckStepRefresh(operate, viewData, stepId)
    local hostId = viewData:GetHostId()
    if self:GetTrackQuestId() ~= hostId then
        return false
    end
    if viewData:GetCompositeId() == 0 then
        return true
    end
    if stepId ~= viewData:GetCompositeId() then
        return false
    end
    if string.IsNilOrEmpty(viewData:GetCompositeText()) then
        return false
    end
    if viewData:IsQuest() then
        return self:IsQuestInProgress(hostId), false
    end
    return true, false
end

---@param viewData XBWQuestViewData
function XQuestOperation:CheckObjectiveActive(operate, viewData, objectiveId)
    local hostId = viewData:GetHostId()
    if not XTool.IsNumberValid(objectiveId) or not XTool.IsNumberValid(hostId) then
        return false
    end
    if self:GetTrackQuestId() ~= hostId then
        return false
    end
    local child = viewData:GetChild(objectiveId)
    if not child or string.IsNilOrEmpty(child:GetTitle()) then
        return false
    end
    if viewData:IsQuest() then
        return self:IsQuestInProgress(hostId), false
    end
    return XMVCA.XBigWorldQuest:IsBTNodeRunning(viewData:GetBTreeClassification(), hostId, objectiveId), false
end

---@param viewData XBWQuestViewData
function XQuestOperation:CheckObjectiveFinish(operate, viewData, objectiveId)
    local hostId = viewData:GetHostId()
    if not XTool.IsNumberValid(objectiveId) or not XTool.IsNumberValid(hostId) then
        return false
    end
    if self:GetTrackQuestId() ~= hostId then
        return false
    end
    
    --跳过演出的目标不入队
    if XMVCA.XBigWorldQuest:GetQuestNodeSkipUiRefreshEffect(viewData:GetBTreeClassification(), hostId, objectiveId) then
        return false
    end
    local child = viewData:GetChild(objectiveId)
    if not child or string.IsNilOrEmpty(child:GetTitle()) then
        return false
    end
    return true, false
end

---@param viewData XBWQuestViewData
function XQuestOperation:CheckObjectiveRefresh(operate, viewData, objectiveId)
    local hostId = viewData:GetHostId()
    if not XTool.IsNumberValid(objectiveId) or not XTool.IsNumberValid(hostId) then
        return false
    end
    local child = viewData:GetChild(objectiveId)
    if not child or string.IsNilOrEmpty(child:GetTitle()) then
        return false
    end
    return self:GetTrackQuestId() == hostId, false
end

--endregion

--region 行为操作

function XQuestOperation:InitBehavior()
    local operate = XMVCA.XBigWorldQuest.QuestOpType

    self:AddBehavior(operate.QuestReceive, self.DoQuestReceive)
    self:AddBehavior(operate.QuestTrack, self.DoQuestTrack)
    self:AddBehavior(operate.QuestUnTrack, self.DoQuestUnTrack)
    self:AddBehavior(operate.QuestFinish, self.DoQuestFinish)
    self:AddBehavior(operate.StepActive, self.DoStepActive)
    self:AddBehavior(operate.StepFinish, self.DoStepFinish)
    self:AddBehavior(operate.StepRefresh, self.DoStepRefresh)
    self:AddBehavior(operate.ObjectiveActive, self.DoObjectiveActive)
    self:AddBehavior(operate.ObjectiveFinish, self.DoObjectiveFinish)
    self:AddBehavior(operate.ObjectiveRefresh, self.DoObjectiveRefresh)
end

function XQuestOperation:AddBehavior(operate, behavior)
    if not operate or not behavior then
        return
    end
    self._OperateBehavior[operate] = handler(self, behavior)
end

--- 刷新步骤标题(含特殊分数占位处理)
---@param viewData XBWQuestViewData
function XQuestOperation:DoRefreshStep(hostId, viewData, stepId)
    local title = viewData:GetCompositeText()
    local valueDelta = viewData:GetStepValueDelta()
    self._View:RefreshStep(viewData:GetCompositeId(), title, valueDelta and valueDelta ~= 0)
    return title
end

--- 全量刷新目标列表
---@param viewData XBWQuestViewData
function XQuestOperation:DoRefreshChildren(viewData)
    self._View:HideAllObjective()
    local children = viewData:GetDisplayChildren()
    if XTool.IsTableEmpty(children) then
        return
    end
    local index = 1
    for i = 1, #children do
        local child = children[i]
        if not string.IsNilOrEmpty(child:GetTitle()) then
            self._View:RefreshObjective(child, index)
            index = index + 1
        end
    end
end

--- 刷新目标节点
---@param viewData XBWQuestViewData
function XQuestOperation:DoRefreshTargetObjective(viewData, nodeId)
    local children = viewData:GetDisplayChildren()
    if XTool.IsTableEmpty(children) then
        return
    end
    local index = 0
    for i = 1, #children do
        local child = children[i]
        if not string.IsNilOrEmpty(child:GetTitle()) then
            index = index + 1
            if child:GetNodeId() == nodeId then
                self._View:RefreshObjective(child, index)
                return
            end
        end
    end
end

--- 任务领取
---@param op XBWQuestOp
--------------------------
function XQuestOperation:DoQuestReceive(op)
    local hostId = op.ViewData:GetHostId()
    -- 入队后(如弹窗或上一任务取消追踪回包期间)该任务可能已被默认追踪或进入追踪请求，跳过临时展示并继续消费队列
    if not op.IsTempShow
            or self:GetTrackQuestId() == hostId
            or XMVCA.XBigWorldQuest:IsPendingTrackQuest(hostId) then
        self._View:StartAction()
        return
    end
    self:DoObjectiveActive(op)
end

--- 任务追踪
---@param op XBWQuestOp
function XQuestOperation:DoQuestTrack(op)
    local viewData = op.ViewData
    local hostId = viewData:GetHostId()
    self._View:RefreshQuest(viewData:GetBTreeClassification() , hostId)
    self:DoRefreshStep(hostId, viewData, op.NodeId)
    self:DoRefreshChildren(viewData)
    self._View:InsertAnimationAction("TaskEnable")

    self._View:StartAction()
end

--- 任务取消追踪
---@param op XBWQuestOp
function XQuestOperation:DoQuestUnTrack(op)
    --self._View:RemoveStepValueChangeListener(op.ViewData:GetHostId())
    self._View:InsertAnimationAction("TaskDisable")
    self._View:InsertFuncAction(self._View.HideAll, self._View)
    self._View:StartAction()
end

--- 任务完成
---@param op XBWQuestOp
function XQuestOperation:DoQuestFinish(op)
    --self._View:RemoveStepValueChangeListener(op.ViewData:GetHostId())
    self._View:InsertAnimationAction("TaskDisable")
    self._View:InsertFuncAction(self._View.HideAll, self._View)
    self._View:StartAction()
end

--- 步骤激活
---@param op XBWQuestOp
function XQuestOperation:DoStepActive(op)
    local viewData = op.ViewData
    local hostId = viewData:GetHostId()
    --无展示步骤(树中无任何带文本的组合节点)：只清掉残留标题，不动目标格子，
    --避免并行分支中嵌套的无文本容器激活时把其他分支运行中的目标隐藏
    if viewData:GetCompositeId() == 0 then
        self:DoRefreshStep(hostId, viewData, op.NodeId)
        self._View:StartAction()
        return
    end
    local title = self:DoRefreshStep(hostId, viewData, op.NodeId)
    self._View:HideAllObjective()
    
    --有文本才播放动画
    if not string.IsNilOrEmpty(title) then
        self._View:InsertAnimationAction("StepStart")
    end

    self._View:StartAction()
end

--- 步骤完成
--- C#先推UIShowInfo再推状态变更，且已完成节点不参与展示计算，快照的组合节点已是下一步骤；
--- 因此以HUD当前显示的步骤判断：完成的正是显示中的有标题步骤才播放完成动画
---@param op XBWQuestOp
function XQuestOperation:DoStepFinish(op)
    if self._View:IsDisplayStep(op.ViewData:GetHostId(), op.NodeId) then
        self._View:InsertAnimationAction("StepFinish")
    end
    self._View:HideAllObjective()

    self._View:StartAction()
end

--- 步骤刷新
---@param op XBWQuestOp
function XQuestOperation:DoStepRefresh(op)
    local viewData = op.ViewData
    local hostId = viewData:GetHostId()
    self:DoRefreshStep(hostId, viewData, op.NodeId)
    self._View:OnStepValueChange(viewData:GetStepValueDelta())

    self._View:StartAction()
end

--- 目标激活
---@param op XBWQuestOp
function XQuestOperation:DoObjectiveActive(op)
    local viewData = op.ViewData
    local hostId = viewData:GetHostId()
    self._View:RefreshQuest(viewData:GetBTreeClassification(), hostId)
    if op.IsTempShow then
        self._View:InsertAnimationAction("TaskEnable")
        local title = self:DoRefreshStep(hostId, viewData, op.NodeId)
        --有文本才播放动画
        if not string.IsNilOrEmpty(title) then
            self._View:InsertAnimationAction("StepStart")
        end
    end
    --由于数据更新时机，可能会出现先刷新目标激活再追踪任务
    if not self._View:IsDisplay() then
        self._View:InsertAnimationAction("TaskEnable")
    end
    local skipEffect = XMVCA.XBigWorldQuest:GetQuestNodeSkipUiRefreshEffect(viewData:GetBTreeClassification(), hostId, op.NodeId)
    if viewData:IsParallelStep() then
        self:DoRefreshTargetObjective(viewData, op.NodeId)
        if not skipEffect then
            self._View:PlayObjectiveAnimation(op.NodeId, false, true, false)
        end
    else
        self:DoRefreshChildren(viewData)
        if not skipEffect then
            self._View:InsertObjectiveAnimation(op.NodeId, false, true, false)
        end
    end
    --只有当前追踪的任务不是需要临时显示的任务才会显示
    if op.IsTempShow and self:GetTrackQuestId() ~= hostId and not XMVCA.XBigWorldQuest:IsPendingTrackQuest(hostId) then
        self._View:InsertTempShow(3000)
    end
    self._View:StartAction()
end

--- 目标完成
---@param op XBWQuestOp
function XQuestOperation:DoObjectiveFinish(op)
    local viewData = op.ViewData
    local hostId = viewData:GetHostId()
    self._View:RefreshQuest(viewData:GetBTreeClassification(), hostId, true)
    --串行任务，目标完成则隐藏跳转按钮
    if viewData:IsSequenceStep() then
        self._View:RefreshBtnGo(viewData:GetBTreeClassification(), 0)
    else --并行时
        self._View:RefreshBtnGo(viewData:GetBTreeClassification(), hostId)
    end
    --刷新完成目标所在格子(快照中已不存在的目标保持原格子只播完成动画)
    local child = viewData:GetChild(op.NodeId)
    if child then
        self._View:RefreshObjective(child, self._View:GetGridObjectiveIndex(op.NodeId))
    end
    self._View:InsertObjectiveAnimation(op.NodeId, false, false, true)

    self._View:StartAction()
end

--- 刷新目标(进度变化)
---@param op XBWQuestOp
function XQuestOperation:DoObjectiveRefresh(op)
    local viewData = op.ViewData
    self._View:RefreshQuest(viewData:GetBTreeClassification(), viewData:GetHostId())
    local child = viewData:GetChild(op.NodeId)
    if child then
        self._View:RefreshObjective(child, self._View:GetGridObjectiveIndex(op.NodeId))
    end

    self._View:StartAction()
end

--endregion

return XQuestOperation

---@class XBWQuestOp
---@field Operate number
---@field ViewData XBWQuestViewData
---@field NodeId number
---@field IsTempShow bool
