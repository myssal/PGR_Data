-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightSettlement : XLuaUi 结算
---@field GridData UiObject 结算数据面板
---@field BtnNext XUiComponent.XUiButtonExt 下一步按钮
---@field TxtTitle01 UnityEngine.UI.Text 结算标题（比赛名）
---@field TxtTitle02 UnityEngine.UI.Text 结算副标题
---@field GOPanelTeamTagViewRed UnityEngine.RectTransform 红队标签容器
---@field GOPanelTeamTagViewBlue UnityEngine.RectTransform 蓝队标签容器
---@field TxtTeamNameRed UnityEngine.UI.Text 红队名
---@field TxtMemberRed UnityEngine.UI.Text 红队成员信息
---@field TxtTeamNameBlue UnityEngine.UI.Text 蓝队名
---@field TxtMemberBlue UnityEngine.UI.Text 蓝队成员信息
-- ======== AUTO FIELDS END =====---
---@field _Control XRaceControl
---@field private _3DCamera XUiPanelRace3DCamera
---@field private _ResultRoundId number 结算轮次
---@field private _RoleIds number[] 排名角色列表
---@field private _Timelines UnityEngine.RectTransform[] 已播放的入场动画
---@field private _IsPointsRace boolean 是否积分赛
---@field private _PointGroupId number 积分赛分组
---@field private _IsShowChampion boolean 是否显示冠军
---@field private _NumberTweenInfos table[] 积分插值数据
---@field private _AnimData XRacePointsRaceData 积分赛数据
---@field private _CurIndex number 当前轮次序号
---@field private _Count number 角色数量
---@field private _StaggerQueue XUiRaceFightSettlementRankCellView[] 入场队列
---@field private _StaggerStage number 入场阶段
---@field private _IsRequestingGuessResult boolean 是否正在请求预测结果
---@field private _IsReturnRequested boolean 是否已发起返回跳转
local XUiRaceFightSettlement = XLuaUiManager.Register(XLuaUi, "UiRaceFightSettlement")

function XUiRaceFightSettlement:OnAwake()
    self:_BuildUIEvent(true)
    self.BtnNext.gameObject:SetActive(false)
    -- local tr = self.Transform:Find("SafeAreaContentPane/UiRaceTransition")
    -- if tr then
    --     tr.gameObject:SetActive(false)
    -- end
end

function XUiRaceFightSettlement:OnStart(roundId)
    self._ResultRoundId = roundId
    self._IsReturnRequested = false
    
    self:_Refresh()
end

function XUiRaceFightSettlement:OnEnable()
    self:_SetEvent(true)
end

function XUiRaceFightSettlement:OnDisable()
    self:_SetEvent(false)
    self._IsRequestingGuessResult = false
end

function XUiRaceFightSettlement:OnDestroy()
    self:_BuildUIEvent(false)
    for _, timeLine in pairs(self._Timelines) do
        timeLine:StopTimelineAnimation()
    end
    self:_SetEvent(false)
end

--region ui event

---@param flag boolean
function XUiRaceFightSettlement:_BuildUIEvent(flag)
    if flag then
        self.BtnNext:AddLuaEventListener(self._OnBtnNextClick, self)
    else
        self.BtnNext:RemoveLuaEventListener()
    end
end

function XUiRaceFightSettlement:_OnBtnNextClick()
    if self._IsRequestingGuessResult or self._IsReturnRequested then
        return
    end
    self._IsRequestingGuessResult = true
    self._Control:GetNetWorkControl():SendGuessSingleRoundResultRequest(self._ResultRoundId)
end

--endregion

--region event

---@param flag boolean
function XUiRaceFightSettlement:_SetEvent(flag)
    local eventId = XMVCA.XRace.EventIds.EVENT_REPLY_GUESS_ROUND_RESULT
    if flag then
        self._Control:AddEventListener(eventId, self._OnGuessRoundResultReply, self)
    else
        self._Control:RemoveEventListener(eventId, self._OnGuessRoundResultReply, self)
        XScheduleManagerPro.UnSchedule(XUiRaceFightSettlement._OnShowResultScheduleCb, self)
        XScheduleManagerPro.UnSchedule(XUiRaceFightSettlement._OnShowNextBtnScheduleCb, self)
        XScheduleManagerPro.UnSchedule(XUiRaceFightSettlement._OnPlayNumberAnimScheduleCb, self)
        XScheduleManagerPro.UnSchedule(XUiRaceFightSettlement._OnPlayRankChangeAnimScheduleCb, self)
        XScheduleManagerPro.UnSchedule(XUiRaceFightSettlement._OnStaggerTickScheduleCb, self)
    end
end

---@param isSuccess boolean
---@param roundId number
function XUiRaceFightSettlement:_OnGuessRoundResultReply(isSuccess, roundId)
    if not self._IsRequestingGuessResult or roundId ~= self._ResultRoundId then
        return
    end
    self._IsRequestingGuessResult = false
    if not isSuccess or self._IsReturnRequested or XTool.UObjIsNil(self.GameObject)
        or not self.GameObject.activeInHierarchy then
        return
    end
    self._IsReturnRequested = true
    XLuaUiManager.Open("UiRaceFightPredictSettlement", roundId)
    XLuaUiManager.Remove("UiRaceFightSettlement")
end

--endregion

function XUiRaceFightSettlement:_Refresh()
    local roundCfg = self._Control:GetRaceRoundById(self._ResultRoundId)
    local etcd = self._Control:GetEtcdRoundConfig(self._ResultRoundId)
    local isPointsRace = etcd.TypeId == XEnumConst.Race.Format.PointsRace
    self.TxtTitle01.text = roundCfg.Name
    self.TxtTitle02.text = roundCfg.SubTitle
    self._IsShowChampion = roundCfg.EndShowType == XEnumConst.Race.RankTag.Champion
    self._Timelines = {}
    if isPointsRace then
        local data = self._Control:GetPointsRaceData(etcd.PointGroupId)
        local roundIndex = table.indexof(data:GetRounds(), self._ResultRoundId)
        self._RoleIds = XTool.Clone(data:GetRankRoleIds())
        table.sort(self._RoleIds, function(a, b)
            return data:GetInRoleRank(a, roundIndex) < data:GetInRoleRank(b, roundIndex)
        end)
    else
        local data = self._Control:GetEliminatorData(self._ResultRoundId)
        self._RoleIds = data:GetRankRoleIds()
    end

    self.GridData.gameObject:SetActiveEx(false)
    --黑板：赛果分支数据（延迟展示回调取）
    self._IsPointsRace = isPointsRace
    self._PointGroupId = etcd.PointGroupId
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightSettlement._OnShowResultScheduleCb, self, 1000)
    -- 按键延迟点击
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightSettlement._OnShowNextBtnScheduleCb, self, 2000)

    self._3DCamera = require("XUi/XUiRace/Panel/XUiPanelRace3DCamera").New(self.UiModelGo.transform, self, XEnumConst.Race.SceneType.Settlement)
    self._3DCamera:LookAt(self._RoleIds and self._RoleIds[1])
    self._3DCamera:PlaySettleEffect()

    --按第一名所属队伍二选一显示（胜队名+出场成员名，败队字段隐藏）
    local XRaceEnum = XMVCA.XRace.Enum
    local winTeamCfg = self._Control:GetConfigControl():GetRaceTeamByCharacterId(self._RoleIds[1])
    local isRed = winTeamCfg ~= nil and winTeamCfg.Id == XRaceEnum.TeamColor.Red
    local firstRoleCfg = self._Control:GetConfigControl():GetRaceCharacterById(self._RoleIds[1])
    local memberText = firstRoleCfg.Name
    self.GOPanelTeamTagViewRed.gameObject:SetActiveEx(false)
    self.GOPanelTeamTagViewBlue.gameObject:SetActiveEx(false)
    if isRed then
        self.TxtTeamNameRed.text = winTeamCfg.Name
        self.TxtMemberRed.text = memberText
        self.GOPanelTeamTagViewRed.gameObject:SetActiveEx(true)
    else
        self.TxtTeamNameBlue.text = winTeamCfg.Name
        self.TxtMemberBlue.text = memberText
        self.GOPanelTeamTagViewBlue.gameObject:SetActiveEx(true)
    end

    local endTime = self._Control:GetTime()
    self:SetAutoCloseInfo(endTime, function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
            return
        end
    end)

    self:_PlayPlatformUp()

    --关闭其他弹窗和预测界面
    XLuaUiManager.Remove("UiRaceCourse")
    XLuaUiManager.Remove("UiRaceMemberDetail")
    XLuaUiManager.Remove("UiRacePopupCommon")
    XLuaUiManager.Remove("UiRacePopupResultDetail")
    XLuaUiManager.Remove("UiRacePredict")
    XLuaUiManager.Remove("UiRaceProjectChose")
end

function XUiRaceFightSettlement:_ShowPointsRaceResult(pointGroupId)
    local data = self._Control:GetPointsRaceData(pointGroupId)
    local historyRoleIds = XTool.Clone(self._RoleIds)
    local roundIds = data:GetRounds()
    local curIndex = table.indexof(roundIds, self._ResultRoundId) --当前轮次
    self._NumberTweenInfos = {}

    --1、显示原先积分和增加的积分
    self._Count = #historyRoleIds
    self:_RefreshCustomizedList(historyRoleIds, function(i, roleId, cell)
        local addPoint = data:GetSinglePoint(roleId, curIndex) --当前场次增加的积分
        local point --上一场积分
        if curIndex == 1 then
            point = 0
        else
            point = data:GetSinglePoint(roleId, curIndex - 1)
        end
        cell:FillPoints(addPoint, point)
        table.insert(self._NumberTweenInfos, { addPoint, point, cell })

        --错帧动画（入队逐格弹出）
        self._StaggerQueue = self._StaggerQueue or {}
        table.insert(self._StaggerQueue, cell)
    end)
    --黑板：动画参数 + 队列阶段标记 + 启动消费
    self._AnimData = data
    self._CurIndex = curIndex
    self._StaggerStage = XUiRaceFightSettlement.StaggerStage.Number
    self:_StartStaggerQueue()
end

---播放积分赛数字变化动画
function XUiRaceFightSettlement:_PlayPointsRaceNumberAnim()
    --延迟1s让玩家看清数值（黑板缓存动画参数）
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightSettlement._OnPlayNumberAnimScheduleCb, self, 1000)
end

---再次播放错帧动画
function XUiRaceFightSettlement:_PlayRankChangeAnim()
    --延迟1s让玩家看清数值（黑板取动画参数）
    XScheduleManagerPro.ScheduleOnce(XUiRaceFightSettlement._OnPlayRankChangeAnimScheduleCb, self, 1000)
end

function XUiRaceFightSettlement:_ShowEliminatorResult()
    local data = self._Control:GetEliminatorData(self._ResultRoundId)
    self:_RefreshCustomizedList(self._RoleIds, function(i, roleId, cell)
        local timeStr = self._Control:GetPassTimeStr(data:GetRolePassTime(roleId))
        cell:FillEliminator(timeStr)
        if self._IsShowChampion then
            cell:ShowResultState(false, false, i == 1)
        else
            cell:ShowResultState(data:IsRoleUp(roleId), data:IsRoleDown(roleId), nil)
        end
        --错帧动画（入队逐格弹出）
        self._StaggerQueue = self._StaggerQueue or {}
        table.insert(self._StaggerQueue, cell)
    end)
    self:_StartStaggerQueue()
end

function XUiRaceFightSettlement:_RefreshCustomizedList(roleIds, func)
    local XUiRaceFightSettlementRankCellView = require("XUi/XUiRace/FightSettlement/XUiRaceFightSettlementRankCellView")
    XUiHelper.RefreshCustomizedList(self.GridData.parent, self.GridData, #roleIds, function(i, go)
        local cell = XUiRaceFightSettlementRankCellView.New(go, self)
        cell:Update(i, self:_BuildRankMO(roleIds[i]))
        func(i, roleIds[i], cell)
    end)
end

---组装排行格数据（Cell 纯展示，查表与染色在宿主完成）
---@param roleId number
---@return table { RoleId, Name, Icon, TeamColor }
function XUiRaceFightSettlement:_BuildRankMO(roleId)
    local roleCfg = self._Control:GetRaceCharacterById(roleId)
    local teamConfig = self._Control:GetConfigControl():GetRaceTeamByCharacterId(roleId)
    local teamColor
    if teamConfig then
        local XRaceEnum = XMVCA.XRace.Enum
        local colorHex
        if teamConfig.Id == XRaceEnum.TeamColor.Red then
            colorHex = XRaceEnum.TeamDisplayColor.Red
        elseif teamConfig.Id == XRaceEnum.TeamColor.Blue then
            colorHex = XRaceEnum.TeamDisplayColor.Blue
        end
        if colorHex then
            teamColor = XUiHelper.Hexcolor2Color(colorHex)
        end
    end
    return {
        RoleId = roleId,
        Name = roleCfg.Name,
        Icon = roleCfg.Icon,
        TeamColor = teamColor,
    }
end

function XUiRaceFightSettlement:_PlayPlatformUp()
    local platform = self.UiSceneInfo.Transform:FindTransform("Racing_BanjiangtaiAni")
    if not XTool.UObjIsNil(platform) then
        ---@type UnityEngine.Animator
        local animator = platform:GetComponent(typeof(CS.UnityEngine.Animator))
        if not XTool.UObjIsNil(animator) then
            animator:Play("FloorUpLoop")
        end
    end
end

--region Pro 定时器回调（A23：类级方法+黑板传参，OnDestroy 成对注销）

---赛果延迟展示：按黑板分支显示积分赛/淘汰赛结果
function XUiRaceFightSettlement._OnShowResultScheduleCb(self)
    if self._IsPointsRace then
        self:_ShowPointsRaceResult(self._PointGroupId)
    else
        self:_ShowEliminatorResult()
    end
end

---继续按钮延迟显示
function XUiRaceFightSettlement._OnShowNextBtnScheduleCb(self)
    self.BtnNext.gameObject:SetActive(true)
end

---数字动画延迟回调：逐格数值插值
function XUiRaceFightSettlement._OnPlayNumberAnimScheduleCb(self)
    for i, info in ipairs(self._NumberTweenInfos) do
            local addPoint = info[1]
            local lastPoint = info[2]
            local cell = info[3]
            XUiHelper.Tween(1, function(progress)
                -- 插值计算
                local currentA = math.floor(addPoint - addPoint * progress)
                local currentB = math.floor(lastPoint + addPoint * progress)
                -- 更新UI
                cell.TxtAdd1.text = string.format("+%s", currentA)
                cell.TxtAdd2.text = string.format("+%s", currentA)
                cell.TxtTotal1.text = currentB
                cell.TxtTotal2.text = currentB
            end, function()
                -- 动画结束时，确保数值是最终值
                cell.TxtAdd1.text = ""
                cell.TxtAdd2.text = ""
                cell.TxtTotal1.text = lastPoint + addPoint
                cell.TxtTotal2.text = lastPoint + addPoint
                if i == self._Count then
                    self:_PlayRankChangeAnim()
                end
            end)
        end
end

---排位变化延迟回调：重填列表并重排队列
function XUiRaceFightSettlement._OnPlayRankChangeAnimScheduleCb(self)
    local data, curIndex = self._AnimData, self._CurIndex
    local showPromotion = curIndex == #data:GetRounds() and data:IsGroupEnd()
    self:_RefreshCustomizedList(self._RoleIds, function(i, roleId, cell)
        local point = 0
        for round = 1, curIndex do
            point = point + data:GetSinglePoint(roleId, round)
        end
        -- 只有最后一轮才显示晋升和淘汰
        cell:FillRankChange(point, showPromotion and data:IsRoleUp(roleId), showPromotion and data:IsRoleDown(roleId), showPromotion)
        --错帧动画（入队逐格弹出）
        self._StaggerQueue = self._StaggerQueue or {}
        table.insert(self._StaggerQueue, cell)
    end)
    self._StaggerStage = XUiRaceFightSettlement.StaggerStage.RankChange
    self:_StartStaggerQueue()
end

---错帧队列启动：50ms 间隔逐格弹出
function XUiRaceFightSettlement:_StartStaggerQueue()
    if XTool.IsTableEmpty(self._StaggerQueue) then
        return
    end
    XScheduleManagerPro.ScheduleForever(XUiRaceFightSettlement._OnStaggerTickScheduleCb, self, 50)
end

---错帧单步回调：弹出一格点亮播 Timeline；队尾触发数字动画（首阶段）后自停
function XUiRaceFightSettlement._OnStaggerTickScheduleCb(self)
    local cell = table.remove(self._StaggerQueue, 1)
    if cell == nil then
        XScheduleManagerPro.UnSchedule(XUiRaceFightSettlement._OnStaggerTickScheduleCb, self)
        --首阶段（积分赛首错帧）队空：链数字动画
        if self._StaggerStage == XUiRaceFightSettlement.StaggerStage.Number then
            self:_PlayPointsRaceNumberAnim()
        end
        return
    end
    local timeline = cell:PlayStaggerIn()
    if not XTool.UObjIsNil(timeline) then
        table.insert(self._Timelines, timeline)
    end
end

--endregion

XUiRaceFightSettlement.StaggerStage = {
    Number = 1,      --首次错帧（链尾接数字动画）
    RankChange = 2,  --排位变化错帧
}

return XUiRaceFightSettlement
