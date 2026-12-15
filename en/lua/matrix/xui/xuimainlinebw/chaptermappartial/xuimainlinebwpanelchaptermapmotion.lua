---@class XMainLineBWChapterMapDrag
---@field PointerId number 只接受开始本次拖动的手指松手
---@field StartPointerX number 分区吸附使用的手指起点
---@field StartAreaIndex number|nil 有分区时记录拖动起始区域
---@field StartNode number|nil 配了 Settle 且已定位时才记录起始节点
---@field Released boolean 松手只处理一次，吸附期间保留同一笔拖动
---@field SettleTimer number|nil
---@field LastX number|nil
---@field LastNode number|nil
---@field StableFrames number

---@class XMainLineBWChapterMapFocus
---@field Drag XMainLineBWChapterMapDrag|nil 拖动吸附关联原拖动；点击聚焦没有拖动
---@field MovementType UnityEngine.UI.ScrollRect.MovementType
---@field Inertia boolean
---@field Timer number|nil

---@type XUiMainLineBWPanelChapterMap
local XUiMainLineBWPanelChapterMap = XClassPartial("XUiMainLineBWPanelChapterMap")

local StableFrameCount = 3
local StablePositionDelta = 0.1
local StableHorizontalVelocity = 1
local FocusDurationConfigKey = "KotodamaActivityStageMoveDuration"

---区域吸附和 Settle 共用 ScrollRect 上同一套监听。没有这两种需求时不注册。
function XUiMainLineBWPanelChapterMap:InitChapterMapMotion()
    self._ChapterFocusMaskKey = "MainLineBWFocus_" .. tostring(self)
    self._ChapterFocusDuration = CS.XGame.ClientConfig:GetFloat(FocusDurationConfigKey)
    local animation = self._ChapterRuleAnimation
    local needsSettle = animation and animation:NeedsSettle()
    if not self._StageAreaCom and not needsSettle then
        return
    end
    local widgetType = typeof(CS.XUiWidget)
    local widget = self.ScrollRect.gameObject:GetComponent(widgetType)
    if XTool.UObjIsNil(widget) then
        widget = self.ScrollRect.gameObject:AddComponent(widgetType)
    end
    self._ChapterDragWidget = widget
    self._ChapterBeginDragListener = handler(self, self.OnChapterMapBeginDrag)
    self._ChapterEndDragListener = handler(self, self.OnChapterMapEndDrag)
    widget:AddBeginDragListener(self._ChapterBeginDragListener)
    widget:AddEndDragListener(self._ChapterEndDragListener)
end

---只解绑本功能添加的监听。
function XUiMainLineBWPanelChapterMap:ReleaseChapterMapMotion()
    local widget = self._ChapterDragWidget
    if not XTool.UObjIsNil(widget) then
        widget:RemoveBeginDragListener(self._ChapterBeginDragListener)
        widget:RemoveEndDragListener(self._ChapterEndDragListener)
    end
    self._ChapterDragWidget = nil
    self._ChapterBeginDragListener = nil
    self._ChapterEndDragListener = nil
end

---瞬间定位与区域聚焦使用相同的 Content 横坐标范围。
---@param x number
---@return number
function XUiMainLineBWPanelChapterMap:ClampChapterMapPosition(x)
    return math.max(-self._ChapterScrollEnd, math.min(0, x))
end

---结束或取消聚焦时归还 ScrollRect 和遮罩。
---@param focus XMainLineBWChapterMapFocus
function XUiMainLineBWPanelChapterMap:_RestoreChapterFocus(focus)
    self._ChapterFocus = nil
    if not XTool.UObjIsNil(self.ScrollRect) then
        self.ScrollRect:StopMovement()
        self.ScrollRect.movementType = focus.MovementType
        self.ScrollRect.inertia = focus.Inertia
    end
    XLuaUiManager.SetMask(false, self._ChapterFocusMaskKey)
end

---释放当前拖动及其停稳计时器。
function XUiMainLineBWPanelChapterMap:_CancelChapterDrag()
    local drag = self._ChapterDrag
    self._ChapterDrag = nil
    if drag and drag.SettleTimer then
        XScheduleManager.UnSchedule(drag.SettleTimer)
        drag.SettleTimer = nil
    end
end

---取消移动只恢复 ScrollRect，不走正常完成的结算流程。
function XUiMainLineBWPanelChapterMap:_CancelChapterFocus()
    local focus = self._ChapterFocus
    if focus then
        XScheduleManager.UnSchedule(focus.Timer)
        self:_RestoreChapterFocus(focus)
    end
end

---同章重新定位、切章和关闭时取消等待及未完成的聚焦。
function XUiMainLineBWPanelChapterMap:CancelChapterMapMotion()
    self:_CancelChapterDrag()
    self:_CancelChapterFocus()
end

---区域记录手指起点；只有配置 Settle 才记录动画节点并等待停稳。
---@param eventData UnityEngine.EventSystems.PointerEventData
function XUiMainLineBWPanelChapterMap:OnChapterMapBeginDrag(eventData)
    self:CancelChapterMapMotion()
    local drag = {
        PointerId = eventData.pointerId,
        StartPointerX = eventData.position.x,
        Released = false,
        StableFrames = 0,
    }
    local area = self._StageAreaCom
    if area then
        drag.StartAreaIndex = area:GetCurrentAreaIndex()
    end
    local animation = self._ChapterRuleAnimation
    if animation and animation:IsLocated() and animation:NeedsSettle() then
        drag.StartNode = self:GetCurrentViewCenterStageNodeIndex()
    end
    self._ChapterDrag = drag
end

---有吸附就等移动完成后观察停稳；没有成功启动吸附则立即开始观察。
---@param eventData UnityEngine.EventSystems.PointerEventData
function XUiMainLineBWPanelChapterMap:OnChapterMapEndDrag(eventData)
    local drag = self._ChapterDrag
    if not drag or drag.Released or drag.PointerId ~= eventData.pointerId then
        return
    end
    drag.Released = true
    local area = self._StageAreaCom
    local startAreaIndex = drag.StartAreaIndex
    if area and startAreaIndex then
        local dragDeltaX = eventData.position.x - drag.StartPointerX
        local stageId, areaIndex = area:GetDragSnapTarget(startAreaIndex, dragDeltaX)
        if stageId and areaIndex then
            local targetX = self:GetChapterFocusTargetX(stageId)
            if targetX and self:StartChapterMapFocus(targetX, drag) then
                area:SetFocusedAreaIndex(areaIndex)
                return
            end
        end
    end
    self:_StartChapterSettleWatch(drag)
end

---只为这一次拖动启动一个停稳观察，旧吸附回调不能接管新拖动。
---@param drag XMainLineBWChapterMapDrag
function XUiMainLineBWPanelChapterMap:_StartChapterSettleWatch(drag)
    if self._ChapterDrag ~= drag or drag.SettleTimer then
        return
    end
    if drag.StartNode == nil then
        self:_CancelChapterDrag()
        return
    end
    drag.SettleTimer = XScheduleManager.ScheduleForever(function()
        self:_CheckChapterSettle(drag)
    end, 0)
end

---恢复 ScrollRect 后仍可能回弹；连续稳定才提交终点。
---@param drag XMainLineBWChapterMapDrag
function XUiMainLineBWPanelChapterMap:_CheckChapterSettle(drag)
    if self._ChapterDrag ~= drag then
        return
    end
    if XTool.UObjIsNil(self.PanelStageContent) or XTool.UObjIsNil(self.ScrollRect) then
        self:_CancelChapterDrag()
        return
    end
    local scrollX, nodeIndex = self:GetChapterMapPosition()
    local velocity = self.ScrollRect.velocity.x
    local isStable = drag.LastX and math.abs(scrollX - drag.LastX) <= StablePositionDelta
        and math.abs(velocity) <= StableHorizontalVelocity and drag.LastNode == nodeIndex
    drag.LastX = scrollX
    drag.LastNode = nodeIndex
    drag.StableFrames = isStable and drag.StableFrames + 1 or 0
    if drag.StableFrames < StableFrameCount then
        return
    end
    self:_CancelChapterDrag()
    self:RefreshChapterAnimation(scrollX, nodeIndex)
    self._ChapterRuleAnimation:Settle(drag.StartNode, nodeIndex)
end

---点击聚焦只更新画面。传入原拖动记录时按玩家吸附处理。
---@param targetX number 目标 Content 的 anchoredPosition.x
---@param drag XMainLineBWChapterMapDrag|nil
---@return boolean started
function XUiMainLineBWPanelChapterMap:StartChapterMapFocus(targetX, drag)
    local scroll = self.ScrollRect
    if XTool.UObjIsNil(scroll) or XTool.UObjIsNil(scroll.content) then
        return false
    end
    self:_CancelChapterFocus()
    if not drag then
        self:_CancelChapterDrag()
        -- 当前未播完的插播不能延续到程序定位。
        self:ResetChapterAnimationAtCurrentPosition()
    end
    local content = scroll.content
    local target = content.anchoredPosition3D
    target.x = self:ClampChapterMapPosition(targetX)

    local focus = {
        Drag = drag,
        MovementType = scroll.movementType,
        Inertia = scroll.inertia,
    }
    self._ChapterFocus = focus
    scroll:StopMovement()
    scroll.movementType = CS.UnityEngine.UI.ScrollRect.MovementType.Unrestricted
    scroll.inertia = false
    XLuaUiManager.SetMask(true, self._ChapterFocusMaskKey)
    focus.Timer = XUiHelper.DoUiMove(content, target, self._ChapterFocusDuration, XUiHelper.EaseType.Sin, function()
        if self._ChapterFocus ~= focus then
            return
        end
        self:_RestoreChapterFocus(focus)
        -- Tween 提前退出也会调用完成回调，销毁中的地图不能刷新或结算。
        if XTool.UObjIsNil(content) or XTool.UObjIsNil(self.ScrollRect) then
            self:_CancelChapterDrag()
            return
        end
        if drag then
            -- 即使本章只有 Cross，也要提交吸附的最后一个位置。
            local scrollX, nodeIndex = self:GetChapterMapPosition()
            self:RefreshChapterAnimation(scrollX, nodeIndex)
            self:_StartChapterSettleWatch(drag)
        else
            self:ResetChapterAnimationAtCurrentPosition()
        end
    end)
    return true
end

return XUiMainLineBWPanelChapterMap
