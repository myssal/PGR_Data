local XUiGridBWItem = require("XUi/XUiBigWorld/XCommon/Grid/XUiGridBWItem")

---@class XUiMainLineBackpackItem : XUiNode
---@field Lock UnityEngine.RectTransform
---@field Red UnityEngine.RectTransform
---@field PanelEmpty UnityEngine.RectTransform
---@field ItemGrid UnityEngine.RectTransform
---@field _Control XMainLineBWItemControl
---@field Parent XUiMainLineBackpack
local XUiMainLineBackpackItem = XClass(XUiNode, "XUiMainLineBackpackItem")

-- region 生命周期

function XUiMainLineBackpackItem:OnStart()
    self.Grid:AddEventListener(function()
        if self._Grid then
            if self._Grid:IsNodeShow() then 
                self._Grid:OnClick() 
            end
        end
    end)
    ---@type XUiGridBWItem
    self._Grid = false
    self._Index = 0
    self.BackPackGift = self.Transform:FindTransform("BackPackGift")
    if self.BackPackGift then
        self.BackPackGift.gameObject:SetActiveEx(false)
    end
    self:_RegisterButtonClicks()
end

function XUiMainLineBackpackItem:OnEnable()
    self:_RegisterSchedules()
    self:_RegisterListeners()
    self:_RegisterRedPointEvents()
end

function XUiMainLineBackpackItem:OnDisable()
    self:_RemoveSchedules()
    self:_RemoveListeners()
    self:StopAnimationTimer()
end

function XUiMainLineBackpackItem:OnDestroy()

end

-- endregion

-- region 按钮事件

function XUiMainLineBackpackItem:OnGridClick(itemParams, goodParams)
    self:SetSelect(true)
    self:ShowReddot(false)

    self.Parent:OnItemGridClick(self._Index, itemParams, goodParams)
end

-- endregion

function XUiMainLineBackpackItem:Refresh(data, index, isSelect)
    local itemId = data.Id

    self:_InitItemGrid()
    self._Index = index
    self._ItemData = data

    if XTool.IsNumberValid(itemId) then
        self._Grid:Open()
        self._Grid:Refresh(data)
        self._Grid:RefreshCount(self._Control:GetBackpackItemCount(itemId))
        if isSelect then
            self._Grid:OnClick()
        end
        self.TagEquipped.gameObject:SetActiveEx(self._Control:CheckItemEquip(itemId))
        self.PanelEmpty.gameObject:SetActiveEx(false)
        self:ShowReddot(false)
    else
        self._Grid:Close()
        self.TagEquipped.gameObject:SetActiveEx(false)
        self.PanelEmpty.gameObject:SetActiveEx(true)
        self:ShowReddot(self._Control:CheckItemIsRecord(itemId))
    end
    if self.BackPackGift then
        local hasExtraTempCount = XTool.IsNumberValid(itemId) and (data.ExtraTempCount or 0) ~= 0
        self.BackPackGift.gameObject:SetActiveEx(hasExtraTempCount)
    end
    self:SetSelect(isSelect)
end

function XUiMainLineBackpackItem:SetLock(isLock)
    self.Lock.gameObject:SetActiveEx(isLock)
end

function XUiMainLineBackpackItem:SetSelect(isSelect)
    self.Grid:SetButtonState(isSelect and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end

function XUiMainLineBackpackItem:ShowReddot(isShow)
    self.Grid:ShowReddot(isShow)

    if self.Red then
        self.Red.gameObject:SetActiveEx(isShow)
    end
end

-- region 私有方法

function XUiMainLineBackpackItem:_RegisterButtonClicks()
    -- 在此处注册按钮事件
    -- XUiHelper.RegisterClickEvent(self, self.BtnGo, self.OnBtnGoClick, true)
end

function XUiMainLineBackpackItem:_RegisterSchedules()
    -- 在此处注册定时器
end

function XUiMainLineBackpackItem:_RemoveSchedules()
    -- 在此处移除定时器
end

function XUiMainLineBackpackItem:_RegisterListeners()
    -- 在此处注册事件监听
end

function XUiMainLineBackpackItem:_RemoveListeners()
    -- 在此处移除事件监听
end

function XUiMainLineBackpackItem:_RegisterRedPointEvents()
    -- 在此处注册红点事件
    -- self:AddRedPointEvent(...)
end

function XUiMainLineBackpackItem:_RefreshConsume()
    
end

function XUiMainLineBackpackItem:_InitItemGrid()
    if not self._Grid then
        self._Grid = XUiGridBWItem.New(self.ItemGrid, self, Handler(self, self.OnGridClick))
    end
end

function XUiMainLineBackpackItem:StopAnimationTimer()
    if not self._AnimationTimer then
        return
    end
    XScheduleManager.UnSchedule(self._AnimationTimer)
    self._AnimationTimer = false
end

function XUiMainLineBackpackItem:PlayEnableAnimation(index)
    --- 动画还没做好
    -- self:StopAnimationTimer()
    -- self.CanvasGroup.alpha = 0
    -- self._AnimationTimer = XScheduleManager.ScheduleOnce(function()
    --     self.GridEnable:PlayTimelineAnimation()
    --     self:StopAnimationTimer()
    -- end, 80 * index)
end

-- endregion

return XUiMainLineBackpackItem
