--- 品质奖励
---@class XUiPanelQualityAvatarReward: XUiNode
---@field protected _Control
---@field Parent
---@field HeadV2P0 UnityEngine.Component @新版通用头像预制(格子prefab按需摆放,缺席时本面板无头显)
---@field ImgDark UnityEngine.Component @头像奖励状态节点,未解锁时压暗(与 Lock 同态,早期引用兼容)
---@field Lock UnityEngine.Component @锁定态挂点:未解锁(角色未达 SSS+)时显示
---@field Claimable UnityEngine.Component @可领取态挂点:已解锁未领取时常显(红点等持续显示部分挂在其下,无需单独引用)
---@field ClaimableOnceEffect UnityEngine.Component @可领取一次性特效挂点:可领取且未消费过时激活一次(激活即播,一般 playOnAwake),播过不再播
---@field Claimed UnityEngine.Component @已领取态挂点:已领取时显示
---@field private _PlayerHead XUiCommonPlayerHead @通用玩家头像组件实例(OnStart 懒创建)
---@field private _OnceEffectPlayingCharacterId number @本实例正在播一次性特效的角色Id:只用于"不掐断正在播的特效",是否重播由消费表判定
---@field private _AnchorGo UnityEngine.Transform @外部传入的3D层锚点(空节点):2D层UI逐帧把其世界坐标经屏幕投影到自身坐标系,未传入时不做位置同步
---@field private _NearCamera UnityEngine.Camera|nil @渲染3D层锚点的Near相机:世界坐标→屏幕坐标投影用,未传入时不做位置同步
---@field private _SyncPositionHandler function @坐标同步回调(稳定引用,便于注册/取消同一个)
---@field private _SyncPositionBehaviour CS.XLuaBehaviour|nil @承载 LateUpdate 同步回调的 LuaBehaviour 组件:OnEnable 挂,OnDisable/OnDestroy 摘
local XUiPanelQualityAvatarReward = XClass(XUiNode, "XUiPanelQualityAvatarReward")
local XUiCommonPlayerHead = require("XUi/XUiCommon/XUiHeadPortraitDisplay/XUiCommonPlayerHead")

---头像奖励三态挂点(互斥,各态一个挂点)
local AvatarRewardState = {
    None = 0, -- 无头像奖励配置:三挂点全灭
    Lock = 1, -- 未解锁(角色未达 SSS+)
    Claimable = 2, -- 已解锁未领取
    Claimed = 3, -- 已领取
}

---@param anchorGo UnityEngine.Transform|nil @2D层UI要跟随的3D层锚点(空节点),未传入时不做位置同步
---@param nearCamera UnityEngine.Camera|nil @渲染锚点的Near相机(世界坐标→屏幕坐标投影用),未传入时不做位置同步
function XUiPanelQualityAvatarReward:OnStart(anchorGo, nearCamera)
    self._AnchorGo = anchorGo
    self._NearCamera = nearCamera
    self._SyncPositionHandler = handler(self, self._SyncPositionToAnchor)

    if self.HeadV2P0 then
        self.HeadV2P0.gameObject:SetActiveEx(false)
        ---@type XUiCommonPlayerHead
        self._PlayerHead = XUiCommonPlayerHead.New(self.HeadV2P0, self)
    end
    -- 一次性特效挂点兜底收掉:不依赖预制默认激活态,是否播由 _RefreshOnceEffect 判定
    self:_SetNodeShow(self.ClaimableOnceEffect, false)
end

function XUiPanelQualityAvatarReward:OnEnable()
    self:StartSyncPosition()
end

-- 面板离开(Close 或祖先隐藏时级联 DisableChildNodes)收掉一次性特效挂点:
-- 否则下次进入界面,祖先重新激活会把仍处于激活态的挂点连同特效再播一遍
function XUiPanelQualityAvatarReward:OnDisable()
    self:StopSyncPosition()
    self:_SetNodeShow(self.ClaimableOnceEffect, false)
end

-- Release 不会先走 OnDisable,这里兜底摘 LateUpdate 回调
function XUiPanelQualityAvatarReward:OnDestroy()
    self:StopSyncPosition()
end

-- 2D层UI跟随3D层滑动列表中的空锚点:锚点随列表滑动改变位置,故逐帧同步位置。
-- 走 XLuaBehaviour 的 LateUpdate(而非 XScheduleManager 的 Update 相位):V2P6 品质球走 Cinemachine,
-- CinemachineBrain 在 LateUpdate 才把虚拟相机位姿同步到实体相机,Update 阶段投影会读到上一帧相机位置,
-- 使 UI 落后 3D 锚点一帧呈现追位。
function XUiPanelQualityAvatarReward:StartSyncPosition()
    if self._SyncPositionBehaviour ~= nil or XTool.UObjIsNil(self._AnchorGo) or XTool.UObjIsNil(self._NearCamera) then
        return
    end
    -- 首帧先强制刷新 Canvas 布局,确保 ScreenPointToLocalPointInRectangle 拿到的 RectTransform 尺寸准确
    CS.UnityEngine.Canvas.ForceUpdateCanvases()
    -- 先同步一次,避免开启后首帧停在旧位置
    self:_SyncPositionToAnchor()

    -- 挂 LateUpdate 回调(GetOrAddComponent 幂等,节点复用不会重复加组件)
    local behaviour = self.GameObject:GetOrAddComponent(typeof(CS.XLuaBehaviour))
    if XTool.UObjIsNil(behaviour) then
        return
    end
    behaviour.LuaLateUpdate = self._SyncPositionHandler
    self._SyncPositionBehaviour = behaviour
end

function XUiPanelQualityAvatarReward:StopSyncPosition()
    -- UObjIsNil 同时兜住 Lua nil 与 Unity 已销毁组件(与 XSceneAnimPlayer 摘回调同款守卫)
    if XTool.UObjIsNil(self._SyncPositionBehaviour) then
        return
    end
    self._SyncPositionBehaviour.LuaLateUpdate = nil
    self._SyncPositionBehaviour = nil
end

-- 2D层UI跟随3D层锚点:锚点世界坐标先经Near相机投影到屏幕坐标,再经UI相机映射到UI节点自身坐标系(RectTransformUtility)
function XUiPanelQualityAvatarReward:_SyncPositionToAnchor()
    if XTool.UObjIsNil(self._AnchorGo) or XTool.UObjIsNil(self._NearCamera) or XTool.UObjIsNil(self.Transform) then
        return
    end
    -- uiCamera 传 nil 走默认 CS.XUiManager.Instance.UiCamera;threeDCamera 用渲染品质球的 Near 相机
    XUiHelper.SetUiObjectPositionTo3D(nil, self.Transform, self._NearCamera, self._AnchorGo)
end

---@param characterId number
---@param isDeferClaimable boolean|nil 演出期间延迟点亮可领取态(先收成无态,动画结束后由外部再次 Refresh)
function XUiPanelQualityAvatarReward:Refresh(characterId, isDeferClaimable)
    -- 无配置是常态,取表带 notips 免刷错误日志
    local cfg = XMVCA.XHeadPortrait:GetTableEvolutionHeadPortraitLinkById(characterId, true)
    if not (cfg and XTool.IsNumberValidEx(cfg.HeadPortraitId)) then
        -- 无头像奖励配置:头显与三态挂点一并收灭
        if self._PlayerHead then
            self._PlayerHead:Close()
        end
        self:_SetStateShow(AvatarRewardState.None)
        -- 无配置即无一次性特效(可领取态本身也不成立)
        self:_RefreshOnceEffect(characterId, false)
        return
    end

    -- 头显组件缺席(prefab 未挂 HeadV2P0)时跳过头像刷新,状态挂点仍照常驱动
    if self._PlayerHead then
        self._PlayerHead:Open()
        self._PlayerHead:RefreshShow(cfg.HeadPortraitId, nil, nil, true)
    end

    self:_RefreshClaimableState(characterId, isDeferClaimable)
end

-- 演出结束后补点亮可领取态:只重算三态与一次性特效,不重刷头显(避免动态头像动画重启)
---@param characterId number
function XUiPanelQualityAvatarReward:RefreshClaimableShow(characterId)
    -- 无配置时演出期间的 Refresh 已收成无态,这里无需再处理
    local cfg = XMVCA.XHeadPortrait:GetTableEvolutionHeadPortraitLinkById(characterId, true)
    if not (cfg and XTool.IsNumberValidEx(cfg.HeadPortraitId)) then
        return
    end

    self:_RefreshClaimableState(characterId)
end

-- 重算三态挂点与一次性特效(不触碰头显)
---@param characterId number
---@param isDeferClaimable boolean|nil 演出期间延迟点亮可领取态
function XUiPanelQualityAvatarReward:_RefreshClaimableState(characterId, isDeferClaimable)
    -- 领奖态:角色达 SSS+ 品质(=MAX_QUALITY)为已解锁;已解锁且未领取为可领取;已领取为领过
    local isUnlocked = XMVCA.XHeadPortrait:GetIsCharacterUnlockEvolutionDynamicHead(characterId)
    local isClaimable = XMVCA.XHeadPortrait:GetIsCharacterCanReceiveReward(characterId)

    -- 三态挂点互斥:未解锁→Lock,已解锁未领取→Claimable,已领取→Claimed
    local state = AvatarRewardState.Claimed
    if not isUnlocked then
        state = AvatarRewardState.Lock
    elseif isClaimable then
        state = AvatarRewardState.Claimable
    end
    -- 进化返回演出期间延迟点亮可领取态:先收成无态(头显等其它展示照常),演出结束后由外部再次刷新点亮
    if isDeferClaimable and state == AvatarRewardState.Claimable then
        state = AvatarRewardState.None
    end
    self:_SetStateShow(state)

    -- 可领取一次性特效(激活挂点即播),与常显的 Claimable 分离;红点等持续显示部分随 Claimable 组一并显隐
    -- 延迟期间不播:否则特效会在演出中空放并被写入消费表,可领取态真正点亮时反而没有特效
    self:_RefreshOnceEffect(characterId, isClaimable and not isDeferClaimable)
end

---可领取一次性特效:挂点"激活即播"(一般 playOnAwake),与常显的 Claimable 分离
--- 是否重播由消费表(跨实例共用的会话级记录)判定:单槽"上次播过的角色Id"表达不了"该角色已播过"(A→B→A 会重播),不承担该判定
---@param characterId number
---@param isClaimable boolean
function XUiPanelQualityAvatarReward:_RefreshOnceEffect(characterId, isClaimable)
    if XTool.UObjIsNil(self.ClaimableOnceEffect) then
        return
    end

    -- 本实例正在播该角色的一次性特效:保持现状,别把正在播的特效掐掉
    if isClaimable and self._OnceEffectPlayingCharacterId == characterId then
        return
    end

    if isClaimable and not XMVCA.XHeadPortrait:GetIsConsumedEffect(characterId) then
        -- 先熄灭再激活:保证"激活"是有效状态切换(SetActiveEx 同态短路不生效),换角色复用实例也能播
        self:_SetNodeShow(self.ClaimableOnceEffect, false)
        self._OnceEffectPlayingCharacterId = characterId
        self:_SetNodeShow(self.ClaimableOnceEffect, true)

        -- 播的同时写消费表(跨实例共用的会话级记录):防同角色第二处显示位、以及面板/格子重建后的新实例重播
        -- 仅内存态,登录 notify 会以服务端数据覆盖,故不构成永久压表现
        XMVCA.XHeadPortrait:AddConsumedEffectCharacterId(characterId)

        -- TODO 协议未联通(C#/协议层无 EvolutionHeadPortrait 定义);联通后应改为"回包确认后再写消费表":
        -- XMVCA.XHeadPortrait.NetworkAgency:DoConsumeEvolutionHeadPortraitEffectRequest(characterId, function(isSuccess)
        --     if isSuccess then
        --         XMVCA.XHeadPortrait:AddConsumedEffectCharacterId(characterId)
        --     end
        -- end)
        return
    end

    -- 不播(不可领取/已消费)时收掉挂点
    self:_SetNodeShow(self.ClaimableOnceEffect, false)
end

--- 三态挂点互斥显隐
---@param state number AvatarRewardState
function XUiPanelQualityAvatarReward:_SetStateShow(state)
    self:_SetNodeShow(self.Lock, state == AvatarRewardState.Lock)
    self:_SetNodeShow(self.Claimable, state == AvatarRewardState.Claimable)
    self:_SetNodeShow(self.Claimed, state == AvatarRewardState.Claimed)
    -- 早期压暗引用与 Lock 同态,一并同步(预制若已无此引用则为空操作)
    self:_SetNodeShow(self.ImgDark, state == AvatarRewardState.Lock)
end

---@param node UnityEngine.Component
---@param isShow boolean
function XUiPanelQualityAvatarReward:_SetNodeShow(node, isShow)
    if XTool.UObjIsNil(node) then
        return
    end
    node.gameObject:SetActiveEx(isShow)
end

return XUiPanelQualityAvatarReward
