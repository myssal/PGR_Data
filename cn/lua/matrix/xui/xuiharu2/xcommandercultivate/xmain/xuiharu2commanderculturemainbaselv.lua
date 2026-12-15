local XUiHaru2CommanderCultureMainGridBaseAttr = require("XUi/XUiHaru2/XCommanderCultivate/XMain/XUiHaru2CommanderCultureMainGridBaseAttr")
local XUiHaru2CommanderGridSkill = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderGridSkill")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderCultureMainBaseLv : XUiNode
---@field TxtCurLevel UnityEngine.UI.Text
---@field TxtMaxLevel UnityEngine.UI.Text
---@field SliExp UnityEngine.UI.Image
---@field TxtEXP UnityEngine.UI.Text
---@field TagMax UnityEngine.RectTransform
---@field BtnAttrInfo XUiComponent.XUiButton
---@field PanelAttr UnityEngine.RectTransform
---@field GridBaseAttr UnityEngine.RectTransform
---@field PanelSkill UnityEngine.RectTransform
---@field GridMainSkill UnityEngine.RectTransform
---@field BtnEnhance XUiComponent.XUiButton
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderCultureMainBaseLv = XClass(XUiNode, "XUiHaru2CommanderCultureMainBaseLv")

function XUiHaru2CommanderCultureMainBaseLv:InitChildUis()
    ---@type XUiHaru2CommanderCultureMainGridBaseAttr[]
    self._GridBaseAttrs = {}
    ---@type XUiHaru2CommanderGridSkill[]
    self._GridMainSkills = {}
end

function XUiHaru2CommanderCultureMainBaseLv:OnStart()
    self:InitChildUis()
    self:RegisterComponentListeners()
end

function XUiHaru2CommanderCultureMainBaseLv:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.Refresh, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, self.Refresh, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_SKILL_UNLOCK, self.Refresh, self)

    self:Refresh()
end

function XUiHaru2CommanderCultureMainBaseLv:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.Refresh, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, self.Refresh, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_SKILL_UNLOCK, self.Refresh, self)
end

function XUiHaru2CommanderCultureMainBaseLv:OnDestroy()
end

function XUiHaru2CommanderCultureMainBaseLv:RegisterComponentListeners()
    self.BtnAttrInfo:AddEventListener(Handler(self, self.OnBtnAttrInfoClick))
    self.BtnEnhance:AddEventListener(Handler(self, self.OnBtnEnhanceClick))
end

function XUiHaru2CommanderCultureMainBaseLv:OnBtnAttrInfoClick()
    self.Parent:ShowAttrInfoDetail()
end

function XUiHaru2CommanderCultureMainBaseLv:OnBtnEnhanceClick()
    self.Parent:OpenSubUi("UiHaru2CommanderSkillEnhanceMain")
end

function XUiHaru2CommanderCultureMainBaseLv:Refresh()
    if not self._Control:IsDataValid() then
        return
    end

    self:RefreshLevel()
    self:RefreshBaseAttrs()
    self:RefreshSkills()

    -- 存在可解锁的加成技时，技能强化按钮挂蓝点
    self.BtnEnhance:ShowReddot(self._Control:HasUnlockableBonusSkill())
end

function XUiHaru2CommanderCultureMainBaseLv:RefreshLevel()
    local curLevel = self._Control:GetBaseLevel()
    local maxLevel = self._Control:GetMaxBaseLevel()
    local isMax = self._Control:IsBaseLevelMax()
    local curExp, needExp = self._Control:GetBaseExpProgress()

    self.TxtCurLevel.text = tostring(curLevel)
    self.TxtMaxLevel.text = string.format("/%d", maxLevel)
    self.TagMax.gameObject:SetActiveEx(isMax)

    -- 满级后隐藏经验数值，仅显示MAX标记
    self.TxtEXP.gameObject:SetActiveEx(not isMax)

    if not isMax then
        self.TxtEXP.text = string.format("%d/%d", math.min(curExp, needExp), needExp)
    end

    if isMax then
        self.SliExp.fillAmount = 1
    else
        self.SliExp.fillAmount = needExp > 0 and curExp / needExp or 0
    end
end

function XUiHaru2CommanderCultureMainBaseLv:RefreshBaseAttrs()
    local attrShowList = self._Control:GetBaseAttrShowList()

    if XTool.IsTableEmpty(attrShowList) then
        for i = 1, #self._GridBaseAttrs do
            self._GridBaseAttrs[i]:Close()
        end

        return
    end

    for i, attrShow in ipairs(attrShowList) do
        local grid = self._GridBaseAttrs[i]

        if not grid then
            local ui = i == 1 and self.GridBaseAttr or XUiHelper.Instantiate(self.GridBaseAttr, self.PanelAttr)

            grid = XUiHaru2CommanderCultureMainGridBaseAttr.New(ui, self)
            self._GridBaseAttrs[i] = grid
        end

        grid:Open()
        grid:Refresh(attrShow.Name, attrShow.Icon, attrShow.Type, attrShow.Value)
    end

    for i = #attrShowList + 1, #self._GridBaseAttrs do
        self._GridBaseAttrs[i]:Close()
    end
end

function XUiHaru2CommanderCultureMainBaseLv:RefreshSkills()
    local skillEntitys = self._Control:GetSkillEntitys()

    if XTool.IsTableEmpty(skillEntitys) then
        for i = 1, #self._GridMainSkills do
            self._GridMainSkills[i]:Close()
        end

        return
    end

    for i, skillEntity in ipairs(skillEntitys) do
        local grid = self._GridMainSkills[i]

        if not grid then
            local ui = i == 1 and self.GridMainSkill or XUiHelper.Instantiate(self.GridMainSkill, self.PanelSkill)

            grid = XUiHaru2CommanderGridSkill.New(ui, self)
            grid:SetClickCallback(Handler(self, self.OnGridMainSkillClick))
            self._GridMainSkills[i] = grid
        end

        grid:Open()
        grid:Refresh(skillEntity:GetSkillId(), skillEntity:GetIcon())
    end

    for i = #skillEntitys + 1, #self._GridMainSkills do
        self._GridMainSkills[i]:Close()
    end
end

---@param skillId number
function XUiHaru2CommanderCultureMainBaseLv:OnGridMainSkillClick(skillId)
    if not skillId then
        return
    end

    local skillEntity = self._Control:GetSkillEntityById(skillId)
    if skillEntity and not skillEntity:IsUnlocked() then
        XUiManager.TipMsg(skillEntity:GetUnlockConditionDesc())
        return
    end

    self.Parent:OpenSubUi("UiHaru2CommanderSkillDetailMain", skillId)
end

return XUiHaru2CommanderCultureMainBaseLv