local tableInsert = table.insert
local stringSub = string.sub
local stringLen = string.len

---@type XUiMainLineBWPanelChapterMap
local XUiMainLineBWPanelChapterMap = XClassPartial("XUiMainLineBWPanelChapterMap")

-- 本文件统一负责章节 Spine/Timeline 动画，包含进度驱动和分段播放。

--- 收集一次 Spine 组件，驱动模式在初始化时决定。
function XUiMainLineBWPanelChapterMap:CollectSpineComponents()
    local spineRoot = self.Transform:Find("Spine")
    if not spineRoot or not spineRoot.gameObject.activeSelf then
        return
    end
    local componentTypes = { typeof(CS.Spine.Unity.SkeletonGraphic), typeof(CS.Spine.Unity.SkeletonAnimation) }
    for _, componentType in ipairs(componentTypes) do
        local components = spineRoot:GetComponentsInChildren(componentType)
        for i = 0, components.Length - 1 do
            tableInsert(self._SpineComponents, components[i])
        end
    end
end

--- 初始化组件和驱动方式；Timeline 始终使用进度驱动。
function XUiMainLineBWPanelChapterMap:InitChapterAnimation()
    self._SpineAnimationConfig = self._Control.ChapterControl:GetChapterConfig(self.ChapterId)
    self._SpineComponents = {}
    self._UseSegmentAnimation = false
    self._SegmentAnimationReady = false
    self._SegmentAnimationActive = false
    self._SpineLastStageNodeIndex = nil
    self._SpineIdleSegmentIndex = nil
    self._SpineIdleSound = nil
    self:CollectSpineComponents()
    self:InitSegmentAnimation()
    self:InitSpineAndTimeline()
end

--- 定位结束后刷新进度，再启动分段入场播放。
function XUiMainLineBWPanelChapterMap:StartChapterAnimation()
    self:RefreshSpineAndTimelineProgress()
    self:StartSegmentAnimation()
end

--- 滚动时刷新 Timeline 及当前 Spine 驱动。
function XUiMainLineBWPanelChapterMap:RefreshChapterAnimation()
    self:RefreshSpineAndTimelineProgress()
    if self._UseSegmentAnimation then
        self:RefreshSegmentAnimation()
    end
end

--- 关闭时清理分段播放；进度驱动无需额外停止。
function XUiMainLineBWPanelChapterMap:StopChapterAnimation()
    self:StopSegmentAnimation()
end

--region Spine/Timeline
-- 初始化Spine和Timeline动画
function XUiMainLineBWPanelChapterMap:InitSpineAndTimeline()
    if not self._UseSegmentAnimation then
        self:InitSpine()
    end
    self:InitTimeline()

    -- 拖拽进度的最大X坐标
    if (self.SpineTrackEntryDrags and #self.SpineTrackEntryDrags > 0) or (self.TimelineDirectorDrags and #self.TimelineDirectorDrags > 0) then
        local lastStageNodeTransform = self:GetStageNodeTransform(#self.StageNodeDataList)
        self.DragMaxPosX = lastStageNodeTransform.anchoredPosition.x - self.LocateOffsetX -- 最后一个关卡拖动到中间视为结束
    end

    -- 关卡对应Bg进度
    if (self.SpineTrackEntryBgs and #self.SpineTrackEntryBgs > 0) or (self.TimelineDirectorBgs and #self.TimelineDirectorBgs > 0) then
        local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.ChapterId)
        local bgStageIndexes = chapterConfig.BgSpineStageIndexes
        local bgProgressWans = chapterConfig.BgSpineProgressWans
        self.StagePosXToBgProgress = self:GenStagePosXToProgress(bgStageIndexes, bgProgressWans)
    end

    -- 关卡对应进度
    if (self.SpineTrackEntries and #self.SpineTrackEntries > 0) or (self.TimelineDirectors and #self.TimelineDirectors > 0) then
        local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.ChapterId)
        local stageIndexes = chapterConfig.SpineStageIndexes
        local progressWans = chapterConfig.SpineProgressWans
        self.StagePosXToProgress = self:GenStagePosXToProgress(stageIndexes, progressWans)
    end
end

--- 初始化进度驱动的 Spine；无动画轨道时保留当前静态姿态。
function XUiMainLineBWPanelChapterMap:InitSpine()
    local spineComponents = self._SpineComponents
    if #spineComponents == 0 then return end

    local dragKey = "Drag"
    local dragKeyLength = stringLen(dragKey)
    ---@type Spine.TrackEntry[] 由拖拽进度控制
    self.SpineTrackEntryDrags = {}

    local bgKey = "Bg"
    local bgKeyLength = stringLen(bgKey)
    ---@type Spine.TrackEntry[] 由配置关卡进度控制的背景Spine
    self.SpineTrackEntryBgs = {}

    ---@type Spine.TrackEntry[] 由配置关卡进度控制的主Spine
    self.SpineTrackEntries = {}

    for i = 1, #spineComponents do
        local skeleton = spineComponents[i]
        local trackEntry = skeleton.AnimationState:GetTrack(0)
        if trackEntry then
            trackEntry.TrackTime = 0
            trackEntry.TimeScale = 0

            local goName = skeleton.gameObject.name
            if stringSub(goName, 1, dragKeyLength) == dragKey then
                tableInsert(self.SpineTrackEntryDrags, trackEntry)
            elseif stringSub(goName, 1, bgKeyLength) == bgKey then
                tableInsert(self.SpineTrackEntryBgs, trackEntry)
            else
                tableInsert(self.SpineTrackEntries, trackEntry)
            end
        end
    end
end

-- 初始化Timeline
function XUiMainLineBWPanelChapterMap:InitTimeline()
    local timelineLink = self.Transform:Find("Timeline")
    if not timelineLink or not timelineLink.gameObject.activeSelf then return end

    ---@type table<number, CS.UnityEngine.Playables.PlayableDirector>
    local directorComponents = {}
    -- 获取所有 PlayableDirector 组件
    local directors = timelineLink.transform:GetComponentsInChildren(typeof(CS.UnityEngine.Playables.PlayableDirector))
    for i = 0, directors.Length - 1 do
        tableInsert(directorComponents, directors[i])
    end
    if #directorComponents == 0 then return end

    local dragKey = "Drag"
    local dragKeyLength = stringLen(dragKey)
    ---@type CS.UnityEngine.Playables.PlayableDirector[] 由拖拽进度控制
    self.TimelineDirectorDrags = {}

    local bgKey = "Bg"
    local bgKeyLength = stringLen(bgKey)
    ---@type CS.UnityEngine.Playables.PlayableDirector[] 由配置关卡进度控制的背景Timeline
    self.TimelineDirectorBgs = {}

    ---@type CS.UnityEngine.Playables.PlayableDirector[] 由配置关卡进度控制的主Timeline
    self.TimelineDirectors = {}

    for i = 1, #directorComponents do
        local director = directorComponents[i]
        director:Pause()
        director.playOnAwake = false
        director.time = 0
        director:Evaluate() -- 刷新到第一帧

        local goName = director.gameObject.name
        if stringSub(goName, 1, dragKeyLength) == dragKey then
            tableInsert(self.TimelineDirectorDrags, director)
        elseif stringSub(goName, 1, bgKeyLength) == bgKey then
            tableInsert(self.TimelineDirectorBgs, director)
        else
            tableInsert(self.TimelineDirectors, director)
        end
    end
end

--- 根据配置关卡序号构建滚动位置与归一化进度的锚点列表，并补齐首尾边界。
---@param stageIndexes number[] 配置中的关卡序号
---@param progressWans number[] 与关卡序号一一对应的万分比进度
---@return { PosX: number, Progress: number }[] anchors
function XUiMainLineBWPanelChapterMap:GenStagePosXToProgress(stageIndexes, progressWans)
    local result = {}
    for i, index in ipairs(stageIndexes) do
        local stageGo = self:GetStageNodeTransform(index)
        local data = {
            PosX = stageGo.anchoredPosition.x - self.LocateOffsetX, -- 不需要关卡贴到屏幕左边才切换背景图，在滑动区域中心点就切换
            Progress = progressWans[i] / 10000
        }
        tableInsert(result, data)
    end
    local maxDragLength = self.PanelStageContent.rect.width - self.ViewPort.rect.width
    tableInsert(result, 1,{ PosX = 0, Progress = 0 })
    tableInsert(result, { PosX = maxDragLength, Progress = 1 })
    return result
end

--- 根据当前滚动位置在进度锚点间插值得到归一化进度。
---@param stagePosXToProgressList { PosX: number, Progress: number }[] 位置与进度锚点列表
---@return number progress [0, 1] 区间内的归一化进度
function XUiMainLineBWPanelChapterMap:GetCurProgress(stagePosXToProgressList)
    local moveLength = -self.PanelStageContent.anchoredPosition.x -- 滚动容器移动距离

    -- 根据解锁关卡，限制拖拽最大距离
    local maxUnlockedStagePosX = self:GetMaxUnlockedStageNodePositionX()
    if moveLength > maxUnlockedStagePosX then moveLength = maxUnlockedStagePosX end

    -- 处理边界情况
    local firstData = stagePosXToProgressList[1]
    if moveLength <= firstData.PosX then return firstData.Progress end
    local lastData = stagePosXToProgressList[#stagePosXToProgressList]
    if moveLength >= lastData.PosX then return lastData.Progress end

    for i, data in ipairs(stagePosXToProgressList) do
        local nextData = stagePosXToProgressList[i + 1]
        if moveLength >= data.PosX and nextData and  moveLength <= nextData.PosX then
            local progress = data.Progress + (nextData.Progress - data.Progress) * (moveLength - data.PosX) / (nextData.PosX - data.PosX)
            return progress
        end
    end
end

-- 更新Spine和Timeline动画进度
function XUiMainLineBWPanelChapterMap:RefreshSpineAndTimelineProgress()
    -- 拖拽进度
    if (self.SpineTrackEntryDrags and #self.SpineTrackEntryDrags > 0) or (self.TimelineDirectorDrags and #self.TimelineDirectorDrags > 0) then
        local moveLength = -self.PanelStageContent.anchoredPosition.x -- 滚动容器移动距离

        -- 根据解锁关卡，限制拖拽最大距离
        local maxUnlockedStagePosX = self:GetMaxUnlockedStageNodePositionX()
        if moveLength > maxUnlockedStagePosX then moveLength = maxUnlockedStagePosX end
        -- 处理边界情况
        if moveLength < 0 then moveLength = 0 end
        if moveLength > self.DragMaxPosX then moveLength = self.DragMaxPosX end
        local progress = moveLength / self.DragMaxPosX
        self:RefreshSpineProgress(self.SpineTrackEntryDrags, progress)
        self:RefreshTimelineProgress(self.TimelineDirectorDrags, progress)
    end

    -- 配置关卡进度控制的背景进度
    if (self.SpineTrackEntryBgs and #self.SpineTrackEntryBgs > 0) or (self.TimelineDirectorBgs and #self.TimelineDirectorBgs > 0) then
        local progress = self:GetCurProgress(self.StagePosXToBgProgress)
        self:RefreshSpineProgress(self.SpineTrackEntryBgs, progress)
        self:RefreshTimelineProgress(self.TimelineDirectorBgs, progress)
    end

    -- 配置关卡进度控制的主Spine
    if (self.SpineTrackEntries and #self.SpineTrackEntries > 0) or (self.TimelineDirectors and #self.TimelineDirectors > 0) then
        local progress = self:GetCurProgress(self.StagePosXToProgress)
        self:RefreshSpineProgress(self.SpineTrackEntries, progress)
        self:RefreshTimelineProgress(self.TimelineDirectors, progress)
    end
end

--- 将归一化进度写入全部 Spine 动画轨道。
---@param trackEntries Spine.TrackEntry[] 需要刷新的动画轨道
---@param progress number [0, 1] 区间内的归一化进度
function XUiMainLineBWPanelChapterMap:RefreshSpineProgress(trackEntries, progress)
    if trackEntries and #trackEntries > 0 then
        for _, trackEntry in ipairs(trackEntries) do
            local trackTime = trackEntry.Animation.Duration * progress
            trackEntry.TrackTime = trackTime
        end
    end
end

--- 将归一化进度写入全部 Timeline 导演组件。
---@param directors CS.UnityEngine.Playables.PlayableDirector[] 需要刷新的 Timeline 导演组件
---@param progress number [0, 1] 区间内的归一化进度
function XUiMainLineBWPanelChapterMap:RefreshTimelineProgress(directors, progress)
    if directors and #directors > 0 then
        for _, director in ipairs(directors) do
            director.time = director.duration * progress
            director:Evaluate()
        end
    end
end
--endregion

--region 分段播放
--- 校验分段配对和地图节点序号；音效允许整组不配置。
---@param groupName string 配置字段组名
---@param indexes number[]
---@param names string[]
---@param sounds string[]|nil
---@param isBoundary boolean
---@return boolean
function XUiMainLineBWPanelChapterMap:CheckSegmentAnimationConfig(groupName, indexes, names, sounds, isBoundary)
    local stageCount = #self.StageNodeDataList
    local previous = 0
    if #indexes ~= #names or (sounds and #sounds ~= 0 and #sounds ~= #indexes) then
        XLog.Error(string.format("[MainLineBW] Spine配置未逐项配对，ChapterId=%s，Group=%s", self.ChapterId, groupName))
        return false
    end
    for i, index in ipairs(indexes) do
        if index <= previous or index > stageCount or (isBoundary and index == stageCount) or string.IsNilOrEmpty(names[i]) then
            XLog.Error(string.format("[MainLineBW] Spine配置序号或动画名无效，ChapterId=%s，Group=%s，Index=%s", self.ChapterId, groupName, index))
            return false
        end
        previous = index
    end
    if not isBoundary and #indexes > 0 and previous ~= stageCount then
        XLog.Error(string.format("[MainLineBW] Spine分段未覆盖全部地图节点，ChapterId=%s，Group=%s", self.ChapterId, groupName))
        return false
    end
    return true
end

--- 初始化分段动画；配置存在时独占 Spine 根节点，避免与进度驱动争用轨道。
function XUiMainLineBWPanelChapterMap:InitSegmentAnimation()
    local config = self._SpineAnimationConfig
    self._UseSegmentAnimation = #config.EnterSpineName > 0 or #config.IdleSpineName > 0 or #config.SwitchAheadSpineName > 0 or #config.SwitchBackwardSpineName > 0
    if not self._UseSegmentAnimation then
        return
    end
    if not self:CheckSegmentAnimationConfig("Enter", config.EnterSpineStageIndex, config.EnterSpineName, nil, false)
        or not self:CheckSegmentAnimationConfig("Idle", config.IdleSpineStageIndexs, config.IdleSpineName, config.IdleSoundName, false)
        or not self:CheckSegmentAnimationConfig("SwitchAhead", config.SwitchSpineStageIndex, config.SwitchAheadSpineName, config.SwitchAheadSoundName, true)
        or not self:CheckSegmentAnimationConfig("SwitchBackward", config.SwitchSpineStageIndex, config.SwitchBackwardSpineName, config.SwitchBackwardSoundName, true) then
        return
    end
    self._SegmentAnimationReady = self:CheckSegmentAnimationResources()
end

--- 初始化分段播放组件并检查全部配置动画是否存在。
---@return boolean isValid
function XUiMainLineBWPanelChapterMap:CheckSegmentAnimationResources()
    local config = self._SpineAnimationConfig
    local animationGroups = { config.EnterSpineName, config.IdleSpineName, config.SwitchAheadSpineName, config.SwitchBackwardSpineName }
    if #self._SpineComponents == 0 then
        XLog.Error(string.format("[MainLineBW] Spine根节点下没有可用组件，ChapterId=%s", self.ChapterId))
        return false
    end
    for _, skeleton in ipairs(self._SpineComponents) do
        skeleton:Initialize(false)
        for _, names in ipairs(animationGroups) do
            for _, name in ipairs(names) do
                if not skeleton.Skeleton.Data:FindAnimation(name) then
                    XLog.Error(string.format("[MainLineBW] Spine缺少动画，ChapterId=%s，Component=%s，Animation=%s", self.ChapterId, skeleton.gameObject.name, name))
                    return false
                end
            end
        end
    end
    return true
end

--- 获取视野中心最近的地图节点；同组实际关卡共享节点下标。
---@return number
function XUiMainLineBWPanelChapterMap:GetViewCenterStageNodeIndex()
    local centerX = -self.PanelStageContent.anchoredPosition.x + self.LocateOffsetX
    local nearestIndex, nearestDistance = 1, math.huge
    for index = 1, #self.StageNodeDataList do
        local distance = math.abs(centerX - self:GetStageNodeTransform(index).anchoredPosition.x)
        if distance < nearestDistance then
            nearestIndex, nearestDistance = index, distance
        end
    end
    return nearestIndex
end

--- 分段序号表示右侧上界。
---@param indexes number[]
---@param stageNodeIndex number
---@return number|nil
function XUiMainLineBWPanelChapterMap:GetSpineSegmentIndex(indexes, stageNodeIndex)
    for index, upperBound in ipairs(indexes) do
        if stageNodeIndex <= upperBound then
            return index
        end
    end
end

--- 只选择移动方向上最后跨越的边界。
---@param previous number
---@param current number
---@return number|nil
function XUiMainLineBWPanelChapterMap:GetCrossedSpineBoundaryIndex(previous, current)
    local result
    for index, boundary in ipairs(self._SpineAnimationConfig.SwitchSpineStageIndex) do
        if previous <= boundary and current > boundary then
            result = index
        elseif previous > boundary and current <= boundary then
            return index
        end
    end
    return result
end

--- 播放单次动画并接续循环；SetAnimation 替换过时队列。
---@param animationName string|nil
---@param idleName string|nil
function XUiMainLineBWPanelChapterMap:PlaySpineSequence(animationName, idleName)
    for _, skeleton in ipairs(self._SpineComponents) do
        local state = skeleton.AnimationState
        if animationName then
            state:SetAnimation(0, animationName, false)
            if idleName then
                state:AddAnimation(0, idleName, true, 0)
            end
        elseif idleName then
            state:SetAnimation(0, idleName, true)
        end
    end
end

--- 更新循环音效；相同 key 不重复播放。
---@param soundName string|nil
function XUiMainLineBWPanelChapterMap:RefreshIdleSound(soundName)
    if string.IsNilOrEmpty(soundName) then
        soundName = nil
    end
    if self._SpineIdleSound == soundName then
        return
    end
    if self._SpineIdleSound then
        self.AudioPlayer:StopByKeyName(self._SpineIdleSound)
    end
    self._SpineIdleSound = soundName
    if soundName then
        self.AudioPlayer:PlayByKeyName(soundName)
    end
end

--- 初始定位结束后建立滚动基线，再播放入场及当前分段循环。
function XUiMainLineBWPanelChapterMap:StartSegmentAnimation()
    if not self._SegmentAnimationReady then
        return
    end
    local config = self._SpineAnimationConfig
    local current = self:GetViewCenterStageNodeIndex()
    local enterIndex = self:GetSpineSegmentIndex(config.EnterSpineStageIndex, current)
    local idleIndex = self:GetSpineSegmentIndex(config.IdleSpineStageIndexs, current)
    self._SpineLastStageNodeIndex = current
    self._SpineIdleSegmentIndex = idleIndex
    self._SegmentAnimationActive = true
    self:PlaySpineSequence(enterIndex and config.EnterSpineName[enterIndex], idleIndex and config.IdleSpineName[idleIndex])
    self:RefreshIdleSound(idleIndex and config.IdleSoundName[idleIndex])
end

--- 滚动时按节点变化更新分段动画及音效。
function XUiMainLineBWPanelChapterMap:RefreshSegmentAnimation()
    if not self._SegmentAnimationActive then
        return
    end
    local current = self:GetViewCenterStageNodeIndex()
    local previous = self._SpineLastStageNodeIndex
    if current == previous then
        return
    end
    self._SpineLastStageNodeIndex = current
    local config = self._SpineAnimationConfig
    local idleIndex = self:GetSpineSegmentIndex(config.IdleSpineStageIndexs, current)
    local boundaryIndex = self:GetCrossedSpineBoundaryIndex(previous, current)
    if boundaryIndex then
        local isAhead = current > previous
        local names = isAhead and config.SwitchAheadSpineName or config.SwitchBackwardSpineName
        local sounds = isAhead and config.SwitchAheadSoundName or config.SwitchBackwardSoundName
        self:PlaySpineSequence(names[boundaryIndex], idleIndex and config.IdleSpineName[idleIndex])
        local soundName = sounds[boundaryIndex]
        if not string.IsNilOrEmpty(soundName) then
            self.AudioPlayer:PlayByKeyName(soundName)
        end
    elseif idleIndex ~= self._SpineIdleSegmentIndex then
        self:PlaySpineSequence(nil, idleIndex and config.IdleSpineName[idleIndex])
    end
    self._SpineIdleSegmentIndex = idleIndex
    self:RefreshIdleSound(idleIndex and config.IdleSoundName[idleIndex])
end

--- 禁用前清除本功能持有的播放队列和循环音效。
function XUiMainLineBWPanelChapterMap:StopSegmentAnimation()
    self._SegmentAnimationActive = false
    self:RefreshIdleSound(nil)
    if self._SegmentAnimationReady then
        for _, skeleton in ipairs(self._SpineComponents) do
            skeleton.AnimationState:SetEmptyAnimation(0, 0)
        end
    end
    self._SpineLastStageNodeIndex = nil
    self._SpineIdleSegmentIndex = nil
end

--endregion

return XUiMainLineBWPanelChapterMap
