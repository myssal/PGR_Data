---@class XUiMainLineBWTimelinePlayer
---@field private _Target UnityEngine.Transform
---@field private _IsProgress boolean
---@field private _Components UnityEngine.Playables.PlayableDirector[]
---@field private _DirectorsByClip table<string, UnityEngine.Playables.PlayableDirector>
---@field private _CurrentDirector UnityEngine.Playables.PlayableDirector|nil
---@field private _IsSinglePlay boolean
local XUiMainLineBWTimelinePlayer = XClass(nil, "XUiMainLineBWTimelinePlayer")

local WrapMode = CS.UnityEngine.Playables.DirectorWrapMode
local DirectorType = typeof(CS.UnityEngine.Playables.PlayableDirector)

---@param target UnityEngine.Transform
---@param isProgress boolean
function XUiMainLineBWTimelinePlayer:Ctor(target, isProgress)
    self._Target = target
    self._IsProgress = isProgress
    self._Components = {}
    self._DirectorsByClip = {}
    self._IsSinglePlay = false
end

---@return UnityEngine.Playables.PlayableDirector[]
function XUiMainLineBWTimelinePlayer:GetComponents()
    return self._Components
end

---只登记未静音轨道绑定的输出。同组多段片可共用输出，组间不允许。
---@param director UnityEngine.Playables.PlayableDirector
---@return table<number, boolean> outputIds 以 GameObject 为单位检测跨组件输出冲突
function XUiMainLineBWTimelinePlayer.GetOutputIds(director)
    local outputIds = {}
    local asset = director.playableAsset
    if XTool.UObjIsNil(asset) or not asset.outputTrackCount then
        return outputIds
    end
    for index = 0, asset.outputTrackCount - 1 do
        local track = asset:GetOutputTrack(index)
        if not track.mutedInHierarchy then
            local binding = director:GetGenericBinding(track)
            if not XTool.UObjIsNil(binding) then
                local output = binding
                local bindingType = binding:GetType()
                if typeof(CS.UnityEngine.Component):IsAssignableFrom(bindingType) then
                    output = binding.gameObject
                end
                outputIds[output:GetInstanceID()] = true
            end
        end
    end
    return outputIds
end

---检查播放器资源，以及需要由脚本明确启动的 Director。
---@param director UnityEngine.Playables.PlayableDirector
---@return string|nil
local function GetDirectorError(director)
    if XTool.UObjIsNil(director.playableAsset) or not (director.duration > 0 and director.duration < math.huge) then
        return "PlayableDirector 缺少有效的 Timeline 资产：" .. director.gameObject.name
    end
    if not director.gameObject.activeInHierarchy then
        return "PlayableDirector 节点必须处于激活状态：" .. director.gameObject.name
    end
    if director.playOnAwake then
        return "PlayableDirector 必须关闭 Play On Awake：" .. director.gameObject.name
    end
end

---Progress 绑定唯一的默认 Director；事件必须在目标组内定位到具体的 Director。
---@param rules XTableBigWorldMainlineAnimationRule[]
---@return string|nil
function XUiMainLineBWTimelinePlayer:Validate(rules)
    if self._IsProgress then
        local directors = self._Target:GetComponentsInChildren(DirectorType)
        if directors.Length ~= 1 then
            return "Progress 目标必须绑定且仅绑定一个 PlayableDirector"
        end
        local director = directors[0]
        self._Components[1] = director
        return GetDirectorError(director)
    end

    local seenComponents = {}
    for _, rule in ipairs(rules) do
        local clip = rule.AnimationName
        if not self._DirectorsByClip[clip] then
            local clipTransform = self._Target
            if clip ~= "." then
                clipTransform = self._Target:Find(clip)
            end
            if XTool.UObjIsNil(clipTransform) then
                return string.format("规则 %s 的 Timeline 路径 %s 不存在", rule.Id, clip)
            end
            local directors = clipTransform:GetComponents(DirectorType)
            if directors.Length ~= 1 then
                return string.format("规则 %s 的 Timeline 节点 %s 必须有且仅有一个 PlayableDirector", rule.Id, clip)
            end
            local director = directors[0]
            local validationError = GetDirectorError(director)
            if validationError then
                return string.format("规则 %s：%s", rule.Id, validationError)
            end
            self._DirectorsByClip[clip] = director
            local instanceId = director:GetInstanceID()
            if not seenComponents[instanceId] then
                seenComponents[instanceId] = true
                self._Components[#self._Components + 1] = director
            end
        end
    end
end

---切片时停止上一个 Director 的图，避免它继续写输出。不要在停止时采样旧片。
function XUiMainLineBWTimelinePlayer:Stop()
    local previous = self._CurrentDirector
    self._CurrentDirector = nil
    if not XTool.UObjIsNil(previous) then
        if self._IsSinglePlay then
            previous.transform:StopTimelineAnimation(true, false)
        else
            previous:Stop()
        end
    end
    self._IsSinglePlay = false
end

---@param progress number
function XUiMainLineBWTimelinePlayer:SetProgress(progress)
    local director = self._Components[1]
    director:Pause()
    if director.extrapolationMode ~= WrapMode.Hold then
        director.extrapolationMode = WrapMode.Hold
    end
    director.time = director.duration * progress
    director:Evaluate()
end

---@param animationName string Director 在目标组内的路径
---@param onComplete fun()|nil 自然播完才通知规则层
function XUiMainLineBWTimelinePlayer:PlayOnce(animationName, onComplete)
    self:Stop()
    local director = self._DirectorsByClip[animationName]
    self._CurrentDirector = director
    self._IsSinglePlay = true
    director.extrapolationMode = WrapMode.Hold
    director.transform:PlayTimelineAnimation(function(isFinished)
        if isFinished and onComplete then
            onComplete()
        end
    end, nil, WrapMode.Hold)
end

---@param animationName string
function XUiMainLineBWTimelinePlayer:PlayLoop(animationName)
    self:Stop()
    local director = self._DirectorsByClip[animationName]
    self._CurrentDirector = director
    director.extrapolationMode = WrapMode.Loop
    director.time = 0
    director:Play()
    director:Evaluate()
end

---@param animationName string
function XUiMainLineBWTimelinePlayer:ShowLastFrame(animationName)
    self:Stop()
    local director = self._DirectorsByClip[animationName]
    self._CurrentDirector = director
    director.extrapolationMode = WrapMode.Hold
    director.time = director.duration
    director:Evaluate()
end

return XUiMainLineBWTimelinePlayer
