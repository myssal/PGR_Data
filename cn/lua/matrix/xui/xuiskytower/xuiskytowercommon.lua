---@class XUiSkyTowerCommon : XLuaUi
---@field _Control XSkyTowerControl
---@field ProductContainer UnityEngine.RectTransform 拖动克隆体的挂载层
local XUiSkyTowerCommon = XLuaUiManager.Register(XLuaUi, "UiSkyTowerCommon")

local XUiGridSkyTower3DDialog = require("XUi/XUiSkyTower/XUiGrid/3D/XUiGridSkyTower3DDialog")
local XUiCommonDragContext = require("XUi/XUiCommon/XCommonDrag/XUiCommonDragContext")

local DoEnable = false
local MaxGridCreatePerFrame = 2
local GuideWorkPosDragDuration = 0.6 -- 引导自动拖动时长，单位秒

--region 生命周期
function XUiSkyTowerCommon:OnAwake()
    self._IsHideView = false
    self._IsHideUi = false
    self._IsHideGameplayUi = false
    self._GuideId = self._Control:GetIntClientConfigValue("LockPerformGuideId")
    self:InitUi()
end

function XUiSkyTowerCommon:OnStart()
    DoEnable = false
    self:InitView()
end

function XUiSkyTowerCommon:OnEnable()
    self:RefreshView()
    self._LoopTimerId = XScheduleManager.ScheduleForever(function()
        self:UpdateLoop()
    end, 0, 0)
    self._PerformTipEnable = true
    DoEnable = true
end

function XUiSkyTowerCommon:OnDisable()
    self:ClearTimer()
    self:CancelWorkPosDrag()
    self._PerformTipEnable = false
end

function XUiSkyTowerCommon:OnDestroy()
    self:ClearTimer()
    self.DialogPool:Clear()
    self:ReleaseDragContext()
end

function XUiSkyTowerCommon:InitUi()
    self._GridCreateBudget = 0
    ---@type XStack
    self.DialogPool = XStack.New()
    ---@type table<number, XUiGridSkyTower3DDialog>
    self.GridDialog = {}

    ---@type XUiPanelSkyTowerCommonWorkbench 工作台
    self._Workbench = require("XUi/XUiSkyTower/XUiPanel/Common/XUiPanelSkyTowerCommonWorkbench").New(self.PanelWorkbench, self)
    ---@type XUiPanelSkyTowerCommonArea 分区
    --self._Area = require("XUi/XUiSkyTower/XUiPanel/Common/XUiPanelSkyTowerCommonArea").New(self.PanelArea, self)
    self.PanelArea.gameObject:SetActiveEx(false)
    ---@type XUiPanelSkyTowerCommonEvent 事件（演出）
    self._Event = require("XUi/XUiSkyTower/XUiPanel/Common/XUiPanelSkyTowerCommonEvent").New(self.PanelEvent, self)
    ---@type XUiPanelSkyTowerCommonGroupEvent 楼层区间事件
    self._GroupEvent = require("XUi/XUiSkyTower/XUiPanel/Common/XUiPanelSkyTowerCommonGroupEvent").New(self.PanelFloorGroupEvent, self)
    ---@type XUiPanelSkyTowerCommonIndent 订单
    self._Indent = require("XUi/XUiSkyTower/XUiPanel/Common/XUiPanelSkyTowerCommonIndent").New(self.PanelIndent, self)
    ---@type XUiPanelSkyTowerCommonIndentTime 订单倒计时
    self._IndentTime = require("XUi/XUiSkyTower/XUiPanel/Common/XUiPanelSkyTowerCommonIndentTime").New(self.PanelIndentTime, self)

    self.GridDialogBox.gameObject:SetActiveEx(false)
    self._Control:SetCommonSortingOrder(self.UiCanvas.sortingOrder)
end

function XUiSkyTowerCommon:InitView()
    self:ShowBillView()
end

function XUiSkyTowerCommon:HideUi(isHide)
    if isHide and self._GuideWorkPosDrag then
        self:CancelWorkPosDrag()
    end
    local isShow = not isHide
    self._IsHideView = isHide
    self.FullScreenBackground.gameObject:SetActiveEx(isShow)
    self.SafeAreaContentPane.gameObject:SetActiveEx(isShow)
    if isShow then
        self:UpdateLoop()
    end
end

function XUiSkyTowerCommon:ShowBillView()
    if not self._Control:IsShowOfflineBill() then
        return
    end
    XLuaUiManager.Open("UiSkyTowerBill")
end

function XUiSkyTowerCommon:UpdateLoop()
    if XTool.UObjIsNil(self.GameObject) then
        self:ClearTimer()
        return
    end
    if self._IsHideView then
        return
    end
    self._GridCreateBudget = MaxGridCreatePerFrame
    --隐藏其他区间的UI
    local edgeGroupId = self._Control:GetCurEdgeGroupId()
    if self._AllFloorIds and edgeGroupId ~= self._EdgeGroupId then
        for i = 1, #self._AllFloorIds do
            self:OnRecycleFloor(self._AllFloorIds[i])
        end
    end
    self._EdgeGroupId = edgeGroupId
    -- 先滚镜头，本帧的工位增删与位置刷新都按滚动后的视角来
    self:UpdateDragEdgeScroll()
    self:Refresh3DGridTransform()
    self._AllFloorIds = self._Control:GetFloorIdsByGroupId(self._EdgeGroupId)
    for i = 1, #self._AllFloorIds do
        local floorId = self._AllFloorIds[i]
        local room = self._Control:IsExistRoom(floorId) and self._Control:GetRoom(floorId)
        if not room or not room:Exist() then
            self:OnRecycleFloor(floorId)
        else
            self:UpdateLoopFloor(floorId)
        end
    end
    self._Workbench:UpdateLoop(self._AllFloorIds)
    self:RefreshDragZonesIfDirty()
    -- 工位先跟随镜头完成定位，引导副本再按当前起终点移动，不读取真实指针。
    if self._GuideWorkPosDrag then
        self:UpdateGuideWorkPosDrag(CS.UnityEngine.Time.unscaledDeltaTime)
    end
    --引导触发
    if XTool.IsNumberValid(self._GuideId) and not XDataCenter.GuideManager.CheckIsGuide(self._GuideId) then
        if self._Control:IsExistLockPerform() then
            XDataCenter.GuideManager.PlayGuide(self._GuideId)
            self._GuideId = nil --引导只触发一次
        end
    end
end

function XUiSkyTowerCommon:OnRecycleFloor(floorId)
    self._Workbench:OnRecycleFloor(floorId)
    self._Event:OnRecycleFloor(floorId)
    self._Indent:OnRecycleFloor(floorId)
    self._IndentTime:OnRecycleFloor(floorId)
    self._GroupEvent:OnRecycleFloor(floorId)
end

function XUiSkyTowerCommon:UpdateLoopFloor(floorId)
    self._Workbench:UpdateLoopFloor(floorId)
    self._Event:UpdateLoopFloor(floorId)
    self._Indent:UpdateLoopFloor(floorId)
    self._IndentTime:UpdateLoopFloor(floorId)
    self._GroupEvent:UpdateLoopFloor(floorId)
end

-- 只限制节点新建，额度耗尽后由下一帧重新检查是否仍需显示
---@return boolean
function XUiSkyTowerCommon:TryConsumeGridCreateBudget()
    if self._GridCreateBudget <= 0 then
        return false
    end
    self._GridCreateBudget = self._GridCreateBudget - 1
    return true
end

function XUiSkyTowerCommon:ClearTimer()
    if self._LoopTimerId then
        XScheduleManager.UnSchedule(self._LoopTimerId)
        self._LoopTimerId = nil
    end
end
--endregion

--region 事件
function XUiSkyTowerCommon:OnGetLuaEvents()
    return {
        XEventId.EVENT_SKY_TOWER_SHOW_3D_DIALOG,
        XEventId.EVENT_SKY_TOWER_HIDE_3D_DIALOG,
        XEventId.EVENT_SKY_TOWER_HIDE_UI,
        XEventId.EVENT_SKY_TOWER_HIDE_GAMEPLAY_UI,
        XEventId.EVENT_SKY_TOWER_GUIDE_DRAG_WORK_POS,
        XEventId.EVENT_SKY_TOWER_GUIDE_MOVE_CAMERA,
    }
end

function XUiSkyTowerCommon:OnNotify(evt, ...)
    if not self._Control then
        return
    end
    if evt == XEventId.EVENT_SKY_TOWER_SHOW_3D_DIALOG then
        self:ShowDialog(...)
    elseif evt == XEventId.EVENT_SKY_TOWER_HIDE_3D_DIALOG then
        self:RecycleDialog(...)
    elseif evt == XEventId.EVENT_SKY_TOWER_HIDE_UI then
        -- 弹窗和镜头缩放分别记录隐藏状态，任一条件仍在隐藏时都不恢复显示。
        self._IsHideUi = ...
        self:HideUi(self._IsHideUi or self._IsHideGameplayUi)
    elseif evt == XEventId.EVENT_SKY_TOWER_HIDE_GAMEPLAY_UI then
        self._IsHideGameplayUi = ...
        self:HideUi(self._IsHideUi or self._IsHideGameplayUi)
    elseif evt == XEventId.EVENT_SKY_TOWER_GUIDE_DRAG_WORK_POS then
        self:OnGuideDragWorkPos(...)
    elseif evt == XEventId.EVENT_SKY_TOWER_GUIDE_MOVE_CAMERA then
        self:OnGuideMoveCamera(...)
    end
end

---@param floorId number|string 1~20指定楼层，0已解锁最高层，-1订单倒计时所在层
function XUiSkyTowerCommon:OnGuideMoveCamera(floorId)
    floorId = tonumber(floorId)
    if not floorId or floorId % 1 ~= 0 or floorId < -1 or floorId > 20 then
        XLog.Error("通天塔引导镜头移动失败：楼层参数须为-1、0或1~20的整数")
        return
    end

    local maxFloorId = self._Control:GetMaxFloorId()
    if floorId == 0 then
        floorId = maxFloorId
    elseif floorId == -1 then
        -- 与订单倒计时组件使用相同的显示条件，不依赖屏内已创建的格子；多层符合时取最低层。
        for id = 1, maxFloorId do
            if XTool.IsNumberValid(self._Control:GetLockPerformId(id)) then
                floorId = id
                break
            end
        end
    end
    if floorId < 1 or floorId > maxFloorId then
        return
    end

    -- 复用场景滑动所用的CameraMove，只平滑移动高度，保留当前朝向和缩放。
    self._Control:LocateFloor(floorId, false)
end
--endregion

--region 界面刷新
function XUiSkyTowerCommon:RefreshView()
    self:Refresh3DGridShow(true)
end

-- 订单、演出、对话等单例3DUi都跟随当前楼层
---@return XSkyTowerRoom
function XUiSkyTowerCommon:GetRoom()
    return self._Control:GetRoom(self._Control:GetCurFloorId())
end

-- 把单例3DUi的屏幕坐标刷到当前楼层的挂点上
function XUiSkyTowerCommon:Refresh3DGridTransform()
    local room = self:GetRoom()
    -- 楼层还没实例化完，Room里没有摄像机，坐标换算做不了
    if not room or not room:Exist() then
        return
    end

    for _, grid in pairs(self.GridDialog) do
        grid:UpdateTransform(room)
    end
end

function XUiSkyTowerCommon:Refresh3DGridShow(state)
    if XTool.UObjIsNil(self.GameObject) then
        return
    end
    --拖动与等待回包期间保留格子和副本，完成交接后再补刷显隐
    if self:IsDragging() or self:IsWorkPosSwapPending() then
        self._DragPendingGridShow = state
        return
    end
    local animName = state and "UiEnable" or "UiDisable"
    self:PlayAnimation(animName)
    self._Workbench:SetVisible(state)
    --self._Area:SetVisible(state)
    self._Event:SetVisible(state)
    self._Indent:SetVisible(state)
    self._IndentTime:SetVisible(state)
    self._GroupEvent:SetVisible(state)
end
--endregion

--region 3D对话框
function XUiSkyTowerCommon:ShowDialog(id, content, emoji, target, offset)
    -- 公共UI隐藏后角色的延时气泡仍会触发，此时不打开气泡节点
    if self._IsHideView then
        return
    end

    if XTool.UObjIsNil(self.GridDialogBox) then
        return
    end

    if XTool.UObjIsNil(target) then
        return
    end
    local dialog = self.GridDialog[id]
    if not dialog then
        local count = self.DialogPool:Count()
        if count > 0 then
            dialog = self.DialogPool:Pop()
        else
            local ui = XUiHelper.Instantiate(self.GridDialogBox, self.DialogContainer)
            dialog = XUiGridSkyTower3DDialog.New(ui, self, self.DialogContainer, offset)
        end
    end
    dialog:SetOffset(offset)
    dialog:SetTarget(target)
    dialog:Show(id, content, emoji)
    self.GridDialog[id] = dialog
end

---@param id number 对话气泡Id
function XUiSkyTowerCommon:RecycleDialog(id)
    local dialog = self.GridDialog[id]
    if not dialog then
        return
    end
    dialog:Hide()
    self.DialogPool:Push(dialog)
    self.GridDialog[id] = nil
end
--endregion

--region 工位拖动换位
-- 全楼层工位共用一个拖拽域，克隆体挂在ProductContainer下
---@return XUiCommonDragContext
function XUiSkyTowerCommon:GetDragContext()
    if self._DragContext then
        return self._DragContext
    end
    if XTool.UObjIsNil(self.ProductContainer) then
        return nil
    end
    ---@type XUiCommonDragContext
    self._DragContext = XUiCommonDragContext.New(self, self.ProductContainer, {
        -- 工位格子被对象池复用，Enter模式回灌的zoneId会跟着旧工位失效，只能每帧按矩形判定
        HitTest = XEnumConst.CommonDrag.HitTest.Rect,
    })
    self._DragContext:SetOnHoverChange(function(fromKey, toKey)
        self:OnWorkPosDragHover(fromKey, toKey)
    end)
    self._DragContext:SetOnDrop(function(fromKey, toKey)
        self:OnWorkPosDrop(fromKey, toKey)
    end)
    return self._DragContext
end

function XUiSkyTowerCommon:ReleaseDragContext()
    self:CancelWorkPosDrag()
    if not self._DragContext then
        return
    end
    self._DragContext:Destroy()
    self._DragContext = nil
end

---@return boolean
function XUiSkyTowerCommon:IsDragging()
    return self._DragContext ~= nil and self._DragContext:IsDragging()
end

-- 引导移动与回包等待共用交互门禁，防止点击工位或手动起拖打断自动移动。
function XUiSkyTowerCommon:IsWorkPosSwapPending()
    return self._PendingWorkPosSwap ~= nil or self._GuideWorkPosDrag ~= nil
end

-- 遍历当前在屏的工位格子
---@param func fun(grid:XUiGridSkyTower3DWorkBench)
function XUiSkyTowerCommon:EachWorkBenchGrid(func)
    self._Workbench:EachGrid(func)
end

-- 重登记落点：在屏工位随镜头增减，每次起拖都要按当前格子重建
function XUiSkyTowerCommon:RefreshDropZones()
    local context = self._DragContext
    if not context then
        return
    end
    context:ClearDropZones()
    self:EachWorkBenchGrid(function(grid)
        context:AddDropZone(grid.Transform, grid:GetWorkPosKey())
    end)
end

-- Context:Begin会立刻做一次落点命中，故落点必须在克隆工厂里就登记完
---@param fromKey number 拖动源工位复合键
---@return UnityEngine.RectTransform, XUiGridSkyTower3DWorkBench
function XUiSkyTowerCommon:CreateDragClone(fromKey)
    self:RefreshDropZones()
    return self._Workbench:CreateDragClone(fromKey, self.ProductContainer)
end

---@param cloneObj XUiGridSkyTower3DWorkBench
function XUiSkyTowerCommon:RecycleDragClone(cloneObj)
    --Context先回收副本再派发Drop，暂存到Drop判定后再决定保留或回收
    self._ReleasedDragClone = cloneObj
end

-- 起拖：保护源工位不被裁剪回收，否则出屏后会经ResetDraggable误发一次落点
---@param fromKey number 拖动源工位复合键
function XUiSkyTowerCommon:OnWorkPosDragBegin(fromKey)
    self._DragCanceled = false
    self._Workbench:SetProtectedWorkPos(fromKey)
    self._Control:BeginDragEdgeScroll()
    self:EachWorkBenchGrid(function(grid)
        grid:RefreshDragSourceFaded(fromKey)
        grid:RefreshDropDisable(fromKey)
    end)
    self:_NotifyDragState(fromKey, self._DragContext:GetHoverZoneId())
end

--先停滚动，源工位与副本的显示交给随后到来的Drop处理
function XUiSkyTowerCommon:OnWorkPosDragEnd()
    self._Control:EndDragEdgeScroll()
end

--落空、交换完成或界面关闭后统一还原交互表现
function XUiSkyTowerCommon:FinishWorkPosDrag()
    self._Workbench:SetProtectedWorkPos(nil)
    self:EachWorkBenchGrid(function(grid)
        grid:RefreshDragSourceFaded(nil)
        grid:RefreshDropDisable(nil)
        grid:RefreshDropHover(nil, false)
    end)
    self:_NotifyDragState(nil, nil)
    local pending = self._DragPendingGridShow
    self._DragPendingGridShow = nil
    -- 上下文此刻已是非拖动态，补刷不会再被挂起；作废的拖动不补刷，交给界面重开时的RefreshView
    if pending ~= nil and not self._DragCanceled then
        self:Refresh3DGridShow(pending)
    end
end

-- 指针贴近屏幕上下边缘时同步滚动镜头，屏幕高度属UI环境量，由这里传给Control
function XUiSkyTowerCommon:UpdateDragEdgeScroll()
    if not self:IsDragging() then
        return
    end
    local _, pointerY = self._DragContext:GetPointerScreenXY()
    self._Control:UpdateDragEdgeScroll(pointerY, CS.XUiManager.RealScreenHeight)
end

-- 镜头滚动会让在屏工位增减，落点表存的是格子Transform引用，增减后必须整表重建
-- 每帧无条件重建会产生垃圾，故只在工位真有变动时做
function XUiSkyTowerCommon:RefreshDragZonesIfDirty()
    if not self._Workbench:IsGridsDirty() then
        return
    end
    self._Workbench:ClearGridsDirty()
    if not self:IsDragging() then
        return
    end
    self:RefreshDropZones()
    local fromKey = self._DragContext:GetPayload()
    local toKey = self._DragContext:GetHoverZoneId()
    self:EachWorkBenchGrid(function(grid)
        grid:RefreshDragSourceFaded(fromKey)
        grid:RefreshDropDisable(fromKey)
        grid:RefreshDropHover(fromKey, grid:GetWorkPosKey() == toKey)
    end)
end

-- 界面隐藏或工位批量回收时作废本次拖动，避免回收路径误发一次换位协议
function XUiSkyTowerCommon:CancelWorkPosDrag()
    self._DragCanceled = true
    if self:IsDragging() then
        self._DragContext:End()
    elseif self:IsWorkPosSwapPending() or self._ReleasedDragClone then
        self:ClearWorkPosSwap()
    end
end

-- 悬浮工位变化
---@param fromKey number 拖动源工位复合键
---@param toKey number 悬浮的工位复合键，为空表示未悬浮在任何工位上
function XUiSkyTowerCommon:OnWorkPosDragHover(fromKey, toKey)
    self:EachWorkBenchGrid(function(grid)
        grid:RefreshDropHover(fromKey, grid:GetWorkPosKey() == toKey)
    end)
    self:_NotifyDragState(fromKey, toKey)
end

-- 抬手放下
---@param fromKey number 拖动源工位复合键
---@param toKey number 落点工位复合键，为空表示落空
function XUiSkyTowerCommon:OnWorkPosDrop(fromKey, toKey)
    if self._DragCanceled then
        self:ClearWorkPosSwap()
        return
    end
    if not XTool.IsNumberValid(fromKey) or not XTool.IsNumberValid(toKey) or fromKey == toKey then
        self:ClearWorkPosSwap()
        return
    end
    local fromFloorId, fromIndex = self._Control:ParseWorkPosKey(fromKey)
    local toFloorId, toIndex = self._Control:ParseWorkPosKey(toKey)
    local result = self._Control:CheckWorkPosDrop(fromFloorId, fromIndex, toFloorId, toIndex)
    if result ~= XMVCA.XSkyTower.DropCheckResult.Ok then
        XMVCA.XSkyTower:TipMsg(self._Control:GetClientConfigValue("WorkPosDropTip"))
        self:ClearWorkPosSwap()
        return
    end
    --只保留交换后的显示，不提前修改Model中的工位数据
    local pending = {}
    self._PendingWorkPosSwap = pending
    self._Workbench:BeginSwapWaiting(self._ReleasedDragClone, fromKey, toKey, self.ProductContainer)
    self._ReleasedDragClone = nil
    self._Workbench:SetProtectedWorkPos(nil)
    self:EachWorkBenchGrid(function(grid)
        grid:RefreshDropDisable(nil)
        grid:RefreshDropHover(nil, false)
    end)
    self._Control:RequestSwapWorkPos(fromFloorId, fromIndex, toFloorId, toIndex, nil, function()
        --关闭界面后旧回包不能清理新一轮拖动的副本
        if self._PendingWorkPosSwap == pending then
            self:ClearWorkPosSwap()
        end
    end)
end

function XUiSkyTowerCommon:ClearWorkPosSwap()
    self._PendingWorkPosSwap = nil
    if self._GuideWorkPosDrag then
        self._Workbench:RecycleDragClone(self._GuideWorkPosDrag.Clone)
        self._GuideWorkPosDrag = nil
    end
    self._Workbench:EndSwapWaiting()
    if self._ReleasedDragClone then
        self._Workbench:RecycleDragClone(self._ReleasedDragClone)
        self._ReleasedDragClone = nil
    end
    self:FinishWorkPosDrag()
end

-- 广播拖动状态，2D主界面据此刷新技能生效提示
function XUiSkyTowerCommon:_NotifyDragState(fromKey, toKey)
    local fromFloorId, fromIndex, toFloorId, toIndex
    if XTool.IsNumberValid(fromKey) then
        fromFloorId, fromIndex = self._Control:ParseWorkPosKey(fromKey)
    end
    if XTool.IsNumberValid(toKey) then
        toFloorId, toIndex = self._Control:ParseWorkPosKey(toKey)
    end
    XEventManager.DispatchEvent(XEventId.EVENT_SKY_TOWER_DRAG_STATE_CHANGE, fromFloorId, fromIndex, toFloorId, toIndex)
end
--endregion

--region 引导工位自动拖动
-- 引导只接收楼层Id_工位序号
function XUiSkyTowerCommon:_ParseGuideWorkPos(position)
    if type(position) ~= "string" then
        return nil
    end
    local floorId, index = string.match(position, "^([1-9]%d*)_([1-9]%d*)$")
    return tonumber(floorId), tonumber(index)
end

-- 首版只处理已创建且在屏内的工位，不自动切层、滚镜头或等待格子异步创建。
---@return XUiGridSkyTower3DWorkBench|nil, UnityEngine.Vector3|nil, number|nil
function XUiSkyTowerCommon:_GetGuideWorkPosGrid(floorId, index)
    local grid = self._Workbench:GetWorkBench(floorId, index)
    if not grid or not grid:IsShow() then
        return nil
    end
    local workPos = self._Control:GetWorkPos(floorId, index)
    if not workPos then
        return nil
    end
    local position = grid.Transform.position
    local screenPoint = CS.UnityEngine.RectTransformUtility.WorldToScreenPoint(CS.XUiManager.Instance.UiCamera, position)
    local screen = CS.UnityEngine.Screen
    if screenPoint.x < 0 or screenPoint.x > screen.width or screenPoint.y < 0 or screenPoint.y > screen.height then
        return nil
    end
    return grid, position, workPos.CharacterId or 0
end

---@param fromPosition string 起点，格式：楼层Id_工位序号，工位从1开始
---@param toPosition string 终点，格式同起点，例如2_1到1_3
function XUiSkyTowerCommon:OnGuideDragWorkPos(fromPosition, toPosition)
    if self:IsDragging() or self:IsWorkPosSwapPending() then
        return
    end
    if self._IsHideView or XTool.UObjIsNil(self.GameObject) or not self.GameObject.activeInHierarchy or XTool.UObjIsNil(self.ProductContainer) then
        XLog.Error("通天塔引导工位拖动失败：楼层界面未显示")
        return
    end
    local fromGrid, fromWorldPosition, fromCharacterId = self:_GetGuideWorkPosGrid(self:_ParseGuideWorkPos(fromPosition))
    local toGrid, _, toCharacterId = self:_GetGuideWorkPosGrid(self:_ParseGuideWorkPos(toPosition))
    if not fromGrid or not toGrid or fromGrid == toGrid or not fromGrid:CanDrag() then
        XLog.Error(string.format("通天塔引导工位拖动失败：%s -> %s；坐标须为楼层Id_工位序号，起终点须不同且在屏内，起点须有角色", fromPosition, toPosition))
        return
    end
    if self._Control:CheckWorkPosDrop(fromGrid.FloorId, fromGrid.Index, toGrid.FloorId, toGrid.Index) ~= XMVCA.XSkyTower.DropCheckResult.Ok then
        XMVCA.XSkyTower:TipMsg(self._Control:GetClientConfigValue("WorkPosDropTip"))
        return
    end
    local fromKey, toKey = fromGrid:GetWorkPosKey(), toGrid:GetWorkPosKey()
    local cloneTransform, clone = self._Workbench:CreateDragClone(fromKey, self.ProductContainer)
    clone:SetSwapWaiting(true)
    cloneTransform.position = fromWorldPosition
    self._DragCanceled = false
    self._GuideWorkPosDrag = {
        FromKey = fromKey,
        ToKey = toKey,
        FromFloorId = fromGrid.FloorId,
        FromIndex = fromGrid.Index,
        ToFloorId = toGrid.FloorId,
        ToIndex = toGrid.Index,
        FromCharacterId = fromCharacterId,
        ToCharacterId = toCharacterId,
        Clone = clone,
        Elapsed = 0,
    }
    self:EachWorkBenchGrid(function(grid)
        -- CanDrag只在按下时校验，清掉引导前已按下但尚未起拖的手势。
        grid:ResetDraggable()
        grid:RefreshDragSourceFaded(fromKey)
        grid:RefreshDropDisable(fromKey)
        grid:RefreshDropHover(fromKey, grid == toGrid)
    end)
    self:_NotifyDragState(fromKey, toKey)
end

---@param deltaTime number 不受时间缩放影响的帧间隔，单位秒
function XUiSkyTowerCommon:UpdateGuideWorkPosDrag(deltaTime)
    local drag = self._GuideWorkPosDrag
    if not drag then
        return
    end
    local fromGrid, fromPosition, fromCharacterId = self:_GetGuideWorkPosGrid(drag.FromFloorId, drag.FromIndex)
    local toGrid, toPosition, toCharacterId = self:_GetGuideWorkPosGrid(drag.ToFloorId, drag.ToIndex)
    if not fromGrid or not toGrid or XTool.UObjIsNil(self.ProductContainer) or XTool.UObjIsNil(drag.Clone.Transform) or fromCharacterId ~= drag.FromCharacterId or toCharacterId ~= drag.ToCharacterId then
        XLog.Error("通天塔引导工位拖动已取消：起终点离屏、被回收或角色发生变化")
        self:CancelWorkPosDrag()
        return
    end
    if deltaTime <= 0 then
        return
    end
    drag.Elapsed = math.min(drag.Elapsed + deltaTime, GuideWorkPosDragDuration)
    drag.Clone.Transform.position = CS.UnityEngine.Vector3.Lerp(fromPosition, toPosition, drag.Elapsed / GuideWorkPosDragDuration)
    if drag.Elapsed < GuideWorkPosDragDuration then
        return
    end
    -- 只交接表现，数据仍由正常落点校验、换位协议与回包更新；失败也走统一回收。
    self._GuideWorkPosDrag = nil
    self._ReleasedDragClone = drag.Clone
    self:OnWorkPosDrop(drag.FromKey, drag.ToKey)
end
--endregion

return XUiSkyTowerCommon
