-- 展示掉落格子
---@class XUiGridDlcRelinkShowDrop : XUiNode
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkShowDrop = XClass(XUiNode, "XUiGridDlcRelinkShowDrop")

function XUiGridDlcRelinkShowDrop:OnStart()
    self.PanelCount.gameObject:SetActiveEx(false)
    self.BtnClick:AddEventListener(handler(self, self.OnBtnClick))
    self.ShowDropId = 0
end

--- 刷新格子
---@param showDropId number 展示掉落Id
---@param isShowFirstTag boolean 是否显示首通标识
function XUiGridDlcRelinkShowDrop:Refresh(showDropId, isShowFirstTag)
    self.ShowDropId = showDropId
    self.RImgIcon:SetRawImageEx(self._Control:GetShowDropIcon(showDropId))
    self.IconQualityBg:SetSprite(self._Control:GetShowDropBgQualityIcon(showDropId))
    self.ImgQuality:SetSprite(self._Control:GetShowDropQualityIcon(showDropId))
    if self.ImgFirst then
        self.ImgFirst.gameObject:SetActiveEx(isShowFirstTag)
    end
end

function XUiGridDlcRelinkShowDrop:OnBtnClick()
    if not XTool.IsNumberValid(self.ShowDropId) then
        return
    end
    XLuaUiManager.Open("UiDlcRelinkPopupItemDetail", {
        IsTempItemData = true,
        Name = self._Control:GetShowDropName(self.ShowDropId),
        Icon = self._Control:GetShowDropIcon(self.ShowDropId),
        Description = self._Control:GetShowDropDesc(self.ShowDropId),
    })
end

return XUiGridDlcRelinkShowDrop
