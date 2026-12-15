-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderEnhanceTip : XLuaUi
---@field ImgLvBg UnityEngine.UI.RawImage
---@field TxtEnhanc UnityEngine.UI.Text
---@field TxtEnhancTitle UnityEngine.UI.Text
---@field TxtEnhanceTip UnityEngine.UI.Text
---@field ImgCurrentExp UnityEngine.UI.Image
---@field ImgOldExp UnityEngine.UI.Image
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderEnhanceTip = XLuaUiManager.Register(XLuaUi, "UiHaru2CommanderEnhanceTip")

local SHOW_TIME = 2
local NEW_PROGRESS_DURATION = 0.2
local OLD_PROGRESS_DURATION = 0.5
local LEVEL_PROGRESS_RESET_TIME = 0.55
local ENABLE_PROGRESS_DELAY = 0.5
local FORCE_CLOSE_TIME = 15

function XUiHaru2CommanderEnhanceTip:OnAwake()
end

---@param oldData table 通知前的基础等级、经验和巅峰数据
---@param data NotifyCommanderLevelUpdate 原始等级通知
function XUiHaru2CommanderEnhanceTip:OnStart(oldData, data)
    self._OldData = oldData
    self._NewData = data

    self._ProgressStarted = false
    self._IsQueueAdvanced = false
    self:_Refresh()
    self._IsDisablePlaying = false
    self:PlayAnimation("Enable")

    -- 独立兜底，不随OnDisable清理，避免动画或队列异常导致界面残留
    self._ForceCloseTimerId = XScheduleManager.ScheduleOnce(Handler(self, self._OnForceCloseTimeout),
            FORCE_CLOSE_TIME * XScheduleManager.SECOND)
end

function XUiHaru2CommanderEnhanceTip:OnEnable()
    if self._ProgressStarted or not self._NewData then
        return
    end

    if self._EnableDelayTimerId then
        XScheduleManager.UnSchedule(self._EnableDelayTimerId)
        self._EnableDelayTimerId = nil
    end

    self._EnableDelayTimerId = XScheduleManager.ScheduleOnce(Handler(self, self._OnEnableAnimationComplete),
            ENABLE_PROGRESS_DELAY * XScheduleManager.SECOND)
end

function XUiHaru2CommanderEnhanceTip:_OnEnableAnimationComplete()
    self._EnableDelayTimerId = nil
    self:_StartProgress()
end

function XUiHaru2CommanderEnhanceTip:_StartProgress()
    if self._ProgressStarted or not self._NewData then
        return
    end

    if self._OldExpRatio == nil or self._NewExpRatio == nil then
        self:_Refresh()
    end

    if self._ProgressTweenId then
        self:StopTweener(self._ProgressTweenId)
        self._ProgressTweenId = nil
    end

    if self._OldProgressTweenId then
        self:StopTweener(self._OldProgressTweenId)
        self._OldProgressTweenId = nil
    end

    self._ProgressStarted = true
    self._ProgressTargetRatio = self._IsPeakLevelUp and 1 or self._NewExpRatio
    self._ProgressTweenId = self:Tween(NEW_PROGRESS_DURATION, function(time)
        self.ImgCurrentExp.fillAmount = self._OldExpRatio + (self._ProgressTargetRatio - self._OldExpRatio) * time
    end, function()
        self._ProgressTweenId = nil
    end)
    self._OldProgressTweenId = self:Tween(OLD_PROGRESS_DURATION, function(time)
        self.ImgOldExp.fillAmount = self._OldExpRatio + (self._ProgressTargetRatio - self._OldExpRatio) * time
    end, function()
        self._OldProgressTweenId = nil
        self:_OnProgressComplete()
    end)
end

function XUiHaru2CommanderEnhanceTip:_OnProgressComplete()
    self.ImgCurrentExp.fillAmount = self._ProgressTargetRatio
    self.ImgOldExp.fillAmount = self._ProgressTargetRatio
    self:_ClearTimer()

    if self._IsPeakLevelUp then
        self:PlayAnimation("LeveUp")
        self._LevelProgressTimerId = XScheduleManager.ScheduleOnce(Handler(self, self._ResetLevelProgress),
                LEVEL_PROGRESS_RESET_TIME * XScheduleManager.SECOND)
    end

    self._TimerId = XScheduleManager.ScheduleOnce(Handler(self, self._PlayDisableAndClose), SHOW_TIME * XScheduleManager.SECOND)
end

function XUiHaru2CommanderEnhanceTip:_ResetLevelProgress()
    self._LevelProgressTimerId = nil
    self.ImgCurrentExp.fillAmount = self._NewExpRatio
    self.ImgOldExp.fillAmount = self._NewExpRatio
end

function XUiHaru2CommanderEnhanceTip:OnDisable()
    self:_ClearTimer()
end

function XUiHaru2CommanderEnhanceTip:OnDestroy()
    self:_ClearForceCloseTimer()
    self:_ClearTimer()
    if not self._IsQueueAdvanced then
        self._IsQueueAdvanced = true
        XTipManager.Execute()
    end
end

function XUiHaru2CommanderEnhanceTip:_Refresh()
    local oldPeakData = self._OldData.PeakData
    local newPeakData = self._NewData.PeakData
    local oldPeakLevel = oldPeakData and oldPeakData.PeakLevel or 0
    local oldPeakExp = oldPeakData and oldPeakData.PeakExp or 0
    local newPeakLevel = newPeakData and newPeakData.PeakLevel or 0
    local newPeakExp = newPeakData and newPeakData.PeakExp or 0
    local oldTotalPoints = oldPeakData and oldPeakData.TotalPoints or 0
    local newTotalPoints = newPeakData and newPeakData.TotalPoints or 0
    local expDelta = math.max(newPeakExp - oldPeakExp, 0)
    local pointDelta = math.max(newTotalPoints - oldTotalPoints, 0)
    local isLevelUp = newPeakLevel > oldPeakLevel

    self._IsPeakLevelUp = isLevelUp
    self.TxtEnhancTitle.text = XUiHelper.GetText("CommanderEnhanceExpTitle")
    self.TxtEnhanc.text = "+" .. expDelta
    self.TxtEnhanceTip.gameObject:SetActiveEx(pointDelta > 0)
    if pointDelta > 0 then
        self.TxtEnhanceTip.text = XUiHelper.GetText("CommanderEnhancePointGain", pointDelta)
    end

    local oldExp, oldNeedExp = self:_GetExpProgress(oldPeakLevel, oldPeakExp)
    local newExp, newNeedExp = self:_GetExpProgress(newPeakLevel, newPeakExp)
    self._OldExpRatio = self:_GetExpRatio(oldExp, oldNeedExp)
    self._NewExpRatio = self:_GetExpRatio(newExp, newNeedExp)
    self.ImgOldExp.fillAmount = self._OldExpRatio
    self.ImgCurrentExp.fillAmount = self._OldExpRatio
end

function XUiHaru2CommanderEnhanceTip:_GetExpProgress(level, totalExp)
    local versionId = self._NewData.VersionId
    local maxLevel = self._Control:GetMaxPeakLevelByVersionId(versionId)
    if level >= maxLevel then
        return 0, 0
    end

    local curExp = totalExp - self._Control:GetPeakTotalExpByLevel(versionId, level)
    local needExp = self._Control:GetPeakLevelUpExp(versionId, level + 1)
    return math.max(curExp, 0), math.max(needExp, 0)
end

function XUiHaru2CommanderEnhanceTip:_GetExpRatio(exp, needExp)
    if needExp <= 0 then
        return 1
    end
    return math.min(math.max(exp / needExp, 0), 1)
end

function XUiHaru2CommanderEnhanceTip:_PlayDisableAndClose()
    if self._IsDisablePlaying then
        return
    end

    self._IsDisablePlaying = true
    self:PlayAnimation("Disable", function()
        self:Close()
    end)
end

function XUiHaru2CommanderEnhanceTip:_OnForceCloseTimeout()
    self._ForceCloseTimerId = nil
    XLuaUiManager.Remove(self.Name)
end

function XUiHaru2CommanderEnhanceTip:_ClearForceCloseTimer()
    if self._ForceCloseTimerId then
        XScheduleManager.UnSchedule(self._ForceCloseTimerId)
        self._ForceCloseTimerId = nil
    end
end

function XUiHaru2CommanderEnhanceTip:_ClearTimer()
    if self._TimerId then
        XScheduleManager.UnSchedule(self._TimerId)
        self._TimerId = nil
    end

    if self._EnableDelayTimerId then
        XScheduleManager.UnSchedule(self._EnableDelayTimerId)
        self._EnableDelayTimerId = nil
    end

    if self._LevelProgressTimerId then
        XScheduleManager.UnSchedule(self._LevelProgressTimerId)
        self._LevelProgressTimerId = nil
    end

    if self._ProgressTweenId then
        self:StopTweener(self._ProgressTweenId)
        self._ProgressTweenId = nil
    end

    if self._OldProgressTweenId then
        self:StopTweener(self._OldProgressTweenId)
        self._OldProgressTweenId = nil
    end
end

return XUiHaru2CommanderEnhanceTip
