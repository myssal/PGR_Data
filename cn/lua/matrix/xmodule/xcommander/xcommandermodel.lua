---@class XCommanderModel: XModelBase
local XCommanderModel = XClass(XModelBase, "XCommanderModel")

function XCommanderModel:OnInit()
    ---@type BigWorldCommanderData 服务器下发的指挥官数据
    self._CommanderData = false
    ---@type table<number, boolean> 已解锁技能哈希集（由 UnlockedSkills 列表转换，便于查询）
    self._UnlockedSkillSet = {}
    self._IsCommanderTrainingShielded = false
    ---@type number|nil 养成入口指定的Npc宇宙类型，未指定时回退当前玩法
    self._NpcUniverseType = nil
end

function XCommanderModel:ClearPrivate()
    -- XLog.Error("请对内部数据进行清理")
    self._NpcUniverseType = nil
end

function XCommanderModel:ResetAll()
    self._CommanderData = false
    self._UnlockedSkillSet = {}
    self._IsCommanderTrainingShielded = false
    self._NpcUniverseType = nil
end

function XCommanderModel:SetCommanderTrainingShielded(isShielded)
    self._IsCommanderTrainingShielded = isShielded
end

function XCommanderModel:GetCommanderTrainingShielded()
    return self._IsCommanderTrainingShielded
end

---@param universeType number|nil nil表示恢复读取当前玩法
function XCommanderModel:SetNpcUniverseType(universeType)
    self._NpcUniverseType = universeType
end

function XCommanderModel:GetNpcUniverseType()
    return self._NpcUniverseType
end

-- region 数据更新

---@param data BigWorldCommanderData
function XCommanderModel:UpdateCommanderData(data)
    self._CommanderData = data

    self:_RebuildUnlockedSkillSet()
end

---@param data NotifyCommanderLevelUpdate 等级/经验变化通知
function XCommanderModel:UpdateCommanderLevelData(data)
    if not self._CommanderData then
        return
    end

    self._CommanderData.BaseLevel = data.BaseLevel
    self._CommanderData.BaseExp = data.BaseExp
    self._CommanderData.SupplyByVersion[data.VersionId] = data.Supply
    if data.UnlockedSkills ~= nil then
        self:UpdateCommanderUnlockedSkillsData(data.UnlockedSkills)
    end

    self:UpdateCommanderPeakData(data.PeakData)
end

---@param skills number[] 解锁后的全部已解锁技能（全量覆盖）
function XCommanderModel:UpdateCommanderUnlockedSkillsData(skills)
    if not self._CommanderData then
        return
    end

    self._CommanderData.UnlockedSkills = skills or {}

    self:_RebuildUnlockedSkillSet()
end

---@param data BigWorldCommanderPeakData 单个版本的巅峰数据（可能为nil）
function XCommanderModel:UpdateCommanderPeakData(data)
    if not self._CommanderData or not data then
        return
    end

    local peakDatas = self._CommanderData.PeakDataList

    if XTool.IsTableEmpty(peakDatas) then
        self._CommanderData.PeakDataList = { data }
        return
    end

    local isFind = false

    for i, peakData in pairs(peakDatas) do
        if peakData.VersionId == data.VersionId then
            isFind = true
            peakDatas[i] = data
            break
        end
    end

    if not isFind then
        table.insert(peakDatas, data)
    end
end

-- endregion

-- region 数据读取

---@return BigWorldCommanderData
function XCommanderModel:GetCommanderData()
    return self._CommanderData
end

---@return boolean 数据是否已拉取
function XCommanderModel:IsDataValid()
    return self._CommanderData ~= false and self._CommanderData ~= nil
end

---@return number 基础等级
function XCommanderModel:GetBaseLevel()
    return self:IsDataValid() and self._CommanderData.BaseLevel or 0
end

---@return number 基础经验（累计口径）
function XCommanderModel:GetBaseExp()
    return self:IsDataValid() and self._CommanderData.BaseExp or 0
end

---@return number 当前版本id
function XCommanderModel:GetCurVersionId()
    return self:IsDataValid() and self._CommanderData.CurVersionId or 0
end

---@return number[] 全部已解锁技能
function XCommanderModel:GetUnlockedSkills()
    if not self:IsDataValid() then
        return table.empty
    end

    return self._CommanderData.UnlockedSkills
end

---@return boolean 技能是否已解锁
function XCommanderModel:IsSkillUnlocked(skillId)
    return self._UnlockedSkillSet[skillId] == true
end

---@return BigWorldCommanderPeakData 指定版本的巅峰数据
function XCommanderModel:GetPeakData(versionId)
    if not self:IsDataValid() then
        return nil
    end

    local peakDatas = self._CommanderData.PeakDataList

    if not XTool.IsTableEmpty(peakDatas) then
        for _, peakData in pairs(peakDatas) do
            if peakData.VersionId == versionId then
                return peakData
            end
        end
    end

    return nil
end

---@return BigWorldCommanderPeakData[]
function XCommanderModel:GetPeakDataList()
    if not self:IsDataValid() then
        return table.empty
    end

    return self._CommanderData.PeakDataList
end

---@return number 指定版本的补给值余量
function XCommanderModel:GetSupply(versionId)
    if not self:IsDataValid() then
        return 0
    end

    return self._CommanderData.SupplyByVersion[versionId] or 0
end

-- endregion

function XCommanderModel:_RebuildUnlockedSkillSet()
    self._UnlockedSkillSet = {}

    if not self:IsDataValid() then
        return
    end

    local skills = self._CommanderData.UnlockedSkills

    if not XTool.IsTableEmpty(skills) then
        for _, skillId in pairs(skills) do
            self._UnlockedSkillSet[skillId] = true
        end
    end
end

return XCommanderModel

---@class BigWorldCommanderData
---@field BaseLevel int
---@field BaseExp number
---@field UnlockedSkills int[]
---@field CurVersionId int
---@field PeakDataList BigWorldCommanderPeakData[]
---@field SupplyByVersion table<int, number>

---@class BigWorldCommanderPeakData
---@field VersionId int
---@field PeakLevel int
---@field PeakExp number
---@field TotalPoints int
---@field UsedPoints int
---@field ModuleLevels table<int, int>
