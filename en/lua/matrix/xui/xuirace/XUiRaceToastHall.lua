--region 界面声明

local MoveSpeedConfigKey = "TipMoveSpeed"
local WaitCloseTimeConfigKey = "WaitCloseTipTime"
local LoopTipTimeConfigKey = "LoopTipTime"
local HalfFactor = 0.5
local RaceMainUiName = "UiRaceMain"

---@class XUiRaceToastHall : XLuaUi 主界面滚动条
---@field _Control XRaceControl
---@field private _MathLerp fun(a:number, b:number, t:number):number 线性插值函数缓存
---@field private _LayoutRebuilder any 布局重建工具缓存
---@field private _MoveSpeed number 单次滚动持续时长（秒）
---@field private _WaitCloseTime number 滚动结束后等待关闭时长（毫秒）
---@field private _LoopTipTime number 聊天播报循环间隔时长（毫秒）
---@field private _TipType number|nil 当前播报类型
---@field private _CurTipData XTableRaceBroadcast|nil 当前展示或待展示的播报配置
---@field private _IsAnimReady boolean 入场动画是否已播放完成
---@field private _MainMoveTimer number|nil 主界面滚动补间定时器Id
---@field private _MainWaitTimer number|nil 主界面等待关闭定时器Id
---@field private _MoveTimer number|nil 聊天播报滚动补间定时器Id
---@field private _EndTimer number|nil 聊天播报循环或关闭等待定时器Id
local XUiRaceToastHall = XLuaUiManager.Register(XLuaUi, "UiRaceToastHall")

--endregion 界面声明

--region 生命周期与事件

function XUiRaceToastHall:OnAwake()
    self._MathLerp = CS.UnityEngine.Mathf.Lerp
    self._LayoutRebuilder = CS.UnityEngine.UI.LayoutRebuilder
    self._MoveSpeed = self._Control:GetIntClientConfig(MoveSpeedConfigKey)
    self._WaitCloseTime = self._Control:GetIntClientConfig(WaitCloseTimeConfigKey) * XScheduleManager.SECOND
    self._LoopTipTime = self._Control:GetIntClientConfig(LoopTipTimeConfigKey) * XScheduleManager.SECOND
    self._IsAnimReady = false
    self.BtnRaceToast.CallBack = handler(self, self.OnBtnRaceToastClick)

    XEventManager.AddEventListener(XEventId.EVENT_SCENE_UIMAIN_DISABLE, self.CloseMainTip, self)
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_UICHAT_DISABLE, self.CloseChatTip, self)
    XEventManager.AddEventListener(XEventId.EVENT_RACE_TOAST_HALL_UPDATE, self.ShowTip, self)
end

function XUiRaceToastHall:OnGetEvents()
    return { CS.XEventId.EVENT_UI_ALLOWOPERATE }
end

function XUiRaceToastHall:OnNotify(evt, ui)
    if evt == CS.XEventId.EVENT_UI_ALLOWOPERATE and ui == self.Ui then
        self._IsAnimReady = true
        if self._CurTipData then
            self:_StartTipScroll()
        end
    end
end

function XUiRaceToastHall:OnStart(data, tipType)
    self:ShowTip(data, tipType)
end

function XUiRaceToastHall:OnDisable()
    self._IsAnimReady = false
    self:_StopAllTipTimers()
end

function XUiRaceToastHall:OnDestroy()
    self:_StopAllTipTimers()
    self._CurTipData = nil
    self._MathLerp = nil
    self._LayoutRebuilder = nil
    XMVCA.XRace:SetTipShowing(self._TipType, false)
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UIMAIN_DISABLE, self.CloseMainTip, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UICHAT_DISABLE, self.CloseChatTip, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_RACE_TOAST_HALL_UPDATE, self.ShowTip, self)
end

--endregion 生命周期与事件

--region 播报准备与滚动

---@param data XTableRaceBroadcast
---@param tipType number
function XUiRaceToastHall:ShowTip(data, tipType)
    if not data then
        return
    end
    self._CurTipData = data
    self._TipType = tipType
    XMVCA.XRace:SetTipShow(tipType, data.Id)

    self:_StopAllTipTimers()
    self:_PrepareTipView(data, tipType)

    if self._IsAnimReady then
        self:_StartTipScroll()
    end
end

---@param data XTableRaceBroadcast
---@param tipType number
function XUiRaceToastHall:_PrepareTipView(data, tipType)
    if tipType == XEnumConst.Race.Tip.Main then
        self.PanelMain.gameObject:SetActiveEx(true)
        self.PanelRace.gameObject:SetActiveEx(false)
        self.Txt.text = data.Desc
        if not self._IsAnimReady then
            self.Content.gameObject:SetActiveEx(false)
        end
    elseif tipType == XEnumConst.Race.Tip.Chat then
        self.PanelMain.gameObject:SetActiveEx(false)
        self.PanelRace.gameObject:SetActiveEx(true)
        self.BtnRaceToast:SetNameByGroup(0, string.format(data.Desc, data.BeforeTime))
        if not self._IsAnimReady then
            self.Content1.gameObject:SetActiveEx(false)
            self.Content2.gameObject:SetActiveEx(false)
        end
    end
end

function XUiRaceToastHall:_StartTipScroll()
    if not self._IsAnimReady or not self._CurTipData then
        return
    end
    if self._TipType == XEnumConst.Race.Tip.Main then
        self:_StartMainScroll(self._CurTipData)
    elseif self._TipType == XEnumConst.Race.Tip.Chat then
        self:_StartChatScroll(self._CurTipData)
    end
end

---依据内容节点的水平锚点与轴心计算跑马灯起止 anchoredPosition.x：
---起点使内容左边缘贴齐视口右边缘，终点使内容右边缘贴齐视口左边缘，兼容左对齐/居中/右对齐及任意自定义锚点轴心。
---@param viewportRect UnityEngine.RectTransform 视口节点（内容节点的直接父容器或等宽参考视口）
---@param contentRect UnityEngine.RectTransform 滚动内容节点
---@return number startPosX 起点X
---@return number endPosX 终点X
function XUiRaceToastHall:_CalcHorizontalScrollBounds(viewportRect, contentRect)
    local anchorMin = contentRect.anchorMin
    local anchorMax = contentRect.anchorMax
    local pivot = contentRect.pivot
    local anchorCenterX = (anchorMin.x + anchorMax.x) * HalfFactor
    local pivotX = pivot.x
    local viewportWidth = viewportRect.rect.width
    local contentWidth = contentRect.rect.width
    local startPosX = viewportWidth * (1 - anchorCenterX) + contentWidth * pivotX
    local endPosX = -(viewportWidth * anchorCenterX + contentWidth * (1 - pivotX))
    return startPosX, endPosX
end

---@param data XTableRaceBroadcast
function XUiRaceToastHall:_StartMainScroll(data)
    self:_StopAllTipTimers()
    self.Txt.text = data.Desc
    self.Content.gameObject:SetActiveEx(true)

    self._LayoutRebuilder.ForceRebuildLayoutImmediate(self.Content)
    local startPosX, endPosX = self:_CalcHorizontalScrollBounds(self.Viewport, self.Content)
    self.Content.anchoredPosition = Vector2(startPosX, 0)
    local isFinished = false
    local moveTimer
    moveTimer = XUiHelper.Tween(self._MoveSpeed, function(t)
        if XTool.UObjIsNil(self.Content) then
            return true
        end
        self.Content.anchoredPosition = Vector2(self._MathLerp(startPosX, endPosX, t), 0)
    end, function()
        isFinished = true
        if moveTimer then
            self:_RemoveTimerIdAndDoCallback(moveTimer)
        end
        if self._MainMoveTimer == moveTimer then
            self._MainMoveTimer = nil
        end
        local waitTimer = XScheduleManager.ScheduleOnce(handler(self, self.Close), self._WaitCloseTime)
        self._MainWaitTimer = waitTimer
        self:_AddTimerId(waitTimer)
    end)
    if not isFinished and moveTimer then
        self._MainMoveTimer = moveTimer
        self:_AddTimerId(moveTimer)
    end
end

---@param data XTableRaceBroadcast
function XUiRaceToastHall:_StartChatScroll(data)
    self:_StopAllTipTimers()
    self.BtnRaceToast:SetNameByGroup(0, string.format(data.Desc, data.BeforeTime))
    self.Content1.gameObject:SetActiveEx(true)
    self.Content2.gameObject:SetActiveEx(true)

    self._LayoutRebuilder.ForceRebuildLayoutImmediate(self.Content1)
    self._LayoutRebuilder.ForceRebuildLayoutImmediate(self.Content2)

    --Press 节点在未按下时处于隐藏态，Content2 可能拿不到最新重算宽度，统一以激活态 Content1 边界同步驱动两者
    local startPosX, endPosX = self:_CalcHorizontalScrollBounds(self.Viewport1, self.Content1)
    self.Content1.anchoredPosition = Vector2(startPosX, 0)
    self.Content2.anchoredPosition = Vector2(startPosX, 0)

    local isFinished = false
    local moveTimer
    moveTimer = XUiHelper.Tween(self._MoveSpeed, function(t)
        if XTool.UObjIsNil(self.Content1) or XTool.UObjIsNil(self.Content2) then
            return true
        end
        local curPosX = self._MathLerp(startPosX, endPosX, t)
        self.Content1.anchoredPosition = Vector2(curPosX, 0)
        self.Content2.anchoredPosition = Vector2(curPosX, 0)
    end, function()
        isFinished = true
        if moveTimer then
            self:_RemoveTimerIdAndDoCallback(moveTimer)
        end
        if self._MoveTimer == moveTimer then
            self._MoveTimer = nil
        end
        if data.IsStill then
            local endTimer
            endTimer = XScheduleManager.ScheduleOnce(function()
                if endTimer then
                    self:_RemoveTimerIdAndDoCallback(endTimer)
                end
                if self._EndTimer == endTimer then
                    self._EndTimer = nil
                end
                if not self._IsAnimReady or self._CurTipData ~= data then
                    return
                end
                self:_StartChatScroll(data)
            end, self._LoopTipTime)
            self._EndTimer = endTimer
            self:_AddTimerId(endTimer)
        else
            local endTimer = XScheduleManager.ScheduleOnce(handler(self, self.Close), self._WaitCloseTime)
            self._EndTimer = endTimer
            self:_AddTimerId(endTimer)
        end
    end)
    if not isFinished and moveTimer then
        self._MoveTimer = moveTimer
        self:_AddTimerId(moveTimer)
    end
end

function XUiRaceToastHall:_StopAllTipTimers()
    if self._MainMoveTimer then
        self:StopTweener(self._MainMoveTimer)
        self._MainMoveTimer = nil
    end
    if self._MainWaitTimer then
        self:StopTweener(self._MainWaitTimer)
        self._MainWaitTimer = nil
    end
    if self._MoveTimer then
        self:StopTweener(self._MoveTimer)
        self._MoveTimer = nil
    end
    if self._EndTimer then
        self:StopTweener(self._EndTimer)
        self._EndTimer = nil
    end
end

--endregion 播报准备与滚动

--region 按钮与关闭响应

function XUiRaceToastHall:OnBtnRaceToastClick()
    if not XMVCA.XDlcRelink:CheckCanOpenOtherFunction() then
        return
    end
    if XLuaUiManager.IsStackUiOpen(RaceMainUiName) or XLuaUiManager.IsUiPushing(RaceMainUiName) then
        return
    end
    XMVCA.XRace:OpenMain()
end

function XUiRaceToastHall:CloseMainTip()
    if self._TipType == XEnumConst.Race.Tip.Main then
        self:Close()
    end
end

function XUiRaceToastHall:CloseChatTip()
    if self._TipType == XEnumConst.Race.Tip.Chat then
        self:Close()
    end
end

--endregion 按钮与关闭响应

--region 模块导出

return XUiRaceToastHall

--endregion 模块导出
