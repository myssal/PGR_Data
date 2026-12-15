local XUiGridCommon = require('XUi/XUiObtain/XUiGridCommon')

local XUiSceneSettingObtain = XLuaUiManager.Register(XLuaUi, 'UiSceneSettingObtain')

XUiSceneSettingObtain.Mode = { Scene = 1, ThemePack = 2, Skin = 3 }

-- region 生命周期
function XUiSceneSettingObtain:OnAwake()
    self:InitCb()
    self.GridFashion = self.GridItem1
    self.GridSkinIcon = self.GridItem2
    self.ObtainGridCtrl = XUiGridCommon.New(self, self.GridFashion)
    -- GridSkinIcon 为可选节点（prefab 未配置皮肤格时合法空态，不建 Ctrl）
    if not XTool.UObjIsNil(self.GridSkinIcon) then
        self.SkinObtainGridCtrl = XUiGridCommon.New(self, self.GridSkinIcon)
    end
end

---@param rewardInfo { BackgroundId: int | nil, SkinId: int | nil }
function XUiSceneSettingObtain:OnStart(rewardInfo)
    local rewardSceneId = rewardInfo and rewardInfo.BackgroundId
    local rewardSkinId = rewardInfo and rewardInfo.SkinId
    self.RewardSceneId = rewardSceneId
    self.RewardSkinId = rewardSkinId
    self.GridFashion.gameObject:SetActiveEx(false)

    local hasScene = XTool.IsNumberValid(rewardSceneId) and rewardSceneId ~= 0
    local hasSkin = XTool.IsNumberValid(rewardSkinId) and rewardSkinId ~= 0
    -- 无皮肤时隐藏皮肤格（Scene 模式合法空态）
    if not XTool.UObjIsNil(self.GridSkinIcon) then
        self.GridSkinIcon.gameObject:SetActiveEx(hasSkin)
    end
    if hasSkin and hasScene then
        self.Mode = XUiSceneSettingObtain.Mode.ThemePack
    elseif hasSkin then
        self.Mode = XUiSceneSettingObtain.Mode.Skin
    else
        self.Mode = XUiSceneSettingObtain.Mode.Scene
    end

    if self.Mode == XUiSceneSettingObtain.Mode.Skin then
        local row = XMVCA.XMainUiSkin:ExGetMainUiSkinRow(rewardSkinId)
        self.TxtDesc.text = XUiHelper.GetText('SceneSettingSkinObtain', row and row.Name or "")
        if self.SkinObtainGridCtrl then
            self.SkinObtainGridCtrl:Refresh({ TemplateId = rewardSkinId, Count = 1 })
        end
    else
        local template = XDataCenter.PhotographManager.GetSceneTemplateById(rewardSceneId)
        self.TxtDesc.text = XUiHelper.GetText('SceneSettingObtain', template.Name)
        self.ObtainGridCtrl:Refresh({ TemplateId = rewardSceneId, Count = 1 })
        if self.Mode == XUiSceneSettingObtain.Mode.ThemePack and self.SkinObtainGridCtrl then
            self.SkinObtainGridCtrl:Refresh({ TemplateId = rewardSkinId, Count = 1 })
        end
    end
end

function XUiSceneSettingObtain:OnEnable()
    XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.SFX, XLuaAudioManager.UiBasicsMusic.Common_UiObtain)

    if self.Mode == XUiSceneSettingObtain.Mode.Skin then
        self.BtnWear.gameObject:SetActiveEx(true)
        self.BtnAddRandomBackground.gameObject:SetActiveEx(false)
        return
    end
    local isBackgroundRandom = XDataCenter.PhotographManager.GetIsRandomBackground()
    self.BtnWear.gameObject:SetActiveEx(not isBackgroundRandom)
    self.BtnAddRandomBackground.gameObject:SetActiveEx(isBackgroundRandom)
end
-- endregion

-- region 初始化
function XUiSceneSettingObtain:InitCb()
    self:RegisterClickEvent(self.BtnClose, function() self:Close() end)
    self.BtnWear.CallBack = function() self:OnBtnWearClick() end
    self.BtnAddRandomBackground.CallBack = function() self:OnBtnAddRandomBackgroundClick() end
end

-- 立即使用，镜像 XUiSceneSettingMain:OnBtnSyncMainSceneClick / XScenePanelSkin:OnBtnSyncMainSceneClick：
-- 场景→只设场景、皮肤→只设皮肤、两个都有→整体应用主题包
function XUiSceneSettingObtain:OnBtnWearClick()
    self:Close()

    if self.Mode == XUiSceneSettingObtain.Mode.ThemePack then
        XMVCA.XMainUiSkin:ExApplyThemePack(self.RewardSceneId, self.RewardSkinId, function()
            XUiManager.TipText("MainUiSkinApplySuccess")
        end)
        return
    end
    if self.Mode == XUiSceneSettingObtain.Mode.Skin then
        XMVCA.XMainUiSkin:ExChangeMainUiSkin(self.RewardSkinId, function()
            XUiManager.TipText("MainUiSkinApplySuccess")
        end)
        return
    end
    --执行同步
    local curChara = XDataCenter.DisplayManager.GetDisplayChar()
    XDataCenter.PhotographManager.ChangeDisplay(self.RewardSceneId, curChara.Id, curChara.FashionId, function()
        XUiManager.TipText("PhotoModeChangeSuccess")
        XMVCA.XMusicScene:ShowSwitchMusicPopup(self.RewardSceneId)
    end)
end

function XUiSceneSettingObtain:OnBtnAddRandomBackgroundClick()
    XDataCenter.PhotographManager.AddRandomBackgroundRequest(self.RewardSceneId, function()
        XDataCenter.PhotographManager.RemoveNewSceneTempData(self.RewardSceneId)
        self:Close()
    end)
end
-- endregion

function XUiSceneSettingObtain:Close()
    self:EmitSignal("Close")
    XUiSceneSettingObtain.Super.Close(self)
end

return XUiSceneSettingObtain
