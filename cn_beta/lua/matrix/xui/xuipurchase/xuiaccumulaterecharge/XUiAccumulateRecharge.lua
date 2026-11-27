local XUiPanelAsset = require("XUi/XUiCommon/XUiPanelAsset")
local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XUiAccumulateRechargeRewardRow = require("XUi/XUiPurchase/XUiAccumulateRecharge/XUiAccumulateRechargeRewardRow")
local XDynamicTableIrregular = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableIrregular")

---@class XUiAccumulateRecharge : XLuaUi
---@field BtnBack XUiComponent.XUiButton
---@field BtnMainUi XUiComponent.XUiButton
---@field BtnHelp XUiComponent.XUiButton
---@field PanelAssetPay UnityEngine.RectTransform
---@field BtnPCSwich XUiComponent.XUiButton
---@field TxtTime UnityEngine.UI.Text
---@field TxtPayNumber UnityEngine.UI.Text
---@field BtnLook XUiComponent.XUiButton
---@field ImgLook UnityEngine.UI.Image
---@field ImgUnlook UnityEngine.UI.Image
---@field PanelRewardGroup UnityEngine.RectTransform
---@field Reward UnityEngine.RectTransform 行预制：列表克隆一行的模板，本身不显示
---@field PanelAccumulate UnityEngine.RectTransform
local XUiAccumulateRecharge = XLuaUiManager.Register(XLuaUi, "UiAccumulateRecharge")

local TableInsert = table.insert
local Pairs = pairs

---动态列表的代理类型名：SetProxy 注册的名字与 GetProxyType 回报的名字必须一致
local RewardRowProxyName = "XUiAccumulateRechargeRewardRow"

---累充奖励列表的一行(列表项)数据
---@class XUiAccumulateRechargeRewardData
---@field Id number 累充档位配置 Id
---@field State number 旧奖励领取状态，见 XPurchaseConfigs.PurchaseRewardAddState
---@field ExtraState number 新奖励领取状态，见 XPurchaseConfigs.PurchaseRewardAddState

function XUiAccumulateRecharge:Ctor()
    self._CurrentLookState = nil
    ---@type XDynamicTableNormal|XDynamicTableIrregular 按预制挂没挂不规则表组件二选一
    self._DynamicTable = nil
    ---@type XUiAccumulateRechargeRewardData[]|nil 列表当前数据源(代理回调按下标取行数据，两种表通用)
    self._RewardDataList = nil
    self._PayRewardIds = nil
    self._PayRewardExtraIds = nil
end

--region 生命周期
function XUiAccumulateRecharge:OnAwake()
    XUiPanelAsset.New(self, self.PanelAssetPay, XDataCenter.ItemManager.ItemId.FreeGem,
        XDataCenter.ItemManager.ItemId.HongKa)

    self._CurrentLookState = XSaveTool.GetData(XPurchaseConfigs.LjczLookStateKey) or
        CS.XGame.ClientConfig:GetInt(XPurchaseConfigs.PurchaseLJCZDefaultLookStateKey)
    
    self:_InitDynamicTable()
    self:_RegisterButtonClicks()
end

function XUiAccumulateRecharge:OnStart()
    self:_Init()
end

function XUiAccumulateRecharge:OnEnable()
    self:_Refresh()
    self:_RegisterListeners()
end

function XUiAccumulateRecharge:OnDisable()
    self:_RemoveListeners()
end

--endregion

--region 按钮事件

function XUiAccumulateRecharge:OnBtnLookClick()
    if self._CurrentLookState == XPurchaseConfigs.LjczLookState.Show then
        self._CurrentLookState = XPurchaseConfigs.LjczLookState.Hide
    else
        self._CurrentLookState = XPurchaseConfigs.LjczLookState.Show
    end
    self:_RefreshLookState()
end

function XUiAccumulateRecharge:OnAccumulatedGeted()
    self:_RefreshDynamicTable()
end

--endregion

--region 动态列表接口
---列表节点挂好了不规则表组件就用不规则表(每行宽度可以不同)，没挂好就退回原来的固定表(格子尺寸固定)
---两个表对外只当"能设数据源、能重载"的列表用，其余入口一样，所以少挂组件也只是行宽不同步，不会出错
function XUiAccumulateRecharge:_InitDynamicTable()
    --self.Reward 不能在这里 SetActiveEx(false)：行实例是挂在它下面的(报错路径 .../Content/Reward/Reward(Clone))，
    --一关整行都 activeInHierarchy=false。显示与否由行内那三个规格子节点各自开关，父节点保持激活

    if self:_HasIrregularTable() then
        self._DynamicTable = XDynamicTableIrregular.New(self.PanelRewardGroup)
        self._DynamicTable:SetProxy(RewardRowProxyName, XUiAccumulateRechargeRewardRow, self.Reward.gameObject, self)
    else
        self._DynamicTable = XDynamicTableNormal.New(self.PanelRewardGroup)
        self._DynamicTable:SetProxy(XUiAccumulateRechargeRewardRow, self)
    end

    self._DynamicTable:SetDelegate(self)
end

---列表节点上有没有挂不规则表组件。不走 XDynamicTableIrregular.New 探测：它取不到组件时会报错刷日志
function XUiAccumulateRecharge:_HasIrregularTable()
    return self.PanelRewardGroup:GetComponent(typeof(CS.XDynamicTableIrregular)) ~= nil
end

---不规则表要求：回报下标对应的代理类型(本列表只有一种行，不看下标)
function XUiAccumulateRecharge:GetProxyType()
    return RewardRowProxyName
end

---两种表的事件名字和参数一致：按下标把行数据交给代理(行)去刷新
function XUiAccumulateRecharge:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local data = self._RewardDataList and self._RewardDataList[index]

        grid:Refresh(data)
    end
end

--endregion

--region 私有方法
function XUiAccumulateRecharge:_RegisterButtonClicks()
    --在此处注册按钮事件
    self:BindExitBtns(self.BtnBack, self.BtnMainUi)
    self:RegisterClickEvent(self.BtnLook, self.OnBtnLookClick, true)
end

function XUiAccumulateRecharge:_Init()
    self.BtnPCSwich.gameObject:SetActiveEx(false)
    if self.TxtTagBgText then
        self.TxtTagBgText.text = XUiHelper.GetText("PurchaseBgText1")
    end
    if self.BtnHelp then    
        self.BtnHelp.gameObject:SetActiveEx(false)
    end
end

function XUiAccumulateRecharge:_Refresh()
    local data = XDataCenter.PurchaseManager.GetAccumulatePayConfig()
    if not data then
        return
    end

    local beginTimeStr, endTimeStr = XDataCenter.PurchaseManager.GetAccumulatePayTimeStr()
    local isTimeExit = beginTimeStr and endTimeStr

    self._PayRewardIds = data.PayRewardId or {}
    self:_RefreshDynamicTable()
    self:_RefreshLookState()

    self.TxtTime.text = isTimeExit and beginTimeStr .. "--" .. endTimeStr or ""
    self.PanelAccumulate.gameObject:SetActiveEx(XDataCenter.SetManager.RechargeType ~= XSetConfigs.RechargeEnum.Close)
end

function XUiAccumulateRecharge:_RefreshDynamicTable()
    ---@type XUiAccumulateRechargeRewardData[]
    local purchaseList = {}
    local purchaseCanGet = {}
    local purchaseGeted = {}
    local purchaseCanotGet = {}

    for index, id in Pairs(self._PayRewardIds) do
        local state = XDataCenter.PurchaseManager.PurchaseAddRewardState(id)
        local extraState = XDataCenter.PurchaseManager.PurchaseAddExtraRewardState(id)
        ---@type XUiAccumulateRechargeRewardData
        local rewardData = { Id = id, State = state, ExtraState = extraState }

        if state == XPurchaseConfigs.PurchaseRewardAddState.CanGet or
            extraState == XPurchaseConfigs.PurchaseRewardAddState.CanGet then
            TableInsert(purchaseCanGet, rewardData)
        elseif state == XPurchaseConfigs.PurchaseRewardAddState.Geted
            and extraState == XPurchaseConfigs.PurchaseRewardAddState.Geted then
            TableInsert(purchaseGeted, rewardData)
        elseif state == XPurchaseConfigs.PurchaseRewardAddState.CanotGet
            and extraState == XPurchaseConfigs.PurchaseRewardAddState.CanotGet then
            TableInsert(purchaseCanotGet, rewardData)
        end
    end

    for _, data in Pairs(purchaseCanGet) do
        TableInsert(purchaseList, data)
    end

    for _, data in Pairs(purchaseCanotGet) do
        TableInsert(purchaseList, data)
    end

    for _, data in Pairs(purchaseGeted) do
        TableInsert(purchaseList, data)
    end

    self._RewardDataList = purchaseList
    self._DynamicTable:SetDataSource(purchaseList)
    self._DynamicTable:ReloadDataASync(1)
end

function XUiAccumulateRecharge:_RefreshLookState()
    local currentState = self._CurrentLookState
    local isShow = (currentState == XPurchaseConfigs.LjczLookState.Show)
    local count = XDataCenter.PurchaseManager.GetAccumulatedPayCount()

    self.ImgLook.gameObject:SetActive(isShow)
    self.ImgUnlook.gameObject:SetActive(not isShow)
    self.TxtPayNumber.text = isShow and count or XUiHelper.GetText("PurchaseAddHide")

    XSaveTool.SaveData(XPurchaseConfigs.LjczLookStateKey, currentState)
end

function XUiAccumulateRecharge:_RegisterListeners()
    XEventManager.AddEventListener(XEventId.EVENT_ACCUMULATED_REWARD, self.OnAccumulatedGeted, self)
end

function XUiAccumulateRecharge:_RemoveListeners()
    XEventManager.RemoveEventListener(XEventId.EVENT_ACCUMULATED_REWARD, self.OnAccumulatedGeted, self)
end

--endregion

return XUiAccumulateRecharge
