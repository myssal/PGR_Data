local XUiActivityComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityComponentBase")
local XUiGridActivityReward = require("XUi/XUiActivityCenter/Comp/XUiGridActivityReward")

local DYNAMIC_GRID_INIT = 100
local DYNAMIC_GRID_ATINDEX = 3

---@class XUiActivityRewardListComponent : XUiActivityComponentBase
local XUiActivityRewardListComponent = XClass(XUiActivityComponentBase, "XUiActivityRewardListComponent")

function XUiActivityRewardListComponent:Ctor()
    -- Line 为奖励标题底纹的可选装饰节点：新 prefab 已注册 UiObject「Line」键走反射；
    -- 旧 AB / 美术精简变体可能未注册该键（反射 nil），退化为按节点名取一次；仍无则 Show 跳过该节点，不影响奖励列表
    if not self.Line and self.Transform then
        self.Line = self.Transform:Find("Line")
    end
    self._DynamicTable = XUiHelper.DynamicTableNormal(self, self.ScrollViewRewardList, XUiGridActivityReward)
    -- C# 动态表只克隆不藏模板，GridReward 模板常驻 Content 会裸显占位内容，创建后立即隐藏
    self._DynamicTable:GetGrid().gameObject:SetActiveEx(false)

    self._CurActivityId = nil
    self._RewardList = {}
    -- 解析结果缓存键：RewardsPreShow 为配表静态串，同活动必不变，重复刷新跳过解析与重载
    self._LastRewardsKey = nil
end

---奖励区显隐：只切槽内内容节点（标题底纹 Line / 标题文本 TxtReward / 奖励列表 ScrollViewRewardList）
---宿主 ComActivityReward 是 Condition/RewardList 两个共享组件的 XUiNode GameObject，其 activeSelf 归框架 Open/Close 持有；
---业务直接 SetActiveEx(宿主) 会让两个组件的节点状态与真实可见性脱钩，面板下次 Enable 时框架 _CheckUIActive 误报
function XUiActivityRewardListComponent:Show(show)
    -- Line 属可选装饰节点（旧 AB/精简变体可能缺失），缺失时跳过，不阻断奖励标题与列表显隐
    if self.Line then
        self.Line.gameObject:SetActiveEx(show)
    end
    self.TxtReward.gameObject:SetActiveEx(show)
    -- 格子是本组件的 XUiNode 子节点：只关表 GO 会让格子停在 Enable，面板重 Enable 时框架 _CheckUIActive 误报；
    -- SetActive 一并关/开在用格子，节点状态与真实可见性保持一致
    self._DynamicTable:SetActive(show)
    -- 已显示过的奖励被隐藏后，切回同一活动时需要重新刷新。
    if not show and #self._RewardList > 0 then
        self._LastRewardsKey = nil
    end
end

---@param str string
---@return table
function XUiActivityRewardListComponent:_ParseRewardsPreShow(str)
    if not str or str == "" then return {} end
    local result = {}
    local groups = string.Split(str, "|")
    for _, g in ipairs(groups) do
        if g and g ~= "" then
            local parts = string.Split(g, ",")
            local templateId = tonumber(parts[1]) or 0
            if templateId > 0 then
                local count = tonumber(parts[2])
                local hideCount = not count or count <= 0
                result[#result + 1] = {
                    TemplateId = templateId,
                    Count = hideCount and nil or count,
                    HideCount = hideCount,
                }
            end
        end
    end
    return result
end

function XUiActivityRewardListComponent:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_GRID_INIT then
        grid:InitRootUi(self._DynamicRootUi or self.Parent)
    elseif event == DYNAMIC_GRID_ATINDEX then
        local reward = self._RewardList[index]
        if reward then
            grid:Refresh(reward)
        end
    end
end

---直接推送奖励列表（动态数据源，不走主表 RewardsPreShow；每次推送覆盖上一份）
---@param rewardList table {TemplateId, Count, HideCount} 列表，空列表隐藏奖励区
---@param rootUi XLuaUi|nil 物品详情弹窗所需根界面；不传沿用组件 Parent
function XUiActivityRewardListComponent:ShowRewardList(rewardList, rootUi)
    self._DynamicRootUi = rootUi or self.Parent
    self._RewardList = rewardList or table.empty
    self._LastRewardsKey = nil
    -- 动态推送后 Refresh 不再读主表，避免被误隐藏
    self._IsDynamicSource = true

    if #self._RewardList == 0 then
        self:Show(false)
        return
    end

    self:Show(true)
    self._DynamicTable:SetDataSource(self._RewardList)
    self._DynamicTable:ReloadDataASync()
end

function XUiActivityRewardListComponent:Refresh(activityId)
    self._CurActivityId = activityId
    if not activityId then return end
    if self._IsDynamicSource then return end

    local cfg = XMVCA.XActivityCenter:GetActivityCfgById(activityId)
    if not cfg then
        self._LastRewardsKey = nil
        self:Show(false)
        return
    end

    -- 键命中说明非空奖励列表已显示且串未变：跳过解析与重载（内容节点显隐只由本组件管理）
    local rewardsKey = activityId .. "|" .. (cfg.RewardsPreShow or "")
    if rewardsKey == self._LastRewardsKey then return end
    self._LastRewardsKey = rewardsKey

    self._RewardList = self:_ParseRewardsPreShow(cfg.RewardsPreShow)

    if #self._RewardList == 0 then
        self:Show(false)
        return
    end

    self:Show(true)
    self._DynamicTable:SetDataSource(self._RewardList)
    self._DynamicTable:ReloadDataASync()
end

function XUiActivityRewardListComponent:OnDispose()
    self._DynamicTable:RecycleAllTableGrid()
    self._DynamicTable = nil
    self._RewardList = {}
end

return XUiActivityRewardListComponent
