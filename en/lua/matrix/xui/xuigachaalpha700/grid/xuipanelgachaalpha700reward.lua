local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

---@class XUiPanelGachaAlpha700Reward : XUiNode
---@field Parent XUiGachaAlpha700Log
local XUiPanelGachaAlpha700Reward = XClass(XUiNode, "XUiPanelGachaAlpha700Reward")

function XUiPanelGachaAlpha700Reward:OnStart()
    self._RewardGrids = {}
    self.GridItem.gameObject:SetActiveEx(false)
end

function XUiPanelGachaAlpha700Reward:RefreshUiShow(gachaConfig)
    local groups = XDataCenter.GachaManager.GetGachaRewardSplitByRareLevel(gachaConfig.Id)
    local fashionId = XGachaConfigs.GetClientConfigNumber("WeaponFashionId", gachaConfig.CourseRewardId, true)
    for layer = 1, 4 do
        local rewards = groups[layer] or {}
        local parent = self["PanelItem" .. layer]
        self["Title" .. layer].gameObject:SetActiveEx(#rewards > 0)
        parent.gameObject:SetActiveEx(#rewards > 0)
        self._RewardGrids[layer] = self._RewardGrids[layer] or {}
        local grids = self._RewardGrids[layer]
        XUiHelper.RefreshCustomizedList(parent, self.GridItem, #rewards, function(index, node)
            local grid = grids[index]
            if not grid then
                grid = XUiGridCommon.New(self.Parent, node)
                grid:SetCustomItemTip(function(data, hideSkipBtn, rootUiName, lackNum)
                    XLuaUiManager.Open("UiGachaAlpha700Tip", data, hideSkipBtn, rootUiName, lackNum)
                end)
                grids[index] = grid
            end
            grid:SetCustomWeaopnFashionId(fashionId, XGachaConfigs.GetClientConfig("Alpha700LogWeaponFashionDesc"))
            local reward = rewards[index]
            local remain = reward.Cfg.RewardType == XGachaConfigs.RewardType.Count and reward.CurCount or nil
            grid:Refresh({ TemplateId = reward.Cfg.TemplateId, Count = reward.Cfg.Count }, nil, nil, nil, remain)
        end)
    end
end

return XUiPanelGachaAlpha700Reward
