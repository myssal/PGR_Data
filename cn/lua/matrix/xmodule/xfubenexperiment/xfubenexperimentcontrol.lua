---@class XFubenExperimentControl : XControl
---@field private _Model XFubenExperimentModel
local XFubenExperimentControl = XClass(XControl, "XFubenExperimentControl", true)

XClassPartialRequire("XModule/XFubenExperiment/XFubenExperimentConfigControl", "XFubenExperimentControl")

function XFubenExperimentControl:OnInit()
    
end

function XFubenExperimentControl:AddAgencyEvent()
    
end

function XFubenExperimentControl:RemoveAgencyEvent()

end

function XFubenExperimentControl:OnRelease()
    
end

return XFubenExperimentControl
