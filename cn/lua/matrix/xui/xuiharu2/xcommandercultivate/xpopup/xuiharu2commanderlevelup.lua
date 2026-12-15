local XUiHaru2CommanderGridSkillEnhance = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderGridSkillEnhance")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderLevelUp : XLuaUi
---@field TxtLv UnityEngine.UI.Text
---@field TxtDesc UnityEngine.UI.Text
---@field ImgCurrentLevel UnityEngine.UI.Image
---@field ImgNextLevel UnityEngine.UI.Image
---@field TxtExp UnityEngine.UI.Text
---@field TagUP UnityEngine.RectTransform
---@field TagMAX UnityEngine.RectTransform
---@field PnlSkill UnityEngine.RectTransform
---@field GridEnhance UnityEngine.RectTransform
---@field TxtSkillName UnityEngine.UI.Text
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderLevelUp = XLuaUiManager.Register(XLuaUi, "UiHaru2CommanderLevelUp")

local SHOW_TIME = 2
local SKILL_SHOW_TIME = 2
local NEW_PROGRESS_DURATION = 0.2
local OLD_PROGRESS_DURATION = 0.5
local LEVEL_TEXT_SWITCH_TIME = 0.55
local ENABLE_PROGRESS_DELAY = 0.5
local FORCE_CLOSE_TIME = 15

---@param oldData table 通知前的基础等级、经验和巅峰数据
---@param data NotifyCommanderLevelUpdate 原始等级通知
function XUiHaru2CommanderLevelUp:OnStart(oldData, data)
    self._OldData = oldData
    self._NewData = data

    self._ProgressStarted = false
    self._IsSkillStage = false
    self._IsQueueAdvanced = false
    self.PnlSkill.gameObject:SetActiveEx(false)
    self.TxtLv.gameObject:SetActiveEx(true)
    self.TxtDesc.gameObject:SetActiveEx(true)
    self:_Refresh()
    self._IsDisablePlaying = false
    self:PlayAnimation("Enable")

    -- 独立兜底，不随OnDisable清理，避免动画或队列异常导致界面残留
    self._ForceCloseTimerId = XScheduleManager.ScheduleOnce(Handler(self, self._OnForceCloseTimeout),
            FORCE_CLOSE_TIME * XScheduleManager.SECOND)
end

function XUiHaru2CommanderLevelUp:OnEnable()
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

function XUiHaru2CommanderLevelUp:_OnEnableAnimationComplete()
    self._EnableDelayTimerId = nil
    self:_StartProgress()
end

function XUiHaru2CommanderLevelUp:_StartProgress()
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

    self._ProgressStarted = true
    self._ProgressTargetRatio = self._NewData.BaseLevelUp and 1 or self._NewExpRatio
    self._ProgressTweenId = self:Tween(NEW_PROGRESS_DURATION, function(time)
        self.ImgNextLevel.fillAmount = self._OldExpRatio + (self._ProgressTargetRatio - self._OldExpRatio) * time
    end, function()
        self._ProgressTweenId = nil
        self:_StartOldProgress()
    end)
end

function XUiHaru2CommanderLevelUp:_StartOldProgress()
    if self._ProgressTweenId then
        self:StopTweener(self._ProgressTweenId)
        self._ProgressTweenId = nil
    end

    self._ProgressTweenId = self:Tween(OLD_PROGRESS_DURATION, function(time)
        self.ImgCurrentLevel.fillAmount = self._OldExpRatio + (self._ProgressTargetRatio - self._OldExpRatio) * time
    end, function()
        self._ProgressTweenId = nil
        self:_OnProgressComplete()
    end)
end

function XUiHaru2CommanderLevelUp:_OnProgressComplete()
    self.ImgNextLevel.fillAmount = self._ProgressTargetRatio
    self.ImgCurrentLevel.fillAmount = self._ProgressTargetRatio

    if self._NewData.BaseLevelUp then
        self:PlayAnimation("LeveUp")

        if self._LevelTextTimerId then
            XScheduleManager.UnSchedule(self._LevelTextTimerId)
            self._LevelTextTimerId = nil
        end

        self._LevelTextTimerId = XScheduleManager.ScheduleOnce(Handler(self, self._OnLevelTextSwitch),
                LEVEL_TEXT_SWITCH_TIME * XScheduleManager.SECOND)
    else
        self.TxtLv.text = tostring(self._NewData.BaseLevel)
    end

    self:_ScheduleNext(SHOW_TIME)
end

function XUiHaru2CommanderLevelUp:OnDisable()
    self:_ClearTimer()
end

function XUiHaru2CommanderLevelUp:OnDestroy()
    self:_ClearForceCloseTimer()
    self:_ClearTimer()
    self:_AdvanceQueue()
end

function XUiHaru2CommanderLevelUp:_Refresh()
    local oldData = self._OldData
    local newData = self._NewData
    local oldPeakData = oldData.PeakData
    local newPeakData = newData.PeakData
    local oldPeakExp = oldPeakData and oldPeakData.PeakExp or 0
    local newPeakExp = newPeakData and newPeakData.PeakExp or 0
    local isMax = newData.BaseLevel >= self._Control:GetMaxBaseLevel()
    local peakExpDelta = math.max(newPeakExp - oldPeakExp, 0)
    local baseExpDelta = math.max(newData.BaseExp - oldData.BaseExp, 0)

    self.TxtLv.text = tostring(oldData.BaseLevel)
    self.TagUP.gameObject:SetActiveEx(newData.BaseLevel > oldData.BaseLevel and not isMax)
    self.TagMAX.gameObject:SetActiveEx(isMax)
    self.TxtExp.text = isMax and peakExpDelta > 0
            and XUiHelper.GetText("CommanderExpConvertToEnhance", peakExpDelta)
            or "+" .. baseExpDelta

    local oldExp, oldNeedExp = self:_GetExpProgress(oldData.BaseLevel, oldData.BaseExp)
    local newExp, newNeedExp = self:_GetExpProgress(newData.BaseLevel, newData.BaseExp)
    self._OldExpRatio = self:_GetExpRatio(oldExp, oldNeedExp)
    self._NewExpRatio = self:_GetExpRatio(newExp, newNeedExp)
    self.ImgCurrentLevel.fillAmount = self._OldExpRatio
    self.ImgNextLevel.fillAmount = self._OldExpRatio
end

function XUiHaru2CommanderLevelUp:_OnLevelTextSwitch()
    self._LevelTextTimerId = nil
    self.TxtLv.text = tostring(self._NewData.BaseLevel)
    self.ImgNextLevel.fillAmount = self._NewExpRatio
    self.ImgCurrentLevel.fillAmount = self._NewExpRatio
end

function XUiHaru2CommanderLevelUp:_GetExpProgress(level, totalExp)
    if level >= self._Control:GetMaxBaseLevel() then
        return 0, 0
    end

    local curExp = totalExp - self._Control:GetBaseLevelTotalExp(level)
    local needExp = self._Control:GetUpExpByLevelFromCommanderBaseLevel(level + 1)
    return math.max(curExp, 0), math.max(needExp, 0)
end

function XUiHaru2CommanderLevelUp:_GetExpRatio(exp, needExp)
    if needExp <= 0 then
        return 1
    end
    return math.min(math.max(exp / needExp, 0), 1)
end

function XUiHaru2CommanderLevelUp:_ScheduleNext(delay)
    if self._TimerId then
        XScheduleManager.UnSchedule(self._TimerId)
        self._TimerId = nil
    end

    self._TimerId = XScheduleManager.ScheduleOnce(Handler(self, self._OnStageFinished), delay * XScheduleManager.SECOND)
end

function XUiHaru2CommanderLevelUp:_OnStageFinished()
    self._TimerId = nil
    local skillIds = self._NewData.AutoUnlockedSkills

    if not self._IsSkillStage and not XTool.IsTableEmpty(skillIds) then
        self._IsSkillStage = true
        self._SkillIndex = 1
        self:_RefreshSkill()
        self:_ScheduleNext(SKILL_SHOW_TIME)
        return
    end

    if self._IsSkillStage and self._SkillIndex < #skillIds then
        self._SkillIndex = self._SkillIndex + 1
        self:_RefreshSkill()
        self:_ScheduleNext(SKILL_SHOW_TIME)
        return
    end

    self:_PlayDisableAndClose()
end

function XUiHaru2CommanderLevelUp:_RefreshSkill()
    local skillId = self._NewData.AutoUnlockedSkills[self._SkillIndex]
    self.TxtSkillName.text = self._Control:GetNameByIdFromCommanderSkill(skillId)
    self.PnlSkill.gameObject:SetActiveEx(true)

    if not self._GridSkill then
        ---@type XUiHaru2CommanderGridSkillEnhance
        self._GridSkill = XUiHaru2CommanderGridSkillEnhance.New(self.GridEnhance, self)
    end

    self:PlayAnimation("PnlSkillEnable")
    self.TxtLv.gameObject:SetActiveEx(false)
    self.TxtDesc.gameObject:SetActiveEx(false)
    self.TagMAX.gameObject:SetActiveEx(false)

    local icon = self._Control:GetIconByIdFromCommanderSkill(skillId)
    local stage = self._Control:GetBonusSkillStage(skillId)
    self._GridSkill:Refresh(icon, XEnumConst.Commander.BonusSkillState.Unlocked, stage)
end

function XUiHaru2CommanderLevelUp:_PlayDisableAndClose()
    if self._IsDisablePlaying then
        return
    end

    self._IsDisablePlaying = true
    self:PlayAnimation("Disable", function()
        self:Close()
    end)
end

function XUiHaru2CommanderLevelUp:_OnForceCloseTimeout()
    self._ForceCloseTimerId = nil
    XLuaUiManager.Remove(self.Name)
end

function XUiHaru2CommanderLevelUp:_ClearForceCloseTimer()
    if self._ForceCloseTimerId then
        XScheduleManager.UnSchedule(self._ForceCloseTimerId)
        self._ForceCloseTimerId = nil
    end
end

function XUiHaru2CommanderLevelUp:_ClearTimer()
    if self._TimerId then
        XScheduleManager.UnSchedule(self._TimerId)
        self._TimerId = nil
    end

    if self._EnableDelayTimerId then
        XScheduleManager.UnSchedule(self._EnableDelayTimerId)
        self._EnableDelayTimerId = nil
    end

    if self._LevelTextTimerId then
        XScheduleManager.UnSchedule(self._LevelTextTimerId)
        self._LevelTextTimerId = nil
    end

    if self._ProgressTweenId then
        self:StopTweener(self._ProgressTweenId)
        self._ProgressTweenId = nil
    end
end

function XUiHaru2CommanderLevelUp:_AdvanceQueue()
    if self._IsQueueAdvanced then
        return
    end
    self._IsQueueAdvanced = true
    XTipManager.Execute()
end

return XUiHaru2CommanderLevelUp
