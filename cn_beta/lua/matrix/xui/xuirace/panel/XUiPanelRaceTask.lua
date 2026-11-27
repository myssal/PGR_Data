--region 任务面板定义

local XDynamicGridTask = require("XUi/XUiTask/XDynamicGridTask")
local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")

---@class XUiPanelRaceTask : XUiNode
---@field Parent XUiRaceMissionShop
---@field _Control XRaceControl
---@field DrdSort UnityEngine.UI.Dropdown
---@field Label UnityEngine.UI.Text
---@field Template UnityEngine.UI.ScrollRect
---@field Item UnityEngine.UI.Toggle
---@field BtnFilterASC XUiComponent.XUiButton
---@field BtnFilterDESC XUiComponent.XUiButton
---@field private _IsInit boolean 是否首次显示任务列表
---@field private _TaskGroupId number|nil 当前任务组Id
---@field private _TaskSourceGroupId number|nil 当前任务子页签的来源分组Id
---@field private _DynamicTable XDynamicTableNormal 任务动态列表
---@field private _OpenUiObtainCb function 奖励界面回调
---@field private _ReceiveAllCb function 批量领取当前页签任务的回调
---@field private _TaskDataBuffer table[] 获取、筛选和排序共用的任务引用数组
---@field private _SelectedTaskFilterIndex number 当前下拉选项的一基索引
---@field private _IsTaskSortAsc boolean 是否按任务Priority升序排列
---@field private _DropdownItemUi table 下拉选项模板的UiObject字段
---@field private _TaskDropdownChangedCb function 下拉选中事件回调
local XUiPanelRaceTask = XClass(XUiNode, "XUiPanelRaceTask")

local MaskKey = "XUiRaceTaskPanel"
local TaskShowMaskKey = "XUiPanelRaceTask"
local TaskFirstShowDelay = 500
local TaskProgressFormatConfigKey = "MissionShopTaskProgressFormat"
local TaskFilterTitleConfigKey = "RaceTaskFilterTitle"
local TaskFilterAllIndex = 1
local TaskFilterCharacterIndex = 2
local TaskFilterTeamIndex = 3
local TaskFilterOptionCount = 3
local TaskStateSortOrderAchieved = 1
local TaskStateSortOrderOther = 2
local TaskStateSortOrderFinish = 3
local RewardScrollStartPosition = 0 -- 奖励界面水平滚动起始位置，0为最左侧

--endregion 任务面板定义

--region 任务排序比较

local function getTaskStateSortOrder(taskState)
    local taskStates = XDataCenter.TaskManager.TaskState
    if taskState == taskStates.Achieved then
        return TaskStateSortOrderAchieved
    elseif taskState == taskStates.Finish then
        return TaskStateSortOrderFinish
    end
    return TaskStateSortOrderOther
end

local function sortTaskPriorityAsc(taskA, taskB)
    local stateOrderA = getTaskStateSortOrder(taskA.State)
    local stateOrderB = getTaskStateSortOrder(taskB.State)
    if stateOrderA ~= stateOrderB then
        return stateOrderA < stateOrderB
    end
    local priorityA = XTaskConfig.GetTaskPriority(taskA.Id)
    local priorityB = XTaskConfig.GetTaskPriority(taskB.Id)
    if priorityA == priorityB then
        return taskA.Id < taskB.Id
    end
    return priorityA < priorityB
end

local function sortTaskPriorityDesc(taskA, taskB)
    local stateOrderA = getTaskStateSortOrder(taskA.State)
    local stateOrderB = getTaskStateSortOrder(taskB.State)
    if stateOrderA ~= stateOrderB then
        return stateOrderA < stateOrderB
    end
    local priorityA = XTaskConfig.GetTaskPriority(taskA.Id)
    local priorityB = XTaskConfig.GetTaskPriority(taskB.Id)
    if priorityA == priorityB then
        return taskA.Id < taskB.Id
    end
    return priorityA > priorityB
end

--endregion 任务排序比较

--region 任务面板生命周期

function XUiPanelRaceTask:OnStart()
    self._IsInit = true
    self._TaskGroupId = nil
    self._TaskSourceGroupId = nil
    self._TaskDataBuffer = {}
    self._SelectedTaskFilterIndex = TaskFilterAllIndex
    self.GridTask.gameObject:SetActiveEx(false)
    self:InitDynamicTable()
    self._OpenUiObtainCb = handler(self, self._OpenUiObtain)
    self._ReceiveAllCb = handler(self, self._OnReceiveAllTask)
    self:_InitTaskDropdown()
    self:_InitTaskSort()
    self.DrdSort.gameObject:SetActiveEx(true)
end

function XUiPanelRaceTask:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_TASK, self.OnTaskFinish, self)
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_MULTI, self.OnTaskFinish, self)
end

function XUiPanelRaceTask:OnDisable()
    self.DrdSort:Hide()
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_TASK, self.OnTaskFinish, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_MULTI, self.OnTaskFinish, self)
    if XLuaUiManager.IsMaskShow(MaskKey) then
        XLuaUiManager.SetMask(false, MaskKey)
    end
end

function XUiPanelRaceTask:OnDestroy()
    if self._TaskDropdownChangedCb then
        self.DrdSort.onValueChanged:RemoveListener(self._TaskDropdownChangedCb)
        self._TaskDropdownChangedCb = nil
    end
    self.BtnFilterASC:AddEventListener(nil)
    self.BtnFilterDESC:AddEventListener(nil)
    if self._TaskDataBuffer then
        for index = #self._TaskDataBuffer, 1, -1 do
            self._TaskDataBuffer[index] = nil
        end
        self._TaskDataBuffer = nil
    end
    self._DropdownItemUi = nil
    self._ReceiveAllCb = nil
    self._TaskGroupId = nil
    self._TaskSourceGroupId = nil
end

--endregion 任务面板生命周期

--region 任务列表刷新

function XUiPanelRaceTask:InitDynamicTable()
    self._DynamicTable = XDynamicTableNormal.New(self.PanelTaskStoryList)
    self._DynamicTable:SetProxy(XDynamicGridTask, self.Parent)
    self._DynamicTable:SetDelegate(self)
end

function XUiPanelRaceTask:UpdateTaskShow(taskGroupId, sourceGroupId)
    self._TaskGroupId = taskGroupId
    self._TaskSourceGroupId = sourceGroupId
    if self._IsInit then
        XLuaUiManager.SetMask(true, TaskShowMaskKey)
        local timerId = XScheduleManager.ScheduleOnce(function()
            XLuaUiManager.SetMask(false, TaskShowMaskKey)
            self:SetTableData()
        end, TaskFirstShowDelay) --动效
        self.Parent:_AddTimerId(timerId)
    else
        self:SetTableData()
    end
    self._IsInit = false
end

function XUiPanelRaceTask:SetTableData()
    local taskDatas = self._TaskDataBuffer
    if not taskDatas then
        return
    end
    for index = #taskDatas, 1, -1 do
        taskDatas[index] = nil
    end
    if XTool.IsNumberValid(self._TaskGroupId) and XTool.IsNumberValid(self._TaskSourceGroupId) then
        XDataCenter.TaskManager.GetTimeLimitTaskListByGroupId(self._TaskGroupId, false, nil, taskDatas)
    end
    self:_FilterTaskList(taskDatas, self._TaskSourceGroupId, self._SelectedTaskFilterIndex)
    self:_SortTaskList(taskDatas)
    self.PanelNoneStoryTask.gameObject:SetActiveEx(XTool.IsTableEmpty(taskDatas))
    self._DynamicTable:SetDataSource(taskDatas)
    self._DynamicTable:ReloadDataSync(1)
end

function XUiPanelRaceTask:RefreshTaskFilter()
    if not self._TaskGroupId then
        return
    end
    self:SetTableData()
end

function XUiPanelRaceTask:OnTaskFinish()
    self:UpdateTaskShow(self._TaskGroupId, self._TaskSourceGroupId)
end

--endregion 任务列表刷新

--region 任务分类下拉框

function XUiPanelRaceTask:_InitTaskDropdown()
    self._DropdownItemUi = XTool.InitUiObjectByUi({}, self.Item)
    if not self._DropdownItemUi.ItemLabel then
        XLog.Error("XUiPanelRaceTask: Item的UiObject未绑定ItemLabel")
        self.DrdSort.interactable = false
        return
    end

    self.DrdSort.captionText = self.Label
    self.DrdSort.template = self.Template.transform
    self.DrdSort.itemText = self._DropdownItemUi.ItemLabel
    if not self:RefreshTaskFilterOptions() then
        return
    end
    self._TaskDropdownChangedCb = handler(self, self.OnDrdSortValueChanged)
    self.DrdSort.onValueChanged:AddListener(self._TaskDropdownChangedCb)
end

function XUiPanelRaceTask:RefreshTaskFilterOptions()
    local titles = self._Control:GetClientConfigs(TaskFilterTitleConfigKey)
    local isValid = titles and #titles == TaskFilterOptionCount
    if isValid then
        for index = 1, TaskFilterOptionCount do
            if string.IsNilOrEmpty(titles[index]) then
                isValid = false
                break
            end
        end
    end
    if not isValid then
        XLog.Error("XUiPanelRaceTask: RaceClientConfig.RaceTaskFilterTitle必须配置全部、角色、队伍三个非空标题")
        self._SelectedTaskFilterIndex = TaskFilterAllIndex
        self.DrdSort:Hide()
        self.DrdSort:ClearOptions()
        self.DrdSort.interactable = false
        self.Label.text = titles and titles[TaskFilterAllIndex] or ""
        return false
    end

    self.DrdSort:Hide()
    self.DrdSort:ClearOptions()
    for index = 1, TaskFilterOptionCount do
        local dropdownOption = CS.UnityEngine.UI.Dropdown.OptionData()
        dropdownOption.text = titles[index]
        self.DrdSort.options:Add(dropdownOption)
    end
    self.DrdSort.interactable = true
    -- Dropdown使用零基索引；程序刷新不触发用户选中事件。
    self.DrdSort:SetValueWithoutNotify(self._SelectedTaskFilterIndex - 1)
    self.DrdSort:RefreshShownValue()
    self.Label.text = self._Control:GetClientConfig(TaskFilterTitleConfigKey, self._SelectedTaskFilterIndex)
    return true
end

---@param index number Dropdown零基选项索引
function XUiPanelRaceTask:OnDrdSortValueChanged(index)
    local selectedIndex = index + 1
    if selectedIndex < TaskFilterAllIndex or selectedIndex > TaskFilterOptionCount then
        return
    end
    self._SelectedTaskFilterIndex = selectedIndex
    self.Label.text = self._Control:GetClientConfig(TaskFilterTitleConfigKey, selectedIndex) or ""
    self:RefreshTaskFilter()
end

--endregion 任务分类下拉框

--region 任务分类筛选

function XUiPanelRaceTask:_FilterTaskList(taskDatas, sourceGroupId, filterIndex)
    local taskIds
    if filterIndex ~= TaskFilterAllIndex then
        local activityConfig = self._Control:GetCurrentConfig()
        if activityConfig then
            if filterIndex == TaskFilterCharacterIndex then
                taskIds = activityConfig.CharacterTaskIds
            elseif filterIndex == TaskFilterTeamIndex then
                taskIds = activityConfig.TeamTaskIds
            end
        end
    end

    local taskCount = #taskDatas
    local writeIndex = 0
    for readIndex = 1, taskCount do
        local taskData = taskDatas[readIndex]
        local config = XDataCenter.TaskManager.GetTaskTemplate(taskData.Id)
        if config and config.SourceGroupId == sourceGroupId then
            local isMatch = filterIndex == TaskFilterAllIndex
            if not isMatch and taskIds then
                for _, taskId in ipairs(taskIds) do
                    if taskData.Id == taskId then
                        isMatch = true
                        break
                    end
                end
            end
            if isMatch then
                writeIndex = writeIndex + 1
                taskDatas[writeIndex] = taskData
            end
        end
    end
    -- 清理被过滤掉的尾部引用，缓冲数组留待下次刷新复用。
    for index = taskCount, writeIndex + 1, -1 do
        taskDatas[index] = nil
    end
    return taskDatas
end

--endregion 任务分类筛选

--region 任务优先级排序

function XUiPanelRaceTask:_InitTaskSort()
    self._IsTaskSortAsc = false
    self.BtnFilterASC:AddEventListener(handler(self, self.OnBtnFilterASCClick))
    self.BtnFilterDESC:AddEventListener(handler(self, self.OnBtnFilterDESCClick))
    self:_RefreshSortButtons()
end

function XUiPanelRaceTask:OnBtnFilterDESCClick()
    self._IsTaskSortAsc = true
    self:_RefreshSortButtons()
    self:RefreshTaskFilter()
end

function XUiPanelRaceTask:OnBtnFilterASCClick()
    self._IsTaskSortAsc = false
    self:_RefreshSortButtons()
    self:RefreshTaskFilter()
end

function XUiPanelRaceTask:_RefreshSortButtons()
    self.BtnFilterASC.gameObject:SetActiveEx(self._IsTaskSortAsc)
    self.BtnFilterDESC.gameObject:SetActiveEx(not self._IsTaskSortAsc)
end

function XUiPanelRaceTask:_SortTaskList(taskDatas)
    if #taskDatas <= 1 then
        return
    end
    table.sort(taskDatas, self._IsTaskSortAsc and sortTaskPriorityAsc or sortTaskPriorityDesc)
end

--endregion 任务优先级排序

--region 任务奖励与格子事件

---收集当前子页签分组下所有可领取的任务Id
---只按任务来源分组过滤，不参与下拉框筛选
---@return number[]
function XUiPanelRaceTask:_CollectAchievedTaskIds()
    local achievedTaskIds = {}
    if not XTool.IsNumberValid(self._TaskGroupId) or not XTool.IsNumberValid(self._TaskSourceGroupId) then
        return achievedTaskIds
    end

    --不复用_TaskDataBuffer：该缓冲数组归列表刷新使用，共用会互相覆盖
    local taskDatas = XDataCenter.TaskManager.GetTimeLimitTaskListByGroupId(self._TaskGroupId, false)
    for _, taskData in ipairs(taskDatas) do
        local config = XDataCenter.TaskManager.GetTaskTemplate(taskData.Id)
        if config and config.SourceGroupId == self._TaskSourceGroupId
                and taskData.State == XDataCenter.TaskManager.TaskState.Achieved then
            table.insert(achievedTaskIds, taskData.Id)
        end
    end
    return achievedTaskIds
end

---领取当前子页签下的全部任务奖励
---注入到格子的ReceiveCb，点击时才收集任务Id，保证取到的是最新状态
function XUiPanelRaceTask:_OnReceiveAllTask()
    local taskIds = self:_CollectAchievedTaskIds()
    XDataCenter.TaskManager.FinishMultiTaskRequest(taskIds, function(rewardGoodsList)
        self:_OpenUiObtain(rewardGoodsList, nil, nil, nil, RewardScrollStartPosition)
    end)
end

function XUiPanelRaceTask:_OpenUiObtain(...)
    self._Control:OpenUiObtain(...)
end

---@param grid XDynamicGridTask
function XUiPanelRaceTask:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self._DynamicTable:GetData(index)
        grid:ResetData(data, {
            ProgressTextFormat = self._Control:GetClientConfig(TaskProgressFormatConfigKey),
        })
        grid:SetObtainUiCb(self._OpenUiObtainCb)
        --单条领取按钮重定向为领取当前页签全部：ReceiveCb优先于格子内置的批量请求分支
        --不设data.ReceiveAll，否则格子会在ResetData里变形成一键领取条目
        --AllAchieveTaskDatas必须给值：格子在ReceiveCb分支之前无条件遍历它做装备上限判断
        --该字段只供上限判断使用，真正领取的任务Id由ReceiveCb在点击时重新收集
        data.AllAchieveTaskDatas = { data.Id }
        data.ReceiveCb = self._ReceiveAllCb
        grid:SetReceiveAll()
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        local grids = self._DynamicTable:GetGrids()
        local gridCount = XTool.GetTableCount(grids)
        if XTool.IsTableEmpty(grids) or #grids <= 0 then
            return
        end
        for i, grid in ipairs(grids) do
            grid.GameObject:SetActiveEx(false)
        end
        local index = 0
        XLuaUiManager.SetMask(true, MaskKey)
        for i, grid in ipairs(grids) do
            XScheduleManager.ScheduleOnce(function()
                if not XTool.UObjIsNil(grid.GameObject) then
                    grid.GameObject:SetActiveEx(true)
                    local animTrans = XUiHelper.TryGetComponent(grid.Transform, "Animation/GridTaskEnable", nil)
                    if animTrans then
                        animTrans:PlayTimelineAnimation()
                    end
                    index = index + 1
                    if index >= gridCount then
                        XLuaUiManager.SetMask(false, MaskKey)
                    end
                end
            end, 50 * i)
        end
    end
end

--endregion 任务奖励与格子事件

--region 任务面板导出

return XUiPanelRaceTask

--endregion 任务面板导出
