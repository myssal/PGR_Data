local XUiAccumulateDrawRewardGrid = require("XUi/XUiAccumulateDraw/XUiAccumulateDrawRewardGrid")

---@class XUiAccumulateDrawGrid : XUiNode
---@field ImgPointOff UnityEngine.UI.Image
---@field ImgPointOn UnityEngine.UI.Image
---@field PanelPassedLineOff UnityEngine.UI.Image
---@field PanelBgNormal UnityEngine.RectTransform
---@field PanelBgNormalReceive UnityEngine.RectTransform
---@field PanelBgNormalFinish UnityEngine.RectTransform
---@field PanelBgSpecial UnityEngine.RectTransform
---@field PanelBgSpecialReceive UnityEngine.RectTransform
---@field PanelBgSpecialFinish UnityEngine.RectTransform
---@field PanelPassedLineOn UnityEngine.UI.Image
---@field PanelPassedLineOnBg UnityEngine.RectTransform
---@field PanelPassedLineOffBg UnityEngine.RectTransform
---@field PanelPassedLineOffFinished UnityEngine.UI.Image
---@field PanelPassedLineOnFinished UnityEngine.UI.Image
---@field ImgOnFinished UnityEngine.UI.Image
---数据源二选一：旧面板传 XAccumulateExpendControl，活动中心 Entry 传 XAccumulateExpendAgency。
---两者无需同基类，只需实现下列方法（鸭子类型契约）：
----  GetCurrentRewardCount() 进度数值
----  CheckAllFinish()        是否全部领取完毕
----  GetItemIcon()           代币图标
---@field _Control XAccumulateExpendControl|nil 框架绑定字段，勿覆盖
---@field _DataSource XAccumulateExpendControl|XAccumulateExpendAgency|nil 经 SetDataSource 注入的数据源
local XUiAccumulateDrawGrid = XClass(XUiNode, "XUiAccumulateDrawGrid")

local RewardType = {
    Normal = 1,
    NormalReceive = 2,
    NormalFinish = 3,
    Special = 4,
    SpecialReceive = 5,
    SpecialFinish = 6,
}

-- region 生命周期

function XUiAccumulateDrawGrid:OnStart()
    self.CanvasGroup = self.CanvasGroup or XUiHelper.TryAddComponent(self.GameObject, typeof(CS.UnityEngine.CanvasGroup))

    ---@type XUiAccumulateDrawRewardGrid[]
    self._PanelRewardList = {
        [RewardType.Normal] = XUiAccumulateDrawRewardGrid.New(self.PanelBgNormal, self, self.Parent),
        [RewardType.NormalReceive] = XUiAccumulateDrawRewardGrid.New(self.PanelBgNormalReceive, self, self.Parent),
        [RewardType.NormalFinish] = XUiAccumulateDrawRewardGrid.New(self.PanelBgNormalFinish, self, self.Parent),
        [RewardType.Special] = XUiAccumulateDrawRewardGrid.New(self.PanelBgSpecial, self, self.Parent),
        [RewardType.SpecialReceive] = XUiAccumulateDrawRewardGrid.New(self.PanelBgSpecialReceive, self, self.Parent),
        [RewardType.SpecialFinish] = XUiAccumulateDrawRewardGrid.New(self.PanelBgSpecialFinish, self, self.Parent),
    }

    if self._DataSource then
        self:SetDataSource(self._DataSource)
    end
end

---数据源注入（Control 或 Agency，鸭子类型）：本 Grid 只用 CheckAllFinish/GetCurrentRewardCount/GetItemIcon。
---需在 Refresh 之前调用；子奖励 Grid 一并透传。
---@param dataSource XAccumulateExpendControl|XAccumulateExpendAgency
---@param rootUi XLuaUi|nil XUiGridCommon 用它取品质图，需传面板
function XUiAccumulateDrawGrid:SetDataSource(dataSource, rootUi)
    self._DataSource = dataSource
    self._RootUiSource = rootUi or self._RootUiSource
    -- 不覆盖 _Control：框架字段，覆盖会导致 Release 时解绑失败
    for _, rewardPanel in pairs(self._PanelRewardList or {}) do
        rewardPanel._DataSource = dataSource
        if rootUi then
            rewardPanel._RootUi = rootUi
        end
    end
end

---行由 DynamicTable 克隆，可能未走 OnStart 就收到 Refresh（C# 先派发 ATINDEX 再激活行）。
---补一次 Open 走完整时序；不能只调 CallStart，否则子节点会在未激活父链下 Open 触发告警。
---@return boolean 是否已就绪
function XUiAccumulateDrawGrid:_EnsureStarted()
    if self._PanelRewardList then
        return true
    end

    self:Open()
    if not self._PanelRewardList then
        -- Open 被 _IsNodeShow 短路时兜底，保证 OnStart 一定执行过一次
        self:CallStart()
    end

    -- 旧面板不注入，子 Grid 自己绑框架 Control
    if self._PanelRewardList and self._DataSource then
        self:SetDataSource(self._DataSource, self._RootUiSource)
    end

    return self._PanelRewardList ~= nil
end

-- endregion

---@param reward XAccumulateExpendReward
---@param preReward XAccumulateExpendReward
---@param nextReward XAccumulateExpendReward
function XUiAccumulateDrawGrid:Refresh(reward, preReward, nextReward)
    if not reward or not self:_EnsureStarted() then
        return
    end

    -- 未注入且无 Control 时不刷新
    local dataSource = self._DataSource or self._Control
    if not dataSource then
        return
    end

    local isAchieved = reward:IsAchieved()
    local isFinish = reward:IsFinish()
    local isAchievedOrFinish = isFinish or isAchieved
    local isMain = reward:IsMainReward()
    local isEnd = nextReward == nil
    local isAllFinish = dataSource:CheckAllFinish()
    local isNextAchieved = nextReward and nextReward:IsComplete() or false
    local progress = 0

    self.CanvasGroup.alpha = 1

    if isEnd then
        self.ImgPointOff.gameObject:SetActiveEx(false)
        self.ImgPointOn.gameObject:SetActiveEx(false)
        self.ImgOnFinished.gameObject:SetActiveEx(false)
        self.PanelPassedLineOnBg.gameObject:SetActiveEx(false)
        self.PanelPassedLineOffBg.gameObject:SetActiveEx(false)
        self.PanelPassedLineOn.gameObject:SetActiveEx(false)
        self.PanelPassedLineOff.gameObject:SetActiveEx(false)
        self.PanelPassedLineOffFinished.gameObject:SetActiveEx(false)
        self.PanelPassedLineOnFinished.gameObject:SetActiveEx(false)
    else
        self.ImgPointOff.gameObject:SetActiveEx(not isAchievedOrFinish and not isAllFinish)
        self.ImgPointOn.gameObject:SetActiveEx(isAchievedOrFinish and not isAllFinish)
        self.ImgOnFinished.gameObject:SetActiveEx(isAllFinish)
        self.PanelPassedLineOnBg.gameObject:SetActiveEx(isEnd)
        self.PanelPassedLineOffBg.gameObject:SetActiveEx(not isEnd and not isAllFinish)
        self.PanelPassedLineOn.gameObject:SetActiveEx(isEnd)
        self.PanelPassedLineOff.gameObject:SetActiveEx(not isEnd and not isAllFinish)
        self.PanelPassedLineOffFinished.gameObject:SetActiveEx(not isEnd and isAllFinish)
        self.PanelPassedLineOnFinished.gameObject:SetActiveEx(isEnd and isAllFinish)
    end


    if isMain then
        if isAchieved then
            self:_RefreshReward(reward, RewardType.SpecialReceive)
        elseif isFinish then
            self:_RefreshReward(reward, RewardType.SpecialFinish)
        else
            self:_RefreshReward(reward, RewardType.Special)
        end
    else
        if isAchieved then
            self:_RefreshReward(reward, RewardType.NormalReceive)
        elseif isFinish then
            self:_RefreshReward(reward, RewardType.NormalFinish)
        else
            self:_RefreshReward(reward, RewardType.Normal)
        end
    end
    if isNextAchieved or (isEnd and reward:IsComplete()) then
        progress = 1
    else
        local count = reward:GetItemCount()
        local preCount = preReward and preReward:GetItemCount() or -reward:GetItemCount()
        local nextCount = nextReward and nextReward:GetItemCount() or reward:GetItemCount()
        local totalProgress = dataSource:GetCurrentRewardCount()

        if totalProgress < count then
            local middle = (count + preCount) / 2

            if totalProgress <= middle then
                progress = 0
            else
                progress = (totalProgress - middle) / middle
            end
        elseif totalProgress >= count and totalProgress <= nextCount then
            local middle = (count + nextCount) / 2

            if totalProgress <= middle then
                progress = (totalProgress - count) / middle + 0.5
            else
                progress = 1
            end
        end
    end
    if isEnd then
        if isAllFinish then
            self.PanelPassedLineOnFinished.fillAmount = progress
        else
            self.PanelPassedLineOn.fillAmount = progress
        end
    else
        if isAllFinish then
            self.PanelPassedLineOffFinished.fillAmount = progress
        else
            self.PanelPassedLineOff.fillAmount = progress
        end
    end
end

---@param reward XAccumulateExpendReward
function XUiAccumulateDrawGrid:_RefreshReward(reward, targetType)
    if not self._PanelRewardList then
        return
    end

    for rewardType, rewardPanel in pairs(self._PanelRewardList) do
        if rewardType == targetType then
            rewardPanel:Open()
            rewardPanel:Refresh(reward)
        else
            rewardPanel:Close()
        end
    end
end

return XUiAccumulateDrawGrid
