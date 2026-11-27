---@class XUiMainLineBWPanelChapterMap : XUiNode
---@field private _Control XMainLineBWControl
---@field StageNodeGridList XUiMainLineBWGridStageNode[]
---@field private _IsInitialized boolean 关卡相关功能是否初始化完成
---@field private _SpineAnimationConfig XTableBigWorldMainlineChapter
---@field private _SpineComponents CS.Spine.Unity.ISkeletonAnimation[]
---@field private _UseSegmentAnimation boolean 是否由分段动画独占Spine
---@field private _SegmentAnimationReady boolean 配置和组件是否通过检查
---@field private _SegmentAnimationActive boolean 初始定位后允许响应滚动
---@field private _SpineLastStageNodeIndex number|nil
---@field private _SpineIdleSegmentIndex number|nil
---@field private _SpineIdleSound string|nil
local XUiMainLineBWPanelChapterMap = XClass(XUiNode, "XUiMainLineBWPanelChapterMap", true)

XClassPartialRequire("XUi/XUiMainLineBW/ChapterMapPartial/XUiMainLineBWPanelChapterMapBackground", "XUiMainLineBWPanelChapterMap")
XClassPartialRequire("XUi/XUiMainLineBW/ChapterMapPartial/XUiMainLineBWPanelChapterMapPresentation", "XUiMainLineBWPanelChapterMap")
XClassPartialRequire("XUi/XUiMainLineBW/ChapterMapPartial/XUiMainLineBWPanelChapterMapAnimation", "XUiMainLineBWPanelChapterMap")

--- 初始化章节地图，并保存跳关、恢复定位和打开详情状态。
---@param chapterId number 当前章节标识
---@param mainId number 所属主线标识
---@param skipStageId number|nil 需要优先定位的关卡标识
---@param lastClickStageId number|nil 上次点击的关卡标识
---@param isOpenStageDetail boolean|nil 定位后是否打开关卡详情
function XUiMainLineBWPanelChapterMap:OnStart(chapterId, mainId, skipStageId, lastClickStageId, isOpenStageDetail)
    self.ChapterId = chapterId
    self.MainId = mainId
    self.SkipStageId = skipStageId
    self.LastClickStageId = lastClickStageId
    self.IsOpenStageDetail = isOpenStageDetail
    self.StageNodeDataList = self._Control.StageControl:GetChapterStageNodeDataList(chapterId)
    self.StageNodeGridList = {}
    self.StageNodeIndexByStageId = {}
    self.BgIndex = 0
    self.StagePosXs = {}
    self._IsInitialized = false

    self:InitUi()
    if not self:InitStageNodes() then
        return
    end
    self:InitBgChange()
    self:InitPaneBgList()
    self:InitChapterAnimation()
    self:RegisterUiEvents()

    self:InitComponents()
    self._IsInitialized = true
    self:OnCustomStart()
end

function XUiMainLineBWPanelChapterMap:OnEnable()
    if not self._IsInitialized then
        return
    end

    self._Control:AddEventListener(self._Control.EventIds.FOCUS_STAGE, self.FocusStageByStageId, self)
    self:RefreshStageNodes()
    self:RefreshBgs()

    -- 跳转定位到关卡
    if self.SkipStageId then
        self:SkipToStage(self.SkipStageId, self.IsOpenStageDetail)
    else
        local isPass = self._Control.ChapterControl:IsChapterPassed(self.ChapterId)
        if isPass then
            -- 章节通关，跳转到服务器记录打的最后一关，考虑老玩家重打主线
            local stageId = self.LastClickStageId or self._Control.StageControl:GetLastPassStage(self.ChapterId)
            self:SkipToStage(stageId)
        else
            -- 章节未通关，跳转到最新的关卡
            local stageNodeIndex = self._Control.StageControl:GetChapterRecommendedStageNodeIndex(self.ChapterId)
            self:LocateToStageNode(stageNodeIndex)
        end
    end

    self.SkipStageId = nil
    self.LastClickStageId = nil
    self.IsOpenStageDetail = nil
    self:StartChapterAnimation()
    self:OnCustomEnable()
end

function XUiMainLineBWPanelChapterMap:OnDisable()
    if not self._IsInitialized then
        return
    end

    self:StopChapterAnimation()
    self:OnCustomDisable()
    self._Control:RemoveEventListener(self._Control.EventIds.FOCUS_STAGE, self.FocusStageByStageId, self)
end

function XUiMainLineBWPanelChapterMap:OnDestroy()
    -- XUiNode 会先销毁子节点，定制清理不能依赖子节点仍然有效。
    if self._IsInitialized then
        self:OnCustomDestroy()
    end
    self._SpineAnimationConfig = nil
    self._SpineComponents = nil
    self._IsInitialized = nil
    self.ChapterId = nil
    self.MainId = nil
    self.StageNodeDataList = nil
    self.StageNodeGridList = nil
    self.StageNodeIndexByStageId = nil
    self.StageNodeTransformList = nil
    self.BgIndex = nil
    self.StagePosXs = nil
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

-- 初始化UI引用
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

--- 初始化扩展的组件
function XUiMainLineBWPanelChapterMap:InitComponents()
    -- Message
    if self._Control.MessageControl:CheckChapterHasMessage(self.ChapterId) then
        self._MessageCom = require("XUi/XUiMainLineBW/Component/UiMainLineBWPanelMessageCom/XUiMainLineBWPanelMessageCom").New(self.GameObject, self, self.ChapterId, self.MainId)
    end

    -- Area
    if self._Control.UiStageAreaControl:CheckChapterHasAreaGroup(self.ChapterId) then
        self._StageAreaCom = require("XUi/XUiMainLineBW/Component/UiMainLineBWStageAreaCom/XUiMainLineBWStageAreaCom").New(self.GameObject, self, self.ChapterId)

        if self.PaneStageList then
            CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PaneStageList.content)

            ---@type XUiCommonScrollView
            self._ScrollView = require("XUi/XUiCommon/XUiCommonScrollView").New(self.PaneStageList, self, self.PaneStageList)
            self._ScrollView:Init()
            self._ScrollView:RegisterCallBack(nil, nil, nil, handler(self, self._OnScrollEndDrag), handler(self, self._OnScrollBeginDrag))
        end
    end
end

function XUiMainLineBWPanelChapterMap:_OnScrollBeginDrag()
    if not self._StageAreaCom then
        return
    end
    self._StageAreaCom:RecordDragStartArea()
end

--- 拖拽结束后根据横向位移检查区域自动聚焦。
---@param dragDeltaX number 本次拖拽的横向位移
function XUiMainLineBWPanelChapterMap:_OnScrollEndDrag(dragDeltaX)
    if not self._StageAreaCom then
        return
    end
    self._StageAreaCom:TryAutoFocusAfterDrag(dragDeltaX)
end

function XUiMainLineBWPanelChapterMap:RegisterUiEvents()
    self.ScrollRect.onValueChanged:AddListener(function(value)
        self:OnScrollRectValueChanged(value)
    end)
end

function XUiMainLineBWPanelChapterMap:OnScrollRectValueChanged(normalizedPos)
    -- 检测切换背景图
    self:CheckChangeBg()
    -- 刷新章节动画
    self:RefreshChapterAnimation()
    -- 刷新视野中心关卡特效
    self:RefreshViewCenterStageEffect()
end

--- 初始化关卡节点。地图挂点属于必需的 Prefab 契约，缺失时终止初始化，避免产生稀疏节点数组。
---@return boolean isSuccess
function XUiMainLineBWPanelChapterMap:InitStageNodes()
    local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.ChapterId)
    local chapterStageCount = #chapterConfig.StageIds
    if chapterStageCount == 0 then
        return true
    end
    local stageNodeCount = #self.StageNodeDataList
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

    for stageNodeIndex = 1, stageNodeCount do
        if not self:GetStageNodeTransform(stageNodeIndex) then
            local stageNodeData = self.StageNodeDataList[stageNodeIndex]
            XLog.Error(string.format(
                "[MainLineBW][章节地图初始化失败]Prefab缺少关卡挂点，MainId=%s，ChapterId=%s，PrefabName=%s，StageNodeIndex=%s，EntryStageId=%s，StageNodeCount=%s",
                tostring(self.MainId),
                tostring(self.ChapterId),
                tostring(chapterConfig.PrefabName),
                tostring(stageNodeIndex),
                tostring(stageNodeData.EntryStageId),
                tostring(stageNodeCount)
            ))
            return false
        end
    end

    local XUiMainLineBWGridStageNode = require("XUi/XUiMainLineBW/XUiMainLineBWGridStageNode")
    for stageNodeIndex, stageNodeData in ipairs(self.StageNodeDataList) do
        local parentGo = self:GetStageNodeTransform(stageNodeIndex)
        local lineGo = self.PanelStageContent:Find("Line" .. tostring(stageNodeIndex - 1))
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

--- 刷新关卡入口及内容布局，保持当前地图位置。
function XUiMainLineBWPanelChapterMap:RefreshStageNodes()
    for _, stageNode in ipairs(self.StageNodeGridList) do
        stageNode:Refresh()
    end

    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelStageContent)
end

---获取实际关卡对应的地图节点下标；同组关卡返回相同下标。
---@param stageId number
---@return number|nil stageNodeIndex
function XUiMainLineBWPanelChapterMap:GetStageNodeIndexByStageId(stageId)
    return self.StageNodeIndexByStageId[stageId]
end

--- 定位到指定关卡；定位成功时可继续打开关卡详情。
---@param stageId number 目标关卡标识
---@param isOpenDetail boolean|nil 是否在定位后打开详情
function XUiMainLineBWPanelChapterMap:SkipToStage(stageId, isOpenDetail)
    if stageId == 0 then
        return
    end

    local stageNodeIndex = self:GetStageNodeIndexByStageId(stageId)
    if not stageNodeIndex then
        XLog.Error(string.format("关卡%s不属于章节%s", stageId, self.ChapterId))
        return
    end

    self:LocateToStageNode(stageNodeIndex)
    if isOpenDetail then
        local stageNodeData = self.StageNodeDataList[stageNodeIndex]
        self:TryOpenStageDetail(stageNodeData, stageId)
    end
end

--- 将章节地图定位到指定关卡节点并刷新背景状态。
---@param index number 关卡节点序号
function XUiMainLineBWPanelChapterMap:LocateToStageNode(stageNodeIndex)
    local stageNodeTransform = self:GetStageNodeTransform(stageNodeIndex)
    if not stageNodeTransform then
        return
    end
    local posX = -stageNodeTransform.anchoredPosition.x + self.LocateOffsetX
    self.PanelStageContent.anchoredPosition = CS.UnityEngine.Vector2(posX, self.PanelStageContent.anchoredPosition.y)

    self:CheckChangeBg(true)
end

-- 获取关卡挂点GameObject
function XUiMainLineBWPanelChapterMap:GetStageNodeTransform(stageNodeIndex)
    self.StageNodeTransformList = self.StageNodeTransformList or {}
    local stageNodeTransform = self.StageNodeTransformList[stageNodeIndex]
    if not stageNodeTransform then
        stageNodeTransform = self.PanelStageContent:Find("Stage" .. tostring(stageNodeIndex))
        self.StageNodeTransformList[stageNodeIndex] = stageNodeTransform
    end
    return stageNodeTransform
end

-- 获取最大解锁的关卡节点
function XUiMainLineBWPanelChapterMap:GetMaxUnlockedStageNodeIndex()
    local maxUnlockedStageNodeIndex = 1
    for stageNodeIndex, stageNode in ipairs(self.StageNodeGridList) do
        if stageNode:IsPass() or stageNode:IsShow() then
            maxUnlockedStageNodeIndex = stageNodeIndex
        end
    end
    return maxUnlockedStageNodeIndex
end

-- 获取最大解锁的关卡节点对应的MaxPosX
function XUiMainLineBWPanelChapterMap:GetMaxUnlockedStageNodePositionX()
    local maxUnlockedStageNodeIndex = self:GetMaxUnlockedStageNodeIndex()
    local lastStageNodeTransform = self:GetStageNodeTransform(maxUnlockedStageNodeIndex)
    local maxPosX = lastStageNodeTransform.anchoredPosition.x - self.LocateOffsetX -- 关卡拖动到中间视为结束
    if maxPosX < 0 then maxPosX = 0 end
    return maxPosX
end

--- 响应区域系统事件，将指定关卡滚动聚焦到可视区域。
---@param stageId number 需要聚焦的关卡标识
function XUiMainLineBWPanelChapterMap:FocusStageByStageId(stageId)
    if not self._ScrollView then
        -- 没有处理聚焦的组件，不处理
        return
    end

    if XTool.IsTableEmpty(self.StageNodeGridList) then
        return
    end

    local stageNodeIndex = self:GetStageNodeIndexByStageId(stageId)
    local stageGrid = stageNodeIndex and self.StageNodeGridList[stageNodeIndex] or nil

    if stageGrid == nil then
        return
    end

    -- 聚焦到中间
    -- Conetnt锚点在最左侧， 希望聚焦关卡UI在屏幕中心（不强制）
    local contentToCenter = 0

    local targetPosX = contentToCenter - stageGrid.Transform.parent.localPosition.x
    -- 越界检查，Content锚点在左侧时，即坐标为0时为起始，不可大于0，也不可小于自身长度的负数 - 屏幕宽度
    targetPosX = XMath.Clamp(targetPosX, - self.PaneStageList.content.transform.sizeDelta.x + self._ScrollView.HalfViewPortWidth , - self._ScrollView.HalfViewPortWidth)

    -- 按照当前布局计算聚焦位置

    self._ScrollView:PlayScrollViewMove(targetPosX, nil, true)
end


return XUiMainLineBWPanelChapterMap
