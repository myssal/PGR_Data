local XBigWorldModel = require("XModule/XBigWorld/XBigWorldModel")

---@class XMainLineBWModel : XBigWorldModel
---@field ConfigModel XMainLineBWConfigModel
---@field RuntimeModel XMainLineBWRuntimeModel
---@field QueryModel XMainLineBWQueryModel
---@field MessageModel XMainLineBWMessageModel
local XMainLineBWModel = XClass(XBigWorldModel, "XMainLineBWModel", true)

function XMainLineBWModel:OnInit()
    XBigWorldModel.OnInit(self)
    self._SaveUtil:SetVersionCheckEnable(false)
    self.ConfigModel = self:AddSubModel(require("XModule/XMainLineBW/SubModel/XMainLineBWConfigModel"))
    self.RuntimeModel = self:AddSubModel(require("XModule/XMainLineBW/SubModel/XMainLineBWRuntimeModel"))
    self.QueryModel = self:AddSubModel(require("XModule/XMainLineBW/SubModel/XMainLineBWQueryModel"))
    self.MessageModel = self:AddSubModel(require("XModule/XMainLineBW/SubModel/XMainLineBWMessageModel"))
    self._MainMap = {}
end

function XMainLineBWModel:ClearPrivate()
    -- Root Model 不持有 Control 生命周期缓存。
end

function XMainLineBWModel:ResetAll()
    self:ClearBigWorldRuntimeData()
    for _, main in pairs(self._MainMap) do
        main:Release()
    end
    self._MainMap = {}
end

---清理单次进入大世界产生的数据，不影响主线章节配置与进度。
function XMainLineBWModel:ClearBigWorldRuntimeData()
    self._LevelPerspectiveData = {}
    self._FinishOpenGuideIdDict = {}
    self._CustomParamDict = {}
end

---@param mainId number
---@return XMainLineBWMain|nil
function XMainLineBWModel:GetMain(mainId)
    if not self.ConfigModel:IsMainConfigured(mainId) then
        return nil
    end
    if self._MainMap[mainId] then
        return self._MainMap[mainId]
    end

    local XMainLineBWMain = require("XModule/XMainLineBW/XEntity/XMainLineBWMain")
    local config = self.ConfigModel:GetMainConfig(mainId)
    local main = XMainLineBWMain.New(config, self)
    self._MainMap[mainId] = main
    return main
end

---@param chapterId number
---@return XMainLineBWMain|nil
function XMainLineBWModel:GetMainByChapterId(chapterId)
    local mainId = self.ConfigModel:GetChapterMainId(chapterId)
    if mainId == 0 then
        return nil
    end
    return self:GetMain(mainId)
end

---@param mainId number
---@return boolean
function XMainLineBWModel:IsMainConfigured(mainId)
    return self.ConfigModel:IsMainConfigured(mainId)
end

---@param stageId number
---@return boolean
function XMainLineBWModel:IsStageInMainLineBW(stageId)
    return self.ConfigModel:IsStageInMainLineBW(stageId)
end

---@param stageId number
---@return number
function XMainLineBWModel:GetStageMainId(stageId)
    return self.ConfigModel:GetStageMainId(stageId)
end

return XMainLineBWModel
