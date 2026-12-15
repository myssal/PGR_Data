local XUiMainLineBWPanelChapterMap = require("XUi/XUiMainLineBW/XUiMainLineBWPanelChapterMap")

---@class XUiMainLineBWPanelChapterMapSkyGarden : XUiMainLineBWPanelChapterMap
---@field protected _Control XMainLineBWControl
local XUiMainLineBWPanelChapterMapSkyGarden = XClass(XUiMainLineBWPanelChapterMap, "XUiMainLineBWPanelChapterMapSkyGarden")

---注册空花入口。
function XUiMainLineBWPanelChapterMapSkyGarden:OnCustomStart()
    if not self.BtnGarden then
        XLog.Error("MainLineBW 空花章节地图缺少 BtnGarden")
        return
    end

    self.BtnGarden:AddEventListener(handler(self, self._OnBtnSkyGardenClick))
end

--- 每次打开章节地图时刷新空花入口。
function XUiMainLineBWPanelChapterMapSkyGarden:OnCustomEnable()
    self:_RefreshSkyGardenEntranceShow()
end

function XUiMainLineBWPanelChapterMapSkyGarden:_OnBtnSkyGardenClick()
    XLuaUiManager.Open("UiMainLineBWPopupSkyGardenDetail")
end

function XUiMainLineBWPanelChapterMapSkyGarden:_RefreshSkyGardenEntranceShow()
    if not self.BtnGarden then
        return
    end

    local showConfig = self._Control:GetClientConfig("FaoSkyGardenEntryCondition")
    local showCondition = tonumber(showConfig.Params[1]) or 0
    local isConditionPassed = not XTool.IsNumberValidEx(showCondition) or XConditionManager.CheckCondition(showCondition)
    local canSkip = self:_CheckSkyGardenTaskCanSkip()
    local isShow = isConditionPassed and canSkip
    self.BtnGarden.gameObject:SetActiveEx(isShow)
    if not isShow then
        return
    end

    local isComplete = self:_CheckSkyGardenTaskFinish()
    self.BtnGarden:ShowReddot(not isComplete)
    self.BtnGarden:SetButtonState(isComplete and CS.UiButtonState.Disable or CS.UiButtonState.Normal)
end

---@return boolean
function XUiMainLineBWPanelChapterMapSkyGarden:_CheckSkyGardenTaskCanSkip()
    local entryConfig = self._Control:GetClientConfig("FaoSkyGardenEntry")
    local taskId = tonumber(entryConfig.Params[1]) or 0
    if not XTool.IsNumberValidEx(taskId) then
        return false
    end

    local taskTemplate = XTaskConfig.GetTaskCfgById(taskId)
    return taskTemplate and XTool.IsNumberValidEx(taskTemplate.SkipId) or false
end

---@return boolean
function XUiMainLineBWPanelChapterMapSkyGarden:_CheckSkyGardenTaskFinish()
    local entryConfig = self._Control:GetClientConfig("FaoSkyGardenEntry")
    local taskId = tonumber(entryConfig.Params[1]) or 0
    if not XTool.IsNumberValidEx(taskId) then
        return false
    end

    return XDataCenter.TaskManager.CheckTaskFinished(taskId)
end

return XUiMainLineBWPanelChapterMapSkyGarden
