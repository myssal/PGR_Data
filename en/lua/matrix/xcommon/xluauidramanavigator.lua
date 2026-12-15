local CSXUiDramaNavigator = CS.XUiDramaNavigator

local XLuaUiDramaNavigator = {}

---@param chapterName string
---@param callback function|nil
---@param skipTo integer|nil
---@param stageId integer|nil
---@param optionInfos table<integer, integer>|nil
---@param isRelease boolean|nil 不传时默认释放普通UI栈，显式false保留不释放行为
function XLuaUiDramaNavigator.Open(chapterName, callback, skipTo, stageId, optionInfos, isRelease)
    if isRelease == nil then
        isRelease = true
    end
    if XMain.IsEditorDebug then
        XLog.Debug("开始播放AVG2.0剧情 ChapterName = " .. tostring(chapterName))
    end
    CSXUiDramaNavigator.Open(chapterName, isRelease == true, callback, skipTo or 0, stageId or 0, optionInfos)
end

function XLuaUiDramaNavigator.Exists(chapterName)
	return CSXUiDramaNavigator.Exists(chapterName)
end

return XLuaUiDramaNavigator
