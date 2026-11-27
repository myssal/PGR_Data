local XUiDlcRelinkSlotDots = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkSlotDots")
---@class XUiGridDlcRelinkEquipment : XUiNode
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkEquipment = XClass(XUiNode, "XUiGridDlcRelinkEquipment")

function XUiGridDlcRelinkEquipment:OnStart(callBack, removeCallBack)
    self.CallBack = callBack
    self.RemoveCallBack = removeCallBack
    self.BtnEquip:AddEventListener(handler(self, self.OnBtnEquipClick))
    self.BtnRemove:AddEventListener(handler(self, self.OnBtnRemoveClick))
    self.BtnRemove2:AddEventListener(handler(self, self.OnBtnRemoveClick))

    ---@type XUiDlcRelinkSlotDots
    self.SlotDots = XUiDlcRelinkSlotDots.New(self)

    -- 选中态下的删除角标
    self.SelectRemoveImageList = {
        self.PanelSelect:GetObject("Image11", false),
        self.PanelSelect:GetObject("Image21", false),
    }
end

function XUiGridDlcRelinkEquipment:GetEquipUid()
    return self.EquipUid
end

function XUiGridDlcRelinkEquipment:GetSlotIndex()
    return self.SlotIndex
end

function XUiGridDlcRelinkEquipment:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_EQUIP_CHANGE,
    }
end

function XUiGridDlcRelinkEquipment:OnNotify(event, ...)
    local args = { ... }
    if event == XEventId.EVENT_DLC_RELINK_EQUIP_CHANGE then
        if args[1] == self.EquipUid then
            self:RefreshIsLocked()
            self:RefreshIsDiscard()
        end
    end
end

--region 刷新入口
-- 按背包装备 Uid 刷新
function XUiGridDlcRelinkEquipment:Refresh(equipUid, slotIndex, isNotSelf)
    self.EquipUid = equipUid
    self.SlotIndex = slotIndex
    self.IsNotSelf = isNotSelf or false

    local templateId
    if XTool.IsNumberValid(equipUid) then
        templateId = self._Control:GetEquipTemplateIdByEquipUid(equipUid, self.IsNotSelf)
        if not XTool.IsNumberValid(templateId) then
            XLog.Error("XUiGridDlcRelinkEquipment:Refresh templateId is invalid, equipUid: " .. equipUid)
            return
        end
    end

    self:RefreshIcon(templateId)
    self:RefreshQualityBg(templateId)
    self:RefreshQuality(templateId)
    self:RefreshAbility()
    self:RefreshFactorDots(templateId)
    self:RefreshIsLocked()
    self:RefreshIsDiscard()
end

-- 按装备模板 Id 刷新
function XUiGridDlcRelinkEquipment:RefreshByEquipId(templateId)
    self.EquipUid = nil
    self.SlotIndex = nil
    self.IsNotSelf = false
    self.TemplateId = templateId

    self:RefreshIcon(templateId)
    self:RefreshQualityBg(templateId)
    self:RefreshQuality(templateId)
    self:RefreshAbility()
    self:RefreshFactorDots(templateId)
    self:RefreshIsLocked()
    self:RefreshIsDiscard()
end

-- 获取当前展示的装备模板Id
function XUiGridDlcRelinkEquipment:GetTemplateId()
    return self.TemplateId
end
--endregion

--region 各功能刷新
-- 装备图标
function XUiGridDlcRelinkEquipment:RefreshIcon(templateId)
    local equipIcon = XTool.IsNumberValid(templateId) and self._Control:GetEquipIcon(templateId) or ""
    self.RImgIcon:SetRawImageEx(equipIcon)
end

-- 品质图标背景
function XUiGridDlcRelinkEquipment:RefreshQualityBg(templateId)
    if not self.ImgQualityBg then
        return
    end
    local qualityBgIcon = XTool.IsNumberValid(templateId) and self._Control:GetEquipBgQualityAssetsByEquipId(templateId) or ""
    if string.IsNilOrEmpty(qualityBgIcon) then
        self.ImgQualityBg.gameObject:SetActiveEx(false)
        return
    end
    self.ImgQualityBg.gameObject:SetActiveEx(true)
    self.ImgQualityBg:SetSprite(qualityBgIcon)
end

-- 品质图标
function XUiGridDlcRelinkEquipment:RefreshQuality(templateId)
    local qualityIcon = XTool.IsNumberValid(templateId) and self._Control:GetEquipQualityAssetsByEquipId(templateId) or ""
    if string.IsNilOrEmpty(qualityIcon) then
        self.ImgQuality.gameObject:SetActiveEx(false)
        return
    end
    self.ImgQuality.gameObject:SetActiveEx(true)
    self.ImgQuality:SetSprite(qualityIcon)
end

-- 装备战力
function XUiGridDlcRelinkEquipment:RefreshAbility()
    local equipAbility
    if XTool.IsNumberValid(self.EquipUid) then
        equipAbility = self._Control:GetEquipAbilityByUid(self.EquipUid, self.IsNotSelf)
    elseif XTool.IsNumberValid(self.TemplateId) then
        equipAbility = self._Control:GetEquipTemplateTotalAbility(self.TemplateId)
    else
        self.ImgLv.gameObject:SetActiveEx(false)
        return
    end
    self.ImgLv.gameObject:SetActiveEx(equipAbility > 0)
    self.TxtLv.text = equipAbility
end

-- 特性槽位星点
function XUiGridDlcRelinkEquipment:RefreshFactorDots(templateId)
    self.SlotDots:Refresh(templateId, self.EquipUid, self.IsNotSelf)
end

-- 锁定状态
function XUiGridDlcRelinkEquipment:RefreshIsLocked()
    if self.IsNotSelf or not XTool.IsNumberValid(self.EquipUid) then
        self.Lock.gameObject:SetActiveEx(false)
        return
    end
    local isLocked = self._Control:GetEquipIsLockedByEquipUid(self.EquipUid, self.IsNotSelf)
    self.Lock.gameObject:SetActiveEx(isLocked)
end

-- 弃置状态
function XUiGridDlcRelinkEquipment:RefreshIsDiscard()
    if self.IsNotSelf or not XTool.IsNumberValid(self.EquipUid) then
        self.Discard.gameObject:SetActiveEx(false)
        return
    end
    local isDiscard = self._Control:GetEquipIsDiscardedByEquipUid(self.EquipUid, self.IsNotSelf)
    self.Discard.gameObject:SetActiveEx(isDiscard)
end
--endregion

--region 叠加层状态（由外部按场景控制）
-- 选中状态
function XUiGridDlcRelinkEquipment:SetSelect(isSelect, isRemove)
    self.PanelSelect.gameObject:SetActiveEx(isSelect)
    local isShowRemove = isSelect and isRemove
    for _, image in pairs(self.SelectRemoveImageList) do
        if image then
            image.gameObject:SetActiveEx(isShowRemove)
        end
    end
end

-- 显示添加标识（当前槽位无装备）
function XUiGridDlcRelinkEquipment:SetAdd(isAdd)
    self.ImgAdd.gameObject:SetActiveEx(isAdd)
end

-- 当前槽位是否解锁
function XUiGridDlcRelinkEquipment:SetLock(isLock)
    self.ImgLock.gameObject:SetActiveEx(isLock)
end

-- 装备无效（不可用）
function XUiGridDlcRelinkEquipment:SetNon(isNon)
    self.ImgNon.gameObject:SetActiveEx(isNon)
end

-- 设置预设
function XUiGridDlcRelinkEquipment:SetPreset(isPreset)
    self.PanelPreset.gameObject:SetActiveEx(isPreset)
end

-- 设置角色头像（当前装备被哪个角色使用）
function XUiGridDlcRelinkEquipment:SetHead(characterId)
    if not XTool.IsNumberValid(characterId) then
        self.PanelHead.gameObject:SetActiveEx(false)
        return
    end
    self.PanelHead.gameObject:SetActiveEx(true)
    local fashionId = XMVCA.XCharacter:GetCharacterTemplate(characterId).DefaultNpcFashtionId
    self.Head:SetRawImage(XDataCenter.FashionManager.GetFashionRoundnessHeadIcon(fashionId))
end

-- 红点
function XUiGridDlcRelinkEquipment:SetRedDot(isShow)
    self.Red.gameObject:SetActiveEx(isShow)
end

-- 是否显示遮罩
function XUiGridDlcRelinkEquipment:SetImgDark(isDark)
    self.ImgDark.gameObject:SetActiveEx(isDark)
end

-- 设置是否响应穿透事件
function XUiGridDlcRelinkEquipment:SetRespondPassEvent(isRespond)
    self.BtnEquip.IsRespondPassEvent = isRespond
end
--endregion

--region 按钮
function XUiGridDlcRelinkEquipment:OnBtnEquipClick()
    if self.CallBack then
        self.CallBack(self)
    end
end

function XUiGridDlcRelinkEquipment:OnBtnRemoveClick()
    if self.RemoveCallBack then
        self.RemoveCallBack(self)
    end
end
--endregion

return XUiGridDlcRelinkEquipment
