local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")

---@class XUiPanelGachaAlpha700Detail : XUiNode
---@field Parent XUiGachaAlpha700Log
local XUiPanelGachaAlpha700Detail = XClass(XUiNode, "XUiPanelGachaAlpha700Detail")

function XUiPanelGachaAlpha700Detail:OnStart()
    self._RareRows = {}
    self._NormalRows = {}
    self.RewardSp.gameObject:SetActiveEx(false)
    self.RewardNor.gameObject:SetActiveEx(false)
end

function XUiPanelGachaAlpha700Detail:RefreshUiShow(gachaConfig)
    self._GachaConfig = gachaConfig
    local rare = {}
    local normal = {}
    for _, reward in ipairs(XDataCenter.GachaManager.GetGachaProbShowById(gachaConfig.Id)) do
        local list = reward.IsRare and rare or normal
        list[#list + 1] = reward
    end
    self._RareRows = self:RefreshDropRows(self._RareRows, self.RewardSp, rare)
    self._NormalRows = self:RefreshDropRows(self._NormalRows, self.RewardNor, normal)
end

function XUiPanelGachaAlpha700Detail:RefreshDropRows(rows, template, rewards)
    local fashionId = XGachaConfigs.GetClientConfigNumber("WeaponFashionId", self._GachaConfig.CourseRewardId, true)
    rows = XUiHelper.RefreshUiObjectList(rows, template.transform.parent, template, #rewards, function(index, row)
        if not row.Grid then
            row.Grid = XUiGridCommon.New(self.Parent, row.GridCostItem)
            row.Grid:SetCustomItemTip(function(data, hideSkipBtn, rootUiName, lackNum)
                XLuaUiManager.Open("UiGachaAlpha700Tip", data, hideSkipBtn, rootUiName, lackNum)
            end)
        end
        row.Grid:SetCustomWeaopnFashionId(fashionId, XGachaConfigs.GetClientConfig("Alpha700LogWeaponFashionDesc"))
        row.Grid:Refresh({ TemplateId = rewards[index].TemplateId })
    end)
    -- 先生成物品行，避免后续行复制首行已经展开的概率格。
    for index = 1, #rewards do
        local row = rows[index]
        row.ProbabilityRows = XUiHelper.RefreshUiObjectList(row.ProbabilityRows, row.RewardProb.transform.parent, row.RewardProb, #rewards[index].ProbShow, function(probabilityIndex, probabilityRow)
            probabilityRow.TxtCount.text = rewards[index].ProbShow[probabilityIndex]
        end)
    end
    return rows
end

return XUiPanelGachaAlpha700Detail
