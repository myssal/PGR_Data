local XUiDlcRelinkSlotDots = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkSlotDots")
---@class XUiGridDlcRelinkEquipSlot : XUiNode
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkEquipSlot = XClass(XUiNode, "XUiGridDlcRelinkEquipSlot")

function XUiGridDlcRelinkEquipSlot:OnStart(callBack)
    self.CallBack = callBack
    self.BtnEquipSlot:AddEventListener(handler(self, self.OnBtnEquipSlotClick))

    self.ImgSelect.gameObject:SetActiveEx(false)
    self.Red.gameObject:SetActiveEx(false)
    self.RImgIconEmpty.gameObject:SetActiveEx(false)

    ---@type XUiDlcRelinkSlotDots
    self.SlotDots = XUiDlcRelinkSlotDots.New(self)
    self.IsBoardMode = false
end

function XUiGridDlcRelinkEquipSlot:SetBoardMode(isBoardMode)
    self.IsBoardMode = isBoardMode
end

function XUiGridDlcRelinkEquipSlot:GetEquipUid()
    return self.EquipUid
end

function XUiGridDlcRelinkEquipSlot:GetSlotIndex()
    return self.SlotIndex
end

function XUiGridDlcRelinkEquipSlot:Refresh(equipUid, slotIndex, isNotSelf)
    self.EquipUid = equipUid
    self.SlotIndex = slotIndex
    self.IsNotSelf = isNotSelf

    local isEmpty = not XTool.IsNumberValid(equipUid)
    self.TemplateId = not isEmpty and self._Control:GetEquipTemplateIdByEquipUid(equipUid, isNotSelf) or nil

    self:SetSlotTypeIcon(isEmpty)
    self:SetAddActive(isEmpty)
    self:SetEquipIcon(isEmpty)
    self:SetQuality(isEmpty)
    self:SetLv(isEmpty)
    self:SetPanelDot(isEmpty)
    self:SetEmptyIcon(isEmpty)
end

function XUiGridDlcRelinkEquipSlot:SetSlotTypeIcon(isEmpty)
    if not self.ImgType then
        return
    end

    local hasSlotIndex = XTool.IsNumberValid(self.SlotIndex)
    -- 有槽位索引时始终显示；否则仅在非空时显示
    self.ImgType.gameObject:SetActiveEx(hasSlotIndex or not isEmpty)

    if hasSlotIndex then
        self.ImgType:SetSprite(self._Control:GetClientConfig("EquipSlotTypeIcon", self.SlotIndex))
    elseif not isEmpty then
        local equipType = self._Control:GetEquipType(self.TemplateId)
        self.ImgType:SetSprite(self._Control:GetClientConfig("EquipSlotTypeIcon", equipType))
    end
end

function XUiGridDlcRelinkEquipSlot:SetAddActive(isActive)
    if self.ImgAdd then
        self.ImgAdd.gameObject:SetActiveEx(isActive and not self.IsBoardMode)
    end
end

function XUiGridDlcRelinkEquipSlot:SetEquipIcon(isEmpty)
    if self.RImgIcon then
        self.RImgIcon.gameObject:SetActiveEx(not isEmpty)
        if not isEmpty then
            local equipIcon = self._Control:GetEquipIcon(self.TemplateId)
            self.RImgIcon:SetRawImageEx(equipIcon)
        end
    end
end

function XUiGridDlcRelinkEquipSlot:SetQuality(isEmpty)
    if self.ImgQualityBg then
        self.ImgQualityBg.gameObject:SetActiveEx(not isEmpty)
        if not isEmpty then
            local quality = self._Control:GetEquipQuality(self.TemplateId)
            local bgQualityIcon = self._Control:GetEquipBgQualityAssets(quality)
            self.ImgQualityBg:SetSprite(bgQualityIcon)
            local qualityIcon = self._Control:GetEquipQualityAssets(quality)
            self.ImgQuality:SetSprite(qualityIcon)
        end
    end
end

function XUiGridDlcRelinkEquipSlot:SetLv(isEmpty)
    if self.ImgLv then
        self.ImgLv.gameObject:SetActiveEx(not isEmpty)
        if not isEmpty then
            local equipAbility = self._Control:GetEquipAbilityByUid(self.EquipUid, self.IsNotSelf)
            self.TxtLv.text = equipAbility
        end
    end
end

function XUiGridDlcRelinkEquipSlot:SetPanelDot(isEmpty)
    if isEmpty then
        self.SlotDots:Hide()
        return
    end
    self.SlotDots:Refresh(self.TemplateId, self.EquipUid, self.IsNotSelf)
end

-- 空态弱横杠
function XUiGridDlcRelinkEquipSlot:SetEmptyIcon(isEmpty)
    if self.RImgIconEmpty then
        self.RImgIconEmpty.gameObject:SetActiveEx(isEmpty and self.IsBoardMode)
    end
end

function XUiGridDlcRelinkEquipSlot:SetSelect(isSelect)
    if self.ImgSelect then
        self.ImgSelect.gameObject:SetActiveEx(isSelect)
    end
end

function XUiGridDlcRelinkEquipSlot:SetRedDot(isShow)
    if self.Red then
        self.Red.gameObject:SetActiveEx(isShow)
    end
end

-- 设置是否响应穿透事件
function XUiGridDlcRelinkEquipSlot:SetRespondPassEvent(isRespond)
    self.BtnEquipSlot.IsRespondPassEvent = isRespond
end

function XUiGridDlcRelinkEquipSlot:OnBtnEquipSlotClick()
    if self.CallBack then
        self.CallBack(self)
    end
end

--- 按合成项自定义信息刷新（合成目标预览，无实体装备）
---@param itemData { EquipType:number, EquipIcon:string, Quality:number, SlotTypeIcon:string }
---@param templateId number 装备配置Id
function XUiGridDlcRelinkEquipSlot:RefreshByCompose(itemData, templateId)
    if not itemData then
        return
    end
    self.EquipUid = nil
    -- 部位icon（随机=0 不显示）
    if self.ImgType then
        local hasSlot = XTool.IsNumberValid(itemData.EquipType)
        self.ImgType.gameObject:SetActiveEx(hasSlot)
        if hasSlot and not string.IsNilOrEmpty(itemData.SlotTypeIcon) then
            self.ImgType:SetSprite(itemData.SlotTypeIcon)
        end
    end
    self:SetAddActive(false)
    -- 装备图标（带?占位）
    if self.RImgIcon then
        self.RImgIcon.gameObject:SetActiveEx(true)
        if XTool.IsNumberValid(templateId) then
            local equipIcon = self._Control:GetEquipIcon(templateId)
            self.RImgIcon:SetRawImageEx(equipIcon)
        else
            self.RImgIcon:SetRawImageEx(itemData.EquipIcon)
        end
    end
    -- 品质底
    if self.ImgQualityBg then
        local hasQuality = XTool.IsNumberValid(itemData.Quality)
        self.ImgQualityBg.gameObject:SetActiveEx(hasQuality)
        if hasQuality then
            local bgQualityIcon = self._Control:GetEquipBgQualityAssets(itemData.Quality)
            self.ImgQualityBg:SetSprite(bgQualityIcon)
            local qualityIcon = self._Control:GetEquipQualityAssets(itemData.Quality)
            self.ImgQuality:SetSprite(qualityIcon)
        end
    end
    -- 预览无等级/星点
    if self.ImgLv then
        self.ImgLv.gameObject:SetActiveEx(false)
    end
    self.SlotDots:Hide()
end

return XUiGridDlcRelinkEquipSlot
