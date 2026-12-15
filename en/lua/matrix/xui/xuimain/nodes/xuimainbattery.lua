-- XUiMainBattery：XUiNode 子类，承载主界面电量功能（状态切换/特效时间线/限时道具提示）。
-- 由 XUiMainRightTop 创建，挂 PanelRightTop 节点反射电量字段；
-- 电量特效节点（ChargeAnimator/各 Timeline）由 UiMain 场景加载后调 InitSceneRoot 注入。
-- 兼容旧 UiMain：特效节点由根面板 XUiMain:InitSceneRoot 构建，未注入时经 _GetEffectNode 回退读 RootUi。
local CSXTextManagerGetText = CS.XTextManager.GetText
local TipTimeLimitItemsLeftTime = CS.XGame.ClientConfig:GetInt("TipTimeLimitItemsLeftTime")    -- 限时道具提示时间
local TipBatteryLeftTime = CS.XGame.ClientConfig:GetInt("TipBatteryLeftTime")    -- 限时血清道具提示时间
local TipBatteryRefreshGap = 30     -- 限时血清道具刷新间隔
local BatteryComponent = CS.XUiBattery
local DateStartTime = CS.XGame.ClientConfig:GetString("BackgroundChangeTimeStr")
local DateEndTime = CS.XGame.ClientConfig:GetString("BackgroundChangeTimeEnd")
local LastMainUiChargeState = XUiMainChargeState.None

local LowPowerState = {
    Full = 1,
    Low = 2,
    LowToFull = 3,
    FullToLow = 4,
    None = 5,
}

---@class XUiMainBattery : XUiNode
local XUiMainBattery = XClass(XUiNode, "XUiMainBattery")

XUiMainBattery.LowPowerState = LowPowerState

function XUiMainBattery:OnStart(rootUi)
    self.RootUi = rootUi
    self.LowPowerState = LowPowerState
    self:ResetBatteryTime()
    self:UpdateTimeLimitItemTipTimer()
    self.LowPowerValue = CS.XGame.ClientConfig:GetFloat("UiMainLowPowerValue")
end

function XUiMainBattery:OnEnable()
    if not self.IsPreview then
        --延迟更新，解决可能存在的当帧问题（Mono状态未更新）
        self._DelayRefreshTimeId = XScheduleManager.Schedule(function()
            self:UpdateSceneState()
            self._DelayRefreshTimeId = nil
        end, 0.1 * XScheduleManager.SECOND, 1, 0)
    end

    self:ResetBatteryTime()

    self.BatteryEffectSchedule = XScheduleManager.ScheduleForever(function()
        self:UpdateSceneState()
    end, 5 * XScheduleManager.SECOND)

    self.BatteryTimeSchedule = XScheduleManager.ScheduleForever(function()
        self:UpdateTimeLimitItemTipTimer()
    end, XScheduleManager.SECOND)

    XEventManager.AddEventListener(XEventId.EVENT_SCENE_PREVIEW, self.OnScenePreview, self)
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_UIMAIN_STATE_CHANGE, self.OnBackGroupPreview, self)
    XEventManager.AddEventListener(XEventId.EVENT_TIMELIMIT_ITEM_USE, self.ResetBatteryTime, self)
end

function XUiMainBattery:OnDisable()
    if self._DelayRefreshTimeId then
        XScheduleManager.UnSchedule(self._DelayRefreshTimeId)
        self._DelayRefreshTimeId = nil
    end

    XScheduleManager.UnSchedule(self.BatteryEffectSchedule)
    if self.BatteryTimeSchedule then
        XScheduleManager.UnSchedule(self.BatteryTimeSchedule)
        self.BatteryTimeSchedule = nil
    end
    LastMainUiChargeState = XUiMainChargeState.None
    self:ChangeLowPowerState(self.LowPowerState.None)

    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_PREVIEW, self.OnScenePreview, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UIMAIN_STATE_CHANGE, self.OnBackGroupPreview, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_TIMELIMIT_ITEM_USE, self.ResetBatteryTime, self)
end

-- 限时道具提示
function XUiMainBattery:UpdateTimeLimitItemTipTimer()
    local nowTime = XTime.GetServerNowTimestamp()
    if nowTime - self.LastTipBatteryRefreshTime < TipBatteryRefreshGap then
        return
    end
    self.LastTipBatteryRefreshTime = nowTime

    -- 血清道具
    if not XTool.UObjIsNil(self.TxtBatteryLeftTime) then
        local leftTime = XDataCenter.ItemManager.GetBatteryMinLeftTime()
        if leftTime > 0 and leftTime <= TipBatteryLeftTime then
            self.TxtBatteryLeftTime.text = CSXTextManagerGetText("BatteryLeftTime", XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.MAINBATTERY))
            self.TxtBatteryLeftTime.transform.parent.gameObject:SetActiveEx(true)
        else
            self.TxtBatteryLeftTime.transform.parent.gameObject:SetActiveEx(false)
        end
    end

    --背包道具
    -- TODO[TxtItemLeftTime 节点不存在，先跳过，待 prefab 补节点后恢复]
    if not XTool.UObjIsNil(self.TxtItemLeftTime) then
        local leftTime = XDataCenter.ItemManager.GetTimeLimitItemsMinLeftTime()
        if leftTime > 0 and leftTime <= TipTimeLimitItemsLeftTime then
            local timeStr = XUiHelper.GetBagTimeLimitTimeStrAndBg(leftTime)
            self.TxtItemLeftTime.text = CSXTextManagerGetText("TimeLimitItemLeftTime", timeStr)
            self.TxtItemLeftTime.transform.parent.gameObject:SetActiveEx(true)
        else
            self.TxtItemLeftTime.transform.parent.gameObject:SetActiveEx(false)
        end
    end
end

function XUiMainBattery:ResetBatteryTime()
    self.LastTipBatteryRefreshTime = 0
end

--更新主页面低电量状态效果
--打开窗口电量状态判断
function XUiMainBattery:UpdateChargeState()
    --v4.2新增场景控制功能
    local sceneId = XDataCenter.PhotographManager.GetCurSceneId()
    local option = XMVCA.XSwitchableScene:GetSceneSetting(sceneId)
    local curMainUiChargeState = XUiMainChargeState.None

    if option == XEnumConst.SwitchableScene.Setting.Power.Auto then
        if BatteryComponent.IsCharging then
            curMainUiChargeState = XUiMainChargeState.Charge
        else
            if BatteryComponent.BatteryLevel > self.LowPowerValue then
                curMainUiChargeState = XUiMainChargeState.Enough
            else
                curMainUiChargeState = XUiMainChargeState.LowPower
            end
        end
    elseif option == XEnumConst.SwitchableScene.Setting.Power.Full then
        curMainUiChargeState = XUiMainChargeState.Enough
    elseif option == XEnumConst.SwitchableScene.Setting.Power.Low then
        curMainUiChargeState = XUiMainChargeState.LowPower
    end

    return curMainUiChargeState
end

-- v1.29 更新主页面昼夜状态效果
function XUiMainBattery:UpdateDateState()
    --v4.2新增场景控制功能
    local sceneId = XDataCenter.PhotographManager.GetCurSceneId()
    local option = XMVCA.XSwitchableScene:GetSceneSetting(sceneId)
    local curMainUiChargeState = XUiMainChargeState.None

    if option == XEnumConst.SwitchableScene.Setting.Data.Auto then
        local startTime = XTime.ParseToTimestamp(DateStartTime)
        local endTime = XTime.ParseToTimestamp(DateEndTime)
        local nowTime = XTime.ParseToTimestamp(CS.System.DateTime.Now:ToLocalTime():ToString())

        if startTime > nowTime and nowTime > endTime then
            curMainUiChargeState = XUiMainChargeState.Enough
        else
            curMainUiChargeState = XUiMainChargeState.LowPower
        end
    elseif option == XEnumConst.SwitchableScene.Setting.Data.Day then
        curMainUiChargeState = XUiMainChargeState.Enough
    elseif option == XEnumConst.SwitchableScene.Setting.Data.Night then
        curMainUiChargeState = XUiMainChargeState.LowPower
    end

    return curMainUiChargeState
end

-- v1.29 新增主界面场景状态切换类型
function XUiMainBattery:UpdateSceneState()
    local curMainUiChargeState

    local curSceneId = XDataCenter.PhotographManager.GetCurSceneId()
    local backgroundType = curSceneId and XPhotographConfigs.GetBackgroundTypeById(curSceneId) or nil
    if backgroundType == XPhotographConfigs.BackGroundType.Gyro then
        curMainUiChargeState = XUiMainChargeState.None
    elseif backgroundType == XPhotographConfigs.BackGroundType.PowerSaved then
        curMainUiChargeState = self:UpdateChargeState()
    else
        curMainUiChargeState = self:UpdateDateState()
    end

    if not curMainUiChargeState or curMainUiChargeState == LastMainUiChargeState then
        return
    end
    if LastMainUiChargeState == XUiMainChargeState.None then --初始状态
        if curMainUiChargeState == XUiMainChargeState.Charge or curMainUiChargeState == XUiMainChargeState.Enough then -- 从无状态到指定状态
            self:ChangeLowPowerState(self.LowPowerState.Full)
        elseif curMainUiChargeState == XUiMainChargeState.LowPower then
            self:ChangeLowPowerState(self.LowPowerState.Low)
        end
    elseif LastMainUiChargeState == XUiMainChargeState.Charge or LastMainUiChargeState == XUiMainChargeState.Enough then -- 从电量充足或者充电到低电量
        if curMainUiChargeState == XUiMainChargeState.LowPower then
            self:ChangeLowPowerState(self.LowPowerState.FullToLow)
        else
            self:ChangeLowPowerState(self.LowPowerState.Full)
        end
    elseif LastMainUiChargeState == XUiMainChargeState.LowPower then -- 从低电量到充电或者电量充足
        if curMainUiChargeState == XUiMainChargeState.Charge or curMainUiChargeState == XUiMainChargeState.Enough then
            self:ChangeLowPowerState(self.LowPowerState.LowToFull)
        else
            self:ChangeLowPowerState(self.LowPowerState.Low)
        end
    end

    LastMainUiChargeState = curMainUiChargeState
end

-- v1.29 关场景模式改变监听（进入预览后停止场景状态轮询）
function XUiMainBattery:OnScenePreview()
    -- 取消主界面的延迟刷新，避免按场景设置重算并覆盖当前预览状态。
    if self._DelayRefreshTimeId then
        XScheduleManager.UnSchedule(self._DelayRefreshTimeId)
        self._DelayRefreshTimeId = nil
    end

    XScheduleManager.UnSchedule(self.BatteryEffectSchedule)
    XScheduleManager.UnSchedule(self.BatteryTimeSchedule)
    self.IsPreview = true
end

-- v1.29 预览状态下切换（EVENT_SCENE_UIMAIN_STATE_CHANGE）
function XUiMainBattery:OnBackGroupPreview()
    if XDataCenter.PhotographManager.GetPreviewState() == XPhotographConfigs.BackGroundState.Full then
        self:ChangeLowPowerState(self.LowPowerState.Full)
    else
        self:ChangeLowPowerState(self.LowPowerState.Low)
    end
end

-- 场景加载后初始化电量特效节点（由 UiMain 场景加载流程调用）
function XUiMainBattery:InitSceneRoot(particleGroupName)
    local sceneRoot = self.RootUi.UiSceneInfo.Transform
    local animationRoot = sceneRoot:Find("Animations")
    if XTool.UObjIsNil(animationRoot) then return end

    if particleGroupName and particleGroupName ~= "" then
        self.ChargeAnimator = sceneRoot:FindTransform(particleGroupName):GetComponent(typeof(CS.UnityEngine.Animator))
    else
        self.ChargeAnimator = nil
    end
    self.ToChargePD = sceneRoot:Find("Animations/ToChargeTimeLine")
    self.ToFullPD = sceneRoot:Find("Animations/ToFullTimeLine")
    self.FullPD = sceneRoot:Find("Animations/FullTimeLine")
    self.ChargePD = sceneRoot:Find("Animations/ChargeTimeLine")
end

-- 清除场景电量特效引用，避免场景加载前使用
function XUiMainBattery:ClearSceneReference()
    self.ChargeAnimator = nil
    self.ToChargePD = nil
    self.ToFullPD = nil
    self.FullPD = nil
    self.ChargePD = nil
end

---@param nodeName string 特效节点字段名
function XUiMainBattery:_GetEffectNode(nodeName)
    local node = self[nodeName]
    if XTool.UObjIsNil(node) then
        node = self.RootUi and self.RootUi[nodeName] or nil
    end
    return node
end

function XUiMainBattery:ChangeLowPowerPartical(state)
    local chargeAnimator = self:_GetEffectNode("ChargeAnimator")
    if chargeAnimator then
        if state == self.LowPowerState.Full then
            chargeAnimator:Play("Full")
        elseif state == self.LowPowerState.Low then
            chargeAnimator:Play("Low")
        elseif state == self.LowPowerState.LowToFull then
            chargeAnimator:Play("LowToFull")
        elseif state == self.LowPowerState.FullToLow then
            chargeAnimator:Play("FullToLow")
        end
    end
end

function XUiMainBattery:ChangeLowPowerTimeLine(state)
    local toChargePD = self:_GetEffectNode("ToChargePD")
    local toFullPD = self:_GetEffectNode("ToFullPD")
    local fullPD = self:_GetEffectNode("FullPD")
    local chargePD = self:_GetEffectNode("ChargePD")

    if not XTool.UObjIsNil(toChargePD) then toChargePD.gameObject:SetActiveEx(false) end
    if not XTool.UObjIsNil(toFullPD) then toFullPD.gameObject:SetActiveEx(false) end
    if not XTool.UObjIsNil(fullPD) then fullPD.gameObject:SetActiveEx(false) end
    if not XTool.UObjIsNil(chargePD) then chargePD.gameObject:SetActiveEx(false) end

    if state == self.LowPowerState.Full then
        if not XTool.UObjIsNil(fullPD) then fullPD.gameObject:SetActiveEx(true) end
        XDataCenter.PhotographManager.UpdatePreviewState(true, true)
    elseif state == self.LowPowerState.Low then
        if not XTool.UObjIsNil(chargePD) then chargePD.gameObject:SetActiveEx(true) end
        XDataCenter.PhotographManager.UpdatePreviewState(false, true)
    elseif state == self.LowPowerState.LowToFull then
        if not XTool.UObjIsNil(toFullPD) then toFullPD.gameObject:SetActiveEx(true) end
        XDataCenter.PhotographManager.UpdatePreviewState(true, true)
    elseif state == self.LowPowerState.FullToLow then
        if not XTool.UObjIsNil(toChargePD) then toChargePD.gameObject:SetActiveEx(true) end
        XDataCenter.PhotographManager.UpdatePreviewState(false, true)
    end
end

function XUiMainBattery:OnGetLuaEvents()
    return {
        XEventId.EVENT_SCENE_SET_NONE_STATE,
    }
end

function XUiMainBattery:OnNotify(evt)
    if evt == XEventId.EVENT_SCENE_SET_NONE_STATE then
        -- 低电量状态：清空（None）
        self:ChangeLowPowerState(self.LowPowerState.None)
    end
end

function XUiMainBattery:ChangeLowPowerState(state)
    self:ChangeLowPowerPartical(state)
    self:ChangeLowPowerTimeLine(state)
end

return XUiMainBattery
