local CSXUiDramaNavigator = CS.XUiDramaNavigator

local XLuaUiDramaNavigator = {}

---@param chapterName string
---@param callback function|nil
---@param skipTo integer|nil
---@param stageId integer|nil
function XLuaUiDramaNavigator.Open(chapterName, callback, skipTo, stageId)
    if XMain.IsEditorDebug then
        XLog.Debug("开始播放AVG2.0剧情 ChapterName = " .. tostring(chapterName))
    end
    CSXUiDramaNavigator.Open(chapterName, callback, skipTo or 0, stageId or 0)
end

function XLuaUiDramaNavigator.Exists(chapterName)
	return CSXUiDramaNavigator.Exists(chapterName)
end

return XLuaUiDramaNavigator
