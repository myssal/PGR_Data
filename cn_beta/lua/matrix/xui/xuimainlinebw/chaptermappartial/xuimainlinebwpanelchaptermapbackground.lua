local tableInsert = table.insert

---@type XUiMainLineBWPanelChapterMap
local XUiMainLineBWPanelChapterMap = XClassPartial("XUiMainLineBWPanelChapterMap")

-- 本文件负责章节地图背景切换、背景列表和解锁动画。

function XUiMainLineBWPanelChapterMap:InitBgChange()
    local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.ChapterId)
    local stageIndexes = chapterConfig.BgStageIndexes
    if #stageIndexes == 0 then
        return
    end

    -- 记录切换背景关卡节点的 anchoredPosition.x
    for _, index in ipairs(stageIndexes) do
        local stageNodeTransform = self:GetStageNodeTransform(index)
        local posX = stageNodeTransform.anchoredPosition.x
        tableInsert(self.StagePosXs, posX)
    end
end

-- 检测切换背景
function XUiMainLineBWPanelChapterMap:CheckChangeBg(ignoreAnim)
    local curIndex = self:CalculateBgIndex()
    if self.BgIndex == curIndex then
        self.Parent:RefreshChapterUiColor(curIndex)
        return
    end

    -- 背景图
    local chapterConfig = self._Control.ChapterControl:GetChapterConfig(self.ChapterId)
    local bgStageIndexes = chapterConfig.BgStageIndexes
    for i = 1, #bgStageIndexes do
        local bg = self:GetRImgChapterBg(i)
        bg.alpha = i == curIndex and 1 or 0
    end

    -- 动画
    if not ignoreAnim then
        local animIndex = curIndex > self.BgIndex and curIndex or -curIndex
        local anim = self:GetBgQieHuanAnim(animIndex)
        if anim then
            anim:PlayTimelineAnimation()
        end
    end

    self.Parent:RefreshChapterUiColor(curIndex)
    self.BgIndex = curIndex
end

-- 计算背景下标
function XUiMainLineBWPanelChapterMap:CalculateBgIndex()
    local moveLength = -self.PanelStageContent.anchoredPosition.x -- 滚动容器移动距离
    for i = #self.StagePosXs, 1, -1 do
        local posX = self.StagePosXs[i]
        -- 不需要关卡贴到屏幕左边才切换背景图，在滑动区域中心点就切换
        if moveLength > posX - self.LocateOffsetX then
            return i
        end
    end

    return 1
end

-- 获取章节背景图
function XUiMainLineBWPanelChapterMap:GetRImgChapterBg(index)
    local bgName = "RImgChapterBg" .. tostring(index)
    local rImgBg = self[bgName]
    if not rImgBg then
        rImgBg = self.Transform:Find(bgName):GetComponent("CanvasGroup")
        self[bgName] = rImgBg
    end
    return rImgBg
end

-- 获取背景图切换动画
function XUiMainLineBWPanelChapterMap:GetBgQieHuanAnim(index)
    local animName = "BgQieHuan" .. tostring(index)
    local bgAnim = self[animName]
    if not bgAnim then
        bgAnim = self.Transform:Find("Animation/" .. animName)
        self[animName] = bgAnim
    end
    return bgAnim
end

--region 背景列表 ------------------------------------------------------------------------------------------------------

-- BigWorldMainlineClientConfig.tab的key
function XUiMainLineBWPanelChapterMap:GetBgPathsKey()
    return "BgPaths" .. tostring(self.ChapterId)
end

-- BigWorldMainlineClientConfig.tab的key
function XUiMainLineBWPanelChapterMap:GetBgUnlockIndexesKey()
    return "BgUnlockIndexes" .. tostring(self.ChapterId)
end

-- BigWorldMainlineClientConfig.tab的key
function XUiMainLineBWPanelChapterMap:GetBgUnlockCueIdKey()
    return "BgUnlockCueId" .. tostring(self.ChapterId)
end

function XUiMainLineBWPanelChapterMap:IsShowPaneBgList()
    local key = self:GetBgPathsKey()
    return self._Control:GetClientConfig(key, true) ~= nil
end

-- 初始化背景列表
function XUiMainLineBWPanelChapterMap:InitPaneBgList()
    if not self:IsShowPaneBgList() then return end

    -- 初始化动态滑动列表
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    local XUiMainLineBWGridMapBackground = require("XUi/XUiMainLineBW/XUiMainLineBWGridMapBackground")
    self.DynamicTable = XDynamicTableNormal.New(self.PaneBgList)
    self.DynamicTable:SetProxy(XUiMainLineBWGridMapBackground, self)
    self.DynamicTable:SetDelegate(self)
    self.GridBg.gameObject:SetActiveEx(false)

    -- 与关卡滑动列表拖拽同步
    self.PaneStageList.onValueChanged:AddListener(function(v)
        local posY = self.PaneBgList.normalizedPosition.y
        self.PaneBgList.normalizedPosition = XLuaVector2.New(v.x, posY)
    end)
end

function XUiMainLineBWPanelChapterMap:RefreshBgs()
    if not self:IsShowPaneBgList() then return end

    -- content的尺寸<=Viewport的尺寸时，不给拖动
    local viewport = self.PanelStageContent.parent:GetComponent(typeof(CS.UnityEngine.RectTransform))
    local canDrag = self.PanelStageContent.sizeDelta.x <= viewport.sizeDelta.x
    local CSMovementType = CS.UnityEngine.UI.ScrollRect.MovementType
    self.PaneStageList.movementType = canDrag and CSMovementType.Elastic or CSMovementType.Clamped

    local key = self:GetBgPathsKey()
    self.BgPaths = self._Control:GetClientConfig(key).Params
    self.DynamicTable:SetDataSource(self.BgPaths)
    self.DynamicTable:ReloadDataASync()

    -- 需要播放解锁动画的背景图
    self.PlayUnlockAnimBgs = self:GetUnlockAnimationBgs()
end

function XUiMainLineBWPanelChapterMap:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local empty4Raycast = grid.Transform:GetComponent(typeof(CS.UnityEngine.UI.XEmpty4Raycast))
        empty4Raycast.raycastTarget = false
        local isStart = index == 1
        local isEnd = index == #self.BgPaths
        local bgPath = self.BgPaths[index]
        local isUnlock = self:IsBgUnlock(index)
        grid:Refresh(bgPath, isUnlock, isStart, isEnd)

        -- 播放解锁动画
        if self.PlayUnlockAnimBgs and self.PlayUnlockAnimBgs[index] then
            local key = self:GetBgUnlockCueIdKey()
            local cueConfig = self._Control:GetClientConfig(key)
            local cueId = cueConfig.Params[1]
            local cueDelay = cueConfig.Params[2]
            grid:PlayUnlockAnim(cueId, cueDelay)
            self.PlayUnlockAnimBgs[index] = nil
        end
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        -- 更新Content的宽度
        local sizeX = self.PanelStageContent.sizeDelta.x
        local sizeY = self.PaneBgContent.sizeDelta.y
        self.PaneBgContent.sizeDelta = XLuaVector2.New(sizeX, sizeY)
        local posX = self.PanelStageContent.localPosition.x
        local posY = self.PaneBgContent.localPosition.y
        local posZ = self.PaneBgContent.localPosition.z
        self.PaneBgContent.localPosition = XLuaVector3.New(posX, posY, posZ)
    end
end

-- 背景图是否解锁
function XUiMainLineBWPanelChapterMap:IsBgUnlock(bgIndex)
    local key = self:GetBgUnlockIndexesKey()
    local stageIndexes = self._Control:GetClientConfig(key).Params
    local stageIndex = tonumber(stageIndexes[bgIndex])
    ---@type XUiMainLineBWGridStageNode
    local stageNode = self.StageNodeGridList[stageIndex]

    -- 没有这个下标的关卡节点视为解锁
    if not stageNode then return true end

    local isPass, tips = stageNode:IsPass()
    return isPass
end

-- 需要播放解锁动画的背景图
function XUiMainLineBWPanelChapterMap:GetUnlockAnimationBgs()
    if not self:IsShowPaneBgList() then return end

    -- 获取最后解锁的关卡节点下标
    local passStageIndex = 0
    for i, stageNode in ipairs(self.StageNodeGridList) do
        if stageNode:IsPass() then
            passStageIndex = i
        end
    end

    -- 未解锁/本地解锁过
    local lastIdx = self._Control.ChapterControl:GetChapterLastUnlockedStageNodeIndex(self.ChapterId)
    if passStageIndex == 0 or passStageIndex == lastIdx then
        return
    end
    self._Control.ChapterControl:SetChapterLastUnlockedStageNodeIndex(self.ChapterId, passStageIndex)

    -- 关卡节点下标对应解锁背景图
    local palyAnimBgs = {}
    local key = self:GetBgUnlockIndexesKey()
    local stageIndexes = self._Control:GetClientConfig(key).Params
    for bgIdx, stageIndex in ipairs(stageIndexes) do
        if tonumber(stageIndex) == passStageIndex then
            palyAnimBgs[bgIdx] = true
        end
    end
    return palyAnimBgs
end

-- 获取已解锁的背景图下标
function XUiMainLineBWPanelChapterMap:GetUnlockedBgIndex()
    if not self:IsShowPaneBgList() then return end

    local unlockIndex = 1
    for i, _ in ipairs(self.BgPaths) do
        if self:IsBgUnlock(i) then
            unlockIndex = i
        else
            break
        end
    end
    return unlockIndex
end
--endregion -----------------------------------------------------------------------------------------------------------

return XUiMainLineBWPanelChapterMap
