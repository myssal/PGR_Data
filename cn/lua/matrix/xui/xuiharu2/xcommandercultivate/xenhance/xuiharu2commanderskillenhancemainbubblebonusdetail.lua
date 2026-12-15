local XUiHaru2CommanderGridSkillEnhance = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderGridSkillEnhance")
local XUiHaru2CommanderBubblePositioner = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderBubblePositioner")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail : XUiNode
---@field BtnDetailClose XUiComponent.XUiButton
---@field GridMainSkill UnityEngine.RectTransform
---@field TxtSkillName UnityEngine.UI.Text
---@field TxtStage UnityEngine.UI.Text
---@field TxtSkillDesc UnityEngine.UI.Text
---@field TxtActiveCondition UnityEngine.UI.Text
---@field BtnActive XUiComponent.XUiButton
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail = XClass(XUiNode, "XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail")

function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:InitChildUis()
    ---@type XUiHaru2CommanderGridSkillEnhance
    self._GridSkill = XUiHaru2CommanderGridSkillEnhance.New(self.GridMainSkill, self)
end

function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:OnStart()
    self:InitChildUis()
    self:RegisterComponentListeners()
    self._BubbleRect = self.Transform:Find("BubbleDetail")
end

function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_SKILL_UNLOCK, self.OnSkillUnlock, self)
end

function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_SKILL_UNLOCK, self.OnSkillUnlock, self)
end

---激活成功后刷新为已激活状态
function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:OnSkillUnlock()
    if self._BonusEntity then
        self:Refresh(self._BonusEntity)
    end
end

function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:OnDestroy()
end

function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:RegisterComponentListeners()
    self.BtnDetailClose:AddEventListener(Handler(self, self.OnBtnDetailCloseClick))
end

function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:OnBtnDetailCloseClick()
    self:Close()
end

---加成技详情Tip
---@param entity XCommanderBonusSkillEntity
function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:Refresh(entity, anchorRect)
    if not entity then
        return
    end

    self._BonusEntity = entity
    self._ModuleSkill = nil

    self:_Refresh(entity:GetIcon(), entity:GetName(), entity:GetDesc(), entity:GetState(), entity:GetStage(), entity:GetUnlockLevel(), false)
    self:_RefreshPosition(anchorRect)
end

---模块技能详情Tip（模块技能随加点自动激活，不显示手动激活按钮）
---@param skillShow CommanderModuleSkillShow
function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:RefreshModuleSkill(skillShow, anchorRect)
    if not skillShow then
        return
    end

    self._BonusEntity = nil
    self._ModuleSkill = skillShow

    self:_Refresh(skillShow.Icon, skillShow.Name, skillShow.Desc, skillShow.State, 0, skillShow.UnlockLevel, true)
    self:_RefreshPosition(anchorRect)
end

function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:_Refresh(icon, name, desc, state, stage, unlockLevel, isModuleSkill)
    self._GridSkill:Refresh(icon, state, stage)

    self.TxtSkillName.text = name
    self.TxtSkillDesc.text = XUiHelper.ReplaceTextNewLine(desc)

    self.TxtStage.gameObject:SetActiveEx(stage > 0)

    if stage > 0 then
        self.TxtStage.text = XUiHelper.GetText("CommanderBonusSkillStage", stage)
    end

    if isModuleSkill then
        self.TxtActiveCondition.gameObject:SetActiveEx(true)
        self.BtnActive.gameObject:SetActiveEx(false)

        if state == XEnumConst.Commander.BonusSkillState.Unlocked then
            self.TxtActiveCondition.text = XUiHelper.GetText("CommanderBonusSkillActivated")
        elseif state == XEnumConst.Commander.BonusSkillState.Unlockable then
            self.TxtActiveCondition.text = XUiHelper.GetText("CommanderBonusSkillPendingActivation")
        else
            self.TxtActiveCondition.text = XUiHelper.GetText("CommanderPeakSkillUnlockLevel", unlockLevel)
        end

        return
    end

    if state == XEnumConst.Commander.BonusSkillState.Unlocked then
        -- 已激活
        self.TxtActiveCondition.gameObject:SetActiveEx(true)
        self.TxtActiveCondition.text = XUiHelper.GetText("CommanderBonusSkillActivated")
        self.BtnActive.gameObject:SetActiveEx(false)
    else
        -- 未达等级：显示解锁条件，不可点击
        self.TxtActiveCondition.gameObject:SetActiveEx(true)
        self.TxtActiveCondition.text = XUiHelper.GetText("CommanderBonusSkillUnlockLevel", unlockLevel)
        self.BtnActive.gameObject:SetActiveEx(false)
    end
end

function XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail:_RefreshPosition(anchorRect)
    if XTool.UObjIsNil(anchorRect) or XTool.UObjIsNil(self._BubbleRect) then
        return
    end

    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self._BubbleRect)
    XUiHaru2CommanderBubblePositioner.RefreshPosition(self._BubbleRect, anchorRect)
end

return XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail
