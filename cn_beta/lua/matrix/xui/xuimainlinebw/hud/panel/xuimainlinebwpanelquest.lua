local XUiGridMainLineBWQuestItem = require("XUi/XUiMainLineBW/Hud/Grid/XUiGridMainLineBWQuestItem")
local XMainLineBWQuestActionContainer = require("XUi/XUiMainLineBW/Hud/Action/XMainLineBWQuestActionContainer")
local XMainLineBWQuestOperation = require("XUi/XUiMainLineBW/Hud/Operation/XMainLineBWQuestOperation")

--HUD行为类型(表现层枚举，定义于Action层；此前引用任务模块的ActionType在重构后已不存在)
local ActionType = XMainLineBWQuestActionContainer.ActionType

---@class XUiMainLineBWPanelQuest : XUiNode
---@field Parent XUiMainLineBWHud
---@field _OperateBehavior XMainLineBWQuestOperation
---@field _ActionContainer XMainLineBWQuestActionContainer
---@field _GridObjectiveList table<number, XUiGridMainLineBWQuestItem>
---@field CanvasGroup UnityEngine.CanvasGroup
local XUiMainLineBWPanelQuest = XClass(XUiNode, "XUiMainLineBWPanelQuest")

function XUiMainLineBWPanelQuest:OnStart()
    self:InitUi()
    self:InitCb()
    self:AddEventListener()
end

function XUiMainLineBWPanelQuest:OnEnable()
    self:AfterPauseRefresh()
end

function XUiMainLineBWPanelQuest:OnDisable()
    self._PopupCount = 0
    self._ActionContainer:Pause()
end

function XUiMainLineBWPanelQuest:OnDestroy()
    self:RemoveEventListener()
end

function XUiMainLineBWPanelQuest:InitUi()
    self._GridObjectiveList = {}
    
    self._PopupCount = 0

    self.BtnTrack.gameObject:SetActiveEx(false)
    self.BtnGo.gameObject:SetActiveEx(false)
    self.BtnTrack:SetNameByGroup(0, XMVCA.XBigWorldService:GetText("StartTrackText"))
    
    self.PanelQuest.gameObject:SetActiveEx(true)
    self.GridQuest.gameObject:SetActiveEx(false)
    
    self:HideAll()
    self._OperateBehavior = XMainLineBWQuestOperation.New(self)

    self._OnActionFinishListener = function()
        if not self._OperateBehavior then
            return
        end
        self:Dequeue()
    end
    self.CanvasGroup = self.Transform:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
    self._StepChangeKey = nil
    self._StepChangeValue = {}
    self._ActionContainer = XMainLineBWQuestActionContainer.New(self._OnActionFinishListener)
end

function XUiMainLineBWPanelQuest:InitCb()
    XUiHelper.RegisterClickEvent(self, self.PanelTitle, self.OnQuestClick)
    self._OnStepValueChangeListener = function(data)
        self:OnStepValueChange(data)
    end
    
    self._OnTrackFinishListener = function()
        self:SetBtnTrackActive(false)
    end
    
    self.BtnTrack:AddEventListener(handler(self, self.OnBtnTrackClick))
    self.BtnGo:AddEventListener(handler(self, self.OnBtnGoClick))
end

function XUiMainLineBWPanelQuest:AddEventListener()
    local eventId = XMVCA.XBigWorldService.DlcEventId
    
    XEventManager.AddEventListener(eventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.Enqueue, self)
    XEventManager.AddEventListener(eventId.EVENT_MAP_PIN_ADD, self.AfterMapPinAdd, self)
    XEventManager.AddEventListener(eventId.EVENT_FIGHT_LEVEL_BEGIN_UPDATE, self.AfterTempShowRefresh, self)
end

function XUiMainLineBWPanelQuest:RemoveEventListener()
    local eventId = XMVCA.XBigWorldService.DlcEventId

    XEventManager.RemoveEventListener(eventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.Enqueue, self)
    XEventManager.RemoveEventListener(eventId.EVENT_MAP_PIN_ADD, self.AfterMapPinAdd, self)
    XEventManager.RemoveEventListener(eventId.EVENT_FIGHT_LEVEL_BEGIN_UPDATE, self.AfterTempShowRefresh, self)
end

--- 事件入口。快照制：事件携带 XBWQuestViewData 数据快照(所有权随入队移交给队列)
---@param viewData XBWQuestViewData
function XUiMainLineBWPanelQuest:Enqueue(operate, viewData, objectiveId)
    if operate == XMVCA.XBigWorldQuest.QuestOpType.PopupBegin then
        self._PopupCount = self._PopupCount + 1
    elseif operate == XMVCA.XBigWorldQuest.QuestOpType.PopupEnd then
        self._PopupCount = self._PopupCount - 1
    else
        self._OperateBehavior:Enqueue(operate, viewData, objectiveId)
    end
    self:Dequeue()
end

function XUiMainLineBWPanelQuest:Dequeue()
    if not self:CheckDequeue() then 
        return
    end
    if self._ActionContainer:IsRunning() then
        return
    end

    if self._OperateBehavior:IsEmpty() then
        return
    end
    
    local res, _ = self._OperateBehavior:Dequeue()
    -- 出栈失败，重新出
    if not res then
        return self:Dequeue()
    end
end

function XUiMainLineBWPanelQuest:CheckDequeue()
    if self._PopupCount > 0 then
        return false
    end
    if not self.GameObject.activeInHierarchy then
        return false
    end
    return true
end

function XUiMainLineBWPanelQuest:RefreshQuest(bTreeClassification, hostId, ignoreBtn)
    if hostId and hostId > 0 then
        self.PanelTitle.gameObject:SetActiveEx(true)
        local viewData = XMVCA.XBigWorldQuest:GetBTViewData(bTreeClassification, hostId)
        local title
        if viewData then
            title = viewData:GetTitle()
        else
            title = XMVCA.XBigWorldQuest:GetBTreeName(bTreeClassification, hostId)
        end
        self.TxtTitle.text = title
        local sprite = XMVCA.XBigWorldQuest:GetBTreeIcon(bTreeClassification, hostId)
        if not string.IsNilOrEmpty(sprite) then
            self.ImgTitle:SetSprite(sprite)
        end
    else
        self.PanelTitle.gameObject:SetActiveEx(false)
    end
    if not ignoreBtn then
        self:RefreshBtnGo(bTreeClassification, hostId)
    end
    self._DisplayQuestId = hostId
end

function XUiMainLineBWPanelQuest:RefreshStep(stepId, stepTitle, isSpecialStepTitle)
    if string.IsNilOrEmpty(stepTitle) then
        self.TxtStep.gameObject:SetActiveEx(false)
        self.PanelPoint.gameObject:SetActiveEx(false)
    else
        self.TxtStep.gameObject:SetActiveEx(not isSpecialStepTitle)
        self.PanelPoint.gameObject:SetActiveEx(isSpecialStepTitle)
        if isSpecialStepTitle then
            self.TxtPoint.text = stepTitle
        else
            self.TxtStep.text = stepTitle
        end
    end
end

--- 刷新任务目标
---@param objective XBWQuestNodeViewData
function XUiMainLineBWPanelQuest:RefreshObjective(objective, index)
    if not objective or not XTool.IsNumberValid(objective:GetNodeId()) then
        return
    end
    if index <= 0 then
        return
    end
    local grid = self._GridObjectiveList[index]
    if not grid then
        local ui = index == 1 and self.GridQuest or XUiHelper.Instantiate(self.GridQuest, self.GridQuest.transform.parent)
        grid = XUiGridMainLineBWQuestItem.New(ui, self)
        self._GridObjectiveList[index] = grid
    end
    grid:Update(objective, index)
    grid:Open()
end

--- 刷新任务目标
---@param id number
function XUiMainLineBWPanelQuest:GetGridObjectiveIndex(id)
    for index, grid in pairs(self._GridObjectiveList) do
        if grid:GetObjectiveId() == id and grid:IsNodeShow() then
            return index
        end
    end
    return -1
end

-- 隐藏所有任务目标
function XUiMainLineBWPanelQuest:HideAllObjective()
    for _, grid in pairs(self._GridObjectiveList) do
        grid:Close()
    end
end

function XUiMainLineBWPanelQuest:PlayObjectiveAnimation(id, isFade, isEnable, isFinish)
    for _, grid in pairs(self._GridObjectiveList) do
        if grid:GetObjectiveId() == id and grid:IsNodeShow() then
            if isEnable then
                grid:PlayYellowFlash()
            elseif isFinish then
                grid:PlayGreenFlash()
            elseif isFade then
                grid:PlayFade()
            end
            return
        end
    end
end

function XUiMainLineBWPanelQuest:SetBtnTrackActive(value)
    if XTool.UObjIsNil(self.BtnTrack) then
        return
    end
    self.BtnTrack.gameObject:SetActiveEx(value)
end

function XUiMainLineBWPanelQuest:SetBtnGoActive(value)
    if XTool.UObjIsNil(self.BtnGo) then
        return
    end
    self.BtnGo.gameObject:SetActiveEx(value)
end

function XUiMainLineBWPanelQuest:RefreshBtnGo(bTreeClassification, hostId)
    if not hostId or hostId <= 0 then
        self:SetBtnGoActive(false)
        return
    end
    if bTreeClassification ~= XMVCA.XBigWorldQuest.BTreeClassification.Quest then
        self:SetBtnGoActive(false)
        return
    end
    
    --是否为临时追踪类型
    local isTempTrack = XMVCA.XBigWorldQuest:IsTempTrack(bTreeClassification, hostId)
    --是否为追踪任务
    local isTrackQuest = hostId == XMVCA.XBigWorldQuest:GetTrackQuestId()
    --任务是否完成
    local isFinish = XMVCA.XBigWorldQuest:CheckQuestFinish(hostId)
    --恢复前跳转按钮不可用(nil调用会报错，先行判空保护)
    local agency = XMVCA.XBigWorldQuest
    if (not isFinish or (agency:IsInviteQuest(hostId))) and not isTempTrack and isTrackQuest then
        local skipTxt
        skipTxt = agency:GetQuestSkipToText(agency:GetQuestSkipInfo(hostId))
        if not string.IsNilOrEmpty(skipTxt) then
            self.BtnGo:SetNameByGroup(0, skipTxt)
            self:SetBtnGoActive(true)
        else
            self:SetBtnGoActive(false)
        end
    else
        self:SetBtnGoActive(false)
    end
end

function XUiMainLineBWPanelQuest:HideAll()
    self:RefreshQuest(XMVCA.XBigWorldQuest.BTreeClassification.Quest, 0)
    self:RefreshStep(0, nil, false)
    self:HideAllObjective()
    self:SetBtnTrackActive(false)
    self:SetBtnGoActive(false)
end

function XUiMainLineBWPanelQuest:RefreshAll()
    local trackId = XMVCA.XBigWorldQuest:GetTrackQuestId()
    if not trackId or trackId <= 0 then
        self:HideAll()
        return
    end
    self:AfterTempShowRefresh()
end

function XUiMainLineBWPanelQuest:AfterMapPinAdd()
    --如果队列里还有内容，则以任务的数据为权威
    if not self._OperateBehavior:IsEmpty() then
        return
    end
    self:AfterTempShowRefresh()
end

function XUiMainLineBWPanelQuest:AfterTempShowRefresh()
    local agency = XMVCA.XBigWorldQuest
    local trackId = agency:GetTrackQuestId()
    local bTreeClassification = agency:GetTrackBTreeClassification()
    if trackId > 0 then
        --仅仅刷新界面即可
        if self.CanvasGroup.alpha > 0 and self._DisplayQuestId == trackId then
            self:RefreshQuest(bTreeClassification, trackId)
        else
            --主动拉取当前状态快照，入队后所有权随队列回池；缓存未建立(全量未下发)时不刷新
            local viewData = agency:SpawnCurrentQuestViewData(bTreeClassification, trackId)
            if viewData then
                self:Enqueue(agency.QuestOpType.QuestTrack, viewData)
            end
        end
    else
        --取消追踪不需要数据内容，传空壳快照(hostId=0)保持所有权约定统一
        local viewData = agency:SpawnQuestViewData(bTreeClassification, 0)
        self:Enqueue(agency.QuestOpType.QuestUnTrack, viewData)
    end
end

function XUiMainLineBWPanelQuest:AfterPauseRefresh()
    if not self:CheckDequeue() then
        return
    end
    self._ActionContainer:Resume()

    if not self._ActionContainer:IsRunning() then
        if self._OperateBehavior:IsEmpty() then
            self:RefreshAll()
        else
            self:Dequeue()
        end
    end
end

--- 任务步骤值变化回调
function XUiMainLineBWPanelQuest:OnStepValueChange(data)
    if not data or string.IsNilOrEmpty(data.Key) then
        return
    end
    if self._StepChangeKey ~= data.Key then
        return
    end
    local value = data.Value or 0
    self._StepChangeValue[#self._StepChangeValue + 1] = value
    self:TryStartScoreTimer()
end

function XUiMainLineBWPanelQuest:RefreshScore(oldValue, newValue)
    local changeValue = newValue - oldValue

    if changeValue > 0 then
        self.TxtPointNumberAdd.text = string.format("+%d", changeValue)
        self.TxtPointNumberAdd.gameObject:SetActiveEx(true)
        self.TxtPointNumberMinus.gameObject:SetActiveEx(false)
        self:PlayAnimation("TxtPointNumberAdd")
    elseif changeValue < 0 then
        self.TxtPointNumberMinus.text = changeValue
        self.TxtPointNumberMinus.gameObject:SetActiveEx(true)
        self.TxtPointNumberAdd.gameObject:SetActiveEx(false)
        self:PlayAnimation("TxtPointNumberMinus")
    else
        self.TxtPointNumberAdd.gameObject:SetActiveEx(false)
        self.TxtPointNumberMinus.gameObject:SetActiveEx(false)
    end

    self.TxtPointNumber.text = newValue
end

function XUiMainLineBWPanelQuest:TryStartScoreTimer()
    if XScheduleManagerPro.HasSchedule(XUiMainLineBWPanelQuest._OnRefreshScoreScheduleCb, self) then
        return
    end
    XScheduleManagerPro.ScheduleForever(XUiMainLineBWPanelQuest._OnRefreshScoreScheduleCb, self, 50)
end

function XUiMainLineBWPanelQuest:StopScoreTimer()
    XScheduleManagerPro.UnSchedule(XUiMainLineBWPanelQuest._OnRefreshScoreScheduleCb, self)
end

function XUiMainLineBWPanelQuest:_OnRefreshScoreScheduleCb()
    if #self._StepChangeValue <= 0 then
        self:StopScoreTimer()
        return
    end
    local value = table.remove(self._StepChangeValue, 1)
    self:RefreshScore(self._StepLastValue, value)
    self._StepLastValue = value
end

function XUiMainLineBWPanelQuest:AddStepValueChangeListener(questId, key)
    if not questId or questId <= 0 or string.IsNilOrEmpty(key) then
        return
    end
    if self._StepChangeKey == key then
        return
    end

    self._StepChangeKey = key
    self._StepLastValue = 0
    self.TxtPointNumber.text = 0
    self.TxtPointNumberAdd.gameObject:SetActiveEx(false)
    self.TxtPointNumberMinus.gameObject:SetActiveEx(false)
    XMVCA.XBigWorldQuest:AddQuestValueChangeListener(questId, key, self._OnStepValueChangeListener)
end

function XUiMainLineBWPanelQuest:RemoveStepValueChangeListener(questId)
    if not questId or questId <= 0 or string.IsNilOrEmpty(self._StepChangeKey) then
        return
    end
    XMVCA.XBigWorldQuest:RemoveQuestValueChangeListener(questId, self._StepChangeKey, self._OnStepValueChangeListener)
    self._StepChangeKey = nil
    for i = #self._StepChangeValue, 1, -1 do
        table.remove(self._StepChangeValue, i)
    end
    self._StepLastValue = 0
    self.TxtPointNumberAdd.gameObject:SetActiveEx(false)
    self.TxtPointNumberMinus.gameObject:SetActiveEx(false)
end

--region 按钮点击事件
function XUiMainLineBWPanelQuest:OnBtnTrackClick()
    if not self._DisplayQuestId or self._DisplayQuestId <= 0 then
        return
    end
    if not self.BtnTrack.gameObject.activeInHierarchy then
        return
    end
    local bTreeClassification = XMVCA.XBigWorldQuest:GetBTreeClassificationByHostId(self._DisplayQuestId)
    if bTreeClassification ~= XMVCA.XBigWorldQuest.BTreeClassification.Quest then
        return
    end
    --尚未恢复(Model侧已有实现)，恢复前跳过状态拦截
    local agency = XMVCA.XBigWorldQuest
    if agency:CheckNormalQuestFinish(self._DisplayQuestId) then
        return
    end
    if agency:CheckInviteQuestNotInProgress(self._DisplayQuestId) then
        return
    end
    self._OperateBehavior:Clear()
    self._ActionContainer:Clear()
    agency:TrackQuest(bTreeClassification, self._DisplayQuestId, self._OnTrackFinishListener)
end

function XUiMainLineBWPanelQuest:OnBtnGoClick()
    if not self._DisplayQuestId or self._DisplayQuestId <= 0 then
        return
    end
    if XMVCA.XBigWorldFunction:CheckFunctionShield(XMVCA.XBigWorldFunction.FunctionType.Task) then
        return
    end
    if not XMVCA.XBigWorldUI:IsQueueEmpty() then
        return
    end
    if XMVCA.XBigWorldCommon:HasAnySequentialJob() then
        return
    end
    local agency = XMVCA.XBigWorldQuest
    local bTreeClassification = agency:GetBTreeClassificationByHostId(self._DisplayQuestId)
    if bTreeClassification ~= agency.BTreeClassification.Quest then
        return
    end
    agency:TrySkipToByFightSkipInfo(agency:GetQuestSkipInfo(self._DisplayQuestId))
end

-- 需求：HUD 任务框点击不再打开任务详情面板；标题条与目标条目两条入口都从此处收口
function XUiMainLineBWPanelQuest:OnQuestClick()
    return
end
--endregion

function XUiMainLineBWPanelQuest:StartAction()
    self._ActionContainer:Begin()
end

function XUiMainLineBWPanelQuest:InsertAnimationAction(animName)
    local transform = self[animName]
    if not transform then
        transform = self.Transform:FindTransform(animName)
        self[animName] = transform
    end
    if not transform then
        XLog.Error("XUiMainLineBWPanelQuest:InsertAnimationAction - Animation not found: " .. animName)
        return
    end
    local action = self._ActionContainer:RetainAction(ActionType.PlayAnimation, transform)
    self._ActionContainer:InsertAction(action)
end

function XUiMainLineBWPanelQuest:InsertDelayAction(delay)
    if not delay or delay <= 0 then
        return
    end
    local action = self._ActionContainer:RetainAction(ActionType.Timer, delay)
    self._ActionContainer:InsertAction(action)
end

function XUiMainLineBWPanelQuest:InsertFuncAction(func, caller, ...)
    local action = self._ActionContainer:RetainAction(ActionType.Func, func, caller, ...)
    self._ActionContainer:InsertAction(action)
end

function XUiMainLineBWPanelQuest:InsertObjectiveAnimation(id, isFade, isEnable, isFinish)
    local action
    for _, grid in pairs(self._GridObjectiveList) do
        if grid:GetObjectiveId() == id and grid:IsNodeShow() then
            if isEnable then
                action = grid:CreateYellowFlash()
            elseif isFinish then
                action = grid:CreateGreenFlash()
            elseif isFade then
                action = grid:CreateFade()
            end
            break
        end
    end
    if action then
        self._ActionContainer:InsertAction(action)
    end
end

function XUiMainLineBWPanelQuest:CreateObjectiveAnimation(transform)
    if not transform then
        XLog.Error("XUiMainLineBWPanelQuest:CreateObjectiveAnimation - Transform is nil.")
        return nil
    end
    return self._ActionContainer:RetainAction(ActionType.PlayAnimation, transform)
end

function XUiMainLineBWPanelQuest:InsertTempShow(delay)
    self:SetBtnTrackActive(true)
    self:InsertDelayAction(delay)
    self:InsertFuncAction(self.SetBtnTrackActive, self, false)
    self:InsertFuncAction(self.AfterTempShowRefresh, self)
end

function XUiMainLineBWPanelQuest:IsDisplay()
    return self.CanvasGroup.alpha > 0
end


return XUiMainLineBWPanelQuest