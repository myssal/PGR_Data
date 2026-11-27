---@class XUiMainLineBWTask : XLuaUi
---@field _Control XMainLineBWControl
local XUiMainLineBWTask = XLuaUiManager.Register(XLuaUi, "UiMainLineBWTask")

function XUiMainLineBWTask:OnAwake()
    -- 隐藏挑战目标
    self.PanelTreasure.gameObject:SetActiveEx(false)

    -- 初始化UiObject引用
    self.PanelTaskStory.gameObject:SetActiveEx(true)
    self.UiObj = {}
    XTool.InitUiObjectByUi(self.UiObj, self.PanelTaskStory)
    self.UiObj.GridTask.gameObject:SetActiveEx(false)

    -- 隐藏下方PanelCourse
    self.UiObj.PanelCourse.gameObject:SetActiveEx(false)
    self.UiObj.PanelCourseReward.gameObject:SetActiveEx(false)

    -- 修改PanelTaskStoryList参数
    local clientConfig = self._Control:GetClientConfig("PanelTaskStoryListBottom")
    local bottom = clientConfig.Params[1]
    local panelTaskStoryList = self.UiObj.PanelTaskStoryList
    panelTaskStoryList.offsetMin = XLuaVector2.New(panelTaskStoryList.offsetMin.x, tonumber(bottom))

    self:InitButtonGroup()
    self:InitDynamicTable()
    self:RegisterUiEvents()
end

--- 初始化指定主线对应的任务组。
---@param mainId number 主线标识
function XUiMainLineBWTask:OnStart(mainId)
    self.MainId = mainId
    local mainConfig = self._Control.ChapterControl:GetMainConfig(mainId)
    self.TaskGroupId = mainConfig.TaskGroupId
end

function XUiMainLineBWTask:OnEnable()
    self:Refresh()
end

function XUiMainLineBWTask:OnDestroy()
    self:StopAnimationTimer()
end

--- 返回任务页面需要监听的事件列表。
---@return number[] eventIds
function XUiMainLineBWTask:OnGetLuaEvents()
    return {
        XEventId.EVENT_TASK_SYNC,
    }
end

--- 处理任务同步事件并刷新动态列表。
---@param evt number 事件标识
function XUiMainLineBWTask:OnNotify(evt)
    if evt == XEventId.EVENT_TASK_SYNC then
        self:RefreshDynamicTable()
    end
end

function XUiMainLineBWTask:InitButtonGroup()
    self.BtnTab2.gameObject:SetActiveEx(false)
    self.Buttons = {self.BtnTab1, self.BtnTab2}
    self.PanelTab:Init(self.Buttons, function(index) self:OnSelectBtnTab(index) end)
    self.PanelTab:SelectIndex(1)
end

function XUiMainLineBWTask:OnSelectBtnTab()

end

function XUiMainLineBWTask:RegisterUiEvents()
    self:RegisterClickEvent(self.BtnBack, self.OnBtnBackClick)
    self:RegisterClickEvent(self.BtnMainUi, self.OnBtnMainUiClick)
end

function XUiMainLineBWTask:OnBtnBackClick()
    self:Close()
end

function XUiMainLineBWTask:OnBtnMainUiClick()
    XLuaUiManager.RunMain()
end

function XUiMainLineBWTask:Refresh()
    self:RefreshDynamicTable()
end

--- 初始化任务动态列表及其网格代理。
function XUiMainLineBWTask:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    local XDynamicGridTask = require("XUi/XUiTask/XDynamicGridTask")
    self.DynamicTable = XDynamicTableNormal.New(self.UiObj.PanelTaskStoryList.gameObject)
    self.DynamicTable:SetProxy(XDynamicGridTask)
    self.DynamicTable:SetDelegate(self)
end

--- 根据当前任务组重新加载动态列表数据。
function XUiMainLineBWTask:RefreshDynamicTable()
    self.GridCount = 0
    self.TaskDatas = XDataCenter.TaskManager.GetStoryTaskListByGroupId(self.TaskGroupId)
    self.UiObj.PanelNoneStoryTask.gameObject:SetActive(#self.TaskDatas <= 0)
    self.DynamicTable:SetDataSource(self.TaskDatas)
    self.DynamicTable:ReloadDataASync()
end

--- 响应动态列表创建网格和重载完成事件。
---@param event number 动态列表事件标识
---@param index number 网格序号
---@param grid XDynamicGridTask 当前网格
function XUiMainLineBWTask:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self.TaskDatas[index]
        grid:ResetData(data)
        self.GridCount = self.GridCount + 1
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        local grids = self.DynamicTable:GetGrids()
        self.GridIndex = 1
        self:StopAnimationTimer()
        self.AnimationTimerId = XScheduleManager.Schedule(function()
            local item = grids[self.GridIndex]
            if item then
                item.GameObject:SetActive(true)
                item:PlayAnimation()
            end
            self.GridIndex = self.GridIndex + 1
        end, 50, self.GridCount, 0)
    end
end

function XUiMainLineBWTask:StopAnimationTimer()
    if self.AnimationTimerId then
        XScheduleManager.UnSchedule(self.AnimationTimerId)
        self.AnimationTimerId = nil
    end
end

return XUiMainLineBWTask
