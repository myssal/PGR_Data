-- ======== AUTO FIELDS BEGIN ========
---@class XUiMainLineRouletteGrid : XUiNode
---@field BtnConsumable XUiComponent.XUiButton
---@field IconConsumable UnityEngine.UI.Image
---@field TxtConsumableNum UnityEngine.UI.Text
---@field _Control XMainLineBWItemControl
-- ======== AUTO FIELDS END ========
local XUiMainLineRouletteGrid = XClass(XUiNode, "XUiMainLineRouletteGrid")

function XUiMainLineRouletteGrid:OnStart(index, isSelect, selectHandler)
    self._Index = index
    self._SelectHandler = selectHandler
    self.BtnConsumable:AddEventListener(Handler(self, self.OnBtnConsumableClick))
    self:SetSelect(isSelect or false)
end

function XUiMainLineRouletteGrid:Refresh(index, icon, count)
    self._Index = index
    self.IconConsumable:SetImage(icon)
    self.TxtConsumableNum.text = count or 0
end

function XUiMainLineRouletteGrid:OnBtnConsumableClick()
    if self._SelectHandler then
        self._SelectHandler(self._Index)
    end
end

function XUiMainLineRouletteGrid:SetActive(isActive)
    self.TxtConsumableNum.gameObject:SetActiveEx(isActive)
    self.IconConsumable.gameObject:SetActiveEx(isActive)
end

function XUiMainLineRouletteGrid:SetSelect(isSelect)
    self.Select.gameObject:SetActiveEx(isSelect)
end

return XUiMainLineRouletteGrid
