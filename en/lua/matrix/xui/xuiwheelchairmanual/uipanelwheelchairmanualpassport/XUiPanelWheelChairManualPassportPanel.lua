local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")
local XUiGridWheelChairManualPassportGrid = require("XUi/XUiWheelchairManual/UiPanelWheelChairManualPassport/XUiGridWheelChairManualPassportGrid")

---@field _Control XWheelchairManualControl
---@class XUiPanelWheelChairManualPassportPanel:XUiNode
local XUiPanelWheelChairManualPassportPanel = XClass(XUiNode, "XUiPanelWheelChairManualPassportPanel")

local RewardSlot = {
    Common = 1,   -- 基础协议原奖励
    Senior = 2,   -- 进阶协议原奖励
    Addition = 3, -- 基础协议附加奖励
}

local TimedRewardSlots = { RewardSlot.Common, RewardSlot.Addition }

---@param rootUi XLuaUi
function XUiPanelWheelChairManualPassportPanel:OnStart(rootUi)
    self.RootUi = rootUi
    -- 普通奖励、进阶奖励不显示限时标签
    self.TagLimitedTimeReward1.gameObject:SetActiveEx(false)
    self.TagLimitedTimeReward2.gameObject:SetActiveEx(false)

    -- 附加奖励标签先隐藏，展示对应奖励时再决定是否打开
    self.TagLimitedTimeReward3.gameObject:SetActiveEx(false)
    self:InitRightGrids()
    self:InitDynamicList()
    self:InitData()
    self._ActivityId = self._Control:GetCurActivityId()

    for i = 1, 10 do
        local manualUi = self['Manual'..i]

        if manualUi then
            manualUi.CallBack = handler(self, self.OnBuyClick)
        else
            break
        end
    end

    self.BtnSeniorUnlockLeftGrid.CallBack = handler(self, self.OnBuyClick)
    self.TxtSeniorLimited.text = XMVCA.XWheelchairManual:GetWheelchairManualConfigString("BpLimitedTag")
end

function XUiPanelWheelChairManualPassportPanel:OnEnable()
    self._RewardTimeStates = self._Control:GetBPRewardTimeStates()
    local startIndex = self:GetFirstCanReceiveRewardIndex() or math.max(1, self._Control:GetBpLevel())
    self:Refresh(startIndex)
    XEventManager.AddEventListener(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_PASSPORTLIST, self.Refresh, self)
end

function XUiPanelWheelChairManualPassportPanel:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_PASSPORTLIST, self.Refresh, self)
end

function XUiPanelWheelChairManualPassportPanel:InitRightGrids()
    self.RightGrids = {}
    for _, uiIndex in pairs(RewardSlot) do
        self.RightGrids[uiIndex] = XUiGridCommon.New(self.RootUi, self["GridCommonRight" .. uiIndex])
    end
end

function XUiPanelWheelChairManualPassportPanel:InitData()
    self._CommonRewardCfgIds = self._Control:GetCurActivityCommanManualRewardCfgIds()
    self.DynamicTable:SetDataSource(self._CommonRewardCfgIds)
end

function XUiPanelWheelChairManualPassportPanel:InitDynamicList()
    self.DynamicTable = XDynamicTableNormal.New(self.PanelItemList)
    self.DynamicTable:SetProxy(XUiGridWheelChairManualPassportGrid, self, self.RootUi)
    self.DynamicTable:SetDelegate(self)
    self.Grid01.gameObject:SetActiveEx(false)

    local gridWidth = self.Grid01:GetComponent(typeof(CS.UnityEngine.RectTransform)).rect.size.x
    local panelWidth = self.PanelItemList:GetComponent(typeof(CS.UnityEngine.RectTransform)).rect.size.x
    self.DynamicTableOffsetIndex = math.floor(panelWidth / gridWidth / 2)
end

function XUiPanelWheelChairManualPassportPanel:Refresh(startIndex)
    self:UpdateDynamicTable(startIndex)
    self:UpdateLeftGrid()
    -- 刷新列表，表示列表里道具的可领取状态可能有变化，同时需要刷新一键领取按钮的显示
    self.Parent:RefreshBtnRecieveAllState()
end

--遍历DynamicTable的Grid，根据最大等级的LevelId刷新
function XUiPanelWheelChairManualPassportPanel:UpdateRightGrid()
    local currMaxLevel = 0
    for _, v in pairs(self.DynamicTable:GetGrids()) do
        local level = v:GetLevel()
        if currMaxLevel < level then
            currMaxLevel = level
        end
    end

    local targetLevel = self._Control:GetCurActivityNextSpecialLevel(currMaxLevel)
    if not targetLevel then
        self.PanelRewardRight.gameObject:SetActiveEx(false)
        return
    else
        self.PanelRewardRight.gameObject:SetActiveEx(true)
    end

    self.TxtLevelRight.text = targetLevel and CS.XTextManager.GetText("PassportLevelDesc", targetLevel) or ""

    self:_UpdatePermitPanel(targetLevel)
end

function XUiPanelWheelChairManualPassportPanel:GetFirstCanReceiveRewardIndex()
    local agency = XMVCA.XWheelchairManual
    local manualId = self.Parent:GetSelectedSeniorManualId()
    local seniorUnlocked = self._Control:CheckManualIsUnlocked(manualId)

    for index, commonRewardCfgId in ipairs(self._CommonRewardCfgIds) do
        if agency:CheckManualRewardCanGet(commonRewardCfgId) then
            return index
        end

        if seniorUnlocked then
            local seniorRewardCfgId = self._Control:GetManualRewardCfgId(manualId, index)
            if XTool.IsNumberValid(seniorRewardCfgId) and agency:CheckManualRewardCanGet(seniorRewardCfgId) then
                return index
            end
        end
    end
end

--刷新物品格子
function XUiPanelWheelChairManualPassportPanel:_UpdatePermitPanel(level)
    self._RewardEndTimes = {}
    -- 先清理上一次预览的显示
    for _, uiIndex in pairs(RewardSlot) do
        self["PanelPermit" .. uiIndex].gameObject:SetActiveEx(false)
        self:SetGridCommonPermitEffectActive(uiIndex, false)
    end
    self:RefreshRewardTime(XTime.GetServerNowTimestamp())

    if not XTool.IsNumberValid(level) then
        return
    end

    -- 基础协议：普通奖励和附加奖励分别展示
    local commonRewardCfgId = self._CommonRewardCfgIds[level]
    local commonEntries = self._Control:GetBPRewardEntries(commonRewardCfgId)

    for _, entry in ipairs(commonEntries) do
        if entry.IsInTime then
            local slot = entry.IsAddition and RewardSlot.Addition or RewardSlot.Common

            self:_ShowRewardEntry(slot, commonRewardCfgId, entry, true, level)
        end
    end

    -- 当前选中的进阶协议：展示原奖励
    local manualId = self.Parent:GetSelectedSeniorManualId()
    local seniorRewardCfgId = self._Control:GetManualRewardCfgId(manualId, level)
    local seniorEntries = self._Control:GetBPRewardEntries(seniorRewardCfgId)

    for _, entry in ipairs(seniorEntries) do
        if not entry.IsAddition and entry.IsInTime then
            self:_ShowRewardEntry(RewardSlot.Senior, seniorRewardCfgId, entry, false, level)
        end
    end
end

function XUiPanelWheelChairManualPassportPanel:_ShowRewardEntry(uiIndex, rewardCfgId, entry, isCommon, level)
    local rewardGoodsList = XRewardManager.GetRewardList(entry.RewardId)
    if XTool.IsTableEmpty(rewardGoodsList) then
        return
    end

    local grid = self.RightGrids[uiIndex]
    local manualId = self.Parent:GetSelectedSeniorManualId()
    local isUnlocked = isCommon or self._Control:CheckManualIsUnlocked(manualId)
    local isReceived = entry.IsReceived

    local canReceive = isUnlocked and level <= self._Control:GetBpLevel() and entry.IsInTime and not isReceived

    grid:Refresh(rewardGoodsList[1])
    grid.GameObject:SetActiveEx(true)
    self["PanelPermit" .. uiIndex].gameObject:SetActiveEx(true)

    if canReceive then
        grid:SetClickCallback(function()
            -- 点击时再检查一次，避免显示后奖励刚好过期
            if not XMVCA.XWheelchairManual:CheckInTime(entry.TimeId) then
                self:UpdateRightGrid()
                return
            end

            self:GridOnClick(isCommon)
        end)
    else
        grid:AutoAddListener()
    end

    self:SetGridCommonPermitEffectActive(uiIndex, canReceive)
    self["ImgGetOutRight" .. uiIndex].gameObject:SetActiveEx(isReceived)
    self["ImgLockingRight" .. uiIndex].gameObject:SetActiveEx(not isUnlocked)

    -- 沿用原奖励的贵重奖励标记
    local primeList = self._Control:GetBPIsDisplaysById(rewardCfgId) or table.empty
    local isPrimeReward = not entry.IsAddition and table.contains(primeList, 1)

    self["RImgIsPrimeReward" .. uiIndex].gameObject:SetActiveEx(isPrimeReward)

    -- 原奖励、附加奖励分别使用自己的时间配置
    if uiIndex == RewardSlot.Common or uiIndex == RewardSlot.Addition then
        self._RewardEndTimes[uiIndex] = XTool.IsNumberValid(entry.TimeId) and XFunctionManager.GetEndTimeByTimeId(entry.TimeId) or 0
        self:RefreshRewardTime(XTime.GetServerNowTimestamp())
    end
end

function XUiPanelWheelChairManualPassportPanel:RefreshRewardTime(now)
    local endTimes = self._RewardEndTimes or table.empty

    for _, uiIndex in ipairs(TimedRewardSlots) do
        local leftTime = (endTimes[uiIndex] or 0) - now
        local showTime = leftTime > 0

        self["TagLimitedTimeReward" .. uiIndex].gameObject:SetActiveEx(showTime)
        if showTime then
            self["TxtLimitedTimeReward" .. uiIndex].text = XUiHelper.GetTime(leftTime, XUiHelper.TimeFormatType.ACTIVITY)
        end
    end
end
function XUiPanelWheelChairManualPassportPanel:SetGridCommonPermitEffectActive(index, isActive)
    local effectObj = self["GridCommonPermitEffect" .. index]
    if effectObj then
        effectObj.gameObject:SetActiveEx(isActive)
    end
end

function XUiPanelWheelChairManualPassportPanel:UpdateLeftGrid()
    local agency = XMVCA.XWheelchairManual
    local manualId = self.Parent:GetSelectedSeniorManualId()
    local hasManual = XTool.IsNumberValid(manualId)
    local purchased = self._Control:CheckManualIsUnlocked(manualId)
    local delisted = agency:CheckSeniorManualDelistedForPlayer(manualId)
    local showLimited,_ = agency:GetSeniorManualBuyCountdown(manualId)
    
    self.TxtCommonNameLeftGrid.text = self._Control:GetManualName(self._Control:GetCurActivityCommanManualId())
    self.TxtSeniorNameLeftGrid.text = self._Control:GetManualName(manualId)
    local icon = self._Control:GetManualBpIcon(manualId)
    local showIcon = not string.IsNilOrEmpty(icon)
    self.RImgIcon2.gameObject:SetActiveEx(showIcon)
    if showIcon then
        self.RImgIcon2:SetRawImage(icon)
    end
    
    self.ImgSeniorLockLeftGrid.gameObject:SetActiveEx(hasManual and not purchased)
    self.TagSeniorLimited.gameObject:SetActiveEx(showLimited)
    
    self.BtnSeniorUnlockLeftGrid.gameObject:SetActiveEx(hasManual)
    
    --策划要已下架的时候也可以点 显示已下架文案
    self.BtnSeniorUnlockLeftGrid:SetDisable(purchased,true)
    
    local textKey = delisted and "BpSaleEndedLabel" or "BpUnlockLabel"
    
    local text = agency:GetWheelchairManualConfigString(textKey)
    self.TxtSeniorUnlockNormal.text = text
    self.TxtSeniorUnlockPress.text = text
end

function XUiPanelWheelChairManualPassportPanel:UpdateDynamicTable(startIndex)
    self.DynamicTable:ReloadDataSync(startIndex)
end

function XUiPanelWheelChairManualPassportPanel:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then

    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local manualId = self.Parent:GetSelectedSeniorManualId()
        local seniorRewardCfgId = self._Control:GetManualRewardCfgId(manualId, index)
        
        grid:Refresh(index, self._CommonRewardCfgIds[index], seniorRewardCfgId, manualId)
        self:UpdateRightGrid()
    end
end

function XUiPanelWheelChairManualPassportPanel:GridOnClick(isCommon)
    if XMVCA.XWheelchairManual:CheckManualAnyRewardCanGet() then
        XDataCenter.ItemManager.SetAutoGiftRewardShowLock(true)
        -- 0 表示领取基础协议及所有已购买进阶协议的可领奖励
        XMVCA.XWheelchairManual:RequestWheelchairManualGetManualReward(0, function(success, rewardGoodsList)
            if success then
                self:Refresh()
                self._Control:ShowRewardList(rewardGoodsList)
            else
                XDataCenter.ItemManager.SetAutoGiftRewardShowLock(false)
            end
        end)
    end
end

function XUiPanelWheelChairManualPassportPanel:OnBuyClick()
    self.Parent:OnBuyClick()
end

function XUiPanelWheelChairManualPassportPanel:OnRewardTimeTick()
    local agency = XMVCA.XWheelchairManual
    local now = XTime.GetServerNowTimestamp()
    local hasChanged = false

    for timeId, oldInTime in pairs(self._RewardTimeStates or table.empty) do
        local isInTime = agency:CheckInTime(timeId)
        if oldInTime ~= isInTime then
            self._RewardTimeStates[timeId] = isInTime
            hasChanged = true
        end
    end

    -- 中间奖励列表
    for _, grid in pairs(self.DynamicTable:GetGrids()) do
        if hasChanged then
            grid:UpdatePermitPanel()
        else
            grid:RefreshRewardTime(now)
        end
    end

    -- 右侧奖励预览
    if hasChanged then
        self:UpdateRightGrid()
    elseif self.PanelRewardRight.gameObject.activeSelf then
        self:RefreshRewardTime(now)
    end

    -- 时间范围变化可能影响一键领取和红点
    if hasChanged then
        self.Parent:RefreshBtnRecieveAllState()
        self.Parent:RefreshSeniorManualSwitchTags()
        
        XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_TABS_REDDOT)
        XEventManager.DispatchEvent(XEventId.EVENT_WHEELCHAIRMANUAL_REFRESH_MAINLEFTENTRANCE_REDDOT)
    end
end

return XUiPanelWheelChairManualPassportPanel
