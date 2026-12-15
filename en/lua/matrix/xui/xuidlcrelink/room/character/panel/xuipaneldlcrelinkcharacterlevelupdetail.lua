local XUiGridDlcRelinkCharacterLevelUpProperty = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterLevelUpProperty")
local XUiGridDlcRelinkCharacterLevelUpTalent = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterLevelUpTalent")
local XUiGridDlcRelinkCharacterCostItem = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterCostItem")

---@class XUiPanelDlcRelinkCharacterLevelUpDetail : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkCharacter
local XUiPanelDlcRelinkCharacterLevelUpDetail = XClass(XUiNode, "XUiPanelDlcRelinkCharacterLevelUpDetail")

local LevelUpEffectDurationMs = 1500

function XUiPanelDlcRelinkCharacterLevelUpDetail:OnStart()
    self.PropertyItem.gameObject:SetActiveEx(false)
    self.TalentItem.gameObject:SetActiveEx(false)
    self.GridCostItem.gameObject:SetActiveEx(false)
    self.TagLevelMax.gameObject:SetActiveEx(false)
    self.TxtLvMax.gameObject:SetActiveEx(false)
    self.PropertyNone.gameObject:SetActiveEx(false)
    self.TalentNone.gameObject:SetActiveEx(false)

    ---@type XUiGridDlcRelinkCharacterLevelUpProperty[]
    self.PropertyGridList = {}
    ---@type XUiGridDlcRelinkCharacterLevelUpTalent
    self.TalentGridNode = nil
    ---@type XUiGridDlcRelinkCharacterCostItem[]
    self.CostGridList = {}
    ---@type table<number, number>
    self.AddBooks = {} -- 已置入经验书 itemId → 数量
    self:RegisterUiEvents()
    -- 升级特效
    self.UpEffect = XUiHelper.TryGetComponent(self.Transform, "Effect")
    if self.UpEffect then
        self.UpEffect.gameObject:SetActiveEx(false)
    end
end

function XUiPanelDlcRelinkCharacterLevelUpDetail:OnDisable()
    self:StopLevelUpEffect()
end

function XUiPanelDlcRelinkCharacterLevelUpDetail:Refresh(characterId)
    self:StopLevelUpEffect()
    self.CharacterId = characterId
    -- 切换/重进时清空已置入材料
    self.AddBooks = {}
    self:RefreshAll()
end

function XUiPanelDlcRelinkCharacterLevelUpDetail:RefreshAll()
    self.IsMax = self._Control:IsCharacterMaxLevel(self.CharacterId)
    self:RefreshLevelUpCondition()
    -- 条件受限时清空材料，避免保留无法升级的经验预览。
    if self.IsLevelUpLocked then
        self.AddBooks = {}
    end
    self.Preview = self._Control:CalcCharacterLevelUpPreview(self.CharacterId, self.AddBooks)
    self:RefreshLevelInfo()
    self:RefreshPreview()
    self:RefreshCost()
    self:RefreshBtn()
end

function XUiPanelDlcRelinkCharacterLevelUpDetail:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_CHARACTER_LEVEL_CHANGE,
    }
end

function XUiPanelDlcRelinkCharacterLevelUpDetail:OnNotify(event, ...)
    local args = { ... }
    if event == XEventId.EVENT_DLC_RELINK_CHARACTER_LEVEL_CHANGE then
        if args[1] == self.CharacterId then
            -- 已置入材料失效，重置并刷新
            self.AddBooks = {}
            self:RefreshAll()
        end
    end
end

function XUiPanelDlcRelinkCharacterLevelUpDetail:RefreshLevelUpCondition()
    self.IsLevelUpLocked = false
    self.LevelUpConditionDesc = nil
    if not self.IsMax then
        local curLevel = self._Control:GetCharacterCurLevel(self.CharacterId)
        local isUnlocked, conditionDesc = self._Control:CheckCharacterLevelUpCondition(self.CharacterId, curLevel)
        self.IsLevelUpLocked = not isUnlocked
        self.LevelUpConditionDesc = conditionDesc
    end
end

function XUiPanelDlcRelinkCharacterLevelUpDetail:PlayLevelUpEffect(onFinish)
    if not self.UpEffect then
        onFinish()
        return
    end

    self.Parent:SyncLevelUpEffectPosition(self.UpEffect)
    self.UpEffect.gameObject:SetActiveEx(false)
    self.UpEffect.gameObject:SetActiveEx(true)
    XLuaUiManager.SetMask(true, self.Parent.Name)
    self.LevelUpEffectTimer = XScheduleManager.ScheduleOnce(function()
        self:StopLevelUpEffect()
        onFinish()
    end, LevelUpEffectDurationMs)
end

function XUiPanelDlcRelinkCharacterLevelUpDetail:StopLevelUpEffect()
    if self.LevelUpEffectTimer then
        XScheduleManager.UnSchedule(self.LevelUpEffectTimer)
        self.LevelUpEffectTimer = nil
    end
    if XLuaUiManager.IsMaskShow(self.Parent.Name) then
        XLuaUiManager.SetMask(false, self.Parent.Name)
    end
    if not XTool.UObjIsNil(self.UpEffect) then
        self.UpEffect.gameObject:SetActiveEx(false)
    end
end

--region 等级与经验预览
function XUiPanelDlcRelinkCharacterLevelUpDetail:RefreshLevelInfo()
    local hasAdd = self.Preview.AddExp > 0

    -- 当前等级
    local levelDesc = self._Control:GetClientConfig("CharacterLevelDesc")
    self.TxtCurrentLevel.text = string.format(levelDesc, self.Preview.CurLevel)

    -- 预计提升后等级（仅触发升级时显示箭头与目标等级）
    local isLevelUp = self.Preview.IsLevelUp
    self.TxtNextLevel.gameObject:SetActiveEx(isLevelUp)
    self.NextArrow.gameObject:SetActiveEx(isLevelUp)
    if isLevelUp then
        self.TxtNextLevel.text = string.format(levelDesc, self.Preview.PreviewLevel)
    end

    -- 满级标（当前已满级 或 预览可升满）
    self.TagLevelMax.gameObject:SetActiveEx(self.IsMax or self.Preview.IsMaxAfter)

    -- 实际经验与预览经验分开显示，跨级预览仅显示预览条。
    self.ImgCurrentProgress.gameObject:SetActiveEx(self.IsMax or not isLevelUp)
    self.ImgCurrentPreview.gameObject:SetActiveEx(not self.IsMax and hasAdd)

    -- 已满级：隐藏经验数值，进度条置满，无需再计算
    if self.IsMax then
        self.TxtMaxLevel.gameObject:SetActiveEx(false)
        self.ImgCurrentProgress.fillAmount = 1
        self.TxtExp.text = self._Control:GetClientConfig("CharacterLevelMaxDesc")
        return
    end

    self.TxtExp.text = string.format("%s/%s", self.Preview.CurExp, self.Preview.CurNeedExp)
    self.TxtMaxLevel.gameObject:SetActiveEx(hasAdd)
    if hasAdd then
        self.TxtMaxLevel.text = string.format("+%s", self.Preview.AddExp)
    end
    local needExp = self.Preview.CurNeedExp
    self.ImgCurrentProgress.fillAmount = needExp > 0 and self.Preview.CurExp / needExp or 0
    if self.Preview.IsMaxAfter then
        self.ImgCurrentPreview.fillAmount = 1
    elseif hasAdd then
        -- 未满级时，按预览等级下的剩余经验计算比例。
        local previewNeedExp = self._Control:GetCharacterLevelExp(self.CharacterId, self.Preview.PreviewLevel)
        self.ImgCurrentPreview.fillAmount = previewNeedExp > 0 and self.Preview.PreviewExp / previewNeedExp or 0
    end
end
--endregion

--region 升级收益预览（属性 + 天赋）
function XUiPanelDlcRelinkCharacterLevelUpDetail:RefreshPreview()
    local triggered = self.Preview.IsLevelUp
    -- 属性：当前等级加成（触发升级时带上升级后累计值）
    local attrList = self._Control:GetCharacterLevelAttributeEffectList(self.CharacterId, self.Preview.CurLevel, self.Preview.PreviewLevel)
    self:RefreshAttributePreview(attrList)
    -- 天赋点：获得天赋点数
    self:RefreshTalentPreview(triggered and self.Preview.GainedTalentPoint or 0)
end

function XUiPanelDlcRelinkCharacterLevelUpDetail:RefreshAttributePreview(attrList)
    local isEmpty = XTool.IsTableEmpty(attrList)
    self.PropertyNone.gameObject:SetActiveEx(isEmpty)
    if isEmpty then
        for _, grid in ipairs(self.PropertyGridList) do
            grid:Close()
        end
        return
    end

    for index, attr in ipairs(attrList) do
        local grid = self.PropertyGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.PropertyItem, self.Attribute)
            grid = XUiGridDlcRelinkCharacterLevelUpProperty.New(go, self)
            self.PropertyGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(attr)
        grid:SetBg(index)
    end

    for index = #attrList + 1, #self.PropertyGridList do
        self.PropertyGridList[index]:Close()
    end
end

function XUiPanelDlcRelinkCharacterLevelUpDetail:RefreshTalentPreview(talentPoint)
    local isEmpty = not XTool.IsNumberValid(talentPoint)
    self.Talent.gameObject:SetActiveEx(not isEmpty)
    if isEmpty then
        if self.TalentGridNode then
            self.TalentGridNode:Close()
        end
        return
    end

    if not self.TalentGridNode then
        self.TalentGridNode = XUiGridDlcRelinkCharacterLevelUpTalent.New(self.TalentItem, self)
    end
    self.TalentGridNode:Open()
    self.TalentGridNode:Refresh(talentPoint)
end
--endregion

--region 升级材料区
function XUiPanelDlcRelinkCharacterLevelUpDetail:RefreshCost()
    self.PanelCost.gameObject:SetActiveEx(not self.IsMax)
    self.BtnMore.gameObject:SetActiveEx(not self.IsMax)
    self.ImgLine.gameObject:SetActiveEx(not self.IsMax)
    if self.IsMax then
        return
    end

    -- 显示经验书
    local expBookIds = self._Control:GetItemIdsByType(XEnumConst.DlcRelink.ItemType.ExpBook)
    for index, itemId in ipairs(expBookIds) do
        local grid = self.CostGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridCostItem, self.PanelCost)
            grid = XUiGridDlcRelinkCharacterCostItem.New(go, self, handler(self, self.OnAddBook), handler(self, self.OnReduceBook))
            self.CostGridList[index] = grid
        end
        grid:Open()
        local haveCount = self._Control:GetRelinkItemCount(itemId)
        local needCount = self.AddBooks[itemId] or 0
        grid:Refresh(itemId, haveCount, needCount, needCount > 0)
    end
    for index = #expBookIds + 1, #self.CostGridList do
        self.CostGridList[index]:Close()
    end
end

--- 置入一本经验书
function XUiPanelDlcRelinkCharacterLevelUpDetail:OnAddBook(itemId)
    if self.IsMax then
        return
    end
    local ownCount = self._Control:GetRelinkItemCount(itemId)
    local addCount = self.AddBooks[itemId] or 0
    if addCount >= ownCount then
        return
    end
    -- 条件受限时不再继续置入。
    if self.IsLevelUpLocked then
        self._Control:OpenCommonTipMsg(self.LevelUpConditionDesc)
        return
    end
    -- 已可升满或预览等级受条件限制时，不再继续置入。
    if self.Preview and (self.Preview.IsMaxAfter or not self._Control:CheckCharacterLevelUpCondition(self.CharacterId, self.Preview.PreviewLevel)) then
        self._Control:OpenCommonTipText("CharacterLevelUpConditionTips")
        return
    end
    self.AddBooks[itemId] = addCount + 1
    self:RefreshAll()
end

--- 移除一本经验书
function XUiPanelDlcRelinkCharacterLevelUpDetail:OnReduceBook(itemId)
    local addCount = self.AddBooks[itemId] or 0
    if addCount <= 0 then
        return
    end
    self.AddBooks[itemId] = addCount - 1
    if self.AddBooks[itemId] <= 0 then
        self.AddBooks[itemId] = nil
    end
    self:RefreshAll()
end

--- 是否已置入任意经验书
function XUiPanelDlcRelinkCharacterLevelUpDetail:HasAnyAddBook()
    for _, count in pairs(self.AddBooks) do
        if XTool.IsNumberValid(count) then
            return true
        end
    end
    return false
end
--endregion

--region 刷新按钮
function XUiPanelDlcRelinkCharacterLevelUpDetail:RefreshBtn()
    self.BtnLevelUp.gameObject:SetActiveEx(not self.IsMax)
    self.TxtLvMax.gameObject:SetActiveEx(self.IsMax)
    if not self.IsMax then
        self.BtnLevelUp:SetDisable(self.IsLevelUpLocked)
    end
    local index = self:HasAnyAddBook() and 2 or 1
    self.BtnMore:SetName(self._Control:GetClientConfig("CharacterLevelUpMoreBtn", index))
end
--endregion

--region 按钮事件
function XUiPanelDlcRelinkCharacterLevelUpDetail:RegisterUiEvents()
    self.BtnLevelUp:AddEventListener(handler(self, self.OnBtnLevelUpClick), true, true, 0.5)
    self.BtnMore:AddEventListener(handler(self, self.OnBtnMoreClick))
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
end

-- 升级
function XUiPanelDlcRelinkCharacterLevelUpDetail:OnBtnLevelUpClick()
    if self.IsMax then
        return
    end
    if self.IsLevelUpLocked then
        self._Control:OpenCommonTipMsg(self.LevelUpConditionDesc)
        return
    end

    local expBooks = {}
    for itemId, count in pairs(self.AddBooks) do
        if XTool.IsNumberValid(count) then
            expBooks[itemId] = count
        end
    end
    if XTool.IsTableEmpty(expBooks) then
        self._Control:OpenCommonTipText("CharacterLevelUpNeedFillTips")
        return
    end

    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end

    local characterId = self.CharacterId
    local oldLevel = self.Preview.CurLevel
    self._Control:RequestUseExpBooks(characterId, expBooks, function(res)
        if not self:IsValid() or not self.GameObject.activeInHierarchy then
            return
        end
        local rewardGoodsList = {}
        if not XTool.IsTableEmpty(res.ReturnedBooks) then
            for itemId, count in pairs(res.ReturnedBooks) do
                if XTool.IsNumberValid(count) then
                    rewardGoodsList[#rewardGoodsList + 1] = XRewardManager.CreateRewardGoods(itemId, count)
                end
            end
        end
        local function showReturnedBooks()
            if XTool.UObjIsNil(self.GameObject) then
                return
            end
            if not XTool.IsTableEmpty(rewardGoodsList) then
                XLuaUiManager.Open("UiDlcRelinkPopupGetReward", rewardGoodsList)
            end
        end
        self:PlayLevelUpEffect(function()
            if res.NewLevel > oldLevel then
                XLuaUiManager.OpenWithCloseCallback("UiDlcRelinkLevelUpTips", showReturnedBooks, characterId, oldLevel, res.NewLevel, res.GainedTalentPoint)
            else
                showReturnedBooks()
            end
        end)
    end)
end

-- 自动置入材料/移除全部材料
function XUiPanelDlcRelinkCharacterLevelUpDetail:OnBtnMoreClick()
    if self.IsMax then
        return
    end
    if self.IsLevelUpLocked then
        self._Control:OpenCommonTipMsg(self.LevelUpConditionDesc)
        return
    end

    if self:HasAnyAddBook() then
        -- 移除全部材料
        self.AddBooks = {}
    else
        -- 自动置入：单本经验小的优先，只填到可升至满级为止
        self.AddBooks = self._Control:CalcAutoFillExpBooks(self.CharacterId)
    end
    self:RefreshAll()
end

-- 返回
function XUiPanelDlcRelinkCharacterLevelUpDetail:OnBtnBackClick()
    self.Parent:ClosePanelLevelUpDetail()
    self.Parent:RefreshCurGrowthPage()
end
--endregion

return XUiPanelDlcRelinkCharacterLevelUpDetail
