---@class XUiPanelDlcRelinkCatalystDetail : XUiNode
---@field private _Control XDlcRelinkControl
local XUiPanelDlcRelinkCatalystDetail = XClass(XUiNode, "XUiPanelDlcRelinkCatalystDetail")

--- 刷新辅料详情
---@param itemId number 道具Id
function XUiPanelDlcRelinkCatalystDetail:Refresh(itemId)
    self.ItemId = itemId
    -- 图标
    if self.RImgIcon then
        self.RImgIcon:SetRawImageEx(self._Control:GetItemIcon(itemId))
    end
    -- 名称
    if self.TxtName then
        self.TxtName.text = self._Control:GetItemName(itemId)
    end
    -- 拥有数量
    if self.TxtCount then
        self.TxtCount.text = self._Control:GetRelinkItemCount(itemId)
    end
    -- 用途说明
    if self.TxtDescription then
        self.TxtDescription.text = self._Control:GetItemDesc(itemId)
    end
    -- TODO: 待包装文本配置接入后再展示，目前隐藏占位节点
    if self.TxtWorldDesc then
        self.TxtWorldDesc.gameObject:SetActiveEx(false)
    end
end

return XUiPanelDlcRelinkCatalystDetail
