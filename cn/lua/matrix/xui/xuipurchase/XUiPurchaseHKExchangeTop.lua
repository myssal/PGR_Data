local XUiPurchaseHKExchange = require("XUi/XUiPurchase/XUiPurchaseHKExchange")
local XUiPurchaseGridEnable = require("XUi/XUiPurchase/XUiPurchaseGridEnable")
local XUiPurchaseHKExchangeTop = XClass(XUiPurchaseHKExchange, "XUiPurchaseHKExchangeTop")
local GoldCardAmount = 6480

function XUiPurchaseHKExchangeTop:Ctor(ui, uiRoot, notEnoughCb)
    self.PanelPurchaseDh.gameObject:SetActiveEx(false)
    self._GridEnable = XUiPurchaseGridEnable.New(self.DynamicTable)
end

function XUiPurchaseHKExchangeTop:OnRefresh(uiType, isPlayGridEnable)
    self._PlayGridEnable = isPlayGridEnable ~= false
    self.PanelPurchaseDh.gameObject:SetActiveEx(false)
    XUiPurchaseHKExchangeTop.Super.OnRefresh(self, uiType)
end

function XUiPurchaseHKExchangeTop:OnUpdate()
    if self.CurUiType then
        self:OnRefresh(self.CurUiType, false)
    end
end

function XUiPurchaseHKExchangeTop:ReloadList()
    self._GridEnable:PrepareReload()
    self.DynamicTable:ReloadDataSync(1)
end

function XUiPurchaseHKExchangeTop:HidePanel()
    self._GridEnable:Stop()
    XUiPurchaseHKExchangeTop.Super.HidePanel(self)
end

function XUiPurchaseHKExchangeTop:ShowPanel()
    XUiPurchaseHKExchangeTop.Super.ShowPanel(self)
    self._GridEnable:Replay()
end

-- [监听动态列表事件]
function XUiPurchaseHKExchangeTop:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:Init(self.UiRoot, self)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self.ListData[index]
        grid:OnRefresh(data)
        local fxGold = grid.Transform:Find("FxGold")
        if not XTool.UObjIsNil(fxGold) then
            local reward = data and data.RewardGoodsList and data.RewardGoodsList[1]
            local isGoldCard = reward and reward.TemplateId == XDataCenter.ItemManager.ItemId.FreeGem
                and reward.Count == GoldCardAmount
            fxGold.gameObject:SetActiveEx(isGoldCard and true or false)
        end
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED and self._PlayGridEnable then
        self._GridEnable:OnReloadCompleted()
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RECYCLE then
        self._GridEnable:OnRecycle()
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_TOUCHED then
        local data = self.ListData[index]
        self:TryExchangeWithConfirm(data)
        XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.SFX, 1011)
    end
end

return XUiPurchaseHKExchangeTop
