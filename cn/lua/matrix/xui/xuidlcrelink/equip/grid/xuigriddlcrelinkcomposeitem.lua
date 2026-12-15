---@class XUiGridDlcRelinkComposeItem : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkEquipCompose
local XUiGridDlcRelinkComposeItem = XClass(XUiNode, "XUiGridDlcRelinkComposeItem")

function XUiGridDlcRelinkComposeItem:OnStart(callBack)
    self.CallBack = callBack
    if self.PanelSelect then
        self.PanelSelect.gameObject:SetActiveEx(false)
    end
    if self.ImgDark then
        self.ImgDark.gameObject:SetActiveEx(false)
    end
    -- 合成项无穿戴态，隐藏通用装备格的多余表现
    self:HideExtraState()
    if self.BtnEquip then
        self.BtnEquip:AddEventListener(handler(self, self.OnBtnClick))
    end
end

-- 隐藏通用装备格子中合成项不需要的控件
function XUiGridDlcRelinkComposeItem:HideExtraState()
    local hideList = { "ImgLv", "PanelDot", "Lock", "ImgLock", "ImgNon", "ImgAdd", "Discard", "Red", "PanelHead", "PanelPreset" }
    for _, name in ipairs(hideList) do
        local node = self[name]
        if node then
            node.gameObject:SetActiveEx(false)
        end
    end
end

function XUiGridDlcRelinkComposeItem:GetItemData()
    return self.ItemData
end

--- 刷新合成项（使用自定义信息）
---@param itemData { ComposeId:number, Quality:number, EquipType:number, EquipIcon:string, QualityAssets:string, BgQualityAssets:string, SlotTypeIcon:string, CanCompose:boolean }
function XUiGridDlcRelinkComposeItem:Refresh(itemData)
    self.ItemData = itemData
    if not itemData then
        return
    end
    -- 品质底图
    if self.ImgQualityBg then
        local hasBgQuality = not string.IsNilOrEmpty(itemData.BgQualityAssets)
        self.ImgQualityBg.gameObject:SetActiveEx(hasBgQuality)
        if hasBgQuality then
            self.ImgQualityBg:SetSprite(itemData.BgQualityAssets)
        end
    end
    -- 品质图标
    if self.ImgQuality then
        local hasQuality = not string.IsNilOrEmpty(itemData.QualityAssets)
        self.ImgQuality.gameObject:SetActiveEx(hasQuality)
        if hasQuality then
            self.ImgQuality:SetSprite(itemData.QualityAssets)
        end
    end
    -- 装备图标（带?占位）
    if self.RImgIcon then
        self.RImgIcon.gameObject:SetActiveEx(true)
        self.RImgIcon:SetRawImageEx(itemData.EquipIcon)
    end
    -- 不足合成遮罩
    self:SetDark(not itemData.CanCompose)
end

-- 不足合成遮罩
function XUiGridDlcRelinkComposeItem:SetDark(isDark)
    if self.ImgDark then
        self.ImgDark.gameObject:SetActiveEx(isDark)
    end
end

-- 选中框
function XUiGridDlcRelinkComposeItem:SetSelect(isSelect)
    if self.PanelSelect then
        self.PanelSelect.gameObject:SetActiveEx(isSelect)
    end
end

function XUiGridDlcRelinkComposeItem:OnBtnClick()
    if self.CallBack then
        self.CallBack(self)
    end
end

return XUiGridDlcRelinkComposeItem
