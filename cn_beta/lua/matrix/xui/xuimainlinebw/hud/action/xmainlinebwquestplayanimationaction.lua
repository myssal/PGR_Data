local XMainLineBWQuestBaseAction = require("XUi/XUiMainLineBW/Hud/Action/XMainLineBWQuestBaseAction")

---@class XMainLineBWQuestPlayAnimationAction : XMainLineBWQuestBaseAction
---@field _Transform UnityEngine.Transform
local XMainLineBWQuestPlayAnimationAction = XClass(XMainLineBWQuestBaseAction, "XMainLineBWQuestPlayAnimationAction")

local WrapHold = CS.UnityEngine.Playables.DirectorWrapMode.Hold

function XMainLineBWQuestPlayAnimationAction:OnInit(transform, ...)
    self._Transform = transform
    self._IsPlaying = false
end

function XMainLineBWQuestPlayAnimationAction:Execute()
    if XTool.UObjIsNil(self._Transform) then
        return self:Finish()
    end

    if not self._Transform.gameObject.activeInHierarchy then
        return self._Container:Pause()
    end

    self._IsPlaying = true
    self._Transform:PlayTimelineAnimation(function(isFinish)
        if isFinish then
            self:Finish()
        end
    end, nil, WrapHold, true)
end

function XMainLineBWQuestPlayAnimationAction:OnFinish()
    self._Transform = nil
    self._IsPlaying = false
end

function XMainLineBWQuestPlayAnimationAction:OnPause()
    if self._IsPlaying then
        return
    end
    self._Container:InsertFirst(self)
end

function XMainLineBWQuestPlayAnimationAction:OnResume()
    --已经播放了，等待播放完成回调往后执行
    if self._IsPlaying then
        return
    end
    XMainLineBWQuestBaseAction.OnResume(self)
end

function XMainLineBWQuestPlayAnimationAction:GetActionType()
    return XMainLineBWQuestBaseAction.ActionType.PlayAnimation
end

return XMainLineBWQuestPlayAnimationAction