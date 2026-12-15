local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiPurchaseHKExchange = XClass(nil, "XUiPurchaseHKExchange")
local Next = _G.next
local XUiPurchaseHKExchangeListItem = require("XUi/XUiPurchase/XUiPurchaseHKExchangeListItem")
local XUiPurchaseHKExchangeTips = require("XUi/XUiPurchase/XUiPurchaseHKExchangeTips")

function XUiPurchaseHKExchange:Ctor(ui, uiRoot, notEnoughCb)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    self.UiRoot = uiRoot
    self.NotEnoughCb = notEnoughCb
    --- 防止连点导致频繁创建订单
    self.CurrentClickTime = -1
    self.ClickInterval = 1
    XTool.InitUiObject(self)
    self:Init()
end

-- 更新数据
function XUiPurchaseHKExchange:OnRefresh(uiType)
    local data = XDataCenter.PurchaseManager.GetDatasByUiType(uiType)
    if not data then
        return
    end

    self.CurUiType = uiType
    self.GameObject:SetActive(true)
    if Next(data) ~= nil then
        table.sort(data, XUiPurchaseHKExchange.SortFun)
    end
    self.ListData = data
    self.DynamicTable:SetDataSource(data)
    self:ReloadList()
end

function XUiPurchaseHKExchange:ReloadList()
    self.DynamicTable:ReloadDataASync(1)
end

function XUiPurchaseHKExchange.SortFun(a, b)
    return a.Priority < b.Priority
end

function XUiPurchaseHKExchange:OnUpdate()
    if self.CurUiType then
        self:OnRefresh(self.CurUiType)
    end
end

function XUiPurchaseHKExchange:HidePanel()
    self.GameObject:SetActive(false)
end

function XUiPurchaseHKExchange:ShowPanel()
    self.GameObject:SetActive(true)
end

function XUiPurchaseHKExchange:Init()
    self:InitExchangeList()
    self.HKExchangeUi = XUiPurchaseHKExchangeTips.New(self.PaneHkExChangeTips, self)
    self.PaneHkExChangeTips.gameObject:SetActiveEx(false)
    self.UpdateCb = function() self:OnUpdate() end
end

function XUiPurchaseHKExchange:InitExchangeList()
    self.DynamicTable = XDynamicTableNormal.New(self.Transform, self)
    self.DynamicTable:SetProxy(XUiPurchaseHKExchangeListItem)
    self.DynamicTable:SetDelegate(self)
end

function XUiPurchaseHKExchange:ReqBuy(id)
    XDataCenter.PurchaseManager.PurchaseRequest(id, self.UpdateCb)
end

-- 点击档位：虹卡不足走不足提示，足够则弹二次确认窗，确认后才完成兑换
function XUiPurchaseHKExchange:TryExchangeWithConfirm(data)
    if not data then
        return
    end
    local nowTime = CS.System.DateTime.Now.Ticks / 10000000
    if self.CurrentClickTime ~= -1 and self.CurrentClickTime + self.ClickInterval > nowTime then
        return
    end
    self.CurrentClickTime = nowTime

    if data.ConsumeCount > XDataCenter.ItemManager.GetCount(data.ConsumeId) then
        XUiHelper.OpenPurchaseBuyHongKaCountTips()
        if self.NotEnoughCb then
            local payCount = data.ConsumeCount - XDataCenter.ItemManager.GetCount(data.ConsumeId)
            self.NotEnoughCb(XPurchaseConfigs.TabsConfig.Pay, nil, payCount)
        end
        return
    end

    local getCount = 0
    local getName = data.Name
    local rewardGoods = data.RewardGoodsList or {}
    local firstRewardGoods = data.FirstRewardGoods or {}
    local extraRewardGoods = data.ExtraRewardGoods or {}
    if rewardGoods[1] then
        getCount = rewardGoods[1].Count
        getName = XDataCenter.ItemManager.GetItemName(rewardGoods[1].TemplateId)
    end
    if Next(extraRewardGoods) ~= nil then
        getCount = getCount + extraRewardGoods.Count
    end
    if Next(firstRewardGoods) ~= nil then
        getCount = getCount + firstRewardGoods.Count
    end

    local content = XUiHelper.GetText("PurchaseHKExchangeConfirmTips", 
        XUiHelper.GetText("PurchaseHKExchangeConfirmTipsCount", data.ConsumeCount, XDataCenter.ItemManager.GetItemName(data.ConsumeId)),
        XUiHelper.GetText("PurchaseHKExchangeConfirmTipsCount", getCount, getName))
    XUiManager.DialogTip(XUiHelper.GetText("TipTitle"), content, XUiManager.DialogType.Normal, nil, function()
        if data.Id then
            self:ReqBuy(data.Id)
        end
    end)
end

-- [监听动态列表事件]
function XUiPurchaseHKExchange:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:Init(self.UiRoot, self)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self.ListData[index]
        grid:OnRefresh(data)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_TOUCHED then
        local data = self.ListData[index]
        self:TryExchangeWithConfirm(data)
        XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.SFX, 1011)
    end
end

return XUiPurchaseHKExchange