local XUiActivityFuncBtnComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityFuncBtnComponentBase")

---@class XUiActivityFuncBtnTaskComponent : XUiActivityFuncBtnComponentBase
---任务入口按钮组件（纯渲染，推模型）：4 态由 Entry 决策后调 ShowXxxState 推入，组件不主动查 Agency
---文本（TxtName/TxtTaskNum）走 BtnTask 上 XUiButton 的 TxtGroupList 多态 API，一次覆盖 Normal/Press/Completed 三态
---子节点：TxtName、TxtTaskNum、LimitedTime、Completed、Red
local XUiActivityFuncBtnTaskComponent = XClass(XUiActivityFuncBtnComponentBase, "XUiActivityFuncBtnTaskComponent")

---文本枚举（按 prefab 节点 objName）：外部用 comp:SetText(comp.TxtType.Name, str) 设置
XUiActivityFuncBtnTaskComponent.TxtType = {
    Name = "TxtName",
    TaskNum = "TxtTaskNum",
}

function XUiActivityFuncBtnTaskComponent:InitBtn()
    self.Btn = self.BtnTask
end

function XUiActivityFuncBtnTaskComponent:Ctor()
    -- 文本组映射：objName -> groupId
    -- 运行时遍历 XUiButton.TxtGroupList 自描述，不依赖 prefab 配置顺序；同组 Text 为同一逻辑文本在三态下的变体
    self._TextGroupMap = {}
    local btn = self.Btn
    if btn.TxtGroupList then
        local list = btn.TxtGroupList
        for i = 0, list.Count - 1 do
            local group = list[i]
            if group and group.TxtList and group.TxtList.Count > 0 then
                local text = group.TxtList[0]
                self._TextGroupMap[text.name] = i
            end
        end
    end

    -- 倒计时状态（由 ShowTimeLimitState 设置，自驱动 StartCountDown/StopCountDown 刷新）
    self._IsTimeLimitState = false
    self._TimeLimitTimeId = nil
    self._CountDownTimerId = nil

    -- 默认文案 key（Entry 语义）：共享单实例跨活动复用，Entry 每次内容刷新须重声明
    self._DefaultNameKey = nil
end

--region 文本设置（XUiButton.TxtGroupList 多态，一次覆盖三态）

---设置文本：一次覆盖 Normal/Press/Completed 三态的同名文本
---@param textType string TxtType.Name / TxtType.TaskNum
---@param text string
function XUiActivityFuncBtnTaskComponent:SetText(textType, text)
    local groupId = self._TextGroupMap and self._TextGroupMap[textType]
    if groupId then
        self.Btn:SetNameByGroup(groupId, text)
    else
        -- 兜底：TxtGroupList 未配置时按 objName 设（includeInactive=true 覆盖未激活态，三态同步）
        self.Btn:SetTxtByObjName(textType, text, true)
    end
end

---显隐某组文本（三态同步）
---@param textType string TxtType.Name / TxtType.TaskNum
---@param active boolean
function XUiActivityFuncBtnTaskComponent:SetTextActive(textType, active)
    local groupId = self._TextGroupMap and self._TextGroupMap[textType]
    if groupId then
        self.Btn:ActiveTextByGroup(groupId, active)
    end
end

---声明默认文案 key（覆盖式）：Entry 内容刷新时调用，须先于 Show(true)；传 nil 清除声明。
---共享单实例跨活动复用，key 是 Entry 语义，未重声明的 Entry 沿用上一活动残留值
---@param key string|nil 语言表 key（Text.tab 已配，如 ActivityCenterSeasonMissions）
function XUiActivityFuncBtnTaskComponent:SetDefaultNameKey(key)
    self._DefaultNameKey = key
end

---设置任务名：name 为空 → 落 Entry 声明的默认文案 key，未声明 key 则清空（防跨活动残留）
---@param name string|nil 来自配置表 Theatre6Reward.Name
function XUiActivityFuncBtnTaskComponent:_SetName(name)
    if not string.IsNilOrEmpty(name) then
        self:SetText(self.TxtType.Name, name)
    elseif not string.IsNilOrEmpty(self._DefaultNameKey) then
        self:SetText(self.TxtType.Name, CS.XTextManager.GetText(self._DefaultNameKey))
    else
        self:_ResetText(self.TxtType.Name)
    end
end

function XUiActivityFuncBtnTaskComponent:_ResetText(textType)
    self:SetText(textType, "")
end

function XUiActivityFuncBtnTaskComponent:_ResetState()
    self:_ResetText(self.TxtType.Name)
    self:_ResetText(self.TxtType.TaskNum)
    -- 按钮跨活动复用：上一个活动可能隐藏过某组文本（如囚笼隐藏进度），复位时恢复，避免污染下一个活动
    self:SetTextActive(self.TxtType.Name, true)
    self:SetTextActive(self.TxtType.TaskNum, true)
    self.TaskLimitedTime.gameObject:SetActiveEx(false)
    self.TxtTaskLimitedTime.text = ""
    self.TaskCompleted.gameObject:SetActiveEx(false)
    self.TaskRed.gameObject:SetActiveEx(false)
    self:StopCountDown()
    self._IsTimeLimitState = false
    self._TimeLimitTimeId = nil
    -- key 是 Entry 语义，复位即清，未声明 key 的 Entry 沿用各自旧口径
    self._DefaultNameKey = nil
end

--endregion

--region 4 态渲染（Entry 决策后调其一推入）

---仅常驻任务状态
---@param name string 任务名（配置表 Theatre6Reward.Name；空→落 SetDefaultNameKey 声明的默认文案，未声明 key 则清空）
---@param done number 已完成数
---@param total number 总数（<=0 表示无进度概念，显示占位 0/0）
---@param reddot boolean 红点
function XUiActivityFuncBtnTaskComponent:ShowPermanentState(name, done, total, reddot)
    self:_SetName(name)
    self:_RefreshTaskNum(done, total)
    self.TaskLimitedTime.gameObject:SetActiveEx(false)
    self.TaskCompleted.gameObject:SetActiveEx(false)
    self.TaskRed.gameObject:SetActiveEx(reddot)
    self:StopCountDown()
    self._IsTimeLimitState = false
end

---限时优先状态
---@param name string 任务名（配置表 Theatre6Reward.Name；空→落 SetDefaultNameKey 声明的默认文案，未声明 key 则清空）
---@param done number 限时任务已完成数
---@param total number 限时任务总数
---@param timeId number 限时倒计时 TimeId
---@param reddot boolean 红点
function XUiActivityFuncBtnTaskComponent:ShowTimeLimitState(name, done, total, timeId, reddot)
    self:_SetName(name)
    self:_RefreshTaskNum(done, total)
    self._TimeLimitTimeId = timeId
    self.TaskLimitedTime.gameObject:SetActiveEx(true)
    self.TxtTaskLimitedTime.text = self:_FormatLimitedTime()
    self.TaskCompleted.gameObject:SetActiveEx(false)
    self.TaskRed.gameObject:SetActiveEx(reddot)
    self._IsTimeLimitState = true
    self:StartCountDown()
end

---全完成状态
---@param name string 任务名（配置表 Theatre6Reward.Name；空→落 SetDefaultNameKey 声明的默认文案，未声明 key 则清空）
---@param done number 已完成数
---@param total number 总数
---@param reddot boolean 红点
function XUiActivityFuncBtnTaskComponent:ShowCompletedState(name, done, total, reddot)
    self:_SetName(name)
    self:_RefreshTaskNum(done, total)
    self.TaskLimitedTime.gameObject:SetActiveEx(false)
    self.TaskCompleted.gameObject:SetActiveEx(true)
    self.TaskRed.gameObject:SetActiveEx(reddot)
    self:StopCountDown()
    self._IsTimeLimitState = false
end

--endregion

--region 进度文本

---刷新任务进度文本：done/total 均未传 → 隐藏进度数字（进度概念不适用的活动，避免"做完才能领全部"误导）
---total<=0 显示占位 0/0（与 prefab 默认一致），否则显示 done/total
---@param done number|nil
---@param total number|nil
function XUiActivityFuncBtnTaskComponent:_RefreshTaskNum(done, total)
    if not done and not total then
        self:SetTextActive(self.TxtType.TaskNum, false)
        return
    end

    self:SetTextActive(self.TxtType.TaskNum, true)
    if total and total > 0 then
        self:SetText(self.TxtType.TaskNum, (done or 0) .. "/" .. total)
    else
        self:SetText(self.TxtType.TaskNum, "0/0")
    end
end

--endregion

--region 时间格式化

---格式化限时任务倒计时文本（规格：>24h 仅N天，<24h N小时）
function XUiActivityFuncBtnTaskComponent:_FormatLimitedTime()
    local timeId = self._TimeLimitTimeId
    if not XTool.IsNumberValid(timeId) then return "" end
    local leftTime = XTimeUtil.GetLeftTimeByTimeId(timeId)
    if XTimeUtil.IsExpired(leftTime) then return "" end
    return XTimeUtil.FormatDurationSingle(leftTime, XTimeUtil.DurationStyle.Short)
end

--endregion

--region 限时倒计时（自驱动定时器每秒回调）

function XUiActivityFuncBtnTaskComponent:_RefreshLimitedTimeText()
    self.TxtTaskLimitedTime.text = self:_FormatLimitedTime()
end

--endregion

---推模型：数据由 Entry 在 OnRefreshExtra 推入，Refresh 不主动查询
function XUiActivityFuncBtnTaskComponent:Refresh(activityId)
end

function XUiActivityFuncBtnTaskComponent:OnDispose()
    self:StopCountDown()
    self:UnregisterClick()
    self._TextGroupMap = nil
    self._IsTimeLimitState = nil
    self._TimeLimitTimeId = nil
    self._DefaultNameKey = nil
end

return XUiActivityFuncBtnTaskComponent
