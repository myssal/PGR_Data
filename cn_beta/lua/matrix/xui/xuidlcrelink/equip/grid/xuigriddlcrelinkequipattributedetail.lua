local XUiGridDlcRelinkAttribute = require("XUi/XUiDlcRelink/Common/XUiGridDlcRelinkAttribute")

---@class XUiGridDlcRelinkEquipAttributeDetail : XUiGridDlcRelinkAttribute
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkEquipAttributeDetail
local XUiGridDlcRelinkEquipAttributeDetail = XClass(XUiGridDlcRelinkAttribute, "XUiGridDlcRelinkEquipAttributeDetail")

function XUiGridDlcRelinkEquipAttributeDetail:OnStart()
    if self.AttributeDetail then
        self.AttributeDetail.gameObject:SetActiveEx(false)
    end
    if self.BtnNoEffective then
        self.BtnNoEffective:AddEventListener(handler(self, self.OnBtnNoEffectiveClick))
    end
end

---@param attribute XDlcRelinkEquipAttribute
function XUiGridDlcRelinkEquipAttributeDetail:Refresh(attribute, gridIndex, forceRefresh)
    if not attribute then
        return
    end
    self:SetBg(gridIndex)
    self:SetName(attribute.FactorId)
    self:SetQuality(attribute.EquipTemplate)
    self:SetCurrentProgress(attribute)
    self:SetLevel(attribute.Level)
    -- 解锁状态只判定一次，两个子刷新共用
    local factorIsUnLock, desc = self:GetFactorUnlockState(attribute)
    self:RefreshIsUnLock(factorIsUnLock, desc)
    self:RefreshDetailShow(attribute, forceRefresh, factorIsUnLock)
end

function XUiGridDlcRelinkEquipAttributeDetail:SetQuality(templateId)
    if self.ImgQuality then
        local qualityIcon = self._Control:GetEquipQualityAssetsByEquipId(templateId)
        if not string.IsNilOrEmpty(qualityIcon) then
            self.ImgQuality:SetSprite(qualityIcon)
        end
    end
    if self.ImgQualityBg then
        local qualityBgIcon = self._Control:GetEquipBgQualityAssetsByEquipId(templateId)
        if not string.IsNilOrEmpty(qualityBgIcon) then
            self.ImgQualityBg:SetSprite(qualityBgIcon)
        end
    end
end

function XUiGridDlcRelinkEquipAttributeDetail:SetCurrentProgress(attribute)
    local maxFactorLevel = self._Control:GetAttributeLevelInternal(attribute)
    if maxFactorLevel <= 0 then
        self.ImgCurrentProgress.fillAmount = 0
    else
        self.ImgCurrentProgress.fillAmount = attribute.Level / maxFactorLevel
    end
end

function XUiGridDlcRelinkEquipAttributeDetail:SetLevel(level)
    self.TxtLevel.text = level
end

-- 获取装备面板
function XUiGridDlcRelinkEquipAttributeDetail:GetEquipPanel()
    return self.Parent and self.Parent.Parent and self.Parent.Parent.Parent
end

-- 获取属性详情面板
function XUiGridDlcRelinkEquipAttributeDetail:GetDetailPanel()
    return self.Parent and self.Parent.Parent
end

-- 获取本词条所属装备详情面板持有的装备Uid
function XUiGridDlcRelinkEquipAttributeDetail:GetOwnerEquipUid()
    -- 双材料合并详情由槽组节点明确携带所属装备
    if self.Parent and XTool.IsNumberValid(self.Parent.OwnerEquipUid) then
        return self.Parent.OwnerEquipUid
    end
    -- 其他详情沿用整面板装备
    local equipDetailPanel = self:GetDetailPanel()
    return equipDetailPanel and equipDetailPanel.EquipUid or nil
end

-- 查询宿主的条件词条解锁判定
---@param attribute XDlcRelinkEquipAttribute
---@return boolean, string 是否解锁, 未解锁描述
function XUiGridDlcRelinkEquipAttributeDetail:GetFactorUnlockState(attribute)
    local panel = self:GetEquipPanel()
    if not panel or not panel.CheckEquipFactorIsUnlock then
        return true, ""
    end
    -- 传入所属装备Uid：界面存在多个装备详情面板时（如强化主/材料装备），宿主据此区分上下文
    local factorIsUnLock, desc = panel:CheckEquipFactorIsUnlock(attribute, self:GetOwnerEquipUid())
    return factorIsUnLock, desc or ""
end

-- 刷新是否解锁
function XUiGridDlcRelinkEquipAttributeDetail:RefreshIsUnLock(factorIsUnLock, desc)
    self.NoEffectiveDesc = (not factorIsUnLock) and (desc or "") or ""
    if self.Dark then
        self.Dark.gameObject:SetActiveEx(not factorIsUnLock)
    end
    if self.BtnNoEffective then
        self.BtnNoEffective.gameObject:SetActiveEx(not factorIsUnLock)
    end
end

function XUiGridDlcRelinkEquipAttributeDetail:RefreshDetailShow(attribute, forceRefresh, factorIsUnLock)
    if not self.AttributeDetail then
        return
    end
    local detailPanel = self:GetDetailPanel()
    if not detailPanel or not detailPanel.IsShowDetail then
        self.AttributeDetail.gameObject:SetActiveEx(false)
        return
    end

    local factorDesc = self._Control:GetFactorDescDesc(attribute.FactorId)
    local validShow = not string.IsNilOrEmpty(factorDesc)
    if self.DetailTxt then
        self.DetailTxt.text = factorDesc
        self.DetailTxt.gameObject:SetActiveEx(factorIsUnLock and validShow)
    end
    if self.DetailTxtDark then
        self.DetailTxtDark.text = factorDesc
        self.DetailTxtDark.gameObject:SetActiveEx(not factorIsUnLock and validShow)
    end

    self.AttributeDetail.gameObject:SetActiveEx(validShow)
    if validShow and forceRefresh then
        CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.AttributeDetail)
    end
end

function XUiGridDlcRelinkEquipAttributeDetail:OnBtnNoEffectiveClick()
    local panel = self:GetEquipPanel()
    if panel and panel.OnShowPanelDetail then
        panel:OnShowPanelDetail(self.Transform, self.NoEffectiveDesc)
    end
end

return XUiGridDlcRelinkEquipAttributeDetail
