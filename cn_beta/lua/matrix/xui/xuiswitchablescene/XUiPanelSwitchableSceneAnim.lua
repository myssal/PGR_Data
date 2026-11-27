---@class XUiPanelSwitchableSceneAnim 可切换的场景动画（使用播放器+代理架构）
local XUiPanelSwitchableSceneAnim = XClass(nil, "XUiPanelSwitchableSceneAnim")

local XSceneAnimPlayer = require("XUi/XUiSwitchableScene/XSceneAnimPlayer")

--region 生命周期与事件

function XUiPanelSwitchableSceneAnim:Ctor(rootUi)
    -- 创建播放器
    ---@type XSceneAnimPlayer
    self._Player = XSceneAnimPlayer.New(rootUi)
    self._IsContinuePlay = true
    self:AddEventListener()
end

function XUiPanelSwitchableSceneAnim:OnDestory()
    self._Player:OnDestroy()
    self:RemoveEventListener()
end

function XUiPanelSwitchableSceneAnim:AddEventListener()
    XEventManager.AddEventListener(XEventId.EVENT_SIGNBOARD_CAMERA_ANIM_STATUS_CHANGE, self.OnCamAnimStatusChange, self)
end

function XUiPanelSwitchableSceneAnim:RemoveEventListener()
    XEventManager.RemoveEventListener(XEventId.EVENT_SIGNBOARD_CAMERA_ANIM_STATUS_CHANGE, self.OnCamAnimStatusChange, self)
end

function XUiPanelSwitchableSceneAnim:OnCamAnimStatusChange(status, isUseNewCamAnim)
    if not isUseNewCamAnim then
        return
    end
    if status == XEnumConst.Favorability.CameraAnimStatus.Play then
        self:Pause()
    elseif status == XEnumConst.Favorability.CameraAnimStatus.Close then
        self:Resume()
    end
end

--endregion

--region 场景播放控制

---播放场景动画
---@param sceneId number 场景ID
---@param sceneTran UnityEngine.Transform 场景Transform
function XUiPanelSwitchableSceneAnim:Play(sceneId, sceneTran)
    if not XTool.IsNumberValid(sceneId) then
        XLog.Error("播放场景动画失败，SceneId为空.")
        return
    end

    -- 初始化播放器
    self._Player:Init(sceneTran)

    -- 设置场景
    local proxyType = XMVCA.XSwitchableScene:GetSwitchableSceneProxyTypeById(sceneId, true)

    -- 非音乐场景不创建音乐代理，在场景入口恢复音轨，避免影响仅关闭界面时的连续播放。
    if proxyType ~= XEnumConst.SwitchableScene.SwitchType.Music then
        XMVCA.XMusicScene:ResetMainMusicSourceAisac()
    end

    if proxyType then
        self._Player:SetScene(sceneId, sceneTran, proxyType)
        local proxy = self._Player:GetProxy()
        if proxy and proxy.SetCalmStormOptions then
            proxy:SetCalmStormOptions(self._CalmStormOptions)
        end
        if proxy and proxy.SetMusicOptions then
            proxy:SetMusicOptions(self._MusicOptions)
        end

        -- 传递继续播放设置
        if proxy and proxy.SetContinuePlay then
            proxy:SetContinuePlay(self._IsContinuePlay)
        end

        -- 注入陀螺仪覆盖设置
        if proxy and self._GyroEnabledOverride ~= nil then
            proxy:SetGyroEnabledOverride(self._GyroEnabledOverride)
        end

        -- 开始播放
        self._Player:Play()
    else
        self._Player:ResetScene()
    end
end

---仅播放 无交互
---@param sceneTran UnityEngine.Transform
function XUiPanelSwitchableSceneAnim:AutoPlay(sceneId, sceneTran)
    if not XTool.IsNumberValid(sceneId) then
        XLog.Error("播放场景动画失败，SceneId为空.")
        return
    end
    
    -- 初始化播放器
    self._Player:Init(sceneTran)
    
    -- 设置场景
    local proxyType = XMVCA.XSwitchableScene:GetSwitchableSceneProxyTypeById(sceneId, true)

    if proxyType ~= XEnumConst.SwitchableScene.SwitchType.Music then
        XMVCA.XMusicScene:ResetMainMusicSourceAisac()
    end

    if proxyType then
        self._Player:SetScene(sceneId, sceneTran, proxyType)
        local proxy = self._Player:GetProxy()
        if proxy and proxy.SetCalmStormOptions then
            proxy:SetCalmStormOptions(self._CalmStormOptions)
        end
        if proxy and proxy.SetMusicOptions then
            proxy:SetMusicOptions(self._MusicOptions)
        end

        -- 强制禁用陀螺仪
        self:SetDisableGyro(true)

        -- 开始播放
        self._Player:Play()
    else
        self:SetDisableGyro(false)
        
        self._Player:ResetScene()
    end
end

---恢复播放
function XUiPanelSwitchableSceneAnim:Resume()
    self._Player:Resume()
end

---暂停播放
function XUiPanelSwitchableSceneAnim:Pause()
    self._Player:Pause()
end

---停止播放
function XUiPanelSwitchableSceneAnim:Stop()
    self._Player:Stop()
end

function XUiPanelSwitchableSceneAnim:IsPlaying()
    return self._Player:IsPlaying()
end

--endregion

--region Proxy 接口转发

--region 共享接口

---强制关闭陀螺仪交互模式
function XUiPanelSwitchableSceneAnim:SetDisableGyro(bo)
    local proxy = self._Player:GetProxy()
    if proxy and proxy.SetForceDisableGyro then
        proxy:SetForceDisableGyro(bo)
    end
end

---设置陀螺仪启用覆盖（nil=使用全局设置，true=强制开启，false=强制关闭）
---缓存在 Panel 层，Play 时自动注入 proxy；proxy 已存在时立即生效
---@param override boolean|nil
function XUiPanelSwitchableSceneAnim:SetGyroEnabledOverride(override)
    self._GyroEnabledOverride = override
    local proxy = self._Player:GetProxy()
    if proxy then
        proxy:SetGyroEnabledOverride(override)
    end
end

---视频播放期间挂起场景交互
function XUiPanelSwitchableSceneAnim:OnVideoStart()
    local proxy = self._Player:GetProxy()
    if proxy then
        proxy:SuspendForVideo()
    end
end

---视频结束后恢复场景动画
---@param sceneId number 场景ID（代理未初始化时用于创建）
---@param sceneTran UnityEngine.Transform 场景Transform（代理未初始化时用于创建）
function XUiPanelSwitchableSceneAnim:OnVideoEnd(sceneId, sceneTran)
    local proxy = self._Player:GetProxy()
    if proxy then
        proxy:ResumeForVideoEnd()
    else
        if XTool.IsNumberValid(sceneId) and not XTool.UObjIsNil(sceneTran) then
            self:Play(sceneId, sceneTran)
        end
    end
end

---获取当前播放时间
function XUiPanelSwitchableSceneAnim:GetCurPlayTime()
    local proxy = self._Player:GetProxy()
    if proxy and proxy.GetCurPlayTime then
        return proxy:GetCurPlayTime()
    end
    return 0
end

---是否开启交互模式
function XUiPanelSwitchableSceneAnim:IsEnterGyroMode()
    local proxy = self._Player:GetProxy()
    if proxy and proxy._IsGyroEnabled then
        return proxy:_IsGyroEnabled()
    end
    return false
end

--endregion

--region ProxyType = 1：TimelineDirection（月相）

---是否接着上个界面的播放进度继续播放
function XUiPanelSwitchableSceneAnim:IsContinuePlay(bo)
    self._IsContinuePlay = bo
    -- 传递给代理
    local proxy = self._Player:GetProxy()
    if proxy and proxy.SetContinuePlay then
        proxy:SetContinuePlay(bo)
    end
end

--endregion

--region ProxyType = 2：TimelineSwitch（季节）

-- 暂无专用转发接口。

--endregion

--region ProxyType = 3：CalmStorm（平静/风云）

---设置当前界面的平静/风云播放规则
function XUiPanelSwitchableSceneAnim:SetCalmStormOptions(options)
    self._CalmStormOptions = options
    local proxy = self._Player:GetProxy()
    if proxy and proxy.SetCalmStormOptions then
        proxy:SetCalmStormOptions(options)
    end
end

--endregion

--region ProxyType = 4：Music（音乐会）

---设置音乐场景的点击切换、存档及专属 BGM 规则
function XUiPanelSwitchableSceneAnim:SetMusicOptions(options)
    self._MusicOptions = options
    local proxy = self._Player:GetProxy()
    if proxy and proxy.SetMusicOptions then
        proxy:SetMusicOptions(options)
    end
end

--endregion

--endregion

return XUiPanelSwitchableSceneAnim
