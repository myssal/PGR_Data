-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictTopView : XUiNode 预测顶部视图（顶部控制/帮助/赛事名/倒计时/支持率/选中角色名）
---@field TopControlWhite UnityEngine.RectTransform 顶部控制（返回/主界面）挂载点
---@field BtnHelp XUiComponent.XUiButtonExt 帮助按钮
---@field TxtMatchName UnityEngine.UI.Text 赛事名
---@field TxtTimeLeft UnityEngine.UI.Text 预测剩余时间
---@field TxtSupportDesc UnityEngine.UI.Text 支持率前缀文案（prefab 静态，代码不刷）
---@field TxtSupport UnityEngine.UI.Text 当前选中项支持率数值
---@field PanelRoleName UnityEngine.RectTransform 选中角色名容器（队伍态复用：队名）
---@field TxtMemberName UnityEngine.UI.Text 选中角色名（队伍态=队名）
---@field PanelFail UnityEngine.RectTransform 选中角色淘汰标记（预测已被淘汰的角色）
-- ======== AUTO FIELDS END ========
---@field Parent XUiRacePredict
---@field _Control XRaceControl
local XUiRacePredictTopView = XClass(XUiNode, "XUiRacePredictTopView")

function XUiRacePredictTopView:OnStart()
    self:InitComponents()
end

function XUiRacePredictTopView:OnEnable()
    self:_SetEvent(true)
    self:Refresh()
    self:_RefreshTimeLeft()
end

function XUiRacePredictTopView:OnDisable()
    self:_SetEvent(false)
end

---按钮与顶部控制初始化（BindHelpBtn 为 XLuaUi 基类 API，经 Parent 宿主绑定本视图按钮）
function XUiRacePredictTopView:InitComponents()
    self.Parent:BindHelpBtn(self.BtnHelp, "RaceSingleGuessHelp")
    --顶部控制 rootUi 需 XLuaUi 宿主（返回/主界面回调依赖）
    XUiHelper.NewPanelTopControl(self.Parent, self.TopControlWhite)
end

---region event

---事件增删统一收口（A17）：自持秒级轮询刷倒计时；监听选中 UI 事件（类型/候选选项）刷角色名/支持率
---@param flag boolean
function XUiRacePredictTopView:_SetEvent(flag)
    local EventId = XMVCA.XRace.EventIds
    if flag then
        XScheduleManagerPro.ScheduleForever(XUiRacePredictTopView._OnTickScheduleCb, self, XScheduleManagerPro.SECOND)
        self:AddUIEventListener(EventId.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._OnPredictSelectionChanged, self)
        self:AddUIEventListener(EventId.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, self._OnPredictSelectionChanged, self)
    else
        XScheduleManagerPro.UnSchedule(XUiRacePredictTopView._OnTickScheduleCb, self)
        self:RemoveUIEventListener(EventId.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._OnPredictSelectionChanged, self)
        self:RemoveUIEventListener(EventId.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, self._OnPredictSelectionChanged, self)
    end
end

---秒级轮询：自读剩余时间刷新倒计时（数据源与原主界面每秒读法同源）
function XUiRacePredictTopView._OnTickScheduleCb(self)
    self:_RefreshTimeLeft()
end

---选中写入完成通知（类型切换/候选选项选中）：经 PredictControl 统一读接口取当前选中，刷名称（角色名/队名·底板红蓝）/徽标/淘汰标记/支持率
function XUiRacePredictTopView:_OnPredictSelectionChanged()
    local predictControl = self._Control:GetPredictControl()
    local _, _, chooseId = predictControl:GetCurSelection()
    local isCharacter = predictControl:GetCurOptionType() == XMVCA.XRace.Enum.VoteType.Character and chooseId
    local isTeam = predictControl:GetCurOptionType() == XMVCA.XRace.Enum.VoteType.Team and chooseId
    if isCharacter then
        self:_ShowRoleName(chooseId)
        self.PanelFail.gameObject:SetActiveEx(self._Control:IsCharacterObsoleteNow(chooseId))
    elseif isTeam then
        self:_ShowTeamName(chooseId)
        self.PanelFail.gameObject:SetActiveEx(false)
    else
        self:_HideName()
        self.PanelFail.gameObject:SetActiveEx(false)
    end
    if chooseId then
        self:_SetSupportRate(predictControl:GetCurGuessVotingRate(chooseId))
    end
end

---endregion

---region 外部接口

function XUiRacePredictTopView:Refresh()
    local roundInfo = self._Control:GetCurRoundInfo()
    if roundInfo and roundInfo.Round then
        self:_SetMatchName(roundInfo.Round.Name, roundInfo.Round.SubTitle)
    end
end

---endregion

---region 私有

---刷新倒计时（Guess 态剩余/已结束）
function XUiRacePredictTopView:_RefreshTimeLeft()
    local roundInfo = self._Control:GetCurRoundInfo()
    if not roundInfo then
        return
    end
    if roundInfo.State == XEnumConst.Race.RoundState.Guess then
        self:_SetTimeLeft(XUiHelper.GetText("RaceMatchTimeLeft", XUiHelper.GetTime(roundInfo.LeftTime, XUiHelper.TimeFormatType.CHATEMOJITIMER)))
    else
        self:_SetTimeLeft(XUiHelper.GetText("RaceGuessBtn3")) --预测已结束
    end
end

---设置赛事名（带副标题时"名·副标题"拼接）
---@param name string
---@param subTitle string|nil
function XUiRacePredictTopView:_SetMatchName(name, subTitle)
    if string.IsNilOrEmpty(subTitle) then
        self.TxtMatchName.text = name
    else
        self.TxtMatchName.text = string.format("%s·%s", name, subTitle)
    end
end

---设置预测剩余时间文本
---@param text string
function XUiRacePredictTopView:_SetTimeLeft(text)
    self.TxtTimeLeft.text = text
end

---设置当前选中项支持率（无效值显示 -%）
---@param rate number|nil
function XUiRacePredictTopView:_SetSupportRate(rate)
    --前缀文案由 TxtSupportDesc 静态呈现，此处只填数值
    if XTool.IsNumberValid(rate) then
        self.TxtSupport.text = string.format("%s%%", rate)
    else
        self.TxtSupport.text = "-%"
    end
end

---显示选中角色名（底板按角色所属队红蓝染色）
---@param roleId number
function XUiRacePredictTopView:_ShowRoleName(roleId)
    self.PanelRoleName.gameObject:SetActiveEx(true)
    local roleCfg = self._Control:GetRaceCharacterById(roleId)
    self.TxtMemberName.text = roleCfg.Name
    local teamColor = self._Control:GetTeamColorByCharacterId(roleId)
    self.TxtMemberName.color = teamColor
end

---显示选中队伍名（底板按队伍红蓝染色）+徽标
---@param teamId number
function XUiRacePredictTopView:_ShowTeamName(teamId)
    self.PanelRoleName.gameObject:SetActiveEx(true)
    --队伍表在 ConfigControl（经根 Control 链式取，A16）
    local teamCfg = self._Control:GetConfigControl():GetRaceTeamById(teamId)
    self.TxtMemberName.text = teamCfg and teamCfg.Name or ""
    if teamCfg then
        local XRaceEnum = XMVCA.XRace.Enum
        local colorHex = teamCfg.Id == XRaceEnum.TeamColor.Red and XRaceEnum.TeamDisplayColor.Red
                or teamCfg.Id == XRaceEnum.TeamColor.Blue and XRaceEnum.TeamDisplayColor.Blue
        local teamColor = XUiHelper.Hexcolor2Color(colorHex)
        self.TxtMemberName.color = teamColor
    end
end

---隐藏选中名称（角色名/队名共用容器）
function XUiRacePredictTopView:_HideName()
    self.PanelRoleName.gameObject:SetActiveEx(false)
end

---endregion

return XUiRacePredictTopView
