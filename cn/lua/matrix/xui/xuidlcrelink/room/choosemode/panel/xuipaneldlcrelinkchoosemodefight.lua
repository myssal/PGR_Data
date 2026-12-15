local XUiDlcRelinkBubbleTip = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkBubbleTip")
local XUiGridDlcRelinkChooseModeBossLayout = require("XUi/XUiDlcRelink/Room/ChooseMode/Grid/XUiGridDlcRelinkChooseModeBossLayout")
local XUiPanelDlcRelinkChooseModeFightDetail = require("XUi/XUiDlcRelink/Room/ChooseMode/Panel/XUiPanelDlcRelinkChooseModeFightDetail")

---@class XUiPanelDlcRelinkChooseModeFight : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkChooseMode
---@field PanelProfitUpgradeDetail UiObject
---@field Content UnityEngine.RectTransform
local XUiPanelDlcRelinkChooseModeFight = XClass(XUiNode, "XUiPanelDlcRelinkChooseModeFight")

function XUiPanelDlcRelinkChooseModeFight:OnStart()
    self.GridBossLayout.gameObject:SetActiveEx(false)

    ---@type XUiGridDlcRelinkChooseModeBossLayout[]
    self.LayoutGridList = {}
    ---@type number[] 当前选中的关卡Id列表（单选模式下最多1个）
    self.CurSelectLevelIds = {}
    -- 是否多选模式
    self.IsMultiMode = false

    self:RegisterUiEvents()
    self:InitScrollView()
end

function XUiPanelDlcRelinkChooseModeFight:OnDisable()
    XUiDlcRelinkBubbleTip.HidePanel(self.PanelProfitUpgradeDetail)
    XUiDlcRelinkBubbleTip.HidePanel(self.PanelFightRewardDetail)
end

function XUiPanelDlcRelinkChooseModeFight:Refresh()
    self:SyncSelectState()
    self:RecordSelectLevelViewed()
    self:RefreshBossLayout()
    self:RefreshModeState()
    self:RefreshSelectState()
    self:RefreshPanelFightDetail()

    XScheduleManager.ScheduleNextFrame(function()
        self:ResetScrollState()
    end)
end

function XUiPanelDlcRelinkChooseModeFight:SyncSelectState()
    if self._Control:IsCasualRoomSubMode() then
        self.CurSelectLevelIds = XTool.CloneEx(self._Control:GetCurrentSelectLevelIds())
    else
        self.CurSelectLevelIds = {}
    end
    self.IsMultiMode = #self.CurSelectLevelIds > 1
end

-- 记录已选中关卡为已查看
function XUiPanelDlcRelinkChooseModeFight:RecordSelectLevelViewed()
    for _, levelId in ipairs(self.CurSelectLevelIds) do
        self._Control:RecordLevelViewed(levelId)
    end
end

--region 章节列
function XUiPanelDlcRelinkChooseModeFight:RefreshBossLayout()
    local chapterIds = self._Control:GetActivityNormalChapterIds()
    if XTool.IsTableEmpty(chapterIds) then
        XLog.Error("XUiPanelDlcRelinkChooseModeFight:RefreshBossLayout error: chapterIds is empty")
        return
    end
    for index, chapterId in ipairs(chapterIds) do
        local grid = self.LayoutGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridBossLayout, self.Content)
            grid = XUiGridDlcRelinkChooseModeBossLayout.New(go, self)
            self.LayoutGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(chapterId)
    end
    for index = #chapterIds + 1, #self.LayoutGridList do
        local grid = self.LayoutGridList[index]
        if grid then
            grid:Close()
        end
    end
end

---@param grid XUiGridDlcRelinkChooseModeBoss
function XUiPanelDlcRelinkChooseModeFight:OnBossGridClick(grid)
    local levelId = grid:GetLevelId()
    -- 未解锁提示
    local isUnlock, desc = self._Control:CheckLevelUnlock(levelId)
    if not isUnlock then
        self._Control:OpenCommonTipMsg(desc)
        return
    end

    if self.IsMultiMode then
        -- 多选：勾选/取消
        local isContain, index = table.contains(self.CurSelectLevelIds, levelId)
        if isContain then
            table.remove(self.CurSelectLevelIds, index)
        else
            table.insert(self.CurSelectLevelIds, levelId)
        end
        self:RefreshSelectState()
    else
        -- 单选：切换选中并刷新详情
        if self.CurSelectLevelIds[1] == levelId then
            return
        end
        self.CurSelectLevelIds = { levelId }
        self:RefreshSelectState()
        self:RefreshPanelFightDetail()
        -- 滚动列表
        self:ScrollToSelectGrid(grid)
    end
    -- 记录关卡点击
    self._Control:RecordLevelViewed(levelId)
    -- 刷新红点
    grid:RefreshRedPoint()
end

function XUiPanelDlcRelinkChooseModeFight:RefreshSelectState()
    for _, layoutNode in pairs(self.LayoutGridList) do
        layoutNode:SetSelect(self.CurSelectLevelIds, self.IsMultiMode)
    end
    local selectCount = #self.CurSelectLevelIds
    local nameFormat = self._Control:GetClientConfig("ChooseModeConfirmBtnName")
    local btnName = XUiHelper.FormatText(nameFormat, selectCount)
    self.BtnChooseConfirm:SetNameByGroup(0, btnName)

    self.BtnChooseConfirm:SetDisable(self.IsMultiMode and selectCount <= 0)
end
--endregion

--region 单/多选
function XUiPanelDlcRelinkChooseModeFight:RefreshModeState()
    self.BtnSelectMatch.gameObject:SetActiveEx(not self.IsMultiMode)
    self.BtnChooseConfirm.gameObject:SetActiveEx(self.IsMultiMode)
    self.BtnDelete.gameObject:SetActiveEx(self.IsMultiMode)
end
--endregion

--region 详情
function XUiPanelDlcRelinkChooseModeFight:RefreshPanelFightDetail()
    if not self.PanelFightDetailNode then
        ---@type XUiPanelDlcRelinkChooseModeFightDetail
        self.PanelFightDetailNode = XUiPanelDlcRelinkChooseModeFightDetail.New(self.PanelFightDetail, self)
    end
    -- 详情面板仅单选显示
    local levelId = 0
    if not self.IsMultiMode then
        levelId = self.CurSelectLevelIds[1] or 0
    end
    if XTool.IsNumberValid(levelId) then
        self.PanelFightDetailNode:Open()
        self.PanelFightDetailNode:Refresh(levelId)
    else
        self.PanelFightDetailNode:Close()
    end
end

-- 取消当前选中的关卡
---@return boolean 是否播放了回弹动画
function XUiPanelDlcRelinkChooseModeFight:CancelSelectLevel()
    if XTool.IsTableEmpty(self.CurSelectLevelIds) then
        return false
    end
    self.CurSelectLevelIds = {}
    self:RefreshSelectState()
    self:RefreshPanelFightDetail()
    -- 滚动容器回弹
    return self:ScrollRectRollBack()
end
--endregion

--region 选中关卡滚动定位
function XUiPanelDlcRelinkChooseModeFight:InitScrollView()
    self.ScrollDuration = self._Control:GetTonumberClientConfig("ChooseModeFightScrollDuration")
    -- 停靠位与免滚区间（Viewport 坐标系）
    self.ScrollTargetX = self._Control:GetTonumberClientConfig("ChooseModeFightScrollTargetX")
    self.ScrollMaxX = self._Control:GetTonumberClientConfig("ChooseModeFightScrollMaxX")
    self.ScrollMinX = self._Control:GetTonumberClientConfig("ChooseModeFightScrollMinX")
    self.ScrollRect = self.PanelViewBoss
    if XTool.UObjIsNil(self.ScrollRect) then
        return
    end
    -- 卡片上的按钮会截走事件，点空白处才取消选中
    CsXUiHelper.RegisterClickEvent(self.ScrollRect, handler(self, self.OnScrollRectClick))
    -- 定位期间是 Unrestricted，能拖出边界且松手不回弹，拖拽也要取消选中
    local dragProxy = self.ScrollRect.gameObject:AddComponent(typeof(CS.XUguiDragProxy))
    dragProxy:RegisterHandler(handler(self, self.OnDragProxy))
end

-- 只有单选模式选中了关卡才有滚动
function XUiPanelDlcRelinkChooseModeFight:IsScrollSelectValid()
    return not XTool.UObjIsNil(self.ScrollRect) and not self.IsMultiMode and not XTool.IsTableEmpty(self.CurSelectLevelIds)
end

-- 取当前单选选中的关卡卡片，多选/未选中返回 nil
---@return XUiGridDlcRelinkChooseModeBoss
function XUiPanelDlcRelinkChooseModeFight:GetSelectBossGrid()
    if not self:IsScrollSelectValid() then
        return nil
    end
    local levelId = self.CurSelectLevelIds[1]
    for _, layoutGrid in pairs(self.LayoutGridList) do
        if layoutGrid:IsNodeShow() then
            local grid = layoutGrid:GetBossGridByLevelId(levelId)
            if grid then
                return grid
            end
        end
    end
    return nil
end

function XUiPanelDlcRelinkChooseModeFight:OnScrollRectClick()
    if not self:IsScrollSelectValid() then
        return
    end
    self:CancelSelectLevel()
end

-- dragType：0=BeginDrag 1=Drag 2=EndDrag
function XUiPanelDlcRelinkChooseModeFight:OnDragProxy(dragType)
    if dragType == 0 then
        self:OnScrollRectBeginDrag()
    elseif dragType == 2 then
        self:OnScrollRectEndDrag()
    end
end

function XUiPanelDlcRelinkChooseModeFight:OnScrollRectBeginDrag()
    if not self:IsScrollSelectValid() then
        return
    end
    -- 播了回弹动画就禁用容器作废本次拖拽，避免动画与 ScrollRect 抢同一个 Content
    if self:CancelSelectLevel() then
        self.ScrollRect.enabled = false
    end
end

function XUiPanelDlcRelinkChooseModeFight:OnScrollRectEndDrag()
    if XTool.UObjIsNil(self.ScrollRect) then
        return
    end
    self.ScrollRect.enabled = true
end

---@param grid XUiGridDlcRelinkChooseModeBoss
function XUiPanelDlcRelinkChooseModeFight:ScrollToSelectGrid(grid)
    if XTool.UObjIsNil(self.ScrollRect) then
        return
    end
    -- 卡片嵌在章节列里，换算到 Content 局部坐标
    local gridX = self.Content:InverseTransformPoint(grid.Transform.position).x
    -- Content 是 Viewport 的直接子物体，相加即卡片在 Viewport 下的横坐标
    local gridViewX = self.Content.localPosition.x + gridX
    -- 已在允许区间内，无需滚动
    if gridViewX >= self.ScrollMinX and gridViewX <= self.ScrollMaxX then
        return
    end
    -- 自由移动
    self.ScrollRect.movementType = CS.UnityEngine.UI.ScrollRect.MovementType.Unrestricted
    self:PlayScrollViewMove(self.ScrollTargetX - gridX)
end

-- 滚动容器回弹，把 Unrestricted 期间越界的 Content 拉回边界
---@return boolean 是否播放了回弹动画
function XUiPanelDlcRelinkChooseModeFight:ScrollRectRollBack()
    if XTool.UObjIsNil(self.ScrollRect) then
        return false
    end
    local viewport = self.ScrollRect.viewport
    if XTool.UObjIsNil(viewport) then
        return false
    end
    -- localPosition 加上自身 rect 边界，即 Content 在 Viewport 下的范围
    local viewRect = viewport.rect
    local contentRect = self.Content.rect
    local curPosX = self.Content.localPosition.x
    local leftX = curPosX + contentRect.xMin
    local rightX = curPosX + contentRect.xMax

    local offsetX = 0
    if contentRect.width <= viewRect.width or leftX > viewRect.xMin then
        -- 内容比可视区窄，或左边露白：左对齐
        offsetX = viewRect.xMin - leftX
    elseif rightX < viewRect.xMax then
        -- 右边露白：右对齐
        offsetX = viewRect.xMax - rightX
    end

    if offsetX == 0 then
        self.ScrollRect.movementType = CS.UnityEngine.UI.ScrollRect.MovementType.Elastic
        return false
    end

    self:PlayScrollViewMove(curPosX + offsetX, true)
    return true
end

---@param isRollBack boolean 是否回弹（回弹结束后恢复 Elastic）
function XUiPanelDlcRelinkChooseModeFight:PlayScrollViewMove(tarPosX, isRollBack)
    local tarPos = self.Content.localPosition
    tarPos.x = tarPosX
    XLuaUiManager.SetMask(true, self.Parent.Name)
    self:DoMove(self.Content, tarPos, self.ScrollDuration, XUiHelper.EaseType.Sin, function()
        if isRollBack then
            self.ScrollRect.movementType = CS.UnityEngine.UI.ScrollRect.MovementType.Elastic
        end
        XLuaUiManager.SetMask(false, self.Parent.Name)
    end)
end

-- 进入界面时，单选模式下如果有选中关卡就滚动到它，否则恢复 Elastic
function XUiPanelDlcRelinkChooseModeFight:ResetScrollState()
    if XTool.UObjIsNil(self.ScrollRect) then
        return
    end
    local grid = self:GetSelectBossGrid()
    if grid then
        self:ScrollToSelectGrid(grid)
    else
        self.ScrollRect.enabled = true
        self.ScrollRect.movementType = CS.UnityEngine.UI.ScrollRect.MovementType.Elastic
    end
end
--endregion

--region 按钮相关
function XUiPanelDlcRelinkChooseModeFight:RegisterUiEvents()
    self.BtnSelectMatch:AddEventListener(handler(self, self.OnBtnSelectMatchChange))
    self.BtnChooseConfirm:AddEventListener(handler(self, self.OnBtnChooseConfirmClick))
    self.BtnDelete:AddEventListener(handler(self, self.OnBtnDeleteClick))
    XUiDlcRelinkBubbleTip.InitPanel(self.PanelFightRewardDetail)
    XUiDlcRelinkBubbleTip.InitPanel(self.PanelProfitUpgradeDetail)
end

-- 多选/单选模式切换
function XUiPanelDlcRelinkChooseModeFight:OnBtnSelectMatchChange()
    self.IsMultiMode = true
    self.CurSelectLevelIds = {}
    self:RefreshModeState()
    self:RefreshSelectState()
    self:RefreshPanelFightDetail()
end

-- 多选确认
function XUiPanelDlcRelinkChooseModeFight:OnBtnChooseConfirmClick()
    if XTool.IsTableEmpty(self.CurSelectLevelIds) then
        self._Control:OpenCommonTipText("ChooseModeLevelEmptyTip")
        return
    end
    table.sort(self.CurSelectLevelIds)
    self.Parent:ConfirmSelectLevelIds(self.CurSelectLevelIds, XEnumConst.DlcRelink.RoomSubMode.Casual)
end

function XUiPanelDlcRelinkChooseModeFight:OnBtnDeleteClick()
    self.IsMultiMode = false
    self.CurSelectLevelIds = {}
    self:RefreshModeState()
    self:RefreshSelectState()
end
--endregion

--region 气泡详情
---@param targetTransform UnityEngine.RectTransform
function XUiPanelDlcRelinkChooseModeFight:OnShowFightRewardDetail(targetTransform)
    XUiDlcRelinkBubbleTip.ShowFloat(self.PanelFightRewardDetail, targetTransform)
end

---@param targetTransform UnityEngine.RectTransform
function XUiPanelDlcRelinkChooseModeFight:OnShowProfitUpgradeDetail(targetTransform)
    local title = self._Control:GetClientConfig("ChooseModeProfitUpgradeDetail", 1)
    local desc = self._Control:GetClientConfig("ChooseModeProfitUpgradeDetail", 2)
    self.PanelProfitUpgradeDetail:GetObject("TxtName").text = title
    self.PanelProfitUpgradeDetail:GetObject("TxtDesc").text = XUiHelper.ReplaceTextNewLine(desc)
    XUiDlcRelinkBubbleTip.ShowFloat(self.PanelProfitUpgradeDetail, targetTransform)
end
--endregion

return XUiPanelDlcRelinkChooseModeFight
