-- 登录动态漫配置：只负责读取 ClientConfig，并把空字符串 / null / 0 归一为 nil。
-- 选择规则：开屏/循环 VideoId 优先；视频未配时统一使用 UiLoginSpineAnimPath。
-- UiLoginSpineAnimPath 是包含开屏与循环两段动画的共享 Spine prefab，不拆开屏/循环 Spine 路径。
-- 视频按 VideoConfig Id 播放（SetInfoByVideoId），引擎内部解析 bundle 并自动设置 aspectRatio。
---@class XLoginAnimationConfig
local XLoginAnimationConfig = XClass(nil, "XLoginAnimationConfig")

XLoginAnimationConfig.ResourceType = {
    None = 0,
    Spine = 1,
    Video = 2,
}

local ConfigKey = {
    SpinePath = "UiLoginSpineAnimPath",
    StartVideoId = "UiLoginStartVideoId",
    LoopVideoId = "UiLoginLoopVideoId",
    SpineStartAnim = "UiLoginSpineStartAnim",
    SpineLoopAnim = "UiLoginSpineLoopAnim",
    StartTransitionTime = "UiLoginStartTransitionTime",
    LoopStartTime = "UiLoginLoopStartTime",
    BgmCueId = "UiLoginBgmCueId",
}

local function ReadConfigString(configKey)
    if not CS.XGame.ClientConfig:TryGetString(configKey, false) then
        return nil
    end

    local value = CS.XGame.ClientConfig:GetString(configKey)
    if value == nil or value == "" or value == "null" then
        return nil
    end
    return value
end

-- 读取 int 配置，0 / 不存在归一为 nil，避免把 0 当合法 VideoId 传入 SetInfoByVideoId。
local function ReadConfigInt(configKey)
    if not CS.XGame.ClientConfig:TryGetInt(configKey, false) then
        return nil
    end

    local value = CS.XGame.ClientConfig:GetInt(configKey)
    if value == nil or value <= 0 then
        return nil
    end
    return value
end

-- 读取 float 配置（时间秒，可小数），0 / 不存在归一为 nil。
-- 用于登录动态漫时间轴：StartTransitionTime / LoopStartTime（基准开屏开始 t=0）。
local function ReadConfigFloat(configKey)
    if not CS.XGame.ClientConfig:TryGetFloat(configKey) then
        return nil
    end

    local value = CS.XGame.ClientConfig:GetFloat(configKey)
    if value == nil or value <= 0 then
        return nil
    end
    return value
end

---@param videoId number|nil
---@param spinePath string|nil
---@return table
function XLoginAnimationConfig.SelectResource(videoId, spinePath)
    if videoId then
        return {
            Type = XLoginAnimationConfig.ResourceType.Video,
            VideoId = videoId,
            Path = nil,
        }
    end

    if spinePath then
        return {
            Type = XLoginAnimationConfig.ResourceType.Spine,
            VideoId = nil,
            Path = spinePath,
        }
    end

    return {
        Type = XLoginAnimationConfig.ResourceType.None,
        VideoId = nil,
        Path = nil,
    }
end

function XLoginAnimationConfig:Ctor()
    local spinePath = ReadConfigString(ConfigKey.SpinePath)

    self.StartResource = XLoginAnimationConfig.SelectResource(
        ReadConfigInt(ConfigKey.StartVideoId),
        spinePath
    )
    self.LoopResource = XLoginAnimationConfig.SelectResource(
        ReadConfigInt(ConfigKey.LoopVideoId),
        spinePath
    )
    self.StartTransitionTime = ReadConfigFloat(ConfigKey.StartTransitionTime)
    self.LoopStartTime = ReadConfigFloat(ConfigKey.LoopStartTime)
    self.StartAnimationName = ReadConfigString(ConfigKey.SpineStartAnim)
    self.LoopAnimationName = ReadConfigString(ConfigKey.SpineLoopAnim)
    -- 登录 BGM 曲目（0=不播）：B 段起播时从曲目头播放，不依赖 XPlayMusic 是否已起播
    self.BgmCueId = ReadConfigInt(ConfigKey.BgmCueId) or 0
end

---@return boolean
function XLoginAnimationConfig:HasStartResource()
    return self.StartResource.Type ~= XLoginAnimationConfig.ResourceType.None
end

---@return boolean
function XLoginAnimationConfig:HasLoopResource()
    return self.LoopResource.Type ~= XLoginAnimationConfig.ResourceType.None
end

---@return string
function XLoginAnimationConfig:Describe()
    return string.format(
        "startType=%s startVideoId=%s startPath=%s loopType=%s loopVideoId=%s loopPath=%s startTransitionTime=%s loopStartTime=%s startAnim=%s loopAnim=%s bgmCueId=%s",
        tostring(self.StartResource.Type),
        tostring(self.StartResource.VideoId),
        tostring(self.StartResource.Path),
        tostring(self.LoopResource.Type),
        tostring(self.LoopResource.VideoId),
        tostring(self.LoopResource.Path),
        tostring(self.StartTransitionTime),
        tostring(self.LoopStartTime),
        tostring(self.StartAnimationName),
        tostring(self.LoopAnimationName),
        tostring(self.BgmCueId)
    )
end

return XLoginAnimationConfig
