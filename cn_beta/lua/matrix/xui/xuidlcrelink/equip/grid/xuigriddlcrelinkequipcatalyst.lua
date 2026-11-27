---@class XUiGridDlcRelinkEquipCatalyst : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkEnhanceEquipment
local XUiGridDlcRelinkEquipCatalyst = XClass(XUiNode, "XUiGridDlcRelinkEquipCatalyst")

function XUiGridDlcRelinkEquipCatalyst:OnStart(callBack)
    self.CallBack = callBack
    self.BtnCatalyst:AddEventListener(handler(self, self.OnBtnCatalystClick))
    self.RImgIcon = self.PanelItem:GetObject("RImgIcon", false)
    self.ImgQuality = self.PanelItem:GetObject("ImgQuality", false)
    self.TxtNum = self.TagLight:GetObject("TxtNum", false)
    self.TxtTitle = self.TagLight:GetObject("TxtTitle", false)
    self:HideAll()
end

--region 刷新入口
---@param itemId number 辅料道具Id
function XUiGridDlcRelinkEquipCatalyst:Refresh(itemId)
    self.ItemId = itemId
    self:HideAll()
    self:SetTagNum()
    if XTool.IsNumberValid(self.ItemId) then
        self:ShowAdded()
    else
        self:ShowCanAdd()
    end
end
--endregion

--region 状态切换
function XUiGridDlcRelinkEquipCatalyst:HideAll()
    self.ImgNon.gameObject:SetActiveEx(false)
    self.TagDark.gameObject:SetActiveEx(false)
    self.ImgAdd.gameObject:SetActiveEx(false)
    self.PanelItem.gameObject:SetActiveEx(false)
    self.TagLight.gameObject:SetActiveEx(false)
end

-- 可添加
function XUiGridDlcRelinkEquipCatalyst:ShowCanAdd()
    self.ImgAdd.gameObject:SetActiveEx(true)
    self.TagLight.gameObject:SetActiveEx(true)
end

-- 已添加
function XUiGridDlcRelinkEquipCatalyst:ShowAdded()
    self.PanelItem.gameObject:SetActiveEx(true)
    self.TagLight.gameObject:SetActiveEx(true)
    self:RefreshItem()
end

-- 刷新已添加辅料物品显示
function XUiGridDlcRelinkEquipCatalyst:RefreshItem()
    if not XTool.IsNumberValid(self.ItemId) then
        return
    end
    if self.RImgIcon then
        self.RImgIcon:SetRawImageEx(self._Control:GetItemIcon(self.ItemId))
    end
    if self.ImgQuality then
        local qualityIcon = self._Control:GetItemBgQualityAssets(self.ItemId)
        if not string.IsNilOrEmpty(qualityIcon) then
            self.ImgQuality:SetSprite(qualityIcon)
        end
    end
end

-- 设置高亮标签上的数量文本
function XUiGridDlcRelinkEquipCatalyst:SetTagNum()
    local isEmpty = not XTool.IsNumberValid(self.ItemId)
    if self.TxtTitle then
        self.TxtTitle.gameObject:SetActiveEx(isEmpty)
    end
    if self.TxtNum then
        self.TxtNum.gameObject:SetActiveEx(not isEmpty)
        if not isEmpty then
            -- 辅料每次固定消耗 1 个
            self.TxtNum.text = string.format("%s/%s", 1, self._Control:GetRelinkItemCount(self.ItemId))
        end
    end
end

-- 选中高亮框
function XUiGridDlcRelinkEquipCatalyst:SetSelect(isSelect)
    if self.ImgSelect then
        self.ImgSelect.gameObject:SetActiveEx(isSelect)
    end
end
--endregion

--region 点击
function XUiGridDlcRelinkEquipCatalyst:OnBtnCatalystClick()
    if self.CallBack then
        self.CallBack(self)
    end
end
--endregion

return XUiGridDlcRelinkEquipCatalyst
