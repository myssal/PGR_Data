local XUiDlcRelinkGridCommon = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkGridCommon")
local XUiGridDlcRelinkEquipment = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipment")
local XUiGridDlcRelinkSettlementCharacter = require("XUi/XUiDlcRelink/Settlement/XUiGridDlcRelinkSettlementCharacter")
---@class XUiPanelDlcRelinkSettlementReward : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkSettlementNew
local XUiPanelDlcRelinkSettlementReward = XClass(XUiNode, "XUiPanelDlcRelinkSettlementReward")

function XUiPanelDlcRelinkSettlementReward:OnStart()
    self.GridCharacter.gameObject:SetActiveEx(false)
    self.GridEquipment.gameObject:SetActiveEx(false)
    self.GridReward.gameObject:SetActiveEx(false)
    self.PanelNone.gameObject:SetActiveEx(false)
    self.BtnLeave:AddEventListener(handler(self, self.OnBtnLeaveClick))
    self.BtnBackRoom:AddEventListener(handler(self, self.OnBtnBackRoomClick))

    ---@type XUiDlcRelinkGridCommon[]
    self.RewardGridList = {}
    ---@type XUiGridDlcRelinkEquipment[]
    self.EquipmentGridList = {}

    self.CurSelectGrid = nil
    self.CurSelectEquipUid = 0
end

---@param playerSettleResult XDlcRelinkPlayerSettleResult 玩家结算结果
---@param relinkSettleResult XDlcRelinkSettleResult 结算结果
---@param worldData XWorldData
---@param customData table<number, table<number, number>> 战斗统计数据
function XUiPanelDlcRelinkSettlementReward:Refresh(playerSettleResult, relinkSettleResult, worldData, customData)
    -- 刷新玩家信息
    if not self.CharacterNode then
        ---@type XUiGridDlcRelinkSettlementCharacter
        self.CharacterNode = XUiGridDlcRelinkSettlementCharacter.New(self.GridCharacter, self)
    end
    self.CharacterNode:Open()
    local playerCustomData = not XTool.IsTableEmpty(customData) and customData[playerSettleResult.PlayerId] or nil
    local fixedScore = self._Control:GetFixedScore(playerCustomData)
    self.CharacterNode:Refresh(playerSettleResult, fixedScore)
    self.CharacterNode:RefreshExp()
    self:PlayCharacterLevelUpAnimation(playerSettleResult, worldData)
    -- 刷新段位
    self:RefreshRank(relinkSettleResult.FinalRankingSettle)
    -- 刷新奖励
    self:RefreshRewards(relinkSettleResult.RewardGoodsList, worldData.LevelId)
end

-- 旧等级取战斗快照，新等级取结算后数据
---@param playerSettleResult XDlcRelinkPlayerSettleResult
---@param worldData XWorldData
function XUiPanelDlcRelinkSettlementReward:PlayCharacterLevelUpAnimation(playerSettleResult, worldData)
    if not worldData or XTool.IsTableEmpty(worldData.Players) then
        return
    end

    local npcList
    for _, worldPlayerData in pairs(worldData.Players) do
        if worldPlayerData.Id == playerSettleResult.PlayerId then
            npcList = worldPlayerData.NpcList
            break
        end
    end
    if XTool.IsTableEmpty(npcList) then
        return
    end

    local characterId = playerSettleResult.CharacterId
    for _, worldNpcData in pairs(npcList) do
        if worldNpcData.Character and worldNpcData.Character.Id == characterId then
            local beforeLevel = worldNpcData.Level
            local afterLevel = self._Control:GetCharacterCurLevel(characterId)
            if afterLevel > beforeLevel then
                self.Parent:PlayAnimation("LevelUpLeft")
            end
            return
        end
    end
end

--region 段位
---@param finalRankingSettle XDlcRelinkFinalRankingSettleResult 段位结算数据，普通局为nil
function XUiPanelDlcRelinkSettlementReward:RefreshRank(finalRankingSettle)
    if XTool.UObjIsNil(self.PanelRank) then
        return
    end
    if not finalRankingSettle then
        self.PanelRank.gameObject:SetActiveEx(false)
        return
    end
    self.PanelRank.gameObject:SetActiveEx(true)

    local beforeRankId = finalRankingSettle.BeforeRankId or 0
    local afterRankId = finalRankingSettle.AfterRankId or 0
    local beforeScore = finalRankingSettle.BeforeScore or 0
    local afterScore = finalRankingSettle.AfterScore or 0
    local isRankChanged = XTool.IsNumberValid(afterRankId) and afterRankId ~= beforeRankId

    -- 段位图标
    self:SetRankIcon(isRankChanged and beforeRankId or afterRankId)
    -- 积分变化
    local addScore = afterScore - beforeScore
    self.TxtNum.text = addScore >= 0 and string.format("+%d", addScore) or tostring(addScore)
    -- 积分进度
    self:RefreshRankProgress(afterRankId, beforeScore, afterScore)
    -- 降段保护
    self.PanelRankTag.gameObject:SetActiveEx(finalRankingSettle.IsProtectTriggered)

    -- 段位变化与段内积分变化分别播放对应动画
    local animationName
    if isRankChanged then
        animationName = afterRankId > beforeRankId and "LevelUpRight" or "LevelDownRight"
    elseif addScore ~= 0 then
        animationName = addScore > 0 and "ProgressUpRight" or "ProgressDownRight"
    end
    if animationName then
        self.Parent:PlayAnimation(animationName, function()
            if XTool.UObjIsNil(self.GameObject) then
                return
            end
            if isRankChanged then
                self:SetRankIcon(afterRankId)
            end
        end)
    end
end

-- 设置段位图标
function XUiPanelDlcRelinkSettlementReward:SetRankIcon(rankId)
    if not XTool.IsNumberValid(rankId) then
        return
    end
    local icon = self._Control:GetFinalRankingIcon(rankId)
    if string.IsNilOrEmpty(icon) then
        return
    end
    self.ImgRankIcon:SetSprite(icon)
end

-- 刷新积分进度条与进度文本
---@param rankId number 结算后段位Id
---@param beforeScore number 结算前积分
---@param afterScore number 结算后积分
function XUiPanelDlcRelinkSettlementReward:RefreshRankProgress(rankId, beforeScore, afterScore)
    -- 当前段位积分区间
    local minScore = 0
    local maxScore = 0
    if XTool.IsNumberValid(rankId) then
        minScore = self._Control:GetFinalRankingRankScore(rankId)
        maxScore = self._Control:GetFinalRankingRankScore(rankId + 1, true)
    end
    local displayMaxScore
    if maxScore > 0 then
        displayMaxScore = maxScore - 1
    else
        maxScore = self._Control:GetFinalRankingScoreUpperLimit()
        displayMaxScore = maxScore
    end

    self.TxtRankProgress.text = XUiHelper.FormatText("{0}/{1}", afterScore, displayMaxScore)

    -- 区间非法时按满值处理，避免除零
    local range = maxScore - minScore
    local beforeValue, afterValue
    if range <= 0 then
        beforeValue = 1
        afterValue = 1
    else
        beforeValue = math.min(math.max((beforeScore - minScore) / range, 0), 1)
        afterValue = math.min(math.max((afterScore - minScore) / range, 0), 1)
    end
    self.ImgProgressAdd.fillAmount = afterValue
    self.ImgProgress.fillAmount = beforeValue
end
--endregion

---@param rewardGoodsList XDlcRelinkRewardGoods[] 奖励物品列表
---@param levelId number 关卡Id
function XUiPanelDlcRelinkSettlementReward:RefreshRewards(rewardGoodsList, levelId)
    if XTool.IsTableEmpty(rewardGoodsList) then
        self.PanelNone.gameObject:SetActiveEx(true)
        return
    end

    local rewardGoods = {}
    local equipUids = {}
    for _, data in pairs(rewardGoodsList) do
        if data.RewardGoods then
            table.insert(rewardGoods, data.RewardGoods)
        end
        if XTool.IsNumberValid(data.EquipUid) then
            table.insert(equipUids, data.EquipUid)
        end
    end

    -- 奖励
    local isFirstPass = self._Control:CheckSettlementCacheLevelFirstPass(levelId)
    rewardGoods = XRewardManager.MergeAndSortRewardGoodsList(rewardGoods)
    local rewardCount = #rewardGoods
    for index = 1, rewardCount do
        local grid = self.RewardGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridReward, self.Content)
            grid = XUiDlcRelinkGridCommon.New(self.Parent, go)
            self.RewardGridList[index] = grid
        end
        grid:Refresh(rewardGoods[index])
        -- 首通标识
        grid:SetImgClear(isFirstPass)
        grid.GameObject:SetActiveEx(true)
        grid.Transform:SetAsLastSibling()
    end

    for index = rewardCount + 1, #self.RewardGridList do
        self.RewardGridList[index].GameObject:SetActiveEx(false)
    end

    -- 装备
    for index, uid in pairs(equipUids) do
        local grid = self.EquipmentGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridEquipment, self.Content)
            grid = XUiGridDlcRelinkEquipment.New(go, self, handler(self, self.OnEquipItemCallBack))
            self.EquipmentGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(uid)
        grid.Transform:SetAsLastSibling()
    end

    for index = #equipUids + 1, #self.EquipmentGridList do
        self.EquipmentGridList[index]:Close()
    end
end

---@param grid XUiGridDlcRelinkEquipment
function XUiPanelDlcRelinkSettlementReward:OnEquipItemCallBack(grid)
    local equipUid = grid:GetEquipUid()
    if equipUid == self.CurSelectEquipUid then
        return
    end
    if self.CurSelectGrid then
        self.CurSelectGrid:SetSelect(false)
    end
    grid:SetSelect(true)
    self.CurSelectEquipUid = equipUid
    self.CurSelectGrid = grid
    -- 响应穿透事件屏蔽
    for _, equipGrid in pairs(self.EquipmentGridList) do
        equipGrid:SetRespondPassEvent(equipGrid ~= grid)
    end
    -- 打开气泡详情
    XLuaUiManager.Open("UiDlcRelinkBubbleEquipDetail", equipUid, grid.Transform, handler(self, self.OnBubbleEquipDetailClose), { IsEventPass = true })
end

function XUiPanelDlcRelinkSettlementReward:OnBubbleEquipDetailClose()
    if self.CurSelectGrid then
        self.CurSelectGrid:SetSelect(false)
    end
    self.CurSelectEquipUid = 0
    self.CurSelectGrid = nil
end

function XUiPanelDlcRelinkSettlementReward:OnBtnLeaveClick()
    self._Control:RequestQuitAndCreateRoom()
end

function XUiPanelDlcRelinkSettlementReward:OnBtnBackRoomClick()
    self._Control:CommonRunRelinkRoomUiHandle(nil, function()
        if XTool.UObjIsNil(self.GameObject) then
            return
        end
        XLuaUiManager.Remove(self.Parent.Name)
    end, true)
end

return XUiPanelDlcRelinkSettlementReward
