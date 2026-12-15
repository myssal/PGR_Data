local XUiPanelShopPeriod = require("XUi/XUiShop/XUiPanelShopPeriod")
local XUiPanelAsset = require("XUi/XUiCommon/XUiPanelAsset")
local XUiPanelActivityAsset = require("XUi/XUiShop/XUiPanelActivityAsset")
local XUiPanelItemList = require("XUi/XUiShop/XUiPanelItemList")
local XUiPanelFashionList = require("XUi/XUiShop/XUiPanelFashionList")
local XUiPanelGuildGoodsList = require("XUi/XUiShop/XUiPanelGuildGoodsList")
local XUiPanelCommanderDIYList = require("XUi/XUiShop/XUiPanelCommanderDIYList")
local XUiShopFashionDiscountActivity = require("XUi/XUiShop/XUiShopFashionDiscountActivity")
---@class XUiShop: XLuaUi
local XUiShop = XLuaUiManager.Register(XLuaUi, "UiShop")
local type = type
local Dropdown = CS.UnityEngine.UI.Dropdown
local ShopFunctionOpenIdDic = {
    [XShopManager.ShopType.Common] = XFunctionManager.FunctionName.ShopCommon,
    [XShopManager.ShopType.Activity] = XFunctionManager.FunctionName.ShopActive,
    [XShopManager.ShopType.Points] = XFunctionManager.FunctionName.ShopPoints,
    [XShopManager.ShopType.Recharge] = XFunctionManager.FunctionName.ShopRecharge,
    [XShopManager.ShopType.Skin] = XFunctionManager.FunctionName.ShopCommon,
}

local ShopTypeDic = {
    [1] = XShopManager.ShopType.Common,
    [2] = XShopManager.ShopType.Points,
    [3] = XShopManager.ShopType.Skin,
    [4] = XShopManager.ShopType.Activity,
    [5] = XShopManager.ShopType.Recharge,
}

local PanelConfigs = {
    [XShopConfigs.ShowType.Normal] = {
        Class = XUiPanelItemList,
        Ui = "ItemList",
        UiPanel = "PanelItemList"
    },
    [XShopConfigs.ShowType.Fashion] = {
        Class = XUiPanelFashionList,
        Ui = "FashionList",
        UiPanel = "PanelFashionList"
    },
    [XShopConfigs.ShowType.CommanderDIY] = {
        Class = XUiPanelCommanderDIYList,
        Ui = "CommanderDIYList",
        UiPanel = "PanelDIYList"
    },
    [XShopConfigs.ShowType.GuildScene] = {
        Class = XUiPanelGuildGoodsList,
        Ui = "GuildGoodsList",
        UiPanel = "PanelGuildGoodsList"
    }
}

local ShopIndexDic = {
    [XShopManager.ShopType.Common] = 1,
    [XShopManager.ShopType.Points] = 2,
    [XShopManager.ShopType.Skin] = 3,
    [XShopManager.ShopType.Activity] = 4,
    [XShopManager.ShopType.Recharge] = 5,
}

local SelectType = {
    Suit = 2,
    Weapon = 3
}

-- 涂装商店下子页的配置
local skinShopGroupConfigs = {
    {
        ShopIds = { 501, 502 },
        SecondTagType = XShopManager.SecondTagType.Top,
    },
    {
        ShopIds = { 503, 504 },
        SecondTagType = XShopManager.SecondTagType.Mid,
    },
    {
        ShopIds = { 505, 506 },
        SecondTagType = XShopManager.SecondTagType.Btm,
    },
}

local SkinExchangeShopId = 110

function XUiShop:OnAwake()
    self.TabBtnGroupSelectIndex = nil
    self._MainUiShopTypeList = XShopConfigs.GetConfigValues("MainUiShopTypeList")
    self:InitAutoScript()
end

-- 跳转打开商店时configShopId为对应Id，其他情况为nil
function XUiShop:OnStart(typeId, cb, configShopId, screenId)
    if type(typeId) == "function" then
        cb = typeId
        typeId = nil
    end

    if typeId then
        self.Type = typeId
    else
        self.Type = XShopManager.ShopType.Common
    end

    self.cb = cb
    self.ConfigShopId = configShopId
    self.ScreenId = screenId

    self.AssetPanel = XUiPanelAsset.New(self, self.PanelAsset, XDataCenter.ItemManager.ItemId.FreeGem,
        XDataCenter.ItemManager.ItemId.ActionPoint, XDataCenter.ItemManager.ItemId.Coin)
    ---@type XUiPanelActivityAsset
    self.AssetActivityPanel = XUiPanelActivityAsset.New(self.PanelActivityAsset, self, nil, self)
    -- 实例化面板
    for _, config in pairs(PanelConfigs) do
        self[config.Ui] = config.Class.New(self[config.UiPanel], self, nil, nil, nil, true)
    end
    self.ShopPeriod = XUiPanelShopPeriod.New(self.PanelShopPeriod, self)
    self.RefreshTips = require("XUi/XUiShop/XUiShopRefreshTips").New(self.PanelSkillDetails)
    self.UiShopFashionDiscountActivity = XUiShopFashionDiscountActivity.New(self)

    self.PanelLists = {}
    for showType, config in pairs(PanelConfigs) do
        self.PanelLists[showType] = self[config.Ui]
    end

    self.AssetActivityPanel:HidePanel()
    for _, panel in pairs(self.PanelLists) do
        panel:HidePanel()
    end
    self.ShopPeriod:HidePanel()

    self.CallSerber = false
    self.BtnGoList = {}
    self.ShopTables = {}
    -- 按钮对象池: BtnPool[shopType][index] = uiButton, 跨类型切换时复用, 避免 Instantiate 堆积
    self.BtnPool = {}

    self.BtnFirst.gameObject:SetActiveEx(false)
    self.BtnSecond.gameObject:SetActiveEx(false)
    self.BtnExchange.gameObject:SetActiveEx(false)
    self.PanelFashionNone.gameObject:SetActiveEx(false)

    self.ScreenGroupIDList = {}
    self.ScreenNum = 1
    self.IsHasScreen = false
    self.SkinCurrencyFilterIndex = XShopManager.SkinCurrencyType.All
    self:_InitSkinCurrencyDropdown()
    self.RefreshBuyTime = 0

    self.TagBtnShopGroup = {}
    self.FilterResult = {}
    -- 页签配置条件红点状态缓存: [shopId] = boolean, 与服务端免费商品红点合并后显示
    self.TabConditionRedPointDic = {}
    XShopManager.ClearBaseInfoData()

    -- XShopManager.GetBaseInfo(function()
    --     self:SetShopBtn(self.Type)
    --     self:UpdateTog()
    -- end)

    self:SetTitleName(self.Type)

end

function XUiShop:OnEnable()
    XUiShop.Super.OnEnable(self)
    XShopManager.GetBaseInfo(function()
        self:SetShopBtn(self.Type)
        self:UpdateTog()
    end)
    XEventManager.AddEventListener(XEventId.EVENT_SHOP_ITEM_NOT_ENOUGH, self.OnShopItemNotEnough, self)
    XEventManager.AddEventListener(XEventId.EVENT_SHOP_FREE_GOODS_RED_POINT_UPDATE, self.OnFreeGoodsRedPointUpdate, self)
end

function XUiShop:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_SHOP_ITEM_NOT_ENOUGH, self.OnShopItemNotEnough, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SHOP_FREE_GOODS_RED_POINT_UPDATE, self.OnFreeGoodsRedPointUpdate, self)
end

function XUiShop:OnShopItemNotEnough(code, shopId, isHasCache)
    if isHasCache then
        if self.Type and self.Type == XShopManager.ShopType.Recharge then
            local isHasCharacterCoin = XDataCenter.ItemManager.CheckItemCountById(
                XDataCenter.ItemManager.ItemId.OptionalCharacterCoin, 1)
            local isHasEquipCoin = XDataCenter.ItemManager.CheckItemCountById(
                XDataCenter.ItemManager.ItemId.OptionalEquipCoin, 1)
            local isHasPartner = XDataCenter.ItemManager.CheckItemCountById(
                XDataCenter.ItemManager.ItemId.OptionalPartnerCoin, 1)

            if (shopId == XShopManager.RechargeShopType.CharacterShop and not isHasCharacterCoin) or
                (shopId == XShopManager.RechargeShopType.EquipShop and not isHasEquipCoin) or
                (shopId == XShopManager.RechargeShopType.PartnerShop and not isHasPartner) then
                self:UpdateInfo(shopId)
                return
            end
        end
        XUiManager.TipCode(code)
    else
        XUiManager.TipCode(code)
    end
end

-- auto
-- Automatic generation of code, forbid to edit
function XUiShop:InitAutoScript()
    self:AutoAddListener()
end

function XUiShop:GetAutoKey(uiNode, eventName)
    if not uiNode then
        return
    end
    return eventName .. uiNode:GetHashCode()
end

function XUiShop:AutoAddListener()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
    self.BtnMainUi:AddEventListener(handler(self, self.OnBtnMainUiClick))

    -- self.BtnScreenGroup.CallBack = function()
    --     self:OnBtnScreenGroupClick()
    -- end
    self.BtnScreenWords.onValueChanged:AddListener(function(index)
        self:OnBtnScreenWordsValueChanged(index)
    end)
    XUiHelper.RegisterClickEvent(self, self.BtnDetails, function()
        self.RefreshTips:Show()
    end)
    XUiHelper.RegisterClickEvent(self, self.BtnSwitch, function()
        self:OnBtnScreenSuitClick()
    end)
    self.BtnSwitch:ShowReddot(false)
    XUiHelper.RegisterClickEvent(self, self.BtnScreening, function()
        self:OnBtnScreenSuitClick()
    end)
    self.BtnFilterSuit:AddEventListener(handler(self, self.OpenSuitSelect))
    self.BtnFilterWeapon:AddEventListener(handler(self, self.OpenWeaponSelect))
    self.BtnFilter:AddEventListener(handler(self, self.OnBtnFilterClick))
    self.BtnExchange:AddEventListener(handler(self, self.OnBtnExchangeClick))

    self.BtnScreening:ShowReddot(false)
end

function XUiShop:OnBtnBackClick()
    self:Close()
    if self.cb then
        self.cb()
    end
    self.AssetActivityPanel:HidePanel()
    for _, panel in pairs(self.PanelLists) do
        panel:HidePanel()
    end
    self.ShopPeriod:HidePanel()
end

function XUiShop:OnBtnMainUiClick()
    XLuaUiManager.RunMain()
    self.AssetActivityPanel:HidePanel()
    for _, panel in pairs(self.PanelLists) do
        panel:HidePanel()
    end
    self.ShopPeriod:HidePanel()
end

function XUiShop:OnBtnScreenGroupClick()
    if self.ScreenGroupIDList and #self.ScreenGroupIDList > 0 then
        self.ScreenNum = self.ScreenNum + 1
        if self.ScreenNum > #self.ScreenGroupIDList then
            self.ScreenNum = 1
        end
    end
end

function XUiShop:OnDestroy()
    self.AssetActivityPanel:HidePanel()
    for _, panel in pairs(self.PanelLists) do
        panel:HidePanel()
    end
    self.ShopPeriod:HidePanel()
    self.UiShopFashionDiscountActivity:OnDestroy()
    self.UiShopFashionDiscountActivity = nil

end

function XUiShop:SetShopBtn(shopType)
    local btnList = nil

    if self.BtnOptionalShop then
        local isHasCharacterCoin = XDataCenter.ItemManager.CheckItemCountById(
            XDataCenter.ItemManager.ItemId.OptionalCharacterCoin, 1)
        local isHasEquipCoin = XDataCenter.ItemManager.CheckItemCountById(
            XDataCenter.ItemManager.ItemId.OptionalEquipCoin, 1)
        local isHasPartner = XDataCenter.ItemManager.CheckItemCountById(
            XDataCenter.ItemManager.ItemId.OptionalPartnerCoin, 1)
        local isOptionalOpen = isHasCharacterCoin or isHasEquipCoin or isHasPartner

        self.BtnOptionalShop.gameObject:SetActiveEx(isOptionalOpen)
        if not isOptionalOpen and shopType == XShopManager.ShopType.Recharge then
            shopType = XShopManager.ShopType.Common
        end
        btnList = {self.BtnEcerdayShop, self.BtnPointsShop, self.BtnSkinShop, self.BtnActivityShop,
            self.BtnOptionalShop}
    else
        btnList = {self.BtnEcerdayShop, self.BtnPointsShop, self.BtnSkinShop, self.BtnActivityShop}
    end

    self.ShopBtnGroup:Init(btnList, function(index)
        self:OnSelectedShopBtn(index)
    end)

    local showIndex = 0
    for index, btn in ipairs(btnList) do
        self:CheckBtnState(ShopTypeDic[index], btn)
        if btn.gameObject.activeSelf then
            showIndex = showIndex + 1
            btn:SetNameByGroup(2, string.format("%02d", showIndex))
        end
    end

    if shopType == XShopManager.ShopType.Common then
        self.ShopBtnGroup.gameObject:SetActiveEx(true)
        self.ShopBtnGroup:SelectIndex(ShopIndexDic[shopType])
    elseif shopType == XShopManager.ShopType.Activity then
        self.ShopBtnGroup.gameObject:SetActiveEx(true)
        self.ShopBtnGroup:SelectIndex(ShopIndexDic[shopType])
    elseif shopType == XShopManager.ShopType.Points then
        self.ShopBtnGroup.gameObject:SetActiveEx(true)
        self.ShopBtnGroup:SelectIndex(ShopIndexDic[shopType])
    elseif shopType == XShopManager.ShopType.Skin then
        self.ShopBtnGroup.gameObject:SetActiveEx(true)
        self.ShopBtnGroup:SelectIndex(ShopIndexDic[shopType])
    elseif self.BtnOptionalShop and shopType == XShopManager.ShopType.Recharge then
        self.ShopBtnGroup.gameObject:SetActiveEx(true)
        self.ShopBtnGroup:SelectIndex(ShopIndexDic[shopType])
    else
        self.ShopBtnGroup.gameObject:SetActiveEx(false)
    end
end

function XUiShop:CheckBtnState(shopType, btn)
    -- 检查功能是否开启
    local functionOpenId = ShopFunctionOpenIdDic[shopType]
    if XTool.IsNumberValidEx(functionOpenId) and not XFunctionManager.DetectionFunction(functionOpenId, true, true) then
        btn.gameObject:SetActiveEx(false)
        return
    end

    local togActlist = self:GetShopBaseInfoByTypeAndTag(shopType)
    if #togActlist <= 0 then
        btn.gameObject:SetActiveEx(false)
    end
end

function XUiShop:OnSelectedShopBtn(index)
    local shopType = ShopTypeDic[index]
    local functionOpenId = ShopFunctionOpenIdDic[shopType]
    if not XFunctionManager.DetectionFunction(functionOpenId) then
        return
    end

    if self.Type == shopType then
        return
    end

    local togActlist = self:GetShopBaseInfoByTypeAndTag(shopType)
    if #togActlist <= 0 then
        XUiManager.TipText("ShopIsNotOpen")
        self.ShopBtnGroup:SelectIndex(ShopIndexDic[self.Type])
        return
    end

    self.Type = shopType
    self:UpdateTog()
end

function XUiShop:UpdateTog()
    local shopId = self.ConfigShopId
    self.ConfigShopId = nil
    local infoList = self:GetShopBaseInfoByTypeAndTag(self.Type)
    local selectIndex = self.TabBtnGroupSelectIndex and self.TabBtnGroupSelectIndex[self.Type]
    local subGroupIndexMemo = 0

    if #infoList == 0 then
        self.Type = XShopManager.ShopType.Common
        infoList = self:GetShopBaseInfoByTypeAndTag(self.Type)
        selectIndex = self.TabBtnGroupSelectIndex and self.TabBtnGroupSelectIndex[self.Type]
    end

    -- 隐藏所有已创建页签(含其他类型), 当前类型在下方按需显示
    for _, pool in pairs(self.BtnPool) do
        for _, uiButton in pairs(pool) do
            uiButton.gameObject:SetActiveEx(false)
        end
    end

    -- 重建当前类型页签列表: 只含当前类型按钮, 交给 TabBtnGroup 管理
    -- index 全程使用"当前 infoList 的局部索引", 与 OnSelectedTog 收到的 index 一致
    self.BtnGoList = {}
    self.ShopTables = {}
    self.ShopIndex2IdDic = {}
    self.BtnPool[self.Type] = self.BtnPool[self.Type] or {}

    for index, info in ipairs(infoList) do
        local uiButton = self.BtnPool[self.Type][index]

        -- 一级页签: 记录其局部 index, 作为后续二级页签的 SubGroupIndex(新建/复用均需更新, 否则复用一级后新建的二级会取到错误分组)
        if info.SecondType == 0 then
            subGroupIndexMemo = index
        end

        -- 首次访问该页签时实例化, 之后从池中复用
        if not uiButton then
            local btn
            local subGroupIndex
            if info.SecondType == 0 then
                if info.IsHasSnd then
                    btn = CS.UnityEngine.Object.Instantiate(self.BtnFirstHasSnd)
                else
                    btn = CS.UnityEngine.Object.Instantiate(self.BtnFirst)
                end
                subGroupIndex = 0
            else
                local prefab = self.BtnSecondAll
                if info.SecondTagType == XShopManager.SecondTagType.Top then
                    prefab = self.BtnSecondTop
                elseif info.SecondTagType == XShopManager.SecondTagType.Mid then
                    prefab = self.BtnSecond
                elseif info.SecondTagType == XShopManager.SecondTagType.Btm then
                    prefab = self.BtnSecondBottom
                end
                btn = CS.UnityEngine.Object.Instantiate(prefab)
                subGroupIndex = subGroupIndexMemo
            end

            btn.transform:SetParent(self.TabBtnContent, false)
            uiButton = btn:GetComponent("XUiButton")
            uiButton.SubGroupIndex = subGroupIndex
            uiButton:SetName(info.Name)
            btn.gameObject.name = info.Id

            local shopDetail = XShopConfigs.GetShopDetailById(info.Id)
            if shopDetail and not XTool.IsTableEmpty(shopDetail.ShopBtnRedPointConditions) then
                local redPointArgs = { Id = info.Id, IsNeedFirstBluePoint = shopDetail.IsNeedFirstBluePoint }
                local conditionShopId = info.Id
                self:AddRedPointEvent(uiButton, function(_, count)
                    self.TabConditionRedPointDic[conditionShopId] = count >= 0
                    self:RefreshTabRedPoint(uiButton, conditionShopId)
                end, self, shopDetail.ShopBtnRedPointConditions, redPointArgs)
            end

            local isShowTag = XShopManager.CheckShopActivityPeriod(info.Id)
            uiButton:ShowTag(isShowTag)
            local tagObj = uiButton.TagObj
            if not XTool.UObjIsNil(tagObj) then
                local txObjg = tagObj:FindTransform("TxtTag")
                txObjg:GetComponent(typeof(CS.UnityEngine.UI.Text)).text = XUiHelper.GetText("UiShopBtnActivityTagName")
            end

            self.BtnPool[self.Type][index] = uiButton
        end

        uiButton.gameObject:SetActiveEx(true)
        self:RefreshTabRedPoint(uiButton, info.Id)
        table.insert(self.BtnGoList, uiButton)
        self.ShopTables[index] = info
        self.ShopIndex2IdDic[index] = info.Id
        self.TagBtnShopGroup[uiButton] = info

        if shopId and self:_IsShopInfoContainsId(info, shopId) then
            selectIndex = index
        end
    end

    if #infoList <= 0 then
        return
    end

    selectIndex = selectIndex or self:GetDefaultSelectIndex(infoList)
    self.TabBtnGroup:Init(self.BtnGoList, function(index)
        self:OnSelectedTog(index)
    end)
    self.TabBtnGroup:SelectIndex(selectIndex)
    local selectButton = self.BtnGoList[selectIndex]
    if shopId and selectButton then
        local scrollRect = self.TabBtnContent:GetComponentInParent(typeof(CS.UnityEngine.UI.ScrollRect))
        XUiHelper.ScrollTo(scrollRect, selectButton.transform)
    end
    self.UiShopFashionDiscountActivity:ResetDiscountActivityTag()
end

-- 页签红点 = 配置条件红点 or 免费商品红点(服务端下发)
function XUiShop:RefreshTabRedPoint(uiButton, shopId)
    local isShow = self.TabConditionRedPointDic[shopId] or XShopManager.CheckShopFreeGoodsRedPoint(shopId)
    uiButton:ShowReddot(isShow)
end

-- 服务端下发MainUiShopRedpointNotify后刷新当前类型的页签红点
function XUiShop:OnFreeGoodsRedPointUpdate()
    if XTool.IsTableEmpty(self.BtnGoList) then
        return
    end
    for index, uiButton in ipairs(self.BtnGoList) do
        local info = self.ShopTables[index]
        if info then
            self:RefreshTabRedPoint(uiButton, info.Id)
        end
    end
end

-- 默认选中页签(返回当前 infoList 的局部索引): Recharge 类型按持有代币优先定位, 其余类型取首个
function XUiShop:GetDefaultSelectIndex(infoList)
    if self.Type ~= XShopManager.ShopType.Recharge then
        return 1
    end

    -- 优先级: 装备 > 共鸣 > 角色
    local optionalCoinList = {
        { itemId = XDataCenter.ItemManager.ItemId.OptionalEquipCoin,     rechargeType = XShopManager.RechargeShopType.EquipShop },
        { itemId = XDataCenter.ItemManager.ItemId.OptionalPartnerCoin,   rechargeType = XShopManager.RechargeShopType.PartnerShop },
        { itemId = XDataCenter.ItemManager.ItemId.OptionalCharacterCoin, rechargeType = XShopManager.RechargeShopType.CharacterShop },
    }
    for _, data in ipairs(optionalCoinList) do
        if XDataCenter.ItemManager.CheckItemCountById(data.itemId, 1) then
            return self:GetRechargeTagIndex(infoList, data.rechargeType)
        end
    end
    return 2
end

function XUiShop:GetRechargeTagIndex(infoList, rechargeType)
    local index = 2

    for i = 1, #infoList do
        if infoList[i].Id == rechargeType then
            index = i
        end
    end

    return index
end

function XUiShop:SetTitleName(typeId)
    local isMainShop = typeId == XShopManager.ShopType.Common
        or typeId == XShopManager.ShopType.Points
        or typeId == XShopManager.ShopType.Skin
        or typeId == XShopManager.ShopType.Activity
    self.BtnTitle.gameObject:SetActiveEx(not isMainShop)  -- 非通过UiMain打开商店界面的情况

    local commonTypeData = XShopManager.GetShopTypeDataById(XShopManager.ShopType.Common)
    self.BtnEcerdayShop:SetNameByGroup(0, commonTypeData.TypeName)
    self.BtnEcerdayShop:SetNameByGroup(1, commonTypeData.Desc)

    local pointsTypeData = XShopManager.GetShopTypeDataById(XShopManager.ShopType.Points)
    self.BtnPointsShop:SetNameByGroup(0, pointsTypeData.TypeName)
    self.BtnPointsShop:SetNameByGroup(1, pointsTypeData.Desc)

    local skinTypeData = XShopManager.GetShopTypeDataById(XShopManager.ShopType.Skin)
    self.BtnSkinShop:SetNameByGroup(0, skinTypeData.TypeName)
    self.BtnSkinShop:SetNameByGroup(1, skinTypeData.Desc)

    local activityTypeData = XShopManager.GetShopTypeDataById(XShopManager.ShopType.Activity)
    self.BtnActivityShop:SetNameByGroup(0, activityTypeData.TypeName)
    self.BtnActivityShop:SetNameByGroup(1, activityTypeData.Desc)

    local typeData = XShopManager.GetShopTypeDataById(typeId)
    self.BtnTitle:SetNameByGroup(0, typeData.TypeName)
    self.BtnTitle:SetNameByGroup(1, typeData.Desc)
end

function XUiShop:ShowShop(shopId)
    -- 显示涂装商店因为存在多个shopId所以需要发GetFixedShopListRequest协议
    local skinShopIds = self:_GetSkinShopIds(shopId)
    if self.Type == XShopManager.ShopType.Skin and skinShopIds then
        XShopManager.GetShopInfoList(skinShopIds, function()
            self:UpdateInfo(shopId)
        end, shopId)
        return
    end

    XShopManager.GetShopInfo(shopId, function()
        self:UpdateInfo(shopId)
    end)
end

-- 显示商品信息
function XUiShop:OnSelectedTog(index)
    local shopId = self.ShopIndex2IdDic[index]
    if XTool.IsNumberValid(shopId) then
        local key = string.format("ShopTabFirstBluePoint_%s_%s", tostring(shopId), tostring(XPlayer.Id))
        XSaveTool.SaveData(key, true)

        local redPointKey = string.format("IsShopTabRedPoint%s", tostring(XPlayer.Id))
        if XSaveTool.GetData(redPointKey) == 1 then
            XSaveTool.SaveData(redPointKey, 0)
        end

        XEventManager.DispatchEvent(XEventId.EVENT_SHOP_TAB_BTN_RED_POINT_UPDATE)
    end
    self.TabBtnGroupSelectIndex = self.TabBtnGroupSelectIndex or {}
    self.TabBtnGroupSelectIndex[self.Type] = index
    shopId = self.ShopTables[index].Id
    if self.Type == XShopManager.ShopType.Skin and self.CurShopId ~= shopId then
        self.SkinCurrencyFilterIndex = XShopManager.SkinCurrencyType.All
        self.BtnScreenWords:SetValueWithoutNotify(self.SkinCurrencyFilterIndex)
    end
    self.LastShopId = self.CurShopId
    self.CurShopId = shopId
    self:ShowShop(shopId)
    self:_RefreshSkinExchange() -- 角色涂装商店要显示兑换涂装设计图的按钮
    self:PlayAnimation("AnimQieHuan")
end

function XUiShop:_IsCurrentCharacterSkinShop()
    return self.Type == XShopManager.ShopType.Skin
            and table.contains(skinShopGroupConfigs[1].ShopIds, self.CurShopId)
end


function XUiShop:_RefreshSkinExchange()
    self.BtnExchange.gameObject:SetActiveEx(false)
    self.BtnExchange:ShowReddot(false)
    -- 如果此时在涂装的角色涂装页面下，且ShapBase发了110这个设计图兑换商店（40级以下不会发），才会显示这个按钮
    if not self:_IsCurrentCharacterSkinShop()
            or not XShopManager.IsShopExist(SkinExchangeShopId) then
        return
    end

    XShopManager.GetShopInfo(SkinExchangeShopId, function()
        if not self:_IsCurrentCharacterSkinShop() then
            return
        end

        local goodsList = XShopManager.GetShopGoodsList(SkinExchangeShopId)
        local goodsData = goodsList[1]
        if not goodsData then
            return
        end

        local consume = goodsData.ConsumeList[1]
        if consume and not self._IsSkinExchangeCountListenerAdded then
            self._IsSkinExchangeCountListenerAdded = true
            XDataCenter.ItemManager.AddCountUpdateListener(consume.Id, function()
                self:_RefreshSkinExchangeCount()
            end, self.Ui)
        end

        self.BtnExchange.gameObject:SetActiveEx(true)
        self:_RefreshSkinExchangeCount()
    end)
end

function XUiShop:_RefreshSkinExchangeCount()
    local goodsData = XShopManager.GetShopGoodsList(SkinExchangeShopId)[1]
    if not goodsData then
        return
    end
    local consume = goodsData.ConsumeList[1]
    if consume then
        local itemCount = XDataCenter.ItemManager.GetCount(consume.Id)
        local canExchange = itemCount >= consume.Count
        local color = canExchange and CS.UnityEngine.Color.white
                or XUiHelper.Hexcolor2Color(CS.XGame.ClientConfig:GetString("ShopCanNotBuyColor"))
        self.BtnExchange:SetNameAndColorByGroup(0, tostring(itemCount), color)
        self.BtnExchange:ShowReddot(canExchange)
    end
end

function XUiShop:OnBtnExchangeClick()
    local goodsData = XShopManager.GetShopGoodsList(SkinExchangeShopId)[1]
    if not goodsData then
        return
    end

    local consume = goodsData.ConsumeList[1]
    if not consume then
        return
    end

    if XDataCenter.ItemManager.GetCount(consume.Id) < consume.Count then -- 草稿不足显示UiSkip
        XLuaUiManager.Open("UiSkip", consume.Id)
    else
        XLuaUiManager.Open("UiShopPopupExchange", self, SkinExchangeShopId, goodsData, function()
            self:_RefreshSkinExchangeCount()
        end, nil, nil, true)
    end
end

function XUiShop:OnBtnScreenWordsValueChanged(index)
    if self.Type == XShopManager.ShopType.Skin then
        self.SkinCurrencyFilterIndex = index
    end
    self:UpdateList(self.CurShopId, false)
end

function XUiShop:GetCurShopId()
    return self.CurShopId
end

-- 初始化列表
function XUiShop:UpdateInfo(shopId)
    self.ShopPeriod:HidePanel()
    self.ShopPeriod:ShowPanel(shopId)
    self:InitScreen(shopId)
    self:RefreshSelectFilter(shopId)
    self:UpdateList(shopId, false)

    self.UiShopFashionDiscountActivity:ResetDiscountActivityTime(shopId)
end

function XUiShop:InitScreen(shopId)
    self.BtnScreenGroup.gameObject:SetActiveEx(false)

    self.ScreenGroupIDList = XShopManager.GetShopScreenGroupIDList(shopId)
    if self.ScreenGroupIDList and #self.ScreenGroupIDList > 0 then
        self.IsHasScreen = true
        self.ScreenNum = #self.ScreenGroupIDList
        -- self.BtnScreenGroup.gameObject:SetActiveEx(#self.ScreenGroupIDList > 1)
    else
        self.IsHasScreen = false
    end
    self.PanelShaixuan.gameObject:SetActiveEx(self.IsHasScreen or self.Type == XShopManager.ShopType.Skin)
end

function XUiShop:_InitSkinCurrencyDropdown()
    self.BtnScreenWords:ClearOptions()
    local textKeys = {
        "FashionShopFilterAll",
        "FashionShopFilterRainbowCard",
        "FashionShopFilterBlueprint",
    }
    for _, textKey in ipairs(textKeys) do
        local option = Dropdown.OptionData()
        option.text = CS.XTextManager.GetText(textKey)
        self.BtnScreenWords.options:Add(option)
    end
    self.BtnScreenWords:SetValueWithoutNotify(self.SkinCurrencyFilterIndex)
    self.BtnScreenWords:RefreshShownValue()
end

function XUiShop:UpdateList(shopId, is4RequestRefresh)
    local isKeepOrder = os.clock() - self.RefreshBuyTime < 0.5 -- 刚购买之后0.5秒内的刷新, 不改变商品顺序
    if is4RequestRefresh then
        isKeepOrder = false
    end
    self.AssetActivityPanel:Refresh(XShopManager.GetShopShowIdList(shopId))
    local selectTag = nil
    if self.FilterResult[shopId] then
        selectTag = self.FilterResult[shopId].TagText
    end
    -- 先隐藏所有面板
    for _, panel in pairs(self.PanelLists) do
        panel:HidePanel()
    end
    -- 显示匹配的面板
    local shopShowTypeCfg = XShopConfigs.GetShopShowTypeTemplateById(shopId)
    local skinShopIds = self.Type == XShopManager.ShopType.Skin and self:_GetSkinShopIds(shopId)
    local skinCurrencyFilterIndex = skinShopIds and self.SkinCurrencyFilterIndex
    local panelList = shopShowTypeCfg and self.PanelLists[shopShowTypeCfg.ShowType]
            or self.PanelLists[XShopConfigs.ShowType.Normal]
    if skinShopIds then
        panelList:ShowScreenPanel(shopId, self.ScreenGroupIDList[self.ScreenNum], selectTag, isKeepOrder, skinShopIds,
            skinCurrencyFilterIndex)
    else
        panelList:ShowScreenPanel(shopId, self.ScreenGroupIDList[self.ScreenNum], selectTag, isKeepOrder)
    end
    local isFashionListEmpty = self.Type == XShopManager.ShopType.Skin
            and panelList == self.FashionList
            and XTool.IsTableEmpty(panelList.GoodsList)
    self.PanelFashionNone.gameObject:SetActiveEx(isFashionListEmpty)
    self:UpdateRefreshTips(shopId)
end

function XUiShop:GetScreenNotExistTips()
    if not XTool.IsNumberValid(self.ScreenId) then
        return ""
    end
    -- screenId 武器则为类型，意识则为套装Id
    if self.ScreenId <= XEnumConst.EQUIP.EQUIP_TYPE.FOOD then
        return XUiHelper.GetText("TypeWeapon")
    else
        return XUiHelper.GetText("TypeWafer")
    end
end

-- v1.29 商店优化
-- 在shop表里新增字段refreshtips，控制对应的商店页签倒计时旁是否显示刷新tips，以及tips文本内容，若填写内容则显示tips按钮以及点击按钮后显示配置文本，若未填写，则不显示按钮。
function XUiShop:UpdateRefreshTips(shopId)
    local refreshTips = XShopManager.GetShopShowRefreshTips(shopId)
    if refreshTips then
        self.BtnDetails.gameObject:SetActiveEx(true)
        self:UpdateRefreshTipsContent()
    else
        self.BtnDetails.gameObject:SetActiveEx(false)
        self.RefreshTips:Hide()
    end
end

function XUiShop:UpdateRefreshTipsContent()
    local refreshTips = XShopManager.GetShopShowRefreshTips(self.CurShopId)
    if refreshTips then
        self.RefreshTips:SetText(refreshTips)
    end
end

function XUiShop:UpdateBuy(data, cb, proxy, shopId, purchaseOptionList)
    local templateId = data.RewardGoods.TemplateId
    local arrangeType = XArrangeConfigs.GetType(templateId)
    local sceneId = arrangeType == XArrangeConfigs.Types.Background and templateId
            or XMVCA.XMainUiSkin:ExGetThemePackSceneIdByItemId(templateId)
    local isMainUiSkin = arrangeType == XArrangeConfigs.Types.MainUiSkin
    -- 主题包/场景进入场景详情，单独UI皮肤直接进入主界面预览
    if XTool.IsNumberValid(sceneId) or isMainUiSkin then
        purchaseOptionList = purchaseOptionList or {
            {
                ShopId = shopId or self.CurShopId,
                GoodsData = data,
            }
        }
        local sceneData = {
            ShopPurchaseOptionList = {},
        }
        sceneData.ShopBuyCb = function(currencyIndex, closeCb)
            local purchaseOption = sceneData.ShopPurchaseOptionList[currencyIndex]
            self:_BuySceneGoods(purchaseOption.ShopId, purchaseOption.GoodsData,
                    purchaseOption.ItemCount, cb, closeCb)
        end
        for _, purchaseOption in ipairs(purchaseOptionList) do
            local goodsData = purchaseOption.GoodsData
            local consume = goodsData.ConsumeList[1]
            local sales = 100
            local sortedKeys = {}
            for buyTimes in pairs(goodsData.OnSales) do
                table.insert(sortedKeys, buyTimes)
            end
            table.sort(sortedKeys)
            for _, buyTimes in ipairs(sortedKeys) do
                if goodsData.TotalBuyTimes >= buyTimes - 1 then
                    sales = goodsData.OnSales[buyTimes]
                end
            end
            local activityIsOpen = XShopManager.GetShopActivityIsOpen(purchaseOption.ShopId)
            local itemCount = activityIsOpen and goodsData.ActivityConsumeCount
                    or math.floor(consume.Count * sales / 100)
            table.insert(sceneData.ShopPurchaseOptionList, {
                ShopId = purchaseOption.ShopId,
                GoodsData = goodsData,
                ConsumeId = consume.Id,
                ItemCount = itemCount,
            })
        end
        if isMainUiSkin then
            sceneData.IsMainUiSkinPreview = true
            XMVCA.XMainUiSkin:ExSetPreviewMainUiSkinId(templateId)
            XDataCenter.PhotographManager.OpenScenePreview(
                    XDataCenter.PhotographManager.GetCurSceneId(),
                    "UiPurchaseSceneMainPreview", nil, sceneData)
        else
            XLuaUiManager.Open("UiPurchaseSceneTip", sceneId, nil, sceneData)
        end
    else
        XLuaUiManager.Open("UiShopPopupExchange", self, self.CurShopId, data, cb, nil, proxy, false)  -- 用7.0新的通用兑换界面
        self:PlayAnimation("AnimTanChuang")
    end
end

function XUiShop:_BuySceneGoods(shopId, goodsData, price, cb, closeCb)
    local consumeId = goodsData.ConsumeList[1].Id
    if goodsData.BuyTimesLimit > 0 and goodsData.TotalBuyTimes >= goodsData.BuyTimesLimit then
        XUiManager.TipText("ShopHaveNotBuyCount")
        return
    end
    if consumeId == XDataCenter.ItemManager.ItemId.HongKa then
        if not XDataCenter.ItemManager.CheckItemCountById(consumeId, price) then
            XUiManager.TipText("ShopItemHongKaNotEnough")
            local payCount = price - XDataCenter.ItemManager.GetCount(consumeId)
            XMVCA.XFashionSuit:OnMoneyNotEnough(XPurchaseConfigs.TabsConfig.Pay, nil, payCount)
            return
        end
    elseif consumeId == XDataCenter.ItemManager.ItemId.PaidGem then
        if not XDataCenter.ItemManager.CheckItemCountById(consumeId, price) then
            XUiManager.TipText("ShopItemPaidGemNotEnough")
            XLuaUiManager.Open("UiPurchase", XPurchaseConfigs.TabsConfig.HK)
            return
        end
    elseif not XDataCenter.ItemManager.CheckItemCountById(consumeId, price) then
        XLuaUiManager.Open("UiSkip", consumeId)
        return
    end

    local buy = function()
        XShopManager.BuyShop(shopId, goodsData.Id, 1, function()
            if cb then
                cb(1)
            end
            XUiManager.TipText("BuySuccess")
            self:RefreshBuy()
            closeCb()
        end)
    end
    XShopManager.OpenBuySecondConfirm(consumeId, price, 1, goodsData.RewardGoods.TemplateId, nil, buy)
end

function XUiShop:RefreshBuy(is4RequestRefresh)
    self.RefreshBuyTime = os.clock()
    self.AssetActivityPanel:Refresh(XShopManager.GetShopShowIdList(self.CurShopId))
    self.ShopPeriod:UpdateShopBuyInfo()
    self:UpdateList(self.CurShopId, is4RequestRefresh)
end

function XUiShop:GetShopBaseInfoByTypeAndTag(shopType)
    if shopType == XShopManager.ShopType.Common then
        local mergeArray = {}
        for _, sType in ipairs(self._MainUiShopTypeList) do
            local shopList = XShopManager.GetShopBaseInfoByTypeAndTag(tonumber(sType))
            for _, shopInfo in pairs(shopList) do
                -- 兑换设计图商店换了一种显示的方法，这里组按钮中不显示
                if shopInfo.Id ~= SkinExchangeShopId then
                    table.insert(mergeArray, shopInfo)
                end
            end
        end
        self:_MoveShopGroupToEnd(mergeArray, XShopManager.ShopSecondType.Decomposition)
        self:_MoveShopGroupToEnd(mergeArray, XShopManager.ShopSecondType.Exchange)
        return mergeArray
    elseif shopType == XShopManager.ShopType.Skin then
        return self:_GetSkinShopBaseInfoList()
    end
    return XShopManager.GetShopBaseInfoByTypeAndTag(shopType)
end

function XUiShop:_GetSkinShopBaseInfoList()
    local shopInfoDic = {}
    local shopInfoList = XShopManager.GetShopBaseInfoByTypeAndTag(XShopManager.ShopType.Skin)
    for _, shopInfo in ipairs(shopInfoList) do
        if not XShopManager.GetShopIsHide(shopInfo.Id) then
            shopInfoDic[shopInfo.Id] = shopInfo
        end
    end

    local result = {}
    for _, groupConfig in ipairs(skinShopGroupConfigs) do
        local visibleShopIds = {}
        local firstShopInfo
        for _, shopId in ipairs(groupConfig.ShopIds) do
            local shopInfo = shopInfoDic[shopId]
            if shopInfo then
                firstShopInfo = firstShopInfo or shopInfo
                table.insert(visibleShopIds, shopId)
            end
        end

        if firstShopInfo then
            -- 深拷贝去改写合并后的商店子页，不去改服务端下发的数据
            local displayInfo = XTool.Clone(firstShopInfo)
            displayInfo.ShopIds = visibleShopIds
            displayInfo.SecondTagType = groupConfig.SecondTagType
            table.insert(result, displayInfo)
        end
    end
    table.insert(result, 1, shopInfoDic[0])  -- key is 0 ,not index
    return result
end

-- 用来判断一个“合并后的页签”是否包含某个真实 ShopId
function XUiShop:_IsShopInfoContainsId(shopInfo, shopId)
    if not shopInfo or not XTool.IsNumberValid(shopId) then
        return false
    end
    return shopInfo.Id == shopId or table.contains(shopInfo.ShopIds or {}, shopId)
end

-- region v1.29 优化当前分解商店-意识商店的筛选功能
function XUiShop:IsShowSuitScreen(shopId)
    return XShopConfigs.IsShowSuitScreen(shopId)
end

function XUiShop:FindFirstSuitId()
    local shopItemList = self.ItemList.GoodsList
    for i = 1, #shopItemList do
        local templateId = shopItemList[i].RewardGoods.TemplateId
        if XArrangeConfigs.GetType(templateId) == XArrangeConfigs.Types.Wafer then
            return XMVCA.XEquip:GetEquipSuitId(templateId)
        end
    end
    return false
end

function XUiShop:GetSuitScreenDataProvider(ignoreOther)
    local dataProvider = {}
    local hasOther = false
    local groupId = XShopManager.ScreenType.SuitName
    local shopId = self.CurShopId
    local screenTagList = XShopManager.GetScreenTagListById(shopId, groupId)
    local tagScreenAll = XShopManager.GetTagScreenAll()
    local tagScreenOther = XShopManager.GetTagScreenOther()

    for _, v in pairs(screenTagList or {}) do
        if v.Text == tagScreenOther then
            hasOther = true
        else
            if v.Text ~= tagScreenAll then
                local goodsList = XShopManager.GetScreenGoodsListByTag(shopId, groupId, v.Text)
                if #goodsList > 0 then
                    local firstGood = goodsList[1]
                    local templateId = firstGood.RewardGoods.TemplateId
                    local suitId = XMVCA.XEquip:GetEquipSuitId(templateId)
                    dataProvider[#dataProvider + 1] = XMVCA.XEquip:GetSuitFilterProvider(v.Text, suitId)
                end
            end
        end
    end
    if ignoreOther == nil and hasOther then
        local other = {
            text = XShopManager.GetTagScreenOther(),
            icon = CS.XGame.ClientConfig:GetString("UiShopOthers"),
            description = CS.XTextManager.GetText("ShopOthersDescription" .. shopId)
        }
        table.insert(dataProvider, 1, other)
    end
    return dataProvider
end

-- endregion

-- region V4.1商店筛选逻辑
function XUiShop:OpenSuitSelect()
    local shopId = self.CurShopId
    if self.ScreenGroupIDList == nil then
        return
    end
    self.ScreenTagList = XShopManager.GetScreenTagListById(shopId, self.ScreenGroupIDList[self.ScreenNum])
    if self.ScreenTagList == nil then
        return
    end
    local allProvider = self:GetSuitScreenDataProvider(true)
    local dataProvider = {}
    local tagSet = {}
    for _, k in pairs(self.ScreenTagList) do
        tagSet[k.Text] = true
    end

    for _, v in pairs(allProvider) do
        if tagSet[v.text] then
            table.insert(dataProvider, v)
        end
    end

    local selectData = {}

    if self.FilterResult[shopId] ~= nil then
        for i = 1, #dataProvider do
            local data = dataProvider[i]
            if data.text == self.FilterResult[shopId].TagText then
                selectData.WaferData = data
                break
            end
        end
        selectData.TagId = self.FilterResult[shopId].TagId
    end

    XLuaUiManager.Open('UiShopWaferSelect', selectData, dataProvider, function(data)
        self:CloseSuitSelect(shopId, data)
    end)
end

function XUiShop:CloseSuitSelect(shopId, data)
    self.FilterResult[shopId] = {}
    self.FilterResult[shopId].TagId = data.TagId
    if data.WaferData then
        self.FilterResult[shopId].TagText = data.WaferData.text
    else
        self.FilterResult[shopId].TagText = CS.XTextManager.GetText("ScreenAll")
    end
    self:UpdateList(shopId, false)
    self:RefreshSelectFilter(shopId)
end

function XUiShop:OnBtnScreenSuitClick()
    local shopId = self.CurShopId

    local dataProvider = self:GetSuitScreenDataProvider(true)
    local selectData = {}
    if self.FilterResult[shopId] then
        selectData.TagId = self.FilterResult[shopId].TagId
    end
    if self.FilterResult[shopId] ~= nil then
        for i = 1, #dataProvider do
            local data = dataProvider[i]
            if data.text == self.FilterResult[shopId].TagId then
                selectData.WaferData = data
                break
            end
        end
    end
    XLuaUiManager.Open('UiShopWaferSelect', selectData, dataProvider, function(data)
        self:CloseSuitSelect(shopId, data)
    end)
end

function XUiShop:OpenWeaponSelect()
    local shopId = self.CurShopId
    if self.ScreenGroupIDList == nil then
        return
    end
    local screenGroupCfg = XShopConfigs.GetShopScreenGroupTemplate()[self.ScreenGroupIDList[self.ScreenNum]]

    local goodsList = XShopManager.GetShopGoodsList(self.CurShopId, true, true)
    local dataProvider = {}
    local dataProviderMap = {}
    local weaponNameMap = {}
    -- 获取商品里对应的角色Id
    if not XTool.IsTableEmpty(goodsList) then
        for i, goods in pairs(goodsList) do
            if not XMVCA.XEquip:CheckTemplateIdIsEquip(goods.RewardGoods.TemplateId) then
                goto continue
            end
            local characterId = XMVCA.XEquip:GetEquipRecommendCharacterId(goods.RewardGoods.TemplateId)

            dataProviderMap[characterId] = XMVCA.XEquip:GetEquipType(goods.RewardGoods.TemplateId)
            dataProvider[#dataProvider + 1] = {
                characterId = characterId
            }

            for j, id in pairs(screenGroupCfg.ScreenID) do
                if dataProviderMap[characterId] == id then
                    weaponNameMap[characterId] = screenGroupCfg.ScreenName[j]
                    break
                end
            end
            ::continue::
        end
    end
    local selectData = nil
    if self.FilterResult[shopId] then
        selectData = {
            selectId = self.FilterResult[shopId].TagId,
            careerTags = self.FilterResult[shopId].CareerTags,
            elementTags = self.FilterResult[shopId].ElementTags,
            weaponData = self.FilterResult[shopId].TagText
        }
    else
        selectData = {}
    end

    XLuaUiManager.Open('UiShopFashionFilter', selectData, dataProvider, function(resultData)
        self:CloseFashionSelect(resultData, function()
            if screenGroupCfg then
                for i, id in pairs(screenGroupCfg.ScreenID) do
                    if dataProviderMap[resultData.selectId] == id then
                        self.FilterResult[shopId].TagText = screenGroupCfg.ScreenName[i]
                        break
                    end
                end
            end
        end)
    end, weaponNameMap)
end

function XUiShop:CloseFashionSelect(closeData, cb)
    local shopId = self.CurShopId
    if closeData ~= nil then
        self.FilterResult[shopId] = {}
        self.FilterResult[shopId].CareerTags = closeData.careerTags
        self.FilterResult[shopId].ElementTags = closeData.elementTags
        self.FilterResult[shopId].TagId = closeData.selectId
        if cb then
            cb()
        end
    else
        self.FilterResult[shopId] = nil
    end
    self:UpdateList(shopId, false)
    self:RefreshSelectFilter(shopId)
end

function XUiShop:OnBtnFilterClick()
    local shopId = self.CurShopId
    -- 将selectTag转成characterId
    local screenGroupCfg = XShopConfigs.GetShopScreenGroupTemplate()[self.ScreenGroupIDList[self.ScreenNum]]
    local characterId = nil
    if screenGroupCfg and self.FilterResult[shopId] then
        for i, name in pairs(screenGroupCfg.ScreenName) do
            if self.FilterResult[shopId].TagId == name then
                characterId = screenGroupCfg.ScreenID[i]
                break
            end
        end
    end
    local goodsList
    local skinShopIds = self.Type == XShopManager.ShopType.Skin and self:_GetSkinShopIds(shopId)
    if skinShopIds then
        goodsList = XShopManager.GetSkinShopGoodsList(skinShopIds, nil, nil, true)
    else
        goodsList = XShopManager.GetShopGoodsList(shopId, true, true)
    end
    local dataProvider = {}
    -- 获取商品里对应的角色Id
    if not XTool.IsTableEmpty(goodsList) then
        for i, goods in pairs(goodsList) do
            local goodsData = skinShopIds and goods[1].GoodsData or goods
            local characterId = XDataCenter.FashionManager.GetCharacterId(goodsData.RewardGoods.TemplateId)
            dataProvider[#dataProvider + 1] = {
                characterId = characterId
            }
        end
    end
    local selectData = nil
    if self.FilterResult[shopId] then
        selectData = {
            selectId = characterId,
            careerTags = self.FilterResult[shopId].CareerTags,
            elementTags = self.FilterResult[shopId].ElementTags,
            weaponData = self.FilterResult[shopId].TagText
        }
    else
        selectData = {}
    end

    XLuaUiManager.Open('UiShopFashionFilter', selectData, dataProvider, function(resultData)
        self:CloseFashionSelect(resultData, function()
            if screenGroupCfg then
                for i, id in pairs(screenGroupCfg.ScreenID) do
                    if resultData.selectId == id then
                        self.FilterResult[shopId].TagText = screenGroupCfg.ScreenName[i]
                        break
                    end
                end
            end
        end)
    end)
end

function XUiShop:RefreshSelectFilter(shopId)
    self.BtnFilterSuit.gameObject:SetActiveEx(false)
    self.BtnFilterWeapon.gameObject:SetActiveEx(false)
    self.BtnFilter.gameObject:SetActiveEx(false)
    self.BtnSwitch.gameObject:SetActiveEx(false)
    self.BtnScreening.gameObject:SetActiveEx(false)
    self.BtnScreenWords.gameObject:SetActiveEx(false)
    for id, _ in pairs(self.FilterResult) do
        if id ~= shopId then
            self.FilterResult[id] = nil
        end
    end
    if self.Type == XShopManager.ShopType.Skin and self:_GetSkinShopIds(shopId) then
        self.BtnScreenWords:SetValueWithoutNotify(self.SkinCurrencyFilterIndex)
        self.BtnScreenWords:RefreshShownValue()
        self.BtnScreenWords.gameObject:SetActiveEx(true)
        if self:_IsCurrentCharacterSkinShop() then
            self.BtnFilter.gameObject:SetActiveEx(true)
            local isFilter = self.FilterResult[shopId] and XTool.IsNumberValid(self.FilterResult[shopId].TagId)
            self.BtnFilter:SetButtonState(isFilter and CS.UiButtonState.Select or CS.UiButtonState.Normal)
        end
        return
    end
    if self.ScreenGroupIDList == nil then
        return
    end
    self.ScreenTagList = XShopManager.GetScreenTagListById(self.CurShopId, self.ScreenGroupIDList[self.ScreenNum])

    if self.ScreenTagList == nil then
        return
    end
    if self.ScreenGroupIDList[self.ScreenNum] == SelectType.Weapon then
        self.BtnFilterWeapon.gameObject:SetActiveEx(true)
        if not self.FilterResult[shopId] then
            self.BtnFilterWeapon:SetName(CS.XTextManager.GetText("ScreenAll"))
        else
            self.BtnFilterWeapon:SetName(self.FilterResult[shopId].TagText or CS.XTextManager.GetText("ScreenAll"))
        end
    elseif self.ScreenGroupIDList[self.ScreenNum] == SelectType.Suit then
        local currentSuitBtn = nil
        if self:IsShowSuitScreen(shopId) then
            local tagOfOthers = XShopManager.GetTagScreenOther()
            local others = XShopManager.GetScreenGoodsListByTagEx(shopId, self.ScreenNum, tagOfOthers)
            if others and #others > 0 then
                self.BtnSwitch.gameObject:SetActiveEx(false)
                self.BtnScreening.gameObject:SetActiveEx(true)
                self.BtnFilterSuit.gameObject:SetActiveEx(false)
                currentSuitBtn = self.BtnScreening
            else
                self.BtnSwitch.gameObject:SetActiveEx(true)
                self.BtnScreening.gameObject:SetActiveEx(false)
                self.BtnFilterSuit.gameObject:SetActiveEx(false)
                currentSuitBtn = self.BtnSwitch
            end
        else
            self.BtnSwitch.gameObject:SetActiveEx(false)
            self.BtnScreening.gameObject:SetActiveEx(false)
            self.BtnFilterSuit.gameObject:SetActiveEx(true)
            currentSuitBtn = self.BtnFilterSuit
        end
        if currentSuitBtn then
            if not self.FilterResult[shopId] then
                currentSuitBtn:SetName(CS.XTextManager.GetText("ScreenAll"))
            else
                currentSuitBtn:SetName(self.FilterResult[shopId].TagText)
            end
        end
    else
        self.BtnFilter.gameObject:SetActiveEx(true)
        local isFilter = self.FilterResult[shopId] and XTool.IsNumberValid(self.FilterResult[shopId].TagId)
        self.BtnFilter:SetButtonState(isFilter and CS.UiButtonState.Select or CS.UiButtonState.Normal)
    end


end

-- 这里改变商店子页的排序不能靠改表，因为102,103,301单独作为一个type拼接在type1的后面
-- 无法依靠改表SecondType来调序，同时，也不应该为了调序而新增type，故客户端做额外处理
function XUiShop:_MoveShopGroupToEnd(shopList, secondType)
    local groupStartIndex
    local groupEndIndex

    for index, shopInfo in ipairs(shopList) do
        if shopInfo.SecondType == secondType then
            -- 父页签由客户端插入，位于第一个子商店之前
            local groupTitle = shopList[index - 1]
            if not groupTitle or groupTitle.Id ~= 0 or not groupTitle.IsHasSnd then
                return
            end

            -- 获取当前 SecondType 对应的完整分组范围（包含父页签）
            groupStartIndex = index - 1
            groupEndIndex = index
            for nextIndex = index + 1, #shopList do
                if shopList[nextIndex].SecondType ~= secondType then
                    break
                end
                groupEndIndex = nextIndex
            end
            break
        end
    end

    if not groupStartIndex then
        return
    end

    -- 将整个分组移动到列表末尾
    local moveCount = groupEndIndex - groupStartIndex + 1
    for _ = 1, moveCount do
        table.insert(shopList, table.remove(shopList, groupStartIndex))
    end
end

function XUiShop:_GetSkinShopIds(shopId)
    for _, shopInfo in ipairs(self.ShopTables) do
        if self:_IsShopInfoContainsId(shopInfo, shopId) then
            return shopInfo.ShopIds
        end
    end
end

-- endregion

return XUiShop
