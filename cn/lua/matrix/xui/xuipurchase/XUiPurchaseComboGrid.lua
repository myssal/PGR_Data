local XUiPurchaseComboSubGrid = require("XUi/XUiPurchase/XUiPurchaseComboSubGrid")

---@class XUiPurchaseComboGrid : XUiNode
local XUiPurchaseComboGrid = XClass(XUiNode, "XUiPurchaseComboGrid")

function XUiPurchaseComboGrid:OnStart(purchaseCb)
    self._PurchaseCb = purchaseCb
    ---@type XUiPurchaseComboSubGrid
    self._GridMain = XUiPurchaseComboSubGrid.New(self.PanelLbItemMain, self, purchaseCb)
    ---@type XUiPurchaseComboSubGrid[]
    self._Grids = {}
    self.PanelLbItemSub.gameObject:SetActiveEx(false)
end

--- 埋点：注入详情计时回调与礼包序（由 XUiPurchaseCombo 层下发）
---@param trackReportFunc function|nil
---@param giftOrder number
function XUiPurchaseComboGrid:SetTrackInfo(trackReportFunc, giftOrder)
    self._TrackReportFunc = trackReportFunc
    self._TrackGiftOrder = giftOrder
end

---@param data XPurchaseComboData
function XUiPurchaseComboGrid:Update(data)
    self._GridMain:Update(data)
    XTool.UpdateDynamicItem(self._Grids, data.SubDatas, self.PanelLbItemSub, XUiPurchaseComboSubGrid, self)

    if not XTool.IsTableEmpty(self._Grids) then
        for i, v in pairs(self._Grids) do
            v:SetCallBack(self._PurchaseCb)
            -- 埋点：逐子格分发详情计时回调与本格 dataSource 序
            v:SetTrackInfo(self._TrackReportFunc, self._TrackGiftOrder)
        end
    end
    -- 埋点：主格（PanelLbItemMain）同序分发
    self._GridMain:SetTrackInfo(self._TrackReportFunc, self._TrackGiftOrder)
end

function XUiPurchaseComboGrid:UpdateAllData()
    self.Parent:OnRefresh()
end

return XUiPurchaseComboGrid