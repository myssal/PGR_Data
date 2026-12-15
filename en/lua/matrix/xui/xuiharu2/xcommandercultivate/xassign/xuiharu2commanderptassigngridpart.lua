local XUiHaru2CommanderPtAssignGridPartAttr = require("XUi/XUiHaru2/XCommanderCultivate/XAssign/XUiHaru2CommanderPtAssignGridPartAttr")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderPtAssignGridPart : XUiNode
---@field BtnAdd XUiComponent.XUiButton
---@field BtnReduce XUiComponent.XUiButton
---@field GridAttr UnityEngine.RectTransform
---@field PanelAttr UnityEngine.RectTransform
---@field RImgPartIcon UnityEngine.UI.RawImage
---@field TxtProgress UnityEngine.UI.Text
---@field TxtMax UnityEngine.UI.Text
---@field Grid2 XUiComponent.XUiStateControl
---@field Grid1 XUiComponent.XUiStateControl
---@field Grid3 XUiComponent.XUiStateControl
---@field GridBar UnityEngine.RectTransform
---@field CanvasGroup UnityEngine.CanvasGroup
---@field PnlSkillList UnityEngine.RectTransform
---@field GridSkill XUiComponent.XUiButton
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderPtAssignGridPart = XClass(XUiNode, "XUiHaru2CommanderPtAssignGridPart")

function XUiHaru2CommanderPtAssignGridPart:InitChildUis()
    ---@type XUiHaru2CommanderPtAssignGridPartAttr[]
    self._GridAttrs = {}

    self._GridPoints = {}
    self._GridPointStates = {}
    self._GridSkills = {}
end

function XUiHaru2CommanderPtAssignGridPart:OnStart()
    self:InitChildUis()
    self:RegisterComponentListeners()

    -- Grid1/Grid2只作为克隆模板，本体隐藏（否则会以默认状态残留在条上）
    self.Grid1.gameObject:SetActiveEx(false)
    self.Grid2.gameObject:SetActiveEx(false)
    self.Grid3.gameObject:SetActiveEx(false)

    self.PnlSkillList.gameObject:SetActiveEx(false)
end

function XUiHaru2CommanderPtAssignGridPart:OnEnable()
    -- 节点禁用会停止Timeline，重新启用时补到末帧，避免升级动画卡在中间状态
    self:FinishAnimation("LeveUp")
end

function XUiHaru2CommanderPtAssignGridPart:OnDisable()
end

function XUiHaru2CommanderPtAssignGridPart:OnDestroy()
end

function XUiHaru2CommanderPtAssignGridPart:RegisterComponentListeners()
    self.BtnAdd:AddEventListener(Handler(self, self.OnBtnAddClick))
    self.BtnReduce:AddEventListener(Handler(self, self.OnBtnReduceClick))
end

---@param entity XCommanderModuleEntity
function XUiHaru2CommanderPtAssignGridPart:Refresh(entity)
    -- 其他点击触发刷新前先结束旧动画，避免动画继续覆写新状态
    self:FinishAnimation("LeveUp")

    if not entity then
        return
    end

    self._ModuleEntity = entity

    local icon = entity:GetAssignIcon()

    if not string.IsNilOrEmpty(icon) then
        self.RImgPartIcon:SetImage(icon)
    end

    self:RefreshProgress()
    self:RefreshAttrRows()
    self:RefreshSkills()
    self:RefreshBtnState()
end

---刷新消耗进度
function XUiHaru2CommanderPtAssignGridPart:RefreshProgress()
    local entity = self._ModuleEntity
    local usedPoints = entity:GetTotalCostPoints(entity:GetPreviewLevel())
    local maxPoints = entity:GetTotalCostPoints(entity:GetMaxLevel())
    local currPoints = entity:GetTotalCostPoints(entity:GetLevel())
    local skillPoints = {}
    local levelPoints = 0

    for level = 1, entity:GetMaxLevel() do
        levelPoints = levelPoints + entity:GetCostPointsByLevel(level)

        if entity:IsShowSkillLevel(level) then
            skillPoints[levelPoints] = true
        end
    end

    self.TxtProgress.text = usedPoints
    self.TxtMax.text = string.format("/%s", tostring(maxPoints))
    self:RefreshFillAmount(usedPoints, maxPoints, currPoints, skillPoints)
end

function XUiHaru2CommanderPtAssignGridPart:RefreshFillAmount(usedPoints, maxPoints, currPoints, skillPoints)
    for i = 1, maxPoints do
        local grid = self._GridPoints[i]

        if not grid then
            local templateUi = i % 2 == 1 and self.Grid1 or self.Grid2

            if skillPoints[i] and self.Grid3 then
                templateUi = self.Grid3
            end

            grid = XUiHelper.Instantiate(templateUi, self.GridBar)
            self._GridPoints[i] = grid
        end

        local state
        if i > usedPoints then
            state = "Empty"
        elseif i <= currPoints then
            state = "Normal"
        else
            state = "Add"
        end

        local previousState = self._GridPointStates[i]
        local isEnterAdd = state == "Add" and previousState ~= "Add"
        grid:ChangeState(state)
        grid.gameObject:SetActiveEx(true)
        self._GridPointStates[i] = state

        if isEnterAdd then
            self:_PlayGridPointLevelUp(grid)
        end
    end

    -- 超出当前上限的格子隐藏（模块上限变化时防残留）
    for i = maxPoints + 1, #self._GridPoints do
        self._GridPoints[i].gameObject:SetActiveEx(false)
    end
end

---点数格进入Add状态时播放升级动画
function XUiHaru2CommanderPtAssignGridPart:_PlayGridPointLevelUp(grid)
    local levelUp = grid.transform:Find("ImgBarAdd/Animation/LeveUp")
    if XTool.UObjIsNil(levelUp) or not levelUp.gameObject.activeInHierarchy then
        return
    end

    levelUp:PlayTimelineAnimation(nil, nil, CS.UnityEngine.Playables.DirectorWrapMode.Hold)
end

---刷新技能位按钮状态、图标和文本
function XUiHaru2CommanderPtAssignGridPart:RefreshSkills()
    local skillShowList = self._ModuleEntity:GetSkillShowList(self._ModuleEntity:GetPreviewLevel())
    local count = math.min(#skillShowList, 2)

    self._SkillShowList = skillShowList
    self.PnlSkillList.gameObject:SetActiveEx(count > 0)

    for i = 1, count do
        local btn = self._GridSkills[i]

        if not btn then
            btn = i == 1 and self.GridSkill or XUiHelper.Instantiate(self.GridSkill, self.PnlSkillList)
            self._GridSkills[i] = btn

            local index = i

            btn:AddEventListener(function()
                self:OnSkillGridClick(index)
            end)
        end

        local skillShow = skillShowList[i]

        btn:SetDisable(skillShow.State == XEnumConst.Commander.BonusSkillState.Locked)

        if not string.IsNilOrEmpty(skillShow.Icon) then
            btn:SetRawImage(skillShow.Icon)
        end

        btn:SetNameByGroup(0, string.format("Lv.%d", skillShow.UnlockLevel))
        btn.gameObject:SetActiveEx(true)
    end

    for i = count + 1, #self._GridSkills do
        self._GridSkills[i].gameObject:SetActiveEx(false)
    end
end

function XUiHaru2CommanderPtAssignGridPart:OnSkillGridClick(index)
    local skillShow = self._SkillShowList and self._SkillShowList[index]
    local btn = self._GridSkills[index]

    if skillShow and btn then
        self.Parent:ShowBubbleSkillDetail(skillShow, btn.transform)
    end
end

---刷新属性行（预览总值 + 相对已保存点数的本次变化值，变化值为0时不显示括号）
function XUiHaru2CommanderPtAssignGridPart:RefreshAttrRows()
    local entity = self._ModuleEntity
    local previewShowList = entity:GetBonusShowList(entity:GetPreviewLevel())
    local currentShowList = entity:GetBonusShowList(entity:GetLevel())

    -- 已保存等级的累计加值映射，用于计算本次调整变化值
    local currentAddMap = {}

    if not XTool.IsTableEmpty(currentShowList) then
        for _, show in ipairs(currentShowList) do
            currentAddMap[show.DisplayId] = show.AddValue
        end
    end

    if not XTool.IsTableEmpty(previewShowList) then
        for i, show in ipairs(previewShowList) do
            local grid = self._GridAttrs[i]

            if not grid then
                local ui = i == 1 and self.GridAttr or XUiHelper.Instantiate(self.GridAttr, self.PanelAttr)

                grid = XUiHaru2CommanderPtAssignGridPartAttr.New(ui, self)
                self._GridAttrs[i] = grid
            end

            grid:Open()
            grid:Refresh(show.Name, show.Icon, show.Type, show.BaseValue + show.AddValue, show.AddValue - (currentAddMap[show.DisplayId] or 0))
        end

        for i = #previewShowList + 1, #self._GridAttrs do
            self._GridAttrs[i]:Close()
        end
    else
        for _, grid in ipairs(self._GridAttrs) do
            grid:Close()
        end
    end
end

---刷新步进器状态（剩余点数为0时所有+不可用；部件点数为0时-不可用；达上限时+不可用）
function XUiHaru2CommanderPtAssignGridPart:RefreshBtnState()
    local entity = self._ModuleEntity
    local previewLevel = entity:GetPreviewLevel()
    local nextCost = entity:GetCostPointsByLevel(previewLevel + 1)
    local canAdd = previewLevel < entity:GetMaxLevel() and self:GetRemainPoints() >= nextCost
    local canReduce = previewLevel > 0

    self.BtnAdd:SetDisable(not canAdd)
    self.BtnAdd:ShowReddot(canAdd)
    self.BtnReduce:SetDisable(not canReduce)
end

---@return XCommanderModuleEntity
function XUiHaru2CommanderPtAssignGridPart:GetModuleEntity()
    return self._ModuleEntity
end

---@return number 剩余可分配点数（父界面实时值）
function XUiHaru2CommanderPtAssignGridPart:GetRemainPoints()
    return self.Parent:GetRemainPoints()
end

function XUiHaru2CommanderPtAssignGridPart:OnBtnAddClick()
    self.Parent:OnPartAddClick(self)
end

function XUiHaru2CommanderPtAssignGridPart:OnBtnReduceClick()
    self.Parent:OnPartReduceClick(self)
end

---进场动画播放前先隐藏（避免错峰期间提前闪现）
function XUiHaru2CommanderPtAssignGridPart:SetEntryAnimationHide()
    if not XTool.UObjIsNil(self.CanvasGroup) then
        self.CanvasGroup.alpha = 0
    end
end

---列表进场动画（错峰由父界面统一驱动）
function XUiHaru2CommanderPtAssignGridPart:PlayEntryAnimation()
    if not XTool.UObjIsNil(self.CanvasGroup) then
        self.CanvasGroup.alpha = 1
    end

    self:PlayAnimation("GridPartAssignPtEnable")
end

return XUiHaru2CommanderPtAssignGridPart
