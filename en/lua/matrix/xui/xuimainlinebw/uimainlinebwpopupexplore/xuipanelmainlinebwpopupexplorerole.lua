--- BW 消息中的人物对话面板。
---@class XUiPanelMainLineBWPopupExploreRole: XUiNode
---@field protected _Control XMainLineBWControl
---@field Parent XUiMainLineBWPopupExplore
---@field UiTxtItemName UnityEngine.UI.Text
---@field UiTxtItemDesc UnityEngine.UI.Text
---@field PanelItemCharacter UnityEngine.RectTransform
---@field RImgItemNpc UnityEngine.UI.RawImage
local XUiPanelMainLineBWPopupExploreRole = XClass(XUiNode, "XUiPanelMainLineBWPopupExploreRole")

--- 对齐新版人物面板的文本换行和头像区域。
---@param contentCfg XTableBigWorldMainlineMessageContents
function XUiPanelMainLineBWPopupExploreRole:Refresh(contentCfg)
    self.UiTxtItemName.text = contentCfg.Name or ''
    local description = XUiHelper.ConvertLineBreakSymbol(contentCfg.Desc)
    self.UiTxtItemDesc.text = description
    local hasRoleIcon = not string.IsNilOrEmpty(contentCfg.RoleIcon)
    self.PanelItemCharacter.gameObject:SetActiveEx(hasRoleIcon)
    if hasRoleIcon then
        self.RImgItemNpc:SetRawImage(contentCfg.RoleIcon)
    end
end

return XUiPanelMainLineBWPopupExploreRole
