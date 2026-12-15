local XUiPanelAsset = require("XUi/XUiCommon/XUiPanelAsset")
---@class XUiWheelchairManualMain: XLuaUi
---@field _Control XWheelchairManualControl
---@field PanelTitleBtnGroup XUiButtonGroup
local XUiWheelchairManualMain = XLuaUiManager.Register(XLuaUi, 'UiWheelchairManualMain')
local XUiGridWheelchairManualMainTab = require('XUi/XUiWheelchairManual/UiWheelchairManualMain/XUiGridWheelchairManualMainTab')

function XUiWheelchairManualMain:OnAwake()
    self.BtnBack.CallBack = handler(self, self.Close)
    self.BtnMainUi.CallBack = XLuaUiManager.RunMain
end

function XUiWheelchairManualMain:OnStart(selectIndex)
    self.TxtTitle.text = self._Control:GetCurActivityName()
    local itemGroup = self._Control:GetWheelchairManualConfigNumArray('ShowItemGroup')

    if not XTool.IsTableEmpty(itemGroup) then
        self._PanelAsset = XUiPanelAsset.New(self, self.PanelAsset, table.unpack(itemGroup))
    end
    self:InitTabs(selectIndex)
end

function XUiWheelchairManualMain:OnResume()
    self._TabSelectIndexFromResume = self._Control:GetTabIndexCache()
    
    self._Control:SetTabIndexCache(nil)
end

function XUiWheelchairManualMain:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_WHEELCHAIRMANUAL_TAB_GOTO, self.SelectTag, self)
    XEventManager.AddEventListener(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_TABS_REDDOT, self.RefreshTabBtnsReddot, self)
    self:StartTimeDownTimer()
    self:RefreshTabBtnsReddot()
end

function XUiWheelchairManualMain:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_WHEELCHAIRMANUAL_TAB_GOTO, self.SelectTag, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_TABS_REDDOT, self.RefreshTabBtnsReddot, self)
    self:StopTimeDownTimer()
end

function XUiWheelchairManualMain:OpenSubUi(url, type, tabId)
    if self._SubPanels == nil then
        self._SubPanels = {}
    end

    if not XTool.IsTableEmpty(self._SubPanels) then
        for i, v in pairs(self._SubPanels) do
            v:Close()
        end
    end

    if self._SubPanels[url] then
        self._SubPanels[url]:Open()
    else
        local rootGo = CS.UnityEngine.GameObject('', typeof(CS.UnityEngine.RectTransform))
        rootGo.transform:SetParent(self.PanelRightContent.transform)
        rootGo.transform.localPosition = Vector3.zero
        rootGo.transform.anchorMin = Vector2.zero
        rootGo.transform.anchorMax = Vector2.one
        rootGo.transform.anchoredPosition = Vector2.zero
        rootGo.transform.localScale = Vector3.one
        rootGo.transform.offsetMin = Vector2.zero
        rootGo.transform.offsetMax = Vector2.zero

        local ui = rootGo:LoadPrefab(url)
        ui.gameObject:SetLayerRecursively(self.PanelRightContent.gameObject.layer)
        rootGo.name = ui.name..'Root'
        XUiHelper.SetCanvasesSortingOrder(ui.transform)

        local panelClass = require(XEnumConst.WheelchairManual.TabTypeModule[type])
        if type == XEnumConst.WheelchairManual.TabType.Lotto then
            self._SubPanels[url] = panelClass.New(ui, self, tabId)
        else
            self._SubPanels[url] = panelClass.New(ui, self)
        end
        self._SubPanels[url]:Open()
    end
end

function XUiWheelchairManualMain:InitTabs(selectIndex)
    local tabs = XMVCA.XWheelchairManual:GetCurActivityTabs()
    self.BtnTab.gameObject:SetActiveEx(false)
    if not XTool.IsTableEmpty(tabs) then
        local buttonList = {}
        self._TabGrids = {}
        XUiHelper.RefreshCustomizedList(self.BtnTab.transform.parent, self.BtnTab, #tabs, function(index, go)
            -- 特殊处理活动引导CheckManualGuideHasAnyActivity
            local tabType = XMVCA.XWheelchairManual:GetManualTabTypeAndPanelUrl(tabs[index])

            local grid = XUiGridWheelchairManualMainTab.New(go, self, tabs[index])
            buttonList[index] = grid.GridBtn
            self._TabGrids[index] = grid

            if tabType == XEnumConst.WheelchairManual.TabType.Guide and not XMVCA.XWheelchairManual:CheckManualGuideHasAnyActivity() then
                grid:Close()
            end

            if tabType == XEnumConst.WheelchairManual.TabType.StepTask then
                -- 阶段任务页签副标题需要展示阶段进度
                local contentFormat = XMVCA.XWheelchairManual:GetWheelchairManualConfigString('PlanSecondTitle')
                local planId = self._Control:GetCurActivityCurrentPlanId()
                local passCount, allCount = XMVCA.XWheelchairManual:GetPlanProcess(planId)
                self:SetSecondTitle(XUiHelper.FormatText(contentFormat, self._Control:GetManualPlanName(planId), passCount, allCount), index)
            end
            
        end)
        self.PanelTitleBtnGroup:InitBtns(buttonList, handler(self, self.OnTabSelect), 1)
        self:RefreshTabBtnsState()

        local originSelect = XTool.IsNumberValid(selectIndex) and selectIndex or (self._TabSelectIndexFromResume or 1)
        self._TabSelectIndexFromResume = nil

        local grid = self._TabGrids[originSelect]
        if not grid or not grid:CheckCanOpen() then
            originSelect = nil

            for index, tabGrid in ipairs(self._TabGrids) do
                if tabGrid:CheckCanOpen() then
                    originSelect = index
                    break
                end
            end
        end

        if originSelect then
            self:SelectTag(originSelect)
        end
        
    end
end

function XUiWheelchairManualMain:OnTabSelect(index, force)
    if index == self._SelectIndex and not force then
        return
    end
    
    local tabGrid = self._TabGrids[index]
    if not tabGrid then
        return
    end

    local canOpen, desc = tabGrid:CheckCanOpen()
    if not canOpen then
        --点击的页签无法显示时，应选择回之前选择的页签
        local selectedGrid = self._TabGrids[self._SelectIndex]
        if selectedGrid and selectedGrid:IsNodeShow() then
            self.PanelTitleBtnGroup:SelectIndex(self._SelectIndex, false)
        end
        
        -- 立即刷新被点击页签，过期时由页签自身隐藏
        tabGrid:RefreshTimeTag()

        if not string.IsNilOrEmpty(desc) then
            XUiManager.TipMsg(desc)
        end
        return
    end

    self._SelectIndex = index

    local type, url = XMVCA.XWheelchairManual:GetManualTabTypeAndPanelUrl(tabGrid.TabId)

    if XTool.IsNumberValid(type) and not string.IsNilOrEmpty(url) then
        self:OpenSubUi(url, type, tabGrid.TabId)
    end

    tabGrid:OnClickEvent()
    
    self._Control:SetTabIndexCache(index)
    
    -- 设置资源栏颜色（3.0卡池背景和资源栏颜色冲突需要特殊处理下）
    if self._PanelAsset then
        local color = self._Control:GetManualTabAssetCountColor(tabGrid.TabId)
        self._PanelAsset:SetCountTxtColor(XUiHelper.Hexcolor2Color(color))
    end
end

function XUiWheelchairManualMain:SelectTag(index)
    local grid = self._TabGrids[index]
    if not grid or not grid:IsNodeShow() then
        return
    end
    
    self.PanelTitleBtnGroup:SelectIndex(index)
end

function XUiWheelchairManualMain:SetSecondTitle(content, index)
    if self._TabGrids[index] then
        self._TabGrids[index]:SetSecondTitle(content)
    end
end

--- 刷新页签状态
function XUiWheelchairManualMain:RefreshTabBtnsState()
    if not XTool.IsTableEmpty(self._TabGrids) then
        for i, v in pairs(self._TabGrids) do
            local condition = self._Control:GetManualTabCondition(v.TabId)

            if XTool.IsNumberValid(condition) then
                v:SetButtonState(XConditionManager.CheckCondition(condition) and CS.UiButtonState.Normal or CS.UiButtonState.Disable)
            end
        end
    end
end

--- 刷新页签的红点
function XUiWheelchairManualMain:RefreshTabBtnsReddot()
    if not XTool.IsTableEmpty(self._TabGrids) then
        for i, v in pairs(self._TabGrids) do
            v:RefreshReddot()
        end
    end
end

--region 倒计时
function XUiWheelchairManualMain:StartTimeDownTimer()
    self:StopTimeDownTimer()
    local hasLeftTime = XMVCA.XWheelchairManual:GetLeftTime()

    if hasLeftTime then
        if self.PanelTime then
            self.PanelTime.gameObject:SetActiveEx(true)
        end
        self:UpdateLeftTimeShow()
        XScheduleManagerPro.ScheduleForever(XUiWheelchairManualMain._OnUpdateLeftTimeScheduleCb, self, XScheduleManagerPro.SECOND)
    else
        if self.TxtTime then
            self.TxtTime.text = ''
        end

        if self.PanelTime then
            self.PanelTime.gameObject:SetActiveEx(false)
        end
    end
end

function XUiWheelchairManualMain:StopTimeDownTimer()
    XScheduleManagerPro.UnSchedule(XUiWheelchairManualMain._OnUpdateLeftTimeScheduleCb, self)
end

function XUiWheelchairManualMain:UpdateLeftTimeShow()
    local hasLeftTime, leftTime = XMVCA.XWheelchairManual:GetLeftTime()
    if self.TxtTime then
        self.TxtTime.text = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.ACTIVITY)
    end
end
--endregion

function XUiWheelchairManualMain:_OnUpdateLeftTimeScheduleCb()
    self:UpdateLeftTimeShow()
end

return XUiWheelchairManualMain