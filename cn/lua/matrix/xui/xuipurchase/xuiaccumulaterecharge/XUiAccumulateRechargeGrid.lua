local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

local Pairs = pairs

---新奖励组节点(下标 = 奖励组配置 ExtraPayRewardIds 的下标 = 节点后缀数字；下标 1 对应无后缀的旧 New 节点)
---@class XUiAccumulateRechargeExtraRewardNodes
---@field SmallGrid UnityEngine.RectTransform 小奖格子模板(按奖励份数实例化)
---@field SmallContent UnityEngine.RectTransform 小奖格子容器
---@field BigGrid UnityEngine.RectTransform 大奖格子节点

---@class XUiAccumulateRechargeGrid : XUiNode
---@field TxtRewareTitle UnityEngine.UI.Text
---@field BtnReceiveHave UnityEngine.RectTransform
---@field BtnTcanchaungBlue XUiComponent.XUiButton
---@field RewardOldContent UnityEngine.RectTransform
---@field BigOldRewardGrid UnityEngine.RectTransform
---@field SmallOldRewardGrid UnityEngine.RectTransform
---@field BigNewRewardGrid UnityEngine.RectTransform
---@field RewardNewContent UnityEngine.RectTransform
---@field SmallNewRewardGrid UnityEngine.RectTransform
---@field BigNewRewardGrid2 UnityEngine.RectTransform
---@field RewardNewContent2 UnityEngine.RectTransform
---@field SmallNewRewardGrid2 UnityEngine.RectTransform
---@field BigNewRewardGrid3 UnityEngine.RectTransform
---@field RewardNewContent3 UnityEngine.RectTransform
---@field SmallNewRewardGrid3 UnityEngine.RectTransform
local XUiAccumulateRechargeGrid = XClass(XUiNode, "XUiAccumulateRechargeGrid")

--region 生命周期
function XUiAccumulateRechargeGrid:OnStart()
    self._RewardGridList = self._RewardGridList or {}
    self._NormalBigGrid = self._NormalBigGrid
    self._Data = self._Data
    ---@type table<number, XUiAccumulateRechargeExtraRewardNodes> 新奖励组节点表(下标 = 节点后缀数字)
    self._ExtraRewardNodes = self._ExtraRewardNodes or {}
    ---@type table<number, XUiGridCommon[]> 新奖励各组小奖格子(下标 = 节点后缀数字)
    self._ExtraRewardGridLists = self._ExtraRewardGridLists or {}
    ---@type table<number, XUiGridCommon> 新奖励各组大奖格子(下标 = 节点后缀数字)
    self._ExtraBigGrids = self._ExtraBigGrids or {}
    
    self:_RegisterButtonClicks()
    self:_InitExtraRewardNodes()

    --格子模板本身不显示，格子按奖励份数实例化
    self.SmallOldRewardGrid.gameObject:SetActiveEx(false)

    for _, nodes in Pairs(self._ExtraRewardNodes) do
        nodes.SmallGrid.gameObject:SetActiveEx(false)
    end
end

--endregion

--region 按钮事件
function XUiAccumulateRechargeGrid:OnBtnTcanchaungBlueClick()
    if not self._Data then
        return
    end

    if self._Data.State == XPurchaseConfigs.PurchaseRewardAddState.Geted and
        self._Data.ExtraState == XPurchaseConfigs.PurchaseRewardAddState.Geted then
        return
    end

    local payId = XDataCenter.PurchaseManager.GetAccumulatePayId()

    XDataCenter.PurchaseManager.GetAccumulatePayReq(payId, self._Data.Id)
end

--endregion
---@param data { Id : number, State : number, ExtraState : number }
function XUiAccumulateRechargeGrid:Refresh(data)
    if not data then
        return
    end

    self._Data = data

    local itemConfig = XPurchaseConfigs.GetAccumulateRewardConfigById(data.Id)

    if not itemConfig then
        return
    end

    local money = itemConfig.Money
    local isNormalReceive = data.State == XPurchaseConfigs.PurchaseRewardAddState.Geted
    local isExtraReceive = data.ExtraState == XPurchaseConfigs.PurchaseRewardAddState.Geted

    if data.State == XPurchaseConfigs.PurchaseRewardAddState.Geted and
        data.ExtraState == XPurchaseConfigs.PurchaseRewardAddState.Geted then
        self.BtnTcanchaungBlue.gameObject:SetActiveEx(false)
        self.BtnReceiveHave.gameObject:SetActiveEx(true)
    else
        self.BtnTcanchaungBlue.gameObject:SetActiveEx(true)
        self.BtnReceiveHave.gameObject:SetActiveEx(false)

        if data.State == XPurchaseConfigs.PurchaseRewardAddState.CanGet or
            data.ExtraState == XPurchaseConfigs.PurchaseRewardAddState.CanGet then
            self.BtnTcanchaungBlue:SetButtonState(XUiButtonState.Normal)
        else
            self.BtnTcanchaungBlue:SetButtonState(XUiButtonState.Disable)
        end
    end

    self:_RefreshNormalSmallReward(itemConfig.SmallRewardId, isNormalReceive)
    self:_RefreshNormalBigReward(itemConfig.BigRewardId, isNormalReceive)
    self:_RefreshExtraRewardGroups(itemConfig.ExtraPayRewardIds, isExtraReceive)

    self.TxtRewareTitle.text = XUiHelper.GetText("AccumulateMonyDes", money)
end

--region 私有方法
function XUiAccumulateRechargeGrid:_RegisterButtonClicks()
    --在此处注册按钮事件
    XUiHelper.RegisterClickEvent(self, self.BtnTcanchaungBlue, self.OnBtnTcanchaungBlueClick, true)
end

---登记新奖励组节点(下标即节点后缀数字)。节点不存在则跳过，以适配不同宽度规格的预制
function XUiAccumulateRechargeGrid:_InitExtraRewardNodes()
    self:_RegisterExtraRewardNode(1, self.SmallNewRewardGrid, self.RewardNewContent, self.BigNewRewardGrid)
    self:_RegisterExtraRewardNode(2, self.SmallNewRewardGrid2, self.RewardNewContent2, self.BigNewRewardGrid2)
    self:_RegisterExtraRewardNode(3, self.SmallNewRewardGrid3, self.RewardNewContent3, self.BigNewRewardGrid3)
end

---@param groupIndex number 奖励组下标(= 节点后缀数字)
---@param smallGrid UnityEngine.RectTransform 小奖格子模板
---@param smallContent UnityEngine.RectTransform 小奖格子容器
---@param bigGrid UnityEngine.RectTransform 大奖格子节点
function XUiAccumulateRechargeGrid:_RegisterExtraRewardNode(groupIndex, smallGrid, smallContent, bigGrid)
    if not smallGrid or not smallContent or not bigGrid then
        return
    end

    ---@type XUiAccumulateRechargeExtraRewardNodes
    self._ExtraRewardNodes[groupIndex] = {
        SmallGrid = smallGrid,
        SmallContent = smallContent,
        BigGrid = bigGrid,
    }
    self._ExtraRewardGridLists[groupIndex] = {}
end

function XUiAccumulateRechargeGrid:_RefreshNormalSmallReward(rewardId, isReceive)
    self:_RefreshSmallReward(self._RewardGridList, rewardId, self.SmallOldRewardGrid, self.RewardOldContent,
        isReceive)
end

---按奖励组配置数组同步设置各组新奖励显示：配置有奖励且后缀节点存在才显示，各组共用同一领取状态
---@param extraRewardIds number[]|nil 奖励组配置 XTableAccumulatedPayReward.ExtraPayRewardIds(下标即节点后缀数字)
---@param isReceive boolean 新奖励是否已领取
function XUiAccumulateRechargeGrid:_RefreshExtraRewardGroups(extraRewardIds, isReceive)
    local rewardGroupIds = extraRewardIds or table.empty

    for groupIndex, nodes in Pairs(self._ExtraRewardNodes) do
        local extraConfig = XPurchaseConfigs.GetAccumulateExtraRewardConfigById(rewardGroupIds[groupIndex])

        if extraConfig then
            isReceive = XDataCenter.PurchaseManager.AccumulateExtraRewardGeted(extraConfig.Id)
            
            nodes.SmallContent.gameObject:SetActiveEx(true)
            nodes.BigGrid.gameObject:SetActiveEx(true)
            self:_RefreshSmallReward(self._ExtraRewardGridLists[groupIndex], extraConfig.ExtraSmallRewardId,
                nodes.SmallGrid, nodes.SmallContent, isReceive)
            self:_RefreshExtraBigReward(groupIndex, extraConfig.ExtraBigRewardId, nodes.BigGrid, isReceive)
        else
            self:_HideExtraRewardGroup(groupIndex, nodes)
        end
    end
end

---@param groupIndex number 奖励组下标(= 节点后缀数字)
---@param nodes XUiAccumulateRechargeExtraRewardNodes
function XUiAccumulateRechargeGrid:_HideExtraRewardGroup(groupIndex, nodes)
    local gridList = self._ExtraRewardGridLists[groupIndex]

    for index = 1, #gridList do
        gridList[index].GameObject:SetActiveEx(false)
    end

    nodes.SmallContent.gameObject:SetActiveEx(false)
    nodes.BigGrid.gameObject:SetActiveEx(false)
end

function XUiAccumulateRechargeGrid:_RefreshSmallReward(gridList, rewardId, uiObject, content, isReceive)
    if not XTool.IsNumberValid(rewardId) then
        for index = 1, #gridList do
            gridList[index].GameObject:SetActiveEx(false)
        end

        return
    end

    local rewards = XRewardManager.GetRewardList(rewardId)

    if not rewards then
        for index = 1, #gridList do
            gridList[index].GameObject:SetActiveEx(false)
        end

        return
    end

    local rewardCount = #rewards

    for index = 1, rewardCount do
        local grid = gridList[index]

        if not grid then
            local ui = XUiHelper.Instantiate(uiObject, content)

            grid = self:_CreateRewardGrid(ui)
            gridList[index] = grid
        end

        grid.GameObject:SetActiveEx(true)
        grid:Refresh(rewards[index])
        grid.PanelReceived.gameObject:SetActiveEx(isReceive)
        grid:SetNameplateEffectActive(not isReceive)
    end

    for index = rewardCount + 1, #gridList do
        gridList[index].GameObject:SetActiveEx(false)
    end
end

function XUiAccumulateRechargeGrid:_RefreshNormalBigReward(rewardId, isReceive)
    local rewards = XRewardManager.GetRewardList(rewardId)

    if not self._NormalBigGrid then
        self._NormalBigGrid = self:_CreateRewardGrid(self.BigOldRewardGrid)
    end
    if rewards and rewards[1] then
        self._NormalBigGrid:Refresh(rewards[1])
        self._NormalBigGrid.PanelReceived.gameObject:SetActiveEx(isReceive)
        self._NormalBigGrid:SetNameplateEffectActive(not isReceive)
    end
end

---@param groupIndex number 奖励组下标(= 节点后缀数字)
---@param rewardId number
---@param bigGridNode UnityEngine.RectTransform
---@param isReceive boolean
function XUiAccumulateRechargeGrid:_RefreshExtraBigReward(groupIndex, rewardId, bigGridNode, isReceive)
    local bigGrid = self._ExtraBigGrids[groupIndex]

    if not bigGrid then
        bigGrid = self:_CreateRewardGrid(bigGridNode)
        self._ExtraBigGrids[groupIndex] = bigGrid
    end

    local rewards

    if XTool.IsNumberValid(rewardId) then
        rewards = XRewardManager.GetRewardList(rewardId)
    end

    local reward = rewards and rewards[1]

    bigGrid.GameObject:SetActiveEx(reward ~= nil)

    if not reward then
        return
    end

    bigGrid:Refresh(reward)
    bigGrid.PanelReceived.gameObject:SetActiveEx(isReceive)
    bigGrid:SetNameplateEffectActive(not isReceive)
end

function XUiAccumulateRechargeGrid:_CreateRewardGrid(ui)
    --本实例可能挂在尺寸父节点下，往上找到真正的界面
    local grid = XUiGridCommon.New(self:GetRootLuaUI(), ui)

    XTool.InitUiObject(grid)
    grid.ButtonClick.CallBack = Handler(grid, grid.OnBtnClickClick)
    grid.PanelReceived = grid.Transform:Find("PanelReceived")

    return grid
end

--endregion

return XUiAccumulateRechargeGrid
