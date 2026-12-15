-- UiPurchase 动态列表格子入场：保留列表布局，按实际位置从左到右播放。
local XUiPurchaseGridEnable = XClass(nil, "XUiPurchaseGridEnable")
local GridEnableInterval = 40 -- 毫秒

function XUiPurchaseGridEnable:Ctor(dynamicTable)
    self.DynamicTable = dynamicTable
end

function XUiPurchaseGridEnable:PrepareReload()
    self:Stop()
    self._ReloadPending = true
end

function XUiPurchaseGridEnable:OnReloadCompleted()
    if not self._ReloadPending then
        return
    end
    self._ReloadPending = false
    self:Play()
end

function XUiPurchaseGridEnable:OnRecycle()
    if self._Items then
        self:Stop()
    end
end

function XUiPurchaseGridEnable:Replay()
    if not self._ReloadPending then
        self:Play()
    end
end

function XUiPurchaseGridEnable:Play()
    self:Stop()
    local items = {}
    for index, grid in pairs(self.DynamicTable:GetGrids()) do
        local animation = grid.Transform:Find("Animation/GridEnable")
        if not XTool.UObjIsNil(animation) then
            local x, y = grid.Transform:GetAnchoredPosition()
            items[#items + 1] = { Grid = grid, Index = index, Animation = animation, X = x, Y = y }
        end
    end
    table.sort(items, function(a, b)
        if a.X ~= b.X then
            return a.X < b.X
        end
        return a.Y > b.Y
    end)

    if #items == 0 then
        return
    end
    self._Items = items
    self._Index = 0
    self._PlayingAnimationCount = 0
    self._IsInputMasked = true
    XLuaUiManager.SetMask(true)
    for _, item in ipairs(items) do
        item.Grid.GameObject:SetActiveEx(false)
    end

    self:ShowNext()
    if self._Items then
        XScheduleManagerPro.ScheduleForever(self.ShowNext, self, GridEnableInterval)
    end
end

function XUiPurchaseGridEnable:ShowNext()
    local items = self._Items
    if not items then
        return
    end
    self._Index = self._Index + 1
    local item = items[self._Index]
    if item and self.DynamicTable:GetGridByIndex(item.Index) == item.Grid
        and not XTool.UObjIsNil(item.Grid.GameObject) then
        item.Grid.GameObject:SetActiveEx(true)
        if not XTool.UObjIsNil(item.Animation) and item.Animation.gameObject.activeInHierarchy then
            self._PlayingAnimationCount = self._PlayingAnimationCount + 1
            item.Animation:PlayTimelineAnimation(function()
                self:OnAnimationFinished()
            end)
        end
    end
    if self._Index >= #items then
        XScheduleManagerPro.UnSchedule(self.ShowNext, self)
        self._Items = nil
        self._Index = nil
        self:TryReleaseInputMask()
    end
end

function XUiPurchaseGridEnable:OnAnimationFinished()
    self._PlayingAnimationCount = self._PlayingAnimationCount - 1
    self:TryReleaseInputMask()
end

function XUiPurchaseGridEnable:TryReleaseInputMask()
    if self._Items or self._PlayingAnimationCount > 0 then
        return
    end
    self:ReleaseInputMask()
end

function XUiPurchaseGridEnable:ReleaseInputMask()
    if self._IsInputMasked then
        self._IsInputMasked = false
        XLuaUiManager.SetMask(false)
    end
end

function XUiPurchaseGridEnable:Stop()
    XScheduleManagerPro.UnSchedule(self.ShowNext, self)
    self._PlayingAnimationCount = 0
    local items = self._Items
    self._Items = nil
    self._Index = nil
    self:ReleaseInputMask()
    if not items then
        return
    end
    for _, item in ipairs(items) do
        if self.DynamicTable:GetGridByIndex(item.Index) == item.Grid
            and not XTool.UObjIsNil(item.Grid.GameObject) then
            item.Grid.GameObject:SetActiveEx(true)
        end
    end
end

return XUiPurchaseGridEnable
