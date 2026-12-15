-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictChooseOptionView : XUiNode 投票候选列表（二期两类：支持选手=角色列表 / 支持队伍=队伍列表）
---@field GoListRole UiObject 角色列表容器
---@field GoListTeam UiObject 队伍列表容器
---@field GridMemberCell UiObject 角色格子模板
---@field GridTeamCellRed UiObject 队伍格-红队模板（只填红队，按 TeamColor 匹配）
---@field GridTeamCellBlue UiObject 队伍格-蓝队模板（只填蓝队，按 TeamColor 匹配）
---@field GoRedTeanTag UnityEngine.RectTransform 红队标签（切队伍态时显示）
---@field GoBlueTeanTag UnityEngine.RectTransform 蓝队标签（切队伍态时显示）
---@field TxtChooseTips UnityEngine.UI.Text 候选提示文本（容器常显，显隐不走代码）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRacePredict
---@field _Control XRaceControl
---@field private _RoleGrids XUiRacePredictCharOptionCell[]
---@field private _TeamRedGrid XUiRacePredictTeamOptionCell 红队格实例
---@field private _TeamBlueGrid XUiRacePredictTeamOptionCell 蓝队格实例
---@field private _CurGuessId number|nil 当前题目Id（ShowList 时读 Model 存本地，已投兜底查询用）
---@field private _OptionType number|nil 当前候选状态（题目 RaceGuessType 表指出：Character=角色态 / Team=队伍态）
local XUiRacePredictChooseOptionView = XClass(XUiNode, "XUiRacePredictChooseOptionView")

--region 生命周期

function XUiRacePredictChooseOptionView:OnStart()
    if self.GoRedTeanTag then
        self.GoRedTeanTag.gameObject:SetActiveEx(false)
        self.GoBlueTeanTag.gameObject:SetActiveEx(false)
    end 
end

function XUiRacePredictChooseOptionView:OnEnable()
    self:_SetEvent(true)
end

function XUiRacePredictChooseOptionView:OnDisable()
    self:_SetEvent(false)
end

--endregion

--region 事件

---事件增删统一收口（A17）：类型切换自治刷列表；支持率回包重填（格子支持率=建格快照，服务器新数据到达后幂等重填）
---@param flag boolean
function XUiRacePredictChooseOptionView:_SetEvent(flag)
    local eventIds = XMVCA.XRace.EventIds
    if flag then
        self:AddUIEventListener(eventIds.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._OnPredictTypeSelectionChanged, self)
        self:AddUIEventListener(eventIds.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, self._OnOptionSelectionChanged, self)
        self._Control:AddEventListener(eventIds.EVENT_REPLY_SUPPORT_RATE_ROUND, self._OnSupportRateReply, self)
    else
        self:RemoveUIEventListener(eventIds.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._OnPredictTypeSelectionChanged, self)
        self:RemoveUIEventListener(eventIds.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, self._OnOptionSelectionChanged, self)
        self._Control:RemoveEventListener(eventIds.EVENT_REPLY_SUPPORT_RATE_ROUND, self._OnSupportRateReply, self)
    end
end

---候选选项选中变化：队伍标签跟选中刷（红蓝只显选中队）
function XUiRacePredictChooseOptionView:_OnOptionSelectionChanged()
    self:_RefreshTeamTags()
end

---类型切换通知：读 Model 刷新列表
function XUiRacePredictChooseOptionView:_OnPredictTypeSelectionChanged()
    self:_ShowList()
end

---支持率回包：重填当前列表（次序不变，格子幂等刷新支持率与勾）
function XUiRacePredictChooseOptionView:_OnSupportRateReply(isSuccess)
    if not isSuccess then
        return
    end
    self:_ShowList()
end

--endregion

--region 私有

---刷新候选列表（自消化：无参，候选状态与题目经 PredictControl 读 Model 推导）
---按候选态分流列表（选角色→角色列表 / 选队伍→队伍列表；无题或无候选类收起），引导文案=当前题目名
function XUiRacePredictChooseOptionView:_ShowList()
    local predictControl = self._Control:GetPredictControl()
    local _, guessId = predictControl:GetCurSelection()
    local optionType = predictControl:GetCurOptionType()
    self._CurGuessId = guessId
    self._OptionType = optionType
    if guessId and optionType == XMVCA.XRace.Enum.VoteType.Character then
        self:_ShowRoleList()
    elseif guessId and optionType == XMVCA.XRace.Enum.VoteType.Team then
        self:_ShowTeamList()
    else
        self:_HideAllLists()
    end
    self:_ShowGuideTips()
end

--endregion

--region 私有

---引导文案：当前题目名（策划配置，查 RaceGuess 表）
function XUiRacePredictChooseOptionView:_ShowGuideTips()
    local guessCfg = self._CurGuessId and self._Control:GetRaceGuessById(self._CurGuessId)
    self.TxtChooseTips.text = guessCfg and guessCfg.Name or ""
end

---显示角色列表（先全灭再点亮自己；建格一次+每次进入全量重填，次序=ViewModel 初始化定死零排序）
function XUiRacePredictChooseOptionView:_ShowRoleList()
    self:_HideAllLists()
    self.GoListRole.gameObject:SetActiveEx(true)

    --候选列表读 ViewModel（OnEnterPredictUI 初始化）
    local roleIds = self._Control:GetPredictControl():GetGuessOptions(XMVCA.XRace.Enum.VoteType.Character)
    if #roleIds == 0 then
        XLog.Error("XUiRacePredictChooseOptionView: 角色列表为空！")
        return
    end

    if not self._RoleGrids then
        ---@type XUiRacePredictCharOptionCell[]
        self._RoleGrids = {}
        local XUiRacePredictCharOptionCell = require("XUi/XUiRace/Predict/OptionView/XUiRacePredictCharOptionCell")
        XUiHelper.RefreshCustomizedList(self.GridMemberCell.transform.parent, self.GridMemberCell, #roleIds, function(i, go)
            local grid = XUiRacePredictCharOptionCell.New(go, self)
            self._RoleGrids[i] = grid
        end)
    end

    --每次进入全量重填：重读 _CurGuessId/_CurOption（数据+支持率+选中态按 Model 复核；次序不变）
    for i, roleId in ipairs(roleIds) do
        self._RoleGrids[i]:Open()
        self._RoleGrids[i]:SetRoleId(roleId)
    end

    --初始选中：当前槽位选项（进入/切页签时已初始化）＞ 已投带入
    local scrollToRole = select(3, self._Control:GetPredictControl():GetCurSelection()) or self.Parent:GetGuessProjectOption(self._CurGuessId)
    self:_RoleSelect(scrollToRole)
end

---选中指定角色（列表默认/恢复选中：写入 Model+派发，勾由各格监听读 Model 自刷；历史/主界面带入）
function XUiRacePredictChooseOptionView:_RoleSelect(roleId)
    local predictControl = self._Control:GetPredictControl()
    if predictControl:TrySelectOption(roleId) then
        self:DispatchUIEvent(XMVCA.XRace.EventIds.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, roleId)
    end
end

---显示队伍列表（先全灭再点亮自己；建格一次+每次进入全量重填，次序=ViewModel 初始化定死零排序）
---显示队伍列表（红蓝双格必有：红格填红队、蓝格填蓝队——按 TeamColor 匹配填充；位置由模板摆位决定）
function XUiRacePredictChooseOptionView:_ShowTeamList()
    self:_HideAllLists()
    self.GoListTeam.gameObject:SetActiveEx(true)

    --候选列表读 ViewModel（OnEnterPredictUI 初始化；初始选中链用）
    local teamIds = self._Control:GetPredictControl():GetGuessOptions(XMVCA.XRace.Enum.VoteType.Team)

    if not self._TeamRedGrid then
        local XUiRacePredictTeamOptionCell = require("XUi/XUiRace/Predict/OptionView/XUiRacePredictTeamOptionCell")
        self._TeamRedGrid = XUiRacePredictTeamOptionCell.New(self.GridTeamCellRed.transform, self)
        self._TeamBlueGrid = XUiRacePredictTeamOptionCell.New(self.GridTeamCellBlue.transform, self)
    end
    self._TeamRedGrid:Open()
    self._TeamBlueGrid:Open()

    local XRaceEnum = XMVCA.XRace.Enum
    self._TeamRedGrid:SetTeamId(XRaceEnum.TeamColor.Red)
    self._TeamBlueGrid:SetTeamId(XRaceEnum.TeamColor.Blue)

    --初始选中：当前槽位选项（队伍Id语义）＞ 已投带入（协议选项Id→翻译成队伍Id）
    local predictControl = self._Control:GetPredictControl()
    local selectTeamId = select(3, predictControl:GetCurSelection())
    if not selectTeamId then
        local votedOption = self.Parent:GetGuessProjectOption(self._CurGuessId)
        selectTeamId = votedOption and predictControl:GetTeamIdByGuessOption(self._CurGuessId, votedOption) or nil
    end
    self:_TeamSelect(teamIds, selectTeamId)
    --标签按最终选中队伍刷（_TeamSelect 可能默认第一项）
    self:_RefreshTeamTags()
end

---队伍标签按当前选中队伍刷（只显选中队：红选中显红标签/蓝选中显蓝；仅队伍态生效，非队伍态显隐归 _HideAllLists）
function XUiRacePredictChooseOptionView:_RefreshTeamTags()
    -- local predictControl = self._Control:GetPredictControl()
    -- if predictControl:GetCurOptionType() ~= XMVCA.XRace.Enum.VoteType.Team then
    --     return
    -- end
    -- local teamId = select(3, predictControl:GetCurSelection())
    -- local XRaceEnum = XMVCA.XRace.Enum
    -- self.GoRedTeanTag.gameObject:SetActiveEx(false)
    -- self.GoBlueTeanTag.gameObject:SetActiveEx(false)
end

---选中指定队伍（列表默认/恢复选中：写入 Model+派发，勾由各格监听读 Model 自刷；当前选中槽位/已投带入）
---@param teamIds number[] 候选队伍Id列表（未命中时默认第一项）
---@param teamId number|nil
function XUiRacePredictChooseOptionView:_TeamSelect(teamIds, teamId)
    local selectId = teamId
    if selectId then
        local contains = false
        for _, id in ipairs(teamIds) do
            if id == selectId then
                contains = true
                break
            end
        end
        if not contains then
            selectId = nil
        end
    end
    selectId = selectId or teamIds[1]
    local predictControl = self._Control:GetPredictControl()
    if predictControl:TrySelectOption(selectId) then
        self:DispatchUIEvent(XMVCA.XRace.EventIds.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, selectId)
    end
end

---收起全部候选列表
function XUiRacePredictChooseOptionView:_HideAllLists()
    if self._RoleGrids then
        for _, grid in ipairs(self._RoleGrids) do
            grid:Close()
        end
    end
    if self._TeamRedGrid then
        self._TeamRedGrid:Close()
        self._TeamBlueGrid:Close()
    end
    self.GoListRole.gameObject:SetActiveEx(false)
    self.GoListTeam.gameObject:SetActiveEx(false)
    self.GoRedTeanTag.gameObject:SetActiveEx(false)
    self.GoBlueTeanTag.gameObject:SetActiveEx(false)
end

--endregion

return XUiRacePredictChooseOptionView
