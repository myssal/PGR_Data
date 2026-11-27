local XUiPanelSkyTowerCommonBase = require("XUi/XUiSkyTower/XUiPanel/Common/XUiPanelSkyTowerCommonBase")

---@class XUiPanelSkyTowerCommonIndentTime : XUiPanelSkyTowerCommonBase
---@field Parent XUiSkyTowerCommon
---@field _Control XSkyTowerControl
local XUiPanelSkyTowerCommonIndentTime = XClass(XUiPanelSkyTowerCommonBase, "XUiPanelSkyTowerCommonIndentTime")

function XUiPanelSkyTowerCommonIndentTime:OnStart()
    self.Super.OnStart(self)
    ---@type XUiGridSkyTower3DOrder[]
    self._Grids = {}
    self._Targets = {}
    self:SetNodeTransform(self.GridIndentTime)
end

function XUiPanelSkyTowerCommonIndentTime:OnCreateGrid(ui)
    return require("XUi/XUiSkyTower/XUiGrid/3D/XUiGridSkyTower3DIndentTime").New(ui, self, self.Transform)
end

function XUiPanelSkyTowerCommonIndentTime:OnUpdateLoopFloor(floorId)
    local room = self._Control:GetRoom(floorId)
    if not room then
        return
    end

    local performId = self._Control:GetLockPerformId(floorId)
    if not XTool.IsNumberValid(performId) then
        self:OnRecycleFloor(floorId)
        return
    end

    local grid = self._Grids[floorId]
    if grid then
        grid:Show(performId)
        grid:UpdateTransform(room)
        if not self:IsInScreen(grid.Transform) then
            self:OnRecycleFloor(floorId)
        end
    else
        local target = self:GetTarget(room, floorId)
        if target and self:IsTargetInScreen(room, target) then
            grid = self:CreateIndentTimeText(floorId, target, performId)
            if grid then
                grid:UpdateTransform(room)
            end
        end
    end
end

function XUiPanelSkyTowerCommonIndentTime:CreateIndentTimeText(floorId, target, performId)
    ---@type XUiGridSkyTower3DIndentTime
    local grid = self:CreateGridWithPool()
    if not grid then
        return
    end
    grid:SetTarget(target)
    grid:Show(performId)
    self._Grids[floorId] = grid
    return grid
end

function XUiPanelSkyTowerCommonIndentTime:OnRecycleFloor(floorId)
    local grid = self._Grids[floorId]
    if not grid then
        return
    end
    self._Grids[floorId] = nil
    self:PushPool(grid)
end

function XUiPanelSkyTowerCommonIndentTime:OnRecycleAll()
    for floorId in pairs(self._Grids) do
        self:OnRecycleFloor(floorId)
    end
end

---@param room XSkyTowerRoom
function XUiPanelSkyTowerCommonIndentTime:GetTarget(room, floorId)
    local target = self._Targets[floorId]
    if not target then
        target = room:GetIndentTimeNode()
        self._Targets[floorId] = target
    end
    return target
end

return XUiPanelSkyTowerCommonIndentTime
