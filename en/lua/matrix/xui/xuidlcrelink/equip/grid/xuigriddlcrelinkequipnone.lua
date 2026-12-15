---@class XUiGridDlcRelinkEquipNone : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkEquipDetail
local XUiGridDlcRelinkEquipNone = XClass(XUiNode, "XUiGridDlcRelinkEquipNone")

function XUiGridDlcRelinkEquipNone:OnStart()
    self.BtnDisable:AddEventListener(handler(self, self.OnBtnDisableClick))
    self:HideAllState()
end

-- 隐藏所有展示态
function XUiGridDlcRelinkEquipNone:HideAllState()
    self.GridNone.gameObject:SetActiveEx(false)
    self.GridPendingEnhance.gameObject:SetActiveEx(false)
    self.GridPendingSelect.gameObject:SetActiveEx(false)
    self.BtnDisable.gameObject:SetActiveEx(false)
    self.TxtSelected.text = ""
    self:SetDesc(nil)
end

-- 按状态数据刷新
---@param stateData { State:number, FactorName:string, IsEffective:boolean, Desc:string }
function XUiGridDlcRelinkEquipNone:Refresh(stateData)
    self:HideAllState()

    local state = stateData and stateData.State or self._Control.EquipNoneState.Normal
    local isEffective = stateData and stateData.IsEffective
    if isEffective == nil then
        isEffective = true
    end

    if state == self._Control.EquipNoneState.PendingRandom then
        self:ShowPendingRandom()
    elseif state == self._Control.EquipNoneState.PendingSelected then
        self:ShowPendingSelected(stateData.FactorName)
    elseif state == self._Control.EquipNoneState.PendingSelect then
        self:ShowPendingSelect()
    else
        self:ShowNormal()
        return
    end

    self:SetDesc(stateData.Desc)
    self:SetIsEffective(isEffective)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.Transform)
end

-- 显示正常态
function XUiGridDlcRelinkEquipNone:ShowNormal()
    self.GridNone.gameObject:SetActiveEx(true)
end

-- 随机预览
function XUiGridDlcRelinkEquipNone:ShowPendingRandom()
    self.GridPendingEnhance.gameObject:SetActiveEx(true)
    self.PanelRandom.gameObject:SetActiveEx(true)
    self.PanelSelected.gameObject:SetActiveEx(false)
end

-- 自选预览
---@param factorName string 所选特性名称
function XUiGridDlcRelinkEquipNone:ShowPendingSelected(factorName)
    self.GridPendingEnhance.gameObject:SetActiveEx(true)
    self.PanelRandom.gameObject:SetActiveEx(false)
    self.PanelSelected.gameObject:SetActiveEx(true)
    self.TxtSelected.text = factorName or ""
end

function XUiGridDlcRelinkEquipNone:SetDesc(desc)
    if self.TxtDesc then
        self.TxtDesc.text = desc or ""
    end
    if self.TxtDescBg then
        self.TxtDescBg.gameObject:SetActiveEx(not string.IsNilOrEmpty(desc))
    end
end

-- 可填入自选
function XUiGridDlcRelinkEquipNone:ShowPendingSelect()
    self.GridPendingSelect.gameObject:SetActiveEx(true)
end

-- 设置空槽不足警告角标
---@param isEffective boolean
function XUiGridDlcRelinkEquipNone:SetIsEffective(isEffective)
    self.BtnDisable.gameObject:SetActiveEx(not isEffective)
    self.NoEffectiveDesc = not isEffective and self._Control:GetClientConfig("EquipNoneEffectiveDesc") or ""
end

-- 获取装备面板
function XUiGridDlcRelinkEquipNone:GetEquipPanel()
    return self.Parent and self.Parent.Parent
end

function XUiGridDlcRelinkEquipNone:OnBtnDisableClick()
    local panel = self:GetEquipPanel()
    if panel and panel.OnShowPanelDetail then
        panel:OnShowPanelDetail(self.Transform, self.NoEffectiveDesc)
    end
end

return XUiGridDlcRelinkEquipNone
