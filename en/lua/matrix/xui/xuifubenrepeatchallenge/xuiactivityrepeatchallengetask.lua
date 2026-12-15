local XUiPanelAsset = require("XUi/XUiCommon/XUiPanelAsset")
local XDynamicGridTask = require("XUi/XUiTask/XDynamicGridTask")
local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")

---拟战场域活动任务，只从 XUiActivityEntryRepeatChallenge 打开；
---@class XUiActivityRepeatchallengeTask : XLuaUi
local XUiActivityRepeatchallengeTask = XLuaUiManager.Register(XLuaUi, "UiActivityRepeatchallengeTask")

function XUiActivityRepeatchallengeTask:OnAwake()
    self:BindExitBtns(self.BtnBack, self.BtnMainUi)
    self.GridTask.gameObject:SetActiveEx(false)

    self._TaskList = {}
    self._AchievedTaskIds = {}
    self._OnFinishMultiTaskHandler = handler(self, self._OnFinishMultiTask)

    self._DynamicTable = XDynamicTableNormal.New(self.SViewTask)
    -- 第3参是 XDynamicGridTask 的 BeforeFinishCheckEvent：返回 false 拦掉单领
    self._DynamicTable:SetProxy(XDynamicGridTask, self, handler(self, self._OnBeforeFinishTask))
    self._DynamicTable:SetDelegate(self)
end

---@param taskGroupId number TaskTimeLimit.Id
function XUiActivityRepeatchallengeTask:OnStart(taskGroupId)
    self._TaskGroupId = taskGroupId
    local itemId = XDataCenter.ItemManager.ItemId
    XUiPanelAsset.New(self, self.PanelAsset, itemId.FreeGem, itemId.ActionPoint, itemId.Coin)
end

---领取后 FINISH_TASK/FINISH_MULTI 派发时本地状态还没变，只有 TASK_SYNC 时数据才是新的
function XUiActivityRepeatchallengeTask:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_TASK_SYNC, self._Refresh, self)
    XEventManager.AddEventListener(XEventId.EVENT_TASK_FINISH_FAIL, self._OnFinishMultiTaskFail, self)
    self:_Refresh()
end

function XUiActivityRepeatchallengeTask:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_SYNC, self._Refresh, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_FINISH_FAIL, self._OnFinishMultiTaskFail, self)
end

function XUiActivityRepeatchallengeTask:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:ResetData(self._TaskList[index])
    end
end

function XUiActivityRepeatchallengeTask:_Refresh()
    local taskList, achievedIds = self._TaskList, self._AchievedTaskIds
    table.clear(taskList)
    table.clear(achievedIds)
    XDataCenter.TaskManager.GetTimeLimitTaskListByGroupId(self._TaskGroupId, true, false, taskList)
    self._DynamicTable:SetDataSource(taskList)
    self._DynamicTable:ReloadDataASync()

    local achievedState = XDataCenter.TaskManager.TaskState.Achieved
    for _, taskData in ipairs(taskList) do
        if taskData.State == achievedState then
            achievedIds[#achievedIds + 1] = taskData.Id
        end
    end
end

--region 批量领取

---@return boolean 恒 false，阻止格子走单个 FinishTask
function XUiActivityRepeatchallengeTask:_OnBeforeFinishTask()
    local achievedIds = self._AchievedTaskIds
    if self._IsRequesting or #achievedIds == 0 or not self:_CheckEquipBag(achievedIds) then
        return false
    end

    self._IsRequesting = true
    XDataCenter.TaskManager.FinishMultiTaskRequest(achievedIds, self._OnFinishMultiTaskHandler, nil, true)
    return false
end

---@param taskIds number[]
---@return boolean 武器 / 意识背包都放得下
function XUiActivityRepeatchallengeTask:_CheckEquipBag(taskIds)
    local equip = XMVCA.XEquip
    local classify = XEnumConst.EQUIP.CLASSIFY
    local taskManager = XDataCenter.TaskManager
    local weaponCount, chipCount = 0, 0
    for _, taskId in ipairs(taskIds) do
        for _, reward in ipairs(XRewardManager.GetRewardList(taskManager.GetTaskTemplate(taskId).RewardId) or table.empty) do
            if equip:IsClassifyEqualByTemplateId(reward.TemplateId, classify.WEAPON) then
                weaponCount = weaponCount + 1
            elseif equip:IsClassifyEqualByTemplateId(reward.TemplateId, classify.AWARENESS) then
                chipCount = chipCount + 1
            end
        end
    end
    return (weaponCount == 0 or equip:CheckBagCount(weaponCount, classify.WEAPON) ~= false)
        and (chipCount == 0 or equip:CheckBagCount(chipCount, classify.AWARENESS) ~= false)
end

function XUiActivityRepeatchallengeTask:_OnFinishMultiTask(rewardGoodsList)
    self._IsRequesting = false
    table.clear(self._AchievedTaskIds)
    XUiManager.OpenUiObtain(rewardGoodsList)
end

function XUiActivityRepeatchallengeTask:_OnFinishMultiTaskFail()
    self._IsRequesting = false
end

--endregion

return XUiActivityRepeatchallengeTask
