--- BW 消息中的音频通讯面板。
---@class XUiPanelMainLineBWPopupExploreSound: XUiNode
---@field protected _Control XMainLineBWControl
---@field Parent XUiMainLineBWPopupExplore
---@field UiTxtItemName UnityEngine.UI.Text
---@field UiSoundTxtDesc UnityEngine.UI.Text
---@field RImglItemIcon UnityEngine.RectTransform
---@field RImgItemNpc UnityEngine.UI.RawImage
---@field TxtTime UnityEngine.UI.Text
---@field Typewriter TextTypewriter
---@field private _AudioInfo XAudioManager.AudioInfo|nil 音频句柄，停播后释放
local XUiPanelMainLineBWPopupExploreSound = XClass(XUiNode, "XUiPanelMainLineBWPopupExploreSound")

--- 关闭或切换内容面板时释放音频与进度定时器。
function XUiPanelMainLineBWPopupExploreSound:OnDisable()
    self:StopAudioPlay()
end

--- 对齐新版通讯面板的图标、打字机和播放进度。
---@param contentCfg XTableBigWorldMainlineMessageContents
function XUiPanelMainLineBWPopupExploreSound:Refresh(contentCfg)
    self.UiTxtItemName.text = contentCfg.Name or ''
    self.UiSoundTxtDesc.text = contentCfg.Desc or ''
    local hasRoleIcon = not string.IsNilOrEmpty(contentCfg.RoleIcon)
    self.RImglItemIcon.gameObject:SetActiveEx(hasRoleIcon)
    if hasRoleIcon then
        self.RImgItemNpc:SetRawImage(contentCfg.RoleIcon)
    end
    local hasAudio = XTool.IsNumberValidEx(contentCfg.CueId)
    self.TxtTime.gameObject:SetActiveEx(hasAudio)
    if hasAudio then
        self:StartAudioPlay(contentCfg.CueId)
    else
        self:StopAudioPlay()
    end
    if self.Typewriter then
        self.Typewriter:Play()
    end
end

--- 停播操作可以在切换面板与音频结束时重复调用。
function XUiPanelMainLineBWPopupExploreSound:StopAudioPlay()
    XScheduleManagerPro.UnSchedule(XUiPanelMainLineBWPopupExploreSound._UpdateAudioProgressShow, self)
    if self._AudioInfo then
        self._AudioInfo:Stop()
        self._AudioInfo = nil
    end
end

--- 播放新音频前清理上一条内容的播放状态。
---@param cueId number 音频配置标识
function XUiPanelMainLineBWPopupExploreSound:StartAudioPlay(cueId)
    self:StopAudioPlay()
    self._AudioInfo = XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.SFX, cueId)
    self:_UpdateAudioProgressShow()
    XScheduleManagerPro.ScheduleForever(XUiPanelMainLineBWPopupExploreSound._UpdateAudioProgressShow, self, XScheduleManagerPro.SECOND)
end

--- 将播放剩余时间写入通讯面板，播放结束后释放定时器。
function XUiPanelMainLineBWPopupExploreSound:_UpdateAudioProgressShow()
    if not self._AudioInfo then
        self:StopAudioPlay()
        return
    end
    local curTime = self._AudioInfo.Playing and math.max(0, self._AudioInfo.Time) or self._AudioInfo.Duration
    local leftTime = math.max(0, (self._AudioInfo.Duration - curTime) / XScheduleManagerPro.SECOND)
    local timeText = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.HOUR_MINUTE_SECOND)
    self.TxtTime.text = timeText
    if not self._AudioInfo.Playing then
        self:StopAudioPlay()
    end
end

return XUiPanelMainLineBWPopupExploreSound
