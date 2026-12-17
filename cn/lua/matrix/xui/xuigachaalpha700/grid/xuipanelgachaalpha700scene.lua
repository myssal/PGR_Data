---@class XUiPanelGachaAlpha700Scene : XUiNode
local XUiPanelGachaAlpha700Scene = XClass(XUiNode, "XUiPanelGachaAlpha700Scene")

-- 下标 1 / 2 / 3 对应零、壹佰、拾万三档。
-- 值是给通用特效换算用的演示必杀次数，不读写玩家真实次数。
local GOURD_PREVIEW_SKILL_TIMES = { 0, 100, 100000 }
-- UiGachaAlpha01 根 UiObject 上的完整机位 key，每组按 Near、Far 排列。
local CAMERA_UI_KEYS = {
    Normal = { "UiNearCamNormal", "UiFarCamNormal" },
    Story = { "UiNearCamStory", "UiFarCamStory" },
    Quan = { "UiNearCamQuan", "UiFarCamQuan" }, -- 预览全身机位候选
    CalabashZoom = { "UiNearCamCalabashZoom", "UiFarCamCalabashZoom" },
}

local function ReleaseGourdEffects(root, paths, effects)
    for index, effect in ipairs(effects) do
        if not XTool.UObjIsNil(effect) then
            effect:SetActiveEx(false)
            XUiHelper.Destroy(effect)
        end
        if not XTool.UObjIsNil(root) then
            root.gameObject:UnloadPrefabEx(paths[index])
        end
    end
end

function XUiPanelGachaAlpha700Scene.GetGourdPreviewStage(gourdPreview)
    local stage = type(gourdPreview) == "table" and gourdPreview.CurrentStage or nil
    if GOURD_PREVIEW_SKILL_TIMES[stage] ~= nil then
        return stage
    end
    local defaultStage = XGachaConfigs.GetClientConfigNumber("Alpha700GourdPreviewDefaultStage", 1, true)
    return GOURD_PREVIEW_SKILL_TIMES[defaultStage] ~= nil and defaultStage or 1
end

function XUiPanelGachaAlpha700Scene:OnStart(options)
    self._Options = options or {}
    self._IsDetailPreview = self.Parent.Name == "UiGachaAlpha700DetailPreview"
    if not self._Options.CalmStorm then
        self._Options.CalmStorm = { State = XEnumConst.SwitchableScene.CalmStormState.Calm }
    end
end

function XUiPanelGachaAlpha700Scene:OnEnable()
    self:ClearScene()
    self:Init3DSceneInfo()
    self:StartSceneInteraction()
end

function XUiPanelGachaAlpha700Scene:OnDisable()
    self:ClearScene()
    if self._IsDetailPreview then
        self:ClearGourdPreviewEffects()
    end
end

function XUiPanelGachaAlpha700Scene:OnDestroy()
    self:ClearScene()
    self:ClearGourdPreviewEffects()
end

function XUiPanelGachaAlpha700Scene:StartSceneInteraction()
    local config = XGachaConfigs.GetConfigGachaSceneInteractById(self.Parent._GachaId)
    local sceneId = self._Options.SceneId or config and config.SceneId
    if not self._Model or not self.Parent.UiSceneInfo or not XTool.IsNumberValid(sceneId) then return end
    if not XMVCA.XSwitchableScene:IsSceneProxyType(sceneId, XEnumConst.SwitchableScene.SwitchType.CalmStorm) then return end
    local player = require("XUi/XUiSwitchableScene/XUiPanelSwitchableSceneAnim").New()
    self._SwitchableScene = player
    local options = {
        ForceAuto = true,
        Runtime = self._Options.CalmStorm,
        AllowAutoReturn = true,
    }
    player:SetCalmStormOptions(options)
    player:Play(sceneId, self.Parent.UiSceneInfo.Transform)
end

function XUiPanelGachaAlpha700Scene:StopSceneInteraction()
    local player = self._SwitchableScene
    if not player then return end
    self._SwitchableScene = nil
    -- 离场时注销更新和全局事件，避免隐藏页面重新播放。
    player:OnDestory()
end

-- 只限制天气切换，不停止当前天气画面。
function XUiPanelGachaAlpha700Scene:SetSceneWeatherLocked(locked)
    local player = self._SwitchableScene
    if not player then return end

    player:SetCalmStormOptions({
        ForceAuto = true,
        Runtime = self._Options.CalmStorm,
        DisableGyro = locked,
        AllowAutoReturn = not locked,
    })
end

-- 重新应用当前天气，不改变天气切换的限制。
function XUiPanelGachaAlpha700Scene:ReapplySceneWeather()
    if self._SwitchableScene then
        self._SwitchableScene:Resume()
    end
end

-- 卡池演出期间暂停风云 Timeline 和陀螺仪，避免两段演出同时控制场景。
-- 卡池演出结束或中断后，按当前风云状态恢复交互。
-- keepWeather 为 true 时，保留天气画面，只禁止切换。
function XUiPanelGachaAlpha700Scene:PauseSceneInteraction(keepWeather)
    if not self._SwitchableScene then return end

    if keepWeather then
        self:SetSceneWeatherLocked(true)
        self:ReapplySceneWeather()
    else
        self._SwitchableScene:Pause()
    end
end

-- 动作结束或中断，恢复天气切换。
function XUiPanelGachaAlpha700Scene:ResumeSceneInteraction()
    self:SetSceneWeatherLocked(false)
    self:ReapplySceneWeather()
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
    local standModel = self._Panel3D.ModelAlphaStand
    if not XTool.UObjIsNil(standModel) then
        CS.XShadowHelper.AddShadow(standModel.gameObject, true)
    end
    self:BindIntroShadow()
    self._AudioSender = self._Panel3D.AudioSender
    local cameraGroups = { CAMERA_UI_KEYS.Normal, CAMERA_UI_KEYS.Story, CAMERA_UI_KEYS.Quan }
    if self._IsDetailPreview then
        cameraGroups[#cameraGroups + 1] = CAMERA_UI_KEYS.CalabashZoom
    end
    for _, keys in ipairs(cameraGroups) do
        for _, key in ipairs(keys) do
            local node = self._Panel3D[key]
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

-- 长入场开始时给入场模型挂阴影，触发一次后解绑。
function XUiPanelGachaAlpha700Scene:BindIntroShadow()
    local timeline = self._Panel3D.AnimEnableLong
    local introModel = self._Panel3D.ModelAlphaIntro
    if XTool.UObjIsNil(timeline) or XTool.UObjIsNil(introModel) then return end
    local director = timeline:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
    if XTool.UObjIsNil(director) then return end

    local onPlayed
    local function unbind()
        self._UnbindIntroShadow = nil
        if not XTool.UObjIsNil(director) then
            director:played("-", onPlayed)
        end
    end
    onPlayed = function()
        unbind()
        -- played 早于 Timeline 首帧；入场模型未激活时也能挂阴影。
        CS.XShadowHelper.AddShadow(introModel.gameObject, true)
    end
    self._UnbindIntroShadow = unbind
    director:played("+", onPlayed)
end

function XUiPanelGachaAlpha700Scene:SetCamera(name)
    local keys = CAMERA_UI_KEYS[name]
    if not self._Panel3D or not keys then
        return false
    end
    local near = self._Panel3D[keys[1]]
    local far = self._Panel3D[keys[2]]
    if not near or not far then
        return false
    end
    for node in pairs(self._CameraStates) do
        node.gameObject:SetActiveEx(node == near or node == far)
    end
    return true
end

function XUiPanelGachaAlpha700Scene:SetPreviewLens(isDetail)
    if not self._IsDetailPreview or not self._Panel3D then
        return false
    end
    for _, keys in ipairs({ CAMERA_UI_KEYS.Quan, CAMERA_UI_KEYS.CalabashZoom }) do
        for _, key in ipairs(keys) do
            if XTool.UObjIsNil(self._Panel3D[key]) then
                return false
            end
        end
    end
    -- 按 UiGachaAlpha01 的资源配置，葫芦近景用 Quan，远景（全身）用 CalabashZoom。
    return self:SetCamera(isDetail and "Quan" or "CalabashZoom")
end

function XUiPanelGachaAlpha700Scene:ApplyGourdPreview(gourdPreview)
    local stage = XUiPanelGachaAlpha700Scene.GetGourdPreviewStage(gourdPreview)
    if not self:SetGourdPreviewStage(stage) then
        return
    end
    gourdPreview.CurrentStage = stage
    return stage
end

function XUiPanelGachaAlpha700Scene:SetGourdPreviewStage(stage)
    local count = GOURD_PREVIEW_SKILL_TIMES[stage]
    if count == nil then
        return false
    end
    if count == 0 then
        self:ClearGourdPreviewEffects()
        return true
    end
    if XTool.UObjIsNil(self._Animator) then
        return false
    end
    local gacha = XGachaConfigs.GetGachas()[self.Parent._GachaId]
    local fashionId = gacha and gacha.TargetTemplateId
    local accessory = XDataCenter.FashionManager.GetFashionAccessoryConfigsByFashionId(fashionId)[1]
    local rootName = accessory and accessory.ModelEffectRootName
    if string.IsNilOrEmpty(rootName) then
        return false
    end
    -- 从实际展示角色的 Animator 找挂点，不扫描整个舞台模型里的同名副本。
    local role = self._Animator.transform
    local root
    if string.find(rootName, "/", 1, true) then
        root = XUiHelper.FindTransformByStructure(role, rootName)
    else
        root = role:FindTransform(rootName)
    end
    if XTool.UObjIsNil(root) then
        return false
    end

    -- 这里用演示次数复用数字换算规则，不读取或修改玩家真实次数。
    local paths = XDataCenter.FashionManager.GetFashionAccessoryEffectPath(accessory.ModelEffectPath, count)
    if string.IsNilOrEmpty(paths[1]) or string.IsNilOrEmpty(paths[2]) then
        return false
    end

    local effects = self._GourdPreviewEffects
    if effects and self._GourdPreviewEffectRoot == root and XTool.TableShallowEquals(self._GourdPreviewEffectPaths, paths)
        and not XTool.UObjIsNil(effects[1]) and not XTool.UObjIsNil(effects[2]) then
        effects[1]:SetActiveEx(true)
        effects[2]:SetActiveEx(true)
        return true
    end

    -- 两枚数字都加载成功才替换旧档；某枚缺失时保留原效果。
    local newEffects = {}
    for _, path in ipairs(paths) do
        local effect = root.gameObject:LoadPrefabEx(path, false, false)
        if XTool.UObjIsNil(effect) then
            root.gameObject:UnloadPrefabEx(path)
            ReleaseGourdEffects(root, paths, newEffects)
            return false
        end
        newEffects[#newEffects + 1] = effect
    end
    self:ClearGourdPreviewEffects()
    for _, effect in ipairs(newEffects) do
        effect:SetActiveEx(true)
    end
    self._GourdPreviewEffectRoot = root
    self._GourdPreviewEffectPaths = paths
    self._GourdPreviewEffects = newEffects
    return true
end

function XUiPanelGachaAlpha700Scene:ClearGourdPreviewEffects()
    if self._GourdPreviewEffects then
        ReleaseGourdEffects(self._GourdPreviewEffectRoot, self._GourdPreviewEffectPaths, self._GourdPreviewEffects)
    end
    self._GourdPreviewEffectRoot = nil
    self._GourdPreviewEffectPaths = nil
    self._GourdPreviewEffects = nil
end

function XUiPanelGachaAlpha700Scene:RestoreSceneTransforms()
    if not XTool.UObjIsNil(self._Model) and self._ModelState then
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

-- 短入场保留镜头尾帧，播完只恢复交互。
function XUiPanelGachaAlpha700Scene:PlayShortEntry(finishCallback)
    return self:PlayPageTimeline(self._Panel3D and self._Panel3D.AnimEnableShort, function(isFinished)
        if isFinished then
            self:StopFrameAudio()
            self:ResumeSceneInteraction()
        end
        finishCallback(isFinished)
    end)
end

-- 长入场按镜头 Timeline 的结果结束，不等待角色动作。
function XUiPanelGachaAlpha700Scene:PlayLongEntry(finishCallback)
    local isPlaying = self:PlayPageTimeline(self._Panel3D and self._Panel3D.AnimEnableLong, function(isFinished)
        if isFinished then
            self:StopFrameAudio()
            self:ResumeSceneInteraction()
        end
        finishCallback(isFinished)
    end)
    if not isPlaying then
        return false
    end

    -- 卡池场景播放专用长入场；场景跟播，不参与结束判定。
    local sceneInfo = self.Parent.UiSceneInfo
    local sceneTimeline = sceneInfo and sceneInfo.Transform:Find("Animations/AnimEnableGachaLong")
    if not XTool.UObjIsNil(sceneTimeline) then
        self._PageAnimation.SceneTimeline = sceneTimeline
        sceneTimeline.gameObject:SetActiveEx(true)
        sceneTimeline:PlayTimelineAnimation()
    end
    return true
end

-- 剧情入场完成后保留剧情镜头，允许播放退场。
function XUiPanelGachaAlpha700Scene:PlayStoryEntry(finishCallback)
    return self:PlayPageTimeline(
        self._Panel3D and self._Panel3D.AnimEnableStory,
        function(isFinished)
            if isFinished then
                self._StoryReady = true
                self:StopFrameAudio()
                self:ResumeSceneInteraction()
            end
            finishCallback(isFinished)
        end,
        true
    )
end

function XUiPanelGachaAlpha700Scene:PlayStoryExit(finishCallback)
    if not self._StoryReady then
        return false
    end

    return self:PlayPageTimeline(self._Panel3D and self._Panel3D.AnimDisableStory, finishCallback, true)
end

-- 共用层只播传入的节点并报告结果，具体收尾留给播放入口。
function XUiPanelGachaAlpha700Scene:PlayPageTimeline(timeline, finishCallback, keepWeather)
    self:StopPageAnimation()
    local director = timeline and timeline:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
    if not director or not director.playableAsset then
        XLog.Error("UiGachaAlpha700 缺少页面 Timeline: " .. (timeline and timeline.name or "未绑定"))
        return false
    end
    self:SetCamera("Normal")
    self:PauseSceneInteraction(keepWeather)
    local animation = { Timeline = timeline, Callback = finishCallback }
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
        animation.Callback = nil
        finishCallback(true)
    end)
    return true
end

function XUiPanelGachaAlpha700Scene:StopPageAnimation()
    local animation = self._PageAnimation
    self._PageAnimation = nil
    self._StoryReady = false
    if not animation then
        return
    end
    self:StopFrameAudio()
    if not XTool.UObjIsNil(animation.Timeline) then
        -- 不 Evaluate 回零，避免重放第一帧事件；相机完整恢复由快照负责。
        animation.Timeline:StopTimelineAnimation(true, false)
    end
    if not XTool.UObjIsNil(animation.SceneTimeline) then
        animation.SceneTimeline:StopTimelineAnimation(true, false)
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

    -- 抽卡演出开始前，先完成正在进行的天气过渡，
    -- 应用最终画面，并执行原有的天气状态更新回调。
    local scenePlayer = self._SwitchableScene and self._SwitchableScene._Player
    local proxy = scenePlayer and scenePlayer:GetProxy()
    local transition = proxy and proxy._Playback
    if transition and not XTool.UObjIsNil(transition.Node) then
        CS.XUiPlayTimelineAnimation.Finish(transition.Node.gameObject)
    end

    self:PauseSceneInteraction()
    local playback = {}
    self._GachaPlayback = playback
    self._GachaTimeline = timeline
    self._GachaFinishCallback = finishCallback
    self._GachaSkipping = false
    timeline.gameObject:SetActiveEx(true)
    timeline:PlayTimelineAnimation(function(isFinished)
        -- 已经结算，或者正在处理主动跳过时，不再走自然结束。
        if self._GachaPlayback ~= playback or self._GachaSkipping then
            return
        end
        self:FinishGacha(isFinished)
    end)
    return true
end

-- 只有主动跳过抽卡演出才播停音 Timeline；正常播放直接结算。
function XUiPanelGachaAlpha700Scene:SkipGacha()
    if not self._GachaFinishCallback or self._GachaSkipping then
        return
    end
    self._GachaSkipping = true
    local playback = self._GachaPlayback
    self:StopFrameAudio()

    -- 保留抽卡画面，不在这里 Stop 抽卡 Timeline 或播放 AnimStart1。
    local audio = self._Panel3D and self._Panel3D.ChoukaAudioDisable
    local director = not XTool.UObjIsNil(audio) and audio:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))

    if XTool.UObjIsNil(director) or XTool.UObjIsNil(director.playableAsset) then
        self:FinishGacha(true)
        return
    end
    audio.gameObject:SetActiveEx(true)
    if not audio.gameObject.activeInHierarchy then
        self:FinishGacha(true)
        return
    end
    self._GachaAudioPlaying = audio
    audio:PlayTimelineAnimation(function(isFinished)
        if self._GachaPlayback ~= playback then
            return
        end
        self:FinishGacha(isFinished)
    end)
end

function XUiPanelGachaAlpha700Scene:FinishGacha(isFinished)
    local finishCallback = self._GachaFinishCallback
    -- 先使本次回调失效，再执行可能触发其他回调的操作。
    self._GachaFinishCallback = nil
    self._GachaPlayback = nil
    self._GachaSkipping = false
    self:StopFrameAudio()

    if not isFinished then
        local timeline = self._GachaTimeline
        local audio = self._GachaAudioPlaying
        self._GachaTimeline = nil
        self._GachaAudioPlaying = nil

        if not XTool.UObjIsNil(timeline) then
            timeline:StopTimelineAnimation(true, false)
        end
        if not XTool.UObjIsNil(audio) then
            audio:StopTimelineAnimation(true, false)
        end

        self:ResumeSceneInteraction()
    end

    -- 成功时保留画面和 Timeline 引用。
    -- 页面离场后由 ClearScene -> FinishGacha() 统一清理。
    if finishCallback then
        finishCallback(isFinished == true)
    end
end

function XUiPanelGachaAlpha700Scene:ClearScene()
    if self._UnbindIntroShadow then
        self._UnbindIntroShadow()
    end
    self:StopSceneInteraction()
    self:StopPageAnimation()
    self:FinishGacha()
    self:RestoreSceneTransforms()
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

function XUiPanelGachaAlpha700Scene:RestoreGachaScene()
    local timeline = self._Panel3D and self._Panel3D.AnimStart1
    if XTool.UObjIsNil(timeline) then
        return
    end

    timeline.gameObject:SetActiveEx(true)
    timeline:PlayTimelineAnimation()
end

return XUiPanelGachaAlpha700Scene
