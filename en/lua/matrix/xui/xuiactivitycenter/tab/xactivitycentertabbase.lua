---@class XActivityCenterTabBase
---活动中心一级页签基类（普通页签：二级=活动列表 ScrollActivityTab）
local XActivityCenterTabBase = XClass(nil, "XActivityCenterTabBase")

---@param tabType number XActivityCenterEnum.TabType
function XActivityCenterTabBase:Ctor(tabType)
    self._TabType = tabType
end

---@return number|string
function XActivityCenterTabBase:GetKey()
    return self._TabType
end

---@return number
function XActivityCenterTabBase:GetTabType()
    return self._TabType
end

---@param control XActivityCenterControl
---@return boolean
function XActivityCenterTabBase:IsVisible(control)
    return control:IsTabHasActivities(self._TabType)
end

---是否有二级列表（ScrollActivityTab）
---@return boolean
function XActivityCenterTabBase:HasSecondary()
    return true
end

---@param control XActivityCenterControl
---@return table[]
function XActivityCenterTabBase:GetActivities(control)
    return control:GetTabActivities(self._TabType)
end

---页签图标/顺序：查 ActivityCenterTab 表（Id = TabType：1推荐/2循环/3常驻/4庆典）
---Icon 为空时返回 nil，消费端保留 prefab 自带贴图；庆典页签图标同样走本行配置，不再依赖活动主表
---消费端：XUiPanelActivityList._RefreshTabVisibility 对实现了 GetIcon 的页签统一 SetRawImage
---@return string|nil
function XActivityCenterTabBase:GetIcon()
    local cfg = XMVCA.XActivityCenter:GetTabCfgById(self._TabType)
    return cfg and cfg.Icon or nil
end

---页签显示顺序：查表 Order；缺配置回退 TabType（等价旧硬编码顺序语义）
---@return number
function XActivityCenterTabBase:GetOrder()
    local cfg = XMVCA.XActivityCenter:GetTabCfgById(self._TabType)
    if cfg and XTool.IsNumberValid(cfg.Order) then
        return cfg.Order
    end
    return self._TabType
end

---红点 key：普通页签 = tab.<TabType>
---@param control XActivityCenterControl
---@return string|nil
function XActivityCenterTabBase:GetRedPointKey(control)
    return "tab." .. self._TabType
end

---选中页签（普通页签：列表模式 + 选中活动）
---@param rootUi XUiActivityCenter
---@param activityId number|nil
function XActivityCenterTabBase:Select(rootUi, activityId)
    rootUi:EnterListMode(self)
    if XTool.IsNumberValid(activityId) then
        rootUi:_EnsureSelected(activityId)
        return
    end

    local activities = self:GetActivities(rootUi:GetControl())
    if activities and #activities > 0 then
        rootUi:_EnsureSelected(activities[1].Id)
    else
        rootUi:ShowEmptyContent()
    end
end

---@param rootUi XUiActivityCenter
function XActivityCenterTabBase:Refresh(rootUi)
    rootUi:_RefreshListMode()
end

return XActivityCenterTabBase
