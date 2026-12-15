--region 界面定义

-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceMissionShop : XLuaUi
---@field TopControlWhite UnityEngine.RectTransform
---@field PanelSpecialTool UnityEngine.RectTransform
---@field TxtTime UnityEngine.UI.Text
---@field BtnTab UnityEngine.RectTransform
---@field BtnChild UnityEngine.RectTransform
---@field PanelTask UnityEngine.RectTransform
---@field PanelShop UnityEngine.RectTransform
---@field BtnTabGroup XUiButtonGroup
-- ======== AUTO FIELDS END ========
---@field _Control XRaceControl
---@field private _ActivityConfig table 当前赛事活动配置
---@field private _Task XUiPanelRaceTask 任务面板
---@field private _Shop XUiPanelRaceShop 商店面板
---@field private _TabBtns table 页签按钮列表
---@field private _TabBtnIndexDict table 页签索引与配置索引映射
---@field private _TabData table 任务来源分组和商店配置列表
---@field private _CurShopId number 当前商店Id
local XUiRaceMissionShop = XLuaUiManager.Register(XLuaUi, "UiRaceMissionShop")

local TaskTabIndex = 1
local ShopTabIndex = 2
local TaskTabTitleConfigKey = "RaceTaskGroupTitle"
local TaskTabSourceGroupConfigKey = "RaceTaskGroupTaskId"

--endregion 界面定义

--region 界面生命周期

---@param initialTab number|nil 1任务、2商店
function XUiRaceMissionShop:OnStart(initialTab)
    self._InitialTab = initialTab
    self._ActivityConfig = self._Control:GetCurrentConfig()
    ---@type XUiPanelRaceTask
    self._Task = require("XUi/XUiRace/Panel/XUiPanelRaceTask").New(self.PanelTask, self)
    ---@type XUiPanelRaceShop
    self._Shop = require("XUi/XUiRace/Panel/XUiPanelRaceShop").New(self.PanelShop, self)

    self:InitTab()
    self:InitComponent()
    self:UpdateRedDot()
    XShopManager.GetShopInfoList(self._TabData[ShopTabIndex], nil, XShopManager.ActivityShopType.RaceShop)
end

function XUiRaceMissionShop:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_TASK, self.UpdateRedDot, self)
    XEventManager.AddEventListener(XEventId.EVENT_FINISH_MULTI, self.UpdateRedDot, self)
end

function XUiRaceMissionShop:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_TASK, self.UpdateRedDot, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_FINISH_MULTI, self.UpdateRedDot, self)
end

--endregion 界面生命周期

--region 界面初始化

function XUiRaceMissionShop:InitTab()
    self._TabBtns = {}
    self._TabBtnIndexDict = {}
    self._TabData = {}
    self._TabData[TaskTabIndex] = {}
    local taskTitles = self._Control:GetClientConfigs(TaskTabTitleConfigKey) or {}
    local taskSourceGroupIds = self._Control:GetClientConfigs(TaskTabSourceGroupConfigKey) or {}
    local taskChildTitles = {}
    if #taskTitles == 0 or #taskTitles ~= #taskSourceGroupIds then
        XLog.Error("XUiRaceMissionShop: RaceTaskGroupTitle与RaceTaskGroupTaskId不能为空且数量必须一致")
    else
        for index, title in ipairs(taskTitles) do
            local sourceGroupId = tonumber(taskSourceGroupIds[index])
            if string.IsNilOrEmpty(title) or not sourceGroupId or sourceGroupId <= 0 or sourceGroupId % 1 ~= 0 then
                XLog.Error(string.format("XUiRaceMissionShop: 任务子页签配置无效，index=%s, SourceGroupId=%s", index, tostring(taskSourceGroupIds[index])))
            else
                table.insert(self._TabData[TaskTabIndex], sourceGroupId)
                table.insert(taskChildTitles, title)
            end
        end
    end
    if XTool.IsNumberValid(self._ActivityConfig.SecondShopId) then
        self._TabData[ShopTabIndex] = { self._ActivityConfig.ShopId, self._ActivityConfig.SecondShopId }
    else
        self._TabData[ShopTabIndex] = { self._ActivityConfig.ShopId }
    end
    local btnIndex = 0
    local defaultSelectIndex
    local titles = self._Control:GetClientConfigs("TagTitle")
    for i, tabs in ipairs(self._TabData) do
        if not XTool.IsTableEmpty(tabs) then
            local btnGo = XUiHelper.Instantiate(self.BtnTab, self.BtnTab.parent)
            local btn = btnGo:GetComponent("XUiButton")
            btn:SetNameByGroup(0, titles[i])
            table.insert(self._TabBtns, btn)
            btnIndex = btnIndex + 1

            local firstIndex = btnIndex
            if self._InitialTab == i then
                defaultSelectIndex = firstIndex
            elseif not defaultSelectIndex then
                defaultSelectIndex = firstIndex
            end
            local childTitles = i == TaskTabIndex and taskChildTitles or self._Control:GetClientConfigs(string.format("TagTitle_%s", i))
            for j, id in ipairs(tabs) do
                local childBtnGo = XUiHelper.Instantiate(self.BtnChild, self.BtnChild.parent)
                local childBtn = childBtnGo:GetComponent("XUiButton")
                childBtn.SubGroupIndex = firstIndex
                childBtn:SetNameByGroup(0, childTitles[j])
                table.insert(self._TabBtns, childBtn)
                btnIndex = btnIndex + 1
                self._TabBtnIndexDict[btnIndex] = { i, j }
            end
        end
    end

    self.BtnTab.gameObject:SetActiveEx(false)
    self.BtnChild.gameObject:SetActiveEx(false)
    self.BtnTabGroup:Init(self._TabBtns, handler(self, self.OnSelectedTag))
    if defaultSelectIndex then
        self.BtnTabGroup:SelectIndex(defaultSelectIndex)
    end
end

function XUiRaceMissionShop:InitComponent()
    local endTime = self._Control:GetTime()
    self:SetAutoCloseInfo(endTime, function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
            return
        end
        self:_RefreshTime(endTime)
    end)
    --定时器要到OnEnable才启动且首次tick在下一帧，此处先落一次文本，防止首帧显示prefab占位文本
    if XTime.GetServerNowTimestamp() <= endTime then
        self:_RefreshTime(endTime)
    else
        --活动已结束：置空而非留占位文本，关服由定时器首次tick处理
        self.TxtTime.text = ""
    end
    XUiHelper.NewPanelActivityAssetSafe({ self._ActivityConfig.ItemId }, self.PanelSpecialTool, self)
    XUiHelper.NewPanelTopControl(self, self.TopControlWhite)
end

---刷新活动剩余时间文本
---由倒计时定时器逐秒驱动，并在注册后立即调用一次，避免首帧停留在prefab占位文本
---@param endTime number 活动结束时间戳
function XUiRaceMissionShop:_RefreshTime(endTime)
    local time = endTime - XTime.GetServerNowTimestamp()
    self.TxtTime.text = XUiHelper.GetText("RaceCountDown",
        XUiHelper.GetTime(time, XUiHelper.TimeFormatType.CHATEMOJITIMER))
end

--endregion 界面初始化

--region 任务与商店页签切换

function XUiRaceMissionShop:OnSelectedTag(index)
    local tabIndex = self._TabBtnIndexDict[index]
    if not tabIndex then
        return
    end
    local firstIndex = tabIndex[1]
    local secondIndex = tabIndex[2]
    local id = self._TabData[firstIndex][secondIndex]
    if firstIndex == TaskTabIndex then
        -- 任务
        self._Task:Open()
        self._Task:UpdateTaskShow(self._ActivityConfig.TaskTimeLimitId, id)
        self._Shop:Close()
    elseif firstIndex == ShopTabIndex then
        -- 商店
        self._CurShopId = id
        self._Task:Close()
        self._Shop:Open()
        self._Shop:UpdateShopShow(id, true)
    end
end

--endregion 任务与商店页签切换

--region 商店调用

function XUiRaceMissionShop:UpdateBuy(data, cb)
    XLuaUiManager.Open("UiShopItem", self, data, function()
        if cb then
            cb()
        end
        self:UpdateRedDot()
    end, "000000ff")
end

function XUiRaceMissionShop:CheckGoodsBuyPriority(data)
    local priority = data.BuyPriority
    local allGoods = self._Shop.ShopItemList
    for _, goods in pairs(allGoods) do
        local goodsPriority = goods.BuyPriority
        if goodsPriority and goodsPriority < priority then
            local buyTimesLimit, totalBuyTimes = goods.BuyTimesLimit, goods.TotalBuyTimes
            if buyTimesLimit <= 0 and totalBuyTimes <= 0 then
                return false
            end
            if buyTimesLimit > 0 and buyTimesLimit > totalBuyTimes then
                return false
            end
        end
    end
    return true
end

function XUiRaceMissionShop:GetCurShopId()
    return self._CurShopId
end

function XUiRaceMissionShop:RefreshBuy()
    local shopId = self:GetCurShopId()
    self._Shop:UpdateShopShow(shopId)
end

--endregion 商店调用

--region 页签红点

function XUiRaceMissionShop:UpdateRedDot()

end

--endregion 页签红点

--region 界面导出

return XUiRaceMissionShop

--endregion 界面导出
