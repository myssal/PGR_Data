---@type XBigWorldQuestAgency
local XBigWorldQuestAgency = XClassPartial("XBigWorldQuestAgency")

local EventId = XMVCA.XBigWorldService.DlcEventId
local Operates = {}

---@param data BtShowInfo
function XBigWorldQuestAgency:OnBTNodeDisplayUpdate(data)
    if not data then
        return
    end
    self._Model:UpdateDisplayViewData(data)
    if data.BtType == self.BTreeClassification.Quest and data.IsQuestUndertaken then
        local bTreeClassification = self:GetTrackBTreeClassification()
        if self:IsLevelInstQuest(data.BtHostId) then
            -- 玩法 > 副本任务 > 箱庭任务
            if bTreeClassification ~= self.BTreeClassification.LevelPlay then
                self._Model:PushTrackData(data.BtHostId, data.BtType)
            end
        else
            self:TryTrackDefault()
        end
        --IsQuestUndertaken仅表示当前已接取，每次推送都会带上，领取演出只响应接取时挂起的任务
        self:TryDispatchPendingQuestReceive(data.BtHostId)
    end
    self:_NotifyTrackUIDisplayChanged(data.BtType, data.BtHostId)
end

--region 领取演出(仅响应新接取，屏蔽登录/切关/重新激活时C#全量推送的已接取任务)
--- 依赖C#时序(XQuest.SetState -> OnUndertaken -> NotifyUndertakenToLua)，C#调整时需同步修改：
---   1. CMD_QUEST_UNDERTAKEN 仅在客户端 SetState(InProgress) 时推送；
---      登录(XQuestManager.DeserializeInitialQuests)、重新激活(HandleReLaunchQuests)只反序列化，不推送
---   2. SetState 先改 State 再推送 CMD_QUEST_UNDERTAKEN，期间不推 UIShowInfo，
---      因此新接取任务首条 IsQuestUndertaken=true 的 UIShowInfo 必然晚于 CMD_QUEST_UNDERTAKEN
---   3. 接取本身不触发节点变化，C#不保证紧跟推送 UIShowInfo：
---      已有展示数据(Ready时树已运行)则接取时直接派发，否则挂起等首条 UIShowInfo 派发

--- CMD_QUEST_UNDERTAKEN 时调用
function XBigWorldQuestAgency:TryDispatchQuestReceiveOnUndertaken(questId)
    local viewData = self._Model:GetDisplayViewData(self.BTreeClassification.Quest, questId)
    if viewData then
        self:ClearPendingQuestReceive(questId)
        self:DispatchQuestReceive(viewData)
        return
    end
    if not self._PendingReceiveQuestIds then
        self._PendingReceiveQuestIds = {}
    end
    self._PendingReceiveQuestIds[questId] = true
end

--- UIShowInfo(IsQuestUndertaken) 时调用，挂起的任务派发一次
function XBigWorldQuestAgency:TryDispatchPendingQuestReceive(questId)
    local pending = self._PendingReceiveQuestIds
    if not pending or not pending[questId] then
        return
    end
    pending[questId] = nil
    local viewData = self._Model:GetDisplayViewData(self.BTreeClassification.Quest, questId)
    if viewData then
        self:DispatchQuestReceive(viewData)
    end
end

function XBigWorldQuestAgency:ClearPendingQuestReceive(questId)
    if self._PendingReceiveQuestIds then
        self._PendingReceiveQuestIds[questId] = nil
    end
end

---@param viewData XBWQuestViewData
function XBigWorldQuestAgency:DispatchQuestReceive(viewData)
    XEventManager.DispatchEvent(EventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.QuestOpType.QuestReceive, self:CloneQuestViewData(viewData), 0)
end

--endregion 领取演出

function XBigWorldQuestAgency:OnBTNodeStateUpdate(data)
    if not data then
        return
    end
    table.clear(Operates)
    local state = data.State
    local nodeState = self.BTNodeState
    local nodeId = data.NodeId
    local notifyEvent = false
    if data.IsStep then
        if state == nodeState.Running then
            Operates[#Operates + 1] = self.QuestOpType.StepActive
            Operates[#Operates + 1] = nodeId
        elseif state == nodeState.FinishedFailure or state == nodeState.FinishedSuccess then
            Operates[#Operates + 1] = self.QuestOpType.StepFinish
            Operates[#Operates + 1] = nodeId
            notifyEvent = true
        end
    elseif data.IsObjective then
        if state == nodeState.FinishedFailure or state == nodeState.FinishedSuccess then
            Operates[#Operates + 1] = self.QuestOpType.ObjectiveFinish
            Operates[#Operates + 1] = nodeId
            notifyEvent = true
        end
    end
    self:NotifyUI(data.BtType, data.BtHostId, nodeId, state, Operates, notifyEvent)
end

function XBigWorldQuestAgency:OnBTObjNodeProgressUpdate(data)
    if not data then
        return
    end
    local hostId, bTreeClassification, nodeId = data.BtHostId, data.BtType, data.ObjectiveId
    local viewData = self._Model:GetDisplayViewData(bTreeClassification, hostId)
    if not viewData then
        return
    end
    local child = viewData:GetChild(nodeId)
    if not child then
        return
    end
    child:SetProgress(data.CurProgress, data.MaxProgress)
    child:SetTitle(data.ObjectiveTitle)
    table.clear(Operates)
    Operates[#Operates + 1] = self.QuestOpType.ObjectiveRefresh
    Operates[#Operates + 1] = nodeId
    self:NotifyUI(bTreeClassification, hostId, nodeId, nil, Operates, false)
end

---行为树任务追踪UI附加显示条目进度变化(增量)；目标数据未建立时忽略，等下一次全量。
---@param data TrackUIDisplayEntryChangedInfo
function XBigWorldQuestAgency:OnBTTrackUIDisplayEntryProgressUpdate(data)
    if not data then
        return
    end
    local viewData = self._Model:GetDisplayViewData(data.BtType, data.BtHostId)
    if not viewData then
        return
    end
    local child = viewData:GetChild(data.ObjectiveId)
    if not child then
        return
    end
    child:UpdateTrackUIDisplayEntry(data)
    self:_NotifyTrackUIDisplayChanged(data.BtType, data.BtHostId)
end

---派发附加显示条目变化；HUD按当前追踪宿主读取最新快照。
---@param bTreeClassification number
---@param hostId number
function XBigWorldQuestAgency:_NotifyTrackUIDisplayChanged(bTreeClassification, hostId)
    XEventManager.DispatchEvent(EventId.EVENT_QUEST_TRACK_UI_DISPLAY_CHANGED, bTreeClassification, hostId)
end

function XBigWorldQuestAgency:OnBTCompositeNodeTextRefresh(data)
    if not data then
        return
    end
    local hostId, bTreeClassification, compositeId = data.BtHostId, data.BtType, data.StepNodeId
    local viewData = self._Model:GetDisplayViewData(bTreeClassification, hostId)
    if not viewData then
        return
    end
    --C#在关注的变量被赋值时即推送，值未变化时文本相同，无需刷新
    if viewData:GetCompositeId() == compositeId and viewData:GetCompositeText() == data.TrackText then
        return
    end
    viewData:SetComposite(compositeId, data.TrackText)
    --变量差值只写入本次快照，随StepRefresh入队，与标题刷新同步播放(仅支持单变量，取第一个)
    local snapshot = self:CloneQuestViewData(viewData)
    local deltas = data.IntVarChangeDelta
    snapshot:SetStepValueDelta(deltas and deltas[1])
    XEventManager.DispatchEvent(EventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED, self.QuestOpType.StepRefresh, snapshot, compositeId)
end

function XBigWorldQuestAgency:OnBTNodeStartComplete(data)
    if not data then
        return
    end
    table.clear(Operates)
    local hostId, bTreeClassification, nodeId = data.BtHostId, data.BtType, data.ObjectiveId
    Operates[#Operates + 1] = self.QuestOpType.ObjectiveActive
    Operates[#Operates + 1] = nodeId
    self:NotifyUI(bTreeClassification, hostId, nodeId, nil, Operates, false)
end

function XBigWorldQuestAgency:NotifyUI(bTreeClassification, hostId, nodeId, state, operates, notifyEvent)
    local viewData = self._Model:GetDisplayViewData(bTreeClassification, hostId)
    if viewData then
        local child = viewData:GetChild(nodeId)
        if state and child then
            child:SetState(state)
        end
        if #operates > 0 then
            local eventId = EventId.EVENT_QUEST_OBJECTIVE_STATE_CHANGED
            for i = 1, #operates, 2 do
                XEventManager.DispatchEvent(eventId, operates[i], self:CloneQuestViewData(viewData), operates[i + 1])
            end
        end
    end
    if notifyEvent then
        XEventManager.DispatchEvent(EventId.EVENT_QUEST_FINISH)
    end
end

function XBigWorldQuestAgency:OnQuestOccupied(data)
    if not data then
        return
    end
    self._Model:SetQuestOccupied(data.QuestId, data.MissedOccupationInfos)
end

function XBigWorldQuestAgency:IsQuestOccupied(questId)
    return self._Model:IsQuestOccupied(questId)
end

function XBigWorldQuestAgency:GetQuestOccupationHolderIds(questId)
    local infos = self._Model:GetQuestOccupationInfos(questId)
    if XTool.IsTableEmpty(infos) then
        return table.empty
    end
    local holderIds = {}
    for _, info in ipairs(infos) do
        table.insert(holderIds, info.HolderQuestId)
    end
    return holderIds
end

function XBigWorldQuestAgency:OpenPopupDelivery(luaTable)
    if not luaTable then
        XLog.Error("打开交付界面异常, 参数为空")
        return
    end
    local questId, objectiveId = luaTable.QuestId, luaTable.ObjectiveId
    local viewData = self:GetQuestViewData(questId)
    if not viewData then
        XLog.Error("打开交付界面异常, 不存在任务数据：", questId, objectiveId)
        return
    end
    if not self:CheckQuestInProgress(questId) then
        XLog.Error("打开交付界面异常, 任务状态为未领取", questId, objectiveId)
        return
    end
    XMVCA.XBigWorldUI:OpenWithFightSequence("UiBigWorldPopupDelivery", false, questId, objectiveId)
end

function XBigWorldQuestAgency:OnAutoGoToQuestTarget(data)
    local questId = data and data.QuestId or 0

    if not XTool.IsNumberValid(questId) then
        questId = self:GetTrackQuestId()
    end

    if not XTool.IsNumberValid(questId) then
        return { IsSuccess = false }
    end
    if XMVCA.XBigWorldFunction:CheckFunctionShield(XMVCA.XBigWorldFunction.FunctionType.Task) then
        return { IsSuccess = false }
    end
    if not XMVCA.XBigWorldUI:IsQueueEmpty() then
        return { IsSuccess = false }
    end
    if XMVCA.XBigWorldCommon:HasAnySequentialJob() then
        return { IsSuccess = false }
    end

    self:TrySkipToByFightSkipInfo(self:GetQuestSkipInfo(questId))

    return { IsSuccess = true }
end

function XBigWorldQuestAgency:OnEnvironmentGroupChangeComplete()
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_ECOLOGY_LOAD_COMPLETE)
end

function XBigWorldQuestAgency:PopupTaskObtainByFight(data)
    if not data then
        return
    end
    self:PopupTaskObtain(data.QuestId, data.IsFinish, true)
end

--- 获取任务跳转数据
---@param questId number 任务Id
---@return table 跳转数据
function XBigWorldQuestAgency:GetQuestSkipInfo(questId)
    local viewData = self._Model:GetDisplayViewData(self.BTreeClassification.Quest, questId)
    if not viewData then
        return
    end
    local node = viewData:GetFirstRunningChild()
    if not node then
        return
    end

    local data = XMVCA.X3CProxy:Send(CS.X3CCommand.CMD_QUEST_SKIP_INFO, {
        QuestId = questId,
        ObjectiveId = node:GetNodeId()
    })
    if not data then
        return
    end
    return data
end

---@return string
function XBigWorldQuestAgency:GetQuestSkipToText(data)
    local text
    if data then
        local levelId = (data.NavLevelId and data.NavLevelId > 0) and data.NavLevelId or ((data.InstLevelId and data.InstLevelId > 0) and data.InstLevelId or 0)
        if data.ShortMessageId and data.ShortMessageId > 0 then
            text = XMVCA.XBigWorldService:GetText("QuestReadMessageText")
        elseif levelId > 0 then
            local currentLevel = XMVCA.XBigWorldGamePlay:GetCurrentLevelId()
            if currentLevel == levelId then
                text = XMVCA.XBigWorldService:GetText("QuestGoToCurrentLevelText")
            else
                local levelName = XMVCA.XBigWorldMap:GetLevelName(levelId)
                text = XMVCA.XBigWorldService:GetText("BigWorldTrackText", levelName)
            end
        end
    end

    return text
end

--- 尝试根据战斗跳转数据进行条状
---@param data table 跳转数据
function XBigWorldQuestAgency:TrySkipToByFightSkipInfo(data)
    if not data then
        XLog.Error("跳转失败, 数据为空！")
        return false
    end
    if data.ShortMessageId and data.ShortMessageId > 0 then
        local id = data.ShortMessageId
        XMVCA.XBigWorldUI:SafeClose("UiBigWorldTaskMain")
        return XMVCA.XBigWorldMessage:TryOpenMessageSingle(id)
    elseif data.NavMapPinId and data.NavMapPinId > 0 then
        local id = data.NavMapPinId
        if id and id > 0 then
            return XMVCA.XBigWorldMap:TryOpenBigWorldMapUiAnchorPin(XMVCA.XBigWorldGamePlay:GetCurrentWorldId(), data.NavLevelId, id)
        else
            XMVCA.XBigWorldUI:TipMsg(XMVCA.XBigWorldService:GetText("MapAnchorQuestTip"))
            return false
        end
    elseif data.CanJumpToEnter and data.InstLevelId > 0 then
        local commonData = XMVCA.XBigWorldCommon:GetPopupConfirmData()
        local title = XMVCA.XBigWorldService:GetText("CommmonTipsTitle")
        local tip = XUiHelper.ReplaceTextNewLine(XMVCA.XBigWorldService:GetText("QuestGoToNewLevelText"))
        local sureCb = function()
            local x, y, z, eulerY = data.PosX, data.PosY, data.PosZ, data.RotY
            local worldId = XMVCA.XBigWorldGamePlay:GetCurrentWorldId()
            local team = XMVCA.XBigWorldCharacter:GetCurrentTeam():ToServerTeam()
            local pos = { X = x, Y = y, Z = z }
            local rot = { X = 0, Y = eulerY, Z = 0 }
            XMVCA.XBigWorldGamePlay:RequestEnterInstLevel(worldId, data.InstLevelId, team, pos, rot, function()
                XMVCA.XBigWorldUI:RunMain()
            end)
        end
        commonData:InitInfo(title, tip):InitSureClick(nil, sureCb):InitToggleActive(false)

        XMVCA.XBigWorldUI:OpenConfirmPopup(commonData)
    else
        XMVCA.XBigWorldUI:TipMsg(XMVCA.XBigWorldService:GetText("QuestCanNotGoToText"))
        return false
    end
end

--- 根据战斗跳转数据获取跳转的状态
---@return number
function XBigWorldQuestAgency:CheckSkipToByFightSkipInfo(data)
    if not data then
        XLog.Error("跳转失败, 数据为空！")

        return self.EQuestSkipToByFightState.None
    end

    if data.ShortMessageId and data.ShortMessageId > 0 then
        local id = data.ShortMessageId

        if XMVCA.XBigWorldMessage:CheckHasMessage(id) then
            return self.EQuestSkipToByFightState.ExistMessage
        end

        return self.EQuestSkipToByFightState.NotExistMessage
    elseif data.NavMapPinId and data.NavMapPinId > 0 then
        local id = data.NavMapPinId
        local levelId = data.NavLevelId
        local currentLevelId = XMVCA.XBigWorldGamePlay:GetCurrentLevelId()

        if not XMVCA.XBigWorldMap:CheckLevelHasMap(levelId) and not XMVCA.XBigWorldMap:CheckLevelLinkOther(levelId) then
            return self.EQuestSkipToByFightState.NotExistMap
        end

        if XMVCA.XBigWorldMap:CheckHasPin(levelId, id) then
            if currentLevelId ~= levelId then
                return self.EQuestSkipToByFightState.DifferentLevel
            end

            if XMVCA.XBigWorldMap:CheckPinCurrentSameAreaGroup(levelId, id) then
                return self.EQuestSkipToByFightState.SameAreaGroup
            end

            return self.EQuestSkipToByFightState.DifferentAreaGroupSameLevel
        end

        return self.EQuestSkipToByFightState.NotExistPin
    elseif data.CanJumpToEnter then
        if data.InstLevelId <= 0 then
            return self.EQuestSkipToByFightState.LevelInValid
        end
    else
        return self.EQuestSkipToByFightState.None
    end
end

--- 添加任务值修改的回调
---@param questId number 任务Id
---@param key string 任务值key
---@param func function 回调函数
function XBigWorldQuestAgency:AddQuestValueChangeListener(questId, key, func)
end

--- 移除任务值修改的回调
---@param questId number 任务Id
---@param key string 任务值key
---@param func function 回调函数
function XBigWorldQuestAgency:RemoveQuestValueChangeListener(questId, key, func)
end

---@class BtShowInfo
---@field BtId number
---@field BtType number
---@field BtHostId int
---@field Name string
---@field Step StepInfo
---@field IsQuestUndertaken bool 任务才有
---@field Objectives ObjectiveInfo[]

---@class StepInfo
---@field Id number
---@field TrackText string
---@field LocationText string

---@class ObjectiveInfo
---@field Id number
---@field Title string
---@field Description string
---@field MaxProgress number
---@field CurProgress number
---@field TrackUIDisplayEntries TrackUIDisplayEntry[]|nil 无有效条目时为nil

---@class TrackUIDisplayEntry
---@field EntryIndex number 一基下标(全量表中作数组下标，可能有空洞)
---@field DisplayType number EBtTrackUIDisplayType，当前仅ProgressBar=1
---@field Description string 已由C#解析为文本
---@field CurProgress number
---@field MaxProgress number

---@class TrackUIDisplayEntryChangedInfo
---@field BtId number
---@field BtHostId number
---@field BtType number
---@field ObjectiveId number
---@field EntryIndex number
---@field DisplayType number
---@field Description string
---@field CurProgress number
---@field MaxProgress number