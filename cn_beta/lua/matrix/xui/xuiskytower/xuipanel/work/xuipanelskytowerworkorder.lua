---@class XUiPanelSkyTowerWorkOrder : XUiNode 安排工作弹窗的事件/订单信息
---@field _Control XSkyTowerControl
---@field Parent XUiSkyTowerWork
local XUiPanelSkyTowerWorkOrder = XClass(XUiNode, "XUiPanelSkyTowerWorkOrder")

--region 生命周期
function XUiPanelSkyTowerWorkOrder:OnStart()
    -- 进度文本里的道具图标要走模块自己的富文本图源
    self._GridList = {}
    self._RequestImage = XMVCA.XSkyTower.RichTextImageCallBack
    self.GridOrder.gameObject:SetActiveEx(false)
end
--endregion

--region 界面刷新
function XUiPanelSkyTowerWorkOrder:RefreshView()
    local descList = self._Control:GetWorkOrderDescList(XMVCA.XSkyTower.WorkOrderMaxCount, self.Parent:GetFloorId())
    -- 条目减少或清空时隐藏复用的旧行
    for index = #descList + 1, #self._GridList do
        self._GridList[index].GameObject:SetActiveEx(false)
    end
    -- 没有进行中的事件与订单时整块隐藏
    if XTool.IsTableEmpty(descList) then
        self:Close()
        return
    end
    self:Open()
    for index = 1, #descList do
        local grid = self._GridList[index]
        if not grid then
            local ui = XUiHelper.Instantiate(self.GridOrder, self.GridOrder.parent)
            grid = XTool.InitUiObjectByUi({}, ui)
            grid.TxtOrderInfo.requestImage = self._RequestImage
            self._GridList[index] = grid
        end
        grid.GameObject:SetActiveEx(true)
        grid.TxtOrderInfo.text = descList[index]
        grid.TxtOrderInfo:ForcePopulateIcons() --修复多次赋值后图标丢失的问题
    end
end
--endregion

return XUiPanelSkyTowerWorkOrder
