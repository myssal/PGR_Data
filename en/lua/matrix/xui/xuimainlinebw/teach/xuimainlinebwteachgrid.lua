---@class XUiMainLineBWTeachGrid : XUiNode
---@field BtnFirst XUiComponent.XUiButton
---@field TeachRed UnityEngine.RectTransform
---@field Parent XUiMainLineBWTeachMain
---@field _Control XBigWorldTeachControl
local XUiMainLineBWTeachGrid = XClass(XUiNode, "XUiMainLineBWTeachGrid")

function XUiMainLineBWTeachGrid:OnStart()
    self._Id = 0
    self._Index = 0

    self:_RegisterButtonClicks()
end

---@param config XTableBigWorldHelpCourse
function XUiMainLineBWTeachGrid:Refresh(config, index, isSelect, searchKey)
    local name = self._Control:GetSearchTeachName(config.Name, searchKey)

    self.BtnFirst:SetNameByGroup(0, name)

    self._Index = index
    self._Id = config.Id

    self:SetIsSelect(isSelect)
    self:_ShowReddot(not isSelect and not self._Control:CheckTeachIsRead(self._Id))

    if isSelect then
        self.Parent:ChangeSelect(index, self._Id)
    end
end

function XUiMainLineBWTeachGrid:OnDisable()
    self:StopAnimationTimer()
end

function XUiMainLineBWTeachGrid:StopAnimationTimer()
    if not self._AnimationTimer then
        return
    end
    XScheduleManager.UnSchedule(self._AnimationTimer)
    self._AnimationTimer = false
end

function XUiMainLineBWTeachGrid:PlayEnableAnimation(index)
    self:StopAnimationTimer()
    self.CanvasGroup.alpha = 0
    self._AnimationTimer = XScheduleManager.ScheduleOnce(function()
        self.BtnFirstEnable:PlayTimelineAnimation()
        self:StopAnimationTimer()
    end, 100 * index)
end

function XUiMainLineBWTeachGrid:SetIsSelect(isSelect)
    if isSelect then
        self.BtnFirst:SetButtonState(CS.UiButtonState.Select)
        self._Control:ReadTeach(self._Id)
    else
        self.BtnFirst:SetButtonState(CS.UiButtonState.Normal)
    end
end

function XUiMainLineBWTeachGrid:OnBtnFirstClick()
    self:SetIsSelect(true)
    self:_ShowReddot(false)
    self.Parent:ChangeSelect(self._Index, self._Id)
end

function XUiMainLineBWTeachGrid:_RegisterButtonClicks()
    self.BtnFirst:AddEventListener(handler(self, self.OnBtnFirstClick))
end

function XUiMainLineBWTeachGrid:_ShowReddot(isActive)
    self.TeachRed.gameObject:SetActiveEx(isActive)
end

return XUiMainLineBWTeachGrid
