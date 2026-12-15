---@class XFubenExperimentModel : XModel
local XFubenExperimentModel = XClass(XModel, "XFubenExperimentModel")

local TableKey = {
    ExperimentActivity = { CacheType = XConfigUtil.CacheType.Normal, DirPath = XConfigUtil.DirectoryType.Client },
    ExperimentActivityGroupAuto = { CacheType = XConfigUtil.CacheType.Normal, DirPath = XConfigUtil.DirectoryType.Client, Identifier = "GroupId" }, --源表工具自动生成
}

function XFubenExperimentModel:OnInit()
    self._ConfigUtil:InitConfigByTableKey("Fuben/Experiment", TableKey)
end

function XFubenExperimentModel:ClearPrivate()

end

function XFubenExperimentModel:ResetAll()

end

--region ----------public start----------

---@return XTableExperimentActivityGroupAuto
function XFubenExperimentModel:GetExperimentActivityGroupConfig(groupId)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.ExperimentActivityGroupAuto, groupId)
end

---@return XTableExperimentActivity
function XFubenExperimentModel:GetExperimentActivityConfig(id)
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableKey.ExperimentActivity, id)
end

---通过groupId获取已开启的试玩关Id
---@return number[]
function XFubenExperimentModel:GetExperimentLevels(groupId)
    local groupConfig = self:GetExperimentActivityGroupConfig(groupId)
    return groupConfig.LevelIds
end

--endregion ----------public end----------

--region ----------private start----------


--endregion ----------private end----------


return XFubenExperimentModel
