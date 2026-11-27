---@class XUiMainLineBWChallengeDefeatTips : XBigWorldUi
---@field private _Control XMainLineBWControl
---@field TxtStageName UnityEngine.UI.Text
---@field GridSystemTip UnityEngine.RectTransform 提示列表模板，子UiObject绑定TxtTip
---@field BtnExit XUiComponent.XUiButton
---@field BtnRetry XUiComponent.XUiButton
---@field private _StageId number 本次失败的关卡Id
---@field private _TipUiObjects table[] 提示模板的UiObject实例缓存
---@field private _IsOperating boolean 已发起退出或重开，防止重复请求
local XUiMainLineBWChallengeDefeatTips = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWChallengeDefeatTips")

---初始化提示实例缓存和按钮交互。
function XUiMainLineBWChallengeDefeatTips:OnAwake()
    self._TipUiObjects = {}
    self._IsOperating = false
    self:InitComponents()
end

---初始化模板显示状态，按钮事件只注册一次。
function XUiMainLineBWChallengeDefeatTips:InitComponents()
    self.GridSystemTip.gameObject:SetActiveEx(false)
    self:RegisterClickEvent(self.BtnExit, self.OnBtnExitClick)
    self:RegisterClickEvent(self.BtnRetry, self.OnBtnRetryClick)
end

---只从本次失败通知取关卡Id，失败界面不展示耗时、奖励或历史记录。
---@param resultData NotifyBigWorldMainlineHardModeStageFinishProtocol
function XUiMainLineBWChallengeDefeatTips:OnStart(resultData)
    self._StageId = resultData.StageId
    self._IsOperating = false
    self.BtnExit:SetButtonState(CS.UiButtonState.Normal)
    self.BtnRetry:SetButtonState(CS.UiButtonState.Normal)
end

---展示当前关卡的失败提示。
function XUiMainLineBWChallengeDefeatTips:OnEnable()
    self:Refresh()
end

---释放提示实例引用。
function XUiMainLineBWChallengeDefeatTips:OnRelease()
    self._TipUiObjects = nil
end

---刷新关卡标题和配置的失败提示。
function XUiMainLineBWChallengeDefeatTips:Refresh()
    local stageConfig = self._Control.StageControl:GetStageConfig(self._StageId)
    self:RefreshStageName()
    self:RefreshTips(stageConfig.BattleFailTips, stageConfig.BattleFailTipConditionIds)
end

---挑战章节直接使用关卡配置名称，其余关卡沿用编号与后缀格式。
function XUiMainLineBWChallengeDefeatTips:RefreshStageName()
    local stageName = self._Control.StageControl:GetStageBattleResultName(self._StageId)
    self.TxtStageName.text = stageName
end

---未配置条件的提示默认展示，其余提示只在条件达成时展示，工具负责隐藏多余实例。
---@param tips string[] 当前关卡的失败提示正文
---@param conditionIds table<number, number> 与失败提示同下标对应的条件Id，允许留空或配置0
function XUiMainLineBWChallengeDefeatTips:RefreshTips(tips, conditionIds)
    local displayedTips = {}
    for index, tip in ipairs(tips) do
        local conditionId = conditionIds[index] or 0
        local isConditionMet = conditionId == 0
        if conditionId > 0 then
            -- 条件接口对缺失配置默认返回true，先检查配置，避免错误引用展示提示。
            local conditionConfig = XConditionManager.GetConditionTemplate(conditionId)
            if conditionConfig then
                isConditionMet = XConditionManager.CheckConditionByTemplate(conditionConfig)
            end
        elseif conditionId < 0 then
            local message = string.format("BigWorldMainlineStage StageId=%s 的 BattleFailTipConditionIds[%s]=%s 不能为负数", self._StageId, index, conditionId)
            XLog.Error(message)
        end
        if isConditionMet then
            displayedTips[#displayedTips + 1] = tip
        end
    end

    local container = self.GridSystemTip.transform.parent
    self._TipUiObjects = XUiHelper.RefreshUiObjectList(self._TipUiObjects, container, self.GridSystemTip, #displayedTips, function(index, grid)
        grid.TxtTip.text = displayedTips[index]
    end)
end

---锁定本次操作，在黑幕覆盖后退出，不保存关卡也不弹出确认。
function XUiMainLineBWChallengeDefeatTips:OnBtnExitClick()
    if self._IsOperating then
        return
    end
    self._IsOperating = true
    XMVCA.XBigWorldGamePlay:ExitWorld(nil, true)
end

---锁定本次操作，在黑幕覆盖后重新挑战失败关卡。
function XUiMainLineBWChallengeDefeatTips:OnBtnRetryClick()
    if self._IsOperating then
        return
    end
    self._IsOperating = true
    local gamePlayAgency = XMVCA.XMainLineBW:GetBigWorldGamePlayAgency()
    gamePlayAgency:RequestRestartStage(self._StageId, false)
end

return XUiMainLineBWChallengeDefeatTips
