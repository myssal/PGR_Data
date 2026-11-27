local XUiGridDlcRelinkCharacterCostItem = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterCostItem")

---@class XUiPanelDlcRelinkCharacterTalentDetail : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkCharacterTalent
---@field BtnCollapse XUiComponent.XUiButton
---@field BtnPreview XUiComponent.XUiButton
local XUiPanelDlcRelinkCharacterTalentDetail = XClass(XUiNode, "XUiPanelDlcRelinkCharacterTalentDetail")

function XUiPanelDlcRelinkCharacterTalentDetail:OnStart()
    self.GridCostItem.gameObject:SetActiveEx(false)
    self.PanelReset.gameObject:SetActiveEx(false)
    self.PanelInactive.gameObject:SetActiveEx(false)
    self.PanelMax.gameObject:SetActiveEx(false)
    self.BtnPreview.gameObject:SetActiveEx(false)

    ---@type XUiGridDlcRelinkCharacterCostItem[]
    self.CostGridList = {}

    -- 预览展开/收起状态（默认展开）
    self.IsVideoExpand = true
    self.IsResetState = false -- 是否处于回退状态
    self.IsPreviewNext = false -- 是否勾选了【下级预览】
    self:RegisterUiEvents()
end

function XUiPanelDlcRelinkCharacterTalentDetail:OnDisable()
    self:StopVideo()
end

---@param characterId number 角色Id
---@param styleType number 风格类型
---@param treeId number 天赋树Id
---@param talentId number 天赋Id
---@param rowUnlockPoint number 所在行解锁门槛
function XUiPanelDlcRelinkCharacterTalentDetail:Refresh(characterId, styleType, treeId, talentId, rowUnlockPoint)
    self.CharacterId = characterId
    self.StyleType = styleType
    self.TreeId = treeId
    self.TalentId = talentId
    self.RowUnlockPoint = rowUnlockPoint or 0

    self.PreviewLevel, self.CurLevel, self.MaxLevel, self.IsMax = self._Control:GetTalentPreviewLevel(characterId, styleType, talentId)
    self.PanelReset.gameObject:SetActiveEx(false)
    self.IsResetState = false
    self.IsPreviewNext = false -- 重新选中/刷新时，下级预览勾选复位

    self:RefreshDetail()
end

--- 刷新详情各区
function XUiPanelDlcRelinkCharacterTalentDetail:RefreshDetail()
    self.IsSectionUnlocked = self._Control:CheckTalentRowUnlock(self.CharacterId, self.StyleType, self.RowUnlockPoint)
    self:RefreshPreviewBtn()
    self:RefreshTitle()
    self:RefreshInfo()
    self:RefreshCost()
    self:RefreshVideo()
    self:RefreshState()
end

-- 标题栏等级 / 天赋效果共用的展示等级
-- 1）等级=0：显示下一预览等级
-- 2）0＜等级＜满级：默认显示当前等级，勾选【下级预览】后显示下一预览等级
-- 3）等级=满级 或 回退状态：显示当前等级
function XUiPanelDlcRelinkCharacterTalentDetail:GetShowLevel()
    if self.IsResetState or self.IsMax then
        return self.CurLevel
    end
    if self.CurLevel <= 0 then
        return self.PreviewLevel
    end
    return self.IsPreviewNext and self.PreviewLevel or self.CurLevel
end

--region 标题
function XUiPanelDlcRelinkCharacterTalentDetail:RefreshTitle()
    local icon = self._Control:GetTalentIcon(self.TalentId)
    if not string.IsNilOrEmpty(icon) then
        self.ImgIconTalent:SetSprite(icon)
    end
    self.TxtTalentName.text = self._Control:GetTalentName(self.TalentId)
    self.TxtTalentLv.text = string.format("%d/%d", self:GetShowLevel(), self.MaxLevel)
    -- 回退按钮：仅点亮过（等级>0）且非回退状态时显示
    self.BtnReset.gameObject:SetActiveEx(not self.IsResetState and self.CurLevel > 0)
end
--endregion

--region 天赋效果
function XUiPanelDlcRelinkCharacterTalentDetail:RefreshInfo()
    self.TxtTalentDec.text = self._Control:GetTalentDesc(self.TalentId, self:GetShowLevel())
end
--endregion

--region 下级预览勾选项
-- 仅 0＜等级＜满级 且非回退状态时显示，默认不勾选
function XUiPanelDlcRelinkCharacterTalentDetail:RefreshPreviewBtn()
    local isShow = not self.IsResetState and self.CurLevel > 0 and not self.IsMax
    self.BtnPreview.gameObject:SetActiveEx(isShow)
    if not isShow then
        self.IsPreviewNext = false
        return
    end
    self.BtnPreview:SetButtonState(self.IsPreviewNext and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end
--endregion

--region 消耗材料
function XUiPanelDlcRelinkCharacterTalentDetail:RefreshCost()
    -- 清理旧的消耗格子
    for _, grid in ipairs(self.CostGridList) do
        if grid then
            grid:Close()
        end
    end
    -- 分区未解锁 或 已满级时不显示消耗
    if not self.IsSectionUnlocked or self.IsMax then
        self.Title.gameObject:SetActiveEx(false)
        self.PanelCost.gameObject:SetActiveEx(false)
        return
    end
    -- 仅展示目标等级尚未支付的金币和 Relink 道具。
    local costList = self._Control:GetTalentCostList(self.CharacterId, self.StyleType, self.TalentId, self.PreviewLevel)
    if XTool.IsTableEmpty(costList) then
        self.Title.gameObject:SetActiveEx(false)
        self.PanelCost.gameObject:SetActiveEx(false)
        return
    end
    self.Title.gameObject:SetActiveEx(true)
    self.PanelCost.gameObject:SetActiveEx(true)
    -- 刷新消耗格子
    for index, cost in ipairs(costList) do
        local grid = self.CostGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridCostItem, self.PanelCost)
            grid = XUiGridDlcRelinkCharacterCostItem.New(go, self, handler(self, self.OnCostItemClick))
            self.CostGridList[index] = grid
        end
        grid:Open()
        local haveCount = XGoodsCommonManager.GetGoodsCurrentCount(cost.TemplateId)
        grid:Refresh(cost.TemplateId, haveCount, cost.Count)
    end
end

function XUiPanelDlcRelinkCharacterTalentDetail:OnCostItemClick(itemId)
    XLuaUiManager.Open("UiDlcRelinkPopupItemDetail", itemId)
end
--endregion

--region 预览视频/图片
function XUiPanelDlcRelinkCharacterTalentDetail:RefreshVideo()
    local level = self:GetShowLevel()
    local videoConfigId = self._Control:GetTalentVideoConfigId(self.TalentId, level)
    local image = self._Control:GetTalentImage(self.TalentId, level)

    local hasVideo = XTool.IsNumberValid(videoConfigId)
    local hasImage = not string.IsNilOrEmpty(image)

    local hasContent = hasVideo or hasImage
    self.PanelVideo.gameObject:SetActiveEx(hasContent and self.IsVideoExpand)

    if hasContent and self.IsVideoExpand then
        if hasVideo then
            self.Image.gameObject:SetActiveEx(false)
            self.VideoPlayerGroup.gameObject:SetActiveEx(true)
            self.VideoPlayer.gameObject:SetActiveEx(true)
            self.VideoPlayer:SetInfoByVideoId(videoConfigId)
            self.VideoPlayer:RePlay()
        elseif hasImage then
            self.Image.gameObject:SetActiveEx(true)
            self:StopVideo()
            self.VideoPlayerGroup.gameObject:SetActiveEx(false)
            self.Image:SetSprite(image)
        end
    else
        self:StopVideo()
    end
    self:RefreshCollapseBtn(hasContent)
end

function XUiPanelDlcRelinkCharacterTalentDetail:StopVideo()
    if self.VideoPlayer then
        self.VideoPlayer:Stop()
        self.VideoPlayer.gameObject:SetActiveEx(false)
    end
end

function XUiPanelDlcRelinkCharacterTalentDetail:RefreshCollapseBtn(isShowBtn)
    self.BtnCollapse.gameObject:SetActiveEx(isShowBtn)
    self.BtnCollapse:SetButtonState(self.IsVideoExpand and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end
--endregion

--region 状态
function XUiPanelDlcRelinkCharacterTalentDetail:RefreshState()
    if self.IsResetState then
        return
    end

    -- 分区未解锁 / 前置未激活
    local isSectionLock = not self.IsSectionUnlocked
    local isPreLock = not self._Control:CheckTalentPreUnlock(self.CharacterId, self.StyleType, self.TalentId)
    local isActive = not self.IsMax and not isSectionLock and not isPreLock

    self.BtnActive.gameObject:SetActiveEx(isActive)
    self.PanelMax.gameObject:SetActiveEx(self.IsMax)
    self.PanelInactive.gameObject:SetActiveEx(not self.IsMax and (isSectionLock or isPreLock))

    if self.IsMax then
        return
    end

    if isActive then
        self:RefreshActiveBtn()
    elseif isSectionLock then
        local tips = self._Control:GetClientConfig("CharacterTalentSectionLockTips")
        self.TxtInactiveTips.text = string.format(tips, self.RowUnlockPoint)
    elseif isPreLock then
        self.TxtInactiveTips.text = self._Control:GetClientConfig("CharacterTalentPreLockTips")
    end
end

--- 刷新激活按钮
function XUiPanelDlcRelinkCharacterTalentDetail:RefreshActiveBtn()
    local needPoint = self._Control:GetTalentUsePoint(self.TalentId, self.PreviewLevel)
    local isPointEnough = self._Control:GetTalentPointOwnCount(self.CharacterId, self.StyleType) >= needPoint

    local talentPointIcon = self._Control:GetClientConfig("CharacterTalentPointIcon")
    if not string.IsNilOrEmpty(talentPointIcon) then
        self.BtnActive:SetSprite(talentPointIcon)
    end

    local talentPointColor = self._Control:GetClientConfig("CharacterTalentPointColor", isPointEnough and 1 or 2)
    self.BtnActive:SetNameAndColorByGroup(1, needPoint, XUiHelper.Hexcolor2Color(talentPointColor))

    local isConditionUnlocked = self._Control:CheckTalentActivateCondition(self.TalentId, self.PreviewLevel)
    self.BtnActive:SetDisable(not isConditionUnlocked)
end
--endregion

--region 按钮
function XUiPanelDlcRelinkCharacterTalentDetail:RegisterUiEvents()
    self.BtnActive:AddEventListener(handler(self, self.OnBtnActiveClick), true, true, 0.5)
    self.BtnReset:AddEventListener(handler(self, self.OnBtnResetClick))
    self.BtnCollapse:AddEventListener(handler(self, self.OnBtnCollapseClick))
    self.BtnRecovery:AddEventListener(handler(self, self.OnBtnRecoveryClick), true, true, 0.5)
    self.BtnCancel:AddEventListener(handler(self, self.OnBtnCancelClick))
    self.BtnPreview:AddEventListener(handler(self, self.OnBtnPreviewClick))
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
end

-- 激活/升级天赋
function XUiPanelDlcRelinkCharacterTalentDetail:OnBtnActiveClick()
    local isConditionUnlocked, conditionDesc = self._Control:CheckTalentActivateCondition(self.TalentId, self.PreviewLevel)
    if not isConditionUnlocked then
        self._Control:OpenCommonTipMsg(conditionDesc)
        return
    end
    local isEnough, isPointEnough = self._Control:CheckTalentActivateEnough(self.CharacterId, self.StyleType, self.TalentId, self.PreviewLevel)
    if not isEnough then
        local tips = self._Control:GetClientConfig("CharacterTalentCostNotEnough", isPointEnough and 1 or 2)
        self._Control:OpenCommonTipMsg(tips)
        return
    end
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    -- 激活成功后走 EVENT_DLC_RELINK_TALENT_CHANGE，由天赋页统一刷新天赋树与本详情
    self._Control:RequestActivateTalent(self.CharacterId, self.StyleType, self.TalentId, function()
        self.Parent:PlayTalentEffect(self.CharacterId, self.StyleType, self.TalentId)
    end)
end

-- 进入回退状态
function XUiPanelDlcRelinkCharacterTalentDetail:OnBtnResetClick()
    self.IsResetState = true
    self.BtnActive.gameObject:SetActiveEx(false)
    self.PanelMax.gameObject:SetActiveEx(false)
    self.PanelInactive.gameObject:SetActiveEx(false)
    self.Title.gameObject:SetActiveEx(false)
    self.PanelCost.gameObject:SetActiveEx(false)
    self.PanelReset.gameObject:SetActiveEx(true)

    self:RefreshPreviewBtn()
    self:RefreshTitle()
    self:RefreshInfo()
    self:RefreshVideo()

    local icon = self._Control:GetClientConfig("CharacterTalentPointIcon")
    if not string.IsNilOrEmpty(icon) then
        self.ImgResetPoint:SetSprite(icon)
    end
    self.TxtResetNum.text = self._Control:GetTalentResetReturnPoint(self.CharacterId, self.StyleType, self.TalentId)
end

-- 展开/收起
function XUiPanelDlcRelinkCharacterTalentDetail:OnBtnCollapseClick()
    self.IsVideoExpand = self.BtnCollapse:GetToggleState()
    self:RefreshVideo()
end

-- 确认回退
function XUiPanelDlcRelinkCharacterTalentDetail:OnBtnRecoveryClick()
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    self._Control:RequestDeactivateTalent(self.CharacterId, self.StyleType, self.TalentId, function()
        self._Control:OpenCommonLeftTipDialogByKey("CharacterTalentResetReturnedTips")
    end)
end

-- 取消回退
function XUiPanelDlcRelinkCharacterTalentDetail:OnBtnCancelClick()
    self.PanelReset.gameObject:SetActiveEx(false)
    self.IsResetState = false
    self:RefreshDetail()
end

-- 下级预览勾选/取消
function XUiPanelDlcRelinkCharacterTalentDetail:OnBtnPreviewClick()
    self.IsPreviewNext = self.BtnPreview:GetToggleState()
    self:RefreshTitle()
    self:RefreshInfo()
    self:RefreshVideo()
end

function XUiPanelDlcRelinkCharacterTalentDetail:OnBtnCloseClick()
    self.Parent:CloseTalentDetail()
end
--endregion

return XUiPanelDlcRelinkCharacterTalentDetail
