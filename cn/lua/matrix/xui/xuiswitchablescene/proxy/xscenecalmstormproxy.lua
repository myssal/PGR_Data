local XSceneAnimProxyBase = require("XUi/XUiSwitchableScene/Base/XSceneAnimProxyBase")
local XGyroController = require("XUi/XUiSwitchableScene/Base/XGyroController")

-- 平静/风云场景：处理模式选择、陀螺仪切换及超时回平静。
---@class XSceneCalmStormProxy : XSceneAnimProxyBase
local XSceneCalmStormProxy = XClass(XSceneAnimProxyBase, "XSceneCalmStormProxy")
local Mode = XEnumConst.SwitchableScene.CalmStormMode
local State = XEnumConst.SwitchableScene.CalmStormState
local Input = CS.UnityEngine.Input
local KeyCode = CS.UnityEngine.KeyCode

function XSceneCalmStormProxy:Ctor()
    self._Options = {}
end

-- 配置当前界面的输入、预览和自动回平静规则，不修改已保存的模式。
function XSceneCalmStormProxy:SetCalmStormOptions(options)
    self._Options = options or {}
end

function XSceneCalmStormProxy:SetForceDisableGyro(disable)
    self._ForceDisableGyro = disable
end

function XSceneCalmStormProxy:OnActivate(sceneTran)
    self:OnStop()
    self._PreviewRuntime = nil
    self.Super.OnActivate(self, sceneTran)
    local root = sceneTran and sceneTran:Find("Animations")
    self._Timelines = {}
    self._Ready = true
    -- UiMain3dAlpha01：Phase 1/2 为平静/风云循环，Charge 1/2 为切入风云/回平静。
    for _, name in ipairs({ "PhaseTimeline_1", "PhaseTimeline_2", "ChargeTimeline_1", "ChargeTimeline_2" }) do
        local node = root and root:Find(name)
        local director = node and node:GetComponent(typeof(CS.UnityEngine.Playables.PlayableDirector))
        if not director or not director.playableAsset then
            self._Ready = false
            XLog.Error("平静/风云场景缺少有效 Timeline: " .. tostring(self._SceneId) .. "/" .. name)
        end
        self._Timelines[name] = node
    end
    -- 预览手动切换可选用专用 Timeline，目前仅风云场景配置；未配置时沿用原切换逻辑。
    self._Timelines.PreviewSwitch_CalmToStorm = root and root:Find("PreviewSwitch_CalmToStorm")
    self._Timelines.PreviewSwitch_StormToCalm = root and root:Find("PreviewSwitch_StormToCalm")
    self._AudioSender = sceneTran and sceneTran:GetComponent(typeof(CS.XTimeLine.XTimeLineAnimEventSender))
    if not self._Gyro then
        local agency = XMVCA.XSwitchableScene
        self._Gyro = XGyroController.New(agency:GetIntClientConfigById("GyroFrequency"),
            agency:GetIntClientConfigById("EulerXLimit"), agency:GetIntClientConfigById("EulerZKeep"),
            agency:GetIntClientConfigById("MoveXKeep"))
        self._Gyro:SetInputChecker(handler(self, self.CheckPcInput))
        self._Gyro:SetOnDirectionChanged(handler(self, self.OnGyroDirectionChanged))
    end
end

function XSceneCalmStormProxy:CheckPcInput()
    if Input.GetKey(KeyCode.LeftAlt) or Input.GetKey(KeyCode.RightAlt) then
        self._MouseStart = self._MouseStart or Input.mousePosition.x
        return true, Input.mousePosition.x - self._MouseStart
    end
    self._MouseStart = nil
    return false
end

function XSceneCalmStormProxy:GetMode()
    if self._Options.ForceAuto then
        return Mode.Auto
    end
    return XMVCA.XSwitchableScene:GetCalmStormMode(self._SceneId)
end

function XSceneCalmStormProxy:GetRuntime()
    if self._Options.Runtime then
        return self._Options.Runtime
    end
    -- 预览中的画面状态独立于大厅，不改变大厅的陀螺仪交互进度。
    if self._Options.UsePreview then
        self._PreviewRuntime = self._PreviewRuntime or { State = State.Calm }
        return self._PreviewRuntime
    end
    return XMVCA.XSwitchableScene:GetCalmStormRuntime(self._SceneId)
end

function XSceneCalmStormProxy:_IsGyroEnabled()
    if not self._Ready or not self._Playing or self._Suspended then
        return false
    end
    if self._ForceDisableGyro or self._Options.DisableGyro or self._GyroEnabledOverride == false then
        return false
    end
    return self:GetMode() == Mode.Auto
end

function XSceneCalmStormProxy:OnPlay()
    self._Playing = true
    self._Suspended = false
    self._Mode = nil
    self:RefreshState()
end

function XSceneCalmStormProxy:RefreshState()
    if not self._Ready then return end
    local mode = self:GetMode()
    if mode ~= self._Mode then
        local isPreviewSwitch = self._Mode ~= nil and mode ~= Mode.Auto
            and self._Options.UsePreview and XDataCenter.PhotographManager.IsInScenePreview()
        self._Mode = mode
        local state
        if mode == Mode.Calm then
            state = State.Calm
        elseif mode == Mode.Storm then
            state = State.Storm
        else
            state = self:GetRuntime().State
        end
        -- 首次进入直接显示目标 Phase，只在预览切档时播专属过渡。
        local node = isPreviewSwitch and self._Timelines[state == State.Storm and "PreviewSwitch_CalmToStorm" or "PreviewSwitch_StormToCalm"]
        if node then
            self:ShowState(state, true, nil, node)
        else
            self:ShowState(state, false)
        end
    end
end

function XSceneCalmStormProxy:OnUpdate()
    if not self._Playing or self._Suspended then return end
    self:RefreshState()
    if not self._Ready then return end
    if self:_IsGyroEnabled() then
        self._Gyro:Enable()
        self._Gyro:Update()
    else
        self._Gyro:Disable()
        self._MouseStart = nil
    end
    local runtime = self:GetRuntime()
    if self._Mode ~= Mode.Auto or not self._Options.AllowAutoReturn then return end
    if self._Playback then return end
    if runtime.ReturnAt and CS.UnityEngine.Time.realtimeSinceStartup >= runtime.ReturnAt then
        if self._Options.Runtime then
            -- 卡池回平静的过渡播完才清截止时间，切页打断后仍会补播。
            self:ShowState(State.Calm, true, function()
                runtime.State = State.Calm
                runtime.ReturnAt = nil
            end)
            return
        end
        runtime.State = State.Calm
        runtime.ReturnAt = nil
        self:ShowState(State.Calm, true)
    end
end

function XSceneCalmStormProxy:OnGyroDirectionChanged()
    if not self:_IsGyroEnabled() or self._Playback then return end
    local now = CS.UnityEngine.Time.realtimeSinceStartup
    local runtime = self:GetRuntime()
    if runtime.NextTriggerAt and now < runtime.NextTriggerAt then return end
    -- 采样和触发分别限频；PC 输入每帧检测，也必须经过这里的触发冷却。
    runtime.NextTriggerAt = now + (XMVCA.XSwitchableScene:GetIntClientConfigById("GyroFrequency") or 0.5)
    runtime.State = runtime.State == State.Storm and State.Calm or State.Storm
    if runtime.State == State.Storm then
        runtime.ReturnAt = now + XMVCA.XSwitchableScene:GetIntClientConfigById("CalmStormAutoReturnInterval")
    else
        runtime.ReturnAt = nil
    end
    self._MouseStart = Input.mousePosition.x
    self:ShowState(runtime.State, true)
end

function XSceneCalmStormProxy:ShowState(state, transition, onFinished, node)
    self:StopTimelines()
    self._ShownState = state
    if not transition then
        self:PlayIdle(state)
        return
    end
    node = node or self._Timelines[state == State.Storm and "ChargeTimeline_1" or "ChargeTimeline_2"]
    local playback = { Node = node, }
    self._Playback = playback
    node.gameObject:SetActiveEx(true)
    node:PlayTimelineAnimation(function(isFinished)
        if self._Playback ~= playback then return end
        self._Playback = nil
        if isFinished and self._Playing and not self._Suspended then
            if onFinished then onFinished() end
            self:StopTimelines()
            self:PlayIdle(state)
        end
    end)
end

function XSceneCalmStormProxy:PlayIdle(state)
    local node = self._Timelines[state == State.Storm and "PhaseTimeline_2" or "PhaseTimeline_1"]
    node.gameObject:SetActiveEx(true)
    node:PlayTimelineAnimation()
end

function XSceneCalmStormProxy:StopTimelines()
    self._Playback = nil
    if not XTool.UObjIsNil(self._AudioSender) then
        self._AudioSender:StopAllFramePlayedAudio()
    end
    for _, node in pairs(self._Timelines or {}) do
        if not XTool.UObjIsNil(node) then
            CS.XUiPlayTimelineAnimation.StopAnim(node, true, false)
        end
    end
end

function XSceneCalmStormProxy:OnStop()
    self._Playing = false
    self._Mode = nil
    self._MouseStart = nil
    if self._Gyro then self._Gyro:Disable() end
    self:StopTimelines()
end

function XSceneCalmStormProxy:OnPause()
    self._Suspended = true
    if self._Gyro then self._Gyro:Disable() end
    self:StopTimelines()
end

function XSceneCalmStormProxy:OnResume()
    self._Playing = true
    self._Suspended = false
    self._Mode = nil
    self:RefreshState()
end

function XSceneCalmStormProxy:SuspendForVideo()
    self:OnPause()
end

function XSceneCalmStormProxy:ResumeForVideoEnd()
    self:OnResume()
end

function XSceneCalmStormProxy:OnDeactivate()
    self:OnStop()
    self._Timelines = nil
    self._PreviewRuntime = nil
    self._AudioSender = nil
    self.Super.OnDeactivate(self)
end

function XSceneCalmStormProxy:OnDestroy()
    self:OnDeactivate()
    if self._Gyro then
        self._Gyro:OnDestroy()
        self._Gyro = nil
    end
end

return XSceneCalmStormProxy
