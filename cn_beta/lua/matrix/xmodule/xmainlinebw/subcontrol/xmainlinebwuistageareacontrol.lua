---@class XMainLineBWUiStageAreaControl : XControl
---@field private _Model XMainLineBWModel
---@field _MainControl XMainLineBWControl
local XMainLineBWUiStageAreaControl = XClass(XControl, "XMainLineBWUiStageAreaControl", true)

--- XControl 基类要求子类覆盖 OnRelease，当前没有需要手工释放的资源。
function XMainLineBWUiStageAreaControl:OnRelease()
end

---@param chapterId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineStageAreaGroup|nil
function XMainLineBWUiStageAreaControl:GetStageAreaGroupConfig(chapterId, noTips)
    return self._Model.ConfigModel:GetStageAreaGroupConfig(chapterId, noTips)
end

---@param areaId number
---@param noTips boolean|nil 是否忽略配置缺失日志
---@return XTableBigWorldMainlineStageArea|nil
function XMainLineBWUiStageAreaControl:GetStageAreaConfig(areaId, noTips)
    return self._Model.ConfigModel:GetStageAreaConfig(areaId, noTips)
end

function XMainLineBWUiStageAreaControl:CheckChapterHasAreaGroup(chapterId)
    local config = self:GetStageAreaGroupConfig(chapterId, true)
    return config ~= nil
end

function XMainLineBWUiStageAreaControl:GetChapterAreaCount(chapterId)
    local config = self:GetStageAreaGroupConfig(chapterId, true)
    return config and #config.AreaIds or 0
end

--- 查询关卡在指定章节分区配置中的序号。
---@param chapterId number
---@param stageId number
---@return number|nil areaIndex
function XMainLineBWUiStageAreaControl:GetAreaIndexByStageId(chapterId, stageId)
    local areaGroupConfig = self:GetStageAreaGroupConfig(chapterId)
    if not areaGroupConfig then
        return nil
    end

    for areaIndex, areaId in ipairs(areaGroupConfig.AreaIds) do
        local areaConfig = self:GetStageAreaConfig(areaId)
        if areaConfig then
            for _, memberStageId in ipairs(areaConfig.AreaStageIds) do
                if memberStageId == stageId then
                    return areaIndex
                end
            end
        end
    end
    return nil
end

--- 区域内存在可显示关卡或消息时允许显示区域入口。
---@param areaId number
---@return boolean
function XMainLineBWUiStageAreaControl:CheckAreaIsOpen(areaId)
    local areaConfig = self:GetStageAreaConfig(areaId)
    if not areaConfig then
        return false
    end

    for _, stageId in ipairs(areaConfig.AreaStageIds) do
        if self._MainControl.StageControl:IsStageShow(stageId) then
            return true
        end
    end

    for _, messagePositionId in ipairs(areaConfig.AreaMessagePositionIds) do
        if self._MainControl.MessageControl:CheckMessageCanShowById(messagePositionId) then
            return true
        end
    end

    return false
end

return XMainLineBWUiStageAreaControl
