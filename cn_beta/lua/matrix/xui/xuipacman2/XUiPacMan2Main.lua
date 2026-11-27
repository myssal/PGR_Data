local XUiPacMan2StageGrid = require("XUi/XUiPacMan2/XUiPacMan2StageGrid")
local StageTipDisplayMilliseconds = 2000
local StageTipButtonCount = 5

local StageTipHeadIdleAnimation = "Loop01"
local StageTipHeadFeedbackAnimation = "Loop02"
---@class XUiPacMan2Main : XLuaUi
---@field _Control XPacMan2Control
local XUiPacMan2Main = XLuaUiManager.Register(XLuaUi, "UiPacMan2Main")

function XUiPacMan2Main:OnAwake()
    self._IsPlayingExitAnimation = false
    self:RegisterClickEvent(self.BtnBack, self.OnClickBtnBack)
    self:RegisterClickEvent(self.BtnMainUi, self.OnClickBtnMainUi)
    self.GridChapter.gameObject:SetActiveEx(false)
    self:BindHelpBtn(self.BtnHelp, "PacMan3Help")
    ---@type XUiPacMan2StageGrid[]
    self._GridStages = {}
    self._IsAnimation = true
    self._LastStageId = false
    self._IsAutoSelect = true

    -- 主界面点击提示只在初始化时读取一次配置。
    self._StageTipTexts = self._Control:GetMainStageTipTexts()
    -- 当前已经播放到的文本下标，0表示尚未播放。
    self._StageTipIndex = 0
    self._StageTipTimerId = nil

    -- 点击反馈是否生效，避免连续点击时重复启动反馈动画。
    self._IsStageTipHeadFeedbackActive = false

    self.PanelStageTip.gameObject:SetActiveEx(false)

    -- 左侧五个按钮使用同一个提示响应。
    for index = 1, StageTipButtonCount do
        local button = self[string.format("Btn%02d", index)]

        if button then
            XUiHelper.RegisterClickEvent(self, button, self.OnClickStageTip)
        else
            XLog.Error("[XUiPacMan2Main] 缺少主界面提示按钮, index=" .. tostring(index))
        end
    end

    -- 右下角大头与左侧五个按钮共用文本轮播和大头点击反馈。
    XUiHelper.RegisterClickEvent(self, self.BtnStageTipHead, self.OnClickStageTip)
end

function XUiPacMan2Main:OnStart()
    -- 10023：记录整个吃豆人玩法的停留时间。
    XMVCA.XFunction:EnterFunction(XFunctionManager.FunctionName.PacMan2)
    -- 清除今日红点
    local redPoint = require("XRedPoint/XRedPointConditions/XPacMan2/XRedPointPacMan2")
    redPoint.ClearTodayRed()

    self:UpdateTime()
    if not self._Timer then
        self._Timer = XScheduleManager.ScheduleForever(function()
            self:UpdateTime()
        end, 1000)
    end
end

function XUiPacMan2Main:OnDestroy()
    self:_CancelStageTipTimer()
    if self._Timer then
        XScheduleManager.UnSchedule(self._Timer)
        self._Timer = nil
    end
end

function XUiPacMan2Main:OnRelease()
    -- 真正离开吃豆人玩法时结束计时，由公共模块负责上报10023。
    XMVCA.XFunction:ExitFunction(XFunctionManager.FunctionName.PacMan2)
end

function XUiPacMan2Main:OnEnable()
    self:Update()
    self:PlayAnimationAndAutoSelect()
end

function XUiPacMan2Main:PlayAnimationTweenStage(selectedIndex)
    local beginIndex = 1

    if selectedIndex then
        if selectedIndex == #self._GridStages then
            beginIndex = selectedIndex - 2
        else
            beginIndex = selectedIndex - 1
        end
    end

    for i = beginIndex, #self._GridStages do
        local grid = self._GridStages[i]
        if grid then
            local timer
            timer = XScheduleManager.ScheduleOnce(function()
                grid:PlayAnimation("Enable")
                self:_RemoveTimerIdAndDoCallback(timer)
            end, 200 * (i - beginIndex + 1))
            self:_AddTimerId(timer)
        end
    end
end

function XUiPacMan2Main:Update()
    local dataArray = self._Control:GetStageList()
    local gridArray = self._GridStages
    local uiObject = self.GridChapter
    if #gridArray == 0 and uiObject then
        uiObject.gameObject:SetActiveEx(false)
    end
    local dataCount = dataArray and #dataArray or 0
    ---@type UnityEngine.RectTransform
    local content = self.Content
    for i = 1, dataCount do
        local grid = gridArray[i]
        if not grid then
            local uiChapter = content:Find("Chapter" .. i)
            if not uiChapter then
                XLog.Error("[XUiPacMan2Main] 关卡数量超出ui制作的节点上限, 请增加Chapter节点的数量")
                break
            end
            local ui = CS.UnityEngine.Object.Instantiate(uiObject, uiChapter)
            ui.transform.localPosition = Vector3.zero
            grid = XUiPacMan2StageGrid.New(ui, self)
            gridArray[i] = grid
        end
        grid:Open()
        grid:Update(dataArray[i], i)
    end
    for i = dataCount + 1, #gridArray do
        local grid = gridArray[i]
        grid:Close()
    end
end

function XUiPacMan2Main:UpdateTime()
    local timeId = self._Control:GetTimeId()

    if XMain.IsZlbDebug then
        if (not timeId) or (not XFunctionManager.CheckInTimeByTimeId(timeId)) then
            timeId = 36701
        end
    end

    if (not timeId) or (not XFunctionManager.CheckInTimeByTimeId(timeId)) then
        XUiManager.TipText("ActivityAlreadyOver")
        XLuaUiManager.SafeClose("UiPacMan2Game")
        XLuaUiManager.SafeClose("UiPacMan2PopupStageDetail")
        XLuaUiManager.SafeClose("UiPacMan2PopupSettlement")
        self:Close()
        return
    end
    local endTime = XFunctionManager.GetEndTimeByTimeId(timeId)
    local currentTime = XTime.GetServerNowTimestamp()
    local remainTime = endTime - currentTime
    remainTime = math.max(1, remainTime)
    local str = XUiHelper.GetTime(remainTime, XUiHelper.TimeFormatType.ACTIVITY)
    self.TxtTime.text = str

    local isChange = false
    for i = 1, #self._GridStages do
        local grid = self._GridStages[i]
        isChange = grid:CheckInTime()
        if isChange then
            break
        end
    end
    if isChange then
        self:Update()
    else
        for i = 1, #self._GridStages do
            local grid = self._GridStages[i]
            grid:UpdateTime()
        end
    end
end

function XUiPacMan2Main:ScrollToChapter(index)
    if index <= 0 or index > #self._GridStages then
        XLog.Warning("[XUiPacMan2Main] 索引超出范围")
        return
    end

    local grid = self._GridStages[index]
    local chapterTransform = grid.Transform.parent

    local scrollRect = self.PanelChapter:GetComponent(typeof(CS.UnityEngine.UI.ScrollRect))
    local content = scrollRect.content

    -- 计算滚动位置
    local x = chapterTransform.localPosition.x
    local halfViewportWidth = scrollRect.viewport.rect.width / 2
    local offset = halfViewportWidth - x
    content.anchoredPosition = Vector2(offset, content.anchoredPosition.y)
end

function XUiPacMan2Main:PlayAnimationAndAutoSelect()
    local isAnimation = false
    local currentStageId = self._Control:GetCurrentStageId()
    if self._LastStageId ~= currentStageId then
        self._IsAutoSelect = true
        if self._LastStageId ~= false then
            isAnimation = true
        end
        self._LastStageId = currentStageId
    end

    if isAnimation then
        local index
        for i = 1, #self._GridStages do
            local grid = self._GridStages[i]
            if grid:GetStageId() == currentStageId then
                index = i
            end
        end
        --index = index - 1
        --XLog.Error("要播放的line是" .. index)
        if index then
            --为什么"-1"? 因为不存在line0，第一关没有line动画，所以通关2的时候，关卡已经到3了，此时应该亮的是line1，所以要减2
            local line = self["Line" .. index - 1]
            if line then
                local animationObj = line.transform:Find("Animation/LightEffectEnable")
                if animationObj then
                    animationObj:PlayTimelineAnimation()
                end
            else
                XLog.Warning("[XUiPacMan2Main] 找不到line:" .. index)
            end

            local grid = self._GridStages[index]
            grid:Tween(0.5, function()
                grid:PlayAnimation("Enable")
            end)

            local preGrid = self._GridStages[index - 1]
            if preGrid then
                preGrid:PlayAnimationStar()
            end
        end
    end

    -- 进入到主界面需要定位到当前未通关关卡
    local selectedIndex = 1
    if self._IsAutoSelect then
        self._IsAutoSelect = false
        local stageId = self._Control:GetCurrentStageId()
        if stageId then
            local index = 0
            for i = 1, #self._GridStages do
                local grid = self._GridStages[i]
                if grid:GetStageId() == stageId then
                    index = i
                end
            end
            if index > 0 then
                selectedIndex = index
                -- 滚动到第几关
                self:ScrollToChapter(index)
            end
        else
            --全通关定位到最后一关
            local index = #self._GridStages
            if index > 0 then
                selectedIndex = index
            end
            self:ScrollToChapter(index)
        end
    end

    if self._IsAnimation then
        self:PlayAnimationTweenStage(selectedIndex)
        self._IsAnimation = false
    end
end

---响应左侧五个按钮或右下角大头点击。
---文本按配置顺序轮播，大头点击反馈与文本共用显示时长。
---连续点击只更新文本并刷新计时，不重新启动反馈动画。
function XUiPacMan2Main:OnClickStageTip()
    local texts = self._StageTipTexts
    local count = texts and #texts or 0

    if count <= 0 then
        XLog.Warning("[XUiPacMan2Main] 没有可用的主界面点击提示配置")
        return
    end

    -- 播放到最后一条后，从第一条重新开始。
    self._StageTipIndex = self._StageTipIndex % count + 1
    self.TxtStageTip.text = texts[self._StageTipIndex]
    self.PanelStageTip.gameObject:SetActiveEx(true)
    
    self:_SetStageTipHeadFeedbackActive(true)

    -- 连续点击时取消旧任务，从本次点击重新显示两秒。
    self:_CancelStageTipTimer()

    local timerId
    timerId = XScheduleManager.ScheduleOnce(function()
        if self._StageTipTimerId ~= timerId then
            return
        end

        self._StageTipTimerId = nil
        self:_HideStageTip()
    end, StageTipDisplayMilliseconds)

    self._StageTipTimerId = timerId
end

---取消主界面提示的关闭计时。
function XUiPacMan2Main:_CancelStageTipTimer()
    if not self._StageTipTimerId then
        return
    end

    XScheduleManager.UnSchedule(self._StageTipTimerId)
    self._StageTipTimerId = nil
end

---隐藏主界面提示并停止计时。
function XUiPacMan2Main:_HideStageTip()
    self:_CancelStageTipTimer()
    self.PanelStageTip.gameObject:SetActiveEx(false)
    self:_SetStageTipHeadFeedbackActive(false)
end

---返回活动页面
function XUiPacMan2Main:OnClickBtnBack()
    self:_PlayExitAnimation(function()
        self:Close()
    end)
end

---返回游戏主界面
function XUiPacMan2Main:OnClickBtnMainUi()
    self:_PlayExitAnimation(function()
        XLuaUiManager.RunMain()
    end)
end

---播放退出动画，正常完成后执行对应的退出操作
---仅由退出按钮调用，不参与进入关卡等普通隐藏流程
---@param onFinished function 动画正常完成后执行的操作
function XUiPacMan2Main:_PlayExitAnimation(onFinished)
    if self._IsPlayingExitAnimation or self:IsDestroy() then
        return
    end
    self._IsPlayingExitAnimation = true
    self:PlayAnimationWithMask("Disable", function(isFinished)
        self._IsPlayingExitAnimation = false

        -- 动画被中断或界面已经销毁，不再追加跳转。
        if not isFinished or self:IsDestroy() then
            return
        end
        
        onFinished()
    end)
end

---开启或结束大头点击反馈。
---相同状态不重复设置动画，避免连续点击导致反馈动画重播。
---@param isActive boolean
function XUiPacMan2Main:_SetStageTipHeadFeedbackActive(isActive)
    if self._IsStageTipHeadFeedbackActive == isActive then
        return
    end
    self._IsStageTipHeadFeedbackActive = isActive
    
    local animationName = isActive and StageTipHeadFeedbackAnimation or StageTipHeadIdleAnimation
    
    local trackEntry = self.StageTipHeadSpine.AnimationState:SetAnimation(0, animationName, true)
    -- 特效要求：动画切换时不使用渐变。
    trackEntry.MixDuration = 0
end

function XUiPacMan2Main:OnDisable()
    self:_HideStageTip()
end
return XUiPacMan2Main