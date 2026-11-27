---@class XUiPanelGachaAlpha700Scene : XUiNode
local XUiPanelGachaAlpha700Scene = XClass(XUiNode, "XUiPanelGachaAlpha700Scene")

function XUiPanelGachaAlpha700Scene:OnStart(options)
    self._Options = options or {}
    self._SwitchableScene = require("XUi/XUiSwitchableScene/XUiPanelSwitchableSceneAnim").New()
end

function XUiPanelGachaAlpha700Scene:OnEnable()
    self:ClearScene()
    self:Init3DSceneInfo()
    self:StartSceneInteraction()
end

function XUiPanelGachaAlpha700Scene:OnDisable()
    self:ClearScene()
end

function XUiPanelGachaAlpha700Scene:OnDestroy()
    self:ClearScene()
    self._SwitchableScene:OnDestory()
end

function XUiPanelGachaAlpha700Scene:StartSceneInteraction()
    local config = XGachaConfigs.GetConfigGachaSceneInteractById(self.Parent._GachaId)
    local sceneId = self._Options.SceneId or config and config.SceneId
    if not self._Model or not self.Parent.UiSceneInfo or not XTool.IsNumberValid(sceneId) then return end
    if not XMVCA.XSwitchableScene:IsSceneProxyType(sceneId, XEnumConst.SwitchableScene.SwitchType.CalmStorm) then return end
    local preview = self.Parent.Name == "UiGachaAlpha700DetailPreview"
    local options = {
        ForceAuto = true,
        UsePreview = preview,
        DisableGyro = preview,
        AllowAutoReturn = not preview,
    }
    self._SwitchableScene:SetCalmStormOptions(options)
    self._SwitchableScene:Play(sceneId, self.Parent.UiSceneInfo.Transform)
    self._SceneInteractive = true
end

function XUiPanelGachaAlpha700Scene:PauseSceneInteraction()
    if self._SceneInteractive then self._SwitchableScene:OnVideoStart() end
end

function XUiPanelGachaAlpha700Scene:ResumeSceneInteraction()
    if self._SceneInteractive then self._SwitchableScene:OnVideoEnd() end
end

function XUiPanelGachaAlpha700Scene:Init3DSceneInfo()
    local model = self.Parent.UiModelGo
    if XTool.UObjIsNil(model) then
        return
    end
    self._Model = model
    -- 合法入场轨道也会驱动根节点；只在中断/关闭时恢复，不替正常结束的错误绑定归零。
    local root = model.transform
    self._ModelState = { Position = root.localPosition, Rotation = root.localRotation, Scale = root.localScale }
    self._CameraStates = {}
    self._Panel3D = {}
    XTool.InitUiObjectByUi(self._Panel3D, model.transform)
    self._AudioSender = self._Panel3D.AudioSender
    local cameraNames = { "Normal", "Story", "Quan" }
    -- 预览沿用 Near/Far 成对机位；正式组名由资源引用映射传入。
    for _, name in pairs({ self._Options.FullCamera, self._Options.DetailCamera }) do
        cameraNames[#cameraNames + 1] = name
    end
    for _, layer in ipairs({ "Near", "Far" }) do
        for _, name in ipairs(cameraNames) do
            local node = self._Panel3D["Ui" .. layer .. "Cam" .. name]
            if node then
                local camera = node:GetComponent(typeof(CS.Cinemachine.CinemachineVirtualCamera))
                local body = node:Find("cm")
                local transposer = body and body:GetComponent(typeof(CS.Cinemachine.CinemachineTransposer))
                self._CameraStates[node] = {
                    Active = node.gameObject.activeSelf,
                    Position = node.localPosition,
                    Rotation = node.localRotation,
                    Scale = node.localScale,
                    Camera = camera,
                    Lens = camera and camera.m_Lens,
                    Transposer = transposer,
                    FollowOffset = transposer and transposer.m_FollowOffset,
                }
            end
        end
    end
    -- 角色 Animator 由场景绑定，模型替换时同步维护引用。
    self._Animator = self._Panel3D.RoleAnimator
    if self._Animator then
        self._RoleState = self._Animator:GetCurrentAnimatorStateInfo(0)
        self._Animator:Play("GachaStand", 0, 0)
    end
    -- Story 时间轴实际驱动 Normal 对，不是名字为 Story 的静态镜头。
    self:SetCamera("Normal")
end

function XUiPanelGachaAlpha700Scene:SetCamera(name)
    if not self._Panel3D then
        return false
    end
    local near = self._Panel3D["UiNearCam" .. name]
    local far = self._Panel3D["UiFarCam" .. name]
    if not near or not far then
        return false
    end
    for node in pairs(self._CameraStates) do
        node.gameObject:SetActiveEx(node == near or node == far)
    end
    return true
end

function XUiPanelGachaAlpha700Scene:SetPreviewLens(isDetail)
    -- Normal/Quan 的功能归属由联调确认后传入，不能仅凭名字认作葫芦/全身。
    local full = self._Options.FullCamera
    local detail = self._Options.DetailCamera
    if not full or not detail or not self._Panel3D then
        return false
    end
    for _, name in ipairs({ full, detail }) do
        if not self._Panel3D["UiNearCam" .. name] or not self._Panel3D["UiFarCam" .. name] then
            return false
        end
    end
    return self:SetCamera(isDetail and detail or full)
end

function XUiPanelGachaAlpha700Scene:SetPreviewState(index)
    local effects = self._Options.PreviewEffects
    if not effects or #effects ~= 3 or index < 1 or index > 3 then
        return false
    end
    for _, effect in ipairs(effects) do
        if XTool.UObjIsNil(effect) then
            return false
        end
    end
    self._PreviewEffectStates = self._PreviewEffectStates or {}
    for state, effect in ipairs(effects) do
        if self._PreviewEffectStates[effect] == nil then
            self._PreviewEffectStates[effect] = effect.gameObject.activeSelf
        end
        -- 零态也有自己的数字 FX；不改变账号计数或角色 Story 状态。
        effect.gameObject:SetActiveEx(state == index)
    end
    return true
end

function XUiPanelGachaAlpha700Scene:RestoreSceneTransforms(restoreModel)
    if restoreModel and not XTool.UObjIsNil(self._Model) and self._ModelState then
        local root = self._Model.transform
        root.localPosition = self._ModelState.Position
        root.localRotation = self._ModelState.Rotation
        root.localScale = self._ModelState.Scale
    end
    for node, state in pairs(self._CameraStates or {}) do
        if not XTool.UObjIsNil(node) then
            node.localPosition = state.Position
            node.localRotation = state.Rotation
            node.localScale = state.Scale
            if not XTool.UObjIsNil(state.Camera) then
                state.Camera.m_Lens = state.Lens
            end
            if not XTool.UObjIsNil(state.Transposer) then
                state.Transposer.m_FollowOffset = state.FollowOffset
            end
            node.gameObject:SetActiveEx(state.Active)
        end
    end
end

function XUiPanelGachaAlpha700Scene:StopFrameAudio()
    if not XTool.UObjIsNil(self._AudioSender) then
        -- Sender 的 Disable/Stopped 只清 UID；必须在停时间轴前停掉声音。
        self._AudioSender:StopAllFramePlayedAudio()
    end
end

function XUiPanelGachaAlpha700Scene:PlayPageAnimation(name, finishCallback, roleEndState)
    self:StopPageAnimation()
    local timeline = self._Panel3D and self._Panel3D[name]
    local director = timeline and timeline:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
    if not director or not director.playableAsset then
        XLog.Error("UiGachaAlpha700 缺少页面 Timeline: " .. name)
        return false
    end
    self:SetCamera("Normal")
    self:PauseSceneInteraction()
    local animation = { Timeline = timeline, Callback = finishCallback, HoldStory = name == "AnimEnableStory" }
    self._PageAnimation = animation
    timeline.gameObject:SetActiveEx(true)
    timeline:PlayTimelineAnimation(function(isFinished)
        if self._PageAnimation ~= animation then
            return
        end
        if not isFinished then
            self:StopPageAnimation()
            return
        end
        local complete = function()
            if self._PageAnimation ~= animation then
                return
            end
            local callback = animation.Callback
            animation.Callback = nil
            if animation.HoldStory then
                self._StoryReady = true
                self:StopFrameAudio()
                self:ResumeSceneInteraction()
            else
                self:StopPageAnimation(true)
            end
            if callback then
                callback(true)
            end
        end
        if roleEndState and not XTool.UObjIsNil(self._Animator) then
            -- Story02 比镜头稍长，等待真实 normalizedTime，不按猜测延迟截动作。
            self._RoleEndTimer = XScheduleManager.ScheduleForever(function()
                if self._PageAnimation ~= animation then
                    return
                end
                local state = self._Animator:GetCurrentAnimatorStateInfo(0)
                if name == "AnimEnableLong" and state:IsName("GachaStand") then
                    -- 长入场动作已有 Enter→Stand 过渡，正常结束后不再等待 Enter。
                    XScheduleManager.UnSchedule(self._RoleEndTimer)
                    self._RoleEndTimer = nil
                    complete()
                elseif not state:IsName(roleEndState) then
                    XLog.Error("UiGachaAlpha700 Timeline 未进入角色状态: " .. roleEndState)
                    self:StopPageAnimation()
                elseif state.normalizedTime >= 1 then
                    XScheduleManager.UnSchedule(self._RoleEndTimer)
                    self._RoleEndTimer = nil
                    complete()
                end
            end, 0)
        else
            complete()
        end
    end)
    return true
end

function XUiPanelGachaAlpha700Scene:PlayStoryExit(finishCallback)
    if not self._StoryReady then
        return false
    end
    return self:PlayPageAnimation("AnimDisableStory", finishCallback)
end

function XUiPanelGachaAlpha700Scene:StopPageAnimation(isFinished)
    local animation = self._PageAnimation
    self._PageAnimation = nil
    self._StoryReady = false
    if self._RoleEndTimer then
        XScheduleManager.UnSchedule(self._RoleEndTimer)
        self._RoleEndTimer = nil
    end
    if not animation then
        return
    end
    self:StopFrameAudio()
    if not XTool.UObjIsNil(animation.Timeline) then
        -- 不 Evaluate 回零，避免重放第一帧事件；相机完整恢复由快照负责。
        CS.XUiPlayTimelineAnimation.StopAnim(animation.Timeline, true, false)
    end
    self:RestoreSceneTransforms(not isFinished)
    if not XTool.UObjIsNil(self._Animator) then
        self._Animator:Play("GachaStand", 0, 0)
    end
    self:ResumeSceneInteraction()
    if animation.Callback then
        animation.Callback(false)
    end
end

function XUiPanelGachaAlpha700Scene:PlayGacha(quality, finishCallback)
    local name
    if quality >= 6 then
        name = "ChoukaRedEnable"
    elseif quality >= 5 then
        name = "ChoukaYellowEnable"
    else
        name = "ChoukaVioletEnable"
    end
    local timeline = self._Panel3D and self._Panel3D[name]
    local director = timeline and timeline:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
    if not director or not director.playableAsset then
        return false
    end
    self:PauseSceneInteraction()
    local playback = {}
    self._GachaPlayback = playback
    self._GachaTimeline = timeline
    self._GachaFinishCallback = finishCallback
    timeline.gameObject:SetActiveEx(true)
    timeline:PlayTimelineAnimation(function(isFinished)
        if self._GachaPlayback ~= playback then
            return
        end
        if isFinished then
            self:FinishGacha()
        else
            self:StopGacha()
        end
    end)
    return true
end

function XUiPanelGachaAlpha700Scene:FinishGacha()
    if not self._GachaFinishCallback or self._GachaAudioPlaying then
        return
    end
    local playback = self._GachaPlayback
    local timeline = self._GachaTimeline
    self._GachaTimeline = nil
    self:StopFrameAudio()
    if not XTool.UObjIsNil(timeline) then
        -- Stop 会执行未清除的回调，先清回调，避免跳过时重复打开结果页。
        CS.XUiPlayTimelineAnimation.StopAnim(timeline, true, false)
    end
    self._GachaAudioPlaying = self._Panel3D.ChoukaAudioDisable
    self._GachaAudioPlaying.gameObject:SetActiveEx(true)
    self._GachaAudioPlaying:PlayTimelineAnimation(function(isFinished)
        if self._GachaPlayback ~= playback then
            return
        end
        self._GachaPlayback = nil
        self._GachaAudioPlaying = nil
        local finishCallback = self._GachaFinishCallback
        self._GachaFinishCallback = nil
        self:ResumeSceneInteraction()
        if finishCallback then
            finishCallback(isFinished)
        end
    end)
end

function XUiPanelGachaAlpha700Scene:StopGacha()
    local finishCallback = self._GachaFinishCallback
    self._GachaFinishCallback = nil
    self._GachaPlayback = nil
    self:StopFrameAudio()
    local timeline = self._GachaTimeline
    local audio = self._GachaAudioPlaying
    self._GachaTimeline = nil
    self._GachaAudioPlaying = nil
    for _, node in pairs({ timeline, audio }) do
        if not XTool.UObjIsNil(node) then
            CS.XUiPlayTimelineAnimation.StopAnim(node, true, false)
        end
    end
    self:ResumeSceneInteraction()
    if finishCallback then
        finishCallback(false)
    end
end

function XUiPanelGachaAlpha700Scene:ClearScene()
    self._SceneInteractive = false
    if self._SwitchableScene then self._SwitchableScene:Stop() end
    self:StopPageAnimation()
    self:StopGacha()
    self:RestoreSceneTransforms(true)
    for effect, active in pairs(self._PreviewEffectStates or {}) do
        if not XTool.UObjIsNil(effect) then
            effect.gameObject:SetActiveEx(active)
        end
    end
    self._PreviewEffectStates = nil
    if not XTool.UObjIsNil(self._Animator) and self._RoleState then
        self._Animator:Play(self._RoleState.fullPathHash, 0, self._RoleState.normalizedTime)
    end
    self._Animator = nil
    self._RoleState = nil
    self._AudioSender = nil
    self._Model = nil
    self._ModelState = nil
    self._Panel3D = nil
    self._CameraStates = nil
end

return XUiPanelGachaAlpha700Scene
