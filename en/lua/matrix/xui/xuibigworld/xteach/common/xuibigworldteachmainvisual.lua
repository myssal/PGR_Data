---@class XUiBigWorldTeachMainVisual : XUiNode
---@field VisualImage UnityEngine.UI.RawImage
---@field VisualVideo UnityEngine.RectTransform
---@field VideoBtn XUiComponent.XUiButton
---@field ImagePlay UnityEngine.RectTransform
---@field Video XVideoPlayerUGUI
---@field _Control XBigWorldTeachControl
---@field Parent XUiBigWorldTeachMainContent
local XUiBigWorldTeachMainVisual = XClass(XUiNode, "XUiBigWorldTeachMainVisual")

function XUiBigWorldTeachMainVisual:OnStart()
    self._TeachContentId = 0
    self._IsVideo = false
    self._IsPlaying = false
    self._IsPaused = false
    self.Video.IsLooping = true

    self:_RegisterButtonClicks()
end

function XUiBigWorldTeachMainVisual:OnDisable()
    self:StopVideo()
    if self._IsVideo then
        self:_RefreshPlay(false)
    end
end

function XUiBigWorldTeachMainVisual:OnDestroy()
    self.Video.ActionEnded = nil
    self:StopVideo()
end

function XUiBigWorldTeachMainVisual:Refresh(teachContentId)
    self:StopVideo()
    self._TeachContentId = teachContentId
    self._IsVideo = self._Control:CheckTeachContentHasVideo(teachContentId)

    if self._IsVideo then
        self:_RefreshVideo()
    else
        local image = self._Control:GetTeachContentImageByTeachContentId(teachContentId)

        if string.IsNilOrEmpty(image) then
            self:_RefreshInvalidVisual()
        else
            self:_RefreshImage(image)
        end
    end
end

function XUiBigWorldTeachMainVisual:OnVideoBtnClick()
    if not self._IsVideo then
        return
    end

    if self._IsPlaying then
        self.Video:Pause()
        self._IsPaused = true
        self:_RefreshPlay(false)
    elseif self._IsPaused then
        self.Video:Resume()
        self._IsPaused = false
        self:_RefreshPlay(true)
    else
        self.Video:RePlay()
        self:_RefreshPlay(true)
    end
end

function XUiBigWorldTeachMainVisual:OnVideoFinish()
    if not self._IsVideo then
        return
    end

    self._IsPlaying = false
    self._IsPaused = false
    self:_RefreshPlay(false)
end

function XUiBigWorldTeachMainVisual:StopVideo()
    self._IsPlaying = false
    self._IsPaused = false
    if self.Video then
        self.Video:Stop()
    end
end

function XUiBigWorldTeachMainVisual:_RegisterButtonClicks()
    self.Video.ActionEnded = Handler(self, self.OnVideoFinish)
    self.VideoBtn:AddEventListener(handler(self, self.OnVideoBtnClick))
end

function XUiBigWorldTeachMainVisual:_RefreshImage(image)
    self:_ShowImagePanel(true)
    self.ImagePlay.gameObject:SetActiveEx(false)
    self.VisualImage:SetRawImage(image)
end

function XUiBigWorldTeachMainVisual:_RefreshVideo()
    local videoId = self._Control:GetTeachContentVideoIdByTeachContentId(self._TeachContentId)

    self:_ShowImagePanel(false)
    self.Video.gameObject:SetActiveEx(true)
    self.Video.VideoPlayerInst.player:Loop(true)
    self.Video:SetInfoByVideoId(videoId)
    self.Video:RePlay()
    self:_RefreshPlay(true)
end

function XUiBigWorldTeachMainVisual:_RefreshInvalidVisual()
    self.VisualImage.gameObject:SetActiveEx(false)
    self.VisualVideo.gameObject:SetActiveEx(false)
    XLog.Error("BigWorldHelpCourseDetail配置错误，Image和VideoId不能同时为空，Id：", self._TeachContentId)
end

function XUiBigWorldTeachMainVisual:_ShowImagePanel(isShow)
    self.VisualImage.gameObject:SetActiveEx(isShow)
    self.VisualVideo.gameObject:SetActiveEx(not isShow)
end

function XUiBigWorldTeachMainVisual:_RefreshPlay(isPlaying)
    self._IsPlaying = isPlaying
    self.ImagePlay.gameObject:SetActiveEx(not isPlaying)
end

return XUiBigWorldTeachMainVisual
