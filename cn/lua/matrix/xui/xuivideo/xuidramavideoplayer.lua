local XUiDramaVideoPlayer = XLuaUiManager.Register(XLuaUi, "UiDramaVideoPlayer")
local XOperationType = CS.XInputManager.XOperationType
local XInputMapId = CS.XInputMapId
local XInputAction = CS.EnhancedInput.EInputActionKind
local PauseKey = CS.System.Convert.ToInt32(CS.XVideoOperationKey.Pause)
local StopKey = CS.System.Convert.ToInt32(CS.XVideoOperationKey.Stop)

local function TryCall(callback, ...)
    local ok, result = pcall(callback, ...)
    if not ok then
        XLog.Error("[UiDramaVideoPlayer] " .. tostring(result))
    end
    return ok, result
end

function XUiDramaVideoPlayer:OnAwake()
    self._destroyed = false
    self._closing = false
    self._actionsRegistered = false
    self.IsPause = false
    self.DisplayTime = 0
    self._ready = TryCall(self.InitializeView, self)
end

function XUiDramaVideoPlayer:InitializeView()
    if not self.VideoPlayerRoot or not self.ImgBack or not self.BtnAuto or not self.BtnSkip then
        error("新视频界面缺少播放器容器、背景或按钮绑定。")
    end
    self:InitializeButtons()
    self.DisplayTimeConfig = math.max(0, CS.XGame.ClientConfig:GetInt("UiVideoPlayerDisplayTime"))
    self._backgroundListener = CS.XUguiEventListener.Get(self.ImgBack.gameObject)
    self._backgroundListener.OnClick = handler(self, self.OnClickBackground)
    local player = XLuaVideoManager.LoadVideoPlayerUguiWithPrefab(self.VideoPlayerRoot)
    if XTool.UObjIsNil(player) then
        error("加载独立视频播放器失败。")
    end
    -- 先保存实例，后续初始化失败时也能由界面销毁流程回收。
    self.VideoPlayerUgui = player
    player.DestroyOnPlayEnd = false
    player.DestroyOnDisable = false
    player.DestroyOnStopWithoutLanguagePreparing = false
    player.RawImageInst.raycastTarget = false
    player.ActionEnded = handler(self, self.OnVideoEnded)
    player.ActionError = handler(self, self.OnVideoError)
    player.ActionDestroyed = handler(self, self.OnPlayerDestroyed)
end

function XUiDramaVideoPlayer:InitializeButtons()
    if XDataCenter.UiPcManager.IsPc() then
        if not self.BtnAutoPC or not self.BtnSkipPC then
            error("新视频界面缺少 PC 按钮绑定。")
        end
        self.BtnAuto.gameObject:SetActiveEx(false)
        self.BtnSkip.gameObject:SetActiveEx(false)
        self.BtnAuto = self.BtnAutoPC
        self.BtnSkip = self.BtnSkipPC
        self:SetButtonKey(self.BtnAuto, PauseKey)
        self:SetButtonKey(self.BtnSkip, StopKey)
    else
        if self.BtnAutoPC then self.BtnAutoPC.gameObject:SetActiveEx(false) end
        if self.BtnSkipPC then self.BtnSkipPC.gameObject:SetActiveEx(false) end
    end
    self.BtnAuto.CallBack = handler(self, self.OnClickPause)
    self.BtnSkip.CallBack = handler(self, self.OnClickSkip)
end

function XUiDramaVideoPlayer:SetButtonKey(button, key)
    -- 旧组件仅保留提示，不参与旧 Video 输入，避免与新 Action 重复响应。
    local tip = button:GetComponentInChildren(typeof(CS.XUiPc.XUiPcCustomKey), true)
    if XTool.UObjIsNil(tip) then return end
    tip.ShowOnly = true
    tip:SetKey(XInputMapId.Video, XInputMapId.System, key, XOperationType.Video)
end

function XUiDramaVideoPlayer:OnStart(data, closeCb, needAuto, needSkip, defaultHideButtons)
    self.CloseCb = closeCb
    self.VideoId = type(data) == "number" and data or nil
    self._needAuto = needAuto ~= false
    self._needSkip = needSkip ~= false
    if not self._ready or self._closing then
        self:RequestClose()
        return
    end
    self:SetButtonsVisible(not defaultHideButtons)
    if not TryCall(self.StartVideo, self, data) then
        self:RequestClose()
    end
end

function XUiDramaVideoPlayer:StartVideo(data)
    local player = self.VideoPlayerUgui
    if type(data) == "table" then
        if type(data.VideoUrl) ~= "string" or data.VideoUrl == "" then
            error("独立视频地址不能为空。")
        end
        player:SetVideoUrl(data.VideoUrl)
    else
        player:SetInfoByVideoId(data)
    end
    player:Play()
    if not self._closing then
        self.VideoLength = player:GetCurMovieLength()
    end
end

function XUiDramaVideoPlayer:OnEnable()
    if self._ready and not self._closing and not self._destroyed then
        if not TryCall(self.EnableInput, self) then
            self:RequestClose()
            return
        end
        XScheduleManagerPro.ScheduleForever(self.OnTimer, self, XScheduleManager.SECOND)
    end
end

function XUiDramaVideoPlayer:EnableInput()
    if self._actionsRegistered then return end
    self._actionsRegistered = true
    -- 窗口配置负责挂载 IMC_AVGVideo，这里只把动作接到实际按钮。
    self:RegisterInputAction(self.BtnAuto, XInputAction.IA_AVGVideoPause)
    self:RegisterInputAction(self.BtnSkip, XInputAction.IA_AVGVideoSkip)
end

function XUiDramaVideoPlayer:OnDisable()
    XScheduleManagerPro.UnSchedule(self.OnTimer, self)
    if not self._actionsRegistered then return end
    self._actionsRegistered = false
    TryCall(self.UnbindVideoAction, self, self.BtnAuto, XInputAction.IA_AVGVideoPause)
    TryCall(self.UnbindVideoAction, self, self.BtnSkip, XInputAction.IA_AVGVideoSkip)
end

function XUiDramaVideoPlayer:UnbindVideoAction(button, action)
    TryCall(self.UnregisterInputAction, self, button, action)
    -- 绑定中途失败时，基类可能尚未登记，仍需幂等清理桥接中的按钮。
    CS.XLuaInputButtonBridge.UnbindButtonAction(button.gameObject, action)
end

function XUiDramaVideoPlayer:SetButtonsVisible(visible)
    self.BtnAuto.gameObject:SetActiveEx(visible and self._needAuto)
    self.BtnSkip.gameObject:SetActiveEx(visible and self._needSkip)
end

function XUiDramaVideoPlayer:OnClickBackground()
    if not self._ready or self._closing or self._destroyed then return end
    self:SetButtonsVisible(true)
    self.DisplayTime = self.DisplayTimeConfig
end

function XUiDramaVideoPlayer:OnTimer()
    if self._closing or self._destroyed or self.DisplayTime <= 0 then return end
    self.DisplayTime = self.DisplayTime - 1
    if self.DisplayTime <= 0 then
        self:SetButtonsVisible(false)
    end
end

function XUiDramaVideoPlayer:OnClickPause()
    if self._closing or self._destroyed or not self._ready then return end
    if not self.BtnAuto.gameObject.activeInHierarchy then return end
    self.IsPause = not self.IsPause
    if self.IsPause then
        self.VideoPlayerUgui:Pause()
        self.BtnAuto.ButtonState = CS.UiButtonState.Select
    else
        self.VideoPlayerUgui:Resume()
        self.BtnAuto.ButtonState = CS.UiButtonState.Normal
    end
end

function XUiDramaVideoPlayer:OnClickSkip()
    if self._closing or self._destroyed or not self._ready then return end
    if not self.BtnSkip.gameObject.activeInHierarchy then return end
    if self.VideoId then
        TryCall(XLuaVideoManager.RecordVideoSkip, self.VideoId)
    end
    if self.VideoLength and self.VideoLength > 1000 then
        if TryCall(self.BeginSkipMask, self) then return end
        self._closing = false
    end
    self:RequestClose()
end

function XUiDramaVideoPlayer:BeginSkipMask()
    self._closing = true
    self._skipMaskOpened = true
    XMVCA.XBigWorldUI:Open("UiBigWorldBlackMaskLoading")
    XScheduleManagerPro.ScheduleOnce(self.OnSkipMaskComplete, self, XScheduleManager.SECOND)
end

function XUiDramaVideoPlayer:OnSkipMaskComplete()
    TryCall(self.ReleaseSkipMask, self)
    self._closing = false
    self:RequestClose()
end

function XUiDramaVideoPlayer:ReleaseSkipMask()
    if not self._skipMaskOpened then return end
    self._skipMaskOpened = false
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_BLACK_MASK_LOADING_CLOSE)
end

function XUiDramaVideoPlayer:OnVideoEnded()
    self:RequestClose()
end

function XUiDramaVideoPlayer:OnVideoError()
    XLog.Warning("UiDramaVideoPlayer 播放失败，关闭界面并恢复剧情。")
    self:RequestClose()
end

function XUiDramaVideoPlayer:OnPlayerDestroyed()
    self.VideoPlayerUgui = nil
    self:RequestClose()
end

function XUiDramaVideoPlayer:RequestClose()
    if self._closing or self._destroyed then return end
    self._closing = true
    -- 延后一帧关闭，避免同步播放失败打断窗口自身的初始化。
    XScheduleManagerPro.ScheduleNextFrame(self.CloseScheduled, self)
end

function XUiDramaVideoPlayer:CloseScheduled()
    if not self._destroyed then self:Close() end
end

function XUiDramaVideoPlayer:ReleasePlayer()
    local player = self.VideoPlayerUgui
    self.VideoPlayerUgui = nil
    if XTool.UObjIsNil(player) then return end
    player.ActionEnded = nil
    player.ActionError = nil
    player.ActionDestroyed = nil
    TryCall(player.Stop, player)
    TryCall(CS.UnityEngine.Object.Destroy, player.gameObject)
end

function XUiDramaVideoPlayer:OnDestroy()
    if self._destroyed then return end
    self._destroyed = true
    self._closing = true
    TryCall(self.OnDisable, self)
    TryCall(XScheduleManagerPro.UnScheduleAllByHandlerObject, self)
    TryCall(self.ReleaseSkipMask, self)
    if self.VideoId then TryCall(XLuaVideoManager.RecordVideoEnd, self.VideoId) end
    if self._backgroundListener then self._backgroundListener.OnClick = nil end
    self._backgroundListener = nil
    if self.BtnAuto then self.BtnAuto.CallBack = nil end
    if self.BtnSkip then self.BtnSkip.CallBack = nil end
    TryCall(self.ReleasePlayer, self)
    local callback = self.CloseCb
    self.CloseCb = nil
    if callback then TryCall(callback) end
end
