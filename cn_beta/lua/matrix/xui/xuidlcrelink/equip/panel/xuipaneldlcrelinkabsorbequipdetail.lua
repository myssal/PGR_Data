local XUiPanelDlcRelinkEquipDetail = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEquipDetail")
---@class XUiPanelDlcRelinkAbsorbEquipDetail : XUiPanelDlcRelinkEquipDetail
---@field private _Control XDlcRelinkControl
local XUiPanelDlcRelinkAbsorbEquipDetail = XClass(XUiPanelDlcRelinkEquipDetail, "XUiPanelDlcRelinkAbsorbEquipDetail")

---@param sources { EquipUid:number, SlotIndex:number, Attributes:XDlcRelinkEquipAttribute[] }[]
function XUiPanelDlcRelinkAbsorbEquipDetail:RefreshSources(sources)
    self.FactorSources = sources
    self:RefreshEquipAttributes()
end

-- 继承共用的勾选交互，索引改为合并词条池内的唯一序号。
function XUiPanelDlcRelinkAbsorbEquipDetail:RefreshEquipAttributes()
    self:HideEquipAttributes()

    -- 自选继承勾选态：达上限后未勾选项压暗
    local reachMax = self:GetChosenSlotsCount() >= self.MaxChooseCount

    local previousSource
    for index, source in ipairs(self.FactorSources) do
        -- 列表先主后副，只在主词条区与副词条区之间显示分隔线。
        if previousSource and previousSource.SlotIndex == XEnumConst.DlcRelink.MainFactorInheritSlotIndex and source.SlotIndex ~= XEnumConst.DlcRelink.MainFactorInheritSlotIndex then
            self:EnsureLine(1)
        end
        local node = self:EnsureAttributePanel(index)
        node.OwnerEquipUid = source.EquipUid
        node:Refresh(source.Attributes, index, index)
        node:SetBtnRemoveActive(false)
        node:SetChooseState(self.IsChooseMode, self.ChosenSlotDict[index] or false, reachMax)
        self:EnsureSpacing(index)
        previousSource = source
    end
end

return XUiPanelDlcRelinkAbsorbEquipDetail
