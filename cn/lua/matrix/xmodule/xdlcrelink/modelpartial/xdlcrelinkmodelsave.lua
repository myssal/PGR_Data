---@type XDlcRelinkModel
local XDlcRelinkModel = XClassPartial('XDlcRelinkModel')

--region 本地信息相关

--- 获取关卡查看状态的存储Key
function XDlcRelinkModel:GetLevelViewedKey(levelId)
    local activityId = self:GetActivityId()
    return string.format("DlcRelinkLevelViewed_%s_%s_%s", XPlayer.Id, activityId, levelId)
end

--- 检查关卡是否已查看
function XDlcRelinkModel:CheckLevelViewed(levelId)
    if not XTool.IsNumberValid(levelId) then
        return true
    end
    local key = self:GetLevelViewedKey(levelId)
    return XSaveTool.GetData(key) or false
end

--- 记录关卡为已查看
function XDlcRelinkModel:RecordLevelViewed(levelId)
    if not XTool.IsNumberValid(levelId) then
        return
    end
    if not self:CheckLevelUnlock(levelId) then
        return
    end
    local key = self:GetLevelViewedKey(levelId)
    if not XSaveTool.GetData(key) then
        XSaveTool.SaveData(key, true)
    end
end

--- 获取技能描述是否为详细
function XDlcRelinkModel:GetSkillDescIsDetail()
    return self._SaveUtil:GetData('IsSkillDescIsDetail') or false
end

--- 设置技能描述是否为详细
function XDlcRelinkModel:SetSkillDescIsDetail(isDetail)
    self._SaveUtil:SaveData('IsSkillDescIsDetail', isDetail)
end

--- 获取装备描述是否为详细
function XDlcRelinkModel:GetEquipAttrDescIsDetail()
    local result = self._SaveUtil:GetData('IsEquipAttrDescIsDetail')

    if result == nil then
        return true
    end

    return result
end

--- 设置装备描述是否为详细
function XDlcRelinkModel:SetEquipAttrDescIsDetail(isDetail)
    self._SaveUtil:SaveData('IsEquipAttrDescIsDetail', isDetail)
end

--endregion

--region 红点相关

--- 检查关卡是否有新解锁的红点
function XDlcRelinkModel:CheckLevelHasNewUnlock(levelId)
    if not XTool.IsNumberValid(levelId) then
        return false
    end
    -- 关卡未解锁，不显示红点
    if not self:CheckLevelUnlock(levelId) then
        return false
    end
    -- 关卡已通关，不显示红点
    if self:CheckLevelPassed(levelId) then
        return false
    end
    -- 关卡已查看，不显示红点
    if self:CheckLevelViewed(levelId) then
        return false
    end
    return true
end

--- 检查章节下是否有任何新解锁的关卡
function XDlcRelinkModel:CheckChapterHasAnyNewLevel(chapterId)
    if not XTool.IsNumberValid(chapterId) then
        return false
    end

    -- 检查章节是否解锁
    if not self:CheckChapterUnlock(chapterId) then
        return false
    end

    -- 检查章节下的关卡是否有新解锁
    local levelIds = self:GetChapterLevelIds(chapterId)
    for _, levelId in ipairs(levelIds) do
        if self:CheckLevelHasNewUnlock(levelId) then
            return true
        end
    end
    return false
end

--endregion

return XDlcRelinkModel
