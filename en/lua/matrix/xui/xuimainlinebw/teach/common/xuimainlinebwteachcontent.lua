local XUiMainLineBWTeachVisual = require("XUi/XUiMainLineBW/Teach/Common/XUiMainLineBWTeachVisual")
local XUiMainLineBWTeachDot = require("XUi/XUiMainLineBW/Teach/Common/XUiMainLineBWTeachDot")

---@class XUiMainLineBWTeachContent : XUiNode
---@field Visual UnityEngine.RectTransform
---@field PanelDot UnityEngine.RectTransform
---@field GridDot UnityEngine.RectTransform
---@field BtnLast XUiComponent.XUiButton
---@field BtnNext XUiComponent.XUiButton
---@field TxtTeachTitle UnityEngine.UI.Text
---@field TxtTeach UnityEngine.UI.Text
---@field _Control XBigWorldTeachControl
local XUiMainLineBWTeachContent = XClass(XUiNode, "XUiMainLineBWTeachContent")

function XUiMainLineBWTeachContent:OnStart()
    self._TeachId = 0
    self._DotCount = 0
    self._CurrentIndex = 1

    ---@type XUiMainLineBWTeachVisual
    self._VisualUi = XUiMainLineBWTeachVisual.New(self.Visual, self)

    ---@type XUiMainLineBWTeachDot[]
    self._TeachDotList = {}

    self:_RegisterButtonClicks()
end

function XUiMainLineBWTeachContent:Refresh(teachId)
    self._TeachId = teachId
    self._CurrentIndex = 1

    self:_Refresh()
end

function XUiMainLineBWTeachContent:OnBtnLastClick()
    self:_RefreshContent(self._CurrentIndex - 1, self._CurrentIndex)
    self:_RefreshButton()
end

function XUiMainLineBWTeachContent:OnBtnNextClick()
    self:_RefreshContent(self._CurrentIndex + 1, self._CurrentIndex)
    self:_RefreshButton()
end

function XUiMainLineBWTeachContent:_Refresh()
    self:_RefreshDotList()
    self:_RefreshContent(self._CurrentIndex)
    self:_RefreshButton()
end

function XUiMainLineBWTeachContent:_RegisterButtonClicks()
    self.BtnLast:AddEventListener(handler(self, self.OnBtnLastClick))
    self.BtnNext:AddEventListener(handler(self, self.OnBtnNextClick))
end

function XUiMainLineBWTeachContent:_RefreshContent(index, oldIndex)
    self._CurrentIndex = index
    self.TxtTeachTitle.text = self._Control:GetTeachContentNameByTeachIdAndIndex(self._TeachId, index)
    self.TxtTeach.text = self._Control:GetTeachContentDescByTeachIdAndIndex(self._TeachId, index)
    self._VisualUi:Refresh(self._Control:GetTeachContentIdByTeachIdAndIndex(self._TeachId, index))
    self:_RefreshCurrentDot(oldIndex)
end

function XUiMainLineBWTeachContent:_RefreshDotList()
    local count = self._Control:GetTeachContentCountByTeachId(self._TeachId)

    self._DotCount = count
    for i = 1, count do
        local dot = self._TeachDotList[i]

        if not dot then
            local dotGrid = XUiHelper.Instantiate(self.GridDot, self.PanelDot)

            dot = XUiMainLineBWTeachDot.New(dotGrid, self)
            self._TeachDotList[i] = dot
        end

        dot:Open()
        dot:Refresh(i == self._CurrentIndex)
    end
    for i = count + 1, table.nums(self._TeachDotList) do
        self._TeachDotList[i]:Close()
    end
    self.GridDot.gameObject:SetActiveEx(false)
end

function XUiMainLineBWTeachContent:_RefreshCurrentDot(oldIndex)
    local dot = self._TeachDotList[self._CurrentIndex]

    if dot then
        dot:Refresh(true)
    end
    if oldIndex then
        local oldDot = self._TeachDotList[oldIndex]

        if oldDot then
            oldDot:Refresh(false)
        end
    end
end

function XUiMainLineBWTeachContent:_RefreshButton()
    if self._DotCount == 1 then
        self.BtnNext.gameObject:SetActiveEx(false)
        self.BtnLast.gameObject:SetActiveEx(false)
    else
        if self._CurrentIndex < self._DotCount then
            self.BtnNext.gameObject:SetActiveEx(true)
        else
            self.BtnNext.gameObject:SetActiveEx(false)
        end
        if self._CurrentIndex > 1 then
            self.BtnLast.gameObject:SetActiveEx(true)
        else
            self.BtnLast.gameObject:SetActiveEx(false)
        end
    end
end

return XUiMainLineBWTeachContent
