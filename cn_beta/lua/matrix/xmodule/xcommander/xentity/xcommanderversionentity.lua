local XCommanderEntityBase = require("XModule/XCommander/XEntity/XCommanderEntityBase")
local XCommanderModuleEntity = require("XModule/XCommander/XEntity/XCommanderModuleEntity")

---@class XCommanderVersionEntity : XCommanderEntityBase
---@field private _OwnControl XCommanderControl
---@field private _Model XCommanderModel
local XCommanderVersionEntity = XClass(XCommanderEntityBase, "XCommanderVersionEntity")

---@param versionId number 版本id
function XCommanderVersionEntity:OnInit(versionId)
    self._VersionId = versionId or 0
    ---@type XCommanderModuleEntity[]
    self._ModuleEntitys = false

    self:_InitModules()
end

function XCommanderVersionEntity:IsNil()
    return not XTool.IsNumberValid(self._VersionId)
end

function XCommanderVersionEntity:GetVersionId()
    return self._VersionId
end

-- region 版本配置

---@return number[] 绑定的主线章节id列表
function XCommanderVersionEntity:GetMainlineIds()
    return self._OwnControl:GetMainlineIdsByVersionIdFromCommanderVersion(self._VersionId)
end

---@return string 章节LOGO
function XCommanderVersionEntity:GetChapterLogo()
    return self._OwnControl:GetChapterLogoByVersionIdFromCommanderVersion(self._VersionId)
end

---@return number 补给点上限（每满足多少兑换一个补给包）
function XCommanderVersionEntity:GetSupplyThreshold()
    return self._OwnControl:GetSupplyThresholdByVersionIdFromCommanderVersion(self._VersionId)
end

---@return number 补给包奖励礼包RewardId
function XCommanderVersionEntity:GetSupplyBoxTemplateId()
    return self._OwnControl:GetSupplyBoxTemplateIdByVersionIdFromCommanderVersion(self._VersionId)
end

---@return number 补给包道具id（礼包首个奖励道具）
function XCommanderVersionEntity:GetSupplyBoxItemId()
    local rewardId = self:GetSupplyBoxTemplateId()

    if not XTool.IsNumberValid(rewardId) then
        return 0
    end

    local rewardList = XRewardManager.GetRewardList(rewardId)

    if XTool.IsTableEmpty(rewardList) then
        return 0
    end

    local goods = rewardList[1]

    return goods and goods.TemplateId or 0
end

---@return number 当前已发放的补给包数量（背包中补给包道具数量）
function XCommanderVersionEntity:GetSupplyBoxCount()
    local itemId = self:GetSupplyBoxItemId()

    if not XTool.IsNumberValid(itemId) then
        return 0
    end

    return XGoodsCommonManager.GetGoodsCurrentCount(itemId) or 0
end

-- endregion

-- region 解锁状态

---@return boolean 该版本是否有高难模式（无则巅峰功能不存在）
function XCommanderVersionEntity:HasHardMode()
    return self._OwnControl:GetHasHardModeByVersionIdFromCommanderVersion(self._VersionId)
end

---@return number 巅峰功能解锁条件ConditionId（0=无条件）
function XCommanderVersionEntity:GetCondition()
    return self._OwnControl:GetConditionByVersionIdFromCommanderVersion(self._VersionId)
end

---@return boolean 巅峰功能是否解锁（版本有高难模式，且满足解锁条件）
function XCommanderVersionEntity:IsUnlock()
    if not self:HasHardMode() then
        return false
    end

    local isPass = XConditionManager.CheckConditionAndDefaultPass(self:GetCondition())

    return isPass
end

-- endregion

-- region 巅峰等级

---@return number 巅峰等级
function XCommanderVersionEntity:GetPeakLevel()
    local peakData = self._Model:GetPeakData(self._VersionId)

    return peakData and peakData.PeakLevel or 0
end

---@return number 巅峰经验（累计口径）
function XCommanderVersionEntity:GetPeakExp()
    local peakData = self._Model:GetPeakData(self._VersionId)

    return peakData and peakData.PeakExp or 0
end

---@return number 巅峰等级上限
function XCommanderVersionEntity:GetMaxPeakLevel()
    return self._OwnControl:GetMaxPeakLevelByVersionId(self._VersionId)
end

---@return boolean 巅峰是否满级
function XCommanderVersionEntity:IsPeakMax()
    return self:GetPeakLevel() >= self:GetMaxPeakLevel()
end

---@return number, number 当前巅峰经验进度：当前级已累积经验, 升到下一级所需经验（满级返回 0,0）
function XCommanderVersionEntity:GetPeakExpProgress()
    if self:IsPeakMax() then
        return 0, 0
    end

    local curExp = self:GetPeakExp() - self._OwnControl:GetPeakTotalExpByLevel(self._VersionId, self:GetPeakLevel())
    local needExp = self._OwnControl:GetPeakLevelUpExp(self._VersionId, self:GetPeakLevel() + 1)

    return curExp, needExp
end

-- endregion

-- region 巅峰点数

---@return number 累计获得的巅峰点数总量
function XCommanderVersionEntity:GetTotalPoints()
    local peakData = self._Model:GetPeakData(self._VersionId)

    return peakData and peakData.TotalPoints or 0
end

---@return number 已使用的巅峰点数
function XCommanderVersionEntity:GetUsedPoints()
    local peakData = self._Model:GetPeakData(self._VersionId)

    return peakData and peakData.UsedPoints or 0
end

---@return number 剩余可分配的巅峰点数
function XCommanderVersionEntity:GetRemainPoints()
    return self:GetTotalPoints() - self:GetUsedPoints()
end

---@return number 预览状态下的剩余可分配点数（扣除各模块预览等级的累计消耗）
function XCommanderVersionEntity:GetPreviewRemainPoints()
    local remain = self:GetTotalPoints()
    local moduleEntitys = self:GetModuleEntitys()

    if not XTool.IsTableEmpty(moduleEntitys) then
        for _, moduleEntity in pairs(moduleEntitys) do
            remain = remain - moduleEntity:GetTotalCostPoints(moduleEntity:GetPreviewLevel())
        end
    end

    return remain
end

---@return boolean 是否存在未保存的点数调整
function XCommanderVersionEntity:HasPreviewChanged()
    local moduleEntitys = self:GetModuleEntitys()

    if not XTool.IsTableEmpty(moduleEntitys) then
        for _, moduleEntity in pairs(moduleEntitys) do
            if moduleEntity:HasPreviewChanged() then
                return true
            end
        end
    end

    return false
end

function XCommanderVersionEntity:ClearPreview()
    local moduleEntitys = self:GetModuleEntitys()

    if not XTool.IsTableEmpty(moduleEntitys) then
        for _, moduleEntity in pairs(moduleEntitys) do
            moduleEntity:ClearPreview()
        end
    end
end

-- endregion

-- region 补给

---@return number 补给值余量
function XCommanderVersionEntity:GetSupply()
    return self._Model:GetSupply(self._VersionId)
end

---@return boolean 补给功能是否开启（巅峰满级后开启）
function XCommanderVersionEntity:IsSupplyEnable()
    return self:IsUnlock() and self:IsPeakMax()
end

---@return number, number 补给进度：当前补给值, 兑换所需补给值
function XCommanderVersionEntity:GetSupplyProgress()
    return self:GetSupply(), self:GetSupplyThreshold()
end

-- endregion

-- region 模块

---@return XCommanderModuleEntity[] 模块实体列表
function XCommanderVersionEntity:GetModuleEntitys()
    return self._ModuleEntitys or table.empty
end

---@return XCommanderModuleEntity
function XCommanderVersionEntity:GetModuleEntityById(moduleId)
    local moduleEntitys = self:GetModuleEntitys()

    if not XTool.IsTableEmpty(moduleEntitys) then
        for _, moduleEntity in pairs(moduleEntitys) do
            if moduleEntity:GetModuleId() == moduleId then
                return moduleEntity
            end
        end
    end

    return nil
end

-- endregion

function XCommanderVersionEntity:_InitModules()
    self._ModuleEntitys = {}

    if self:IsNil() then
        return
    end

    local moduleIds = self._OwnControl:GetModuleIdsByVersionId(self._VersionId)

    if not XTool.IsTableEmpty(moduleIds) then
        for _, moduleId in pairs(moduleIds) do
            table.insert(self._ModuleEntitys, self:AddChildEntity(XCommanderModuleEntity, self._VersionId, moduleId))
        end
    end
end

return XCommanderVersionEntity
