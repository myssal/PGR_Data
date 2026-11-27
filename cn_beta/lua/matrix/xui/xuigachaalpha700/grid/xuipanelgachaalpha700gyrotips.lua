-- 卡池 Main 的 PanelGyroTips 提示区：只管理按钮、操作说明和提示显隐，不驱动3D场景。
---@class XUiPanelGachaAlpha700GyroTips : XUiNode
local XUiPanelGachaAlpha700GyroTips = XClass(XUiNode, "XUiPanelGachaAlpha700GyroTips")

function XUiPanelGachaAlpha700GyroTips:OnStart(gachaId, sceneId)
    self._SceneId = sceneId
    local config = XGachaConfigs.GetConfigGachaSceneInteractById(gachaId)
    -- BtnTips 显示提示按钮名称；Text 显示当前平台的操作说明。
    self.BtnTips:SetNameByGroup(0, config.TipsPanelContent)
    if self.Text then
        self.Text.text = XMVCA.XSwitchableScene:GetCfgSwitchableSceneSettingsTipsById(sceneId)
    end
    self.BtnTips:AddEventListener(handler(self, self.OnTipsClick))
    if self.Mask then XUiHelper.RegisterClickEvent(self, self.Mask, self.OnCloseTips) end
end

-- 点击提示按钮，播放该提示区域的 Enable 动画。
function XUiPanelGachaAlpha700GyroTips:OnTipsClick()
    self:StopAnimation("Enable", false, true)
    self.PanelTips.gameObject:SetActiveEx(true)
    if self.Mask then self.Mask.gameObject:SetActiveEx(true) end
    self:PlayAnimation("Enable", handler(self, self.OnCloseTips))
end

function XUiPanelGachaAlpha700GyroTips:OnCloseTips()
    self.PanelTips.gameObject:SetActiveEx(false)
    if self.Mask then self.Mask.gameObject:SetActiveEx(false) end
end

-- 离开卡池时收起说明面板及遮罩，避免返回后残留展开态。
function XUiPanelGachaAlpha700GyroTips:OnDisable()
    self:StopAnimation("Enable", false, true)
    self:OnCloseTips()
end

return XUiPanelGachaAlpha700GyroTips
