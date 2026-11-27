local XUiHaru2CommanderSkillEnhanceMainGridEnhance = require("XUi/XUiHaru2/XCommanderCultivate/XEnhance/XUiHaru2CommanderSkillEnhanceMainGridEnhance")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill : XUiNode
---@field RImgIcon UnityEngine.UI.RawImage
---@field TxtSkillName UnityEngine.UI.Text
---@field BtnCheck XUiComponent.XUiButton
---@field PanelSkill UnityEngine.RectTransform
---@field GridEnhance UnityEngine.RectTransform
---@field CanvasGroup UnityEngine.CanvasGroup
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill = XClass(XUiNode, "XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill")

function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:InitChildUis()
    ---@type XUiHaru2CommanderSkillEnhanceMainGridEnhance[]
    self._GridEnhances = {}
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:OnStart()
    self:InitChildUis()
    self:RegisterComponentListeners()
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:OnEnable()
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:OnDisable()
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:OnDestroy()
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:RegisterComponentListeners()
    self.BtnCheck:AddEventListener(Handler(self, self.OnBtnCheckClick))
    self.BtnSkill:AddEventListener(Handler(self, self.OnBtnSkillClick))
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:OnBtnCheckClick()
    if self._SkillEntity then
        -- 进入技能详情界面并选中点击的主动技
        XLuaUiManager.Open("UiHaru2CommanderSkillDetailMain", self._SkillEntity:GetSkillId())
    end
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:OnBtnSkillClick()
    if self._SkillEntity then
        -- 进入技能详情界面并选中点击的主动技
        XLuaUiManager.Open("UiHaru2CommanderSkillDetailMain", self._SkillEntity:GetSkillId())
    end
end

---@param skillEntity XCommanderSkillEntity 主动技实体（动态列表数据源直接传实体）
function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:Refresh(skillEntity)
    if not skillEntity then
        return
    end

    self._SkillEntity = skillEntity

    local icon = skillEntity:GetIcon()

    if not string.IsNilOrEmpty(icon) then
        self.RImgIcon:SetImage(icon)
    end

    self.TxtSkillName.text = skillEntity:GetName()

    self:RefreshBonusSkills()
end

---刷新加成技节点
function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:RefreshBonusSkills()
    local bonusEntitys = self._SkillEntity:GetBonusSkillEntitys()

    if XTool.IsTableEmpty(bonusEntitys) then
        if XTool.IsTableEmpty(self._GridEnhances) then
            self.GridEnhance.gameObject:SetActiveEx(false)
        else
            for _, grid in ipairs(self._GridEnhances) do
                grid:Close()
            end
        end

        return
    end

    for i, bonusEntity in ipairs(bonusEntitys) do
        local grid = self._GridEnhances[i]

        if not grid then
            local ui = i == 1 and self.GridEnhance or XUiHelper.Instantiate(self.GridEnhance, self.PanelSkill)

            grid = XUiHaru2CommanderSkillEnhanceMainGridEnhance.New(ui, self)
            self._GridEnhances[i] = grid
        end

        grid:Open()
        grid:Refresh(bonusEntity)
    end

    for i = #bonusEntitys + 1, #self._GridEnhances do
        self._GridEnhances[i]:Close()
    end
end

function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:OnGridBonusSkillClick(bonusEntity, anchorRect)
    self.Parent:OnBonusSkillClick(bonusEntity, anchorRect)
end

---进场动画播放前先隐藏（避免错峰期间提前闪现）
function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:SetEntryAnimationHide()
    if XTool.UObjIsNil(self.CanvasGroup) then
        return
    end

    self.CanvasGroup.alpha = 0
end

---列表进场动画（错峰由父界面统一驱动）
function XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill:PlayEntryAnimation()
    if not XTool.UObjIsNil(self.CanvasGroup) then
        self.CanvasGroup.alpha = 1
    end

    self:PlayAnimation("GridEnhanceSkillEnable")
end

return XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill
