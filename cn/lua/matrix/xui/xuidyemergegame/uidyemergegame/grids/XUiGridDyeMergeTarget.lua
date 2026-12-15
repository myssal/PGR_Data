local XUiGridDyeMerge = require("XUi/XUiDyeMergeGame/UiDyeMergeGame/Grids/XUiGridDyeMerge")

--- 需求块
---@class XUiGridDyeMergeTarget: XUiGridDyeMerge
---@field protected _Control
---@field Parent
---@field RImgBg @显示目标颜色的底图，用于表示该方块需要合成什么颜色
---@field RImgFinish @混色成功时显示，需显示目标颜色
---@field RImgDye @用来表示混合颜色的结果，包括冲突的情况，需要根据相邻颜色读表设置
---@field ImgSelect|nil @选中时显示
---@field BtnMove|nil @点击按钮, 可移动的预制存在该引用，表示可点击选择并移动位置
local XUiGridDyeMergeTarget = XClass(XUiGridDyeMerge, "XUiGridDyeMergeTarget")

function XUiGridDyeMergeTarget:OnStart()
    XUiGridDyeMerge.OnStart(self)
    if self.BtnMove then
        self.BtnMove:AddEventListener(handler(self, self._OnBtnMoveClick))
    end

    -- 预分配排序 entry 槽位和比较器；colorId 相同时按方向兜底，保证多次刷新顺序稳定
    self._SortedColors = {}
    self._SortEntryPool = {
        { adjDir = 0, colorId = 0, sourceUid = 0 },
        { adjDir = 0, colorId = 0, sourceUid = 0 },
        { adjDir = 0, colorId = 0, sourceUid = 0 },
        { adjDir = 0, colorId = 0, sourceUid = 0 },
    }
    self._SortComparator = function(a, b)
        if a.colorId ~= b.colorId then
            return a.colorId < b.colorId
        end
        return a.adjDir < b.adjDir
    end

    -- 完成图标的激活来源快照（自身坐标 + 各方向来源 uid），用于同色换源时重触发 OnEnable 音效
    self._BadgeSrcDirs = {}
    self._BadgeSrcUids = {}
    self._BadgePosX = nil
    self._BadgePosY = nil
end

---@overload
---@param isDepthDirtyRefresh boolean|nil 深度脏事件触发：仅同步位置，不做换源判定
function XUiGridDyeMergeTarget:Refresh(uid, isDepthDirtyRefresh)
    self.Uid = uid

    local gc = self._Control.GamingControl
    local block = gc.BlocksControl:GetBlockByUid(uid)
    if not block then return end
    local blockCfg = gc:GetTableDyeMergeBlockById(block:GetId())
    if not blockCfg then return end

    local targetColor = blockCfg.Color
    local isAnyColorTarget = targetColor == 0
    local targetColorCfg = gc:GetTableDyeMergeBlocksConfig(targetColor)

    if self.RImgBg and targetColorCfg then
        self.RImgBg:SetRawImage(targetColorCfg.IconTarget)
    end

    if self.RImgDiban and targetColorCfg then
        self.RImgDiban:SetRawImage(targetColorCfg.IconNormalBig)
    end

    local receivedColor = block:GetReceivedColor()
    local dirColors = block:GetReceivedDirColors()
    local dirSources = block:GetReceivedDirSources()
    local sorted = self:_CollectAndSortDirColors(dirColors, dirSources)
    local count = #sorted

    local isSatisfied = false
    if isAnyColorTarget then
        isSatisfied = XTool.IsNumberValidEx(receivedColor)
    else
        isSatisfied = receivedColor and receivedColor == targetColor
    end

    if isSatisfied then
        -- 深度脏只同步位置，此刻收色是旧值，显示/音效/快照交给后续 UpdateAllState 刷新
        if isDepthDirtyRefresh then
            return
        end

        local successCfg
        if isAnyColorTarget then
            successCfg = gc:GetTableDyeMergeBlocksConfig(receivedColor)
        else
            successCfg = targetColorCfg
        end

        local isSourceChanged = self:_UpdateCompletionBadgeSource(block, sorted)
        if gc:IsInitPhase() then
            -- 进关建快照即可，不触发断连音效
            isSourceChanged = false
        end
        self:_ShowSuccessState(successCfg, targetColorCfg, isSourceChanged)
    else
        self._ActiveSpineIconTop = nil
        self:_ClearObjectSpine()
        if count == 0 then
            -- 无相邻颜色
            self:_SetAllHidden()
        elseif count == 1 then
            -- 仅 1 色且未满足目标
            self:SetCompletionBadgeVisible(false)
            self:_ShowSingleColorDye(sorted[1], gc)
        else
            -- 2+ 色且未满足目标：先按 colorId 去重（sorted 已升序，相同颜色必相邻）
            local uniqueCount = 1
            for i = 2, count do
                if sorted[i].colorId ~= sorted[i - 1].colorId then
                    uniqueCount = uniqueCount + 1
                end
            end

            self:SetCompletionBadgeVisible(false)
            if uniqueCount == 1 then
                -- 多方向同色，视为单色显示
                self:_ShowSingleColorDye(sorted[1], gc)
            elseif uniqueCount == 2 then
                local mergeColor = self:_TryPairMerge(sorted, gc)
                if mergeColor then
                    -- 恰好 2 色种且能合成：显示合成色的 IconMix 图片
                    self:_ShowSingleDyeImage(gc:GetTableDyeMergeColorMix(mergeColor), false)
                else
                    -- 恰好 2 色种但不能合成：显示 mix 失败
                    self:_ShowSingleDyeImage(gc:GetTableDyeMergeColorMix(sorted[1].colorId), true)
                end
            else
                -- 色种 >2：显示 mix 失败
                self:_ShowSingleDyeImage(gc:GetTableDyeMergeColorMix(sorted[1].colorId), true)
            end
        end
    end

    if self.ImgSelect then
        self.ImgSelect.gameObject:SetActiveEx(false)
    end
end

--region 数据处理

--- 收集 dirColors 并按 colorId 升序排列，复用内部列表和 entry 对象
---@param dirColors table|nil {[adjDir]=colorId}
---@param dirSources table|nil {[adjDir]=sourceUid}
function XUiGridDyeMergeTarget:_CollectAndSortDirColors(dirColors, dirSources)
    local sorted = self._SortedColors
    for i = #sorted, 1, -1 do sorted[i] = nil end

    if dirColors then
        local idx = 0
        for adjDir, colorId in pairs(dirColors) do
            idx = idx + 1
            local entry = self._SortEntryPool[idx]
            entry.adjDir = adjDir
            entry.colorId = colorId
            entry.sourceUid = dirSources and dirSources[adjDir] or 0
            sorted[idx] = entry
        end
        table.sort(sorted, self._SortComparator)
    end
    return sorted
end

--- 按 colorId 升序尝试两两合成，返回第一个成功的合成颜色
---@return number|nil mergeColor
function XUiGridDyeMergeTarget:_TryPairMerge(sorted, gc)
    for i = 1, #sorted - 1 do
        for j = i + 1, #sorted do
            local result = gc:TryMixTwoColors(sorted[i].colorId, sorted[j].colorId)
            if result then
                return result
            end
        end
    end
    return nil
end

--endregion

--region 显示状态

--- 通关态：显示 RImgFinish + 骨骼动画，隐藏 RImgDye
---@param isSourceChanged boolean 换源时即使 IconTop 未变也要重播 Enable，与音效触发对齐
function XUiGridDyeMergeTarget:_ShowSuccessState(colorCfg, targetColorCfg, isSourceChanged)
    self:_HideAllDyeImages()

    self:SetCompletionBadgeVisible(true, targetColorCfg and targetColorCfg.IconActive, isSourceChanged)

    local iconTop = colorCfg and colorCfg.IconTop
    local isIconChanged = self._ActiveSpineIconTop ~= iconTop
    if not isIconChanged and not isSourceChanged then return end
    self:_ClearObjectSpine()
    self._ActiveSpineIconTop = iconTop
    if iconTop then
        self:_PlayObjectSpine(iconTop)
    end
end

--- 刷新激活来源快照并返回是否变化：目标块坐标或任一方向（方向 + 来源 uid）变了都算换源
---@param block XDyeMergeBlock
---@param sorted table[]
---@return boolean
function XUiGridDyeMergeTarget:_UpdateCompletionBadgeSource(block, sorted)
    local count = #sorted
    local posX, posY = block:GetX(), block:GetY()
    local dirs, uids = self._BadgeSrcDirs, self._BadgeSrcUids

    local changed = #dirs ~= count or self._BadgePosX ~= posX or self._BadgePosY ~= posY
    if not changed then
        for i = 1, count do
            local entry = sorted[i]
            if dirs[i] ~= entry.adjDir or uids[i] ~= entry.sourceUid then
                changed = true
                break
            end
        end
    end

    if not changed then
        return false
    end

    self._BadgePosX = posX
    self._BadgePosY = posY
    for i = 1, count do
        local entry = sorted[i]
        dirs[i] = entry.adjDir
        uids[i] = entry.sourceUid
    end
    for i = #dirs, count + 1, -1 do
        dirs[i] = nil
        uids[i] = nil
    end
    return true
end

--- 单色：显示 IconMix（不控制方向）
function XUiGridDyeMergeTarget:_ShowSingleColorDye(entry, gc)
    local mixCfg = gc:GetTableDyeMergeColorMix(entry.colorId)
    self:_ShowSingleDyeImage(mixCfg, false)
end

--- 显示单张 RImgDye 图片（不控制方向），隐藏其余
---@param mixCfg table|nil ColorMix 配置
---@param isMixFiled boolean true 时读 IconMixFiled，false 时读 IconMix
function XUiGridDyeMergeTarget:_ShowSingleDyeImage(mixCfg, isMixFiled)
    local img = self:_GetDyeImage()
    if img then
        local icon = mixCfg and (isMixFiled and mixCfg.IconMixFiled or mixCfg.IconMix)
        if icon then
            img.gameObject:SetActiveEx(true)
            img:SetRawImage(icon)
        else
            img.gameObject:SetActiveEx(false)
        end
    end
end

--endregion

--region RImgDye 实例管理

function XUiGridDyeMergeTarget:_GetDyeImage()
    return self.RImgDye
end

function XUiGridDyeMergeTarget:_HideAllDyeImages()
    self.RImgDye.gameObject:SetActiveEx(false)
end

--endregion

--region 节点控制

function XUiGridDyeMergeTarget:_SetAllHidden()
    self:_HideAllDyeImages()
    self:SetCompletionBadgeVisible(false)
end

---@param visible boolean
---@param icon string|nil
---@param isSourceChanged boolean|nil 激活来源变化时重触发 OnEnable
function XUiGridDyeMergeTarget:SetCompletionBadgeVisible(visible, icon, isSourceChanged)
    if not self.RImgFinish then return end

    if visible and icon and self.RImgFinish.gameObject.activeSelf
            and (self._CompletionBadgeIcon ~= icon or isSourceChanged) then
        self.RImgFinish.gameObject:SetActiveEx(false)
    end

    self.RImgFinish.gameObject:SetActiveEx(visible)
    if visible and icon then
        self.RImgFinish:SetRawImage(icon)
        self._CompletionBadgeIcon = icon
    else
        self._CompletionBadgeIcon = nil
        self:_ClearCompletionBadgeSource()
    end
end

--- 清空来源快照：下次满足时按“首次激活”处理
function XUiGridDyeMergeTarget:_ClearCompletionBadgeSource()
    for i = #self._BadgeSrcDirs, 1, -1 do
        self._BadgeSrcDirs[i] = nil
        self._BadgeSrcUids[i] = nil
    end
    self._BadgePosX = nil
    self._BadgePosY = nil
end

--endregion

function XUiGridDyeMergeTarget:OnRecycle()
    XUiGridDyeMerge.OnRecycle(self)
    self._ActiveSpineIconTop = nil
    -- 恢复初始隐藏态，避免触发 OnEnable 音效
    self:SetCompletionBadgeVisible(false)
    if self.ImgSelect then
        self.ImgSelect.gameObject:SetActiveEx(false)
    end
end

function XUiGridDyeMergeTarget:_OnBtnMoveClick()
    if self._SendGridClickSignal then
        self._SendGridClickSignal(self.Uid)
    end
end

return XUiGridDyeMergeTarget
