---@class XPanelQualityWholeV2P6:XUiNode
---@field PanelAvatarReward UnityEngine.Component @UI层头像奖励面板真实节点:原在3D层,移UI层避开3D渲染影响,逐帧跟随3D空锚点世界坐标
---@field private _QualityAvatarReward XUiPanelQualityAvatarReward @头像奖励面板实例:懒创建,OnEnable 创建/刷新,OnDisable 关闭
local XPanelQualityWholeV2P6 = XClass(XUiNode, "XPanelQualityWholeV2P6")

function XPanelQualityWholeV2P6:OnStart()
    self:InitButton()
    
    local xUiPanelEvoSkillTips = require("XUi/XUiCharacterV2P6/Grid/XUiPanelEvoSkillTips")
    self.PanelEvoSkillTips = xUiPanelEvoSkillTips.New(self.PanelEvoSkillTips, self)
end

function XPanelQualityWholeV2P6:InitButton()
    XUiHelper.RegisterClickEvent(self, self.BtnOverview, self.OnBtnOverviewClick)
end

function XPanelQualityWholeV2P6:OnEnable()
    self.Parent.ParentUi:SetCamera(XEnumConst.CHARACTER.CameraV2P6.Quality)
    self.Parent.ParentUi.PanelModel:SetDynamicTableActive(true)
    -- 进化技能提示
    self.PanelEvoSkillTips:CheckShow(self.Parent.ParentUi.CurCharacter.Id)

    local characterId = self.Parent.ParentUi.CurCharacter.Id
    
    -- 进化演出锁，进化球演出相关逻辑
    if self.Parent.IsEvoPerform then
        -- 头像奖励面板:RefreshDynamicTable3D 触发 OnDynamicTableEvent,PanelModel 已从 SSS+ 小珠直取3D空锚点,此处取锚点创建/刷新 UI 层面板
        -- 演出期间延迟点亮可领取态,演出结束后由 XUiCharacterQualitySystemV2P6 回调补齐
        self:RefreshAvatarReward(characterId, true)
        return
    end
    -- 自动定位到角色当前品质的品质球
    local character = self.Parent.ParentUi.CurCharacter
    local initQuality = XMVCA.XCharacter:GetCharacterInitialQuality(characterId)
    local curLuaInex = character.Quality - initQuality + 1
    self.Parent.ParentUi.PanelModel:RefreshDynamicTable3D(curLuaInex)

    -- 头像奖励面板:RefreshDynamicTable3D 触发 OnDynamicTableEvent,PanelModel 已从 SSS+ 小珠直取3D空锚点,此处取锚点创建/刷新 UI 层面板
    self:RefreshAvatarReward(characterId)
end

function XPanelQualityWholeV2P6:OnDisable()
    -- 进化演出特效在隐藏时就熄灭: Lua 的 OnEnable 晚于 MonoBehaviour 的 OnEnable,
    -- 若留到重开后的整表刷新才关, 节点激活瞬间粒子组件会先自行播放
    self.Parent.ParentUi.PanelModel:HideEvoPerformEffect()
    self.Parent.ParentUi.PanelModel:SetDynamicTableActive(false)
    self:CloseAvatarReward()
end

function XPanelQualityWholeV2P6:OnBtnOverviewClick()
    local enbaleCb = function ()
        self.Parent.ParentUi:SetCamera(XEnumConst.CHARACTER.CameraV2P6.QualityOverview)
    end
    local closeCb = function ()
        self.Parent.ParentUi:SetCamera(XEnumConst.CHARACTER.CameraV2P6.Quality)
    end
    XLuaUiManager.Open("UiCharacterQualityOverviewV2P6", self.Parent.ParentUi.CurCharacter.Id, enbaleCb, closeCb)  --取到 uicharacterSystem的当前角色
end

-- 头像奖励面板:UI层真实节点,逐帧把3D层SSS+小珠空锚点世界坐标经屏幕投影到自身坐标系(锚点由 XUiPanelModelV2P6 从 SSS+ 小珠直取)
---@param characterId number
---@param isDeferClaimable boolean|nil 进化返回演出期间是否延迟点亮可领取态
function XPanelQualityWholeV2P6:RefreshAvatarReward(characterId, isDeferClaimable)
    if XTool.UObjIsNil(self.PanelAvatarReward) then
        return
    end

    if not self._QualityAvatarReward then
        local XUiPanelQualityAvatarReward = require("XUi/XUiCharacterV2P6/Grid/XUiPanelQualityAvatarReward")
        local panelModel = self.Parent.ParentUi.PanelModel
        local anchorGo = panelModel.SssBallAvatarAnchor
        -- 渲染品质球(3D锚点)的实体相机:世界坐标→屏幕坐标投影用
        -- (UiCamNearQuality 是 Cinemachine 虚拟相机,其 GameObject 上无 Camera 组件,取 Camera 恒为 nil 会使同步静默跳过;
        --  真正渲染品质球的是实体相机 UiNearCamera,其上挂标准 Camera 组件)
        local nearCamera = nil
        if not XTool.UObjIsNil(panelModel.UiNearCamera) then
            nearCamera = panelModel.UiNearCamera:GetComponent(typeof(CS.UnityEngine.Camera))
        end

        ---@type XUiPanelQualityAvatarReward
        self._QualityAvatarReward = XUiPanelQualityAvatarReward.New(self.PanelAvatarReward, self, anchorGo, nearCamera)
    end

    self._QualityAvatarReward:Open()
    self._QualityAvatarReward:Refresh(characterId, isDeferClaimable)
end

-- 进化返回演出结束:补点亮演出期间被延迟的可领取态(只重算三态,不重刷头显,避免动态头像动画重启)
---@param characterId number
function XPanelQualityWholeV2P6:RefreshAvatarRewardAfterEvoPerform(characterId)
    if not self._QualityAvatarReward then
        return
    end

    self._QualityAvatarReward:RefreshClaimableShow(characterId)
end

function XPanelQualityWholeV2P6:CloseAvatarReward()
    if self._QualityAvatarReward then
        self._QualityAvatarReward:Close()
    end
end

return XPanelQualityWholeV2P6
