local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

---@class XUiActivityEntryRepeatChallenge : XUiActivityEntryBase
---拟战场域 Entry（SignFubenEntryRace 子 Prefab）
---PanelProgress 只展示预热活动多倍奖励，回归双倍（XRegression4）不计入
local XUiActivityEntryRepeatChallenge = XClass(XUiActivityEntryBase, "XUiActivityEntryRepeatChallenge")

--region 虚方法 override

function XUiActivityEntryRepeatChallenge:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    self.TitleTag:SetTimeProvider(handler(self, self._GetLimitedShopRemainTime))
    self.TxtActivityInfo.gameObject:SetActiveEx(true)

    self._TaskGroupId = tonumber(self.Config.SubTableKey) or 0
    self._TaskBtnName = CS.XTextManager.GetText("ActivityCenterNormalMissions")
    self._TaskRedPointKey = self.Config.Id .. ".FuncBtnTask"
end

function XUiActivityEntryRepeatChallenge:OnInitFuncBtn()
    self:GetCommonComp("FuncBtnTask"):RegisterClick(self, self._OnTaskClick)
end

function XUiActivityEntryRepeatChallenge:OnRefreshExtra()
    self:_RefreshMultiReward()
    self:_RefreshTask()
end

function XUiActivityEntryRepeatChallenge:OnHideContent()
    XUiActivityEntryBase.OnHideContent(self)
    self:_UnregisterRedPointGO()
end

function XUiActivityEntryRepeatChallenge:OnGetLuaEvents()
    return { XEventId.EVENT_TASK_SYNC }
end

function XUiActivityEntryRepeatChallenge:OnNotify()
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
    self:_RefreshTask()
end

--endregion

function XUiActivityEntryRepeatChallenge:_GetLimitedShopRemainTime()
    return XTimeUtil.GetLeftTimeByTimeId(self.Config.TemporaryShowTime)
end

--region 预热多倍奖励

function XUiActivityEntryRepeatChallenge:_RefreshMultiReward()
    local manager = XDataCenter.FubenRepeatChallengeManager
    local cfg = manager.IsMultiRewardOpen() and manager.GetMultiRewardActivityCfg()
    local leftTime = cfg and XFunctionManager.GetEndTimeByTimeId(cfg.TimeId) - XTime.GetServerNowTimestamp() or 0
    self.PanelProgress.gameObject:SetActiveEx(leftTime > 0)
    if leftTime <= 0 then
        return
    end

    self.TxtTime.text = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.RPG_MAKER_GAME)
    local remainCount = manager.GetMultiRewardRemainCount()
    self.TxtProgress.text = remainCount == 0 and "0"
        or XUiHelper.GetText("FubenRepeatChallengeDoubleRewardTimes", remainCount, cfg.DailyMultiRewardCount)
end

--endregion

--region 任务按钮

function XUiActivityEntryRepeatChallenge:_RefreshTask()
    ---@type XUiActivityFuncBtnTaskComponent
    local taskComp = self:GetCommonComp("FuncBtnTask")
    local done, total, reddot, timeId = XDataCenter.FubenRepeatChallengeManager.GetTaskGroupProgress(self._TaskGroupId)
    taskComp:Show(total > 0)
    if total <= 0 then
        return
    end

    self:_RegisterRedPointGO()
    local name = self._TaskBtnName
    if done >= total then
        taskComp:ShowCompletedState(name, done, total, reddot)
    elseif XTool.IsNumberValid(timeId) then
        taskComp:ShowTimeLimitState(name, done, total, timeId, reddot)
    else
        taskComp:ShowPermanentState(name, done, total, reddot)
    end
end

function XUiActivityEntryRepeatChallenge:_OnTaskClick()
    XLuaUiManager.Open("UiActivityRepeatchallengeTask", self._TaskGroupId)
end

--endregion

--region 红点 GO 托管（判断在 XActivityRedNodeRepeatChallenge）

function XUiActivityEntryRepeatChallenge:_RegisterRedPointGO()
    if self._ReddotObj then return end
    local btn = self:GetCommonComp("FuncBtnTask"):GetBtn()
    if not btn or not btn.ReddotObj then return end

    local agency = XMVCA.XActivityCenter
    self._ReddotObj = btn.ReddotObj
    agency:RegisterRedPointGO(self._TaskRedPointKey, self._ReddotObj)
    agency:ForceRefreshActivity(self.Config.Id)
end

function XUiActivityEntryRepeatChallenge:_UnregisterRedPointGO()
    if not self._ReddotObj then return end
    XMVCA.XActivityCenter:UnregisterRedPointGO(self._TaskRedPointKey, self._ReddotObj)
    self._ReddotObj = nil
end

--endregion

return XUiActivityEntryRepeatChallenge
