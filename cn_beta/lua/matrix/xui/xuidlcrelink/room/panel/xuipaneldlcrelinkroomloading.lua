---@class XUiPanelDlcRelinkRoomLoading : XUiNode
---@field private _Control XDlcRelinkControl
local XUiPanelDlcRelinkRoomLoading = XClass(XUiNode, "XUiPanelDlcRelinkRoomLoading")

local LOADING_DURATION = 1

--region 生命周期
function XUiPanelDlcRelinkRoomLoading:OnDestroy()
    self:ClearLoading()
end
--endregion

--region Loading
---@param onFinished function
function XUiPanelDlcRelinkRoomLoading:StartLoading(onFinished)
    self._OnLoadingFinished = onFinished
    if self.Progress then
        self.Progress.fillAmount = 0
    end
    self:Open()
    self:PlayLoadingAnimation("Enable")
end

function XUiPanelDlcRelinkRoomLoading:PlayLoadingAnimation(animationName)
    self:PlayAnimation(animationName, function(isFinished)
        if not self:IsValid() or not self:IsNodeShow() then
            return
        end
        -- 动画中断也会回调false，只有完整播完才允许进入下一阶段。
        if not isFinished then
            return
        end
        if animationName == "Enable" then
            self:StartLoadingProgress()
        else
            self:FinishLoading()
        end
    end)
end

function XUiPanelDlcRelinkRoomLoading:StartLoadingProgress()
    self._LoadingTime = 0
    self._IsLoadingProgress = true
    self:PlayAnimation("Loop", nil, nil, CS.UnityEngine.Playables.DirectorWrapMode.Loop)
    XScheduleManagerPro.ScheduleForever(self._OnLoadingProgressScheduleCb, self, 0)
    -- TODO 战斗初始化，先临时放在这里，后续等战斗那边优化后在调整。
    XMVCA.XDlcRelink:DlcInitFight()
end

function XUiPanelDlcRelinkRoomLoading:_OnLoadingProgressScheduleCb()
    if not self:IsValid() or not self:IsNodeShow() then
        self:StopLoadingProgress()
        return
    end
    if not self._IsLoadingProgress then
        return
    end

    self._LoadingTime = math.min(self._LoadingTime + CS.UnityEngine.Time.deltaTime, LOADING_DURATION)
    if self.Progress then
        self.Progress.fillAmount = self._LoadingTime / LOADING_DURATION
    end
    if self._LoadingTime >= LOADING_DURATION then
        self:StopLoadingProgress()
        self:StopAnimation("Loop", false, false)
        self:PlayLoadingAnimation("Disable")
    end
end

function XUiPanelDlcRelinkRoomLoading:StopLoadingProgress()
    self._IsLoadingProgress = false
    XScheduleManagerPro.UnSchedule(self._OnLoadingProgressScheduleCb, self)
end

function XUiPanelDlcRelinkRoomLoading:FinishLoading()
    local onFinished = self._OnLoadingFinished
    self:Close()
    if onFinished then
        onFinished()
    end
end

function XUiPanelDlcRelinkRoomLoading:ClearLoading()
    self:StopLoadingProgress()
    self._OnLoadingFinished = nil
end
--endregion

return XUiPanelDlcRelinkRoomLoading
