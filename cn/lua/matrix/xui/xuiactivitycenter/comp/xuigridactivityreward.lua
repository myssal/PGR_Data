local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

--- XUiNode 为框架全局变量（无 return），直接引用，勿 local require
---@class XUiGridActivityReward : XUiNode
---活动中心奖励预览 Grid Proxy（DynamicTable 必须有 Proxy 才能创建 Grid 实例）
local XUiGridActivityReward = XClass(XUiNode, "XUiGridActivityReward")

---动态列表 INIT 事件时注入 rootUi（XUiGridCommon 打开物品详情弹窗需要）
---@param rootUi XLuaUi
function XUiGridActivityReward:InitRootUi(rootUi)
    -- Grid256New 由模板 UiObject 反射；XUiGridCommon.New 需 rootUi，首次 INIT 注入
    if self._GridCommon or not self.Grid256New then return end
    self._GridCommon = XUiGridCommon.New(rootUi, self.Grid256New.gameObject)
end

---刷新单个奖励
---@param reward {TemplateId:number, Count:number, CurCount:number|nil}
function XUiGridActivityReward:Refresh(reward)
    if not self._GridCommon then return end
    self._GridCommon:Refresh(reward)
    self._GridCommon:ShowCount(not reward.HideCount)
    self:_RefreshStock(reward.CurCount)
end

---TextKuCun 仅可肝卡池的 GridReward 模板注册，其余活动无此节点
---@param curCount number|nil 剩余库存，nil 不显示
function XUiGridActivityReward:_RefreshStock(curCount)
    if not self.TextKuCun then return end
    local isShow = curCount ~= nil
    self.TextKuCun.gameObject:SetActiveEx(isShow)
    if isShow then
        self.TextKuCun.text = XUiHelper.GetText("ResidueStockText", curCount)
    end
end

return XUiGridActivityReward
