local XActivityCenterTabBase = require("XUi/XUiActivityCenter/Tab/XActivityCenterTabBase")
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")

local TimeType = XActivityCenterEnum.TimeType

---@class XActivityCenterTabFestival : XActivityCenterTabBase
---庆典一级页签：无二级列表，选中后加载整页预制体
local XActivityCenterTabFestival = XClass(XActivityCenterTabBase, "XActivityCenterTabFestival")

---@return string
function XActivityCenterTabFestival:GetKey()
    return "festival"
end

---@param control XActivityCenterControl
---@return boolean
function XActivityCenterTabFestival:IsVisible(control)
    return control:GetActiveFestival() ~= nil
end

---@return boolean
function XActivityCenterTabFestival:HasSecondary()
    return false
end

---@param activityId number|nil
---@return table|nil
function XActivityCenterTabFestival:GetFestivalCfg(activityId)
    local agency = XMVCA.XActivityCenter
    if XTool.IsNumberValid(activityId) then
        local cfg = agency:GetActivityCfgById(activityId)
        if cfg and cfg.TimeType == TimeType.Festival then
            return cfg
        end
    end
    return agency:ExGetActiveFestival()
end

---红点 key：庆典按钮注册该庆典活动 id 的节点，复用活动红点机制
---@param control XActivityCenterControl
---@return string|nil
function XActivityCenterTabFestival:GetRedPointKey(control)
    local cfg = self:GetFestivalCfg()
    return cfg and tostring(cfg.Id) or nil
end

---@param rootUi XUiActivityCenter
---@param activityId number|nil
function XActivityCenterTabFestival:Select(rootUi, activityId)
    rootUi:EnterFestivalMode(self:GetFestivalCfg(activityId))
end

---@param rootUi XUiActivityCenter
function XActivityCenterTabFestival:Refresh(rootUi)
    rootUi:_RefreshFestivalMode()
end

return XActivityCenterTabFestival
