---@type XDlcRelinkControl
local XDlcRelinkControl = XClassPartial('XDlcRelinkControl')

--region 段位数据
--- 获取当前段位Id
function XDlcRelinkControl:GetFinalRankingId()
    return self._Model:GetFinalRankingId()
end

--- 获取当前累计天梯积分
function XDlcRelinkControl:GetFinalRankingScore()
    return self._Model:GetFinalRankingScore()
end

--- 获取当前段位剩余降段保护次数
function XDlcRelinkControl:GetFinalRankingProtectNum()
    return self._Model:GetFinalRankingProtectNum()
end

--- 获取终盘Rank个人最好成绩列表
---@return XDlcRelinkFinalRankingRankTeamInfo[]
function XDlcRelinkControl:GetFinalRankingTopRankTeamInfoList()
    return self._Model:GetFinalRankingTopRankTeamInfoList()
end

--- 获取本周期已用掉落Up次数
---@param isRank boolean 是否Rank模式
function XDlcRelinkControl:GetDropUpTimesUsed(isRank)
    if isRank then
        return self._Model:GetRankDropUpTimesUsed()
    end
    return self._Model:GetCasualDropUpTimesUsed()
end

--- 是否是当前段位
function XDlcRelinkControl:IsFinalRankingCurRank(rankId)
    return XTool.IsNumberValid(rankId) and rankId == self:GetFinalRankingId()
end
--endregion

--region 单局节点数据
--- 获取本局挑战段位
function XDlcRelinkControl:GetFinalRankingChallengeRankId()
    local data = self._Model:GetPrepRoomData()
    return data and data.ChallengeRankId or 0
end

--- 获取本局节点的关卡Id列表
---@param isFilterInvalid boolean 是否剔除非法（<=0）关卡Id
---@return number[]
function XDlcRelinkControl:GetFinalRankingPrepLevelIds(isFilterInvalid)
    local data = self._Model:GetPrepRoomData()
    if not data or XTool.IsTableEmpty(data.Nodes) then
        return {}
    end
    local levelIds = {}
    for _, node in ipairs(data.Nodes) do
        local levelId = node.LevelId or -1
        if isFilterInvalid then
            if levelId > 0 then
                levelIds[#levelIds + 1] = levelId
            end
        else
            levelIds[node.OrderIndex + 1] = levelId
        end
    end
    return levelIds
end
--endregion

--region 段位配置相关
--- 获取段位Id列表
function XDlcRelinkControl:GetFinalRankingSortedIds()
    return self._Model:GetFinalRankingSortedIds()
end

--- 获取段位显示掉落列表
function XDlcRelinkControl:GetShowFinalRankingRewardGoods(finalRankingId)
    if not XTool.IsNumberValid(finalRankingId) then
        return {}
    end
    local showGroupIds = self:GetFinalRankingShowGroupIds(finalRankingId)
    if XTool.IsTableEmpty(showGroupIds) then
        return {}
    end
    local showDropIds = {}
    for _, groupId in ipairs(showGroupIds) do
        local dropIds = self:GetShowDropIdsByGroupId(groupId)
        if not XTool.IsTableEmpty(dropIds) then
            appendArray(showDropIds, dropIds)
        end
    end
    return self:SortShowDropIds(showDropIds)
end

--- 检查 FinalRanking 是否开启
---@return boolean, string 是否开启, 未开启文本
function XDlcRelinkControl:CheckFinalRankingIsOpen()
    return self._Model:CheckFinalRankingIsOpen()
end
--endregion

return XDlcRelinkControl
