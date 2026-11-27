---@class XFubenExperimentAgency : XAgency
---@field private _Model XFubenExperimentModel
local XFubenExperimentAgency = XClass(XAgency, "XFubenExperimentAgency", false)

function XFubenExperimentAgency:OnInit()

end

function XFubenExperimentAgency:InitRpc()

end

function XFubenExperimentAgency:InitEvent()

end

--region ----------public start----------

function XFubenExperimentAgency:GetExperimentLevels(groupId)
    return self._Model:GetExperimentLevels(groupId)
end

---@return XTableExperimentActivity
function XFubenExperimentAgency:GetExperimentActivityConfig(id)
    return self._Model:GetExperimentActivityConfig(id)
end

--endregion ----------public end----------

--region ----------private start----------


--endregion ----------private end----------

return XFubenExperimentAgency
