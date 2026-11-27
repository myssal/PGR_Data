local XUiMainLineRouletteGrid = require("XUi/XUiBigWorld/XMainLine/XBackpack/XPopup/XUiMainLineRouletteGrid")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiMainLineRoulette : XUiNode
---@field GridConsumable01 UnityEngine.RectTransform
---@field GridConsumable02 UnityEngine.RectTransform
---@field GridConsumable03 UnityEngine.RectTransform
---@field GridConsumable04 UnityEngine.RectTransform
---@field GridConsumable05 UnityEngine.RectTransform
---@field GridConsumable06 UnityEngine.RectTransform
---@field GridConsumable07 UnityEngine.RectTransform
---@field _Control XMainLineBWItemControl
-- ======== AUTO FIELDS END ========
local XUiMainLineRoulette = XClass(XUiNode, "XUiMainLineRoulette")

function XUiMainLineRoulette:OnStart(count, currentSelectIndex, selectHandler)
    ---@type XUiMainLineRouletteGrid[]
    self._Grids = {}

    for i = 1, count do
        self._Grids[i] = XUiMainLineRouletteGrid.New(self["GridConsumable0" .. tostring(i)], self, i, i == currentSelectIndex, selectHandler)
        self._Grids[i]:Open()
    end
end

function XUiMainLineRoulette:RefreshGrid(index, itemId)
    local grid = self._Grids[index]

    if grid and XTool.IsNumberValid(itemId) then
        local icon = XMVCA.XMainLineBWItem:GetIconByIdFromDlcMainlineQuestItem(itemId)
        local count = self._Control:GetBackpackItemCount(itemId)

        grid:Refresh(index, icon, count)
    end
end

function XUiMainLineRoulette:SetGridShow(index, isShow)
    local grid = self._Grids[index]

    if grid then
        grid:SetActive(isShow)
    end
end

function XUiMainLineRoulette:SetGridSelect(index, isSelect)
    local grid = self._Grids[index]

    if grid then
        grid:SetSelect(isSelect)
    end
end

return XUiMainLineRoulette
