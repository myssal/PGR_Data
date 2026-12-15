-- ======== AUTO FIELDS BEGIN ========
---@class XUiRacePredictTypeToggleStateCellView : XUiNode 投票卡片状态内容子视图（Normal/Select 两态共用，内容同构 prefab）
---@field PanelMoney UnityEngine.RectTransform 奖励区
---@field RImgMoney UnityEngine.UI.RawImage 奖励货币图标
---@field TxtNum UnityEngine.UI.Text 奖励数量
---@field GoPanelGuessRole UnityEngine.RectTransform 角色卡区块
---@field GoRoleMask UnityEngine.RectTransform 角色已投遮罩（内含头像）
---@field RImgRoleHead UnityEngine.UI.RawImage 已投角色头像
---@field GoPanleGuessTeam UnityEngine.RectTransform 队伍卡区块
---@field RImgTeamHead UnityEngine.UI.RawImage 已投队伍队徽
---@field GoPanelGuessSpToggle UnityEngine.RectTransform 梗项区块
---@field BgTeamColor UnityEngine.UI.RawImage 队伍态底图（取 RaceTeam.PredictTypeToggleStateTeamIcon，所投队伍红/蓝整图）
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRacePredictTypeToggleCell
---@field _Control XRaceControl
local XUiRacePredictTypeToggleStateCellView = XClass(XUiNode, "XUiRacePredictTypeToggleStateCellView")

function XUiRacePredictTypeToggleStateCellView:OnStart()
    --奖励货币图标（活动配置，静态一次性）
end

--region 对外接口

---按题目刷新全部内容（未投tag按候选类型三选一、已投收起换遮罩、奖励数量、所投对象头像/队徽）
---@param guessId number|nil 本类型当前题目Id（nil=本期无该类型题，空态）
---@param roundId number 单场轮次Id
function XUiRacePredictTypeToggleStateCellView:Refresh(guessId, roundId)
    self.PanelMoney.gameObject:SetActiveEx(true)
    local activityConfig = self._Control:GetCurrentConfig()
    self.RImgMoney:SetRawImage(XDataCenter.ItemManager.GetItemIcon(activityConfig.ItemId))
    --已投判定（前置：tag 只在未投时显示）
    local isPredicted = guessId and self._Control:IsPredict(roundId, guessId)
    local mineOption = isPredicted and self._Control:GetGuessProjectOption(roundId, guessId)

    --未投tag：按本题目的候选类型解析（角色/队伍/梗项其一）三选一；已投全收（换遮罩展示所投对象）
    local optionType = self._Control:GetPredictControl():GetOptionTypeByGuessId(guessId)
    local XRaceEnum = XMVCA.XRace.Enum
    local showTag = isPredicted ~= true
    self.GoPanelGuessRole.gameObject:SetActiveEx(showTag and optionType == XRaceEnum.VoteType.Character)
    self.GoPanleGuessTeam.gameObject:SetActiveEx(showTag and optionType == XRaceEnum.VoteType.Team)
    self.GoPanelGuessSpToggle.gameObject:SetActiveEx(showTag and optionType == nil and guessId ~= nil)

    --奖励数量
    local guessCfg = guessId and self._Control:GetRaceGuessById(guessId)
    self.TxtNum.text = guessCfg and guessCfg.RewardNum or 0

    --已投展示：先全收，再按类型二选一点点亮（角色遮罩 vs 队伍队徽，互斥）
    self.GoRoleMask.gameObject:SetActiveEx(false)
    self.RImgTeamHead.gameObject:SetActiveEx(false)
    if isPredicted then
        if optionType == XRaceEnum.VoteType.Character then
            --角色类：遮罩点亮（RImgRoleHead 头像随遮罩容器显隐，此处只填图）；队伍底图取所投角色归属队表列
            self.GoRoleMask.gameObject:SetActiveEx(true)
            if mineOption then
                local roleCfg = self._Control:GetRaceCharacterById(mineOption)
                if roleCfg then
                    self.RImgRoleHead:SetRawImage(roleCfg.Icon)
                    if self.BgTeamColor then
                        local teamCfg = self._Control:GetConfigControl():GetRaceTeamByCharacterId(mineOption)
                        if teamCfg then
                            self.BgTeamColor:SetRawImage(teamCfg.PredictTypeToggleStateTeamIcon)
                        end
                    end
                end
            end
        else
            --队伍类：队徽点亮 + 队伍底图取表列（已投为协议选项Id，翻译成队伍Id 再查 RaceTeam 表）
            self.RImgTeamHead.gameObject:SetActiveEx(true)
            if mineOption then
                local teamId = self._Control:GetPredictControl():GetTeamIdByGuessOption(guessId, mineOption)
                if teamId then
                    local teamCfg = self._Control:GetConfigControl():GetRaceTeamById(teamId)
                    if teamCfg then
                        self.RImgTeamHead:SetRawImage(teamCfg.Icon)
                        
                        if self.BgTeamColor then
                            self.BgTeamColor:SetRawImage(teamCfg.PredictTypeToggleStateTeamIcon)
                        end
                    end
                end
            end
        end
    end
end

--endregion

return XUiRacePredictTypeToggleStateCellView
