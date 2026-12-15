-- ======== AUTO FIELDS BEGIN ========
---@class XUiGridRacePopupEventRecordLabel : XUiNode
---@field TxtDay UnityEngine.UI.Text
---@field TagToday UnityEngine.RectTransform
---@field TriggerBtn XUiComponent.XUiButton
---@field TxtDayPress UnityEngine.UI.Text
---@field TxtDaySelect UnityEngine.UI.Text
-- ======== AUTO FIELDS END ========
---@field Parent XUiRacePopupEventRecord
---@field private _RaceId number|nil 当前页签对应的比赛Id
local XUiGridRacePopupEventRecordLabel = XClass(XUiNode, "XUiGridRacePopupEventRecordLabel")

--region 模块常量

-- 页签日期格式，斜杠加引号转义，避免被当成日期分隔符占位符替换成当前区域的分隔符
local DayFormat = "MM'/'dd"
local XUiRespondBarrierType = CS.XUiComponent.XUiButton.XUiRespondBarrierType
-- 选中页签要屏蔽的指针键：Mouse0对应左键与触屏点击，Mouse1右键，Mouse2中键
-- 逐个传给SetBarrierType/RemoveBarrierType按位增删，不在Lua侧合并枚举值
local SelectedBarrierTypes = {
    XUiRespondBarrierType.Mouse0,
    XUiRespondBarrierType.Mouse1,
    XUiRespondBarrierType.Mouse2,
}

--endregion 模块常量

--region 生命周期

function XUiGridRacePopupEventRecordLabel:OnStart()
    self:RegisterComponentListeners()
end

function XUiGridRacePopupEventRecordLabel:OnEnable()
end

function XUiGridRacePopupEventRecordLabel:OnDisable()
end

function XUiGridRacePopupEventRecordLabel:OnDestroy()
end

--endregion 生命周期

--region UI 事件注册与响应

function XUiGridRacePopupEventRecordLabel:RegisterComponentListeners()
    --改成Toggle型：组件只在Normal与Select间切换，按下时不再压成Press（XUiButton.OnPointerDown只对Button型生效）
    self.TriggerBtn.ButtonType = CS.UiButtonType.Toggle
    self.TriggerBtn:AddEventListener(handler(self, self.OnTriggerBtnClick))
end

-- 选中判定与整表刷新由宿主负责，格子只上报被点的是哪一场
function XUiGridRacePopupEventRecordLabel:OnTriggerBtnClick()
    if self.Parent:GetSelectedRaceId() == self._RaceId then
        return
    end
    self.Parent:OnLabelGridClick(self._RaceId)
end

--endregion UI 事件注册与响应

--region 刷新

---@param data XRaceEventRecordGroup
function XUiGridRacePopupEventRecordLabel:Refresh(data)
    self._RaceId = data.RaceId
    self:_RefreshDay(data)
    self:_RefreshTodayTag(data)
    self:_RefreshSelectState()
    self:_RefreshRedPoint()
end

---开赛时间戳来自etcd，未下发时留空

function XUiGridRacePopupEventRecordLabel:_RefreshDay(data)
    local startTime = data.StartTimeLong
    local dayText = startTime and XTime.TimestampToGameDateTimeString(startTime, DayFormat) or ""
    --TxtDay/TxtDayPress/TxtDaySelect是同一文案在Normal/Press/Select三种按钮状态下各自的Text组件，显隐由TriggerBtn的按钮状态自动切换，这里统一赋值
    self.TxtDay.text = dayText
    self.TxtDayPress.text = dayText
    self.TxtDaySelect.text = dayText
end

function XUiGridRacePopupEventRecordLabel:_RefreshTodayTag(data)
    local startTime = data.StartTimeLong
    local isToday = startTime ~= nil and XTime.IsToday(XTime.GetServerNowTimestamp(), startTime)
    self.TagToday.gameObject:SetActiveEx(isToday)
end

---格子会被列表回收复用，选中态每次都向宿主重新查询，不在格子内缓存
---进入选中态时屏蔽全部指针键，组件在OnPointerDown/Up/Click三个入口提前返回，
---既不翻转状态也不派发点击，视觉停在Select；退出选中态时撤销屏障恢复可点
---状态与屏障必须成对设置：任何改变宿主选中数据的路径都要回到本函数，
---否则会留下看着未选中却点不动的死按钮
function XUiGridRacePopupEventRecordLabel:_RefreshSelectState()
    local isSelected = self.Parent:GetSelectedRaceId() == self._RaceId
    self.TriggerBtn:SetButtonState(isSelected and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    for _, barrierType in ipairs(SelectedBarrierTypes) do
        if isSelected then
            self.TriggerBtn:SetBarrierType(barrierType)
        else
            self.TriggerBtn:RemoveBarrierType(barrierType)
        end
    end
end

---格子会被列表回收复用，红点每次都向宿主重新查询，不在格子内缓存

function XUiGridRacePopupEventRecordLabel:_RefreshRedPoint()
    self.TriggerBtn:ShowReddot(self.Parent:IsShowLabelRedPoint(self._RaceId))
end

--endregion 刷新

return XUiGridRacePopupEventRecordLabel
