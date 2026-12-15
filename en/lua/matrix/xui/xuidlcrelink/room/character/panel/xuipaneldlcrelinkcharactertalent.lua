local XUiCommonRollingNumber = require("XUi/XUiCommon/XUiCommonRollingNumber")
local XUiGridDlcRelinkCharacterTalentGroup = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterTalentGroup")

---@class XUiPanelDlcRelinkCharacterTalent : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkCharacter
---@field Content UnityEngine.RectTransform
local XUiPanelDlcRelinkCharacterTalent = XClass(XUiNode, "XUiPanelDlcRelinkCharacterTalent")

function XUiPanelDlcRelinkCharacterTalent:OnStart()
    self.PanelTalentGroup.gameObject:SetActiveEx(false)
    self.PanelTalentDetail.gameObject:SetActiveEx(false)

    ---@type XUiGridDlcRelinkCharacterTalentGroup[]
    self.TalentGroupList = {} -- 天赋组列表
    ---@type table<number, XUiGridDlcRelinkCharacterTalentNode>
    self.TalentNodeGridMap = {} -- key:talentId

    -- 天赋评分滚动
    self.CurScore = 0
    self.ScoreRollingDuration = self._Control:GetTonumberClientConfig("AbilityRollingDuration")
    ---@type XUiCommonRollingNumber
    self.ScoreRolling = XUiCommonRollingNumber.New(nil, handler(self, self.OnScoreRollingRefresh), nil)

    self.CurSelectTalentId = 0
    self.CurSelectRowUnlockPoint = 0
    self.IsDetailLayout = false -- 是否处于天赋详情布局

    self:InitScrollView()
    self:RegisterUiEvents()
end

function XUiPanelDlcRelinkCharacterTalent:OnDisable()
    self.Parent:StopTalentDetailLayoutAnimation()
    self:StopDetailLayoutMove()
end

function XUiPanelDlcRelinkCharacterTalent:OnDestroy()
    if self.ScoreRolling then
        self.ScoreRolling:Kill()
        self.ScoreRolling = nil
    end
end

function XUiPanelDlcRelinkCharacterTalent:Refresh(characterId)
    local isSameCharacter = self.CharacterId == characterId
    self.CharacterId = characterId
    self.StyleType = self._Control:GetStyleTypeByCharacterId(characterId)
    self.TreeId = self._Control:GetCharacterTreeId(characterId, self.StyleType)
    self.CurSelectTalentId = 0
    self.CurSelectRowUnlockPoint = 0

    -- 切换角色时直接显示评分（不滚动），同一角色养成变化时滚动
    self:RefreshTalentScore(isSameCharacter)
    self:RefreshTalentTree()
    self:CloseTalentDetail()
end

function XUiPanelDlcRelinkCharacterTalent:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_TALENT_CHANGE,
    }
end

function XUiPanelDlcRelinkCharacterTalent:OnNotify(event, ...)
    local args = { ... }
    if event == XEventId.EVENT_DLC_RELINK_TALENT_CHANGE then
        if args[1] == self.CharacterId then
            self:RefreshTalentScore(true)
            self:RefreshTalentTree()
            if XTool.IsNumberValid(self.CurSelectTalentId) then
                self:RefreshTalentDetail(self.CurSelectTalentId)
            end
        end
    end
end

-- 解锁/升级成功后重播特效。
---@param characterId number
---@param styleType number
---@param talentId number
function XUiPanelDlcRelinkCharacterTalent:PlayTalentEffect(characterId, styleType, talentId)
    if not self:IsValid() or not self:IsNodeShow() or self.CharacterId ~= characterId or self.StyleType ~= styleType then
        return
    end
    local talentGrid = self.TalentNodeGridMap[talentId]
    if talentGrid then
        talentGrid:PlayTalentEffect()
    end
end

--region 天赋评分 / 已消耗天赋点
---@param isRolling boolean 是否播放数字滚动效果
function XUiPanelDlcRelinkCharacterTalent:RefreshTalentScore(isRolling)
    -- 天赋评分
    local score = self._Control:GetTalentTotalScore(self.CharacterId, self.StyleType)
    if isRolling and score ~= self.CurScore then
        self.TxtTalentScore.text = self.CurScore
        self.ScoreRolling:Play(self.CurScore, score, self.ScoreRollingDuration)
    else
        self.ScoreRolling:Kill()
        self.TxtTalentScore.text = score
    end
    self.CurScore = score

    -- 已消耗的天赋点 + 图标
    local totalPoint = self._Control:GetCharacterTotalTalentPoint(self.CharacterId)
    local usedPoint = self._Control:GetTalentTreeUsedPoints(self.CharacterId, self.StyleType)
    self.TxtTalentCost.text = string.format("%d/%d", usedPoint, totalPoint)
    local icon = self._Control:GetClientConfig("CharacterTalentPointIcon")
    if not string.IsNilOrEmpty(icon) then
        self.ImgTalent:SetSprite(icon)
    end
end

function XUiPanelDlcRelinkCharacterTalent:OnScoreRollingRefresh(value)
    self.TxtTalentScore.text = value
end
--endregion

--region 天赋树
function XUiPanelDlcRelinkCharacterTalent:RefreshTalentTree()
    if not XTool.IsNumberValid(self.TreeId) then
        XLog.Error("天赋树Id无效，CharacterId:", self.CharacterId, " StyleType:", self.StyleType)
        return
    end

    -- 每次重建节点映射
    self.TalentNodeGridMap = {}
    local treeConfigIds = self._Control:GetTalentTreeNodeIds(self.TreeId)
    local treeCount = XTool.IsTableEmpty(treeConfigIds) and 0 or #treeConfigIds

    for index = 1, treeCount do
        local configId = treeConfigIds[index]
        local talentGroup = self.TalentGroupList[index]
        if not talentGroup then
            local go = XUiHelper.Instantiate(self.PanelTalentGroup, self.Content)
            talentGroup = XUiGridDlcRelinkCharacterTalentGroup.New(go, self, handler(self, self.OnTalentGridClick))
            self.TalentGroupList[index] = talentGroup
        end
        talentGroup:Open()
        -- 最后一行不显示分隔线
        talentGroup:Refresh(self.CharacterId, self.StyleType, self.TreeId, configId, self.CurSelectTalentId, index ~= treeCount)
    end

    -- 隐藏多余的天赋组
    for index = treeCount + 1, #self.TalentGroupList do
        self.TalentGroupList[index]:Close()
    end
end

-- 由天赋组回调，注册单个节点到映射
---@param talentGrid XUiGridDlcRelinkCharacterTalentNode
function XUiPanelDlcRelinkCharacterTalent:AddTalentNodeGrid(talentId, talentGrid)
    self.TalentNodeGridMap[talentId] = talentGrid
end
--endregion

--region 节点点击
---@param talentGrid XUiGridDlcRelinkCharacterTalentNode
function XUiPanelDlcRelinkCharacterTalent:OnTalentGridClick(talentGrid)
    local talentId = talentGrid:GetTalentId()
    if self.CurSelectTalentId == talentId then
        self:CloseTalentDetail()
        return
    end
    local isDetailLayout = self.IsDetailLayout
    -- 更新选中高亮
    self:SelectTalentNode(talentId, talentGrid:GetRowUnlockPoint())
    self:RefreshTalentDetail(talentId)
    -- 首次展开由布局动画同步滚动，已展开时才单独滚动。
    if isDetailLayout then
        self:ScrollToSelectNode(talentGrid)
    end
end

-- 选中节点
function XUiPanelDlcRelinkCharacterTalent:SelectTalentNode(talentId, rowUnlockPoint)
    if XTool.IsNumberValid(self.CurSelectTalentId) and self.TalentNodeGridMap[self.CurSelectTalentId] then
        self.TalentNodeGridMap[self.CurSelectTalentId]:SetSelect(false)
    end
    self.CurSelectTalentId = talentId
    self.CurSelectRowUnlockPoint = rowUnlockPoint or 0
    if self.TalentNodeGridMap[talentId] then
        self.TalentNodeGridMap[talentId]:SetSelect(true)
    end
end

-- 取消节点选中
function XUiPanelDlcRelinkCharacterTalent:UnselectTalentNode()
    if XTool.IsNumberValid(self.CurSelectTalentId) and self.TalentNodeGridMap[self.CurSelectTalentId] then
        self.TalentNodeGridMap[self.CurSelectTalentId]:SetSelect(false)
    end
    self.CurSelectTalentId = 0
    self.CurSelectRowUnlockPoint = 0
end
--endregion

--region 选中节点滚动定位
function XUiPanelDlcRelinkCharacterTalent:InitScrollView()
    self.ScrollDuration = self._Control:GetTonumberClientConfig("CharacterTalentScrollDuration")
    -- 停靠位与免滚区间（Viewport 坐标系）
    self.ScrollTargetX = self._Control:GetTonumberClientConfig("CharacterTalentScrollTargetX")
    self.ScrollMaxX = self._Control:GetTonumberClientConfig("CharacterTalentScrollMaxX")
    self.ScrollMinX = self._Control:GetTonumberClientConfig("CharacterTalentScrollMinX")
    self.ScrollRect = self.PanelTalentViewList.gameObject:GetComponent(typeof(CS.UnityEngine.UI.ScrollRect))
    -- 状态与回调随面板复用
    self._DetailLayoutMoveData = {
        StartX = 0,
        TargetX = 0,
        StartViewWidth = 0,
        ViewWidthDelta = 0,
        ScrollRectEnabled = true,
    }
    self._StartDetailLayoutMoveCb = handler(self, self.StartDetailLayoutMove)
    self._StopDetailLayoutMoveCb = handler(self, self.StopDetailLayoutMove)
    self._RefreshDetailLayoutCb = handler(self, self.RefreshDetailLayout)
end

-- 计算选中节点的期望停靠位置。
---@param talentGrid XUiGridDlcRelinkCharacterTalentNode
---@return number Content 局部横坐标
function XUiPanelDlcRelinkCharacterTalent:GetSelectNodeScrollPosX(talentGrid)
    local nodeX = self.Content:InverseTransformPoint(talentGrid.Transform.position).x
    local curPosX = self.Content.localPosition.x
    -- Content 是 Viewport 的直接子物体，相加即节点在 Viewport 下的横坐标。
    local nodeViewX = curPosX + nodeX
    if nodeViewX >= self.ScrollMinX and nodeViewX <= self.ScrollMaxX then
        return curPosX
    end
    return self.ScrollTargetX - nodeX
end

-- 把选中节点滚到停靠位
---@param talentGrid XUiGridDlcRelinkCharacterTalentNode
function XUiPanelDlcRelinkCharacterTalent:ScrollToSelectNode(talentGrid)
    if XTool.UObjIsNil(self.ScrollRect) then
        return
    end
    local tarPosX = self:ClampScrollPosX(self:GetSelectNodeScrollPosX(talentGrid))
    -- 限制完与当前位置重合，无需滚动。
    if math.abs(tarPosX - self.Content.localPosition.x) < 1 then
        return
    end
    self:PlayScrollViewMove(tarPosX)
end

-- 边缘节点按 ScrollTargetX 停靠会把内容拉出边界，限制在两侧都不露白的范围内
---@param viewRect UnityEngine.Rect|nil 本帧已读取的视口范围，可复用
---@return number 限制后的 Content.localPosition.x
function XUiPanelDlcRelinkCharacterTalent:ClampScrollPosX(tarPosX, viewRect)
    local viewport = self.ScrollRect.viewport
    if XTool.UObjIsNil(viewport) then
        return tarPosX
    end
    viewRect = viewRect or viewport.rect
    local contentRect = self.Content.rect
    -- 内容左边界贴 Viewport 左边界（左对齐）时的上限
    local maxPosX = viewRect.xMin - contentRect.xMin
    -- 内容右边界贴 Viewport 右边界（右对齐）时的下限
    local minPosX = viewRect.xMax - contentRect.xMax
    -- 内容比可视区窄时两个约束无法同时满足，取左对齐
    if minPosX > maxPosX then
        return maxPosX
    end
    return XMath.Clamp(tarPosX, minPosX, maxPosX)
end

function XUiPanelDlcRelinkCharacterTalent:PlayScrollViewMove(tarPosX)
    local tarPos = self.Content.localPosition
    tarPos.x = tarPosX
    XLuaUiManager.SetMask(true, self.Parent.Name)
    self:DoMove(self.Content, tarPos, self.ScrollDuration, XUiHelper.EaseType.Sin, function()
        XLuaUiManager.SetMask(false, self.Parent.Name)
    end)
end
--endregion

--region 天赋详情
function XUiPanelDlcRelinkCharacterTalent:RefreshTalentDetail(talentId)
    if not self.PanelTalentDetailNode then
        local XUiPanelDlcRelinkCharacterTalentDetail = require("XUi/XUiDlcRelink/Room/Character/Panel/XUiPanelDlcRelinkCharacterTalentDetail")
        ---@type XUiPanelDlcRelinkCharacterTalentDetail
        self.PanelTalentDetailNode = XUiPanelDlcRelinkCharacterTalentDetail.New(self.PanelTalentDetail, self)
    end
    self:SetDetailLayout(true)
    self.PanelTalentDetailNode:Open()
    self.PanelTalentDetailNode:Refresh(self.CharacterId, self.StyleType, self.TreeId, talentId, self.CurSelectRowUnlockPoint)
end

function XUiPanelDlcRelinkCharacterTalent:CloseTalentDetail()
    if self.PanelTalentDetailNode then
        self.PanelTalentDetailNode:Close()
    else
        self.PanelTalentDetail.gameObject:SetActiveEx(false)
    end
    self:SetDetailLayout(false)
    -- 取消节点选中
    self:UnselectTalentNode()
end

-- 展开/收起时跟随布局动画调整 Content。
---@param isShow boolean 是否处于天赋详情
function XUiPanelDlcRelinkCharacterTalent:SetDetailLayout(isShow)
    if self.IsDetailLayout == isShow then
        return
    end
    self.IsDetailLayout = isShow
    self.Parent:SetTalentDetailLayout(isShow, self._StopDetailLayoutMoveCb, self._StartDetailLayoutMoveCb)
end

function XUiPanelDlcRelinkCharacterTalent:StartDetailLayoutMove()
    local playable = self.Parent:FindPlayable(self.IsDetailLayout and "PanelMoveToLeft" or "PanelMoveToRight")
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.Content)
    local startX = self.Content:GetLocalPosition()
    local targetX = self.IsDetailLayout and self:GetSelectNodeScrollPosX(self.TalentNodeGridMap[self.CurSelectTalentId]) or startX
    local move = self._DetailLayoutMoveData
    move.StartX = startX
    move.StartViewWidth = self.ScrollRect.viewport.rect.width
    move.ScrollRectEnabled = self.ScrollRect.enabled
    self._DetailLayoutMove = move
    -- 遮罩只拦输入，仍需暂停 ScrollRect 的惯性/弹性，避免抢写 Content。
    self.ScrollRect:StopMovement()
    self.ScrollRect.enabled = false

    -- 同帧采样终态并还原起点，先确定合法终点，避免途中触边后改变移动节奏。
    playable.time = playable.duration
    playable:Evaluate()
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.Content)
    local viewRect = self.ScrollRect.viewport.rect
    move.TargetX = self:ClampScrollPosX(targetX, viewRect)
    move.ViewWidthDelta = viewRect.width - move.StartViewWidth
    playable.time = 0
    playable:Evaluate()
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.Content)

    if not self._DetailLayoutMoveBehaviour then
        self._DetailLayoutMoveBehaviour = self.GameObject:AddComponent(typeof(CS.XLuaBehaviour))
    end
    self._DetailLayoutMoveBehaviour.LuaLateUpdate = self._RefreshDetailLayoutCb
end

-- 直接跟随 PanelMove 的实际宽度曲线。
function XUiPanelDlcRelinkCharacterTalent:RefreshDetailLayout()
    local move = self._DetailLayoutMove
    if not move then
        return
    end
    local content = self.Content
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(content)
    local viewRect = self.ScrollRect.viewport.rect
    -- 宽度未变化时直接使用目标位置，避免程序化切换或等宽动画产生零分母。
    local progress = 1
    if move.ViewWidthDelta ~= 0 then
        progress = XMath.Clamp((viewRect.width - move.StartViewWidth) / move.ViewWidthDelta, 0, 1)
    end
    local targetX = move.StartX + (move.TargetX - move.StartX) * progress
    -- 内容比视口窄或布局发生变化时，仍保持合法边界。
    local clampedX = self:ClampScrollPosX(targetX, viewRect)
    local x, y, z = content:GetLocalPosition()
    if x ~= clampedX then
        content:SetLocalPosition(clampedX, y, z)
    end
end

-- 正常结束补齐末帧；中断、隐藏和销毁只清理，不跳到终点。
---@param isCompleted boolean|nil 是否正常播完
function XUiPanelDlcRelinkCharacterTalent:StopDetailLayoutMove(isCompleted)
    local move = self._DetailLayoutMove
    if not move then
        return
    end
    if isCompleted then
        self:RefreshDetailLayout()
    end
    self._DetailLayoutMove = nil
    if not XTool.UObjIsNil(self._DetailLayoutMoveBehaviour) then
        self._DetailLayoutMoveBehaviour.LuaLateUpdate = nil
    end
    if not XTool.UObjIsNil(self.ScrollRect) then
        self.ScrollRect.enabled = move.ScrollRectEnabled
    end
end

-- 天赋详情是否正在展示
function XUiPanelDlcRelinkCharacterTalent:IsTalentDetailShow()
    return self.PanelTalentDetailNode ~= nil and self.PanelTalentDetailNode:IsNodeShow()
end
--endregion

function XUiPanelDlcRelinkCharacterTalent:RegisterUiEvents()
    self.BtnActivateAll:AddEventListener(handler(self, self.OnBtnActivateAllClick), true, true, 0.5)
    self.BtnResetAll:AddEventListener(handler(self, self.OnBtnResetAllClick), true, true, 0.5)
end

function XUiPanelDlcRelinkCharacterTalent:OnBtnActivateAllClick()
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    self._Control:RequestOneKeyUpgradeTalent(self.CharacterId, self.StyleType)
end

function XUiPanelDlcRelinkCharacterTalent:OnBtnResetAllClick()
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    self._Control:RequestOneKeyResetTalent(self.CharacterId, self.StyleType)
end

return XUiPanelDlcRelinkCharacterTalent
