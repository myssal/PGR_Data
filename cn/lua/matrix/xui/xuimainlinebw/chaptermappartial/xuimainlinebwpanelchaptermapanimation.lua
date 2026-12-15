---@type XUiMainLineBWPanelChapterMap
local XUiMainLineBWPanelChapterMap = XClassPartial("XUiMainLineBWPanelChapterMap")

---只绑定本章读到的规则。没有可用规则或资源绑定失败时不启动动画驱动。
function XUiMainLineBWPanelChapterMap:InitChapterAnimation()
    self._ChapterIdleSoundByOwner = {}
    self._ChapterIdleSoundRefCount = {}
    local rules = self._Control.ChapterControl:GetChapterAnimationRuleConfigs(self.ChapterId)
    if #rules == 0 then
        return
    end

    local nodeOffsets = {}
    for index, stageNode in ipairs(self.StageNodeGridList) do
        local nodeX = stageNode.ParentGo.anchoredPosition.x
        nodeOffsets[index] = math.max(0, nodeX - self.LocateOffsetX)
    end

    local ChapterAnimationController = require("XUi/XUiMainLineBW/Component/ChapterAnimation/XUiMainLineBWChapterAnimationController")
    local changeIdleSound = handler(self, self.SetChapterIdleSound)
    local getCenterNode = handler(self, self.GetCurrentViewCenterStageNodeIndex)
    local controller = ChapterAnimationController.New(self.ChapterId, self.AudioPlayer, changeIdleSound, getCenterNode)
    if controller:Bind(self.Transform, rules, nodeOffsets, self._ChapterScrollEnd) then
        self._ChapterRuleAnimation = controller
    end
end

---只限制 Progress 取帧位置；实际视野中心节点仍按原始滚动位置选择。
---@param scrollX number 视口左缘在 Content 中的横坐标
---@return number progressX
function XUiMainLineBWPanelChapterMap:GetChapterAnimationProgressX(scrollX)
    local lastUnlockedNode = self._ChapterProgressMaxNodeIndex
    if not lastUnlockedNode then
        return scrollX
    end
    local maxX = self._ChapterScrollEnd
    local stageNodes = self.StageNodeGridList
    if lastUnlockedNode < #stageNodes then
        local unlockedX = stageNodes[lastUnlockedNode].ParentGo.anchoredPosition.x - self.LocateOffsetX
        maxX = math.min(maxX, unlockedX)
    end
    return math.max(0, math.min(scrollX, maxX))
end

---将已绑定的动画控制器同步到当前地图位置，建立跨界基线。
---@param playEnter boolean 是否按实际定位节点播放入场动画
function XUiMainLineBWPanelChapterMap:_LocateChapterRuleAnimation(playEnter)
    local scrollX, nodeIndex = self:GetChapterMapPosition()
    local progressX = self:GetChapterAnimationProgressX(scrollX)
    self._ChapterRuleAnimation:Locate(progressX, nodeIndex, playEnter)
end

---每次启用时先恢复 Progress 资源，再提交实际定位结果。
---@param playEnter boolean 本次进图是否允许播放入场动画
function XUiMainLineBWPanelChapterMap:StartChapterAnimation(playEnter)
    local animation = self._ChapterRuleAnimation
    if animation then
        animation:PrepareProgress()
        self:_LocateChapterRuleAnimation(playEnter)
    end
end

---程序定位时按当前位置重设已启动的动画画面和跨界基线，不重播入场。
function XUiMainLineBWPanelChapterMap:ResetChapterAnimationAtCurrentPosition()
    local animation = self._ChapterRuleAnimation
    if animation and animation:IsLocated() then
        self:_LocateChapterRuleAnimation(false)
    end
end

---程序聚焦期间仍取帧和切 Idle；区域吸附属于玩家滚动，可以触发 Cross。
---@param scrollX number 视口左缘在 Content 中的横坐标
---@param nodeIndex number 实际视野中心节点；0 表示没有关卡节点
function XUiMainLineBWPanelChapterMap:RefreshChapterAnimation(scrollX, nodeIndex)
    local animation = self._ChapterRuleAnimation
    if not animation or not animation:IsLocated() or self._IsChapterRuleLocating then
        return
    end
    local progressX = self:GetChapterAnimationProgressX(scrollX)
    local focus = self._ChapterFocus
    local allowCross = not focus or focus.Drag ~= nil
    animation:Scroll(progressX, nodeIndex, allowCross)
end

---停止播放，释放循环音和未完成的播放回调。
function XUiMainLineBWPanelChapterMap:StopChapterAnimation()
    local animation = self._ChapterRuleAnimation
    if animation then
        animation:Stop()
    end
end

---同一张地图的多个动画目标可引用同一循环音。最后一个持有者释放时才停止。
---@param owner table
---@param soundName string|nil
function XUiMainLineBWPanelChapterMap:SetChapterIdleSound(owner, soundName)
    if string.IsNilOrEmpty(soundName) then
        soundName = nil
    end
    local byOwner = self._ChapterIdleSoundByOwner
    local counts = self._ChapterIdleSoundRefCount
    local previousSound = byOwner[owner]
    if previousSound == soundName then
        return
    end
    if previousSound then
        local count = counts[previousSound] - 1
        if count == 0 then
            counts[previousSound] = nil
            self.AudioPlayer:StopByKeyName(previousSound)
        else
            counts[previousSound] = count
        end
    end
    byOwner[owner] = soundName
    if soundName then
        local count = counts[soundName] or 0
        counts[soundName] = count + 1
        if count == 0 then
            self.AudioPlayer:PlayByKeyName(soundName)
        end
    end
end

return XUiMainLineBWPanelChapterMap
