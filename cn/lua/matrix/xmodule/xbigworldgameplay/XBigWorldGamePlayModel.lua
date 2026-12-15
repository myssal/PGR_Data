---@class XBigWorldGamePlayModel : XModel
local XBigWorldGamePlayModel = XClass(XModel, "XBigWorldGamePlayModel")

local TableKey = {
    BigWorldActivity = {
        DirPath = XConfigUtil.DirectoryType.Client,
        ReadFunc = XConfigUtil.ReadType.IntAll,
        CacheType = XConfigUtil.CacheType.Normal,
    },
    BigWorldGoods = {
        DirPath = XConfigUtil.DirectoryType.Client,
        ReadFunc = XConfigUtil.ReadType.IntAll,
        CacheType = XConfigUtil.CacheType.Normal,
    },
    BigWorldGoodsGroup = {
        DirPath = XConfigUtil.DirectoryType.Client,
        ReadFunc = XConfigUtil.ReadType.IntAll,
        CacheType = XConfigUtil.CacheType.Normal,
    },
}

local ModuleKey = {
    BigWorldUniverseType = {
        Identifier = "WorldId",
        CacheType = XConfigUtil.CacheType.Normal,
    },
    BigWorldOpenGuide = {
        ReadFunc = XConfigUtil.ReadType.IntAll,
        CacheType = XConfigUtil.CacheType.Normal,
    }
}

local StageTableKey = {
    BigWorldStage = {
        DirPath = XConfigUtil.DirectoryType.Custom,
        Path = "Share/BigWorld/Fuben/Stage.tab",
        CacheType = XConfigUtil.CacheType.Normal,
        Identifier = "StageId",
    },
}

local StageLevelTableKey = {
    BigWorldStageLevel = {
        DirPath = XConfigUtil.DirectoryType.Share,
        CacheType = XConfigUtil.CacheType.Normal,
        Identifier = "StageId",
    },
}

local UniverseType2ModuleId = {
    [XEnumConst.DlcWorld.UniverseType.SkyGarden] = ModuleId.XSkyGarden,
    [XEnumConst.DlcWorld.UniverseType.Mainline] = ModuleId.XMainLineBW,
}

local LocalUtilBlockKey = { 
    [XEnumConst.DlcWorld.UniverseType.SkyGarden] = "SkyGarden",
}

local __SKY_GARDEN_VERSION__ = 1

---@param storyIds string[]
---@param conditionIds table<number, number>
---@return string|nil
local function GetStoryId(storyIds, conditionIds)
    for index, storyId in ipairs(storyIds) do
        local conditionId = conditionIds[index]
        if not XTool.IsNumberValid(conditionId) or XConditionManager.CheckCondition(conditionId) then
            return storyId
        end
    end
    return nil
end

function XBigWorldGamePlayModel:OnInit()
    -- 初始化内部变量ModuleKey
    -- 这里只定义一些基础数据, 请不要一股脑把所有表格在这里进行解析
    self._CurrentWorldId = 0
    self._CurrentLevelId = 0

    self._EntranceRedDict = {}
    self._OpenGuideIdDict = {}
    self._EntranceWorldMark = false --进入过的WorldId记录
    ---@type table<number, XBigWorldStageData>
    self._StageDataDict = {}
    self._ConfigUtil:InitConfigByTableKey("BigWorld/Common/Activity", TableKey)
    self._ConfigUtil:InitConfigByTableKey("BigWorld/Common", ModuleKey)
    self._ConfigUtil:InitConfigByTableKey("BigWorld/Fuben", StageTableKey)
    self._ConfigUtil:InitConfigByTableKey("StatusSyncFight/Level", StageLevelTableKey)
    
    self:InitLocalSave()
end

function XBigWorldGamePlayModel:OnClear()
end

function XBigWorldGamePlayModel:ClearPrivate()
end

function XBigWorldGamePlayModel:ResetAll()
    self._StageDataDict = {}
end

function XBigWorldGamePlayModel:InitLocalSave()
    for _, key in pairs(LocalUtilBlockKey) do
        local funcName = string.format("Get%sVersion", key)
        local func = self[funcName]
        if func then
            self._SaveUtil:SetCustomVersionGetFunc(handler(self, func), key)
        else
            XLog.Error("不存在获取版本号函数！" .. key)
        end
    end
end

-- region Config

---@param stageId number
---@param noTips boolean|nil
---@return XTableBigWorldStage|nil
function XBigWorldGamePlayModel:GetStageCfg(stageId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(StageTableKey.BigWorldStage, stageId, noTips)
end

---@return table<number, XTableBigWorldStage>
function XBigWorldGamePlayModel:GetStageConfigs()
    return self._ConfigUtil:GetByTableKey(StageTableKey.BigWorldStage)
end

---@param stageId number
---@return number|nil
function XBigWorldGamePlayModel:GetStageType(stageId)
    local stageConfig = self:GetStageCfg(stageId, true)
    return stageConfig and stageConfig.Type
end

---@param stageId number
---@return boolean
function XBigWorldGamePlayModel:IsKeepPlayingStory(stageId)
    local stageConfig = self:GetStageCfg(stageId, true)
    return stageConfig and stageConfig.KeepPlayingStory == 1 or false
end

---@param stageId number
---@param noTips boolean|nil
---@return XTableBigWorldStageLevel|nil
function XBigWorldGamePlayModel:GetStageLevelConfig(stageId, noTips)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(StageLevelTableKey.BigWorldStageLevel, stageId, noTips)
end

---@param stageId number
---@return string|nil
function XBigWorldGamePlayModel:GetBeginStoryId(stageId)
    local stageConfig = self:GetStageCfg(stageId, true)
    if not stageConfig then
        return nil
    end
    return GetStoryId(stageConfig.BeginStoryIds, stageConfig.BeginConditions)
end

---@param stageId number
---@return string|nil
function XBigWorldGamePlayModel:GetEndStoryId(stageId)
    local stageConfig = self:GetStageCfg(stageId, true)
    if not stageConfig then
        return nil
    end
    return GetStoryId(stageConfig.EndStoryIds, stageConfig.EndConditions)
end

---@param stageId number
---@param storyId string
---@return boolean
function XBigWorldGamePlayModel:IsStageBeginStory(stageId, storyId)
    local stageConfig = self:GetStageCfg(stageId, true)
    if not stageConfig then
        return false
    end

    for _, beginStoryId in ipairs(stageConfig.BeginStoryIds) do
        if beginStoryId == storyId then
            return true
        end
    end
    return false
end

function XBigWorldGamePlayModel:GetModuleIdByWorldId(worldId)
    ---@type XTableBigWorldUniverseType
    local config = self._ConfigUtil:GetCfgByTableKeyAndIdKey(ModuleKey.BigWorldUniverseType, worldId)
    local universeType = config and config.UniverseType or 0
    if not universeType or universeType <= 0 then
        XLog.Error(string.format("世界Id = %s, 不存在对应系统模块，请检查配置", worldId))
        return ModuleId.XBigWorld
    end

    local moduleId = UniverseType2ModuleId[universeType]
    if not moduleId then
        XLog.Error(string.format("世界Id = %s, 系统Id = %s，不存在对应模块，请联系程序添加！", worldId, universeType))
    end
    return moduleId
end

function XBigWorldGamePlayModel:GetUniverseType(worldId)
    ---@type XTableBigWorldUniverseType
    local config = self._ConfigUtil:GetCfgByTableKeyAndIdKey(ModuleKey.BigWorldUniverseType, worldId)
    local universeType = config and config.UniverseType or 0
    return universeType
end

-- endregion

function XBigWorldGamePlayModel:SetCurrentWorldId(worldId)
    self._CurrentWorldId = worldId
end

function XBigWorldGamePlayModel:GetCurrentWorldId()
    return self._CurrentWorldId
end

function XBigWorldGamePlayModel:SetCurrentLevelId(levelId)
    self._CurrentLevelId = levelId
end

function XBigWorldGamePlayModel:GetCurrentLevelId()
    return self._CurrentLevelId
end

---@return table<number, XTableBigWorldActivity>
function XBigWorldGamePlayModel:GetAllActivityTemplates()
    return self._ConfigUtil:GetByTableKey(TableKey.BigWorldActivity)
end

---@param activityId number
---@return table<number, table> -- XUiGridBWItem
function XBigWorldGamePlayModel:GetBigWorldActivityGoodsByActivityId(activityId)
    local activityCfg = self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.BigWorldActivity, activityId)
    if not activityCfg then return end

    return self:GetBigWorldGoodsByGroupId(activityCfg.GoodsGroupId)
end

---@param groupId number
---@return table<number, table> -- XUiGridBWItem
function XBigWorldGamePlayModel:GetBigWorldGoodsByGroupId(groupId)
    local groupCfg = self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.BigWorldGoodsGroup, groupId)
    if not groupCfg then return end

    local datas = {}
    local itemCount = 0
    local isIgnoreCount = groupCfg.IsIgnoreCount
    for _, goodsId in ipairs(groupCfg.GoodIds) do
        local data = {}
        local goodCfg = self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.BigWorldGoods, goodsId)
        data.TemplateId = goodCfg.TemplateId
        if not isIgnoreCount then
            data.Count = goodCfg.Count
        end
        itemCount = itemCount + 1
        datas[itemCount] = data
    end
    return datas
end

function XBigWorldGamePlayModel:GetOpenGuideIdList(universeType)
    local idList = self._OpenGuideIdDict[universeType]
    if idList then
        return idList
    end
    ---@type table<number, XTableBigWorldOpenGuide>
    local templates = self._ConfigUtil:GetByTableKey(ModuleKey.BigWorldOpenGuide)
    local dict = {}
    if XTool.IsTableEmpty(templates) then
        return dict
    end
    for _, template in pairs(templates) do
        local list = dict[template.UniverseType]
        if not list then
            list = {}
            dict[template.UniverseType] = list
        end
        list[#list + 1] = template
    end

    for _, list in pairs(dict) do
        ---@param a XTableBigWorldOpenGuide
        ---@param b XTableBigWorldOpenGuide
        table.sort(list, function(a, b) 
            local indexA = a.StepIndex
            local indexB = b.StepIndex
            if indexA ~= indexB then
                return indexA < indexB
            end
            return a.Id < b.Id
        end)
    end
    self._OpenGuideIdDict = dict
    
    return dict[universeType]
end

function XBigWorldGamePlayModel:Clear()
    self._CurrentWorldId = 0
    self._CurrentLevelId = 0
end

---添加大世界关卡数据，已存在时不覆盖。
---@param stageData XBigWorldStageData
function XBigWorldGamePlayModel:AddStageData(stageData)
    local stageId = stageData.StageId
    if not self._StageDataDict[stageId] then
        self._StageDataDict[stageId] = stageData
    end
end

---合并更新大世界通用关卡数据。
---@param stageList XBigWorldStageData[]
function XBigWorldGamePlayModel:UpdateStageData(stageList)
    for _, stageData in pairs(stageList) do
        self._StageDataDict[stageData.StageId] = stageData
    end
end

---使用登录全量快照重建大世界关卡数据。
---@param stageList XBigWorldStageData[]|nil
function XBigWorldGamePlayModel:ResetStageData(stageList)
    self._StageDataDict = {}
    self:UpdateStageData(stageList or table.empty)
end

---查询大世界关卡是否已经通关。
---@param stageId number
---@return boolean
function XBigWorldGamePlayModel:IsStagePassed(stageId)
    local stageData = self._StageDataDict[stageId]
    return stageData and stageData.Passed == true or false
end

---查询大世界关卡成就是否已经完成。
---@param stageId number
---@param achievementId number
---@param includePending boolean|nil 战中传true，默认只查询历史成就
---@return boolean
function XBigWorldGamePlayModel:IsStageAchievementCompleted(stageId, achievementId, includePending)
    local stageData = self._StageDataDict[stageId]
    if not stageData then
        return false
    end

    local completedAchievementIds = stageData.CompletedAchievementIds
    if completedAchievementIds and table.contains(completedAchievementIds, achievementId) then
        return true
    end
    local pendingAchievementIds = stageData.PendingCompletedAchievementIds
    return includePending == true and pendingAchievementIds ~= nil and table.contains(pendingAchievementIds, achievementId)
end

---追加服务端通知的待完成成就；首次进关尚未同步关卡数据时，只建立本地成就记录。
---@param stageId number
---@param achievementId number
function XBigWorldGamePlayModel:AddStagePendingCompletedAchievement(stageId, achievementId)
    local stageData = self._StageDataDict[stageId]
    if not stageData then
        stageData = { StageId = stageId }
        self._StageDataDict[stageId] = stageData
    end

    local pendingAchievementIds = stageData.PendingCompletedAchievementIds
    if not pendingAchievementIds then
        pendingAchievementIds = {}
        stageData.PendingCompletedAchievementIds = pendingAchievementIds
    end
    if not table.contains(pendingAchievementIds, achievementId) then
        table.insert(pendingAchievementIds, achievementId)
    end
end

---重置或放弃存档时只清空待完成成就，保留历史完成记录。
---@param stageId number
function XBigWorldGamePlayModel:ClearStagePendingCompletedAchievements(stageId)
    local stageData = self._StageDataDict[stageId]
    if stageData then
        stageData.PendingCompletedAchievementIds = nil
    end
end

---查询大世界关卡的前置关卡是否已经通关。
---@param stageId number
---@return boolean
function XBigWorldGamePlayModel:IsStagePrePassed(stageId)
    local stageConfig = self:GetStageCfg(stageId, true)
    if not stageConfig then
        return false
    end

    local preStageId = stageConfig.PreStageId
    return not XTool.IsNumberValid(preStageId) or self:IsStagePassed(preStageId)
end

---查询大世界关卡是否已经解锁。
---@param stageId number
---@return boolean isUnlocked
---@return string tips
function XBigWorldGamePlayModel:IsStageUnlocked(stageId)
    local stageConfig = self:GetStageCfg(stageId, true)
    if not stageConfig or not self:IsStagePrePassed(stageId) then
        return false, ""
    end

    local unlockCondition = stageConfig.UnlockCondition
    if XTool.IsNumberValid(unlockCondition) then
        return XConditionManager.CheckCondition(unlockCondition)
    end
    return true, ""
end

---@param stageId number
---@return XBigWorldStageData|nil
function XBigWorldGamePlayModel:GetStageData(stageId)
    return self._StageDataDict[stageId]
end

--region 入口红点

function XBigWorldGamePlayModel:UpdateEntranceRedPoint(data)
    if not data then
        return
    end
    self._EntranceRedDict = data.RedPoints
end

function XBigWorldGamePlayModel:UpdateEntranceWorldMark(worldIds)
    self._EntranceWorldMark = {}
    if not XTool.IsTableEmpty(worldIds) then
        for _, worldId in pairs(worldIds) do
            self._EntranceWorldMark[worldId] = true
        end
    end
end

function XBigWorldGamePlayModel:AddEntranceWorldMark(worldId)
    if not self._EntranceWorldMark then
        self._EntranceWorldMark = {}
    end
    self._EntranceWorldMark[worldId] = true
end

--- 检查空花入口红点
---@return boolean
function XBigWorldGamePlayModel:CheckSkyGardenEntranceRedPoint()
    if self:IsSkyGardenEntryRedPoint() then
        return true
    end
    return self._EntranceRedDict[XEnumConst.DlcWorld.UniverseType.SkyGarden]
end

function XBigWorldGamePlayModel:IsSkyGardenEntryRedPoint()
    local data = self._SaveUtil:GetDataByBlockKey(LocalUtilBlockKey[XEnumConst.DlcWorld.UniverseType.SkyGarden], "SkyGardenEntryRedPoint")
    if not data then
        return true
    end
    
    if XMVCA.XFunction:CheckEntryRedPoint(XFunctionManager.FunctionName.SkyGarden) then
        return true
    end
    return false
end

function XBigWorldGamePlayModel:MarkSkyGardenEntryRedPoint()
    XMVCA.XFunction:MarkEntryRedPoint(XFunctionManager.FunctionName.SkyGarden)
    self._SaveUtil:SaveDataByBlockKey(LocalUtilBlockKey[XEnumConst.DlcWorld.UniverseType.SkyGarden], "SkyGardenEntryRedPoint", true)
end

function XBigWorldGamePlayModel:GetSkyGardenVersion()
    return __SKY_GARDEN_VERSION__
end

function XBigWorldGamePlayModel:GetSkyGardenOpenGuideIdList()
    return self:GetOpenGuideIdList(XEnumConst.DlcWorld.UniverseType.SkyGarden)
end

function XBigWorldGamePlayModel:CheckEntryWorld(worldId)
    if not worldId or worldId <= 0 then
        return false
    end
    if not self._EntranceWorldMark then
        return false
    end
    return self._EntranceWorldMark[worldId] ~= nil
end

function XBigWorldGamePlayModel:CheckEnteredStage(stageId)
    if not XTool.IsNumberValid(stageId) then
        return false
    end
    if not self._StageDataDict then
        return false
    end
    return self._StageDataDict[stageId] ~= nil
end

--endregion



return XBigWorldGamePlayModel
