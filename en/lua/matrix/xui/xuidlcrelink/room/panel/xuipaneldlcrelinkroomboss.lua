---@class XUiPanelDlcRelinkRoomBoss : XUiNode
---@field private _Control XDlcRelinkControl
local XUiPanelDlcRelinkRoomBoss = XClass(XUiNode, "XUiPanelDlcRelinkRoomBoss")

-- 关卡卡片状态：1.未选关卡 2.单选关卡 3.随机关卡（多选） 4.排位连战
local CardState = {
    NotChoose = 1,
    Choose = 2,
    Random = 3,
    FinalRank = 4,
}

--region 生命周期
function XUiPanelDlcRelinkRoomBoss:OnStart()
    self.BtnBoss:AddEventListener(handler(self, self.OnBtnBossClick))

    ---@type UiObject[] 排位连战的节点格子
    self.BossGridList = {}

    self.PanelStateNodes = {
        [CardState.NotChoose] = { self.PanelNotChoose },
        [CardState.Choose] = { self.PanelChoose },
        [CardState.Random] = { self.PanelRandomChoose },
        [CardState.FinalRank] = {
            self.PanelFightMode,
            self.PanelConsecutiveFight,
        }
    }
end

function XUiPanelDlcRelinkRoomBoss:Refresh()
    self.LevelIds = self._Control:GetCurrentSelectLevelIds()
    self:RefreshInfo()
    self:RefreshRedPoint()
end
--endregion

--region 卡片状态
function XUiPanelDlcRelinkRoomBoss:RefreshInfo()
    local state = self:GetCardState()
    self:SwitchCardState(state)

    if state == CardState.Choose then
        self:RefreshChooseCard()
    elseif state == CardState.Random then
        self:RefreshRandomCard()
    elseif state == CardState.FinalRank then
        self:RefreshFightModeCard()
    end

    self:RefreshChangeIcon()
end

-- 判断当前关卡卡片状态
function XUiPanelDlcRelinkRoomBoss:GetCardState()
    if self._Control:IsRankRoomSubMode() then
        return CardState.FinalRank
    end
    if XTool.IsTableEmpty(self.LevelIds) then
        return CardState.NotChoose
    end
    if #self.LevelIds > 1 then
        return CardState.Random
    end
    return CardState.Choose
end

function XUiPanelDlcRelinkRoomBoss:SwitchCardState(state)
    for cardState, nodes in pairs(self.PanelStateNodes) do
        if nodes then
            for _, node in ipairs(nodes) do
                if node then
                    node.gameObject:SetActiveEx(cardState == state)
                end
            end
        end
    end
end
--endregion

--region 普通关卡卡片
-- 已选关卡(单选关卡)
function XUiPanelDlcRelinkRoomBoss:RefreshChooseCard()
    local levelId = self.LevelIds[1]
    -- 教学关、训练关统一显示普通难度标签
    local levelDifficulty = 1

    -- 关卡名称
    local txtBoss = self.PanelChoose:GetObject("TxtBoss")
    txtBoss.text = self._Control:GetLevelName(levelId)
    if not self._Control:IsTutorialLevel(levelId) then
        levelDifficulty = self._Control:GetLevelChapterId(levelId)
    end

    -- 关卡立绘
    local rawImage = self.PanelChoose:GetObject("RawImage")
    if rawImage then
        rawImage:SetRawImageEx(self._Control:GetLevelRoomIcon(levelId))
    end

    -- 难度
    self:RefreshDifficulty(levelDifficulty)
end

---@param levelDifficulty number 章节Id即难度等级
function XUiPanelDlcRelinkRoomBoss:RefreshDifficulty(levelDifficulty)
    for i = 1, 3 do
        local typeObj = self.PanelChoose:GetObject(string.format("PanelDif0%s", i))
        if typeObj then
            typeObj.gameObject:SetActiveEx(i == levelDifficulty)
        end
    end
end

-- 随机关卡（多选关卡）
function XUiPanelDlcRelinkRoomBoss:RefreshRandomCard()
    local count = #self.LevelIds
    local txtBoss = self.PanelRandomChoose:GetObject("TxtBoss")
    if txtBoss then
        txtBoss.text = string.format(self._Control:GetClientConfig("RoomBossRandomLevelName"), count)
    end
    local rawImage = self.PanelRandomChoose:GetObject("RawImage")
    if rawImage then
        rawImage:SetRawImageEx(self._Control:GetClientConfig("RoomBossRandomLevelIcon"))
    end
end
--endregion

--region 排位连战卡片
-- 备战前只显示模式名，备战后展开段位与节点序列
function XUiPanelDlcRelinkRoomBoss:RefreshFightModeCard()
    local isInPrepProcess = self._Control:IsInPrepProcess()
    self.PanelFightMode.gameObject:SetActiveEx(not isInPrepProcess)
    self.PanelConsecutiveFight.gameObject:SetActiveEx(isInPrepProcess)

    if not isInPrepProcess then
        local txtBoss = self.PanelFightMode:GetObject("TxtBoss")
        if txtBoss then
            txtBoss.text = self._Control:GetClientConfig("RoomBossFightModeLevelName")
        end
        local rawImage = self.PanelFightMode:GetObject("RawImage")
        if rawImage then
            rawImage:SetRawImageEx(self._Control:GetClientConfig("RoomBossFightModeLevelIcon"))
        end
        return
    end

    local imgRankIcon = self.PanelConsecutiveFight:GetObject("ImgRankIcon")
    if imgRankIcon then
        self:RefreshRankIcon(imgRankIcon)
    end

    local content = self.PanelConsecutiveFight:GetObject("Content")
    local gridBoss = self.PanelConsecutiveFight:GetObject("GridBoss")
    self:RefreshChooseLevelBoss(content, gridBoss)
end

---@param imgRankIcon UnityEngine.UI.Image
function XUiPanelDlcRelinkRoomBoss:RefreshRankIcon(imgRankIcon)
    local finalRankingId = self._Control:GetFinalRankingChallengeRankId()
    if not XTool.IsNumberValid(finalRankingId) then
        imgRankIcon.gameObject:SetActiveEx(false)
        return
    end
    imgRankIcon.gameObject:SetActiveEx(true)
    local icon = self._Control:GetFinalRankingIcon(finalRankingId)
    imgRankIcon:SetSprite(icon)
end

-- 节点序列：索引1复用prefab模板，其余克隆到content下
---@param content UnityEngine.RectTransform
---@param gridBoss UiObject
function XUiPanelDlcRelinkRoomBoss:RefreshChooseLevelBoss(content, gridBoss)
    if not content or not gridBoss then
        return
    end

    -- 节点关卡列表
    local levelIds = self._Control:GetFinalRankingPrepLevelIds()
    local levelCount = #levelIds
    if levelCount <= 0 then
        gridBoss.gameObject:SetActiveEx(false)
        return
    end

    for index = 1, levelCount do
        local grid = self.BossGridList[index]
        if not grid then
            grid = index == 1 and gridBoss or XUiHelper.Instantiate(gridBoss, content)
            self.BossGridList[index] = grid
        end
        grid.gameObject:SetActiveEx(true)
        -- 末位节点不需要指向下一个的箭头
        self:RefreshBossGrid(grid, levelIds[index], index < levelCount)
    end

    -- 多余的格子隐藏
    for index = levelCount + 1, #self.BossGridList do
        self.BossGridList[index].gameObject:SetActiveEx(false)
    end
end

-- 单个节点格子
---@param grid UiObject
---@param levelId number 隐藏节点为-1
---@param showArrow boolean
function XUiPanelDlcRelinkRoomBoss:RefreshBossGrid(grid, levelId, showArrow)
    if not grid then
        return
    end
    local isHidden = levelId == -1

    local imgArrow = grid:GetObject("ImgArrow")
    if imgArrow then
        imgArrow.gameObject:SetActiveEx(showArrow)
    end

    -- 隐藏节点用通用Boss图标
    local rImgBoss = grid:GetObject("RImgBoss")
    if rImgBoss then
        local icon = isHidden and self._Control:GetClientConfig("LevelBossHiddenNodeIcon") or self._Control:GetLevelRoomIcon(levelId)
        rImgBoss:SetRawImageEx(icon)
    end

    -- 隐藏节点无难度信息
    local rImgBossDiff = grid:GetObject("RImgBossDiff")
    if rImgBossDiff then
        local diff = not isHidden and self._Control:GetLevelChapterId(levelId) or 0
        local diffIcon = XTool.IsNumberValid(diff) and self._Control:GetClientConfig("LevelBossDifficultyIcon", diff) or ""
        rImgBossDiff:SetRawImageEx(diffIcon)
    end
end
--endregion

--region 更换关卡
-- 刷新更换图标
function XUiPanelDlcRelinkRoomBoss:RefreshChangeIcon()
    -- 备战阶段关卡已锁定，隐藏按钮
    if self._Control:IsInPrepProcess() then
        self.BtnBoss.gameObject:SetActiveEx(false)
        return
    end
    self.BtnBoss.gameObject:SetActiveEx(true)
    self.BtnBoss:SetSpriteVisible(self:CanChangeLevel())
end

-- 刷新红点：仅队长可换关卡时才检查新解锁
function XUiPanelDlcRelinkRoomBoss:RefreshRedPoint()
    local isShowRedPoint = self:CanChangeLevel() and XMVCA.XDlcRelink:CheckAllLevelHasNewUnlock()
    self.BtnBoss:ShowReddot(isShowRedPoint)
end

-- 是否有权更换关卡
function XUiPanelDlcRelinkRoomBoss:CanChangeLevel()
    ---@type XDlcTeam
    local team = XMVCA.XDlcRoom:GetTeam()
    if not team then
        return true
    end
    return team:IsSelfLeader()
end

function XUiPanelDlcRelinkRoomBoss:OnBtnBossClick()
    if not self._Control:IsTeachingLevelPass() then
        self._Control:OpenCommonTipText("FirstPlayTeachingLevelTip")
        return
    end
    if self._Control:IsRoomWaitingForFight() then
        self._Control:OpenCommonTipText("RoomWaitingForFightTips")
        return
    end
    if self:CanChangeLevel() then
        XLuaUiManager.Open("UiDlcRelinkChooseMode")
    else
        self._Control:OpenCommonTipText("RoomBossOnlyHomeownerTip")
    end
end
--endregion

return XUiPanelDlcRelinkRoomBoss
