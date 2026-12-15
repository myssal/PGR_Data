local XUiDlcRelinkBubbleTip = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkBubbleTip")
local XUiGridDlcRelinkRoomCharacter = require("XUi/XUiDlcRelink/Room/Grid/XUiGridDlcRelinkRoomCharacter")
local XUiPanelDlcRelinkRoomBoss = require("XUi/XUiDlcRelink/Room/Panel/XUiPanelDlcRelinkRoomBoss")
local XUiPanelDlcRelinkRoomLoading = require("XUi/XUiDlcRelink/Room/Panel/XUiPanelDlcRelinkRoomLoading")
local XUiPanelDlcRelinkRoomSwitchCharacter = require("XUi/XUiDlcRelink/Room/Panel/XUiPanelDlcRelinkRoomSwitchCharacter")

---@class XUiDlcRelinkRoom : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkRoom = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkRoom")

local MAX_ROLE_COUNT = 3
local MAX_CHAT_WIDTH = 350
local CHAT_SUB_LENGTH = 16

local function SetActive(panel, active)
    if not XTool.UObjIsNil(panel) then
        panel.gameObject:SetActiveEx(active)
    end
end

-- 界面布局状态
local UiState = {
    Normal = 1, -- 非备战：顶部/左侧功能区可用
    Prepare = 2, -- 备战：转为作战准备布局，可调整战备
    Lock = 3, -- 锁定：前往战场，不可再调整
}

-- 右侧主操作按钮状态
local ButtonRightState = {
    -- 非备战状态
    Match = 1, -- 开始匹配（单人/房主）
    Matching = 2, -- 取消匹配（匹配中，全员）
    Ready = 3, -- 准备战斗（多人队员，未准备）
    CancelReady = 4, -- 取消准备（多人队员，已准备）
    Fight = 5, -- 开始作战（仅训练模式）
    -- 备战状态（无房主概念）
    ReadyFight = 6, -- 备战完成
    CancelReadyFight = 7, -- 取消备战
    Entering = 8, -- 正在前往（全部备战或倒计时结束，置灰）
}

--region 生命周期
function XUiDlcRelinkRoom:OnAwake()
    self._IsLoading = true
    self._NeedCheckWifiTips = true

    self.GridRoomCharacter.gameObject:SetActiveEx(false)
    self.GridDot.gameObject:SetActiveEx(false)
    self.GridMiss.gameObject:SetActiveEx(false)

    self._RightButtonMap = {
        [ButtonRightState.Match] = self.BtnMatch,
        [ButtonRightState.Matching] = self.BtnMatching,
        [ButtonRightState.Ready] = self.BtnReady,
        [ButtonRightState.CancelReady] = self.BtnCancelReady,
        [ButtonRightState.Fight] = self.BtnFight,
        [ButtonRightState.ReadyFight] = self.BtnReadyFight,
        [ButtonRightState.CancelReadyFight] = self.BtnCancelReadyFight,
        [ButtonRightState.Entering] = self.BtnEntering,
    }

    ---@type XUiGridDlcRelinkRoomCharacter[]
    self.RoomCharacterGridList = {}
    ---@type UiObject[]
    self.OccupationGridList = {}

    self:RegisterUiEvents()

    ---@type XAudioObjectPlayer
    self.AudioPlayer = self.Transform:GetComponent(typeof(CS.XAudioObjectPlayer))
end

function XUiDlcRelinkRoom:OnStart()
    -- 设置自动关闭
    self:SetAutoCloseInfo(self._Control:GetActivityEndTime(), function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
        end
    end)

    self:InitSceneModel()
    self:InitRoomCharacter()

    -- 教学/木桩关会退出房间，此时无需取消重连
    if XMVCA.XDlcRoom:IsInRoom() then
        XMVCA.XDlcRoom:CancelReconnectToWorld()
    end

    self.Tips = self._Control:GetActivityTips()
    self.TipIcons = self._Control:GetActivityTipIcons()
    self.TipSwitchInterval = tonumber(self._Control:GetClientConfig("MainTipsSwitchInterval"))
    self.BannerTextStartPauseMs = math.max(0, tonumber(self._Control:GetClientConfig("MainTipsStartPauseMs")) or 1000)
    self.BannerTextEndPauseMs = math.max(0, tonumber(self._Control:GetClientConfig("MainTipsEndPauseMs")) or 2000)
    self.BannerTextMoveSpeed = tonumber(self._Control:GetClientConfig("MainTipsMoveSpeed")) or 100
    if self.BannerTextMoveSpeed <= 0 then
        self.BannerTextMoveSpeed = 100
    end
    -- 只在初始化时记录一次，继承UI设置的初始左侧留白
    self.BannerTextStartX = self.TxtBannerTitle.rectTransform.anchoredPosition.x
    self.CurrentTipIndex = -1
    self:InitDot()

    self:ShowPanelLoading()

    -- 两种匹配开关共用文本颜色：1 高亮，2 置灰
    self._MatchActiveColor = XUiHelper.Hexcolor2Color(self._Control:GetClientConfig("MatchTeamTxtColor", 1))
    self._MatchInactiveColor = XUiHelper.Hexcolor2Color(self._Control:GetClientConfig("MatchTeamTxtColor", 2))
end

function XUiDlcRelinkRoom:OnEnable()
    self._IsRoomUiEnabled = true

    self:RefreshUiState()
    self:RefreshRoomCharacter()
    self:RefreshButtonState()
    self:RefreshPanelBoss()
    self:RefreshBtnTask()
    self:CheckShowRoomPopups()

    -- 首次进入等待Loading 结束；从其他界面返回时正常播放。
    if self._IsRoomUiEnabled and not self:IsLoading() then
        self:StartTipsTimer()
    end

    self:PlayBgMusic()
end

function XUiDlcRelinkRoom:OnGetLuaEvents()
    return {
        XEventId.EVENT_CHAT_RECEIVE_ROOM_MSG, -- 收到房间聊天信息
        XEventId.EVENT_DLC_ROOM_ENTER_ROOM, -- 进入房间
        XEventId.EVENT_DLC_ROOM_KICKOUT, -- 被踢出房间
        XEventId.EVENT_DLC_ROOM_REFRESH, -- 房间信息刷新
        XEventId.EVENT_DLC_ROOM_PLAYER_ENTER, -- 玩家进入房间
        XEventId.EVENT_DLC_ROOM_PLAYER_LEAVE, -- 玩家离开房间
        XEventId.EVENT_DLC_ROOM_PLAYER_REFRESH, -- 玩家信息刷新
        XEventId.EVENT_DLC_ROOM_INFO_CHANGE, -- 房间信息变更
        XEventId.EVENT_DLC_ROOM_MULTI_START_MATCH, -- 开始匹配
        XEventId.EVENT_DLC_ROOM_MULTI_CANCEL_MATCH, -- 取消匹配
        XEventId.EVENT_DLC_ROOM_MATCH_PLAYERS, -- 匹配请求失败
        XEventId.EVENT_DLC_RELINK_ENTER_PREP, -- 进入备战阶段
        XEventId.EVENT_DLC_RELINK_PREP_CONFIRM_CHANGE, -- 备战确认状态变更
        XEventId.EVENT_DLC_RELINK_PREP_LOCK, -- 备战锁定（进入前往战场）
        XEventId.EVENT_DLC_RELINK_PREP_STAGE_CHANGE, -- 备战到点锁定（本地推进，服务端不下发）
        XEventId.EVENT_DLC_RELINK_FINAL_RANKING_EXACT_MATCH_CHANGE, -- 精准匹配开关变更
        XEventId.EVENT_DLC_RELINK_NEED_MATCH_TEAMMATE_CHANGE, -- 需要匹配队友变更
        XEventId.EVENT_DLC_RELINK_SUB_MODE_CHANGE, -- 子模式变化
        XEventId.EVENT_DLC_RELINK_TEACHING_LEVEL_PASS, -- 教学关卡通关
        XEventId.EVENT_DLC_RELINK_RECRUITMENT_LEVEL_CHANGED, -- 招募入房关卡变化提示
    }
end

function XUiDlcRelinkRoom:OnNotify(event, ...)
    local args = { ... }
    if event == XEventId.EVENT_CHAT_RECEIVE_ROOM_MSG then
        self:OnRefreshChatMessage(args[1], args[2])
    elseif event == XEventId.EVENT_DLC_ROOM_ENTER_ROOM then
        self:OnEnterRoom()
    elseif event == XEventId.EVENT_DLC_ROOM_KICKOUT then
        self:OnKickOutRoom()
    elseif event == XEventId.EVENT_DLC_ROOM_REFRESH then
        self:OnRefreshRoom()
        self:PlayBgMusic()
    elseif event == XEventId.EVENT_DLC_ROOM_PLAYER_ENTER then
        self:OnPlayerEnterRoom(args[1])
    elseif event == XEventId.EVENT_DLC_ROOM_PLAYER_LEAVE then
        self:OnPlayerLeaveRoom(args[1])
    elseif event == XEventId.EVENT_DLC_ROOM_PLAYER_REFRESH then
        self:OnPlayerRefresh(args[1])
    elseif event == XEventId.EVENT_DLC_ROOM_INFO_CHANGE then
        self:OnRoomInfoChange(args[1], args[2])
    elseif event == XEventId.EVENT_DLC_ROOM_MULTI_START_MATCH then
        self:OnBeginMatching()
    elseif event == XEventId.EVENT_DLC_ROOM_MULTI_CANCEL_MATCH then
        self:OnCancelMatching()
    elseif event == XEventId.EVENT_DLC_ROOM_MATCH_PLAYERS then
        self:OnMatchFail(args[1])
    elseif event == XEventId.EVENT_DLC_RELINK_ENTER_PREP
        or event == XEventId.EVENT_DLC_RELINK_PREP_CONFIRM_CHANGE
        or event == XEventId.EVENT_DLC_RELINK_PREP_LOCK
        or event == XEventId.EVENT_DLC_RELINK_PREP_STAGE_CHANGE then
        self:RefreshPrepStage()
        if event == XEventId.EVENT_DLC_RELINK_ENTER_PREP then
            self:PlayBgMusic()
        end
    elseif event == XEventId.EVENT_DLC_RELINK_FINAL_RANKING_EXACT_MATCH_CHANGE
        or event == XEventId.EVENT_DLC_RELINK_NEED_MATCH_TEAMMATE_CHANGE then
        self:RefreshMatchToggle()
    elseif event == XEventId.EVENT_DLC_RELINK_SUB_MODE_CHANGE then
        self:OnRefreshRoom()
    elseif event == XEventId.EVENT_DLC_RELINK_TEACHING_LEVEL_PASS then
        self:OnRefreshRoom()
    elseif event == XEventId.EVENT_DLC_RELINK_RECRUITMENT_LEVEL_CHANGED then
        self:CheckShowRecruitmentLevelChanged()
    end
end

function XUiDlcRelinkRoom:OnDisable()
    self._IsRoomUiEnabled = false
    self:StopTipsTimer()
end

function XUiDlcRelinkRoom:OnDestroy()
    XMVCA.XDlcRelink:ClearPrepRoomData()
    XMVCA.XDlcRelink:ClearRecruitmentJoinContext()
    XLuaUiManager.SafeClose("UiDlcRelinkMatching")
    XLuaUiManager.SafeClose("UiDlcRelinkFightCd")
end

function XUiDlcRelinkRoom:OnReleaseInst()
    return self.IsOpenedLoading
end

function XUiDlcRelinkRoom:OnResume(value)
    self.IsOpenedLoading = value
end
--endregion

--region Loading
function XUiDlcRelinkRoom:ShowPanelLoading()
    if self._LoadingNode then
        return
    end
    if not self.PanelLoading then
        self._IsLoading = false
        return
    end
    if self.IsOpenedLoading then
        self._IsLoading = false
        self.PanelLoading.gameObject:SetActiveEx(false)
        return
    end

    self.IsOpenedLoading = true
    self._IsLoading = true
    ---@type XUiPanelDlcRelinkRoomLoading
    self._LoadingNode = XUiPanelDlcRelinkRoomLoading.New(self.PanelLoading, self)
    self._LoadingNode:StartLoading(handler(self, self.FinishPanelLoading))
end

function XUiDlcRelinkRoom:FinishPanelLoading()
    if XTool.UObjIsNil(self.GameObject) or not self._LoadingNode:IsValid() then
        return
    end
    self._IsLoading = false
    self:CheckShowRoomPopups(true)
    -- Loading已关闭，并且房间界面仍处于启用状态，才开始播放。
    if self._IsRoomUiEnabled then
        self:StartTipsTimer()
    end
    XMVCA.XFunction:EnterFunction(XFunctionManager.FunctionName.DlcRelink)
end

function XUiDlcRelinkRoom:IsLoading()
    return self._IsLoading
end

-- 只延后检查，不改变各弹框原有的展示方式。
---@param isLoadingFinished boolean|nil 是否由 Loading 结束触发
function XUiDlcRelinkRoom:CheckShowRoomPopups(isLoadingFinished)
    if self:IsLoading() or XTool.UObjIsNil(self.GameObject) then
        return
    end
    if self._NeedCheckWifiTips then
        self._NeedCheckWifiTips = false
        self._Control:CheckNeedPopWifiTips()
    end
    self:CheckShowMechanismTeach()
    if isLoadingFinished then
        -- 子节点 Loading 结束不触发 UI 启用事件，只补查已有且已启用的邀请。
        ---@type XUiDlcRelinkPopupInvitation
        local inviteUi = XLuaUiManager.GetTopLuaUi("UiDlcRelinkPopupInvitation")
        if inviteUi then
            inviteUi:CheckShowPanel()
        end
    end
    self._Control:OnReceiveInvite()
    self:CheckShowRecruitmentLevelChanged()
end

function XUiDlcRelinkRoom:CheckShowRecruitmentLevelChanged()
    if not self._IsRoomUiEnabled or self:IsLoading() or XTool.UObjIsNil(self.GameObject) then
        return
    end
    if not XMVCA.XDlcRelink:TryConsumeRecruitmentLevelChanged() then
        return
    end
    self._Control:OpenCommonTipText("RecruitmentLevelChanged")
end
--endregion

--region 界面布局状态
-- 当前界面布局状态
---@return number
function XUiDlcRelinkRoom:GetUiState()
    local stage = self._Control:GetPrepStage()
    if stage == XEnumConst.DlcRelink.PrepStage.Lock then
        return UiState.Lock
    end
    -- TODO Vote：终盘Rank投票阶段暂不实现，先与备战阶段共用作战准备布局
    if stage == XEnumConst.DlcRelink.PrepStage.Prep or stage == XEnumConst.DlcRelink.PrepStage.Vote then
        return UiState.Prepare
    end
    return UiState.Normal
end

-- 自己是否房主
function XUiDlcRelinkRoom:IsSelfLeader()
    ---@type XDlcTeam
    local team = XMVCA.XDlcRoom:GetTeam()
    return team and team:IsSelfLeader() or false
end

-- 按布局状态切换各功能区显隐
function XUiDlcRelinkRoom:RefreshUiState()
    local state = self:GetUiState()
    local isNormal = state == UiState.Normal
    -- 顶部信息与左侧功能区：仅非备战可用
    SetActive(self.PanelTop, isNormal)
    SetActive(self.PanelLeft, isNormal)
    -- 备战/锁定阶段的提醒、快速切人
    self:RefreshFightPanel()
end

-- 备战阶段变化：布局、按钮、成员格位、关卡卡片都要跟着变
function XUiDlcRelinkRoom:RefreshPrepStage()
    self:RefreshUiState()
    self:RefreshButtonState()
    self:RefreshRoomCharacter()
    self:RefreshPanelBoss()
end

-- 离开房间：非备战阶段且有其他队友时可见，房间外（教学/木桩关）无此按钮
function XUiDlcRelinkRoom:RefreshLeaveButton()
    local team = XMVCA.XDlcRoom:GetTeam()
    local isVisible = XMVCA.XDlcRoom:IsInRoom() and team and team:GetMemberAmount() > 1 and self:GetUiState() == UiState.Normal
    SetActive(self.BtnLeave, isVisible)
end
--endregion

--region 作战准备区
-- 备战/锁定阶段的职责提醒、快速切人
function XUiDlcRelinkRoom:RefreshFightPanel()
    local state = self:GetUiState()
    if state == UiState.Normal then
        if self.PanelSwitchCharacterNode then
            self.PanelSwitchCharacterNode:Close()
        end
        SetActive(self.PanelFight, false)
        return
    end
    SetActive(self.PanelFight, true)
    SetActive(self.BtnFightChat, state == UiState.Prepare)
    if state == UiState.Lock then
        XLuaUiManager.SafeClose("UiChatServeMain")
    end
    self:RefreshPanelTips()
    self:RefreshSwitchCharacter(state)
end

-- 缺少职责提醒
function XUiDlcRelinkRoom:RefreshPanelTips()
    ---@type XDlcTeam
    local team = XMVCA.XDlcRoom:GetTeam()
    if not team then
        SetActive(self.PanelTips, false)
        return
    end

    local isSuccess, lackOccupationList = self:GetTeamLackOccupations(team)
    if isSuccess then
        SetActive(self.PanelTips, false)
        return
    end

    SetActive(self.PanelTips, true)
    self:RefreshLackOccupationIcons(lackOccupationList)
end

-- 汇总所选关卡缺少的职责，多选时同一职责只记一次
---@param team XDlcTeam
---@return boolean, number[]
function XUiDlcRelinkRoom:GetTeamLackOccupations(team)
    local isSuccess = true
    local lackOccupationList = {}
    local addedMap = {}
    for _, levelId in ipairs(self._Control:GetCurrentSelectLevelIds(true)) do
        local success, lackList = self._Control:CheckTeamOccupationRational(team, levelId)
        if not success then
            isSuccess = false
            for _, occupation in ipairs(lackList) do
                if not addedMap[occupation] then
                    addedMap[occupation] = true
                    table.insert(lackOccupationList, occupation)
                end
            end
        end
    end
    return isSuccess, lackOccupationList
end

-- 缺少的职责图标列表
---@param lackOccupationList number[]
function XUiDlcRelinkRoom:RefreshLackOccupationIcons(lackOccupationList)
    for index, occupationType in ipairs(lackOccupationList) do
        local grid = self.OccupationGridList[index]
        if not grid then
            grid = XUiHelper.Instantiate(self.GridMiss, self.PanelMiss)
            self.OccupationGridList[index] = grid
        end
        grid.gameObject:SetActiveEx(true)
        local occupationIcon = self._Control:GetClientConfig("CharacterOccupationIconTwo", occupationType)
        grid:GetObject("RawImage"):SetRawImageEx(occupationIcon)
        grid.transform:SetAsLastSibling()
    end

    for i = #lackOccupationList + 1, #self.OccupationGridList do
        local grid = self.OccupationGridList[i]
        if grid then
            grid.gameObject:SetActiveEx(false)
        end
    end
end

-- 快速切人：锁定阶段或本人已备战完成后隐藏
function XUiDlcRelinkRoom:RefreshSwitchCharacter(state)
    local isVisible = state == UiState.Prepare and not self._Control:IsSelfPrepConfirmed()
    if not self.PanelSwitchCharacterNode then
        ---@type XUiPanelDlcRelinkRoomSwitchCharacter
        self.PanelSwitchCharacterNode = XUiPanelDlcRelinkRoomSwitchCharacter.New(self.PanelSwitchCharacter, self)
    end
    if isVisible then
        self.PanelSwitchCharacterNode:Open()
        self.PanelSwitchCharacterNode:Refresh()
    else
        self.PanelSwitchCharacterNode:Close()
    end
end
--endregion

--region 初始化
function XUiDlcRelinkRoom:InitSceneModel()
    ---@type UnityEngine.Transform
    local root = self.UiModelGo.transform
    self.PanelRoleModel1 = XUiHelper.TryGetComponent(root, "UiNearRoot/PanelRoleModel1")
    self.PanelRoleModel2 = XUiHelper.TryGetComponent(root, "UiNearRoot/PanelRoleModel2")
    self.PanelRoleModel3 = XUiHelper.TryGetComponent(root, "UiNearRoot/PanelRoleModel3")
end

function XUiDlcRelinkRoom:InitRoomCharacter()
    for index = 1, MAX_ROLE_COUNT do
        local roomCase = self[string.format("RoomCharCase%d", index)]
        if roomCase then
            local grid = self.RoomCharacterGridList[index]
            if not grid then
                local go = XUiHelper.Instantiate(self.GridRoomCharacter, roomCase)
                grid = XUiGridDlcRelinkRoomCharacter.New(go, self, index)
                self.RoomCharacterGridList[index] = grid
            end
            grid.Transform:Reset()
            grid:Open()
        end
    end
end
--endregion

--region 房间成员
-- 刷新 房间成员、主操作按钮、关卡卡片
function XUiDlcRelinkRoom:RefreshRoomAll()
    self:RefreshRoomCharacter()
    self:RefreshButtonState()
    self:RefreshPanelBoss()
    -- 备战期职责缺口随队友换人变化
    if self:GetUiState() ~= UiState.Normal then
        self:RefreshPanelTips()
    end
end

function XUiDlcRelinkRoom:RefreshRoomCharacter()
    for _, grid in pairs(self.RoomCharacterGridList) do
        if grid then
            grid:Refresh()
        end
    end
end

function XUiDlcRelinkRoom:RefreshRoomCharacterOnLeave()
    for _, grid in pairs(self.RoomCharacterGridList) do
        if grid then
            grid:RefreshOnRoomLeave()
        end
    end
end

function XUiDlcRelinkRoom:RefreshRoomCharacterBeforeIntoRoom()
    for _, grid in pairs(self.RoomCharacterGridList) do
        if grid then
            grid:RefreshBeforeIntoRoom()
        end
    end
end

function XUiDlcRelinkRoom:GetRoomCharacterByPlayerId(playerId)
    if not XTool.IsNumberValid(playerId) then
        return nil
    end
    for _, grid in pairs(self.RoomCharacterGridList) do
        if grid and grid:GetPlayerId() == playerId then
            return grid
        end
    end
    return nil
end

function XUiDlcRelinkRoom:GetEmptyGridByPlayerId(playerId)
    if not XTool.IsNumberValid(playerId) then
        return nil
    end
    ---@type XDlcTeam
    local team = XMVCA.XDlcRoom:GetTeam()
    if not team then
        return nil
    end
    local index = team:FindMemberByPlayerId(playerId)
    if not index then
        return nil
    end
    return self.RoomCharacterGridList[index]
end
--endregion

--region 主操作按钮
function XUiDlcRelinkRoom:RefreshButtonState()
    -- 房主身份变化会影响离开按钮与匹配开关
    self:RefreshLeaveButton()
    self:RefreshMatchToggle()

    -- 备战阶段：无房主概念，且优先于训练判定
    if self._Control:IsInPrepProcess() then
        self:RefreshPrepareButtonState()
        return
    end

    -- 训练模式，单人直接开始作战
    if self._Control:IsTrainingRoomSubMode() then
        self:SwitchButtonRightState(ButtonRightState.Fight)
        return
    end

    -- 匹配中：所有玩家都显示【取消匹配】
    if XMVCA.XDlcRoom:IsMatching() then
        self:SwitchButtonRightState(ButtonRightState.Matching)
        return
    end

    -- 单人：只有【开始匹配】
    local team = XMVCA.XDlcRoom:GetTeam()
    if not team or team:GetMemberAmount() <= 1 then
        self:SwitchButtonRightState(ButtonRightState.Match)
        return
    end

    -- 多人：房主【开始匹配】，队员【准备战斗/取消准备】
    local member = team and team:GetSelfMember()
    if member and member:IsLeader() then
        self:SwitchButtonRightState(ButtonRightState.Match)
    else
        local isReady = member and member:IsReady()
        self:SwitchButtonRightState(isReady and ButtonRightState.CancelReady or ButtonRightState.Ready)
    end
end

function XUiDlcRelinkRoom:SwitchButtonRightState(state)
    for _, button in pairs(self._RightButtonMap) do
        if button then
            button.gameObject:SetActiveEx(false)
        end
    end
    local target = self._RightButtonMap[state]
    if target then
        target.gameObject:SetActiveEx(true)
    end
end

function XUiDlcRelinkRoom:OnBtnFightClick()
    if not self._Control:IsTrainingRoomSubMode() then
        XLog.Error("XUiDlcRelinkRoom:OnBtnFightClick error: not training mode")
        return
    end
    --教学/训练关无要求 直接进
    local levelIds = self._Control:GetCurrentSelectLevelIds()
    local levelId = levelIds and levelIds[1] or 0
    local worldId = self._Control:GetActivityWorldId()

    local function enterSingleFight()
        XMVCA.XDlcRoom:RequestDlcSingleEnterFight(worldId, levelId, function()
            XMVCA.XDlcRelink:RecordTeachingLevelPassState(levelId)
        end)
    end

    -- 训练关为单机战斗，教学关未通关时可能仍在房间中，需先退房
    if not XMVCA.XDlcRoom:IsInRoom() then
        enterSingleFight()
        return
    end

    ---@type XDlcTeam
    local team = XMVCA.XDlcRoom:GetTeam()
    if team and team:GetMemberAmount() > 1 then
        self._Control:OpenCommonTipText("SelectTrainingTip")
        return
    end
    XMVCA.XDlcRoom:Quit(enterSingleFight)
end

-- 点击入口与异步确认共用实时校验；等待战斗结束必须先于准备状态检查。
function XUiDlcRelinkRoom:CheckMatchOperable()
    if self._Control:IsRoomWaitingForFight() then
        self._Control:OpenCommonTipText("RoomWaitingForFightTips")
        return false
    end
    local team = XMVCA.XDlcRoom:GetTeam()
    if not team or not team:IsSelfLeader() then
        self._Control:OpenCommonTipText("RoomLeaderNotOperableTips")
        return false
    end
    if XMVCA.XDlcRoom:IsMatching() then
        return false
    end
    if not team:IsAllReady() then
        self._Control:OpenCommonTipText("RoomWaitAllReadyTips")
        return false
    end
    return self:CheckRankModeValid()
end

-- 仅校验当前玩家的排位开放时间与条件。
function XUiDlcRelinkRoom:CheckRankModeValid()
    if not self._Control:IsRankRoomSubMode() then
        return true
    end
    local isOpen, tip = self._Control:CheckFinalRankingIsOpen()
    if not isOpen then
        self._Control:OpenCommonTipMsg(tip)
        return false
    end
    return true
end

function XUiDlcRelinkRoom:OnBtnMatchClick()
    if not self:CheckMatchOperable() then
        return
    end
    local team = XMVCA.XDlcRoom:GetTeam()

    -- 是否选择角色
    local characterId = self._Control:GetFightCharacterId()
    if not XTool.IsNumberValid(characterId) then
        self._Control:OpenCommonTipText("RoomNotSelectRoleTips")
        return
    end

    local worldId = self._Control:GetActivityWorldId()
    local function confirmMatch()
        -- 装备背包已满的二次确认
        if self._Control:CheckEquipBagIsFull() then
            self:OpenEquipBagFullTipDialog(worldId)
            return
        end
        self:OnReqMatchConfirm(worldId)
    end

    -- Rank模式无需选关卡，直接匹配
    if self._Control:IsRankRoomSubMode() then
        confirmMatch()
        return
    end

    -- 普通模式需选关卡；匹配队友时本人满足角色评分要求
    if not self:CheckCasualLevelValid(characterId) then
        return
    end

    -- 职业不合理 & 角色评分不满足推荐
    local continueMatch = confirmMatch
    if not self:CheckTeamCharacterScoreRational(team) then
        continueMatch = function()
            self:OpenCharacterScoreTipDialog(confirmMatch)
        end
    end
    if not self:GetTeamLackOccupations(team) then
        self:OpenOccupationTipDialog(continueMatch)
        return
    end
    continueMatch()
end

-- 普通模式的关卡校验：所选关卡需全部解锁；仅匹配队友时校验角色评分
---@param characterId number
---@return boolean 是否通过校验
function XUiDlcRelinkRoom:CheckCasualLevelValid(characterId)
    local levelIds = self._Control:GetCurrentSelectLevelIds()
    if XTool.IsTableEmpty(levelIds) then
        self._Control:OpenCommonTipText("RoomNotSelectLevelTips")
        return false
    end

    -- 所选关卡需全部解锁
    for _, levelId in ipairs(levelIds) do
        local isUnlock, desc = self._Control:CheckLevelUnlock(levelId)
        if not isUnlock then
            self._Control:OpenCommonTipMsg(desc)
            return false
        end
    end

    -- 不匹配队友时不限制角色评分，队伍角色评分不足仍走后续的推荐确认
    if self._Control:IsNeedMatchTeammate() then
        local totalAbility = self._Control:GetCharacterTotalScore(characterId)
        for _, levelId in ipairs(levelIds) do
            if totalAbility < self._Control:GetLevelAbilityLimit(levelId) then
                self._Control:OpenCommonTipText("RoomEquipAbilityNotRationalTips")
                return false
            end
        end
    end
    return true
end

-- 装备背包已满的二次确认：确认继续匹配，取消前往分解
---@param worldId number
function XUiDlcRelinkRoom:OpenEquipBagFullTipDialog(worldId)
    local title = self._Control:GetClientConfig("TipTitle")
    local data = self._Control:GetClientConfigParams("EquipBagFullMatchTipContent")
    local content = data[1] or ""
    local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "EquipBagFullMatchTip", }
    self._Control:OpenCommonTipDialog(title, content, function()
        XLuaUiManager.Open("UiDlcRelinkEquipDecompose")
    end, function()
        self:OnReqMatchConfirm(worldId)
    end, extraData)
end

function XUiDlcRelinkRoom:OnReqMatchConfirm(worldId)
    if XTool.UObjIsNil(self.GameObject) or not self:CheckMatchOperable() then
        return
    end
    if not XTool.IsNumberValid(worldId) then
        return
    end
    -- 关卡Id默认为0
    XMVCA.XDlcRoom:ReqMatch(worldId, 0, true)
end

function XUiDlcRelinkRoom:OnBtnMatchingClick()
    XMVCA.XDlcRoom:ReqCancelMatch()
end

function XUiDlcRelinkRoom:OnBtnReadyClick()
    if not XMVCA.XDlcRoom:IsInRoom() then
        return
    end

    -- 房主无准备概念
    if self:IsSelfLeader() then
        return
    end

    if not self:CheckRankModeValid() then
        return
    end

    -- Rank模式无需选择关卡；普通模式检查当前选择的关卡是否解锁
    if not self._Control:IsRankRoomSubMode() then
        local levelIds = self._Control:GetCurrentSelectLevelIds()
        if XTool.IsTableEmpty(levelIds) then
            self._Control:OpenCommonTipText("RoomNotSelectLevelTips")
            return
        end
        for _, levelId in ipairs(levelIds) do
            local isUnlock, desc = self._Control:CheckLevelUnlock(levelId)
            if not isUnlock then
                self._Control:OpenCommonTipMsg(desc)
                return
            end
        end
    end
    XMVCA.XDlcRoom:Ready()
end

function XUiDlcRelinkRoom:OnBtnCancelReadyClick()
    XMVCA.XDlcRoom:CancelReady()
end

-- 检查当前队伍角色评分是否合理
---@param team XDlcTeam
function XUiDlcRelinkRoom:CheckTeamCharacterScoreRational(team)
    if not self._Control:IsNeedMatchTeammate() then
        return true
    end
    local levelIds = self._Control:GetCurrentSelectLevelIds()
    for _, levelId in ipairs(levelIds) do
        local abilityLimit = self._Control:GetLevelAbilityLimit(levelId)
        if not self._Control:CheckTeamCharacterScoreRational(team, abilityLimit) then
            return false
        end
    end
    return true
end

-- 二次确认弹窗:队伍职业不合理
function XUiDlcRelinkRoom:OpenOccupationTipDialog(callback)
    local title = self._Control:GetClientConfig("TipTitle")
    local data = self._Control:GetClientConfigParams("RoomTeamOccupationNotRationalTipContent")
    local content = data[1] or ""
    local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "RoomTeamOccupationNotRationalTip", }
    self._Control:OpenCommonTipDialog(title, content, nil, callback, extraData)
end

-- 二次确认弹窗:队伍角色评分不满足推荐
function XUiDlcRelinkRoom:OpenCharacterScoreTipDialog(callback)
    local title = self._Control:GetClientConfig("TipTitle")
    local data = self._Control:GetClientConfigParams("RoomTeamEquipAbilityNotRationalTipContent")
    local content = data[1] or ""
    local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "RoomTeamEquipAbilityNotRationalTip", }
    self._Control:OpenCommonTipDialog(title, content, nil, callback, extraData)
end
--endregion

--region 备战阶段
-- 备战阶段按钮状态：备战完成/取消备战/正在前往
function XUiDlcRelinkRoom:RefreshPrepareButtonState()
    -- 锁定阶段（全员确认或倒计时结束）-> 正在前往（置灰）
    if self._Control:IsPrepLocked() then
        self:SwitchButtonRightState(ButtonRightState.Entering)
        if self.BtnEntering then
            self.BtnEntering:SetButtonState(CS.UiButtonState.Disable)
        end
        return
    end

    local isConfirmed = self._Control:IsSelfPrepConfirmed()
    self:SwitchButtonRightState(isConfirmed and ButtonRightState.CancelReadyFight or ButtonRightState.ReadyFight)
end

-- 备战完成（备战阶段，无房主概念）
function XUiDlcRelinkRoom:OnBtnReadyFightClick()
    self._Control:RequestPrepConfirm(true, function()
        self:OnPrepConfirmChanged()
    end)
end

-- 取消备战（备战阶段，无房主概念）
function XUiDlcRelinkRoom:OnBtnCancelReadyFightClick()
    self._Control:RequestPrepConfirm(false, function()
        self:OnPrepConfirmChanged()
    end)
end

-- 备战确认状态变化：按钮与快速切人面板都要跟着变
function XUiDlcRelinkRoom:OnPrepConfirmChanged()
    self:RefreshButtonState()
    self:RefreshFightPanel()
end
--endregion

--region 匹配开关
-- 匹配队友/精准匹配勾选开关（全员可见，仅房主可操作）
function XUiDlcRelinkRoom:RefreshMatchToggle()
    -- 非备战阶段全员可查看匹配设置；训练模式为单机，无匹配概念
    local isVisible = not self._Control:IsTrainingRoomSubMode() and self:GetUiState() == UiState.Normal
    SetActive(self.PanelMatch, isVisible)
    if not isVisible then
        return
    end

    local isSelfLeader = self:IsSelfLeader()

    -- 匹配队友开关：默认已勾选
    local isMatchTeam = self._Control:IsNeedMatchTeammate()
    self.BtnMatchTeam:SetButtonState(isMatchTeam and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    self.BtnMatchTeam:SetTxtColorByGroup(0, isSelfLeader and self._MatchActiveColor or self._MatchInactiveColor)

    -- 精准匹配开关：仅排位子模式出现
    local isRankMode = self._Control:IsRankRoomSubMode()
    self.BtnAccurateMatch.gameObject:SetActiveEx(isRankMode)
    if isRankMode then
        local isExactMatch = self._Control:IsFinalRankingExactMatchEnabled()
        self.BtnAccurateMatch:SetButtonState(isExactMatch and CS.UiButtonState.Select or CS.UiButtonState.Normal)
        self.BtnAccurateMatch:SetTxtColorByGroup(0, isMatchTeam and isSelfLeader and self._MatchActiveColor or self._MatchInactiveColor)
    end
end

-- 匹配队友可操作校验
function XUiDlcRelinkRoom:CheckMatchTeamOperable()
    if XMVCA.XDlcRoom:IsMatching() then
        self._Control:OpenCommonTipCode(XCode.MatchPlayerIsMatching)
        return false
    end
    if not self:IsSelfLeader() then
        self._Control:OpenCommonTipText("RoomBossOnlyHomeownerTip")
        return false
    end
    return true
end

-- 匹配队友勾选（仅房主）
function XUiDlcRelinkRoom:OnBtnMatchTeamClick()
    if not self:CheckMatchTeamOperable() then
        self:RefreshMatchToggle()
        return
    end

    local enable = not self._Control:IsNeedMatchTeammate()
    self._Control:RequestSetNeedMatchTeammate(enable)
end

-- 精准匹配开启条件，权限与匹配状态由 CheckMatchTeamOperable 统一校验
function XUiDlcRelinkRoom:CheckAccurateMatchOperable()
    -- 需先勾选匹配队友
    if not self._Control:IsNeedMatchTeammate() then
        self._Control:OpenCommonTipText("AccurateMatchNeedMatchTeamTip")
        return false
    end
    -- 队伍存在异段位玩家时不可开启
    if self._Control:HasDiffRankMemberInTeam() then
        self._Control:OpenCommonTipText("AccurateMatchDiffRankTip")
        return false
    end
    return true
end

-- 精准匹配关闭仅跳过开启条件，不能跳过房主权限与匹配状态校验。
function XUiDlcRelinkRoom:OnBtnAccurateMatchClick()
    if not self:CheckMatchTeamOperable() then
        self:RefreshMatchToggle()
        return
    end
    local enable = not self._Control:IsFinalRankingExactMatchEnabled()
    if enable and not self:CheckAccurateMatchOperable() then
        self:RefreshMatchToggle()
        return
    end

    self._Control:RequestFinalRankingSetExactMatch(enable)
end

-- 精准匹配详情浮层
function XUiDlcRelinkRoom:OnBtnDetailClick()
    self:OnShowPanelDetail(self.BtnDetail.transform)
end

-- 显示气泡详情
---@param targetTransform UnityEngine.RectTransform
function XUiDlcRelinkRoom:OnShowPanelDetail(targetTransform)
    XUiDlcRelinkBubbleTip.ShowPanel(self.PanelBubbleDetail, targetTransform, self.BubbleDetail, XUiDlcRelinkBubbleTip.Corner.TopRight)
end

-- 关闭气泡详情
function XUiDlcRelinkRoom:OnBtnDetailCloseClick()
    XUiDlcRelinkBubbleTip.HidePanel(self.PanelBubbleDetail)
end
--endregion

--region 关卡卡片
function XUiDlcRelinkRoom:RefreshPanelBoss()
    if not self.PanelBossNode then
        ---@type XUiPanelDlcRelinkRoomBoss
        self.PanelBossNode = XUiPanelDlcRelinkRoomBoss.New(self.PanelBoss, self)
        self.PanelBossNode:Open()
    end
    self.PanelBossNode:Refresh()
end
--endregion

--region 任务
function XUiDlcRelinkRoom:RefreshBtnTask()
    local taskId = self._Control:GetFirstUnCompleteTaskId()
    local isValid = XTool.IsNumberValid(taskId)
    self.BtnTask:SetDisable(not isValid)
    if isValid then
        local taskConfig = XDataCenter.TaskManager.GetTaskTemplate(taskId)
        self.BtnTask:SetNameByGroup(0, taskConfig and taskConfig.Desc or "")
    end
    local isShowRedPoint = XMVCA.XDlcRelink:CheckAllTaskRedPoint()
    self.BtnTask:ShowReddot(isShowRedPoint)
end

function XUiDlcRelinkRoom:OnBtnTaskClick()
    XLuaUiManager.Open("UiDlcRelinkLvReward")
end
--endregion

--region Banner轮播
function XUiDlcRelinkRoom:InitDot()
    if XTool.IsTableEmpty(self.Tips) then
        SetActive(self.PanelDot, false)
        return
    end
    ---@type UiObject[]
    self.GridDotList = {}
    SetActive(self.PanelDot, true)
    local dotCount = #self.Tips
    for i = 1, dotCount do
        local go = XUiHelper.Instantiate(self.GridDot, self.PanelDot)
        go.gameObject:SetActiveEx(true)
        self.GridDotList[i] = go
    end
end

function XUiDlcRelinkRoom:StartTipsTimer()
    self:StopTipsTimer()

    if XTool.IsTableEmpty(self.Tips) then
        SetActive(self.PanelBanner, false)
        return
    end

    SetActive(self.PanelBanner, true)
    self:RefreshTip()
end

function XUiDlcRelinkRoom:RefreshTip()
    if XTool.UObjIsNil(self.TxtBannerTitle) then
        return
    end
    self.CurrentTipIndex = self:GetNextIndex()
    -- 刷新文本和图片
    self.TxtBannerTitle.text = self.Tips[self.CurrentTipIndex]
    local tipIcon = self.TipIcons[self.CurrentTipIndex] or ""
    self.RImgBanner:SetRawImageEx(tipIcon)
    -- 指示点高亮跟随当前页
    for index, go in pairs(self.GridDotList) do
        local isActive = index == self.CurrentTipIndex
        go:GetObject("ImgOff").gameObject:SetActiveEx(not isActive)
        go:GetObject("ImgOn").gameObject:SetActiveEx(isActive)
    end

    self:PlayBannerTextTween()
end

function XUiDlcRelinkRoom:StopTipsTimer()
    self:StopBannerTextTween()
    self.CurrentTipIndex = -1
end

function XUiDlcRelinkRoom:GetNextIndex()
    local totalTips = #self.Tips
    if totalTips <= 1 then
        return 1
    end
    local nextIndex = self.CurrentTipIndex + 1
    if nextIndex < 1 or nextIndex > totalTips then
        nextIndex = 1
    end
    return nextIndex
end

function XUiDlcRelinkRoom:StopBannerTextTween()
    if self.BannerTextSequence then
        self.BannerTextSequence:Kill()
        self.BannerTextSequence = nil
    end

    if not XTool.UObjIsNil(self.TxtBannerTitle) then
        local textRect = self.TxtBannerTitle.rectTransform
        local position = textRect.anchoredPosition
        textRect.anchoredPosition = CS.UnityEngine.Vector2(self.BannerTextStartX, position.y)
    end
end

-- 在一页的展示时间内完成：左移 → 停顿 → 右移
function XUiDlcRelinkRoom:PlayBannerTextTween()
    self:StopBannerTextTween()

    local text = self.TxtBannerTitle
    if XTool.UObjIsNil(text) then
        return
    end

    local textRect = text.rectTransform
    local maskRect = textRect.parent

    -- 更新文字的自动宽度
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(maskRect)

    local textWidth = XUiHelper.CalcTextWidth(text)
    local maskWidth = maskRect.rect.width
    local startX = self.BannerTextStartX
    local distance = math.max(startX + textWidth - maskWidth, 0)

    local sequence = CS.DG.Tweening.DOTween.Sequence()
    self.BannerTextSequence = sequence

    if maskWidth > 0 and distance > 0 then
        -- 固定速度：距离越长，移动耗时越长
        local moveDuration = distance / self.BannerTextMoveSpeed
        local targetX = startX - distance
        local ease = CS.DG.Tweening.Ease.Linear

        -- 开头停顿
        sequence:AppendInterval(self.BannerTextStartPauseMs / 1000)
        -- 左移，直到末尾完整显示
        sequence:Append(textRect:DOAnchorPosX(targetX, moveDuration):SetEase(ease))
        -- 末尾停顿
        sequence:AppendInterval(self.BannerTextEndPauseMs / 1000)
        -- 右移，回到文字开头
        -- sequence:Append(textRect:DOAnchorPosX(0, moveDuration):SetEase(ease))
    else
        -- 短文案静止展示，沿用原配置的停留时间
        sequence:AppendInterval(self.TipSwitchInterval / 1000)
    end

    sequence:OnComplete(function()
        -- 只响应当前这条播放序列
        if self.BannerTextSequence ~= sequence then
            return
        end

        -- 先清引用，再进入下一条，避免清理逻辑碰到当前序列
        self.BannerTextSequence = nil
        self:RefreshTip()
    end)
end

--endregion

--region 聊天
function XUiDlcRelinkRoom:OnRefreshChatMessage(chatData, receiveTime)
    self:RefreshChatContent(chatData)
    self:RefreshChatGrid(chatData, receiveTime)
end

function XUiDlcRelinkRoom:RefreshChatContent(chatData)
    local senderName = XDataCenter.SocialManager.GetPlayerRemark(chatData.SenderId, chatData.NickName)
    if chatData.MsgType == ChatMsgType.Emoji then
        self.TxtMessageContent.text = string.format("%s:%s", senderName, XUiHelper.GetText("EmojiText"))
    else
        self.TxtMessageContent.text = string.format("%s:%s", senderName, chatData.Content)
    end

    if not string.IsNilOrEmpty(chatData.CustomContent) then
        self.TxtMessageContent.supportRichText = true
    else
        self.TxtMessageContent.supportRichText = false
    end

    if XUiHelper.CalcTextWidth(self.TxtMessageContent) > MAX_CHAT_WIDTH then
        self.TxtMessageContent.text = string.Utf8Sub(self.TxtMessageContent.text, 1, CHAT_SUB_LENGTH) .. [[......]]
    end
end

function XUiDlcRelinkRoom:RefreshChatGrid(chatData, receiveTime)
    local grid = self:GetRoomCharacterByPlayerId(chatData.SenderId)
    if not grid then
        return
    end
    if grid:IsNodeShow() then
        grid:RefreshChat(chatData, receiveTime)
    end
end

function XUiDlcRelinkRoom:OnBtnChatClick()
    if XMVCA.XDlcRoom:IsInRoom() then
        XUiHelper.OpenUiChatServeMain(false, ChatChannelType.Room, ChatChannelType.World)
    else
        XUiHelper.OpenUiChatServeMain(false, ChatChannelType.World)
    end
end
--endregion

--region 房间事件
function XUiDlcRelinkRoom:OnEnterRoom()
    -- 进入房间前需要把之前的缓存清一下
    self:RefreshRoomCharacterBeforeIntoRoom()
    self:OnRefreshRoom()
    self:CheckShowMechanismTeach()
end

function XUiDlcRelinkRoom:OnKickOutRoom()
    self:RefreshRoomCharacterOnLeave()
    self:OnRefreshRoom()
end

function XUiDlcRelinkRoom:OnRefreshRoom()
    self:RefreshUiState()
    self:RefreshRoomAll()
end

function XUiDlcRelinkRoom:OnPlayerEnterRoom(playerId)
    -- 不在本队伍的玩家无需刷新
    if not self:GetEmptyGridByPlayerId(playerId) then
        return
    end
    self:OnRefreshRoom()
end

function XUiDlcRelinkRoom:OnPlayerLeaveRoom(playerIds)
    for _, grid in pairs(self.RoomCharacterGridList) do
        if grid then
            local curPlayerId = grid:GetPlayerId()
            if not XTool.IsNumberValid(curPlayerId) or table.contains(playerIds, curPlayerId) then
                grid:RefreshOnRoomLeave()
            end
        end
    end
    self:OnRefreshRoom()
end

function XUiDlcRelinkRoom:OnPlayerRefresh(playerIds)
    self:OnRefreshRoom()
end

---@param roomData XDlcRoomData
---@param changeFlags { IsWorldIdChange : boolean, IsAutoMatchChange :boolean, IsAbilityChange : boolean }
function XUiDlcRelinkRoom:OnRoomInfoChange(roomData, changeFlags)
    self:OnRefreshRoom()
end

function XUiDlcRelinkRoom:OnBeginMatching()
    self:RefreshButtonState()
end

function XUiDlcRelinkRoom:OnCancelMatching()
    self:RefreshButtonState()
end

-- 匹配请求失败
---@param code number
function XUiDlcRelinkRoom:OnMatchFail(code)
    self._Control:OpenCommonTipCode(code)
    self:RefreshRoomCharacter()
    self:RefreshButtonState()
    self._Control:OnCancelMatching()
end
--endregion

--region 机制教学
function XUiDlcRelinkRoom:CheckShowMechanismTeach()
    if self:IsLoading() then
        return
    end
    -- 引导中不弹
    if XDataCenter.GuideManager.CheckIsInGuide() then
        return
    end
    -- 多选关卡时以首个关卡为准
    local levelIds = self._Control:GetCurrentSelectLevelIds()
    local levelId = levelIds and levelIds[1]
    if not XTool.IsNumberValid(levelId) then
        return
    end
    local teachConfig = self._Control:GetMechanismTeachByLevelId(levelId)
    if not teachConfig then
        return
    end
    XLuaUiManager.Open("UiDlcRelinkPopupTutorial", teachConfig.Id)
end
--endregion

--region 其他入口按钮
function XUiDlcRelinkRoom:OnBtnBackClick()
    -- 匹配中：先二次确认取消匹配
    if XMVCA.XDlcRoom:IsMatching() then
        XMVCA.XDlcRoom:DialogTipCancelMatch()
        return
    end

    local team = XMVCA.XDlcRoom:GetTeam()
    if not team then
        self:CloseAndExitFunction()
        return
    end
    -- 单人小队直接退出，有队友时二次确认
    if team:GetMemberAmount() == 1 then
        XMVCA.XDlcRoom:Quit(handler(self, self.CloseAndExitFunction))
    else
        XMVCA.XDlcRoom:DialogTipQuit(handler(self, self.CloseAndExitFunction))
    end
end

function XUiDlcRelinkRoom:CloseAndExitFunction()
    XMVCA.XFunction:ExitFunction(XFunctionManager.FunctionName.DlcRelink)
    self:Close()
end

function XUiDlcRelinkRoom:OnBtnInviteClick()
    XLuaUiManager.Open("UiDlcRelinkPopupExchangeWheel")
end

function XUiDlcRelinkRoom:OnBtnLeaveClick()
    self._Control:RequestQuitAndCreateRoom(function()
        self:RefreshRoomCharacterOnLeave()
        -- 匹配中时退出房间直接关闭匹配界面
        XLuaUiManager.SafeClose("UiDlcRelinkMatching")
    end)
end

function XUiDlcRelinkRoom:OnBtnEncyclopediaClick()
    XLuaUiManager.Open("UiDlcRelinkEncyclopedia")
end

function XUiDlcRelinkRoom:OnBtnRankClick()
    XLuaUiManager.Open("UiDlcRelinkRank")
end

-- 背包按钮
function XUiDlcRelinkRoom:OnBtnBackpackClick()
    XLuaUiManager.Open("UiDlcRelinkPopupDropBag")
end
--endregion

--region UI事件注册
function XUiDlcRelinkRoom:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
    self.BtnTask:AddEventListener(handler(self, self.OnBtnTaskClick))
    self.BtnChat:AddEventListener(handler(self, self.OnBtnChatClick))
    self.BtnFightChat:AddEventListener(handler(self, self.OnBtnChatClick))
    self.BtnInvite:AddEventListener(handler(self, self.OnBtnInviteClick))
    self.BtnFight:AddEventListener(handler(self, self.OnBtnFightClick), true, true, 0.5)
    self.BtnMatch:AddEventListener(handler(self, self.OnBtnMatchClick), true, true, 0.5)
    self.BtnMatching:AddEventListener(handler(self, self.OnBtnMatchingClick), true, true, 0.5)
    self.BtnReady:AddEventListener(handler(self, self.OnBtnReadyClick), true, true, 0.2)
    self.BtnReadyFight:AddEventListener(handler(self, self.OnBtnReadyFightClick), true, true, 0.5)
    self.BtnCancelReady:AddEventListener(handler(self, self.OnBtnCancelReadyClick), true, true, 0.2)
    self.BtnCancelReadyFight:AddEventListener(handler(self, self.OnBtnCancelReadyFightClick), true, true, 0.5)
    self.BtnLeave:AddEventListener(handler(self, self.OnBtnLeaveClick), true, true, 0.5)
    self.BtnEncyclopedia:AddEventListener(handler(self, self.OnBtnEncyclopediaClick))
    self.BtnRank:AddEventListener(handler(self, self.OnBtnRankClick))
    self.BtnBackpack:AddEventListener(handler(self, self.OnBtnBackpackClick))
    self.BtnMatchTeam:AddEventListener(handler(self, self.OnBtnMatchTeamClick), true, true, 0.5)
    self.BtnAccurateMatch:AddEventListener(handler(self, self.OnBtnAccurateMatchClick), true, true, 0.5)
    self.BtnDetail:AddEventListener(handler(self, self.OnBtnDetailClick))
    self.BtnDetailClose:AddEventListener(handler(self, self.OnBtnDetailCloseClick))
    self:BindHelpBtn(self.BtnHelp, self._Control:GetClientConfig("HelpKey"))
end
--endregion

--region 背景音乐
function XUiDlcRelinkRoom:PlayBgMusic()
    if self.AudioPlayer then
        local isPrepareStage = self._Control:IsInPrepProcess()
        self.AudioPlayer:PlayByKeyName(isPrepareStage and "Ready" or "Main")
    end
end
--endregion

--region 其它
function XUiDlcRelinkRoom:CheckCanOpenOtherFunction()
    return self._Control:CheckCanOpenOtherFunction()
end
--endregion

return XUiDlcRelinkRoom
