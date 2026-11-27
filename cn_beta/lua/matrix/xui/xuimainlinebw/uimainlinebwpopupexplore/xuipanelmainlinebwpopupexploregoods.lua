--- BW 消息中的物品展示面板。
---@class XUiPanelMainLineBWPopupExploreGoods: XUiNode
---@field protected _Control XMainLineBWControl
---@field Parent XUiMainLineBWPopupExplore
---@field UiTxtItemName UnityEngine.UI.Text
---@field UiTxtItemDesc UnityEngine.UI.Text
---@field PanelItemIcon UnityEngine.UI.RawImage
---@field RImgItemIcon UnityEngine.UI.RawImage
local XUiPanelMainLineBWPopupExploreGoods = XClass(XUiNode, "XUiPanelMainLineBWPopupExploreGoods")

--- 对齐新版物品面板的文本换行和展示图区域。
---@param contentCfg XTableBigWorldMainlineMessageContents
function XUiPanelMainLineBWPopupExploreGoods:Refresh(contentCfg)
    self.UiTxtItemName.text = contentCfg.Name or ''
    local description = XUiHelper.ConvertLineBreakSymbol(contentCfg.Desc)
    self.UiTxtItemDesc.text = description
    local hasShowIcon = not string.IsNilOrEmpty(contentCfg.ShowIcon)
    self.PanelItemIcon.gameObject:SetActiveEx(hasShowIcon)
    if hasShowIcon then
        self.RImgItemIcon:SetRawImage(contentCfg.ShowIcon)
    end
end

return XUiPanelMainLineBWPopupExploreGoods
