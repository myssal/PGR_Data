---@class XUiPanelWheelChairManualPassport: XUiNode
---@field _Control XWheelchairManualControl
---@field PanelBanner XUiCenterScroll
---@field PanelBannerScroll UnityEngine.UI.ScrollRect
local XUiPanelWheelChairManualPassport = XClass(XUiNode, 'XUiPanelWheelChairManualPassport')
local XUiPanelWheelChairManualPassportPanel = require('XUi/XUiWheelchairManual/UiPanelWheelChairManualPassport/XUiPanelWheelChairManualPassportPanel')
local XUiGridWheelChairManualPassportScrollDot = require('XUi/XUiWheelchairManual/UiPanelWheelChairManualPassport/XUiGridWheelChairManualPassportScrollDot')

local MISTAKE_DISTANCE = 25

function XUiPanelWheelChairManualPassport:OnStart()
    self.FxQiehuan.gameObject:SetActiveEx(false)
    self._SeniorManualConfigs = self._Control:GetVisibleSeniorManualConfigs()
    local firstConfig = self._SeniorManualConfigs[1]
    self._SelectedSeniorManualId = firstConfig and firstConfig.Id
    
    self._PassportPanel = XUiPanelWheelChairManualPassportPanel.New(self.PanelPassport, self, self.Parent)
    self._PassportPanel:Open()

    self.BtnReceive.CallBack = handler(self, self.OnRecieveAllClick)
    self.BtnBuy.CallBack = handler(self, self.OnBuyClick)
    self.PanelBanner:RegisterEndDragCallBack(handler(self, self.OnScrollDragEndEvent))
    self._ScrollSwitchInterval = self._Control:GetCurActivityScrollCardSwitchInterval()
    self:InitScrollCards()
    self.BtnGet.CallBack = handler(self, self.OnBtnGetClick)

    local agency = XMVCA.XWheelchairManual
    self.TxtLimitedBuy.text = agency:GetWheelchairManualConfigString("BpLimitedBuyTag")
    self.TxtBuyPermanentTip.text = agency:GetWheelchairManualConfigString("BpPurchasePermanentTip")
    self.TxtSeniorManualSwitchTip.text = agency:GetWheelchairManualConfigString("BpSwitchTip")
    self.TxtPastSeniorManualTip.text = agency:GetWheelchairManualConfigString("BpPastRewardTip")
    self:InitSeniorManualSwitch()
end

function XUiPanelWheelChairManualPassport:OnEnable()
    self:RefreshSeniorManualConfigs(true)
    self._SeniorManualVisibilityStates = self._Control:GetSeniorManualVisibilityStates()
    self:Refresh()
    self:StartScrollUpdateTimer()

    self.BtnBuy:SetNameByGroup(0,self._Control:GetManualName(self:GetSelectedSeniorManualId()))

    --重新打开页面时要完整刷新一次
    self._LastPurchased = nil
    self._LastCanBuy = nil
    
    self:RefreshPurchaseState()
    self:MarkSelectedSeniorManualViewed()
    self:RefreshSeniorManualSwitchTags()

    XScheduleManagerPro.ScheduleForever(self.OnTimeTick, self, XScheduleManagerPro.SECOND)
    XEventManager.AddEventListener(XEventId.EVENT_WHEELCHAIRMANUAL_ACTIVITY_UPDATE, self.RefreshSeniorManualSwitchTags, self)
end

function XUiPanelWheelChairManualPassport:OnTimeTick()
    local agency = XMVCA.XWheelchairManual
    local visibilityChanged = false

    for manualId, oldVisible in pairs(self._SeniorManualVisibilityStates) do
        local visible = agency:CheckSeniorManualRewardVisible(manualId)

        if visible ~= oldVisible then
            self._SeniorManualVisibilityStates[manualId] = visible
            visibilityChanged = true
        end
    end

    if visibilityChanged then
        self:RefreshSeniorManualConfigs()
    end

    self:RefreshPurchaseState()
    self._PassportPanel:OnRewardTimeTick()

    if self.PanelSwitchBtnGroup.gameObject.activeSelf then
        self:RefreshSeniorManualSwitchTags()
    end
end

function XUiPanelWheelChairManualPassport:OnDisable()
    self.FxQiehuan.gameObject:SetActiveEx(false)
    self:ClearScrollTimer()
    self:ClearScrollUpdateTimer()
    
    XScheduleManagerPro.UnSchedule(self.OnTimeTick,self)
    self:CloseSeniorManualSwitch()
    XEventManager.RemoveEventListener(XEventId.EVENT_WHEELCHAIRMANUAL_ACTIVITY_UPDATE, self.RefreshSeniorManualSwitchTags, self)
end

function XUiPanelWheelChairManualPassport:Refresh()
    self:RefreshLevel()
    self:RefreshBtnRecieveAllState()
end

function XUiPanelWheelChairManualPassport:RefreshPurchaseState()
    local agency = XMVCA.XWheelchairManual
    local manualId = self:GetSelectedSeniorManualId()
    local hasManual = XTool.IsNumberValid(manualId)
    self.BtnBuy.gameObject:SetActiveEx(hasManual)
    if not hasManual then
        self.PanelBuyPermanentTip.gameObject:SetActiveEx(false)
        return
    end
    local purchased = self._Control:CheckManualIsUnlocked(manualId)
    local canBuy = agency:CheckSeniorManualCanBuy(manualId)
    local showLimited = agency:GetSeniorManualBuyCountdown(manualId)
    
    self.BtnBuy:ShowTag(showLimited)
    self.PanelBuyPermanentTip.gameObject:SetActiveEx(not purchased)

    if self._LastPurchased ~= purchased or self._LastCanBuy ~= canBuy then
        self._LastPurchased = purchased
        self._LastCanBuy = canBuy
        self.BtnBuy:SetDisable(not purchased and not canBuy, true)
        
        self._PassportPanel:UpdateLeftGrid()
        self:RefreshBtnBuyReddot()
    end
end

function XUiPanelWheelChairManualPassport:RefreshLevel()
    self.TxtLevel.text = self._Control:GetBpLevel()

    local percent = 0
    local progressContent = ''
    if self._Control:CheckCurActivityBpLevelIsMax() then
        percent = 1
        progressContent = XMVCA.XWheelchairManual:GetWheelchairManualConfigString('BpLevelMaxProgressLabel')
    else
        local needExp = self._Control:GetCurBPLevelNeedExp()
        local curExp = XDataCenter.ItemManager.GetCount(XMVCA.XWheelchairManual:GetWheelchairManualConfigNum('WheelchairManualBpExp'))
        percent = XTool.IsNumberValid(needExp) and curExp/needExp or 0
        progressContent = XUiHelper.FormatText(XMVCA.XWheelchairManual:GetWheelchairManualConfigString('CommonProcessLabel'), curExp, needExp)
    end
    
   
    self.TxtPointNum.text = progressContent
    self.ImgProgress.fillAmount = percent
end

function XUiPanelWheelChairManualPassport:RefreshBtnRecieveAllState()
    self.BtnReceive.gameObject:SetActiveEx(XMVCA.XWheelchairManual:CheckManualAnyRewardCanGet())
end

function XUiPanelWheelChairManualPassport:RefreshBtnBuyReddot()
    local agency = XMVCA.XWheelchairManual
    if agency:CheckSeniorManualDelistedForPlayer(self:GetSelectedSeniorManualId()) then
        self.BtnBuy:ShowReddot(false)
        return
    end
    self.BtnBuy:ShowReddot(XMVCA.XWheelchairManual:CheckSubActivityIsNew(XEnumConst.WheelchairManual.ReddotKey.BPRewardNew))
end

function XUiPanelWheelChairManualPassport:OnRecieveAllClick()
    if XMVCA.XWheelchairManual:CheckManualAnyRewardCanGet() then
        XDataCenter.ItemManager.SetAutoGiftRewardShowLock(true)
        XMVCA.XWheelchairManual:RequestWheelchairManualGetManualReward(0, function(success, rewardGoodsList)
            if success then
                self._PassportPanel:Refresh()
                self._Control:ShowRewardList(rewardGoodsList)
            else
                XDataCenter.ItemManager.SetAutoGiftRewardShowLock(false)
            end
        end)
    end
end

function XUiPanelWheelChairManualPassport:OnBuyClick()
    local agency = XMVCA.XWheelchairManual
    local manualId = self:GetSelectedSeniorManualId()
    if not XTool.IsNumberValid(manualId) then
        return
    end
    if not self._Control:CheckManualIsUnlocked(manualId) and not agency:CheckSeniorManualCanBuyWithTips(manualId) then
        self:RefreshPurchaseState()
        return
    end

    -- 先隐藏，避免蓝点被截进弹窗背景
    self.BtnBuy:ShowReddot(false)
    XLuaUiManager.OpenWithCallback('UiWheelChairManualPopupPassportCard',
        function()
            self:RefreshBtnBuyReddot()
        end,
        manualId
    )
end

--region 轮播图
function XUiPanelWheelChairManualPassport:InitScrollCards()
    self.CurIndex = 1
    -- 初始化轮播图
    local imgs = self._Control:GetCurActivityScrollCardImages()
    --- 文字图
    local bannerLabels = self._Control:GetCurActivityScrollCardBannerLabels()
    local showImgs
    local showLabels
    local imgCount = XTool.GetTableCount(imgs)
    if imgCount > 0 then
        showImgs = { imgs[imgCount] }
        showLabels = { bannerLabels[imgCount] }

        if imgCount > 1 then
            for i, v in ipairs(imgs) do
                table.insert(showImgs, v)
                table.insert(showLabels, bannerLabels[i])
            end
            table.insert(showImgs, showImgs[2])
            table.insert(showLabels, showLabels[2])
        end
    end

    self._ImgShowCount = XTool.GetTableCount(showImgs)
    self.ChildPosXs = {}
    local cellWidth = self.PanelBannerScroll.content:GetComponent("GridLayoutGroup").cellSize.x
    XUiHelper.RefreshCustomizedList(self.RImgBanner.transform.parent, self.RImgBanner, showImgs and #showImgs or 0, function(index, go)
        local rImg = go:GetComponent(typeof(CS.UnityEngine.UI.RawImage))
        local labelImg = XUiHelper.TryGetComponent(go.transform, "BannerLabelImg", "RawImage")
        if rImg then
            rImg:SetRawImage(showImgs[index])
        end

        if labelImg and not string.IsNilOrEmpty(showLabels[index]) then
            labelImg:SetRawImage(showLabels[index])
        end

        self.ChildPosXs[index] = (index - 1) * cellWidth
    end)
    
    -- 初始化轮播图的进度序列
    self.GridDot.gameObject:SetActiveEx(false)
    self._DotGrids = {}
    XUiHelper.RefreshCustomizedList(self.GridDot.transform.parent, self.GridDot, imgs and #imgs or 0, function(index, go)
        local grid = XUiGridWheelChairManualPassportScrollDot.New(go, self)
        table.insert(self._DotGrids, grid)
    end)
    
    -- 新增拖拽事件
    self.UiPanelAd = self.PanelBanner.gameObject:AddComponent(typeof(CS.XUiWidget))
    self.UiPanelAd:AddPointerClickListener(function()
        self:OnPointerClick()
    end)
    self.UiPanelAd:AddEndDragListener(function()
        self:OnEndDrag()
    end)
    self.UiPanelAd:AddDragListener(function()
        self:OnDrag()
    end)
    
    self._SkipList = self._Control:GetCurActivityScrollCardSkipIds()
    self:RefreshDots()
end

function XUiPanelWheelChairManualPassport:OnDrag()
    self.IsDraging = true
    self:ClearScrollTimer()
end

--停止拖动
function XUiPanelWheelChairManualPassport:OnEndDrag()
    self.IsDraging = false
end

function XUiPanelWheelChairManualPassport:OnPointerClick()
    if self.IsDraging then
        return
    end

    local fixedIndex = self.CurIndex - 1

    if fixedIndex == self._ImgShowCount - 1 then
        fixedIndex = 1
    elseif fixedIndex == 0 then
        fixedIndex = 2    
    end
    
    local skipId = self._SkipList[fixedIndex]

    if XTool.IsNumberValid(skipId) then
        if XFunctionManager.IsCanSkip(skipId) then
            XFunctionManager.SkipInterface(skipId)
        end
    end
end


---@param index @C#传递的索引，从0开始
function XUiPanelWheelChairManualPassport:OnScrollDragEndEvent(index)
    local nowIndex = index + 1
    if self.CurIndex == nowIndex then
        return
    end

    self:ClearScrollTimer()
    XScheduleManagerPro.ScheduleOnce(self._OnScrollDragEndEventScheduleCb, self, self._ScrollSwitchInterval * XScheduleManagerPro.SECOND)
    
    self.CurIndex = nowIndex
    self:RefreshDots()
end

function XUiPanelWheelChairManualPassport:RefreshDots()
    if not XTool.IsTableEmpty(self._DotGrids) then
        local fixedIndex = self.CurIndex - 1

        if fixedIndex == self._ImgShowCount - 1 then
            fixedIndex = 1    
        elseif fixedIndex == 0 then
            fixedIndex = 2    
        end
        
        for i, v in pairs(self._DotGrids) do
            v.ImgOff.gameObject:SetActiveEx(i ~= fixedIndex)
            v.ImgOn.gameObject:SetActiveEx(i == fixedIndex)
        end
    end
end

function XUiPanelWheelChairManualPassport:ClearScrollTimer()
        XScheduleManagerPro.UnSchedule(self._OnScrollDragEndEventScheduleCb, self)
end

function XUiPanelWheelChairManualPassport:StartScrollUpdateTimer()
    if self._ImgShowCount > 1 then
        XScheduleManagerPro.ScheduleForever(self._OnStartScrollUpdateTimerScheduleCb, self, 100)
    end
end

function XUiPanelWheelChairManualPassport:ClearScrollUpdateTimer()
        XScheduleManagerPro.UnSchedule(self._OnStartScrollUpdateTimerScheduleCb, self)
end

function XUiPanelWheelChairManualPassport:OnBtnGetClick()
    local tabId = XMVCA.XWheelchairManual:GetCurActivityTabIdAndPanelUrlByTabType(XEnumConst.WheelchairManual.TabType.StepTask)
    if XTool.IsNumberValid(tabId) then
        local tabIndex = XMVCA.XWheelchairManual:GetCurActivityTabIndexByTabType(tabId)

        if XTool.IsNumberValid(tabIndex) then
            XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_TAB_GOTO, tabIndex)
        end
    end
end
--endregion


function XUiPanelWheelChairManualPassport:_OnStartScrollUpdateTimerScheduleCb()
    local nowPosX = self.PanelBannerScroll.content.anchoredPosition.x
    local targetPosX = -self.ChildPosXs[self.CurIndex]

    -- 当索引是1时，指向循环队列
    if self.CurIndex == 1 and math.abs(nowPosX - targetPosX) <= MISTAKE_DISTANCE then
        self.PanelBanner:SetIndex(self._ImgShowCount - 2)
    elseif self.CurIndex == self._ImgShowCount and math.abs(nowPosX - targetPosX) <= MISTAKE_DISTANCE then
        self.PanelBanner:SetIndex(1)
    end
end
function XUiPanelWheelChairManualPassport:_OnScrollDragEndEventScheduleCb()
    self.PanelBanner:NextPage()
end

function XUiPanelWheelChairManualPassport:GetSelectedSeniorManualId()
    return self._SelectedSeniorManualId
end

function XUiPanelWheelChairManualPassport:SelectSeniorManual(manualId, locateReward)
    if self._SelectedSeniorManualId == manualId then
        return
    end

    self._SelectedSeniorManualId = manualId
    self.BtnBuy:SetNameByGroup(0, self._Control:GetManualName(manualId))

    self._LastPurchased = nil
    self._LastCanBuy = nil
    self:RefreshPurchaseState()

    if not XTool.IsNumberValid(manualId) then
        self._PassportPanel:UpdateLeftGrid()
    end

    local startIndex
    if locateReward then
        startIndex = self._PassportPanel:GetFirstCanReceiveRewardIndex() or math.max(1, self._Control:GetBpLevel())
    end

    self._PassportPanel:UpdateDynamicTable(startIndex)
    self:MarkSelectedSeniorManualViewed()
    self:RefreshSeniorManualSwitchTags()
end

function XUiPanelWheelChairManualPassport:InitSeniorManualSwitch()
    self.BtnSwitch.CallBack = handler(self, self.OnBtnSwitchClick)
    self.BtnCloseSeniorManualSwitch.CallBack = handler(self, self.CloseSeniorManualSwitch)
    
    local configs = self._SeniorManualConfigs
    local selectedManualId = self:GetSelectedSeniorManualId()
    local selectedIndex = 1
    
    self._SeniorManualUis = self._SeniorManualUis or {}
    self._SeniorManualButtons = {}
    XUiHelper.RefreshUiObjectList(
        self._SeniorManualUis,
        self.BtnSeniorManualTemplate.transform.parent,
        self.BtnSeniorManualTemplate,
        #configs,
        function(index, ui)
            local cfg = configs[index]
            local button = ui.BtnPermit
            if cfg.Id == selectedManualId then
                selectedIndex = index
            end
            button:SetNameByGroup(0, cfg.BpName)

            
            local showIcon = not string.IsNilOrEmpty(cfg.BpIcon)
            button:SetRawImageVisible(showIcon)
            if showIcon then
                button:SetRawImage(cfg.BpIcon)
            end
            self._SeniorManualButtons[index] = button
        end
    )
    self.PanelSwitchBtnGroup.CanDisSelect = false
    self.PanelSwitchBtnGroup:InitBtns(self._SeniorManualButtons, handler(self, self.OnSeniorManualButtonClick), selectedIndex)

    if #configs > 0 then
        self.PanelSwitchBtnGroup:SelectIndex(selectedIndex, false)
    end
    self.BtnSwitch.gameObject:SetActiveEx(#configs > 1)
    self:RefreshSeniorManualSwitchTags()
    self:CloseSeniorManualSwitch()

    self:RefreshSeniorManualSwitchTip()
end

function XUiPanelWheelChairManualPassport:RefreshSeniorManualConfigs(locateReward)
    local configs = self._Control:GetVisibleSeniorManualConfigs()
    local oldConfigs = self._SeniorManualConfigs

    local listChanged = #configs ~= #oldConfigs
    if not listChanged then
        for index, cfg in ipairs(configs) do
            if cfg.Id ~= oldConfigs[index].Id then
                listChanged = true
                break
            end
        end
    end

    if not listChanged then
        return
    end

    local selectedManualId = self:GetSelectedSeniorManualId()
    local selectedVisible = false

    for _, cfg in ipairs(configs) do
        if cfg.Id == selectedManualId then
            selectedVisible = true
            break
        end
    end

    if not selectedVisible then
        selectedManualId = configs[1] and configs[1].Id
    end

    local wasSwitchOpen = self.PanelSwitchBtnGroup.gameObject.activeSelf

    self._SeniorManualConfigs = configs

    -- 先重建按钮，再同步协议和奖励
    self:InitSeniorManualSwitch()
    self:SelectSeniorManual(selectedManualId, locateReward)

    if wasSwitchOpen and #configs > 1 then
        self.PanelSwitchBtnGroup.gameObject:SetActiveEx(true)
        self.BtnCloseSeniorManualSwitch.gameObject:SetActiveEx(true)
    end
end

function XUiPanelWheelChairManualPassport:RefreshSeniorManualSwitchTags()
    local agency = XMVCA.XWheelchairManual
    local selectedManualId = self:GetSelectedSeniorManualId()
    local showPastTip = false
    local showSwitchReddot = false

    for index, cfg in ipairs(self._SeniorManualConfigs) do
        local button = self._SeniorManualButtons[index]
        local purchased = self._Control:CheckManualIsUnlocked(cfg.Id)

        local showLimited = agency:GetSeniorManualBuyCountdown(cfg.Id)
        button:ShowTag(showLimited)

        if purchased and cfg.IsPastBp == true then
            showPastTip = true
        end

        local isUnviewed = not self._Control:GetHasViewedSeniorManual(cfg.Id)
        local canReceive = agency:CheckManualHasRewardCanGet(cfg.Id)

        -- 列表中：未查看或有可领取奖励。
        button:ShowReddot(isUnviewed or canReceive)

        -- 切换入口：奖励提示只统计当前未选中的协议。
        if isUnviewed or (cfg.Id ~= selectedManualId and canReceive) then
            showSwitchReddot = true
        end
    end

    self.TxtPastSeniorManualTip.gameObject:SetActiveEx(showPastTip)
    self.BtnSwitch:ShowReddot(showSwitchReddot)
end
function XUiPanelWheelChairManualPassport:MarkSelectedSeniorManualViewed()
    local manualId = self:GetSelectedSeniorManualId()

    if XTool.IsNumberValid(manualId) and not self._Control:GetHasViewedSeniorManual(manualId) then
        self._Control:SetSeniorManualViewed(manualId)
    end
end

function XUiPanelWheelChairManualPassport:OnSeniorManualButtonClick(index)
    local cfg = self._SeniorManualConfigs[index]
    self:CloseSeniorManualSwitch()

    if cfg.Id == self:GetSelectedSeniorManualId() then
        return
    end

    self:SelectSeniorManual(cfg.Id)

    self.FxQiehuan.gameObject:SetActiveEx(false)
    self.FxQiehuan.gameObject:SetActiveEx(true)
end

function XUiPanelWheelChairManualPassport:OnBtnSwitchClick()
    local isOpen = not self.PanelSwitchBtnGroup.gameObject.activeSelf

    if isOpen then
        if not self._Control:GetHasClickedSeniorManualSwitch() then
            self._Control:SetSeniorManualSwitchClicked()
        end

        self:RefreshSeniorManualConfigs()
        self:RefreshSeniorManualSwitchTip()
        self:RefreshSeniorManualSwitchTags()

        -- 更新后可能已没有可切换的协议
        if #self._SeniorManualConfigs <= 1 then
            self:CloseSeniorManualSwitch()
            return
        end
    end

    self.PanelSwitchBtnGroup.gameObject:SetActiveEx(isOpen)
    self.BtnCloseSeniorManualSwitch.gameObject:SetActiveEx(isOpen)
end

function XUiPanelWheelChairManualPassport:CloseSeniorManualSwitch()
    self.PanelSwitchBtnGroup.gameObject:SetActiveEx(false)
    self.BtnCloseSeniorManualSwitch.gameObject:SetActiveEx(false)
end

function XUiPanelWheelChairManualPassport:RefreshSeniorManualSwitchTip()
    local canSwitch = #self._SeniorManualConfigs > 1
    local hasClickedSwitch = self._Control:GetHasClickedSeniorManualSwitch()

    self.PanelSeniorManualSwitchTip.gameObject:SetActiveEx(canSwitch and not hasClickedSwitch)
end

return XUiPanelWheelChairManualPassport