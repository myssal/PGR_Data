-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceMainBottomView : XUiNode 主界面底部视图（功能入口/投票按钮状态/红点/任务气泡/聊天窗位，自消化刷新）
---@field BtnGoVote XUiComponent.XUiButton 去投票按钮（单场预测入口）
---@field BtnRank XUiComponent.XUiButton 排行榜按钮
---@field BtnShop XUiComponent.XUiButton 商店按钮
---@field BtnEventRecord XUiComponent.XUiButton 小报列表入口
---@field GoPanelChat UnityEngine.RectTransform 聊天窗容器（功能待接）
---@field PanelTaskReward UiObject 任务奖励面板挂载点
---@field TxtMessageContent UnityEngine.UI.Text 聊天预览
---@field BtnChat XUiComponent.XUiButton 聊天按钮
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRaceMain
---@field _Control XRaceControl
---@field private _TaskReward XUiPanelRaceTaskBubble 任务奖励气泡面板
---@field private _EventRecordControl XRaceEventRecordControl 赛事聊天预览与小报红点接口
local XUiRaceMainBottomView = XClass(XUiNode, "XUiRaceMainBottomView")

function XUiRaceMainBottomView:OnStart()
    self._EventRecordControl = self._Control:GetEventRecordControl()
    self.TxtMessageContent.text = ""
    self:_BuildUIEvent(true)
    --TaskBubble 经 Parent._ActivityConfig 读展示道具，此处备一份
    self._ActivityConfig = self._Control:GetCurrentConfig()
    self._TaskReward = require("XUi/XUiRace/Main/XUiPanelRaceTaskBubble").New(self.PanelTaskReward, self)
    self:_Refresh()
end

function XUiRaceMainBottomView:OnEnable()
    self:_SetEvent(true)
    self:_Refresh()
    self:_RefreshChatContent()
end

function XUiRaceMainBottomView:OnDisable()
    self:_SetEvent(false)
end

function XUiRaceMainBottomView:OnDestroy()
    self:_BuildUIEvent(false)
end

--region ui event

---按钮事件绑定收口（生命周期式，OnStart 建/OnDestroy 收）
---@param flag boolean
function XUiRaceMainBottomView:_BuildUIEvent(flag)
    if flag then
        self.BtnGoVote:AddLuaEventListener(self._OnBtnGoVoteClick, self)
        self.BtnRank:AddLuaEventListener(self._OnBtnRankClick, self)
        self.BtnShop:AddLuaEventListener(self._OnBtnShopClick, self)
        self.BtnEventRecord:AddLuaEventListener(self._OnBtnEventRecordClick, self)
        self.BtnChat:AddLuaEventListener(self._OnBtnChatClick, self)
    else
        self.BtnGoVote:RemoveLuaEventListener()
        self.BtnRank:RemoveLuaEventListener()
        self.BtnShop:RemoveLuaEventListener()
        self.BtnEventRecord:RemoveLuaEventListener()
        self.BtnChat:RemoveLuaEventListener()
    end
end

function XUiRaceMainBottomView:_OnBtnGoVoteClick()
    local dontGainRoundId = self._Control:GetDontViewedRoundId()
    if dontGainRoundId then
        -- 领取预测奖励；若较早场次尚未拉过单场明细，先补拉结果再打开结算界面
        if self._Control:IsExistGuessResultData(dontGainRoundId) then
            self._Control:SetSettleParam(false)
            XLuaUiManager.Open("UiRaceFightPredictSettlement", dontGainRoundId)
        else
            self._Control:RequestGuessSingleRoundResult(dontGainRoundId, function()
                if XTool.UObjIsNil(self.GameObject) or not self:IsNodeShow() then
                    return
                end
                self._Control:SetSettleParam(false)
                XLuaUiManager.Open("UiRaceFightPredictSettlement", dontGainRoundId)
            end)
        end
        return
    end
    local state = self._Control:GetCurRoundInfo().State
    if state == XEnumConst.Race.RoundState.End then
        -- 全部比赛都结束
        return
    end
    if state == XEnumConst.Race.RoundState.InProgress then
        -- 比赛进行中
        local roundId = self._Control:GetCurRound()
        self._Control:EnterGame(roundId, XEnumConst.Race.GameMode.LiveStream)
        return
    end
    self._Control:RequestCurRoundSupportRate(function()
        XLuaUiManager.Open("UiRacePredict")
    end)
end

function XUiRaceMainBottomView:_OnBtnRankClick()
    self._Control:OpenRankUi()
end

function XUiRaceMainBottomView:_OnBtnShopClick()
    XLuaUiManager.Open("UiRaceMissionShop")
end

---打开小报列表界面，可按日期页签翻看历史场次
function XUiRaceMainBottomView:_OnBtnEventRecordClick()
    XLuaUiManager.Open("UiRacePopupEventRecord")
end

function XUiRaceMainBottomView:_OnBtnChatClick()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.SocialChat) then
        return
    end
    if not XDataCenter.ChatManager.CheckChatChannelOpenByType(ChatChannelType.Activity, true) then
        return
    end
    XUiHelper.OpenUiChatServeMain(false, {
        ChannelType = ChatChannelType.Activity,
    })
end

--endregion

--region event

---事件增删统一收口（A17）：秒级自轮询（投票按钮态/红点/任务气泡）+ 预测结果回包（立即刷，不等下一秒轮询）
---小报数据更新事件挂在小报Control自己的总线上，与挂在主Control上的预测回包不是同一个派发源
---@param flag boolean
function XUiRaceMainBottomView:_SetEvent(flag)
    local eventId = XMVCA.XRace.EventIds.EVENT_REPLY_GUESS_ROUND
    local recordEventId = XMVCA.XRace.EventIds.EVENT_VIEW_REFRESH_EVENT_RECORD
    if flag then
        XScheduleManagerPro.ScheduleForever(XUiRaceMainBottomView._OnTickScheduleCb, self, XScheduleManagerPro.SECOND)
        self._Control:AddEventListener(eventId, self._OnGuessReply, self)
        self._EventRecordControl:AddEventListener(recordEventId, self._OnEventRecordUpdated, self)
        XEventManager.AddEventListener(XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, self._RefreshChatContent, self)
    else
        XScheduleManagerPro.UnSchedule(XUiRaceMainBottomView._OnTickScheduleCb, self)
        self._Control:RemoveEventListener(eventId, self._OnGuessReply, self)
        self._EventRecordControl:RemoveEventListener(recordEventId, self._OnEventRecordUpdated, self)
        XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_RECEIVE_ACTIVITY_MSG, self._RefreshChatContent, self)
    end
end

---单场预测结果回包：立即刷新红点与按钮态
function XUiRaceMainBottomView:_OnGuessReply()
    self:_Refresh()
end

---小报数据入库：只刷小报红点
---该事件由小报回包驱动、频次随各处拉取调用方变化，不做整体刷新
function XUiRaceMainBottomView:_OnEventRecordUpdated()
    self:_RefreshEventRecordRedPoint()
end

--endregion

--region 私有

function XUiRaceMainBottomView:_RefreshChatContent()
    self.TxtMessageContent.text = self._EventRecordControl:GetLatestChatPreviewText()
end

---秒级轮询入口
function XUiRaceMainBottomView._OnTickScheduleCb(self)
    self:_Refresh()
end

---自刷新：任务气泡/投票按钮态（竞猜中/进行中/已结束/奖励待领四态）/商店与投票红点
function XUiRaceMainBottomView:_Refresh()
    self._TaskReward:Update()

    local roundState = XEnumConst.Race.RoundState
    local state = self._Control:GetCurRoundInfo().State
    local unclaimedRoundId = self._Control:GetDontViewedRoundId()
    local isShowGuessProgress = false
    if unclaimedRoundId then
        -- 优先领奖/查看未看结算，与 _OnBtnGoVoteClick 点击顺序保持一致
        self.BtnGoVote:SetNameByGroup(0, XUiHelper.GetText("RaceOneGuessState3"))
    elseif state == roundState.InProgress then
        self.BtnGoVote:SetNameByGroup(0, XUiHelper.GetText("RaceOneGuessState2"))
    elseif state == roundState.Guess then
        local cur, total = self._Control:GetCurRoundGuessProgress()
        self.BtnGoVote:SetNameByGroup(0, XUiHelper.GetText("RaceOneGuessState1"))
        self.BtnGoVote:SetNameByGroup(1, string.format("%s/%s", cur, total))
        isShowGuessProgress = true
    elseif state == roundState.End then
        self.BtnGoVote:SetNameByGroup(0, XUiHelper.GetText("RaceOneGuessState4"))
    end
    self.BtnGoVote:SetSpriteVisible(isShowGuessProgress)

    local isTaskRed = XMVCA.XRace:CheckTaskRedPoint()
    self.BtnShop:ShowReddot(isTaskRed)

    local isRoundRed = XMVCA.XRace:CheckRoundGuessRedPoint()
    self.BtnGoVote:ShowReddot(isRoundRed)

    self:_RefreshEventRecordRedPoint()
end

---小报入口红点：有任意场次的当前可看内容未读就亮
---小报数据更新时事件驱动即时刷新，此处随整体刷新兜底，覆盖打开界面首帧与秒级轮询
function XUiRaceMainBottomView:_RefreshEventRecordRedPoint()
    self.BtnEventRecord:ShowReddot(self._EventRecordControl:IsShowAnyRedPoint())
end

--endregion

return XUiRaceMainBottomView
