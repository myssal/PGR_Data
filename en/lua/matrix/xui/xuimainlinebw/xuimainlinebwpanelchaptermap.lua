---@class XUiMainLineBWPanelChapterMap : XUiNode
---@field private _Control XMainLineBWControl
---@field StageNodeGridList XUiMainLineBWGridStageNode[] 按地图节点序号排列的关卡界面
---@field private StageNodeIndexByStageId table<number, number> 实际关卡 ID 对应的节点序号
---@field private _IsInitialized boolean 地图是否完成初始化
---@field private _IsStageFocusListening boolean|nil 是否已订阅关卡聚焦请求
---@field private _ChapterRuleAnimation XUiMainLineBWChapterAnimationController|nil
---@field private _ChapterScrollEnd number 地图最右时的横向滚动距离
---@field private _ChapterProgressMaxNodeIndex number|nil Progress 的最远可取帧节点；只在关卡刷新时查询
---@field private _ChapterIdleSoundByOwner table<table, string>
---@field private _ChapterIdleSoundRefCount table<string, number>
---@field private _HasOpenedChapterMap boolean|nil 地图是否已有可恢复的位置
---@field private _PlayChapterAnimationEnter boolean|nil 本次打开由章节页显式请求入场
---@field private _PendingChallengeClearStageId number 本次回图内的待播关卡，0 表示没有待播关卡
---@field private _IsChapterRuleLocating boolean|nil 直接定位期间屏蔽滚动判定
---@field private _ChapterDrag XMainLineBWChapterMapDrag|nil 本次拖动和松手后的待结算状态
---@field private _ChapterFocus XMainLineBWChapterMapFocus|nil 当前程序聚焦或拖动吸附
---@field private _ChapterDragWidget CS.XUiWidget|nil
---@field private _ChapterBeginDragListener fun(eventData: UnityEngine.EventSystems.PointerEventData)|nil
---@field private _ChapterEndDragListener fun(eventData: UnityEngine.EventSystems.PointerEventData)|nil
---@field private _ChapterFocusDuration number 区域聚焦时长
---@field private _ChapterFocusMaskKey string 区域聚焦遮罩
---@field private _ScrollValueChangedListener fun(position: UnityEngine.Vector2)|nil
local XUiMainLineBWPanelChapterMap = XClass(XUiNode, "XUiMainLineBWPanelChapterMap", true)

XClassPartialRequire("XUi/XUiMainLineBW/ChapterMapPartial/XUiMainLineBWPanelChapterMapBackground", "XUiMainLineBWPanelChapterMap")
XClassPartialRequire("XUi/XUiMainLineBW/ChapterMapPartial/XUiMainLineBWPanelChapterMapPresentation", "XUiMainLineBWPanelChapterMap")
XClassPartialRequire("XUi/XUiMainLineBW/ChapterMapPartial/XUiMainLineBWPanelChapterMapAnimation", "XUiMainLineBWPanelChapterMap")
XClassPartialRequire("XUi/XUiMainLineBW/ChapterMapPartial/XUiMainLineBWPanelChapterMapMotion", "XUiMainLineBWPanelChapterMap")

--- 初始化章节地图，并保存跳关、恢复定位和打开详情状态。
---@param chapterId number 当前章节标识
---@param skipStageId number|nil 需要优先定位的关卡标识
---@param lastClickStageId number|nil 上次点击的关卡标识
---@param isOpenStageDetail boolean|nil 定位后是否打开关卡详情
---@param playEnter boolean|nil 本次为新进图或切章
function XUiMainLineBWPanelChapterMap:OnStart(chapterId, skipStageId, lastClickStageId, isOpenStageDetail, playEnter)
    local chapterConfig = self._Control.ChapterControl:GetChapterConfig(chapterId)
    self.ChapterId = chapterId
    self.MainId = chapterConfig.MainId
    self.SkipStageId = skipStageId
    self.LastClickStageId = lastClickStageId
    self.IsOpenStageDetail = isOpenStageDetail
    self._PlayChapterAnimationEnter = playEnter
    self.StageNodeGridList = {}
    self.StageNodeIndexByStageId = {}
    self.BgIndex = 0
    self.StagePosXs = {}
    self._IsInitialized = false
    self._PendingChallengeClearStageId = 0

    self:InitUi()
    if not self:InitStageNodes(chapterConfig) then
        return
    end
    self:InitBgChange()
    self:InitPaneBgList()
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelStageContent)
    self._ChapterScrollEnd = math.max(0, self.PanelStageContent.rect.width - self.ViewPort.rect.width)
    self:InitChapterAnimation()
    self:RegisterUiEvents()

    self:InitComponents()
    self._IsInitialized = true
    self:OnCustomStart()
end

---缓存实例重新打开时，由章节页更新一次性的入场请求。
---@param playEnter boolean
function XUiMainLineBWPanelChapterMap:SetChapterAnimationEntry(playEnter)
    self._PlayChapterAnimationEnter = playEnter
end

--- 每次显示时先刷新和定位，再处理本次回图的胜利动效。
function XUiMainLineBWPanelChapterMap:OnEnable()
    if not self._IsInitialized then
        return
    end

    self._Control:AddEventListener(self._Control.EventIds.FOCUS_STAGE, self.FocusStageByStageId, self)
    self._IsStageFocusListening = true
    self:RefreshStageNodes()
    self:RefreshBgs()

    local playEnter = self._PlayChapterAnimationEnter == true
    self._PlayChapterAnimationEnter = nil
    local pendingStageId = self._Control.ChapterControl:TakePendingChallengeClearStageId(self.ChapterId)
    local stageNodeIndex, detailStageId = self:_ResolveOpenTarget(playEnter, pendingStageId)
    if pendingStageId ~= 0 then
        local pendingNodeIndex = self:GetStageNodeIndexByStageId(pendingStageId)
        -- 直开详情或跳到别的节点时，本次回图不播放胜利动效。
        if detailStageId or pendingNodeIndex ~= stageNodeIndex then
            pendingStageId = 0
        end
    end
    if stageNodeIndex ~= 0 and not self:LocateToStageNode(stageNodeIndex) then
        detailStageId = nil
        pendingStageId = 0
    end
    self._PendingChallengeClearStageId = pendingStageId

    self.SkipStageId = nil
    self.LastClickStageId = nil
    self.IsOpenStageDetail = nil
    local shouldPlayEnter = playEnter and detailStageId == nil
    self:StartChapterAnimation(shouldPlayEnter)
    self._HasOpenedChapterMap = true
    self:OnCustomEnable()
    if detailStageId then
        local stageNode = self.StageNodeGridList[stageNodeIndex]
        self:TryOpenStageDetail(stageNode.StageNodeData, detailStageId)
    else
        self:_TryPlayChallengeClearAnimations()
    end
end

--- 首次回图期间，等地图可见且目标已同步为通关，再消费一次播放机会。
function XUiMainLineBWPanelChapterMap:_TryPlayChallengeClearAnimations()
    local pendingStageId = self._PendingChallengeClearStageId
    if pendingStageId == 0 or not self.GameObject.activeInHierarchy then
        return
    end

    local stageNodeIndex = self:GetStageNodeIndexByStageId(pendingStageId)
    local stageNode = self.StageNodeGridList[stageNodeIndex]
    local nodeViewX = self.PanelStageContent.anchoredPosition.x + stageNode.ParentGo.anchoredPosition.x
    if nodeViewX < 0 or nodeViewX > self.ViewPort.rect.width then
        -- 等数据时已移开视野，本次不补播，也不移动玩家当前视野。
        self._PendingChallengeClearStageId = 0
        return
    end
    if not stageNode.GameObject.activeInHierarchy or not stageNode:IsPass() then
        return
    end
    self._PendingChallengeClearStageId = 0
    stageNode:PlayChallengeClearAnimations()
end

--- 选择进图目标，显式跳转优先，其次定位本次胜利关卡。
---@param playEnter boolean 章节页是否请求入场
---@param pendingStageId number 本次胜利退出后待展示的关卡，0 表示没有待播关卡
---@return number stageNodeIndex 0 表示不定位
---@return number|nil detailStageId 请求直开的实际关卡 ID，定位成功后才打开
function XUiMainLineBWPanelChapterMap:_ResolveOpenTarget(playEnter, pendingStageId)
    local stageId = self.SkipStageId
    local detailStageId
    if stageId then
        if self.IsOpenStageDetail then
            detailStageId = stageId
        end
    elseif pendingStageId ~= 0 then
        stageId = pendingStageId
    elseif self._HasOpenedChapterMap and not playEnter then
        return 0
    elseif self._Control.ChapterControl:IsChapterPassed(self.ChapterId) then
        stageId = self.LastClickStageId or self._Control.StageControl:GetLastPassStage(self.ChapterId)
    else
        return self._Control.StageControl:GetChapterRecommendedStageNodeIndex(self.ChapterId)
    end

    if stageId == 0 then
        return 0
    end
    local stageNodeIndex = self:GetStageNodeIndexByStageId(stageId)
    if not stageNodeIndex then
        XLog.Error(string.format("关卡%s不属于章节%s", stageId, self.ChapterId))
        return 0
    end
    return stageNodeIndex, detailStageId
end

---地图隐藏时停止播放和移动，解除只在显示期间使用的聚焦监听。
function XUiMainLineBWPanelChapterMap:OnDisable()
    if not self._IsInitialized then
        return
    end

    self._PendingChallengeClearStageId = 0
    self:_StopChapterMapActivity()
    self:OnCustomDisable()
    self:_RemoveStageFocusListener()
end

---销毁可直接发生在地图显示期间，因此需独立完成停播、移动取消和监听清理。
function XUiMainLineBWPanelChapterMap:OnDestroy()
    self._PendingChallengeClearStageId = 0
    self:_RemoveStageFocusListener()
    -- XUiNode 会先销毁子节点，定制清理不能依赖子节点仍然有效。
    if self._IsInitialized then
        self:_StopChapterMapActivity()
        self:OnCustomDestroy()
    end
    self:ReleaseChapterMapMotion()
    local scrollListener = self._ScrollValueChangedListener
    self._ScrollValueChangedListener = nil
    if scrollListener and not XTool.UObjIsNil(self.ScrollRect) then
        self.ScrollRect.onValueChanged:RemoveListener(scrollListener)
    end
    self._ChapterRuleAnimation = nil
    self._IsInitialized = nil
    self.ChapterId = nil
    self.MainId = nil
    self.StageNodeGridList = nil
    self.StageNodeIndexByStageId = nil
    self.BgIndex = nil
    self.StagePosXs = nil
end

---使当前动画回调和移动计时器失效；停用后再销毁也可以重复执行。
function XUiMainLineBWPanelChapterMap:_StopChapterMapActivity()
    self:StopChapterAnimation()
    self:CancelChapterMapMotion()
end

---只解绑本实例已注册的聚焦监听，避免停用后销毁时重复解绑。
function XUiMainLineBWPanelChapterMap:_RemoveStageFocusListener()
    if self._IsStageFocusListening then
        self._IsStageFocusListening = false
        self._Control:RemoveEventListener(self._Control.EventIds.FOCUS_STAGE, self.FocusStageByStageId, self)
    end
end

--- 章节定制初始化钩子。
function XUiMainLineBWPanelChapterMap:OnCustomStart()
end

--- 章节定制启用钩子。
function XUiMainLineBWPanelChapterMap:OnCustomEnable()
end

--- 章节定制禁用钩子。
function XUiMainLineBWPanelChapterMap:OnCustomDisable()
end

--- 章节定制销毁钩子。
function XUiMainLineBWPanelChapterMap:OnCustomDestroy()
end

---取得地图滚动组件，并隐藏 Content 直属节点，由各功能按显示条件开启。
function XUiMainLineBWPanelChapterMap:InitUi()
    self.ScrollRect = self.ScrollRect or XUiHelper.TryGetComponent(self.Transform, "PaneStageList", "ScrollRect")
    self.ViewPort = self.ViewPort or XUiHelper.TryGetComponent(self.Transform, "PaneStageList/ViewPort", "RectTransform")
    self.PanelStageContent = self.PanelStageContent or XUiHelper.TryGetComponent(self.Transform, "PaneStageList/ViewPort/PanelStageContent", "RectTransform")
    self.LocateOffsetX = self.ScrollRect.viewport.rect.width * 0.5
    -- Content 直属节点默认隐藏，由所属功能按配置和显示条件开启。
    for childIndex = 0, self.PanelStageContent.childCount - 1 do
        local child = self.PanelStageContent:GetChild(childIndex)
        child.gameObject:SetActiveEx(false)
    end
end

---按章节配置建立留言和分区组件，再初始化依赖分区的滚动监听。
function XUiMainLineBWPanelChapterMap:InitComponents()
    if self._Control.MessageControl:CheckChapterHasMessage(self.ChapterId) then
        local XUiMainLineBWPanelMessageCom = require("XUi/XUiMainLineBW/Component/UiMainLineBWPanelMessageCom/XUiMainLineBWPanelMessageCom")
        self._MessageCom = XUiMainLineBWPanelMessageCom.New(self.GameObject, self, self.ChapterId, self.MainId)
    end

    if self._Control.UiStageAreaControl:CheckChapterHasAreaGroup(self.ChapterId) then
        local XUiMainLineBWStageAreaCom = require("XUi/XUiMainLineBW/Component/UiMainLineBWStageAreaCom/XUiMainLineBWStageAreaCom")
        self._StageAreaCom = XUiMainLineBWStageAreaCom.New(self.GameObject, self, self.ChapterId)
    end
    self:InitChapterMapMotion()
end

---注册地图实例的 ScrollRect 位置回调，销毁时解绑。
function XUiMainLineBWPanelChapterMap:RegisterUiEvents()
    self._ScrollValueChangedListener = handler(self, self.OnScrollRectValueChanged)
    self.ScrollRect.onValueChanged:AddListener(self._ScrollValueChangedListener)
end

---滚动期间动画和关卡特效共用实际视野中心节点，背景仍按自己的阈值切换。
function XUiMainLineBWPanelChapterMap:OnScrollRectValueChanged()
    self:CheckChangeBg()
    local scrollX, nodeIndex = self:GetChapterMapPosition()
    self:RefreshChapterAnimation(scrollX, nodeIndex)
    self:RefreshViewCenterStageEffect(nodeIndex)
end

---读取当前滚动坐标和距视野中心最近的节点。同距离时取序号较小的节点。
---@return number scrollX 视口左缘在 Content 中的横坐标
---@return number nodeIndex 0 表示没有关卡节点
function XUiMainLineBWPanelChapterMap:GetChapterMapPosition()
    local scrollX = -self.PanelStageContent.anchoredPosition.x
    local centerX = scrollX + self.LocateOffsetX
    local nearestNode, nearestDistance = 0, math.huge
    for index, stageNode in ipairs(self.StageNodeGridList) do
        local nodeX = stageNode.ParentGo.anchoredPosition.x
        local distance = math.abs(nodeX - centerX)
        if distance < nearestDistance then
            nearestNode, nearestDistance = index, distance
        end
    end
    return scrollX, nearestNode
end

---异步播放结束时读取实际位置，避免使用上一帧的滚动结果。
---@return number nodeIndex
function XUiMainLineBWPanelChapterMap:GetCurrentViewCenterStageNodeIndex()
    local _, nodeIndex = self:GetChapterMapPosition()
    return nodeIndex
end

---空占位章无需创建关卡；普通章在所有 StageN 挂点齐全后才创建关卡界面。
---@param chapterConfig XTableBigWorldMainlineChapter 当前章节配置，用于判断空章及定位资源问题
---@return boolean isSuccess 是否可以继续初始化地图
function XUiMainLineBWPanelChapterMap:InitStageNodes(chapterConfig)
    local chapterStageCount = #chapterConfig.StageIds
    if chapterStageCount == 0 then
        return true
    end
    local stageNodeDataList = self._Control.StageControl:GetChapterStageNodeDataList(self.ChapterId)
    local stageNodeCount = #stageNodeDataList
    if stageNodeCount == 0 then
        XLog.Error(string.format(
            "[MainLineBW][章节地图初始化失败]关卡节点构建结果为空，MainId=%s，ChapterId=%s，ChapterStageCount=%s，StageNodeCount=%s，PrefabName=%s，IsUsingBytes=%s",
            tostring(self.MainId),
            tostring(self.ChapterId),
            tostring(chapterStageCount),
            tostring(stageNodeCount),
            tostring(chapterConfig.PrefabName),
            tostring(CS.XTableManager.IsUsingBytes())
        ))
        return false
    end

    local stageNodeTransforms = {}
    for stageNodeIndex, stageNodeData in ipairs(stageNodeDataList) do
        local stageNodeTransform = self:GetStageNodeTransform(stageNodeIndex)
        if not stageNodeTransform then
            local message = string.format(
                "[MainLineBW][章节地图初始化失败]Prefab缺少关卡挂点，MainId=%s，ChapterId=%s，PrefabName=%s，StageNodeIndex=%s，EntryStageId=%s，StageNodeCount=%s",
                tostring(self.MainId),
                tostring(self.ChapterId),
                tostring(chapterConfig.PrefabName),
                tostring(stageNodeIndex),
                tostring(stageNodeData.EntryStageId),
                tostring(stageNodeCount)
            )
            XLog.Error(message)
            return false
        end
        stageNodeTransforms[stageNodeIndex] = stageNodeTransform
    end

    local XUiMainLineBWGridStageNode = require("XUi/XUiMainLineBW/XUiMainLineBWGridStageNode")
    for stageNodeIndex, stageNodeData in ipairs(stageNodeDataList) do
        local parentGo = stageNodeTransforms[stageNodeIndex]
        local lineName = "Line" .. (stageNodeIndex - 1)
        local lineGo = self.PanelStageContent:Find(lineName)
        local commonStageCfg = self._Control.StageControl:GetCommonStageConfig(stageNodeData.EntryStageId)
        local uiName = commonStageCfg.StageGridStyle
        local prefabName = CS.XGame.ClientConfig:GetString(uiName)
        local prefab = parentGo:LoadPrefab(prefabName)

        parentGo.gameObject:SetActiveEx(true)
        local stageNodeGrid = XUiMainLineBWGridStageNode.New(prefab, self, stageNodeData, self.MainId, parentGo, lineGo, uiName)
        stageNodeGrid:Open()
        self.StageNodeGridList[stageNodeIndex] = stageNodeGrid
        for _, stageId in ipairs(stageNodeData.StageIds) do
            self.StageNodeIndexByStageId[stageId] = stageNodeIndex
        end
    end
    return true
end

--- 处理地图节点点击；分区组件可以先拦截并改为区域聚焦。
---@param stageNodeData XMainLineBWStageNodeData
function XUiMainLineBWPanelChapterMap:OnStageNodeClick(stageNodeData)
    if self._StageAreaCom and self._StageAreaCom:TryInterceptStageClick(stageNodeData.EntryStageId) then
        return
    end

    self:TryOpenStageDetail(stageNodeData)
end

--- 按地图节点序号打开关卡入口详情，沿用正常的解锁校验。
---@param stageNodeIndex number 地图节点序号
function XUiMainLineBWPanelChapterMap:OpenStageDetailByNodeIndex(stageNodeIndex)
    local stageNodeGrid = self.StageNodeGridList[stageNodeIndex]
    if stageNodeGrid then
        self:TryOpenStageDetail(stageNodeGrid.StageNodeData)
    end
end

--- 打开节点内的实际关卡；外部跳转可优先指定任意组内关卡。
---@param stageNodeData XMainLineBWStageNodeData
---@param preferredStageId number|nil
function XUiMainLineBWPanelChapterMap:TryOpenStageDetail(stageNodeData, preferredStageId)
    local isUnlocked, tips = self._Control.StageControl:IsStageNodeUnlocked(stageNodeData)
    if not isUnlocked then
        XUiManager.TipMsg(tips)
        return
    end

    local stageId = self._Control.StageControl:ResolveStageNodeOpenStageId(stageNodeData, preferredStageId)
    if not stageId then
        XLog.Error(string.format("MainLineBW关卡节点%s没有可打开的已解锁关卡", tostring(stageNodeData.EntryStageId)))
        return
    end

    self.Parent:RecordLastOpenedStage(stageId)
    self._Control:OpenStageDetailUi(stageId, self.ChapterId, self.MainId)
end

--- 更新关卡显示；只有本次回图仍在等待通关数据时，才尝试补播。
function XUiMainLineBWPanelChapterMap:OnStageDataUpdated()
    self:RefreshStageNodes()
    self:_TryPlayChallengeClearAnimations()
end

--- 刷新关卡入口及内容布局，保持当前地图位置。
function XUiMainLineBWPanelChapterMap:RefreshStageNodes()
    for _, stageNode in ipairs(self.StageNodeGridList) do
        stageNode:Refresh()
    end

    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelStageContent)
    local animation = self._ChapterRuleAnimation
    if animation and animation:HasProgress() then
        self._ChapterProgressMaxNodeIndex = self:GetMaxUnlockedStageNodeIndex()
    end
end

---获取实际关卡对应的地图节点下标；同组关卡返回相同下标。
---@param stageId number
---@return number|nil stageNodeIndex
function XUiMainLineBWPanelChapterMap:GetStageNodeIndexByStageId(stageId)
    return self.StageNodeIndexByStageId[stageId]
end

---直接定位并刷新背景、重设动画基线；这次位移不算滚动跨界。
---@param stageNodeIndex number 地图关卡节点序号；0 表示没有目标
---@return boolean isLocated 已处在目标位置也算定位成功
function XUiMainLineBWPanelChapterMap:LocateToStageNode(stageNodeIndex)
    if stageNodeIndex == 0 then
        return false
    end

    local targetX = self:_GetStageNodeCenterTargetX(stageNodeIndex)
    if not targetX then
        return false
    end
    self:CancelChapterMapMotion()
    self.ScrollRect:StopMovement()
    local clampedX = self:ClampChapterMapPosition(targetX)
    self._IsChapterRuleLocating = true
    self.PanelStageContent.anchoredPosition = CS.UnityEngine.Vector2(clampedX, self.PanelStageContent.anchoredPosition.y)
    self._IsChapterRuleLocating = false
    self:ResetChapterAnimationAtCurrentPosition()

    self:CheckChangeBg(true)
    return true
end

---优先使用 Grid 保存的挂点。初始化或背景需要没有对应 Grid 的 StageN 时，直接查 Prefab。
---@param stageNodeIndex number 地图关卡节点序号
---@return UnityEngine.RectTransform|nil stageNodeTransform 缺失或已销毁时返回 nil
function XUiMainLineBWPanelChapterMap:GetStageNodeTransform(stageNodeIndex)
    local stageNodeGrid = self.StageNodeGridList[stageNodeIndex]
    local stageNodeTransform = stageNodeGrid and stageNodeGrid.ParentGo
    if not XTool.UObjIsNil(stageNodeTransform) then
        return stageNodeTransform
    end

    local nodeName = "Stage" .. stageNodeIndex
    stageNodeTransform = self.PanelStageContent:Find(nodeName)
    if XTool.UObjIsNil(stageNodeTransform) then
        return nil
    end
    return stageNodeTransform
end

---取关卡挂点居中所需的 Content 横坐标。瞬移和区域聚焦各自在移动前限制边界。
---@param stageNodeIndex number 地图关卡节点序号
---@return number|nil targetX 挂点不存在时返回 nil；0 是合法坐标
function XUiMainLineBWPanelChapterMap:_GetStageNodeCenterTargetX(stageNodeIndex)
    local stageNodeTransform = self:GetStageNodeTransform(stageNodeIndex)
    if stageNodeTransform then
        return self.LocateOffsetX - stageNodeTransform.anchoredPosition.x
    end
end

---查询最后一个已通关或可显示的关卡节点，沿用地图动画的取帧上限口径。
---@return number nodeIndex
function XUiMainLineBWPanelChapterMap:GetMaxUnlockedStageNodeIndex()
    local stageNodes = self.StageNodeGridList
    for stageNodeIndex = #stageNodes, 1, -1 do
        local stageNode = stageNodes[stageNodeIndex]
        if stageNode:IsPass() or stageNode:IsShow() then
            return stageNodeIndex
        end
    end
    return 1
end

---获取指定关卡居中时 Content 的横坐标。坐标边界由移动入口统一限制。
---@param stageId number
---@return number|nil targetX 关卡不在当前地图或挂点缺失时没有定位目标
function XUiMainLineBWPanelChapterMap:GetChapterFocusTargetX(stageId)
    local stageNodeIndex = self:GetStageNodeIndexByStageId(stageId)
    if not stageNodeIndex then
        return
    end
    return self:_GetStageNodeCenterTargetX(stageNodeIndex)
end

---响应聚焦指定关卡的请求。拖动吸附由松手入口直接处理。
---@param stageId number
function XUiMainLineBWPanelChapterMap:FocusStageByStageId(stageId)
    local targetX = self:GetChapterFocusTargetX(stageId)
    if targetX then
        self:StartChapterMapFocus(targetX)
    end
end


return XUiMainLineBWPanelChapterMap
