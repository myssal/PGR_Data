-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictRoleRankView : XUiNode 历史排名面板（历史成绩列表+空态；数据=全轮结果按角色拼装）
---@field GoNoneRank UnityEngine.RectTransform 无历史记录空态
---@field GridRankCell UiObject 成绩格模板（XUiRacePredictRoleRankCellView）
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRacePredictRoleDetailView
---@field _Control XRaceControl
local XUiRacePredictRoleRankView = XClass(XUiNode, "XUiRacePredictRoleRankView")

--region 对外接口

---填充历史成绩（遍历全轮结果：该角色每场名次；records 三元组传格，格内查表转显示）
---@param roleId number
function XUiRacePredictRoleRankView:SetRoleId(roleId)
    local records = {}
    local roundDict = self._Control:GetRoundDict()
    for _, roundResult in pairs(roundDict) do
        --RankResult 元素为 number[]：[1]=排名 [2]=角色Id（协议数组序，见 XRaceModel 注释）
        for _, item in ipairs(roundResult.RankResult or table.empty) do
            if item[2] == roleId then
                records[#records + 1] = {
                    RoleId = roleId,
                    RoundId = roundResult.RoundId,
                    Rank = item[1],
                }
                break
            end
        end
    end

    --空态：无历史记录
    self.GoNoneRank.gameObject:SetActiveEx(#records == 0)

    local XUiRacePredictRoleRankCellView = require("XUi/XUiRace/Predict/DetailView/XUiRacePredictRoleRankCellView")
    XUiHelper.RefreshCustomizedList(self.GridRankCell.transform.parent, self.GridRankCell, #records, function(i, go)
        local cell = XUiRacePredictRoleRankCellView.New(go, self)
        local record = records[i]
        cell:Update(record.RoleId, record.RoundId, record.Rank)
    end)
end

--endregion

return XUiRacePredictRoleRankView
