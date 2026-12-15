local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiPurchaseGridEnable = require("XUi/XUiPurchase/XUiPurchaseGridEnable")
local XUiPurchasePay = XClass(nil, "XUiPurchasePay")
local Next = _G.next
local XUiPurchasePayListItem = require("XUi/XUiPurchase/XUiPurchasePayListItem")
local TabExConfig

function XUiPurchasePay:Ctor(ui, uiRoot, tab)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    self.UiRoot = uiRoot
    self.Tab = tab
    TabExConfig = XPurchaseConfigs.TabExConfig
    XTool.InitUiObject(self)

    --- 防止连点导致频繁创建订单
    self.CurrentClickTime = -1
    self.ClickInterval = 1
    self:Init()
end

-- 更新数据
function XUiPurchasePay:OnRefresh(uiType, selectIndex)
    if not XHeroSdkManager.IsPayEnable() and not XOverseaManager.IsOverSeaRegion() then
        XUiManager.TipText("PcRechargeCloseTip")
        XLuaUiManager.RunMain();
    end
    self._GridEnable:PrepareReload()
    self.CurState = false
    self.PanelPurchase.gameObject:SetActive(false)
    
    local data = XDataCenter.PurchaseManager.GetDatasByUiType(uiType) or {}
    self.GameObject:SetActive(true)
    if Next(data) then
        table.sort(data, XUiPurchasePay.SortFun)
    end
    self.ListData = data
    self.DynamicTable:SetDataSource(data)
    self.DynamicTable:ReloadDataSync(1)
    if self.Tab == TabExConfig.Sample then
        self.UiRoot:PlayAnimation("PanelPurchaseBig")
    else
        self.UiRoot:PlayAnimation("PanelPurchaseSmall")
    end
end

function XUiPurchasePay.SortFun(a,b)
    return a.Amount < b.Amount
end

function XUiPurchasePay:HidePanel()
    self._GridEnable:Stop()
    self.GameObject:SetActive(false)
end

function XUiPurchasePay:ShowPanel()
    self.GameObject:SetActive(true)
    self._GridEnable:Replay()
end

function XUiPurchasePay:InitList()
    self.DynamicTable = XDynamicTableNormal.New(self.SviewRecharge)
    self.DynamicTable:SetProxy(XUiPurchasePayListItem)
    self.DynamicTable:SetDelegate(self)
    self._GridEnable = XUiPurchaseGridEnable.New(self.DynamicTable)
end

function XUiPurchasePay:Init()
    self:InitList()
end

function XUiPurchasePay:OnBuySuccessCB()
    self.BuyKey = nil
    XUiManager.TipText("PurchaseBuySuccessTips", XUiManager.UiTipType.Success)
end
-- [监听动态列表事件]
function XUiPurchasePay:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:Init(self)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self.ListData[index]
        grid:OnRefresh(data)
        local fxGold = grid.Transform:Find("FxGold")
        if not XTool.UObjIsNil(fxGold) then
            fxGold.gameObject:SetActiveEx(data and data.MoneyCard == 648 or false)
        end
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        self._GridEnable:OnReloadCompleted()
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RECYCLE then
        self._GridEnable:OnRecycle()
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_TOUCHED then
        self:OnTierClicked(index)
    end
end

-- 点击档位直接进入收银台
function XUiPurchasePay:OnTierClicked(index)
    local nowTime = CS.System.DateTime.Now.Ticks / 10000000
    if self.CurrentClickTime ~= -1 and self.CurrentClickTime + self.ClickInterval > nowTime then
        return
    end
    self.CurrentClickTime = nowTime

    local data = self.ListData[index]
    if not data then
        return
    end
    self.BuyKey = data.Key
    XLuaAudioManager.PlayAudioByType(XLuaAudioManager.SoundType.SFX, 1011)
    if XOverseaManager.IsTWRegion() then
        self:TwRegionPayCheck()
        return
    end
    XDataCenter.PayManager.Pay(self.BuyKey)
end

function XUiPurchasePay:TwRegionPayCheck() 

if XHeroSdkManager.IsGuestUserType(XUserManager.UserType) then
        if XSaveTool.GetData("AGE_OVER_20") == nil then
                XLuaUiManager.Open("UiPurchaseTips", function()
                    XDataCenter.PayManager.Pay(self.BuyKey)
                end, function()
                    XUiManager.TipError(CS.XTextManager.GetLuaText("XUiPurchasePay.lua_138"))
                end)
            else
                XDataCenter.PayManager.Pay(self.BuyKey)
        end
    else
        if XSaveTool.GetData("AGE_OVER_20") == nil then
            XLuaUiManager.Open("UiPurchaseTips", function()
                XDataCenter.PayManager.Pay(self.BuyKey)
            end, function()
                XUiManager.TipError(CS.XTextManager.GetLuaText("XUiPurchasePay.lua_149"))
            end)
        else
            XDataCenter.PayManager.Pay(self.BuyKey)
        end
    end
end
return XUiPurchasePay