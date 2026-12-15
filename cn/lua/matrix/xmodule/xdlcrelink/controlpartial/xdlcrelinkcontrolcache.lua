---@type XDlcRelinkControl
local XDlcRelinkControl = XClassPartial('XDlcRelinkControl')

--region 本地信息相关

--- 获取角色风格查看状态的存储Key
function XDlcRelinkControl:GetCharacterStyleViewedKey(characterId, styleType)
    local activityId = self._Model:GetActivityId()
    return string.format("DlcRelinkCharacterStyleViewed_%s_%s_%s_%s", XPlayer.Id, activityId, characterId, styleType)
end

--- 检查角色风格是否已查看
function XDlcRelinkControl:CheckCharacterStyleViewed(characterId, styleType)
    if not XTool.IsNumberValid(characterId) or not XTool.IsNumberValid(styleType) then
        return false
    end
    local key = self:GetCharacterStyleViewedKey(characterId, styleType)
    return XSaveTool.GetData(key) or false
end

--- 记录角色风格为已查看
function XDlcRelinkControl:RecordCharacterStyleViewed(characterId, styleType)
    if not XTool.IsNumberValid(characterId) or not XTool.IsNumberValid(styleType) then
        return
    end
    local key = self:GetCharacterStyleViewedKey(characterId, styleType)
    if not XSaveTool.GetData(key) then
        XSaveTool.SaveData(key, true)
    end
end

--- 获取装备查看状态的存储Key
function XDlcRelinkControl:GetEquipViewedKey()
    local activityId = self._Model:GetActivityId()
    return string.format("DlcRelinkEquipViewed_%s_%s", XPlayer.Id, activityId)
end

--- 检查装备是否已查看
function XDlcRelinkControl:CheckEquipViewed(equipUid)
    if not XTool.IsNumberValid(equipUid) then
        return false
    end
    local key = self:GetEquipViewedKey()
    local viewedData = XSaveTool.GetData(key) or {}
    return viewedData[equipUid] or false
end

--- 记录装备为已查看
function XDlcRelinkControl:RecordEquipViewed(equipUid)
    if not XTool.IsNumberValid(equipUid) then
        return
    end
    local key = self:GetEquipViewedKey()
    local viewedData = XSaveTool.GetData(key) or {}
    if not viewedData[equipUid] then
        viewedData[equipUid] = true
        XSaveTool.SaveData(key, viewedData)
    end
end

--- 记录所有装备为已查看
function XDlcRelinkControl:RecordAllEquipViewed()
    local equipUids = self:GetAllEquipUids()
    if XTool.IsTableEmpty(equipUids) then
        return
    end
    local key = self:GetEquipViewedKey()
    local viewedData = XSaveTool.GetData(key) or {}
    local isChanged = false
    for _, equipUid in pairs(equipUids) do
        if XTool.IsNumberValid(equipUid) and not viewedData[equipUid] then
            viewedData[equipUid] = true
            isChanged = true
        end
    end
    if isChanged then
        XSaveTool.SaveData(key, viewedData)
    end
end

--- 获取缓存的关卡Id列表的存储Key
function XDlcRelinkControl:GetSelectLevelIdsKey()
    local activityId = self._Model:GetActivityId()
    return string.format("DlcRelinkSelectLevelIds_%s_%s", XPlayer.Id, activityId)
end

--- 获取缓存的关卡Id列表
--- 本地缓存只服务教学关/训练关，普通关/挑战关由服务端在创建房间时下发
---@return number[] | nil
function XDlcRelinkControl:GetSelectLevelIdsCache()
    local key = self:GetSelectLevelIdsKey()
    return XSaveTool.GetData(key) or nil
end

--- 记录缓存的关卡Id列表
---@param levelIds number[] 传 nil 表示清空缓存
function XDlcRelinkControl:RecordSelectLevelIdsCache(levelIds)
    local key = self:GetSelectLevelIdsKey()
    XSaveTool.SaveData(key, levelIds or false)
end

--- 获取技能描述是否为详细
function XDlcRelinkControl:GetSkillDescIsDetail()
    return self._Model:GetSkillDescIsDetail()
end

--- 设置技能描述是否为详细
function XDlcRelinkControl:SetSkillDescIsDetail(isDetail)
    self._Model:SetSkillDescIsDetail(isDetail)
end

--- 获取装备描述是否为详细
function XDlcRelinkControl:GetEquipAttrDescIsDetail()
    return self._Model:GetEquipAttrDescIsDetail()
end

--- 设置装备描述是否为详细
function XDlcRelinkControl:SetEquipAttrDescIsDetail(isDetail)
    self._Model:SetEquipAttrDescIsDetail(isDetail)
end

--- 获取角色详情页签选中记录的存储Key
function XDlcRelinkControl:GetCharacterInfoTabKey()
    local activityId = self._Model:GetActivityId()
    return string.format("DlcRelinkCharacterInfoTab_%s_%s", XPlayer.Id, activityId)
end

--- 获取角色详情页签选中记录
---@return number|nil
function XDlcRelinkControl:GetCharacterInfoTabCache()
    local index = XSaveTool.GetData(self:GetCharacterInfoTabKey())
    return XTool.IsNumberValid(index) and index or nil
end

--- 记录角色详情页签选中记录
function XDlcRelinkControl:RecordCharacterInfoTabCache(index)
    if not XTool.IsNumberValid(index) then
        return
    end
    XSaveTool.SaveData(self:GetCharacterInfoTabKey(), index)
end

--endregion

--region 红点相关

--- 检查关卡是否有新解锁的红点
function XDlcRelinkControl:CheckLevelHasNewUnlock(levelId)
    return self._Model:CheckLevelHasNewUnlock(levelId)
end

--- 检查章节下是否有任何新解锁的关卡
function XDlcRelinkControl:CheckChapterHasAnyNewLevel(chapterId)
    return self._Model:CheckChapterHasAnyNewLevel(chapterId)
end

--- 记录关卡为已查看
function XDlcRelinkControl:RecordLevelViewed(levelId)
    return self._Model:RecordLevelViewed(levelId)
end

--- 检查商店任务红点通过配置Id
function XDlcRelinkControl:CheckShopTaskRedPointByConfigId(configId)
    if not XTool.IsNumberValid(configId) then
        return false
    end

    local type = self:GetShopTaskType(configId)
    if type ~= XEnumConst.DlcRelink.ShopTaskType.Task then
        return false
    end

    local taskTimelineIds = self:GetShopTaskParamId(configId)
    if XTool.IsTableEmpty(taskTimelineIds) then
        return false
    end

    for _, taskTimelineId in ipairs(taskTimelineIds) do
        local taskDataList = XDataCenter.TaskManager.GetTimeLimitTaskListByGroupId(taskTimelineId)
        if not XTool.IsTableEmpty(taskDataList) then
            for _, taskData in ipairs(taskDataList) do
                if taskData and taskData.State == XDataCenter.TaskManager.TaskState.Achieved then
                    return true
                end
            end
        end
    end
    return false
end

--- 检查角色风格是否有新解锁的红点
function XDlcRelinkControl:CheckCharacterStyleHasNewUnlock(characterId, styleType)
    if not XTool.IsNumberValid(characterId) or not XTool.IsNumberValid(styleType) then
        return false
    end
    -- 风格未解锁，不显示红点
    if not self:CheckCharacterStyleUnlock(characterId, styleType) then
        return false
    end
    -- 风格已查看，不显示红点
    if self:CheckCharacterStyleViewed(characterId, styleType) then
        return false
    end
    return true
end

--- 检查当前角色是否有新解锁的风格红点
function XDlcRelinkControl:CheckCharacterHasAnyNewStyle(characterId)
    if not XTool.IsNumberValid(characterId) then
        return false
    end
    for _, styleType in pairs(XEnumConst.DlcRelink.StyleTypeEnum) do
        local configId = self:GetCharacterConfigId(characterId, styleType)
        local config = self._Model:GetCharacterConfig(configId, true)
        if config and self:CheckCharacterStyleHasNewUnlock(characterId, styleType) then
            return true
        end
    end
    return false
end

--- 检查角色升级红点：未满级 且 当前拥有的经验书足以触发至少升一级
function XDlcRelinkControl:CheckCharacterLevelUpRedDot(characterId)
    if self:IsCharacterMaxLevel(characterId) then
        return false
    end
    -- 升下一级所需经验（条件受限时为0，表示升不上去）
    local curLevel = self:GetCharacterCurLevel(characterId)
    local needExp = self:GetCharacterNextLevelNeedExp(characterId, curLevel)
    if needExp <= 0 then
        return false
    end
    -- 当前经验 + 全部持有经验书 能否够到下一级
    return self:GetCharacterCurExp(characterId) + self:CalcOwnedExpBooksTotalExp() >= needExp
end

--endregion

return XDlcRelinkControl
