local XUiPurchaseComboGrid = require("XUi/XUiPurchase/XUiPurchaseComboGrid")

---@class XUiPurchaseCombo:XUiNode
---@field GameObject UnityEngine.GameObject
---@field Parent XUiPurchase
local XUiPurchaseCombo = XClass(XUiNode, "XUiPurchaseCombo")

function XUiPurchaseCombo:OnStart(purchaseLBCb)
    self.PurchaseLBCb = purchaseLBCb
    self._Grids = {}
end

--- 埋点：注入详情计时回调（来自根界面 helper，下行分发给格子链）
---@param trackReportFunc function
function XUiPurchaseCombo:SetTrackReportFunc(trackReportFunc)
    self._TrackReportFunc = trackReportFunc
end

function XUiPurchaseCombo:OnEnable()
    self.GridBundleLb.gameObject:SetActiveEx(false)
end

function XUiPurchaseCombo:OnRefresh(uiType)
    uiType = uiType or self.CurUiType
    local data = XDataCenter.PurchaseManager.GetDatasByUiType(uiType)
    if not data then
        return
    end
    self:Open()

    if uiType then
        self.CurUiType = uiType
    end

    self._DataSource = XDataCenter.PurchaseManager.GetComboPurchaseData(uiType) or {}
    for index, gridData in ipairs(self._DataSource) do
        local grid = self._Grids[index]
        if not grid then
            local gridObject = CS.UnityEngine.Object.Instantiate(self.GridBundleLb, self.Content)
            grid = XUiPurchaseComboGrid.New(gridObject, self, self.PurchaseLBCb)
            self._Grids[index] = grid
        end
        grid:Open()
        grid:SetTrackInfo(self._TrackReportFunc, index)
        grid:Update(gridData)
    end

    for index = #self._DataSource + 1, #self._Grids do
        self._Grids[index]:Close()
    end
end

-- 因为原本的panel不继承自XUiNode
function XUiPurchaseCombo:ShowPanel()
    self:Open()
end

function XUiPurchaseCombo:HidePanel()
    self:Close()
end

return XUiPurchaseCombo
