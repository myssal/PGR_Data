local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")
local XDynamicGridTask = require("XUi/XUiTask/XDynamicGridTask")

--- 版本活动任务指引
---@class XUiActivityEntryVersionActive: XUiActivityEntryBase
---@field protected _Control
---@field Parent
local XUiActivityEntryVersionActive = XClass(XUiActivityEntryBase, "XUiActivityEntryVersionActive")

local CSLayoutRebuilder = CS.UnityEngine.UI.LayoutRebuilder


function XUiActivityEntryVersionActive:_InitComponents()
    self:_InitTitleArea()
end

function XUiActivityEntryVersionActive:OnInitExtra()
    self.DynamicTable = XUiHelper.DynamicTableNormal(self, self.SViewTask, XDynamicGridTask)
end

function XUiActivityEntryVersionActive:_InitTitleArea()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)

    if XTool.IsNumberValidEx(self.Config.TemporaryShowTime) then
        self.TitleTag:SetTimeProvider(function()
            return self:_GetRemainTime()
        end)
    end

    self.TxtActivityName.text = self.Config.Name
    self.TxtActivityInfo.text = self.Config.ShortDes

    -- 文本/名图变更后立即重算标题区布局：TxtActivityInfo 挂 ContentSizeFitter，不主动刷会留半排
    CSLayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

function XUiActivityEntryVersionActive:OnShowContent()
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_TASK, self.OnRefreshExtra, self)
    XEventManager.AddEventListener(XEventId.EVENT_TASK_SYNC, self.OnRefreshExtra, self)
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_MULTI, self.OnRefreshExtra, self)
    XEventManager.AddEventListener(XEventId.EVENT_TASK_FINISH_FAIL, self.OnRefreshExtra, self)
end

function XUiActivityEntryVersionActive:OnHideContent()
    self.Super.OnHideContent(self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_TASK, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_SYNC, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_MULTI, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_FINISH_FAIL, self.OnRefreshExtra, self)
end

---兜底清理（防 Release 路径未走 OnHideContent）：事件监听可能残留并强引用本实例
function XUiActivityEntryVersionActive:OnDisposeExtra()
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_TASK, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_SYNC, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_MULTI, self.OnRefreshExtra, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TASK_FINISH_FAIL, self.OnRefreshExtra, self)

    if self.DynamicTable then
        self.DynamicTable:RecycleAllTableGrid()
        self.DynamicTable = nil
    end
end

---刷新子 Prefab 专属内容
function XUiActivityEntryVersionActive:OnRefreshExtra()
    -- 迟到回调（异步/释放窗口）不触碰已释放实例：Config/DynamicTable 届时已失效
    if not self:IsValid() then
        return
    end

    local taskList = self:_GetTaskDatas()
    
    self.DynamicTable:SetDataSource(taskList)
    self.DynamicTable:ReloadDataASync()
end

---标题区倒计时：本期剩余时间（秒），与旧入口 XCountDown("SingleBossReset") 同源
function XUiActivityEntryVersionActive:_GetRemainTime()
    if XTool.IsNumberValidEx(self.Config.TemporaryShowTime) then
        local now = XTime.GetServerNowTimestamp()
        local endTime = XFunctionManager.GetEndTimeByTimeId(self.Config.TemporaryShowTime)
        
        return endTime - now
    end
    
    return 0
end


function XUiActivityEntryVersionActive:_GetTaskDatas()
    local taskGroupIdStr = self.Config.SubTableKey

    if not string.IsNilOrEmpty(taskGroupIdStr) and string.IsNumeric(taskGroupIdStr) then
        local taskGroupId = tonumber(taskGroupIdStr)
        
        return XDataCenter.TaskManager.GetTimeLimitTaskListByGroupId(taskGroupId, true)
    end
    
    return table.empty
end

--动态列表事件
function XUiActivityEntryVersionActive:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self.DynamicTable.DataSource[index]
        grid.RootUi = self.Parent
        grid:ResetData(data)
    end
end

return XUiActivityEntryVersionActive