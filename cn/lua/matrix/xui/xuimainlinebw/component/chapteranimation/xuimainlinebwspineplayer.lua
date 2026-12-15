---@class XUiMainLineBWSpinePlayer
---@field private _Components CS.Spine.Unity.ISkeletonAnimation[]
---@field private _ProgressAnimationNames string[] 各骨架在 Prefab 绑定的默认动画
---@field private _CompletionTimer number|nil
---@field private _IsProgress boolean
local XUiMainLineBWSpinePlayer = XClass(nil, "XUiMainLineBWSpinePlayer")

local TrackIndex = 0

---收集同组骨架。未改动任何动画轨道，待整章校验通过后才取得播放控制权。
---@param target UnityEngine.Transform
---@param isProgress boolean
function XUiMainLineBWSpinePlayer:Ctor(target, isProgress)
    self._Components = {}
    self._ProgressAnimationNames = {}
    self._IsProgress = isProgress
    local types = { typeof(CS.Spine.Unity.SkeletonGraphic), typeof(CS.Spine.Unity.SkeletonAnimation) }
    for _, componentType in ipairs(types) do
        local components = target:GetComponentsInChildren(componentType)
        for i = 0, components.Length - 1 do
            self._Components[#self._Components + 1] = components[i]
        end
    end
end

---返回组内实际受驱动的组件。
---@return CS.Spine.Unity.ISkeletonAnimation[]
function XUiMainLineBWSpinePlayer:GetComponents()
    return self._Components
end

---所有组内骨架必须有默认轨道，或拥有所有要播放的片。
---@param rules XTableBigWorldMainlineAnimationRule[]
---@return string|nil
function XUiMainLineBWSpinePlayer:Validate(rules)
    if #self._Components == 0 then
        return "目标下没有可用的 Spine 组件"
    end
    for index, skeleton in ipairs(self._Components) do
        skeleton:Initialize(false)
        if not skeleton.AnimationState or not skeleton.Skeleton then
            return "Spine 未绑定有效的骨架：" .. skeleton.gameObject.name
        end
        if self._IsProgress then
            local entry = skeleton.AnimationState:GetTrack(TrackIndex)
            if not entry then
                return "Progress 目标缺少默认轨道：" .. skeleton.gameObject.name
            end
            self._ProgressAnimationNames[index] = entry.Animation.Name
        else
            for _, rule in ipairs(rules) do
                if not skeleton.Skeleton.Data:FindAnimation(rule.AnimationName) then
                    return string.format("规则 %s 的动画 %s 在骨架 %s 中不存在", rule.Id, rule.AnimationName, skeleton.gameObject.name)
                end
            end
        end
    end
end

---重新启用时恢复默认动画。启用 Clear State On Disable 的 Prefab 会清空轨道。
function XUiMainLineBWSpinePlayer:PrepareProgress()
    for index, skeleton in ipairs(self._Components) do
        local state = skeleton.AnimationState
        local entry = state:GetTrack(TrackIndex)
        local animationName = self._ProgressAnimationNames[index]
        if not entry or entry.Animation.Name ~= animationName then
            entry = state:SetAnimation(TrackIndex, animationName, false)
            entry.MixDuration = 0
        end
        -- 循环轨道在整段时长处会回到首帧，取帧模式必须保留 100% 的末帧。
        entry.Loop = false
        entry.TimeScale = 0
    end
end

---暂停默认轨道，用地图进度取帧。
---@param progress number
function XUiMainLineBWSpinePlayer:SetProgress(progress)
    for _, skeleton in ipairs(self._Components) do
        local entry = skeleton.AnimationState:GetTrack(TrackIndex)
        entry.TrackTime = entry.Animation.Duration * progress
    end
end

---取消本播放器等待的完成事件，不能唤起 Idle 接续。
function XUiMainLineBWSpinePlayer:_CancelCompletion()
    if self._CompletionTimer then
        XScheduleManager.UnSchedule(self._CompletionTimer)
        self._CompletionTimer = nil
    end
end

---同组骨架都自然到达片尾，才触发一次完成回调。
---@param entries Spine.TrackEntry[]
---@param onComplete fun()
function XUiMainLineBWSpinePlayer:_WaitForCompletion(entries, onComplete)
    self._CompletionTimer = XScheduleManager.ScheduleForever(function()
        local isComplete = true
        for index, skeleton in ipairs(self._Components) do
            if XTool.UObjIsNil(skeleton) or skeleton.AnimationState:GetTrack(TrackIndex) ~= entries[index] then
                self:_CancelCompletion()
                return
            end
            isComplete = isComplete and entries[index].IsComplete
        end
        if isComplete then
            self:_CancelCompletion()
            onComplete()
        end
    end, 0)
end

---从头播放片。采样末帧用于程序定位时恢复画面，不建立任何完成监听。
---@param animationName string
---@param isLoop boolean
---@param isLastFrame boolean
---@param onComplete fun()|nil
function XUiMainLineBWSpinePlayer:_Play(animationName, isLoop, isLastFrame, onComplete)
    self:_CancelCompletion()
    local entries = onComplete and {} or nil
    for index, skeleton in ipairs(self._Components) do
        local entry = skeleton.AnimationState:SetAnimation(TrackIndex, animationName, isLoop)
        if isLastFrame then
            entry.MixDuration = 0
            entry.TimeScale = 0
            entry.TrackTime = entry.Animation.Duration
        elseif entries then
            entries[index] = entry
        end
    end
    if entries then
        self:_WaitForCompletion(entries, onComplete)
    end
end

---@param animationName string
---@param onComplete fun()|nil
function XUiMainLineBWSpinePlayer:PlayOnce(animationName, onComplete)
    self:_Play(animationName, false, false, onComplete)
end

---@param animationName string
function XUiMainLineBWSpinePlayer:PlayLoop(animationName)
    self:_Play(animationName, true, false)
end

---@param animationName string
function XUiMainLineBWSpinePlayer:ShowLastFrame(animationName)
    self:_Play(animationName, false, true)
end

---关闭地图时释放插播轨道。Progress 默认动画下次启用时由 PrepareProgress 恢复。
function XUiMainLineBWSpinePlayer:Stop()
    self:_CancelCompletion()
    if self._IsProgress then
        return
    end
    for _, skeleton in ipairs(self._Components) do
        if not XTool.UObjIsNil(skeleton) then
            skeleton.AnimationState:SetEmptyAnimation(TrackIndex, 0)
        end
    end
end

return XUiMainLineBWSpinePlayer
