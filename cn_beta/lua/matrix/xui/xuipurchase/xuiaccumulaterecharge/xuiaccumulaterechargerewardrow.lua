local XUiAccumulateRechargeGrid = require("XUi/XUiPurchase/XUiAccumulateRecharge/XUiAccumulateRechargeGrid")

local TableInsert = table.insert
local Pairs = pairs

---累充奖励一行的根节点：整合不同尺寸的行结构，按奖励组数切换用哪一个
---尺寸父节点还没接进来时(和 XDynamicTableIrregular 未同时启用)，行根节点自己就是改造前的完整一行，行为不变
---@class XUiAccumulateRechargeRewardRow : XUiNode
---@field PanelReward UnityEngine.RectTransform 尺寸父节点：仅新旧奖励(旧组 + 无后缀新奖励组)
---@field PanelReward3 UnityEngine.RectTransform 尺寸父节点：新旧奖励 + 后缀 2 新奖励组
---@field PanelReward4 UnityEngine.RectTransform 尺寸父节点：新旧奖励 + 后缀 2、3 新奖励组
local XUiAccumulateRechargeRewardRow = XClass(XUiNode, "XUiAccumulateRechargeRewardRow")

--region 生命周期
---状态写在 OnStart 里：实例可能建在已激活的节点上，那时 OnStart 会先于 Ctor 跑，装在 Ctor 里的状态反而取不到
function XUiAccumulateRechargeRewardRow:OnStart()
    ---@type table<number, XUiAccumulateRechargeGrid> 尺寸父节点表(下标 = 该规格能放下的奖励组总数)
    self._RewardPanels = {}
    ---@type number[] 已接入的尺寸父节点下标(按登记顺序，升序)
    self._RewardPanelIndexes = {}
    ---@type number 当前显示的尺寸父节点下标(0 = 尚未切换)
    self._CurrentPanelIndex = 0
    ---@type XUiAccumulateRechargeGrid|nil 行根节点自己就是整行时的行内容实例
    self._RowGrid = nil

    self:_InitRewardPanels()

    if XTool.IsTableEmpty(self._RewardPanels) then
        --尺寸父节点还没接进来：行根节点自己就是完整的一行
        self._RowGrid = XUiAccumulateRechargeGrid.New(self.Transform, self)
        return
    end

    --由 Refresh 按奖励组数挑，挑之前先全部收起
    for _, rowGrid in Pairs(self._RewardPanels) do
        rowGrid:Close()
    end
end

--endregion

---@param data XUiAccumulateRechargeRewardData 见 XUiAccumulateRecharge.lua
function XUiAccumulateRechargeRewardRow:Refresh(data)
    if not data then
        return
    end

    if self._RowGrid then
        self._RowGrid:Refresh(data)
        return
    end

    local itemConfig = XPurchaseConfigs.GetAccumulateRewardConfigById(data.Id)

    if not itemConfig then
        --缺配置时和改造前一样：喂给当前变体(行内容自己会提前返回，画面留上一次的)，只是不重挑尺寸
        local currentGrid = self._RewardPanels[self._CurrentPanelIndex]

        if currentGrid then
            currentGrid:Refresh(data)
        end

        return
    end

    local panelIndex = self:_GetRewardPanelIndex(self:_GetNeededRewardCount(itemConfig.ExtraPayRewardIds))
    local isPanelChanged = panelIndex ~= self._CurrentPanelIndex

    self._CurrentPanelIndex = panelIndex

    for index, rowGrid in Pairs(self._RewardPanels) do
        if index == panelIndex then
            rowGrid:Open()
        else
            rowGrid:Close()
        end
    end

    local rowGrid = self._RewardPanels[panelIndex]

    if rowGrid then
        rowGrid:Refresh(data)
    end

    --切了尺寸行宽就变了，等行内容铺完格子再重建布局
    if isPanelChanged then
        self:_RefreshLayout()
    end
end

--region 私有方法
---登记尺寸父节点：下标 = 该规格能放下的奖励组总数(1 = 仅新旧奖励，2 = 多后缀 2 组，3 = 多后缀 2、3 组)
function XUiAccumulateRechargeRewardRow:_InitRewardPanels()
    self:_RegisterRewardPanel(1, self.PanelReward)
    self:_RegisterRewardPanel(2, self.PanelReward3)
    self:_RegisterRewardPanel(3, self.PanelReward4)
end

---尺寸父节点是完整的一行结构，用行内容的类各实例化一份；节点不存在则跳过，以适配还没改造的预制
---@param panelIndex number 尺寸父节点下标
---@param panelNode UnityEngine.RectTransform|nil 尺寸父节点
function XUiAccumulateRechargeRewardRow:_RegisterRewardPanel(panelIndex, panelNode)
    if not panelNode then
        return
    end

    self._RewardPanels[panelIndex] = XUiAccumulateRechargeGrid.New(panelNode, self)
    TableInsert(self._RewardPanelIndexes, panelIndex)
end

---需要的奖励组总数(下标即节点后缀数字)；没有有效奖励组时按 1 算，即只有旧组 + 无后缀新奖励组
---@param extraRewardIds number[]|nil 奖励组配置 XTableAccumulatedPayReward.ExtraPayRewardIds
---@return number
function XUiAccumulateRechargeRewardRow:_GetNeededRewardCount(extraRewardIds)
    local rewardGroupIds = extraRewardIds or table.empty
    local rewardCount = 1

    for groupIndex = 1, #rewardGroupIds do
        if XPurchaseConfigs.GetAccumulateExtraRewardConfigById(rewardGroupIds[groupIndex]) then
            rewardCount = groupIndex
        end
    end

    return rewardCount
end

---挑尺寸父节点：取已接入的规格里不超过需要组数的最大者
---没有这种规格时(预制缺基础规格)退到已接入的最小规格；规格放不下的奖励组就是不显示，这里不报错
---@param neededRewardCount number 需要的奖励组总数
---@return number
function XUiAccumulateRechargeRewardRow:_GetRewardPanelIndex(neededRewardCount)
    local panelIndexes = self._RewardPanelIndexes
    local selectedIndex = panelIndexes[1]

    for index = 1, #panelIndexes do
        if panelIndexes[index] > neededRewardCount then
            break
        end

        selectedIndex = panelIndexes[index]
    end

    return selectedIndex
end

---立即重建本行布局，让行宽变化及时生效
---表还是 XDynamicTableNormal 时它按固定格子尺寸算总滑动范围、并把每个格子强设成该尺寸，
---这一下只保证行内布局不延迟一帧；换成 XDynamicTableIrregular 后行宽才会真正同步给列表
function XUiAccumulateRechargeRewardRow:_RefreshLayout()
    if self.LayoutNode then
        self.LayoutNode:SetDirty()
    end
    XUiHelper.RebuildLayoutRecursive(self.Transform)
end

--endregion

return XUiAccumulateRechargeRewardRow
