local AUTO_FOCUS_INTRUSION_THRESHOLD = 50

--- 负责章节地图分区的显示、点击聚焦和拖拽后自动聚焦。
---@class XUiMainLineBWStageAreaCom: XUiNode
---@field protected _Control XMainLineBWControl
---@field Parent XUiMainLineBWPanelChapterMap
---@field ChapterId number
---@field private _FocusedAreaIndex number
---@field private _AreaUiObjects UnityEngine.UI.Button[]
local XUiMainLineBWStageAreaCom = XClass(XUiNode, "XUiMainLineBWStageAreaCom")

---@param chapterId number 章节标识
function XUiMainLineBWStageAreaCom:OnStart(chapterId)
    self.ChapterId = chapterId
    self._FocusedAreaIndex = 1
    self:_InitAreaUiObjects()
end

function XUiMainLineBWStageAreaCom:OnEnable()
    self:Refresh()
end

--- 收集按 Area1、Area2 顺序命名的区域按钮，并隐藏超出配置数量的预制体节点。
function XUiMainLineBWStageAreaCom:_InitAreaUiObjects()
    self._AreaUiObjects = {}
    local areaCount = self._Control.UiStageAreaControl:GetChapterAreaCount(self.ChapterId)
    local areaIndex = 1
    while true do
        local areaUiObject = self["Area" .. tostring(areaIndex)]
        if not areaUiObject then
            break
        end

        if areaIndex <= areaCount then
            local registeredAreaIndex = areaIndex
            XUiHelper.RegisterClickEvent(nil, areaUiObject, function()
                self:_FocusArea(registeredAreaIndex)
            end)
            self._AreaUiObjects[areaIndex] = areaUiObject
        else
            areaUiObject.gameObject:SetActiveEx(false)
        end
        areaIndex = areaIndex + 1
    end
end

--- 按区域内是否存在可显示内容刷新区域入口。
function XUiMainLineBWStageAreaCom:Refresh()
    local areaGroupConfig = self._Control.UiStageAreaControl:GetStageAreaGroupConfig(self.ChapterId)
    if not areaGroupConfig then
        return
    end

    for areaIndex, areaUiObject in ipairs(self._AreaUiObjects) do
        local areaId = areaGroupConfig.AreaIds[areaIndex]
        local isActive = XTool.IsNumberValidEx(areaId) and self._Control.UiStageAreaControl:CheckAreaIsOpen(areaId)
        areaUiObject.gameObject:SetActiveEx(isActive)
    end
end

---中心关卡有效且区域未被聚焦时，才需要移动地图。
---@param areaIndex number
---@return number|nil stageId
function XUiMainLineBWStageAreaCom:_GetAreaFocusStageId(areaIndex)
    if self._FocusedAreaIndex == areaIndex then
        return
    end

    local areaGroupConfig = self._Control.UiStageAreaControl:GetStageAreaGroupConfig(self.ChapterId)
    if not areaGroupConfig then
        return
    end

    local areaId = areaGroupConfig.AreaIds[areaIndex]
    local areaConfig = self._Control.UiStageAreaControl:GetStageAreaConfig(areaId)
    if not areaConfig or not XTool.IsNumberValidEx(areaConfig.CenterStageId) then
        return
    end

    return areaConfig.CenterStageId
end

---记录聚焦区域，避免重复移动；拖动吸附由地图确认启动后调用。
---@param areaIndex number
function XUiMainLineBWStageAreaCom:SetFocusedAreaIndex(areaIndex)
    self._FocusedAreaIndex = areaIndex
end

---点击时请求地图聚焦到区域中心关卡。
---@param areaIndex number
function XUiMainLineBWStageAreaCom:_FocusArea(areaIndex)
    local stageId = self:_GetAreaFocusStageId(areaIndex)
    if stageId then
        self:SetFocusedAreaIndex(areaIndex)
        self._Control:DispatchEvent(self._Control.EventIds.FOCUS_STAGE, stageId)
    end
end

--- 获取区域内关卡节点的水平边界。
---@param areaIndex number
---@return number|nil leftX
---@return number|nil rightX
function XUiMainLineBWStageAreaCom:_GetAreaHorizontalBounds(areaIndex)
    local areaGroupConfig = self._Control.UiStageAreaControl:GetStageAreaGroupConfig(self.ChapterId)
    if not areaGroupConfig then
        return nil, nil
    end

    local areaId = areaGroupConfig.AreaIds[areaIndex]
    if not XTool.IsNumberValidEx(areaId) then
        return nil, nil
    end

    local areaConfig = self._Control.UiStageAreaControl:GetStageAreaConfig(areaId)
    if not areaConfig or #areaConfig.AreaStageIds == 0 then
        return nil, nil
    end

    local leftX = math.huge
    local rightX = -math.huge
    for _, stageId in ipairs(areaConfig.AreaStageIds) do
        local stageNodeIndex = self.Parent:GetStageNodeIndexByStageId(stageId)
        local stageNodeTransform = stageNodeIndex and self.Parent:GetStageNodeTransform(stageNodeIndex)
        if stageNodeTransform then
            local positionX = stageNodeTransform.anchoredPosition.x
            leftX = math.min(leftX, positionX)
            rightX = math.max(rightX, positionX)
        end
    end

    if leftX == math.huge then
        return nil, nil
    end
    return leftX, rightX
end

--- 获取当前视口在地图内容坐标系中的水平边界。
---@return number leftX
---@return number rightX
function XUiMainLineBWStageAreaCom:_GetViewportHorizontalBounds()
    local contentPositionX = self.Parent.PanelStageContent.anchoredPosition.x
    local leftX = -contentPositionX
    local rightX = leftX + self.Parent.LocateOffsetX * 2
    return leftX, rightX
end

--- 根据当前视口中心查找距离最近的区域。
---@return number areaIndex
function XUiMainLineBWStageAreaCom:GetCurrentAreaIndex()
    local viewportCenterX = -self.Parent.PanelStageContent.anchoredPosition.x + self.Parent.LocateOffsetX
    local areaGroupConfig = self._Control.UiStageAreaControl:GetStageAreaGroupConfig(self.ChapterId)
    if not areaGroupConfig then
        return 1
    end

    local closestAreaIndex = 1
    local closestDistance = math.huge
    for areaIndex in ipairs(areaGroupConfig.AreaIds) do
        local leftX, rightX = self:_GetAreaHorizontalBounds(areaIndex)
        if leftX and rightX then
            local areaCenterX = (leftX + rightX) * 0.5
            local distance = math.abs(viewportCenterX - areaCenterX)
            if distance < closestDistance then
                closestDistance = distance
                closestAreaIndex = areaIndex
            end
        end
    end
    return closestAreaIndex
end

--- 点击非当前区域内的关卡时，先聚焦所属区域并阻止本次详情打开。
---@param stageId number
---@return boolean isIntercepted
function XUiMainLineBWStageAreaCom:TryInterceptStageClick(stageId)
    local areaIndex = self._Control.UiStageAreaControl:GetAreaIndexByStageId(self.ChapterId, stageId)
    if not areaIndex or areaIndex == self._FocusedAreaIndex then
        return false
    end

    self:_FocusArea(areaIndex)
    return true
end

--- 根据拖拽方向获取相邻区域索引。
---@param currentAreaIndex number
---@param dragDeltaX number 手指水平拖拽距离；负数表示视口向更大索引移动
---@return number adjacentAreaIndex
function XUiMainLineBWStageAreaCom:_GetAdjacentAreaIndex(currentAreaIndex, dragDeltaX)
    if dragDeltaX < 0 then
        return currentAreaIndex + 1
    end
    return currentAreaIndex - 1
end

--- 计算拖拽方向上的相邻区域进入视口的距离。
---@param areaIndex number
---@param dragDeltaX number
---@return number intrusionDistance
function XUiMainLineBWStageAreaCom:_GetAreaIntrusionDistance(areaIndex, dragDeltaX)
    local areaLeftX, areaRightX = self:_GetAreaHorizontalBounds(areaIndex)
    if not areaLeftX then
        return 0
    end

    local viewportLeftX, viewportRightX = self:_GetViewportHorizontalBounds()
    if dragDeltaX < 0 then
        return math.max(0, viewportRightX - areaLeftX)
    end
    return math.max(0, areaRightX - viewportLeftX)
end

---拖拽松手时选择吸附目标；真正启动移动后再更新聚焦区域。
---@param startAreaIndex number 开始拖动时视口所在区域
---@param dragDeltaX number 手指水平拖拽距离
---@return number|nil stageId
---@return number|nil areaIndex
function XUiMainLineBWStageAreaCom:GetDragSnapTarget(startAreaIndex, dragDeltaX)
    local currentAreaIndex = self:GetCurrentAreaIndex()
    local targetAreaIndex = currentAreaIndex
    if startAreaIndex == currentAreaIndex then
        local areaGroupConfig = self._Control.UiStageAreaControl:GetStageAreaGroupConfig(self.ChapterId)
        if not areaGroupConfig then
            return
        end
        targetAreaIndex = self:_GetAdjacentAreaIndex(currentAreaIndex, dragDeltaX)
        local areaId = areaGroupConfig.AreaIds[targetAreaIndex]
        if not XTool.IsNumberValidEx(areaId) or not self._Control.UiStageAreaControl:CheckAreaIsOpen(areaId) then
            return
        end
        local intrusionDistance = self:_GetAreaIntrusionDistance(targetAreaIndex, dragDeltaX)
        if intrusionDistance < AUTO_FOCUS_INTRUSION_THRESHOLD then
            return
        end
    end
    local stageId = self:_GetAreaFocusStageId(targetAreaIndex)
    if stageId then
        return stageId, targetAreaIndex
    end
end

return XUiMainLineBWStageAreaCom
