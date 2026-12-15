---@class XSignBoardCamAnim : XSignBoardCamAnimBase
---@field Super XSignBoardCamAnimBase
-- 借宿主相机轴：把宿主界面现有 Cinemachine 相机克隆进动画骨架（FarCamRoot/NearCamRoot），服务非 StoryCamera 的 153 行普通看板动作
local XSignBoardCamAnimBase = require("XEntity/XSignBoard/XSignBoardCamAnimBase")
local XSignBoardCamAnim = XClass(XSignBoardCamAnimBase, "XSignBoardCamAnim")

function XSignBoardCamAnim:Ctor()
    self:_Init()
end

---@param ui XLuaUi
function XSignBoardCamAnim:UpdateData(sceneId, signBoardId, ui)
    self.SceneId = sceneId
    self.SignBoardId = signBoardId
    self.IsCloseRoleShadow = XMVCA.XFavorability:IsCloseRoleShadow(signBoardId)
    self.UiRoot = ui
    self:_InitModelRoot(self.UiRoot)
end

function XSignBoardCamAnim:UpdateAnim(uiNode, farCam, nearCam)
    local sceneRotationType = XPhotographConfigs.GetBackgroundSceneRotation(self.SceneId) or XPhotographConfigs.SceneRotationType.None

    self:_InitNode(uiNode)
    self:_SetSceneRotation(sceneRotationType)
    self:_InitCam(farCam, nearCam)
    self:_InitEffect()
    self:_InitUiAnim()
end

function XSignBoardCamAnim:Play()
    self:_ResetSceneAnim()
    self:_ResetPlayingUiAnim()
    if self:Exist() then
        self:_CheckCloseRoleShadow()
        self:_ReBindAnimRoleTrack()
        self.FarCamRoot.gameObject:SetActiveEx(true)
        self.NearCamRoot.gameObject:SetActiveEx(true)
        self.AnimPlayer:Play()          -- 播放镜头动画
        self:_SetAnimPlayableSpeed(1)
        self:_SetEffectAnim(1)          -- 播放镜头动画上的特效
        self:OnScenePlayStart()         -- 播放Ui动画(如果有)
        self.IsPlaying = true
    end
end

function XSignBoardCamAnim:Pause()
    if self:Exist() then
        self:_SetAnimPlayableSpeed(0)
        self:_SetEffectAnim(0)          -- 暂停镜头动画上的特效
        if self.CurPlayingUiAnim then   -- 暂停Ui动画(如果Ui动画还在继续)
            self.CurPlayingUiAnim:Pause()
        end
    end
end

function XSignBoardCamAnim:Resume()
    if self:Exist() then
        if not self:IsFinish() then
            self:_SetAnimPlayableSpeed(1)
        end
        self:_SetEffectAnim(1)          -- 继续播放镜头动画上的特效
        if self.CurPlayingUiAnim and self.CurPlayingUiAnim.time < self.CurPlayingUiAnim.duration then
            self.CurPlayingUiAnim:Play()-- 继续播放Ui动画(若动画已完成则不继续)
        end
    end
end

function XSignBoardCamAnim:Close()
    -- 重复关闭不能中断首次关闭启动的 UiEnable，否则宿主射线可能无法恢复。
    if self.IsPlaying then
        self:_ResetPlayingUiAnim()
    end
    if self:Exist() then
        self:_CheckResumeRoleShadow()
        self.FarCamRoot.gameObject:SetActiveEx(false)
        self.NearCamRoot.gameObject:SetActiveEx(false)
        if self.IsPlaying then
            self:OnScenePlayStop()      -- 播放Ui恢复动画
        end
        self.AnimPlayer.time = self.AnimPlayer.duration
        if self.DarkCanvasGroupList and self.DarkCanvasGroupList.Length > 0 then
            for i = 0, self.DarkCanvasGroupList.Length - 1 do
                self.DarkCanvasGroupList[i].alpha = 0
            end
        end
        self.IsPlaying = false
    end
end

function XSignBoardCamAnim:CheckIsSameAnim(sceneId, signBoardId, rootNode)
    return
        self:Exist() and
        sceneId == self.SceneId and
        self.SignBoardId == signBoardId and
        self.AnimPlayer.transform.parent == rootNode
end

function XSignBoardCamAnim:OnScenePlayStart()
    if not self.UiAnimNodeRoot then
        return
    end
    -- CG 行也播镜头 prefab 自带的 UiDisable（隐藏/恢复表现录在这里，皮肤 Animation 下那对只关特效开关）
    if self:IsUsePrefabUiAnim() then
        self:_PlayUiAnim("UiDisable")
    end
end

function XSignBoardCamAnim:OnScenePlayStop()
    if not self.UiAnimNodeRoot then
        return
    end
    if self:IsUsePrefabUiAnim() then
        XLuaUiManager.SetMask(true)
        self:_PlayUiAnim("UiEnable", handler(self, self._OnUiEnablePlayEnd))
    end
end

---UiEnable 播完：释放播 UiEnable 时加的全局 Mask
function XSignBoardCamAnim:_OnUiEnablePlayEnd()
    XLuaUiManager.SetMask(false)
end


-- private
--===============================================================================

function XSignBoardCamAnim:_Init()
    ---@type UnityEngine.Playables.PlayableDirector
    self.AnimPlayer = nil       -- 场景动画控制器：Playable Director
    self.IsPlaying = false      -- 播发状态
    
    ---@type XUiPanelRoleModel
    self._ModelPanel = nil       -- 角色模型根节点

    ---@type UnityEngine.Quaternion
    self.FarRotation = nil      -- 场景镜头旋转坐标
    ---@type UnityEngine.Transform
    self.FarCamRoot = nil       -- 场景镜头根节点
    ---@type UnityEngine.Transform
    self.FarAnimNode = nil      -- 动画实际控制的场景镜头节点
    self.FarCam = nil           -- 场景镜头，动态挂载于FarAnimNode下
    ---@type UnityEngine.Transform
    self.NearCamRoot = nil      -- 角色镜头根节点
    ---@type UnityEngine.Transform
    self.NearAnimNode = nil     -- 角色镜头轨迹动画节点
    ---@type UnityEngine.Transform
    self.NearCam = nil          -- 角色镜头，动态挂载于NearAnimNode下
    ---@type UnityEngine.Transform[]
    self.EffectDic = {}         -- 特效动画控制器字典
    ---@type UnityEngine.Transform
    self.UiAnimNodeRoot = nil   -- 预制体里用的Ui动画根节点
    ---@type UnityEngine.Playables.PlayableDirector[]
    self.UiAnim = {}            -- Ui动画字典
    ---@type UnityEngine.Playables.PlayableDirector
    self.CurPlayingUiAnim = nil -- 正在播放的Ui动画
    self.DarkCanvasGroupList = nil -- 黑色背景

    self.SceneId = nil
    self.SignBoardId = nil
    ---@type XLuaUi
    self.UiRoot = nil           -- Ui动画控制的Ui对象根节点
    self._TrackBindMap = {}
end

--region ModelRoot
---@param ui XLuaUi
function XSignBoardCamAnim:_InitModelRoot(ui)
    if not ui.GetRoleModel then
        return
    end
    self._ModelPanel = ui:GetRoleModel()
end

function XSignBoardCamAnim:_ReBindAnimRoleTrack()
    if not self._ModelPanel then
        return
    end
    --重新绑定 因为拉米娅的特殊动作有个Track绑的是角色模型
    local tracks = self.AnimPlayer.playableAsset:GetOutputTracks()
    for i = 0, tracks.Length - 1, 1 do
        local binding = self.AnimPlayer:GetGenericBinding(tracks[i])
        local trackId = tracks[i]:GetInstanceID()
        local curRoleName = self._ModelPanel.CurRoleName
        -- 含英的绑定模型需要跟着刷新
        if not binding or (self._TrackBindMap[trackId] and self._TrackBindMap[trackId] ~= curRoleName) then
            self._TrackBindMap[trackId] = curRoleName
            self.AnimPlayer:ClearGenericBinding(tracks[i])
            self.AnimPlayer:SetGenericBinding(tracks[i], self._ModelPanel:GetTransform().gameObject:GetComponent(typeof(CS.UnityEngine.Animator)))
        end
    end
end
--endregion

--region SceneAnim
function XSignBoardCamAnim:_InitNode(uiNode)
    self.AnimPlayer = uiNode.gameObject:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
    self.DarkCanvasGroupList = uiNode.transform:GetComponentsInChildren(typeof(CS.UnityEngine.CanvasGroup), true)
    self:_ResetSceneAnim()

    self.FarCamRoot = uiNode.transform:FindTransform("FarCamRoot")
    self.FarAnimNode = self.FarCamRoot:FindTransform("AnimNode")

    self.NearCamRoot = uiNode.transform:FindTransform("NearCamRoot")
    self.NearAnimNode = self.NearCamRoot:FindTransform("AnimNode")

    local isHaveSelfCam = self:CheckCamRootIsHaveCam(self.NearAnimNode)
    if self.SignBoardId ~= 1020305 and not isHaveSelfCam then
        self.AnimPlayer.transform.position = Vector3(0, 0, 0)
        self.AnimPlayer.transform.rotation = CS.UnityEngine.Quaternion.identity
    end

    ----v2.11 拍照界面的角色模型管理节点坐标比主界面的偏移了Vector3(-0.058, 0, -0.006)
    --[[
    ----会导致动画额外模型坐标也发生偏移，因此手动校准
    local isSetOffset = self.UiRoot.Name == "UiPhotograph" or self.UiRoot.Name == "UiPhotographPortrait"
    -- 为了保证拍照界面的镜头角度和主界面的镜头角度一致, 目前拉米娅的会, 因为拉米娅动画的镜头参考是主界面的坐标
    if self:CheckCamRootIsHaveCam(self.NearAnimNode) and isSetOffset then
        self.NearCamRoot.localPosition = self.NearCamRoot.localPosition + Vector3(-0.058, 0, -0.006)
    end
    if isSetOffset then
        ---@type UnityEngine.Transform
        local modelParent = uiNode.transform:FindTransform("UiModelParent")
        if modelParent then
            modelParent.localPosition = isSetOffset and Vector3(-0.058, 0, -0.006) or Vector3.zero
        end
        ---@type UnityEngine.Transform
        local EffectParent = uiNode.transform:FindTransform("Effect")
        if EffectParent then
            EffectParent.localPosition = isSetOffset and Vector3(-0.058, 0, -0.006) or Vector3.zero
        end
    end--]] -- 3.8 因自赛琳娜版本后统一了镜头参数，不再需要手动偏移，因此注释掉偏移处理逻辑，保留代码以便随时回溯，确认完全没问题后可完全删除
end

function XSignBoardCamAnim:_InitCam(farCam, nearCam)
    -- v2.3 支持self.FarAnimNode和self.NearAnimNode使用Cam的position和rotation
    local isUseCamPosAndRot = XMVCA.XFavorability:CheckIsUseCamPosAndRot(self.SignBoardId)
    self:_InitFarCam(farCam, isUseCamPosAndRot)
    self:_InitNearCam(nearCam, isUseCamPosAndRot)
    
    --v2.12 重新绑定 因为拉米娅的特殊动作改到了Fov, 而镜头是复制进去的，需要重新绑定一次Track
    local tracks = self.AnimPlayer.playableAsset:GetOutputTracks()
    for i = 0, tracks.Length - 1, 1 do
        local binding = self.AnimPlayer:GetGenericBinding(tracks[i])
        if binding then
            self.AnimPlayer:ClearGenericBinding(tracks[i])
            self.AnimPlayer:SetGenericBinding(tracks[i], binding)
        end
    end
end

function XSignBoardCamAnim:_InitFarCam(farCam, isUseCamPosAndRot)
    --同步Far镜头相对空间位置 Far镜头可能是场景本身的
    self.FarCamRoot.position = farCam.transform.position
    self.FarCamRoot.rotation = farCam.transform.rotation
    self.FarRotation = self.FarCamRoot.rotation
    self.FarCam = self:CheckCamRootIsHaveCam(self.FarAnimNode)
    if not self.FarCam then
        self.FarCam = XUiHelper.Instantiate(farCam, self.FarAnimNode)
        self.FarCam.transform.position = farCam.transform.position
        self.FarCam.transform.rotation = farCam.transform.rotation

        if isUseCamPosAndRot then
            self.FarCamRoot.transform.position = self.FarCam.transform.position
            self.FarCamRoot.transform.rotation = self.FarCam.transform.rotation
            self.FarCam.transform.localPosition = Vector3(0, 0, 0)
            self.FarCam.transform.localRotation = CS.UnityEngine.Quaternion.identity
        end
    end
    -- 关闭陀螺仪摇晃控件
    if self.FarCam then
        local farGyroController =  self.FarCam.transform:GetComponent("XCameraGyroController")
        if farGyroController then
            farGyroController.enabled = false
        end
    end
end

function XSignBoardCamAnim:_InitNearCam(nearCam, isUseCamPosAndRot)
    self.NearCam = self:CheckCamRootIsHaveCam(self.NearAnimNode)
    if not self.NearCam then
        -- v2.1比安卡深痕镜头动画坐标临时调整，待后续版本修正
        -- 特殊处理是因为阿尔法的镜头动画坐标基准不一样
        if self.SignBoardId ~= 1020305 then
            self.NearCamRoot.position = self.AnimPlayer.transform.position
            self.NearCamRoot.rotation = self.AnimPlayer.transform.rotation
        end
        self.NearCam = XUiHelper.Instantiate(nearCam, self.NearAnimNode)
        self.NearCam.transform.position = nearCam.transform.position
        self.NearCam.transform.rotation = nearCam.transform.rotation

        if isUseCamPosAndRot then
            self.NearCamRoot.transform.position = self.NearCam.transform.position
            self.NearCamRoot.transform.rotation = self.NearCam.transform.rotation
            self.NearCam.transform.localPosition = Vector3(0, 0, 0)
            self.NearCam.transform.localRotation = CS.UnityEngine.Quaternion.identity
        end
    end
    if self.NearCam then
        local nearGyroController =  self.NearCam.transform:GetComponent("XCameraGyroController")
        if nearGyroController then
            nearGyroController.enabled = false
        end
    end
end

-- 因为Ui中具有两个相机参考系，如果两者方向相反则需要旋转方向使动画运动轨迹效果保持一致
-- sceneRotation:旋转类型 XPhotographConfigs.SceneRotationType
function XSignBoardCamAnim:_SetSceneRotation(sceneRotation)
    if self.FarCam or not self.FarCamRoot then
        return
    end

    if sceneRotation == XPhotographConfigs.SceneRotationType.None then
        return
    elseif sceneRotation == XPhotographConfigs.SceneRotationType.YRotation then
        self.FarCamRoot.transform:Rotate(0, 180, 0)
    end
end

function XSignBoardCamAnim:_SetAnimPlayableSpeed(speed)
    local setSpeed_generic = xlua.get_generic_method(CS.UnityEngine.Playables.PlayableExtensions, 'SetSpeed')
    local setSpeed = setSpeed_generic(CS.UnityEngine.Playables.Playable)

    if self.AnimPlayer.playableGraph:IsValid() then
        for i = 0, self.AnimPlayer.playableGraph:GetRootPlayableCount() - 1 do
            setSpeed(self.AnimPlayer.playableGraph:GetRootPlayable(i), speed)
        end
    end
end

--endregion

--region SceneAnimEffect
function XSignBoardCamAnim:_InitEffect()
    -- NearEffect
    for i = 0, self.NearAnimNode.childCount - 1, 1 do
        local effectTransform = self.NearAnimNode:GetChild(i)
        local effect = effectTransform:GetComponent("XUiEffectLayer")
        if not XTool.UObjIsNil(effect) then
            self.EffectDic[effectTransform.gameObject.name] = effectTransform
            effectTransform.transform.position = self.AnimPlayer.transform.parent.position
            effectTransform.transform.rotation = self.AnimPlayer.transform.parent.rotation
        end
    end
    -- FarEffect
    for i = 0, self.FarAnimNode.childCount - 1, 1 do
        local effectTransform = self.FarAnimNode:GetChild(i)
        local effect = effectTransform:GetComponent("XUiEffectLayer")
        if not XTool.UObjIsNil(effect) then
            self.EffectDic[effectTransform.gameObject.name] = effectTransform
            effectTransform.transform.position = self.AnimPlayer.transform.parent.position
            effectTransform.transform.rotation = self.AnimPlayer.transform.parent.rotation
        end
    end
end
--endregion

--region UiAnim
function XSignBoardCamAnim:_InitUiAnim()
    local uiAnimRoot = self.AnimPlayer.transform:FindTransform("Animation")
    -- 未声明 SignBoardUiName 的宿主（如角色塔拍照）无场景动画内嵌 UI 动画支持，跳过
    local uiName = self.UiRoot and self.UiRoot.SignBoardUiName or nil
    if not uiAnimRoot or not uiName then
        return
    end
    self.UiAnimNodeRoot = uiAnimRoot:FindTransform(uiName)
    if not self.UiAnimNodeRoot then
        return
    end
    for i = 0, self.UiAnimNodeRoot.childCount - 1, 1 do
        local anim = self.UiAnimNodeRoot:GetChild(i)
        local playableDirector = anim:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))

        if not playableDirector then
            goto CONTINUE
        end
        local tracks = playableDirector.playableAsset:GetOutputTracks()

        for j = 0, tracks.Length - 1, 1 do
            playableDirector:SetGenericBinding(tracks[j], self.UiRoot.GameObject:GetComponent(typeof(CS.UnityEngine.Animator)))
        end
        self.UiAnim[anim.name] = playableDirector
        self.UiAnim[anim.name].gameObject:SetActiveEx(false)
        :: CONTINUE ::
    end
end

function XSignBoardCamAnim:_PlayUiAnim(animName, cbFunc)
    if not self.UiAnim[animName] then
        if cbFunc then
            cbFunc()
        end
        return
    end

    self.CurPlayingUiAnim = self.UiAnim[animName]
    self.CurPlayingUiAnimCb = cbFunc
    self.UiAnim[animName].gameObject:SetActiveEx(true)
    self.UiAnim[animName].gameObject:PlayTimelineAnimation(function ()
        self.CurPlayingUiAnim = nil
        self.CurPlayingUiAnimCb = nil
        if cbFunc then
            cbFunc()
        end
    end)
end

-- 停止所有动画
function XSignBoardCamAnim:_ResetPlayingUiAnim()
    if not self:Exist() then
        return
    end
    if self.CurPlayingUiAnim == nil then
        return
    end
    self.CurPlayingUiAnim:Evaluate()
    self.CurPlayingUiAnim.gameObject:SetActiveEx(false)
    self.CurPlayingUiAnim = nil
    -- 打断即视为瞬间完成：同步执行收尾回调（释放恢复动画期间的全局输入屏蔽），不能随动画中断一起丢，
    -- 否则反复启动/取消后 Mask 卡开、全界面无法操作
    if self.CurPlayingUiAnimCb then
        local cb = self.CurPlayingUiAnimCb
        self.CurPlayingUiAnimCb = nil
        cb()
    end
end
--endregion

--===============================================================================

return XSignBoardCamAnim