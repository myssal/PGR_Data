-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightNarrateCellView : XUiNode 解说词单条字幕
---@field TxtCommentaryName UnityEngine.UI.Text 解说员名称
---@field TxtSubtitle UnityEngine.UI.Text 台词内容
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightNarrateView
---@field _Control XRaceControl
-- TODO 扩音器 icon：prefab 节点未挂，挂上后在 AUTO FIELDS 内补注解并随 Show 显示
local XUiRaceFightNarrateCellView = XClass(XUiNode, "XUiRaceFightNarrateCellView")

function XUiRaceFightNarrateCellView:OnDisable()
    self:_StopAnimations()
end

---@param name string 解说员名称
---@param text string 台词内容
function XUiRaceFightNarrateCellView:Show(name, text)
    self:_StopAnimations()
    self.TxtCommentaryName.text = name
    self.TxtSubtitle.text = text
    self:Open()
    self:PlayAnimation("NarrateCellEnable")
end

function XUiRaceFightNarrateCellView:PlayDestroyAnim(onFinished, callbackSelf)
    self:_StopAnimations()
    if not self:GetTimelineTransform("NarrateCellMoveUp") then
        self:Hide()
        onFinished(callbackSelf, self)
        return
    end
    self:PlayAnimation("NarrateCellMoveUp", function(finished)
        if finished then
            self:Hide()
            onFinished(callbackSelf, self)
        end
    end)
end

function XUiRaceFightNarrateCellView:Hide()
    self:_StopAnimations()
    self:Close()
end

function XUiRaceFightNarrateCellView:_StopAnimations()
    self:StopAnimation("NarrateCellEnable", true, false)
    self:StopAnimation("NarrateCellMoveUp", true, false)
end

return XUiRaceFightNarrateCellView
