-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictRoleRankCellView : XUiNode 历史成绩格（角色名/轮次中文名/名次）
---@field TxtName UnityEngine.UI.Text 角色名称
---@field TxtRoundNum UnityEngine.UI.Text 轮次中文名
---@field TxtRank UnityEngine.UI.Text 名次（第x名）
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRacePredictRoleRankView
---@field _Control XRaceControl
local XUiRacePredictRoleRankCellView = XClass(XUiNode, "XUiRacePredictRoleRankCellView")

--region 对外接口

---填充（外部传角色Id/轮次Id/名次；格内查表转显示）
---@param roleId number
---@param roundId number
---@param rank number
function XUiRacePredictRoleRankCellView:Update(roleId, roundId, rank)
    local roleCfg = self._Control:GetRaceCharacterById(roleId)
    self.TxtName.text = roleCfg.Name
    local roundCfg = self._Control:GetRaceRoundById(roundId)
    local roundDesc = self._Control:GetConfigControl():GetClientConfig("PredictRoleRankCellRoundDesc")
    self.TxtRoundNum.text = XUiHelper.FormatTextEx(roundDesc, roundCfg.Name, roundCfg.SubTitle or "")
    local rankDesc = self._Control:GetConfigControl():GetClientConfig("PredictRoleRankCellRankDesc")
    self.TxtRank.text = XUiHelper.FormatTextEx(rankDesc, rank)
end

--endregion

return XUiRacePredictRoleRankCellView
