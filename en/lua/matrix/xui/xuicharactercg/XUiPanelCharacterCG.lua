---@class XUiPanelCharacterCG : XUiNode
---@field _IsPlayPerform boolean 是否播放CG结束/打断表现
---@field _IsReplaying boolean CG是否正在重新播放
local XUiPanelCharacterCG = XClass(XUiNode, "XUiPanelCharacterCG")
local STOP_CLEANUP_INTERVAL = 50

function XUiPanelCharacterCG:OnStart()
end

function XUiPanelCharacterCG:InitLoadVideoPlayerPrefab()
    if not XTool.UObjIsNil(self.VideoPlayer) then
        return
    end 

    self.VideoPlayer = XLuaVideoManager.LoadVideoPlayerUguiWithPrefab(self.VideoPlayerRoot)
    -- 目前CG的制作规格
    if not XTool.UObjIsNil(self.VideoPlayer) then
        self.VideoPlayer.AspectRatioFitterInst.aspectRatio = 2796 / 1290
        self.VideoPlayer.DestroyOnPlayEnd = true
        self.VideoPlayerRawImg = self.VideoPlayer:GetComponent(typeof(CS.UnityEngine.UI.RawImage))
        self.VideoPlayerRawImg.enabled = false


        self.VideoPlayer.DestroyOnStopWithoutLanguagePreparing = self._IsDestroyOnStopWithoutLanguagePreparing or false
    end

    -- 同步初始化前添加的回调
    self:_SyncAllVideoDestroyCallBack()
end

function XUiPanelCharacterCG:OnEnable()
    self:InitLoadVideoPlayerPrefab()

    if not self:IsCGPlaying() then
        self:HideCGMask()
    end
    -- 异形屏适配 延迟执行
    -- 查找顺序：parent 直下子级（常规：parent 为 UI 根，SafeAreaContentPane 为根直下节点）
    -- → 祖先链兜底（主界面：parent 为 SkinNode 中间节点且 PanelVideo 挂在 SafeAreaContentPane 之下，子级查找必失败）
    local safeAreaContentPane = self.Parent.Transform:Find("SafeAreaContentPane")
    if XTool.UObjIsNil(safeAreaContentPane) then
        local tr = self.Transform.parent
        while tr do
            if tr.name == "SafeAreaContentPane" then
                safeAreaContentPane = tr
                break
            end
            tr = tr.parent
        end
    end
    if XTool.UObjIsNil(safeAreaContentPane) then
        XLog.Error("找不到SafeAreaContentPane节点 无法进行异形屏适配")
    else
        XScheduleManager.ScheduleOnce(function()
            if XTool.UObjIsNil(safeAreaContentPane) then
                return
            end
            local offsetMax = safeAreaContentPane.offsetMax
            local offsetMin = safeAreaContentPane.offsetMin
            self.PanelVideo.offsetMax = Vector2(-offsetMax.x, -offsetMax.y)
            self.PanelVideo.offsetMin = Vector2(-offsetMin.x, -offsetMin.y)
        end, 1)
    end
    if self.Effect then
        self.Effect.gameObject:SetActiveEx(false)
    end
end

function XUiPanelCharacterCG:OnDisable()
    self:_CancelStopCleanup()
    self._PendingVideoId = nil
    self._IsStoppingWithPerform = false
    self._IsPlayPerform = false
    self._IsReplaying = false
    self:CloseClickMask()
end

---C# 视频播放器状态：PLAYING（由 XUiMain:OnNotify 直调转交；C# 事件只桥接给 XLuaUi 根，面板自身收不到）
---@param argUguiVideo XVideoPlayerUGUI|nil
function XUiPanelCharacterCG:OnVideoPlay(argUguiVideo)
    local curUguiVideo = self:GetVideoPlayer()
    if not XTool.UObjIsNil(argUguiVideo) and not XTool.UObjIsNil(curUguiVideo) and curUguiVideo.gameObject ~= argUguiVideo.gameObject then
        return
    end
    if not self:IsLanguagePreparing() then
        self:OnCGPlay()
    end
end

---C# 视频播放器状态：PLAYEND（由 XUiMain:OnNotify 转交）
---@param argUguiVideo XVideoPlayerUGUI|nil
function XUiPanelCharacterCG:OnVideoStop(argUguiVideo)
    local curUguiVideo = self:GetVideoPlayer()
    if not XTool.UObjIsNil(argUguiVideo) and not XTool.UObjIsNil(curUguiVideo) and curUguiVideo.gameObject ~= argUguiVideo.gameObject then
        return
    end
    self:OnCGStop()
end

function XUiPanelCharacterCG:OnDestroy()
    self:_CancelStopCleanup()
    self._PendingVideoId = nil
    self:RemoveEffectTimer()
    self:RemoveReplayTimer()
    self:CloseClickMask()
end

function XUiPanelCharacterCG:SetDestroyOnStopWithoutLanguagePreparing(isDestroyOnStopWithoutLanguagePreparing)
    self._IsDestroyOnStopWithoutLanguagePreparing = isDestroyOnStopWithoutLanguagePreparing

    if self.VideoPlayer then
        self.VideoPlayer.DestroyOnStopWithoutLanguagePreparing = isDestroyOnStopWithoutLanguagePreparing
    end
end

--region Event

function XUiPanelCharacterCG:OnCGPlay()
    -- 停止流程中（含 280ms 特效窗口）视频才起播：画面已隐藏，不能重新显示，也不能提前放开停止遮罩
    if self._IsStoppingWithPerform or self._StopCleanupTimer then
        return
    end
    -- 等VideoPlay资源准备完毕 准备播放后才显示RawImage 否则界面上会有一瞬间显示灰色
    self.VideoPlayerRawImg.enabled = true
    self:CloseClickMask()
end

function XUiPanelCharacterCG:OnCGStop()
    if self._IsPlayPerform then
        self:PlayStopPerform()
    elseif not self._IsReplaying then
        self:HideCGMask()
    end
    -- CG 播完/被停：通知皮肤层收尾（全屏动作态不能等行 Duration，见 RoleAction:OnCgFinished）。
    -- 只在宿主是 SkinNode（带 RoleAction 系统）时生效；交流/其他界面的 CG 面板无该系统，这里是 no-op，且整段兜住异常，不影响 CG 自身收尾。
    local node = self.Parent
    if node and node.GetSystem then
        local ok, roleAction = pcall(node.GetSystem, node, "RoleAction")
        if ok and roleAction and roleAction.OnCgFinished then
            pcall(roleAction.OnCgFinished, roleAction)
        end
    end
end

--endregion

function XUiPanelCharacterCG:PlayCG(id)
    if not XTool.IsNumberValid(id) then
        return
    end

    if self._StopCleanupTimer or self._IsStoppingWithPerform then
        self._PendingVideoId = id
        return
    end
    self._PendingVideoId = nil
    self:InitLoadVideoPlayerPrefab()
    self:Open()
    self:_RestoreStopSubtitle()
    self.VideoPlayer:SetInfoByVideoId(id)
    self.VideoPlayerRawImg.enabled = false
    self.VideoPlayer:Prepare()

    self:ShowCGMask() -- 加载CG资源需要一点时间 先打开黑色模板挡住场景

    self._IsPlayPerform = true
    self.LastPlayId = id
end

function XUiPanelCharacterCG:HideCG()
    self._IsPlayPerform = false
    self:StopCG()
end

function XUiPanelCharacterCG:_CancelStopCleanup()
    if self._StopCleanupTimer then
        XScheduleManager.UnSchedule(self._StopCleanupTimer)
        self._StopCleanupTimer = nil
    end
end

function XUiPanelCharacterCG:_HideVideoPresentation()
    if not XTool.UObjIsNil(self.VideoPlayerRawImg) then
        self.VideoPlayerRawImg.enabled = false
    end
    if not XTool.UObjIsNil(self.VideoPlayer) and not XTool.UObjIsNil(self.VideoPlayer.SubtitlesText) then
        local subtitle = self.VideoPlayer.SubtitlesText.gameObject
        if self._StopSubtitleWasActive == nil then
            self._StopSubtitleWasActive = subtitle.activeSelf
        end
        subtitle:SetActiveEx(false)
    end
end

function XUiPanelCharacterCG:_RestoreStopSubtitle()
    if self._StopSubtitleWasActive ~= nil and not XTool.UObjIsNil(self.VideoPlayer)
            and not XTool.UObjIsNil(self.VideoPlayer.SubtitlesText) then
        self.VideoPlayer.SubtitlesText.gameObject:SetActiveEx(self._StopSubtitleWasActive)
        self._StopSubtitleWasActive = nil
    end
end

function XUiPanelCharacterCG:_CloseAfterVideoStop()
    self:_CancelStopCleanup()
    local status = self:GetStatus()
    if not status or status == CS.CriWare.CriMana.Player.Status.Stop
            or status == CS.CriWare.CriMana.Player.Status.PlayEnd
            or status == CS.CriWare.CriMana.Player.Status.Error then
        local pendingVideoId = self._PendingVideoId
        self._PendingVideoId = nil
        self:Close()
        if pendingVideoId then
            self:PlayCG(pendingVideoId)
        end
        return
    end
    self._StopCleanupTimer = XScheduleManager.ScheduleOnce(function()
        self._StopCleanupTimer = nil
        self:_CloseAfterVideoStop()
    end, STOP_CLEANUP_INTERVAL)
end

function XUiPanelCharacterCG:_StopVideoPlayer()
    local status = self:GetStatus()
    if status and status ~= CS.CriWare.CriMana.Player.Status.Stop
            and status ~= CS.CriWare.CriMana.Player.Status.StopProcessing
            and status ~= CS.CriWare.CriMana.Player.Status.PlayEnd
            and status ~= CS.CriWare.CriMana.Player.Status.Error then
        self.VideoPlayer:Stop()
    end
end

---@param isPerform boolean 是否播放CG停止特效
function XUiPanelCharacterCG:StopCG(isPerform, callBack)
    self:RemoveReplayTimer()
    self:CloseClickMask()
    self._PendingVideoId = nil
    self:_CancelStopCleanup()
    if self._IsStoppingWithPerform then
        self:RemoveEffectTimer()
        self._IsStoppingWithPerform = false
    end
    self:_HideVideoPresentation()

    if isPerform then
        self._IsStoppingWithPerform = true
        if self:PlayStopPerform(callBack) then
            return
        end
        self._IsStoppingWithPerform = false
    end

    self:_StopVideoPlayer()

    self:HideCGMask()
    self:_CloseAfterVideoStop()

    if callBack then
        callBack()
    end
end

---@return boolean 是否成功执行带过渡动画的关闭逻辑
function XUiPanelCharacterCG:PlayStopPerform(callBack)
    if not self.Effect then
        XLog.Error("Effect节点不存在")
        return false
    end
    if self:IsCGPlaying() then
        self.VideoPlayer:Pause()
    else
        -- 素材还在 Prep/WaitPrep/Ready：没有可保住的画面，且不立刻停会在特效窗口内起播，直接停机
        self:_StopVideoPlayer()
    end

    self:RemoveEffectTimer()

    self._IsPlayPerform = false
    self.Effect.gameObject:SetActiveEx(false)
    self.Effect.gameObject:SetActiveEx(true)
    self:OpenClickMask() -- 播过场表现时屏蔽点击
    self._EffectTimer = XScheduleManager.ScheduleOnce(function()
        self._EffectTimer = nil
        self._IsStoppingWithPerform = false
        self:_StopVideoPlayer()
        self:HideCGMask()
        self:CloseClickMask()
        self._IsPlayPerform = false
        self:_CloseAfterVideoStop()
        if callBack then
            callBack()
        end
    end, 280)
    
    return true
end

function XUiPanelCharacterCG:IsCGShow()
    if XTool.UObjIsNil(self.VideoPlayer) then
        return false
    end

    return self.PanelVideo.gameObject.activeSelf
end

---当CG正在播放时返回True
---@return boolean
function XUiPanelCharacterCG:IsCGPlaying()
    if XTool.UObjIsNil(self.VideoPlayer) then
        return false
    end

    return self:IsCGShow() and self.VideoPlayer and self.VideoPlayer:IsPlaying()
end

---当CG正在加载或者播放时返回True
function XUiPanelCharacterCG:IsCGExist()
    local status = self:GetStatus()
    return self:IsCGShow() and (status ~= CS.CriWare.CriMana.Player.Status.Dechead and
            status ~= CS.CriWare.CriMana.Player.Status.Stop and
            status ~= CS.CriWare.CriMana.Player.Status.Error and
            status ~= CS.CriWare.CriMana.Player.Status.PlayEnd
        )
end

function XUiPanelCharacterCG:IsCGPause()
    return self:IsCGShow() and self.VideoPlayer:IsPaused()
end

function XUiPanelCharacterCG:ChangeCGState(pause)
    if self:IsCGPlaying() then
        if pause then
            if not self:IsCGPause() then
                self.VideoPlayer:Pause()
            end

        else
            if self:IsCGPause() then
                self.VideoPlayer:Resume()
            end
        end
    end
end

function XUiPanelCharacterCG:ReplayCG()
    if not XTool.IsNumberValid(self.LastPlayId) then
        return
    end

    if self._StopCleanupTimer or self._IsStoppingWithPerform then
        self._PendingVideoId = self.LastPlayId
        return
    end

    if not self:IsCGShow() then
        self:PlayCG(self.LastPlayId)
        return
    end

    self._IsPlayPerform = false
    self._IsReplaying = true
    self:ShowCGMask()
    
    self.VideoPlayer.ActionStopped = handler(self, self._OnActionStopped)
    
    self.VideoPlayer:RePlay()
    self._IsPlayPerform = true
end

function XUiPanelCharacterCG:_OnActionStopped()
    local status = self:GetStatus()
    if status == CS.CriWare.CriMana.Player.Status.Stop then
        self:OpenClickMask(1000) -- CG加载时屏蔽点击
        self._IsReplaying = false
    end

    self.VideoPlayer.ActionStopped = nil
end

function XUiPanelCharacterCG:RemoveEffectTimer()
    if self._EffectTimer then
        XScheduleManager.UnSchedule(self._EffectTimer)
        self._EffectTimer = nil
    end
end

function XUiPanelCharacterCG:RemoveReplayTimer()
    if self._ReplayTimer then
        XScheduleManager.UnSchedule(self._ReplayTimer)
        self._ReplayTimer = nil
    end
end

function XUiPanelCharacterCG:RemoveMaskTimer()
    if self._MaskTimer then
        XScheduleManager.UnSchedule(self._MaskTimer)
        self._MaskTimer = nil
    end
end

---在视频加载和播过场表现时屏蔽点击
---@param time number 加个保底 避免视频因为未知原因未播放时 屏蔽点击一直存在
function XUiPanelCharacterCG:OpenClickMask(time)
    XLuaUiManager.SetMask(true, "UiPanelCharacterCG")
    self:RemoveMaskTimer()
    if XTool.IsNumberValid(time) then
        self._MaskTimer = XScheduleManager.ScheduleOnce(function()
            self:CloseClickMask()
        end, time)
    end
end

function XUiPanelCharacterCG:CloseClickMask()
    self:RemoveMaskTimer()
    if XLuaUiManager.IsMaskShow("UiPanelCharacterCG") then
        XLuaUiManager.SetMask(false, "UiPanelCharacterCG")
    end
end

function XUiPanelCharacterCG:ShowCGMask()
    if self.CGMask then
        self.CGMask.gameObject:SetActiveEx(true)
    end
end

function XUiPanelCharacterCG:HideCGMask()
    if self.CGMask then
        self.CGMask.gameObject:SetActiveEx(false)
    end
end

function XUiPanelCharacterCG:GetStatus()
    if XTool.UObjIsNil(self.VideoPlayer) then
        return
    end

    return self.VideoPlayer.VideoPlayerInst.player.status
end

---播放器是否处于语言资源准备中（合法空态：未起播/播放器已销毁 → 视为未准备，事件链可继续）
---@return boolean
function XUiPanelCharacterCG:IsLanguagePreparing()
    if XTool.UObjIsNil(self.VideoPlayer) then
        return false
    end
    return self.VideoPlayer.IsLanguagePreparing
end

function XUiPanelCharacterCG:GetVideoPlayer()
    return self.VideoPlayer
end

function XUiPanelCharacterCG:SetSubtitlesEnable(enable)
    if self.VideoPlayer and not XTool.UObjIsNil(self.VideoPlayer.SubtitlesText) then
        self.VideoPlayer.SubtitlesText.gameObject:SetActiveEx(enable)
    end
end

function XUiPanelCharacterCG:AddVideoDestroyCallBack(cb)
    if self.PreActionDestroyedList == nil then
        self.PreActionDestroyedList = { cb }
    else
        -- 注意去重
        if table.contains(self.PreActionDestroyedList, cb) then
            return
        end

        table.insert(self.PreActionDestroyedList, cb)
    end

    self:_SyncVideoDestroyCallBack(cb, true)
end

function XUiPanelCharacterCG:RemoveVideoDestroyCallBack(cb)
    if not XTool.IsTableEmpty(self.PreActionDestroyedList) then
        local isin, index = table.contains(self.PreActionDestroyedList, cb)

        if isin then
            table.remove(self.PreActionDestroyedList, index)
        end
    end

    self:_SyncVideoDestroyCallBack(cb, false)
end

---同步全部，注意该方法仅用于videoplayer初始化时，后续不能全量同步
function XUiPanelCharacterCG:_SyncAllVideoDestroyCallBack()
    if XTool.IsTableEmpty(self.PreActionDestroyedList) then
        return
    end

    if self.VideoPlayer then
        for i, cb in pairs(self.PreActionDestroyedList) do
            if self.VideoPlayer.ActionDestroyed then
                self.VideoPlayer.ActionDestroyed = self.VideoPlayer.ActionDestroyed + cb
            else
                self.VideoPlayer.ActionDestroyed = cb
            end
        end

    end
end

---增量同步，适用于任何时期，但需要注意不要叠加（主要是不要和全量同步叠加）
function XUiPanelCharacterCG:_SyncVideoDestroyCallBack(cb, isAdd)
    if self.VideoPlayer then
        if isAdd then
            if self.VideoPlayer.ActionDestroyed then
                self.VideoPlayer.ActionDestroyed = self.VideoPlayer.ActionDestroyed + cb
            else
                self.VideoPlayer.ActionDestroyed = cb
            end
        else
            if self.VideoPlayer.ActionDestroyed then
                self.VideoPlayer.ActionDestroyed = self.VideoPlayer.ActionDestroyed - cb
            end
        end
    end
end

return XUiPanelCharacterCG
