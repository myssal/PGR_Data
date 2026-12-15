---@class XUiRacePredict : XLuaUi 单场预测
---@field _Control XRaceControl
---@field GuessToggleListView UiObject 投票切换栏挂载点（原 ListProject 改名节点）
---@field DetailInfoView UiObject 角色详情视图挂载点（聚合 PanelSkill 与 BtnBubbleClose）
---@field _DetailInfoView XUiRacePredictDetailInfoRootView
---@field PanelTopView UiObject 顶部视图挂载点（顶部控制/帮助/赛事名/倒计时/支持率/角色名）
---@field _PanelTopView XUiRacePredictTopView
---@field PanelChooseView UiObject 候选列表挂载点
---@field _PredictChooseView XUiRacePredictChooseOptionView
---@field BtnEventToday XUiComponent.XUiButtonExt 小报热议入口（点击打开今日小报弹窗-赛前；icon/文本/热度标签 TagHot 由 prefab 呈现）
---@field GoPanelChoice UnityEngine.RectTransform 已支持标签容器（选中选手已投票时显示）
---@field TxtChoiceTip UnityEngine.UI.Text 已支持标签文本（动态"已支持/已预测"）
---@field BtnVote XUiComponent.XUiButtonExt 投票按钮（0组=操作文案；置灰视觉由 Disable 态自带）
---@field GoPanelRewardTip UnityEngine.RectTransform 投票奖励提示容器
---@field TxtTip UnityEngine.UI.Text 奖励提示前缀文案（"参与可得/预测正确可得"）
---@field IconCur UnityEngine.UI.Image 奖励货币图标
---@field TxtRewardPreview UnityEngine.UI.Text 奖励数量预览
---@field _3DCamera XUiPanelRace3DCamera
---@field _GuessToggleListView XUiRaceGuessToggleListView
---@field private _IsExitingOnGuessEnd boolean 预测时间结束是否已发起强退（防秒级轮询重复弹窗提示）
local XUiRacePredict = XLuaUiManager.Register(XLuaUi, "UiRacePredict")

local RoundState = XEnumConst.Race.RoundState
local EventRecordTodayUiName = "UiRacePopupEventRecordToday"
local ChatUiName = "UiChatServeMain"


function XUiRacePredict:OnAwake()
    self:_BuildUIEvent(true)
end

function XUiRacePredict:OnStart()
    self._PredictControl = self._Control:GetPredictControl()
    self._RoundId = self._Control:GetCurRound()
    self._PredictControl:OnEnterPredictUI(self._RoundId)


    self._PanelTopView = require("XUi/XUiRace/Predict/XUiRacePredictTopView").New(self.PanelTopView, self)
    self._PredictChooseView = require("XUi/XUiRace/Predict/OptionView/XUiRacePredictChooseOptionView").New(self.PanelChooseView, self)
    self._3DCamera = require("XUi/XUiRace/Panel/XUiPanelRace3DCamera").New(self.UiModelGo.transform, self, XEnumConst.Race.SceneType.Predict)
    self._GuessToggleListView = require("XUi/XUiRace/Predict/PredictTypeToggleListView/XUiRaceGuessToggleListView").New(self.GuessToggleListView, self, self._RoundId)
    self._DetailInfoView = require("XUi/XUiRace/Predict/DetailView/XUiRacePredictDetailInfoRootView").New(self.DetailInfoView, self)
    self._3DCamera:LoadOption()

    self:PlayPlatformUp()
end

function XUiRacePredict:OnGetEvents()
    return { CS.XEventId.EVENT_UI_ALLOWOPERATE }
end

function XUiRacePredict:OnNotify(evt, ui)
    if evt == CS.XEventId.EVENT_UI_ALLOWOPERATE and ui == self.Ui then
        self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_VIEW_PREDICT_ALLOW_OPERATE)
    end
end

function XUiRacePredict:OnEnable()
    self._IsExitingOnGuessEnd = false
    self:_SetEvent(true)

    local initVoteType = self._PredictControl:GetCurSelection()
    if initVoteType then
        self:DispatchUIEvent(XMVCA.XRace.EventIds.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, initVoteType)
    end
    --进入本页面查最新小报的赛前有没有看过，没看过就弹出，判定都在Control里
    self._Control:CheckPredictAutoPopup()
end

function XUiRacePredict:OnDisable()
    self:_SetEvent(false)
    self._Control:ResetAutoPredictRecordState()
    self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_VIEW_PREDICT_DISABLE)
end

function XUiRacePredict:OnDestroy()
    self:_BuildUIEvent(false)
    self._Control:GetPredictControl():ResetSelection()
end


--region ui事件
function XUiRacePredict:_BuildUIEvent(flag)
    if flag then
        self.BtnVote:AddLuaEventListener(self._OnBtnGuessClick, self)
        self.BtnEventToday:AddLuaEventListener(self._OnBtnEventTodayClick, self)
    else
        self.BtnVote:RemoveLuaEventListener()
        self.BtnEventToday:RemoveLuaEventListener()
    end
end

---小报热议入口：打开本预测页面对应场次的小报，初始定位在赛前
---赛后内容若已下发同样一并展示，只是不作为初始落点
function XUiRacePredict:_OnBtnEventTodayClick()
    XLuaUiManager.Open(EventRecordTodayUiName, true, nil, self._RoundId)
end

function XUiRacePredict:_OnBtnGuessClick()
    if self._Control:GetGuessProjectOption(self._RoundId, self._CurGuessId) == self:_GetSubmitOptionId() then
        return --已预测
    end
    if not self._PredictControl:IsInGuessTime() then
        self._Control:OpenTip("RaceGuessFailTip")
        self:_UpdatePredictBtn() --刷成置灰"投票已结束"
        return
    end
    local option = self:_GetSubmitOptionId() or 0
    local roleId, optionId
    if self._PredictControl:GetCurOptionType() == XMVCA.XRace.Enum.VoteType.Character then
        roleId, optionId = option, 0
    else
        roleId, optionId = 0, option
    end
    self._Control:GetNetWorkControl():SendGuessSingleRoundRequest(self._CurGuessId, roleId, optionId)
end

--endregion

--region 事件

---@param flag boolean
function XUiRacePredict:_SetEvent(flag)
    local EventId = XMVCA.XRace.EventIds
    if flag then
        self:AddUIEventListener(EventId.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._OnPredictSelectionChanged, self)
        self:AddUIEventListener(EventId.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, self._OnOptionSelectionChanged, self)
        self._Control:AddEventListener(EventId.EVENT_REPLY_GUESS_ROUND, self._OnGuessReply, self)
        self._Control:AddEventListener(EventId.EVENT_REPLY_GUESS_GLOBAL, self._OnGuessReply, self)
        --秒级轮询：活动结束处理/预测时间外踢回/轮次数据刷新（随事件生命周期起停）
        XScheduleManagerPro.ScheduleForever(XUiRacePredict._OnTickScheduleCb, self, XScheduleManagerPro.SECOND)
    else
        self:RemoveUIEventListener(EventId.EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED, self._OnPredictSelectionChanged, self)
        self:RemoveUIEventListener(EventId.EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED, self._OnOptionSelectionChanged, self)
        self._Control:RemoveEventListener(EventId.EVENT_REPLY_GUESS_ROUND, self._OnGuessReply, self)
        self._Control:RemoveEventListener(EventId.EVENT_REPLY_GUESS_GLOBAL, self._OnGuessReply, self)
        XScheduleManagerPro.UnSchedule(XUiRacePredict._OnTickScheduleCb, self)
        self:_RemoverHudTimer()
    end
end


---@param voteType number XRaceEnum.VoteType（页签）
function XUiRacePredict:_OnPredictSelectionChanged(voteType)
    local predictControl = self._PredictControl
    local _, guessId = predictControl:GetCurSelection()
    if guessId and self._CurGuessId == guessId then
        return
    end
    self._CurGuessId = guessId
    local optionType = predictControl:GetCurOptionType()
    self._IsTabRole = optionType == XMVCA.XRace.Enum.VoteType.Character

    if guessId then
        self._Control:SetEnterGuess(self._RoundId, guessId)
    end
    --类型切换显式刷按钮与奖励提示（页签文案/题目奖励随类型变）
    self:_UpdatePredictBtn()
    self:_OnOptionSelectionChanged()
end

---候选选项（角色/队伍）选中写入完成通知：读取 PredictControl 刷新主展示/详情/相机/HUD
---单向流：写入方（候选格子）已写 Model 并派发；本方法只读不写（分支按候选状态判，与页签无关）
---@param chooseId number 角色Id或队伍Id
function XUiRacePredict:_OnOptionSelectionChanged(chooseId)
    local predictControl = self._PredictControl
    local _, guessId, optionId = predictControl:GetCurSelection()
    local optionType = predictControl:GetCurOptionType()
    self._3DCamera:SetPredictTeamEffect(optionType == XMVCA.XRace.Enum.VoteType.Team and optionId or nil)
    self:_RemoverHudTimer()
    if optionType == XMVCA.XRace.Enum.VoteType.Character then
        --角色态：角色无条件显示（先恢复节点显+收 Option；槽位有选项再 LookAt 聚焦重载）
        self._3DCamera:SetModelActive(true)
        self._3DCamera:SetOptionActive(false)
        if optionId then
            self._3DCamera:LookAt(optionId)
            XScheduleManagerPro.ScheduleForever(self._OnUpdateHudScheduleCb, self, 10)
            self._3DCamera:PlayRoleEffect()
        end
    elseif optionType == XMVCA.XRace.Enum.VoteType.Team then
        --队伍态：3D 整体隐藏（小人+Option 车全收——选队伍不展示模型；不依赖槽位选项非空）
        self._3DCamera:SetModelActive(false)
        self._3DCamera:SetOptionActive(false)
        self._3DCamera:PlayOptionEffect()
    else
        --其他态（梗项题等无候选态）：恢复角色显示（复活小人模型+收 Option；模型为最近一次 LookAt 加载的）
        self._3DCamera:SetModelActive(true)
        self._3DCamera:SetOptionActive(false)
    end
    self:_UpdateHud() --已支持标签随选中变化立即复核（角色/队伍同用，不依赖 HUD 定时器首拍）
    self:_UpdatePredictBtn()
end

---投票提交回包：成功时刷新操作按钮与已支持标签、拉最新支持率（回包经 SUPPORT_RATE 事件驱动列表重刷）并提示
---@param isSuccess boolean
function XUiRacePredict:_OnGuessReply(isSuccess)
    if not isSuccess then
        return
    end
    self:_UpdatePredictBtn()
    self:_UpdateHud()
    self._Control:GetNetWorkControl():SendCurRoundSupportRateRequest()
    self._Control:OpenTip("RaceGuessSuccessTip")
end

--endregion

--region 外部接口

---投票按钮与奖励提示刷新（单接口收口）：按钮0组=操作文案（页签分文案/已投置灰/结束置灰）
---奖励提示三节点=前缀文案+货币icon+数量（icon 进场刷一次，此处刷文案与数量）；置灰由 Disable 态自带
---文案暂用中文直写（多语言 key 待策划配置后替换）
function XUiRacePredict:_UpdatePredictBtn()
    local activityConfig = self._Control:GetCurrentConfig()
    self.IconCur:SetSprite(XDataCenter.ItemManager.GetItemIcon(activityConfig.ItemId))

    local isSp = self._PredictControl:IsCurGuessOptionHasBeenVoted()
    local guessCfg = self._CurGuessId and self._Control:GetRaceGuessById(self._CurGuessId)
    local rewardNum = guessCfg and guessCfg.RewardNum or 0
    local configControl = self._Control:GetConfigControl()
    self.TxtTip.text = configControl:GetClientConfig(isSp and "PredictRewardCorrectTip" or "PredictRewardParticipateTip")
    self.TxtRewardPreview.text = tostring(rewardNum)

    if not self._PredictControl:IsInGuessTime() then
        self.BtnVote:SetNameByGroup(0, configControl:GetClientConfig("PredictVoteEnded"))
        self.BtnVote:SetButtonState(XUiButtonState.Disable)
        return
    end
    if self._PredictControl:IsCurOptionVoted() then
        self.BtnVote:SetNameByGroup(0, configControl:GetClientConfig(isSp and "PredictVoted" or "PredictSupported"))
        self.BtnVote:SetButtonState(XUiButtonState.Disable)
    else
        self.BtnVote:SetNameByGroup(0, configControl:GetClientConfig(isSp and "PredictVoteCharacter" or "PredictSupportCharacter"))
        self.BtnVote:SetButtonState(XUiButtonState.Normal)
    end
end

---更新已支持标签（选中事件/投票回包/HUD 定时器驱动；判定归 Control，视图只消费显隐与文本）
---文案：当前题=特殊梗项→"已预测"，否则"已支持"
function XUiRacePredict:_UpdateHud()
    local isVoted = self._PredictControl:IsCurOptionVoted()
    self.GoPanelChoice.gameObject:SetActiveEx(isVoted)
    if isVoted then
        local isSp = self._PredictControl:IsCurGuessOptionHasBeenVoted()
        self.TxtChoiceTip.text = self._Control:GetConfigControl():GetClientConfig(isSp and "PredictVoted" or "PredictSupported")
    end
end

function XUiRacePredict:PlayPlatformUp()
    local platform = self.UiSceneInfo.Transform:FindTransform("Racing_BanjiangtaiAni")
    if XTool.UObjIsNil(platform) then
        return
    end
    ---@type UnityEngine.Animator
    local animator = platform:GetComponent(typeof(CS.UnityEngine.Animator))
    if XTool.UObjIsNil(animator) then
        return
    end
    animator:Play("FloorUpLoop")
end

--endregion

--region 私有

---当前选中转协议选项Id（角色态=角色Id直传；队伍态=翻译成竞猜选项Id）
---@return number|nil
function XUiRacePredict:_GetSubmitOptionId()
    local _, _, option = self._PredictControl:GetCurSelection()
    if self._PredictControl:GetCurOptionType() == XMVCA.XRace.Enum.VoteType.Character then
        return option
    end
    return self._PredictControl:GetGuessOptionByTeamId(self._CurGuessId, option)
end

function XUiRacePredict:_RemoverHudTimer()
    XScheduleManagerPro.UnSchedule(self._OnUpdateHudScheduleCb, self)
end

function XUiRacePredict:_OnUpdateHudScheduleCb()
    self:_UpdateHud()
end

---预测时间结束强制退出：先清空小报聊天返回快照并静默移出压在本页上的关联弹窗，再退出自身（不误伤开赛提示）
function XUiRacePredict:_ForceExitOnGuessEnd()
    if self._IsExitingOnGuessEnd then
        return
    end
    self._IsExitingOnGuessEnd = true
    self._Control:OpenTip("RaceGuessFailTip")
    self._Control:GetEventRecordControl():ClearPendingChatReturn()
    if XLuaUiManager.IsUiLoad(ChatUiName) then
        XLuaUiManager.Remove(ChatUiName)
    end
    if XLuaUiManager.IsUiLoad(EventRecordTodayUiName) then
        XLuaUiManager.Remove(EventRecordTodayUiName)
    end
    if XLuaUiManager.IsTopUiShow(self.Name) then
        self:Close()
    else
        XLuaUiManager.Remove(self.Name)
    end
end

---秒级轮询（OnEnable 经 _SetEvent 拉起）：活动结束处理/预测时间外踢回/轮次数据刷新
function XUiRacePredict:_OnTickScheduleCb()
    local endTime = self._Control:GetTime()
    if XTime.GetServerNowTimestamp() >= endTime then
        self._Control:HandleActivityEnd()
        return
    end
    if not self._PredictControl:IsInGuessTime() then
        self:_ForceExitOnGuessEnd()
        return
    end
end

--endregion

return XUiRacePredict
