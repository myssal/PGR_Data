local XUiGridBWQuestItem = require("XUi/XUiBigWorld/XHud/Grid/XUiGridBWQuestItem")
local XQuestActionContainer = require("XUi/XUiBigWorld/XHud/Action/XQuestActionContainer")
local XQuestOperation = require("XUi/XUiBigWorld/XHud/Operation/XQuestOperation")

--HUD行为类型(表现层枚举，定义于Action层；此前引用任务模块的ActionType在重构后已不存在)
local ActionType = XQuestActionContainer.ActionType

---@class XUiBigWorldPanelQuest : XUiNode
---@field Parent XUiBigWorldHud|XUiMainLineBWHud
---@field _OperateBehavior XQuestOperation
---@field _ActionContainer XQuestActionContainer
---@field _GridObjectiveList table<number, XUiGridBWQuestItem>
---@field CanvasGroup UnityEngine.CanvasGroup
local XUiBigWorldPanelQuest = XClass(XUiNode, "XUiBigWorldPanelQuest")

function XUiBigWorldPanelQuest:OnStart()
    self:InitUi()
    self:InitCb()
    self:AddEventListener()
end

function XUiBigWorldPanelQuest:OnEnable()
    self:AfterPauseRefresh()
end

function XUiBigWorldPanelQuest:OnDisable()
    self._PopupCount = 0
    self._ActionContainer:Pause()
end

function XUiBigWorldPanelQuest:OnDestroy()
    self:RemoveEventListener()
end

function XUiBigWorldPanelQuest:InitUi()
    self._GridObjectiveList = {}
    
    self._PopupCount = 0

    self.BtnTrack.gameObject:SetActiveEx(false)
    self.BtnGo.gameObject:SetActiveEx(false)
    self.BtnTrack:SetNameByGroup(0, XMVCA.XBigWorldService:GetText("StartTrackText"))
    
    self.PanelQuest.gameObject:SetActiveEx(true)
    self.GridQuest.gameObject:SetActiveEx(false)
    
    self:HideAll()
    self._OperateBehavior = XQuestOperation.New(self)

    self._OnActionFinishListener = function()
        if not self._OperateBehavior then
            return
        end
        self:Dequeue()
    end
    self.CanvasGroup = self.Transform:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
    self._StepChangeValue = {}
    self._ActionContainer = XQuestActionContainer.New(self._OnActionFinishListener)
end

function XUiBigWorldPanelQuest:InitCb()
    XUiHelper.RegisterClickEvent(self, self.PanelTitle, self.OnQuestClick)
    
    self._OnTrackFinishListener = function()
        self:SetBtnTrackActive(false)
    end
    self._OnTrackFailListener = function()
        if not self:IsValid() then
            return
        end
        -- 等待回包期间已有新队列/演出接管时，不再覆写面板
        if not self._OperateBehavior:IsEmpty() or self._ActionContainer:IsRunning() then
            return
        end
        self:AfterTempShowRefresh()
    end
    
    self.BtnTrack:AddEventListener(handler(self, self.OnBtnTrackClick))
    self.BtnGo:AddEventListener(handler(self, self.OnBtnGoClick))
end

function XUiBigWorldPanelQuest:AddEventListener()
    local eventId = XMVCA.XBigWorldService.DlcEventId
    
    XEventManager.AddEventListener(eventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.Enqueue, self)
    XEventManager.AddEventListener(eventId.EVENT_MAP_PIN_ADD, self.AfterMapPinAdd, self)
    XEventManager.AddEventListener(eventId.EVENT_FIGHT_LEVEL_BEGIN_UPDATE, self.AfterTempShowRefresh, self)
end

function XUiBigWorldPanelQuest:RemoveEventListener()
    local eventId = XMVCA.XBigWorldService.DlcEventId

    XEventManager.RemoveEventListener(eventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.Enqueue, self)
    XEventManager.RemoveEventListener(eventId.EVENT_MAP_PIN_ADD, self.AfterMapPinAdd, self)
    XEventManager.RemoveEventListener(eventId.EVENT_FIGHT_LEVEL_BEGIN_UPDATE, self.AfterTempShowRefresh, self)
end

--- 事件入口。快照制：事件携带 XBWQuestViewData 数据快照(所有权随入队移交给队列)
---@param viewData XBWQuestViewData
function XUiBigWorldPanelQuest:Enqueue(operate, viewData, objectiveId)
    if operate == XMVCA.XBigWorldQuest.QuestOpType.PopupBegin then
        self._PopupCount = self._PopupCount + 1
    elseif operate == XMVCA.XBigWorldQuest.QuestOpType.PopupEnd then
        self._PopupCount = self._PopupCount - 1
    else
        self._OperateBehavior:Enqueue(operate, viewData, objectiveId)
    end
    self:Dequeue()
end

function XUiBigWorldPanelQuest:Dequeue()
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

function XUiBigWorldPanelQuest:CheckDequeue()
    if self._PopupCount > 0 then
        return false
    end
    if not self.GameObject.activeInHierarchy then
        return false
    end
    return true
end

function XUiBigWorldPanelQuest:RefreshQuest(bTreeClassification, hostId, ignoreBtn)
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

function XUiBigWorldPanelQuest:RefreshStep(stepId, stepTitle, isSpecialStepTitle)
    --记录当前显示标题的步骤，无标题视为未显示步骤
    self._DisplayStepId = string.IsNilOrEmpty(stepTitle) and 0 or (stepId or 0)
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

--- 是否正在显示该宿主的该步骤标题
function XUiBigWorldPanelQuest:IsDisplayStep(hostId, stepId)
    if not XTool.IsNumberValid(stepId) then
        return false
    end
    return self._DisplayQuestId == hostId and self._DisplayStepId == stepId
end

--- 刷新任务目标
---@param objective XBWQuestNodeViewData
function XUiBigWorldPanelQuest:RefreshObjective(objective, index)
    if not objective or not XTool.IsNumberValid(objective:GetNodeId()) then
        return
    end
    if index <= 0 then
        return
    end
    local grid = self._GridObjectiveList[index]
    if not grid then
        local ui = index == 1 and self.GridQuest or XUiHelper.Instantiate(self.GridQuest, self.GridQuest.transform.parent)
        grid = XUiGridBWQuestItem.New(ui, self)
        self._GridObjectiveList[index] = grid
    end
    grid:Update(objective, index)
    grid:Open()
end

--- 刷新任务目标
---@param id number
function XUiBigWorldPanelQuest:GetGridObjectiveIndex(id)
    for index, grid in pairs(self._GridObjectiveList) do
        if grid:GetObjectiveId() == id and grid:IsNodeShow() then
            return index
        end
    end
    return -1
end

-- 隐藏所有任务目标
function XUiBigWorldPanelQuest:HideAllObjective()
    for _, grid in pairs(self._GridObjectiveList) do
        grid:Close()
    end
end

function XUiBigWorldPanelQuest:PlayObjectiveAnimation(id, isFade, isEnable, isFinish)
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

function XUiBigWorldPanelQuest:SetBtnTrackActive(value)
    if XTool.UObjIsNil(self.BtnTrack) then
        return
    end
    self.BtnTrack.gameObject:SetActiveEx(value)
    -- 临时追踪的"开始追踪"与已追踪的"前往"互斥，避免两个按钮同时显示
    if value then
        self:SetBtnGoActive(false)
    end
end

function XUiBigWorldPanelQuest:SetBtnGoActive(value)
    if XTool.UObjIsNil(self.BtnGo) then
        return
    end
    self.BtnGo.gameObject:SetActiveEx(value)
    -- 临时追踪的"开始追踪"与已追踪的"前往"互斥，避免两个按钮同时显示
    if value then
        self:SetBtnTrackActive(false)
    end
end

function XUiBigWorldPanelQuest:RefreshBtnGo(bTreeClassification, hostId)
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
    --展示的是当前追踪任务时，即使无跳转按钮也不应残留临时追踪的"开始追踪"按钮
    if isTrackQuest then
        self:SetBtnTrackActive(false)
    end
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

function XUiBigWorldPanelQuest:HideAll()
    self:RefreshQuest(XMVCA.XBigWorldQuest.BTreeClassification.Quest, 0)
    self:RefreshStep(0, nil, false)
    self:HideAllObjective()
    self:SetBtnTrackActive(false)
    self:SetBtnGoActive(false)
end

function XUiBigWorldPanelQuest:RefreshAll()
    local trackId = XMVCA.XBigWorldQuest:GetTrackQuestId()
    if not trackId or trackId <= 0 then
        self:HideAll()
        return
    end
    self:AfterTempShowRefresh()
end

function XUiBigWorldPanelQuest:AfterMapPinAdd()
    --如果队列里还有内容，则以任务的数据为权威
    if not self._OperateBehavior:IsEmpty() then
        return
    end
    self:AfterTempShowRefresh()
end

function XUiBigWorldPanelQuest:AfterTempShowRefresh()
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

function XUiBigWorldPanelQuest:AfterPauseRefresh()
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

function XUiBigWorldPanelQuest:OnStepValueChange(value)
    if not value or value == 0 then
        return
    end
    self._StepChangeValue[#self._StepChangeValue + 1] = value
    self:TryStartScoreTimer()
end

function XUiBigWorldPanelQuest:RefreshScore(changeValue)
    self.TxtPointNumber.gameObject:SetActiveEx(true)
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

    self.TxtPointNumber.enabled = false
end

function XUiBigWorldPanelQuest:TryStartScoreTimer()
    if XScheduleManagerPro.HasSchedule(XUiBigWorldPanelQuest._OnRefreshScoreScheduleCb, self) then
        return
    end
    XScheduleManagerPro.ScheduleForever(XUiBigWorldPanelQuest._OnRefreshScoreScheduleCb, self, 50)
end

function XUiBigWorldPanelQuest:StopScoreTimer()
    XScheduleManagerPro.UnSchedule(XUiBigWorldPanelQuest._OnRefreshScoreScheduleCb, self)
end

function XUiBigWorldPanelQuest:_OnRefreshScoreScheduleCb()
    if #self._StepChangeValue <= 0 then
        self:StopScoreTimer()
        return
    end
    local value = table.remove(self._StepChangeValue, 1)
    self:RefreshScore(value)
end

--region 按钮点击事件
function XUiBigWorldPanelQuest:OnBtnTrackClick()
    if not self._DisplayQuestId or self._DisplayQuestId <= 0 then
        return
    end
    if not self.BtnTrack.gameObject.activeInHierarchy then
        return
    end
    local agency = XMVCA.XBigWorldQuest
    local bTreeClassification = agency:GetBTreeClassificationByHostId(self._DisplayQuestId)
    if bTreeClassification ~= agency.BTreeClassification.Quest then
        return
    end
    --尚未恢复(Model侧已有实现)，恢复前跳过状态拦截
    if agency:CheckNormalQuestFinish(self._DisplayQuestId) then
        return
    end
    if agency:CheckInviteQuestNotInProgress(self._DisplayQuestId) then
        return
    end
    --追踪玩法/副本任务期间不允许切换普通/邀约任务追踪，避免提前Clear清掉临时展示的恢复定时
    local curTrackId = agency:GetTrackQuestId()
    local curBTreeClassification = agency:GetTrackBTreeClassification()
    if curTrackId and curTrackId > 0 and agency:IsTempTrack(curBTreeClassification, curTrackId) then
        return
    end
    self._OperateBehavior:Clear()
    self._ActionContainer:Clear()
    self:SetBtnTrackActive(false)
    agency:TrackQuest(bTreeClassification, self._DisplayQuestId, self._OnTrackFinishListener, self._OnTrackFailListener)
end

function XUiBigWorldPanelQuest:OnBtnGoClick()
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

function XUiBigWorldPanelQuest:OnQuestClick()
    --由所属 HUD 决定任务框点击是否打开任务详情(主线 HUD 不打开)
    if not self.Parent:IsQuestClickEnabled() then
        return
    end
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
    local bTreeClassification = XMVCA.XBigWorldQuest:GetBTreeClassificationByHostId(self._DisplayQuestId)
    if bTreeClassification ~= XMVCA.XBigWorldQuest.BTreeClassification.Quest then
        return
    end
    self.Parent:RecordQuestClick()
    XMVCA.XBigWorldGamePlay:GetCurrentAgency():OpenQuest(1, self._DisplayQuestId)
end
--endregion

function XUiBigWorldPanelQuest:StartAction()
    self._ActionContainer:Begin()
end

function XUiBigWorldPanelQuest:InsertAnimationAction(animName)
    local transform = self[animName]
    if not transform then
        transform = self.Transform:FindTransform(animName)
        self[animName] = transform
    end
    if not transform then
        XLog.Error("XUiBigWorldPanelQuest:InsertAnimationAction - Animation not found: " .. animName)
        return
    end
    local action = self._ActionContainer:RetainAction(ActionType.PlayAnimation, transform)
    self._ActionContainer:InsertAction(action)
end

function XUiBigWorldPanelQuest:InsertDelayAction(delay)
    if not delay or delay <= 0 then
        return
    end
    local action = self._ActionContainer:RetainAction(ActionType.Timer, delay)
    self._ActionContainer:InsertAction(action)
end

function XUiBigWorldPanelQuest:InsertFuncAction(func, caller, ...)
    local action = self._ActionContainer:RetainAction(ActionType.Func, func, caller, ...)
    self._ActionContainer:InsertAction(action)
end

function XUiBigWorldPanelQuest:InsertObjectiveAnimation(id, isFade, isEnable, isFinish)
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

function XUiBigWorldPanelQuest:CreateObjectiveAnimation(transform)
    if not transform then
        XLog.Error("XUiBigWorldPanelQuest:CreateObjectiveAnimation - Transform is nil.")
        return nil
    end
    return self._ActionContainer:RetainAction(ActionType.PlayAnimation, transform)
end

function XUiBigWorldPanelQuest:InsertTempShow(delay)
    self:SetBtnTrackActive(true)
    self:InsertDelayAction(delay)
    self:InsertFuncAction(self.SetBtnTrackActive, self, false)
    self:InsertFuncAction(self.AfterTempShowRefresh, self)
end

function XUiBigWorldPanelQuest:IsDisplay()
    return self.CanvasGroup.alpha > 0
end


return XUiBigWorldPanelQuest